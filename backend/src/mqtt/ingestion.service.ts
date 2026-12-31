import { Injectable, Logger } from '@nestjs/common';
import {
  Controller,
  DataQuality,
  Equipment,
  EventType,
  FaultType,
  OperatingMode,
  Prisma,
  RunningFeedback,
  SensorPoint,
  SignalState,
} from '@prisma/client';
import { AppConfig } from '../common/app-config';
import { ConnectivityService, lockController } from '../controllers/connectivity.service';
import { FaultLifecycleService } from '../faults/fault-lifecycle.service';
import { LiveBus } from '../live/live-bus';
import { PrismaService, Tx } from '../prisma/prisma.service';
import { AdapterRegistry } from './adapters/adapter-registry';
import {
  MessageRejected,
  NormalizedEquipment,
  NormalizedFault,
  NormalizedMeasurement,
  NormalizedMessage,
  TopicKind,
} from './adapters/normalized-message';

export type IngestResult = 'APPLIED' | 'DUPLICATE' | 'REJECTED';

const TOPIC = /^saark\/v1\/([^/]+)\/([^/]+)\/fire\/([^/]+)\/(telemetry|events|heartbeat|status)$/;

interface Context {
  tx: Tx;
  controller: Controller;
  message: NormalizedMessage;
  receivedAt: Date;
}

@Injectable()
export class IngestionService {
  private readonly logger = new Logger(IngestionService.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly config: AppConfig,
    private readonly adapters: AdapterRegistry,
    private readonly connectivity: ConnectivityService,
    private readonly faults: FaultLifecycleService,
    private readonly bus: LiveBus,
  ) {}

  /**
   * Applies one MQTT message. Unusable messages are logged and reported as
   * REJECTED. Anything thrown is an infrastructure failure worth retrying.
   */
  async ingest(topic: string, payload: Buffer, receivedAt = new Date()): Promise<IngestResult> {
    try {
      const { controller, kind } = await this.identify(topic);
      const message = this.adapters.get(controller.adapter).decode(kind, payload, receivedAt);
      this.validate(controller, message, receivedAt);
      const applied = await this.prisma.$transaction(
        (tx) => this.apply(tx, controller.id, message, receivedAt),
        { timeout: 15000 },
      );
      if (!applied) {
        this.logger.log({ msg: 'Duplicate message ignored', topic, id: message.messageId });
        return 'DUPLICATE';
      }
      this.bus.siteChanged(controller.siteId);
      return 'APPLIED';
    } catch (error) {
      if (!(error instanceof MessageRejected)) throw error;
      this.logger.warn({ msg: 'Message rejected', topic, reason: error.message });
      return 'REJECTED';
    }
  }

  /**
   * Identity comes from the topic, which the broker ACL ties to the device's
   * own login. The payload's controllerId only has to agree with it.
   */
  private async identify(topic: string) {
    const match = TOPIC.exec(topic);
    if (!match) throw new MessageRejected('UNKNOWN_TOPIC');
    const [, tenantId, siteId, hardwareIdentifier, kind] = match;
    const controller = await this.prisma.controller.findUnique({
      where: { hardwareIdentifier },
      include: { site: true },
    });
    if (
      !controller?.active ||
      controller.siteId !== siteId ||
      controller.site.tenantId !== tenantId
    ) {
      throw new MessageRejected('UNKNOWN_CONTROLLER', hardwareIdentifier);
    }
    return { controller, kind: kind as TopicKind };
  }

  private validate(controller: Controller, message: NormalizedMessage, receivedAt: Date) {
    if (message.controllerId !== controller.hardwareIdentifier) {
      throw new MessageRejected('IDENTITY_MISMATCH', message.controllerId);
    }
    if (message.simulated !== controller.isSimulated) {
      throw new MessageRejected(
        'SIMULATION_MISMATCH',
        'simulated data is only accepted for controllers registered as simulated, and only that',
      );
    }
    if (message.simulated && !this.config.simulationEnabled) {
      throw new MessageRejected('SIMULATION_DISABLED');
    }
    const ageMs = +receivedAt - +message.timestamp;
    if (ageMs < -this.config.maxFutureSkewSeconds * 1000) {
      throw new MessageRejected('TIMESTAMP_IN_FUTURE', message.timestamp.toISOString());
    }
    if (ageMs > this.config.maxMessageAgeHours * 3600_000) {
      throw new MessageRejected('TIMESTAMP_TOO_OLD', message.timestamp.toISOString());
    }
  }

