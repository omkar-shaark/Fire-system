import type { NestExpressApplication } from '@nestjs/platform-express';
import { FaultType } from '@prisma/client';
import { AddressInfo } from 'node:net';
import { updateAccount } from '../src/cli/users';
import { PrismaService } from '../src/prisma/prisma.service';
import {
  ALL_EQUIPMENT,
  demoConfig,
  Device,
  eventually,
  login,
  PASSWORD,
  pump,
  reading,
  seed,
  sleep,
  STALE_SECONDS,
  standby,
  startApp,
  TestBroker,
} from './support/harness';

const ago = (seconds: number) => new Date(Date.now() - seconds * 1000).toISOString();

describe('MQTT to API pipeline', () => {
  const broker = new TestBroker();
  let app: NestExpressApplication;
  let prisma: PrismaService;
  let device: Device;
  let site: { id: string; tenantId: string };
  let other: { id: string; tenantId: string };
  let agent: Awaited<ReturnType<typeof login>>;

  beforeAll(async () => {
    await broker.start();
    app = await startApp(broker);
    prisma = app.get(PrismaService);
  });
  beforeEach(async () => {
    ({ site, other } = await seed(prisma));
    device = await new Device(site).connect(broker);
    agent = await login(app);
  });
  afterEach(() => device.close());
  afterAll(async () => {
    await app.close();
    await broker.stop();
  });

  const get = async (path: string) =>
    (await agent.get(`/api/v1/sites/${site.id}/${path}`).expect(200)).body;
  const dashboard = () => get('dashboard');
  const equipment = async (id: string) =>
    (await get('equipment')).data.find((item: any) => item.equipmentIdentifier === id);
  const sensor = async (id: string) =>
    (await dashboard()).groups
      .flatMap((group: any) => group.sensors)
      .find((item: any) => item.sensorIdentifier === id);
  const events = async (query = '') => (await get(`events?pageSize=100${query}`)).data;
  const eventTypes = async () => (await events()).map((event: any) => event.eventType);

  /** Sends a heartbeat and waits for it, so everything sent before is processed. */
  const settle = async () => {
    const { messageId } = await device.send({}, 'heartbeat');
    await eventually(async () => {
      expect(await prisma.processedMessage.count({ where: { messageId } })).toBe(1);
    });
  };

  it('shows nothing as healthy before a controller has ever reported', async () => {
    const body = await dashboard();
    expect(body.summary).toMatchObject({ equipment: 6, running: 0, activeFaults: 0, offline: 6 });
    for (const item of body.groups.flatMap((group: any) => group.equipment)) {
      expect(item.current).toEqual({ mode: 'UNKNOWN', running: 'UNKNOWN', trip: 'UNKNOWN' });
      expect(item.lastKnown).toBeNull();
    }
  });

  it('shows all equipment and measurements after a normal message', async () => {
    await device.send(standby());
    await settle();
    const body = await dashboard();
    expect(body.simulation).toBe(true);
    expect(body.groups.map((group: any) => group.type)).toEqual([
      'HYDRANT',
      'SPRINKLER',
      'TERRACE_BOOSTER',
      'DIESEL',
    ]);
    expect(body.summary).toMatchObject({ equipment: 6, running: 0, activeFaults: 0, offline: 0 });
    const sensors = body.groups.flatMap((group: any) => group.sensors);
    expect(sensors.map((s: any) => [s.sensorIdentifier, s.value, s.unit])).toEqual([
      ['HYD-P-UP', 8.2, 'bar'],
      ['HYD-P-LOW', 8.4, 'bar'],
      ['SPR-P-UP', 7.8, 'bar'],
      ['SPR-P-LOW', 8, 'bar'],
      ['DSL-BAT', 24.6, 'V'],
    ]);
  });

  it('tracks running feedback and mode independently and logs each change', async () => {
    await device.send(standby());
    await device.send({ equipment: [pump('HYD-MP-01', { running: true })] });
    await settle();
    expect((await equipment('HYD-MP-01')).current).toMatchObject({
      mode: 'AUTO',
      running: 'RUNNING',
    });
    expect((await dashboard()).summary.running).toBe(1);

    await device.send({ equipment: [pump('HYD-MP-01', { mode: 'OFF' })] });
    await settle();
    expect((await equipment('HYD-MP-01')).current).toMatchObject({
      mode: 'OFF',
      running: 'STOPPED',
    });
    const log = await events();
    expect(log.map((e: any) => [e.eventType, e.previousValue, e.currentValue])).toEqual(
      expect.arrayContaining([
        ['PUMP_RUNNING', 'STOPPED', 'RUNNING'],
        ['PUMP_STOPPED', 'RUNNING', 'STOPPED'],
        ['MODE_CHANGED', 'AUTO', 'OFF'],
      ]),
    );
    expect((await dashboard()).summary.activeFaults).toBe(0);
  });

  it('still logs a stop that happens across a gap of unknown feedback', async () => {
    await device.send({ equipment: [pump('HYD-MP-01', { running: true })] });
    await device.send({ equipment: [{ equipmentId: 'HYD-MP-01', mode: 'AUTO' }] });
    await settle();
    expect((await equipment('HYD-MP-01')).current.running).toBe('UNKNOWN');
    await device.send({ equipment: [pump('HYD-MP-01')] });
    await settle();
    expect(await eventTypes()).toContain('PUMP_STOPPED');
  });

  it('runs a trip through its lifecycle with counts that agree everywhere', async () => {
    await device.send(standby());
    // Running and tripped at once: both are reported, neither implies the other.
    await device.send({ equipment: [pump('HYD-MP-01', { running: true, trip: true })] });
    await settle();
    const tripped = await dashboard();
    const faults = await get('faults?status=ACTIVE');
    expect(tripped.summary).toMatchObject({ running: 1, activeFaults: 1 });
    expect(tripped.groups[0].activeFaults).toBe(1);
    expect(faults.total).toBe(1);
    expect(faults.activeSummary.total).toBe(1);
    expect(faults.activeSummary.groups[0].active).toBe(1);
    expect(faults.data[0]).toMatchObject({ faultType: 'PUMP_TRIP', affected: 'Hydrant Pump' });

    await device.send({ equipment: [{ equipmentId: 'HYD-MP-01', mode: 'AUTO', running: false }] });
    await settle();
    expect((await dashboard()).summary.activeFaults).toBe(1); // trip not mentioned: still open

    await device.send({ equipment: [pump('HYD-MP-01')] });
    await settle();
    expect((await dashboard()).summary.activeFaults).toBe(0);
    const cleared = await get('faults?status=CLEARED');
    expect(cleared.data[0].clearedAt).not.toBeNull();
    expect(await eventTypes()).toEqual(expect.arrayContaining(['TRIP_REPORTED', 'FAULT_CLEARED']));
  });

  it('handles power and diesel faults', async () => {
    const report = (type: string, active: unknown) => ({
      faults: [{ equipmentId: 'DSL-01', type, active }],
    });
    await device.send(report('DIESEL_FAULT', true), 'events');
    await device.send(report('POWER_FAULT', true), 'events');
    await settle();
    expect((await dashboard()).groups[3].activeFaults).toBe(2);
    expect((await equipment('DSL-01')).faultSignals).toEqual([
      { faultType: 'POWER_FAULT', state: 'ACTIVE' },
      { faultType: 'DIESEL_FAULT', state: 'ACTIVE' },
    ]);
    await device.send(report('DIESEL_FAULT', null), 'events');
    await device.send(report('POWER_FAULT', false), 'events');
    await settle();
    const remaining = (await get('faults?status=ACTIVE')).data;
    expect(remaining.map((fault: any) => fault.faultType)).toEqual(['DIESEL_FAULT']);
  });

  it('shows invalid, wrong-unit and missing readings as unavailable, never zero', async () => {
    await device.send(standby());
    await device.send({
      measurements: [
        reading('HYD-P-UP', 'NaN'),
        reading('HYD-P-LOW', 120, 'psi'),
        reading('DSL-BAT', null, 'V', 'UNKNOWN'),
      ],
    });
    await settle();
    expect(await sensor('HYD-P-UP')).toMatchObject({
      value: null,
      quality: 'INVALID',
      lastValidValue: 8.2,
    });
    expect(await sensor('HYD-P-LOW')).toMatchObject({ value: null, quality: 'INVALID' });
    expect(await sensor('DSL-BAT')).toMatchObject({ value: null, quality: 'UNKNOWN' });
    expect((await dashboard()).groups[0].activeFaults).toBe(2);
    const reported = (await events('&type=FAULT_REPORTED')).map((event: any) => event.source);
    expect(reported.sort()).toEqual(['Hydrant Lower Zone Pressure', 'Hydrant Upper Zone Pressure']);
    expect(JSON.stringify(await dashboard())).not.toMatch(/NaN|Infinity|undefined/);

    await device.send({ measurements: [reading('HYD-P-UP', 8.1), reading('HYD-P-LOW', 8.3)] });
    await settle();
    expect((await dashboard()).summary.activeFaults).toBe(0);
  });

  it('raises pressure faults only once limits are approved', async () => {
    const point = {
      controllerId_sensorIdentifier: { controllerId: '', sensorIdentifier: 'HYD-P-UP' },
    };
    point.controllerId_sensorIdentifier.controllerId = (
      await prisma.controller.findUniqueOrThrow({ where: { hardwareIdentifier: 'FIRE-001' } })
    ).id;
    await prisma.sensorPoint.update({ where: point, data: { lowLimit: 5 } });
    await device.send({ measurements: [reading('HYD-P-UP', 1)] });
    await settle();
    expect((await dashboard()).summary.activeFaults).toBe(0);

    await prisma.sensorPoint.update({ where: point, data: { limitsApprovedBy: 'Engineer' } });
    await device.send({ measurements: [reading('HYD-P-UP', 1)] });
    await settle();
    expect((await get('faults')).data[0].faultType).toBe('PRESSURE_FAULT');
  });

  it('applies a repeated message once', async () => {
    const message = device.message({
      ...standby(),
      equipment: [pump('HYD-MP-01', { running: true, trip: true })],
    });
    for (let i = 0; i < 3; i += 1) {
      await device.raw(device.topic('telemetry'), JSON.stringify(message));
    }
    await settle();
    expect(await prisma.telemetryReading.count()).toBe(5);
    expect(await prisma.faultEvent.count()).toBe(1);
    expect((await eventTypes()).sort()).toEqual([
      'CONTROLLER_CONNECTED',
      'PUMP_RUNNING',
      'TRIP_REPORTED',
    ]);
  });

  it('keeps delayed data in history without disturbing the current state', async () => {
    await device.send(standby());
    await device.send({
      timestamp: ago(3600),
      measurements: [reading('HYD-P-UP', 3.3)],
      equipment: [pump('HYD-MP-01', { running: true, trip: true })],
    });
    await device.send({
      timestamp: ago(3590),
      equipment: [pump('HYD-MP-01', { running: true, trip: true })],
    });
    await settle();
    expect((await sensor('HYD-P-UP')).value).toBe(8.2);
    expect((await equipment('HYD-MP-01')).current).toMatchObject({
      running: 'STOPPED',
      trip: 'INACTIVE',
    });
    expect((await dashboard()).summary.activeFaults).toBe(0);
    expect(await prisma.telemetryReading.count({ where: { numericValue: 3.3 } })).toBe(1);
    // The trip is not lost: it is logged once, marked as late.
    const late = (await events()).filter((event: any) => event.late);
    expect(late).toHaveLength(1);
    expect(late[0].eventType).toBe('TRIP_REPORTED');
  });

  it('does not call a controller online because of an old backlog', async () => {
    const { messageId } = await device.send({ timestamp: ago(600), ...standby() });
    await eventually(async () =>
      expect(await prisma.processedMessage.count({ where: { messageId } })).toBe(1),
    );
    const body = await dashboard();
    expect(body.controllers[0].connectivity).toBe('NEVER_SEEN');
    expect(body.summary.offline).toBe(6);
    expect((await sensor('HYD-P-UP')).quality).toBe('STALE');
  });

  it('rejects messages that are malformed, misattributed or badly timed', async () => {
    const body = standby();
    await device.raw(device.topic('telemetry'), '{oops');
    await device.send({ ...body, timestamp: ago(-3600) });
    await device.send({ ...body, timestamp: ago(30 * 86400) });
    await device.send({ ...body, controllerId: 'FIRE-900' });
    await device.send({ ...body, simulated: false });
    const wrongTopics = [
      device.topic('telemetry').replace('FIRE-001', 'FIRE-404'),
      device.topic('telemetry').replace(site.id, other.id),
      device.topic('telemetry').replace(site.tenantId, other.tenantId),
    ];
    for (const topic of wrongTopics) {
      await device.raw(topic, JSON.stringify(device.message(body)));
    }
    await settle();
    expect(await prisma.telemetryReading.count()).toBe(0);
    expect(await prisma.equipmentStatus.count()).toBe(0);
  });

  it('ignores unknown equipment and sensors but keeps the rest of the message', async () => {
    await device.send({
      measurements: [reading('NOPE', 1), reading('HYD-P-UP', 8)],
      equipment: [pump('NOPE'), pump('HYD-MP-01')],
    });
    await settle();
    expect((await sensor('HYD-P-UP')).value).toBe(8);
    expect(await prisma.equipmentStatus.count()).toBe(1);
  });

  it('goes unknown, not stopped, on communication loss and keeps the open fault', async () => {
    await device.send({
      ...standby(),
      equipment: ALL_EQUIPMENT.map((id) => pump(id, { trip: id === 'HYD-MP-01' })),
    });
    await settle();
    const lost = await eventually(async () => {
      const body = await dashboard();
      expect(body.controllers[0].connectivity).toBe('OFFLINE');
      return body;
    });
    expect(lost.summary).toMatchObject({ running: 0, offline: 6, activeFaults: 2, siteFaults: 1 });
    expect(lost.siteFaults[0].faultType).toBe('COMMUNICATION_LOSS');
    const item = await equipment('HYD-MP-01');
    expect(item).toMatchObject({
      quality: 'STALE',
      current: { mode: 'UNKNOWN', running: 'UNKNOWN', trip: 'UNKNOWN' },
      lastKnown: { mode: 'AUTO', running: 'STOPPED', trip: 'ACTIVE' },
    });
    expect(item.activeFaults).toHaveLength(1);
    expect(await sensor('HYD-P-UP')).toMatchObject({
      value: null,
      quality: 'STALE',
      lastValidValue: 8.2,
    });

    // A heartbeat alone proves connection, not that the trip has gone.
    await device.send({}, 'heartbeat');
    await settle();
    const back = await dashboard();
    expect(back.controllers[0].connectivity).toBe('ONLINE');
    expect((await get('faults?status=ACTIVE')).data.map((f: any) => f.faultType)).toEqual([
      FaultType.PUMP_TRIP,
    ]);
    expect(await eventTypes()).toEqual(
      expect.arrayContaining(['CONTROLLER_DISCONNECTED', 'CONTROLLER_CONNECTED']),
    );
  });

  it('marks a controller offline at once on its last-will message', async () => {
    await device.send(standby());
    await settle();
    const will = { schemaVersion: 1, controllerId: 'FIRE-001', simulated: true, state: 'OFFLINE' };
    await device.raw(device.topic('status'), JSON.stringify(will));
    await eventually(async () =>
      expect((await dashboard()).controllers[0].connectivity).toBe('OFFLINE'),
    );
  });

  it('serves averaged series and paged raw history', async () => {
    const now = Math.floor(Date.now() / 60000) * 60000;
    for (const [minutes, value] of [
      [120, 8],
      [60, 6],
      [60, 10],
    ]) {
      await device.send({
        timestamp: new Date(now - minutes * 60000).toISOString(),
        measurements: [reading('HYD-P-UP', value)],
      });
    }
    await settle();
    const id = (await sensor('HYD-P-UP')).id;
    const series = await get(`telemetry?sensorIds=${id}`);
    expect(series.stepSeconds).toBe(300);
    expect(series.series).toHaveLength(1);
    expect(series.series[0].points).toMatchObject([
      { avg: 8, min: 8, max: 8 },
      { avg: 8, min: 6, max: 10 },
    ]);
    const raw = await get(`telemetry?view=raw&sensorIds=${id}&pageSize=2&page=2`);
    expect(raw).toMatchObject({ total: 3, page: 2, data: [{ value: 8, quality: 'VALID' }] });
    const empty = await get(
      `telemetry?sensorIds=${id}&from=2026-01-01T00:00:00Z&to=2026-01-02T00:00:00Z`,
    );
    expect(empty.series[0].points).toEqual([]);
  });

  it('filters and pages events', async () => {
    await device.send({ equipment: ALL_EQUIPMENT.map((id) => pump(id, { running: true })) });
    await settle();
    const page = await get('events?type=PUMP_RUNNING&pageSize=4&page=2');
    expect(page).toMatchObject({ total: 6, page: 2 });
    expect(page.data).toHaveLength(2);
    const { id } = await equipment('TER-BP-01');
    expect(await events(`&equipmentId=${id}`)).toHaveLength(1);
    const detail = (await agent.get(`/api/v1/equipment/${id}`).expect(200)).body;
    expect(detail).toMatchObject({
      group: { type: 'TERRACE_BOOSTER' },
      current: { running: 'RUNNING' },
    });
    expect(detail.recentEvents).toHaveLength(1);
  });

  describe('live stream', () => {
    async function open() {
      const { port } = app.getHttpServer().address() as AddressInfo;
      const origin = `http://127.0.0.1:${port}`;
      const signIn = await fetch(`${origin}/api/v1/auth/login`, {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ userId: 'viewer', password: PASSWORD }),
      });
      const abort = new AbortController();
      const response = await fetch(`${origin}/api/v1/sites/${site.id}/live`, {
        headers: { cookie: signIn.headers.get('set-cookie')!.split(';')[0] },
        signal: abort.signal,
      });
      const received: { type: string; data: any }[] = [];
      let ended = false;
      void (async () => {
        let buffer = '';
        const decoder = new TextDecoder();
        try {
          for await (const chunk of response.body as any) {
            buffer += decoder.decode(chunk, { stream: true });
            const blocks = buffer.split('\n\n');
            buffer = blocks.pop()!;
            for (const block of blocks) {
              const type = /^event: (.*)$/m.exec(block)?.[1];
              const data = /^data: (.*)$/m.exec(block)?.[1];
              if (type && data) received.push({ type, data: JSON.parse(data) });
            }
          }
        } catch {
          // aborted by the test
        }
        ended = true;
      })();
      return { response, received, close: () => abort.abort(), ended: () => ended };
    }

    it('sends a snapshot first, then one for each change', async () => {
      const stream = await open();
      expect(stream.response.headers.get('content-type')).toContain('text/event-stream');
      await eventually(async () => expect(stream.received[0]?.type).toBe('snapshot'));
      await device.send({ equipment: [pump('SPR-MP-01', { running: true })] });
      await eventually(async () => {
        expect(stream.received.at(-1)!.data.summary.running).toBe(1);
      }, 2500);
      stream.close();
    });

    it('ends when the account is revoked', async () => {
      const stream = await open();
      await eventually(async () => expect(stream.received).toHaveLength(1));
      await updateAccount(prisma, 'viewer', { active: false }, 'TEST');
      await eventually(async () => {
        expect(stream.received.at(-1)!.type).toBe('session-expired');
        expect(stream.ended()).toBe(true);
      });
    });
  });
});

