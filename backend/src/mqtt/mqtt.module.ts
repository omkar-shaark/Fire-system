import { Module } from '@nestjs/common';
import { AdapterRegistry } from './adapters/adapter-registry';
import { IngestionService } from './ingestion.service';
import { MqttService } from './mqtt.service';

@Module({ providers: [AdapterRegistry, IngestionService, MqttService] })
export class MqttModule {}
