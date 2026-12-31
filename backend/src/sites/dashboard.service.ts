import { Injectable, NotFoundException } from '@nestjs/common';
import {
  ConnectionState,
  Controller,
  DataQuality,
  FaultEvent,
  FaultStatus,
  Prisma,
  SignalState,
} from '@prisma/client';
import { ConnectivityService } from '../controllers/connectivity.service';
import { BrokerState } from '../mqtt/broker-state';
import { PrismaService } from '../prisma/prisma.service';
import {
  Connectivity,
  Dashboard,
  EquipmentState,
  EquipmentView,
  FaultSummary,
  SensorView,
} from './dashboard.types';

const equipmentInclude = {
  status: true,
  faultSignals: true,
  controller: true,
  faults: { where: { status: FaultStatus.ACTIVE } },
} satisfies Prisma.EquipmentInclude;
type EquipmentRow = Prisma.EquipmentGetPayload<{ include: typeof equipmentInclude }>;

const sensorInclude = { status: true, controller: true } satisfies Prisma.SensorPointInclude;
type SensorRow = Prisma.SensorPointGetPayload<{ include: typeof sensorInclude }>;

const UNKNOWN_STATE: EquipmentState = { mode: 'UNKNOWN', running: 'UNKNOWN', trip: 'UNKNOWN' };

/**
 * Builds what clients see. Freshness is decided here, at read time, so a value
 * cannot keep looking current merely because nothing has overwritten it.
 */