describe('restarts and outages', () => {
  it('receives what was sent while the backend was down', async () => {
    const broker = new TestBroker();
    await broker.start();
    let app = await startApp(broker);
    const { site } = await seed(app.get(PrismaService));
    const device = await new Device(site).connect(broker);
    await device.send(standby());
    await eventually(async () =>
      expect(await app.get(PrismaService).telemetryReading.count()).toBe(5),
    );
    await app.close();

    await device.send({ equipment: [pump('HYD-MP-01', { trip: true })] });
    app = await startApp(broker);
    const prisma = app.get(PrismaService);
    await eventually(async () => expect(await prisma.faultEvent.count()).toBe(1));
    expect(await prisma.telemetryReading.count()).toBe(5);

    await device.close();
    await app.close();
    await broker.stop();
  });

  it('does not blame controllers while the broker itself is unreachable', async () => {
    const broker = new TestBroker();
    await broker.start();
    const app = await startApp(broker);
    const prisma = app.get(PrismaService);
    const { site } = await seed(prisma);
    const device = await new Device(site).connect(broker);
    const agent = await login(app);
    await device.send(standby());
    await eventually(async () => expect(await prisma.telemetryReading.count()).toBe(5));
    await device.close();
    await broker.stop();
    await sleep(STALE_SECONDS * 1000 + 1500);
    const { body } = await agent.get(`/api/v1/sites/${site.id}/dashboard`).expect(200);
    expect(body.ingestion.brokerConnected).toBe(false);
    expect(body.controllers[0].connectivity).toBe('UNKNOWN');
    expect(body.summary).toMatchObject({ offline: 6, activeFaults: 0 });
    await app.close();
  });

  it('refuses simulated data when simulation is off', async () => {
    const broker = new TestBroker();
    await broker.start();
    const app = await startApp(broker, { SIMULATION_ENABLED: 'false' });
    const prisma = app.get(PrismaService);
    const { site } = await seed(prisma);
    const device = await new Device(site).connect(broker);
    await device.send(standby());
    await sleep(700);
    expect(await prisma.telemetryReading.count()).toBe(0);
    await device.close();
    await app.close();
    await broker.stop();
  });

  it('imports a site twice without duplicating anything', async () => {
    const broker = new TestBroker();
    await broker.start();
    const app = await startApp(broker);
    const prisma = app.get(PrismaService);
    await seed(prisma);
    const before = await prisma.equipment.findMany({ orderBy: { id: 'asc' } });
    const { importSite } = await import('../src/cli/site-config');
    await importSite(prisma, demoConfig());
    expect(await prisma.equipment.findMany({ orderBy: { id: 'asc' } })).toEqual(before);
    await app.close();
    await broker.stop();
  });
});
