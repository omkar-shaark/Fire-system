import type { NestExpressApplication } from '@nestjs/platform-express';
import * as jwt from 'jsonwebtoken';
import request from 'supertest';
import { updateAccount } from '../src/cli/users';
import { PrismaService } from '../src/prisma/prisma.service';
import { login, PASSWORD, seed, startApp, TestBroker } from './support/harness';

describe('authentication and authorization', () => {
  const broker = new TestBroker();
  let app: NestExpressApplication;
  let prisma: PrismaService;
  let siteId: string;
  let otherSiteId: string;
  const server = () => app.getHttpServer();

  beforeAll(async () => {
    await broker.start();
    app = await startApp(broker);
    prisma = app.get(PrismaService);
  });
  beforeEach(async () => {
    const seeded = await seed(prisma);
    siteId = seeded.site.id;
    otherSiteId = seeded.other.id;
  });
  afterAll(async () => {
    await app.close();
    await broker.stop();
  });

  it('signs in with valid credentials, using a cookie scripts cannot read', async () => {
    const response = await request(server())
      .post('/api/v1/auth/login')
      .send({ userId: 'viewer', password: PASSWORD })
      .expect(200);
    const cookie = response.headers['set-cookie'][0];
    expect(cookie).toContain('HttpOnly');
    expect(cookie).toContain('SameSite=Strict');
    expect(response.body.accessToken).toBeUndefined();
  });

  it('stays signed in across requests, as after a browser refresh', async () => {
    const agent = await login(app);
    for (let i = 0; i < 2; i += 1) {
      const { body } = await agent.get('/api/v1/me').expect(200);
      expect(body).toMatchObject({ userId: 'viewer', readOnly: true });
      expect(body.sites).toEqual([
        expect.objectContaining({ id: siteId, role: 'CLIENT_VIEWER', timezone: 'Asia/Kolkata' }),
      ]);
    }
  });

  it('never returns or stores a readable password', async () => {
    const user = await prisma.user.findUniqueOrThrow({ where: { userId: 'viewer' } });
    expect(user.passwordHash).toMatch(/^\$argon2id\$/);
    const { text } = await (await login(app)).get('/api/v1/me');
    expect(text).not.toContain('argon2');
  });

  it('gives the same answer for a wrong password, unknown user and disabled account', async () => {
    await updateAccount(prisma, 'outsider', { active: false }, 'TEST');
    const attempts = [
      { userId: 'viewer', password: 'wrong-password' },
      { userId: 'nobody', password: PASSWORD },
      { userId: 'outsider', password: PASSWORD },
    ];
    const bodies = [];
    for (const attempt of attempts) {
      bodies.push(
        (await request(server()).post('/api/v1/auth/login').send(attempt).expect(401)).body,
      );
    }
    expect(new Set(bodies.map((body) => JSON.stringify(body))).size).toBe(1);
  });

  it('limits repeated failures, even once the right password is tried', async () => {
    const attempt = (password: string) =>
      request(server()).post('/api/v1/auth/login').send({ userId: 'limited', password });
    for (let i = 0; i < 5; i += 1) await attempt('wrong').expect(401);
    await attempt(PASSWORD).expect(429);
  });

  it('rejects malformed input and sign-in from another origin', async () => {
    const post = () => request(server()).post('/api/v1/auth/login');
    await post().send({ userId: 'viewer' }).expect(400);
    await post()
      .send({ userId: { $ne: '' }, password: 'x' })
      .expect(400);
    await post()
      .set('Origin', 'https://evil.example')
      .send({ userId: 'viewer', password: PASSWORD })
      .expect(403);
  });

  it('makes logout final, even for a copied token', async () => {
    const { body } = await request(server())
      .post('/api/v1/auth/login')
      .send({ userId: 'viewer', password: PASSWORD, tokenDelivery: 'bearer' })
      .expect(200);
    const bearer = `Bearer ${body.accessToken}`;
    await request(server()).get('/api/v1/me').set('Authorization', bearer).expect(200);
    await request(server()).post('/api/v1/auth/logout').set('Authorization', bearer).expect(204);
    await request(server()).get('/api/v1/me').set('Authorization', bearer).expect(401);
  });

  it('ends the session on expiry, revocation and password reset', async () => {
    const expired = await login(app);
    await prisma.session.updateMany({ data: { expiresAt: new Date(Date.now() - 1000) } });
    await expired.get('/api/v1/me').expect(401);

    const reset = await login(app);
    await updateAccount(prisma, 'viewer', { password: PASSWORD }, 'TEST');
    await reset.get('/api/v1/me').expect(401);

    const revoked = await login(app);
    await updateAccount(prisma, 'viewer', { active: false }, 'TEST');
    await revoked.get('/api/v1/me').expect(401);
  });

  it('rejects forged tokens', async () => {
    const user = await prisma.user.findUniqueOrThrow({ where: { userId: 'viewer' } });
    const claims = { sid: '33333333-3333-4333-8333-333333333333', sub: user.id };
    for (const token of [
      jwt.sign(claims, 'some-other-secret-some-other-secret-aa'),
      jwt.sign(claims, '', { algorithm: 'none' }),
      'garbage',
    ]) {
      await request(server()).get('/api/v1/me').set('Authorization', `Bearer ${token}`).expect(401);
    }
  });

  const sitePaths = ['dashboard', 'equipment', 'telemetry', 'events', 'faults', 'live'];

  it.each(sitePaths)('requires a session for /%s', async (path) => {
    await request(server()).get(`/api/v1/sites/${siteId}/${path}`).expect(401);
  });

  it.each(sitePaths)("hides another client's /%s", async (path) => {
    const agent = await login(app);
    await agent.get(`/api/v1/sites/${otherSiteId}/${path}`).expect(404);
    await agent.get(`/api/v1/sites/not-a-uuid/${path}`).expect(404);
  });

  it("hides another client's equipment, sensors and sites", async () => {
    const agent = await login(app);
    const theirs = await prisma.equipment.findFirstOrThrow({ where: { siteId: otherSiteId } });
    const sensor = await prisma.sensorPoint.findFirstOrThrow({ where: { siteId: otherSiteId } });
    await agent.get(`/api/v1/equipment/${theirs.id}`).expect(404);
    await agent.get(`/api/v1/sites/${siteId}/telemetry?sensorIds=${sensor.id}`).expect(404);
    const { body } = await agent.get(`/api/v1/sites/${siteId}/events?equipmentId=${theirs.id}`);
    expect(body.total).toBe(0);
    expect((await agent.get('/api/v1/sites')).body.data).toHaveLength(1);
  });

  it('removes access as soon as a membership is deactivated', async () => {
    const agent = await login(app);
    await prisma.siteMembership.updateMany({ where: { siteId }, data: { active: false } });
    await agent.get(`/api/v1/sites/${siteId}/dashboard`).expect(404);
  });

  it('exposes no write route besides sign-in and sign-out', () => {
    const router = app.getHttpAdapter().getInstance().router;
    const writes = router.stack
      .filter((layer: any) => layer.route)
      .flatMap((layer: any) =>
        Object.keys(layer.route.methods)
          .filter((method) => method !== 'get')
          .map((method) => `${method} ${layer.route.path}`),
      );
    expect(writes.sort()).toEqual(['post /api/v1/auth/login', 'post /api/v1/auth/logout']);
  });

  it('refuses writes from a signed-in viewer', async () => {
    const agent = await login(app);
    for (const method of ['post', 'put', 'patch', 'delete'] as const) {
      const { status } = await agent[method](`/api/v1/sites/${siteId}/dashboard`);
      expect(status).toBe(404);
    }
  });

  it('refuses to link records across tenants at the database level', async () => {
    const group = await prisma.equipmentGroup.findFirstOrThrow({ where: { siteId } });
    const controller = await prisma.controller.findFirstOrThrow({ where: { siteId: otherSiteId } });
    await expect(
      prisma.equipment.create({
        data: {
          siteId,
          groupId: group.id,
          controllerId: controller.id,
          equipmentIdentifier: 'CROSS',
          equipmentType: 'X',
          displayName: 'Cross-tenant',
        },
      }),
    ).rejects.toThrow(/Foreign key/i);
  });

  it('validates history queries', async () => {
    const agent = await login(app);
    const get = (query: string) => agent.get(`/api/v1/sites/${siteId}/${query}`);
    await get('events?pageSize=5000').expect(400);
    await get('events?from=not-a-date').expect(400);
    await get('events?from=2026-02-01T00:00:00Z&to=2026-01-01T00:00:00Z').expect(400);
    await get('telemetry?from=2020-01-01T00:00:00Z').expect(400);
    await get('events?unexpected=1').expect(400);
  });
});
