import { Global, Module } from '@nestjs/common';
import { AuthModule } from './auth/auth.module';
import { AppConfigModule } from './common/app-config';
import { ConnectivityService } from './controllers/connectivity.service';
import { EquipmentController } from './equipment/equipment.controller';
import { EventsController } from './events/events.controller';
import { FaultLifecycleService } from './faults/fault-lifecycle.service';
import { FaultsController } from './faults/faults.controller';
import { HealthController } from './health/health.controller';
import { LiveBus } from './live/live-bus';
import { LiveController } from './live/live.controller';
import { BrokerState } from './mqtt/broker-state';
import { MqttModule } from './mqtt/mqtt.module';
import { PrismaModule } from './prisma/prisma.service';
import { DashboardService } from './sites/dashboard.service';
import { SitesController } from './sites/sites.controller';
import { RetentionService } from './telemetry/retention.service';
import { TelemetryController } from './telemetry/telemetry.controller';
import { UsersController } from './users/users.controller';
import { UsersService } from './users/users.service';

const shared = [
  LiveBus,
  BrokerState,
  FaultLifecycleService,
  ConnectivityService,
  DashboardService,
  UsersService,
];

/** State shared by the ingestion side (writes) and the API side (reads). */
@Global()
@Module({ providers: shared, exports: shared })
export class MonitoringModule {}

@Module({
  imports: [AppConfigModule, PrismaModule, AuthModule, MonitoringModule, MqttModule],
  controllers: [
    HealthController,
    UsersController,
    SitesController,
    EquipmentController,
    TelemetryController,
    EventsController,
    FaultsController,
    LiveController,
  ],
  providers: [RetentionService],
})
export class AppModule {}
