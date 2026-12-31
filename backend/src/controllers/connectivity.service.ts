import { Injectable, Logger, OnModuleDestroy, OnModuleInit } from '@nestjs/common';
import { ConnectionState, Controller, EventType, FaultType } from '@prisma/client';
import { AppConfig } from '../common/app-config';
import { LiveBus } from '../live/live-bus';
import { FaultLifecycleService } from '../faults/fault-lifecycle.service';
import { PrismaService, Tx } from '../prisma/prisma.service';
import { BrokerState } from '../mqtt/broker-state';

/** Owns controller ONLINE/OFFLINE transitions and communication-loss faults. */
@Injectable()
export class ConnectivityService implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(ConnectivityService.name);
  private timer?: NodeJS.Timeout;
  private running = false;

  constructor(
    private readonly prisma: PrismaService,
    private readonly config: AppConfig,
    private readonly faults: FaultLifecycleService,
    private readonly bus: LiveBus,
    private readonly broker: BrokerState,
  ) {}

  onModuleInit() {
    const period = Math.min(5000, (this.config.staleTimeoutSeconds * 1000) / 3);
    this.timer = setInterval(() => void this.sweep(), period);
  }

  onModuleDestroy() {
    clearInterval(this.timer);
  }

  timeoutMs(controller: Pick<Controller, 'staleTimeoutSeconds'>) {
    return (controller.staleTimeoutSeconds ?? this.config.staleTimeoutSeconds) * 1000;
  }

  /** Call with the controller row locked. */
  async markSeen(tx: Tx, controller: Controller, at: Date) {
    await tx.controller.update({
      where: { id: controller.id },
      data: { lastSeenAt: at, connectionState: ConnectionState.ONLINE },
    });
    if (controller.connectionState === ConnectionState.ONLINE) return;
    await this.logTransition(tx, controller, EventType.CONTROLLER_CONNECTED, 'ONLINE', at);
    await this.faults.clear(tx, this.lossFault(controller), at, at);
  }

  /** Call with the controller row locked. */
  async markOffline(tx: Tx, controller: Controller, at: Date) {
    if (controller.connectionState !== ConnectionState.ONLINE) return;
    await tx.controller.update({
      where: { id: controller.id },
      data: { connectionState: ConnectionState.OFFLINE },
    });
    await this.logTransition(tx, controller, EventType.CONTROLLER_DISCONNECTED, 'OFFLINE', at);
    await this.faults.raise(tx, this.lossFault(controller), at, at);
  }

  /**
   * Finds controllers that went quiet. While the broker is unreachable, and for
   * one timeout after it returns, silence says nothing about the controllers,
   * so none is declared lost. Their readings still show as stale.
   */
  async sweep(now = new Date()) {
    const connectedSince = this.broker.connectedSince;
    if (this.running || !connectedSince) return;
    this.running = true;
    try {
      const online = await this.prisma.controller.findMany({
        where: { connectionState: ConnectionState.ONLINE },
      });
      for (const candidate of online) {
        const timeout = this.timeoutMs(candidate);
        const quietSince = Math.max(+(candidate.lastSeenAt ?? 0), +connectedSince);
        if (+now - quietSince <= timeout) continue;
        await this.prisma.$transaction(async (tx) => {
          const locked = await lockController(tx, candidate.id);
          if (+now - +(locked.lastSeenAt ?? 0) > timeout) await this.markOffline(tx, locked, now);
        });
        this.logger.warn(`Controller ${candidate.hardwareIdentifier} stopped reporting`);
        this.bus.siteChanged(candidate.siteId);
      }
    } catch (error) {
      this.logger.error('Connectivity check failed', String(error));
    } finally {
      this.running = false;
    }
  }

  private lossFault(controller: Controller) {
    return {
      siteId: controller.siteId,
      controllerId: controller.id,
      faultType: FaultType.COMMUNICATION_LOSS,
    };
  }

  private logTransition(tx: Tx, c: Controller, eventType: EventType, value: string, at: Date) {
    return tx.equipmentEvent.create({
      data: {
        siteId: c.siteId,
        controllerId: c.id,
        eventType,
        previousValue: c.connectionState,
        currentValue: value,
        occurredAt: at,
        receivedAt: at,
      },
    });
  }
}

/** Serialises everything that changes one controller's state. */
export async function lockController(tx: Tx, id: string) {
  await tx.$queryRaw`SELECT 1 AS locked FROM "Controller" WHERE id = ${id}::uuid FOR UPDATE`;
  return tx.controller.findUniqueOrThrow({ where: { id } });
}