  private async apply(tx: Tx, id: string, message: NormalizedMessage, receivedAt: Date) {
    const controller = await lockController(tx, id);

    if (message.connection === 'OFFLINE') {
      await this.connectivity.markOffline(tx, controller, receivedAt);
      return true;
    }
    const { count } = await tx.processedMessage.createMany({
      data: { controllerId: id, messageId: message.messageId, receivedAt },
      skipDuplicates: true,
    });
    if (count === 0) return false;

    // A backlog delivered late does not prove the controller is there now.
    if (+receivedAt - +message.timestamp <= this.connectivity.timeoutMs(controller)) {
      await this.connectivity.markSeen(tx, controller, receivedAt);
    }
    const ctx: Context = { tx, controller, message, receivedAt };
    await this.applyMeasurements(ctx);
    await this.applyEquipment(ctx);
    return true;
  }

  // ------------------------------------------------------------ measurements

  private async applyMeasurements(ctx: Context) {
    const { tx, controller, message, receivedAt } = ctx;
    if (!message.measurements.length) return;
    const points = new Map(
      (await tx.sensorPoint.findMany({ where: { controllerId: controller.id } })).map((p) => [
        p.sensorIdentifier,
        p,
      ]),
    );
    for (const measurement of message.measurements) {
      const point = points.get(measurement.sensorId);
      if (!point) {
        this.warnUnknown(ctx, 'sensor', measurement.sensorId);
        continue;
      }
      const { value, quality } = toEngineeringValue(point, measurement);
      const reading = {
        sensorPointId: point.id,
        numericValue: value,
        quality,
        sourceTimestamp: message.timestamp,
        receivedAt,
      };
      // History keeps every reading, including delayed ones.
      await tx.telemetryReading.createMany({
        data: { ...reading, sourceMessageId: message.messageId },
        skipDuplicates: true,
      });

      const current = await tx.sensorStatus.findUnique({ where: { sensorPointId: point.id } });
      if (current && current.sourceTimestamp > message.timestamp) continue;
      const status = {
        ...reading,
        ...(quality === DataQuality.VALID && {
          lastValidValue: value,
          lastValidAt: message.timestamp,
        }),
      };
      await tx.sensorStatus.upsert({
        where: { sensorPointId: point.id },
        create: status,
        update: status,
      });
      await this.applySensorFaults(ctx, point, value, quality);
    }
  }

  private async applySensorFaults(
    ctx: Context,
    point: SensorPoint,
    value: number | null,
    quality: DataQuality,
  ) {
    const subject = {
      siteId: point.siteId,
      controllerId: point.controllerId,
      sensorPointId: point.id,
      equipmentId: point.equipmentId ?? undefined,
    };
    const invalid = { ...subject, faultType: FaultType.INVALID_SENSOR_READING };
    if (quality === DataQuality.INVALID) await this.setFault(ctx, invalid, SignalState.ACTIVE);
    if (quality !== DataQuality.VALID || value === null) return;
    await this.setFault(ctx, invalid, SignalState.INACTIVE);

    // No limit is applied unless someone is on record as having approved it.
    if (!point.limitsApprovedBy || (point.lowLimit === null && point.highLimit === null)) return;
    const outside =
      (point.lowLimit !== null && value < point.lowLimit) ||
      (point.highLimit !== null && value > point.highLimit);
    await this.setFault(
      ctx,
      { ...subject, faultType: FaultType.PRESSURE_FAULT },
      outside ? SignalState.ACTIVE : SignalState.INACTIVE,
    );
  }

