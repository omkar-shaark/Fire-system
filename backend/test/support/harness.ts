import { createServer, Server } from 'node:net';
import { AddressInfo } from 'node:net';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { Test } from '@nestjs/testing';
import { Logger } from '@nestjs/common';
import { SiteRole } from '@prisma/client';
import Aedes from 'aedes';
import { connectAsync, MqttClient } from 'mqtt';
import request from 'supertest';
import { AppModule } from '../../src/app.module';
import { configureApp } from '../../src/app.setup';
import { importSite, SiteConfig } from '../../src/cli/site-config';
import { createUser } from '../../src/cli/users';
import { PrismaService } from '../../src/prisma/prisma.service';
import { testDatabaseUrl } from './env';

export const PASSWORD = 'correct-horse-battery';
export const STALE_SECONDS = 2;

export const demoConfig = (): SiteConfig =>
  JSON.parse(
    readFileSync(join(__dirname, '..', '..', 'prisma', 'config', 'demo-site.json'), 'utf8'),
  );

export function otherConfig(): SiteConfig {
  const config = demoConfig();
  config.tenant = { name: 'Other Client' };
  config.site = { name: 'Other Site' };
  config.controllers[0].hardwareIdentifier = 'FIRE-900';
  return config;
}

export class TestBroker {
  private readonly aedes = new Aedes();
  private server?: Server;
  port = 0;

  async start(port = 0) {
    this.server = createServer(this.aedes.handle);
    await new Promise<void>((done) => this.server!.listen(port, '127.0.0.1', done));
    this.port = (this.server.address() as AddressInfo).port;
  }

  async stop() {
    await new Promise<void>((done) => this.aedes.close(() => done()));
    await new Promise<void>((done) => this.server!.close(() => done()));
  }
}

export async function wipe(prisma: PrismaService) {
  await prisma.$executeRawUnsafe(
    'TRUNCATE "Tenant", "User", "AuditLog", "Session" RESTART IDENTITY CASCADE',
  );
}

export async function startApp(broker: TestBroker, env: Record<string, string> = {}) {
  Object.assign(process.env, {
    NODE_ENV: 'test',
    PORT: '0',
    DATABASE_URL: testDatabaseUrl(),
    AUTH_PROVIDER: 'local',
    JWT_SECRET: 'test-secret-test-secret-test-secret-test',
    MQTT_URL: `mqtt://127.0.0.1:${broker.port}`,
    MQTT_USERNAME: '',
    MQTT_PASSWORD: '',
    SIMULATION_ENABLED: 'true',
    CONTROLLER_STALE_TIMEOUT_SECONDS: String(STALE_SECONDS),
    DEMO_USER_PASSWORD: '',
    ...env,
  });
  const moduleRef = await Test.createTestingModule({ imports: [AppModule] }).compile();
  const app = moduleRef.createNestApplication<NestExpressApplication>();
  if (!process.env.TEST_LOGS) Logger.overrideLogger(false);
  configureApp(app);
  await app.listen(0, '127.0.0.1');
  await eventually(async () => {
    const health = await request(app.getHttpServer()).get('/health');
    expect(health.body.mqtt).toBe('up');
  });
  return app;
}

export async function seed(prisma: PrismaService) {
  await wipe(prisma);
  const site = await importSite(prisma, demoConfig());
  const other = await importSite(prisma, otherConfig());
  const base = { password: PASSWORD, role: SiteRole.CLIENT_VIEWER };
  await createUser(prisma, { ...base, userId: 'viewer', displayName: 'Viewer', siteId: site.id });
  await createUser(prisma, { ...base, userId: 'outsider', displayName: 'Out', siteId: other.id });
  return { site, other };
}

export async function login(app: NestExpressApplication, userId = 'viewer') {
  const agent = request.agent(app.getHttpServer());
  await agent.post('/api/v1/auth/login').send({ userId, password: PASSWORD }).expect(200);
  return agent;
}

/** Retries until the assertion passes: ingestion is asynchronous. */
export async function eventually<T>(check: () => Promise<T>, timeoutMs = 8000): Promise<T> {
  const deadline = Date.now() + timeoutMs;
  for (;;) {
    try {
      return await check();
    } catch (error) {
      if (Date.now() > deadline) throw error;
      await sleep(50);
    }
  }
}

export const sleep = (ms: number) => new Promise((done) => setTimeout(done, ms));

let sequence = 0;

/** A stand-in controller publishing over real MQTT. */
export class Device {
  private client!: MqttClient;

  constructor(
    private readonly site: { id: string; tenantId: string },
    private readonly hardwareId = 'FIRE-001',
  ) {}

  async connect(broker: TestBroker) {
    this.client = await connectAsync(`mqtt://127.0.0.1:${broker.port}`);
    return this;
  }

  close() {
    return this.client.endAsync();
  }

  topic(kind: string) {
    return `saark/v1/${this.site.tenantId}/${this.site.id}/fire/${this.hardwareId}/${kind}`;
  }

  message(overrides: Record<string, unknown> = {}) {
    sequence += 1;
    return {
      schemaVersion: 1,
      simulated: true,
      messageId: `T-${process.pid}-${sequence}`,
      controllerId: this.hardwareId,
      timestamp: new Date().toISOString(),
      ...overrides,
    };
  }

  async send(overrides: Record<string, unknown> = {}, kind = 'telemetry') {
    const message = this.message(overrides);
    await this.raw(this.topic(kind), JSON.stringify(message));
    return message;
  }

  raw(topic: string, payload: string) {
    return this.client.publishAsync(topic, payload, { qos: 1 });
  }
}

export const pump = (equipmentId: string, overrides: Record<string, unknown> = {}) => ({
  equipmentId,
  mode: 'AUTO',
  running: false,
  trip: false,
  ...overrides,
});

export const reading = (sensorId: string, value: unknown, unit = 'bar', quality = 'VALID') => ({
  sensorId,
  value,
  unit,
  quality,
});

export const ALL_EQUIPMENT = [
  'HYD-JP-01',
  'HYD-MP-01',
  'SPR-JP-01',
  'SPR-MP-01',
  'TER-BP-01',
  'DSL-01',
];

export const standby = () => ({
  measurements: [
    reading('HYD-P-UP', 8.2),
    reading('HYD-P-LOW', 8.4),
    reading('SPR-P-UP', 7.8),
    reading('SPR-P-LOW', 8.0),
    reading('DSL-BAT', 24.6, 'V'),
  ],
  equipment: ALL_EQUIPMENT.map((id) => pump(id)),
});
