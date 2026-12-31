import { Injectable, Logger, OnApplicationBootstrap, OnModuleDestroy } from '@nestjs/common';
import { AppConfig } from '../common/app-config';
import { PrismaService } from '../prisma/prisma.service';

const HOUR_MS = 3600_000;

/** Prunes old telemetry and bookkeeping rows. Events and faults are kept. */
@Injectable()
export class RetentionService implements OnApplicationBootstrap, OnModuleDestroy {
  private readonly logger = new Logger(RetentionService.name);
  private timer?: NodeJS.Timeout;

  constructor(
    private readonly prisma: PrismaService,
    private readonly config: AppConfig,
  ) {}

  onApplicationBootstrap() {
    void this.prune();
    this.timer = setInterval(() => void this.prune(), 6 * HOUR_MS);
  }

  onModuleDestroy() {
    clearInterval(this.timer);
  }

  async prune(now = Date.now()) {
    try {
      if (this.config.retentionDays > 0) {
        const before = new Date(now - this.config.retentionDays * 24 * HOUR_MS);
        const { count } = await this.prisma.telemetryReading.deleteMany({
          where: { sourceTimestamp: { lt: before } },
        });
        if (count) this.logger.log(`Pruned ${count} telemetry readings`);
      }
      // Must outlive the oldest message still accepted, or replays slip through.
      const oldestReplay = new Date(now - (this.config.maxMessageAgeHours + 24) * HOUR_MS);
      await this.prisma.processedMessage.deleteMany({
        where: { receivedAt: { lt: oldestReplay } },
      });
      await this.prisma.session.deleteMany({
        where: { expiresAt: { lt: new Date(now - 24 * HOUR_MS) } },
      });
    } catch (error) {
      this.logger.error('Pruning failed', String(error));
    }
  }
}