  // --------------------------------------------------------------- equipment

  private async applyEquipment(ctx: Context) {
    const { tx, controller, message } = ctx;
    if (!message.equipment.length && !message.faults.length) return;
    const items = new Map(
      (await tx.equipment.findMany({ where: { controllerId: controller.id } })).map((e) => [
        e.equipmentIdentifier,
        e,
      ]),
    );
    for (const report of message.equipment) {
      const equipment = items.get(report.equipmentId);
      if (equipment) await this.applyEquipmentReport(ctx, equipment, report);
      else this.warnUnknown(ctx, 'equipment', report.equipmentId);
    }
    for (const report of message.faults) {
      const equipment = items.get(report.equipmentId);
      if (equipment) await this.applyFaultSignal(ctx, equipment, report);
      else this.warnUnknown(ctx, 'equipment', report.equipmentId);
    }
  }

  private async applyEquipmentReport(ctx: Context, item: Equipment, report: NormalizedEquipment) {
    const { tx, message, receivedAt } = ctx;
    const next = equipmentState(item, report);
    const tripFault = this.subject(item, FaultType.PUMP_TRIP);
    const previous = await tx.equipmentStatus.findUnique({ where: { equipmentId: item.id } });
    if (previous && previous.sourceTimestamp > message.timestamp) {
      if (next.tripFeedback === SignalState.ACTIVE) {
        await this.faults.recordLate(
          tx,
          tripFault,
          message.timestamp,
          receivedAt,
          message.messageId,
        );
      }
      return;
    }
    const status = { ...next, sourceTimestamp: message.timestamp, receivedAt };
    await tx.equipmentStatus.upsert({
      where: { equipmentId: item.id },
      create: { equipmentId: item.id, ...status },
      update: status,
    });

    if (next.runningFeedback !== RunningFeedback.UNKNOWN) {
      const before = await this.lastKnown(ctx, item, previous?.runningFeedback, [
        EventType.PUMP_RUNNING,
        EventType.PUMP_STOPPED,
      ]);
      const running = next.runningFeedback === RunningFeedback.RUNNING;
      // The very first report of a stopped pump is a baseline, not a change.
      if (before !== next.runningFeedback && (before || running)) {
        await this.logChange(
          ctx,
          item,
          running ? EventType.PUMP_RUNNING : EventType.PUMP_STOPPED,
          before,
          next.runningFeedback,
        );
      }
    }
    if (next.operatingMode !== OperatingMode.UNKNOWN) {
      const before = await this.lastKnown(ctx, item, previous?.operatingMode, [
        EventType.MODE_CHANGED,
      ]);
      if (before && before !== next.operatingMode) {
        await this.logChange(ctx, item, EventType.MODE_CHANGED, before, next.operatingMode);
      }
    }
    await this.setFault(ctx, tripFault, next.tripFeedback);
  }

  private async applyFaultSignal(ctx: Context, item: Equipment, report: NormalizedFault) {
    const { tx, message, receivedAt } = ctx;
    if (!item.supportedFaults.includes(report.faultType)) {
      this.warnUnknown(ctx, 'fault signal', `${report.equipmentId}/${report.faultType}`);
      return;
    }
    const subject = this.subject(item, report.faultType);
    const key = { equipmentId: item.id, faultType: report.faultType };
    const previous = await tx.faultSignalStatus.findUnique({
      where: { equipmentId_faultType: key },
    });
    if (previous && previous.sourceTimestamp > message.timestamp) {
      if (report.state === SignalState.ACTIVE) {
        await this.faults.recordLate(tx, subject, message.timestamp, receivedAt, message.messageId);
      }
      return;
    }
    const status = { state: report.state, sourceTimestamp: message.timestamp, receivedAt };
    await tx.faultSignalStatus.upsert({
      where: { equipmentId_faultType: key },
      create: { ...key, ...status },
      update: status,
    });
    await this.setFault(ctx, subject, report.state);
  }