@Injectable()
export class DashboardService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly connectivity: ConnectivityService,
    private readonly broker: BrokerState,
  ) {}

  async dashboard(siteId: string, now = new Date()): Promise<Dashboard> {
    const [site, faults] = await Promise.all([
      this.prisma.site.findUnique({
        where: { id: siteId },
        include: {
          controllers: { where: { active: true }, orderBy: { name: 'asc' } },
          groups: { orderBy: [{ displayOrder: 'asc' }, { name: 'asc' }] },
          equipment: {
            include: equipmentInclude,
            orderBy: [{ displayOrder: 'asc' }, { displayName: 'asc' }],
          },
          sensors: {
            include: sensorInclude,
            orderBy: [{ displayOrder: 'asc' }, { displayName: 'asc' }],
          },
        },
      }),
      this.activeFaults(siteId),
    ]);
    if (!site) throw new NotFoundException('Site not found.');

    const equipment = site.equipment.map((row) => this.equipmentView(row, now));
    const siteFaults = faults.filter((fault) => fault.groupId === null);
    return {
      serverTime: now,
      site: {
        id: site.id,
        name: site.name,
        location: site.location,
        timezone: site.timezone,
      },
      simulation: site.controllers.some((controller) => controller.isSimulated),
      ingestion: { brokerConnected: this.broker.connectedSince !== null },
      controllers: site.controllers.map((controller) => ({
        id: controller.id,
        hardwareIdentifier: controller.hardwareIdentifier,
        name: controller.name,
        connectivity: this.connectivityOf(controller, now),
        lastSeenAt: controller.lastSeenAt,
        staleTimeoutSeconds: this.connectivity.timeoutMs(controller) / 1000,
      })),
      summary: {
        equipment: equipment.length,
        running: equipment.filter((item) => item.current.running === 'RUNNING').length,
        activeFaults: faults.length,
        offline: equipment.filter((item) => item.connectivity !== 'ONLINE').length,
        siteFaults: siteFaults.length,
      },
      siteFaults: siteFaults.map(faultSummary),
      groups: site.groups.map((group) => ({
        id: group.id,
        type: group.type,
        name: group.name,
        activeFaults: faults.filter((fault) => fault.groupId === group.id).length,
        sensors: site.sensors
          .filter((sensor) => sensor.groupId === group.id)
          .map((sensor) => this.sensorView(sensor, now)),
        equipment: equipment.filter((item) => item.groupId === group.id),
      })),
    };
  }

  /**
   * Every active fault on a site with the group it counts towards. Dashboard
   * tiles, group badges and the Faults page all count from this one list.
   */
  async activeFaults(siteId: string) {
    const rows = await this.prisma.faultEvent.findMany({
      where: { siteId, status: FaultStatus.ACTIVE },
      include: {
        equipment: { select: { groupId: true } },
        sensorPoint: { select: { groupId: true } },
      },
      orderBy: { occurredAt: 'desc' },
    });
    return rows.map((row) => ({
      ...row,
      groupId: row.equipment?.groupId ?? row.sensorPoint?.groupId ?? null,
    }));
  }

  async equipmentList(siteId: string, now = new Date()) {
    const rows = await this.prisma.equipment.findMany({
      where: { siteId },
      include: equipmentInclude,
      orderBy: [{ displayOrder: 'asc' }, { displayName: 'asc' }],
    });
    return rows.map((row) => this.equipmentView(row, now));
  }

  async equipmentDetail(id: string, now = new Date()) {
    const row = await this.prisma.equipment.findUniqueOrThrow({
      where: { id },
      include: {
        ...equipmentInclude,
        group: true,
        sensors: { include: sensorInclude, orderBy: { displayOrder: 'asc' } },
        events: { orderBy: { occurredAt: 'desc' }, take: 10 },
      },
    });
    return {
      ...this.equipmentView(row, now),
      group: { id: row.group.id, name: row.group.name, type: row.group.type },
      controller: {
        name: row.controller.name,
        hardwareIdentifier: row.controller.hardwareIdentifier,
        lastSeenAt: row.controller.lastSeenAt,
      },
      receivedAt: row.status?.receivedAt ?? null,
      sensors: row.sensors.map((sensor) => this.sensorView(sensor, now)),
      recentEvents: row.events.map((event) => ({
        id: event.id,
        eventType: event.eventType,
        faultType: event.faultType,
        previousValue: event.previousValue,
        currentValue: event.currentValue,
        late: event.late,
        occurredAt: event.occurredAt,
      })),
    };
  }

  connectivityOf(controller: Controller, now: Date): Connectivity {
    if (controller.connectionState === ConnectionState.NEVER_SEEN) return 'NEVER_SEEN';
    if (controller.connectionState === ConnectionState.OFFLINE) return 'OFFLINE';
    const quietMs = +now - +(controller.lastSeenAt ?? 0);
    if (quietMs <= this.connectivity.timeoutMs(controller)) return 'ONLINE';
    // Quiet, but the watchdog has not ruled: we may be the ones cut off.
    return 'UNKNOWN';
  }

  private isFresh(controller: Controller, sourceTimestamp: Date, now: Date) {
    return (
      this.connectivityOf(controller, now) === 'ONLINE' &&
      +now - +sourceTimestamp <= this.connectivity.timeoutMs(controller)
    );
  }

  private equipmentView(row: EquipmentRow, now: Date): EquipmentView {
    const { status, controller } = row;
    const fresh = status !== null && this.isFresh(controller, status.sourceTimestamp, now);
    const lastKnown: EquipmentState | null = status && {
      mode: status.operatingMode,
      running: status.runningFeedback,
      trip: status.tripFeedback,
    };
    const unsupportedTrip = { trip: SignalState.UNSUPPORTED };
    return {
      id: row.id,
      equipmentIdentifier: row.equipmentIdentifier,
      equipmentType: row.equipmentType,
      displayName: row.displayName,
      groupId: row.groupId,
      connectivity: this.connectivityOf(controller, now),
      quality: fresh ? status.quality : status ? DataQuality.STALE : DataQuality.UNKNOWN,
      current: {
        ...(fresh && lastKnown ? lastKnown : UNKNOWN_STATE),
        ...(!row.tripSupported && unsupportedTrip),
      },
      lastKnown,
      sourceTimestamp: status?.sourceTimestamp ?? null,
      faultSignals: row.supportedFaults.map((faultType) => {
        const signal = row.faultSignals.find((entry) => entry.faultType === faultType);
        const usable = signal && this.isFresh(controller, signal.sourceTimestamp, now);
        return { faultType, state: usable ? signal.state : SignalState.UNKNOWN };
      }),
      activeFaults: row.faults.map(faultSummary),
    };
  }

  private sensorView(row: SensorRow, now: Date): SensorView {
    const { status } = row;
    const fresh = status !== null && this.isFresh(row.controller, status.sourceTimestamp, now);
    const quality = fresh ? status.quality : status ? DataQuality.STALE : DataQuality.UNKNOWN;
    return {
      id: row.id,
      sensorIdentifier: row.sensorIdentifier,
      displayName: row.displayName,
      metricType: row.metricType,
      unit: row.engineeringUnit,
      equipmentId: row.equipmentId,
      value: quality === DataQuality.VALID ? (status?.numericValue ?? null) : null,
      quality,
      lastValidValue: status?.lastValidValue ?? null,
      lastValidAt: status?.lastValidAt ?? null,
      sourceTimestamp: status?.sourceTimestamp ?? null,
    };
  }
}

function faultSummary(fault: FaultEvent): FaultSummary {
  return {
    id: fault.id,
    faultType: fault.faultType,
    severity: fault.severity,
    occurredAt: fault.occurredAt,
  };
}
