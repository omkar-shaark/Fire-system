import { Injectable } from '@nestjs/common';
import { EventType, FaultSeverity, FaultStatus, FaultType } from '@prisma/client';
import { Tx } from '../prisma/prisma.service';

export interface FaultSubject {
  siteId: string;
  controllerId: string;
  faultType: FaultType;
  equipmentId?: string;
  sensorPointId?: string;
}

const SEVERITY: Record<FaultType, FaultSeverity> = {
  PUMP_TRIP: FaultSeverity.CRITICAL,
  POWER_FAULT: FaultSeverity.CRITICAL,
  DIESEL_FAULT: FaultSeverity.CRITICAL,
  COMMUNICATION_LOSS: FaultSeverity.CRITICAL,
  PRESSURE_FAULT: FaultSeverity.CRITICAL,
  INVALID_SENSOR_READING: FaultSeverity.WARNING,
};

const activeKey = (s: FaultSubject) =>
  `${s.controllerId}:${s.faultType}:${s.sensorPointId ?? s.equipmentId ?? '-'}`;

/**
 * The only code that opens or closes faults. A fault closes solely on a newer,
 * explicit healthy report: silence, UNKNOWN or a disconnect never closes one.
 */
@Injectable()
export class FaultLifecycleService {
  async raise(tx: Tx, subject: FaultSubject, at: Date, receivedAt: Date, messageId?: string) {
    const key = activeKey(subject);
    const open = await tx.faultEvent.findUnique({ where: { activeKey: key } });
    if (open) {
      if (at > open.lastReportedAt) {
        await tx.faultEvent.update({ where: { id: open.id }, data: { lastReportedAt: at } });
      }
      return;
    }
    await tx.faultEvent.create({
      data: {
        ...subject,
        activeKey: key,
        severity: SEVERITY[subject.faultType],
        occurredAt: at,
        lastReportedAt: at,
      },
    });
    await this.logEvent(tx, subject, 'ACTIVE', at, receivedAt, messageId);
  }

  async clear(tx: Tx, subject: FaultSubject, at: Date, receivedAt: Date, messageId?: string) {
    const open = await tx.faultEvent.findUnique({ where: { activeKey: activeKey(subject) } });
    if (!open || at < open.lastReportedAt) return;
    await tx.faultEvent.update({
      where: { id: open.id },
      data: { status: FaultStatus.CLEARED, activeKey: null, clearedAt: at },
    });
    await this.logEvent(tx, subject, 'CLEARED', at, receivedAt, messageId);
  }

  /**
   * A fault seen only in a delayed message must not touch current state, but
   * dropping it silently would hide a real trip, so it goes in the event log.
   */
  async recordLate(tx: Tx, subject: FaultSubject, at: Date, receivedAt: Date, messageId: string) {
    const { siteId, controllerId, faultType, equipmentId } = subject;
    const covered = await tx.faultEvent.findFirst({
      where: {
        controllerId,
        faultType,
        equipmentId,
        occurredAt: { lte: at },
        OR: [{ clearedAt: null }, { clearedAt: { gte: at } }],
      },
    });
    if (covered) return;
    const nearby = 10 * 60 * 1000;
    const alreadyLogged = await tx.equipmentEvent.findFirst({
      where: {
        siteId,
        equipmentId,
        faultType,
        late: true,
        occurredAt: { gte: new Date(+at - nearby), lte: new Date(+at + nearby) },
      },
    });
    if (alreadyLogged) return;
    await this.logEvent(tx, subject, 'ACTIVE', at, receivedAt, messageId, true);
  }

  private async logEvent(
    tx: Tx,
    subject: FaultSubject,
    state: 'ACTIVE' | 'CLEARED',
    occurredAt: Date,
    receivedAt: Date,
    sourceMessageId?: string,
    late = false,
  ) {
    // Connection changes already have their own events.
    if (subject.faultType === FaultType.COMMUNICATION_LOSS) return;
    await tx.equipmentEvent.create({
      data: {
        siteId: subject.siteId,
        controllerId: subject.controllerId,
        equipmentId: subject.equipmentId,
        sensorPointId: subject.sensorPointId,
        faultType: subject.faultType,
        eventType:
          state === 'CLEARED'
            ? EventType.FAULT_CLEARED
            : subject.faultType === FaultType.PUMP_TRIP
              ? EventType.TRIP_REPORTED
              : EventType.FAULT_REPORTED,
        previousValue: state === 'CLEARED' ? 'ACTIVE' : null,
        currentValue: state,
        late,
        sourceMessageId,
        occurredAt,
        receivedAt,
      },
    });
  }
}
