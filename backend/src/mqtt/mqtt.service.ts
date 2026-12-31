import { Injectable, Logger, OnApplicationBootstrap, OnApplicationShutdown } from '@nestjs/common';
import { readFileSync } from 'node:fs';
import { setTimeout as sleep } from 'node:timers/promises';
import { connect, IPublishPacket, MqttClient } from 'mqtt';
import { AppConfig } from '../common/app-config';
import { PrismaService } from '../prisma/prisma.service';
import { BrokerState } from './broker-state';
import { IngestionService } from './ingestion.service';

const TOPICS = ['telemetry', 'events', 'heartbeat', 'status'].map(
  (kind) => `saark/v1/+/+/fire/+/${kind}`,
);
const MAX_ATTEMPTS = 3;

/**
 * Subscribe-only broker connection. Nothing in this application publishes to
 * MQTT, so no code path exists that could command equipment.
 */
@Injectable()
export class MqttService implements OnApplicationBootstrap, OnApplicationShutdown {
  private readonly logger = new Logger(MqttService.name);
  private client?: MqttClient;
  private stopping = false;

  constructor(
    private readonly config: AppConfig,
    private readonly ingestion: IngestionService,
    private readonly prisma: PrismaService,
    private readonly broker: BrokerState,
  ) {}

  onApplicationBootstrap() {
    const client = connect(this.config.mqttUrl, {
      clientId: this.config.mqttClientId,
      username: this.config.mqttUsername,
      password: this.config.mqttPassword,
      ca: this.config.mqttCaFile ? readFileSync(this.config.mqttCaFile) : undefined,
      // A persistent session lets the broker queue messages while we restart.
      clean: false,
      reconnectPeriod: 2000,
      connectTimeout: 10000,
      resubscribe: false,
    });
    this.client = client;
    client.on('connect', () => {
      client.subscribe(TOPICS, { qos: 1 }, (error, granted) => {
        const refused = granted?.some((grant) => grant.qos > 2);
        if (error || refused) {
          this.logger.error('Broker refused the subscription', error?.message);
          return;
        }
        this.broker.connectedSince = new Date();
        this.logger.log('Connected to the MQTT broker');
      });
    });
    client.on('close', () => {
      if (this.broker.connectedSince) this.logger.warn('Lost the MQTT broker connection');
      this.broker.connectedSince = null;
    });
    client.on('error', (error) => this.logger.error(`MQTT error: ${error.message}`));

    // Runs one message at a time and acknowledges only after the database
    // commit, so a crash in between leads to redelivery instead of data loss.
    client.handleMessage = (packet, done) => {
      void this.process(packet as IPublishPacket).finally(() => {
        if (!this.stopping) done();
      });
    };
  }

  async onApplicationShutdown() {
    this.stopping = true;
    await this.client?.endAsync(true);
  }

  private async process(packet: IPublishPacket) {
    // Retained messages describe the past, not a live controller.
    if (packet.retain) return;
    const payload = Buffer.from(packet.payload);
    const receivedAt = new Date();
    for (let attempt = 1; !this.stopping; attempt += 1) {
      try {
        await this.ingestion.ingest(packet.topic, payload, receivedAt);
        return;
      } catch (error) {
        const databaseUp = await this.prisma.$queryRaw`SELECT 1`.then(
          () => true,
          () => false,
        );
        this.logger.error(
          { msg: 'Could not store message', topic: packet.topic, attempt, databaseUp },
          error instanceof Error ? error.stack : String(error),
        );
        // With the database down, hold the message until it is back. With the
        // database up, one bad message must not block the ones behind it.
        if (databaseUp && attempt >= MAX_ATTEMPTS) return;
        await sleep(Math.min(1000 * attempt, 5000));
      }
    }
  }
}
