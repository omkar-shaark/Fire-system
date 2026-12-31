import { Controller, Get, Res } from '@nestjs/common';
import type { Response } from 'express';
import { Public } from '../auth/guards';
import { APP_VERSION } from '../common/app-config';
import { BrokerState } from '../mqtt/broker-state';
import { PrismaService } from '../prisma/prisma.service';

@Public()
@Controller('health')
export class HealthController {
  constructor(
    private readonly prisma: PrismaService,
    private readonly broker: BrokerState,
  ) {}

  /** 503 only without a database: the app still serves history with no broker. */
  @Get()
  async health(@Res({ passthrough: true }) response: Response) {
    const database = await this.prisma.$queryRaw`SELECT 1`.then(
      () => true,
      () => false,
    );
    const mqtt = this.broker.connectedSince !== null;
    if (!database) response.status(503);
    return {
      status: database && mqtt ? 'ok' : database ? 'degraded' : 'down',
      version: APP_VERSION,
      database: database ? 'up' : 'down',
      mqtt: mqtt ? 'up' : 'down',
    };
  }
}