  // ----------------------------------------------------------------- helpers

  private subject(item: Equipment, faultType: FaultType) {
    return {
      siteId: item.siteId,
      controllerId: item.controllerId,
      equipmentId: item.id,
      faultType,
    };
  }

  /** UNKNOWN and UNSUPPORTED deliberately change nothing. */
  private async setFault(
    { tx, message, receivedAt }: Context,
    subject: Parameters<FaultLifecycleService['raise']>[1],
    state: SignalState,
  ) {
    if (state === SignalState.ACTIVE) {
      await this.faults.raise(tx, subject, message.timestamp, receivedAt, message.messageId);
    } else if (state === SignalState.INACTIVE) {
      await this.faults.clear(tx, subject, message.timestamp, receivedAt, message.messageId);
    }
  }

  /** Looks past an UNKNOWN gap so a change across it is still logged. */
  private async lastKnown(
    { tx }: Context,
    item: Equipment,
    previous: string | undefined,
    types: EventType[],
  ): Promise<string | null> {
    if (previous && previous !== 'UNKNOWN') return previous;
    const event = await tx.equipmentEvent.findFirst({
      where: { equipmentId: item.id, eventType: { in: types } },
      orderBy: { occurredAt: 'desc' },
    });
    return event?.currentValue ?? null;
  }

  private logChange(
    { tx, message, receivedAt }: Context,
    item: Equipment,
    eventType: EventType,
    previousValue: string | null,
    currentValue: string,
  ) {
    const data: Prisma.EquipmentEventUncheckedCreateInput = {
      siteId: item.siteId,
      equipmentId: item.id,
      controllerId: item.controllerId,
      eventType,
      previousValue,
      currentValue,
      sourceMessageId: message.messageId,
      occurredAt: message.timestamp,
      receivedAt,
    };
    return tx.equipmentEvent.create({ data });
  }

  private warnUnknown({ controller, message }: Context, what: string, id: string) {
    this.logger.warn({
      msg: `Unknown ${what} ignored`,
      controller: controller.hardwareIdentifier,
      messageId: message.messageId,
      id,
    });
  }
}

export function toEngineeringValue(
  point: Pick<
    SensorPoint,
    'engineeringUnit' | 'scaleFactor' | 'scaleOffset' | 'spanMin' | 'spanMax'
  >,
  measurement: NormalizedMeasurement,
): { value: number | null; quality: DataQuality } {
  if (measurement.quality !== DataQuality.VALID || measurement.value === null) {
    return { value: null, quality: measurement.quality };
  }
  const invalid = { value: null, quality: DataQuality.INVALID };
  // A different unit means the mapping is wrong; showing the number would mislead.
  if (measurement.unit !== null && measurement.unit !== point.engineeringUnit) return invalid;
  const value = measurement.value * point.scaleFactor + point.scaleOffset;
  if (!Number.isFinite(value)) return invalid;
  if (point.spanMin !== null && value < point.spanMin) return invalid;
  if (point.spanMax !== null && value > point.spanMax) return invalid;
  return { value, quality: DataQuality.VALID };
}

export function equipmentState(
  item: Pick<Equipment, 'tripSupported'>,
  report: NormalizedEquipment,
) {
  const usable = report.quality === DataQuality.VALID;
  const operatingMode = usable ? report.mode : OperatingMode.UNKNOWN;
  const runningFeedback = usable ? report.running : RunningFeedback.UNKNOWN;
  const tripFeedback = !item.tripSupported
    ? SignalState.UNSUPPORTED
    : usable
      ? report.trip
      : SignalState.UNKNOWN;
  const incomplete =
    operatingMode === OperatingMode.UNKNOWN ||
    runningFeedback === RunningFeedback.UNKNOWN ||
    tripFeedback === SignalState.UNKNOWN;
  return {
    operatingMode,
    runningFeedback,
    tripFeedback,
    quality: usable && incomplete ? DataQuality.UNKNOWN : report.quality,
  };
}
