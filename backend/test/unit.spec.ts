import { AppConfig } from '../src/common/app-config';
import { LoginLimiter } from '../src/auth/login-limiter';
import { utcOffsetMinutes } from '../src/common/timezone';
import { generatePassword } from '../src/cli/users';
import { NormalizedJsonV1Adapter } from '../src/mqtt/adapters/normalized-json-v1.adapter';
import { equipmentState, toEngineeringValue } from '../src/mqtt/ingestion.service';
import { stepFor } from '../src/telemetry/telemetry.controller';

const adapter = new NormalizedJsonV1Adapter();
const base = {
  schemaVersion: 1,
  messageId: 'M-1',
  controllerId: 'FIRE-001',
  timestamp: '2026-12-31T10:00:00Z',
};
const decode = (body: unknown, kind: 'telemetry' | 'status' = 'telemetry') =>
  adapter.decode(
    kind,
    Buffer.from(typeof body === 'string' ? body : JSON.stringify(body)),
    new Date(),
  );

describe('payload decoding', () => {
  it('turns missing equipment properties into UNKNOWN, never false or normal', () => {
    const { equipment } = decode({ ...base, equipment: [{ equipmentId: 'HYD-MP-01' }] });
    expect(equipment[0]).toMatchObject({ mode: 'UNKNOWN', running: 'UNKNOWN', trip: 'UNKNOWN' });
  });

  it.each([['NaN'], [null], ['8.2'], [undefined], [true]])(
    'treats a VALID claim with value %p as INVALID without a number',
    (value) => {
      const { measurements } = decode({
        ...base,
        measurements: [{ sensorId: 'HYD-P-UP', value, unit: 'bar', quality: 'VALID' }],
      });
      expect(measurements[0]).toMatchObject({ value: null, quality: 'INVALID' });
    },
  );

  it('does not trust a number that arrives without a quality', () => {
    const { measurements } = decode({
      ...base,
      measurements: [{ sensorId: 'HYD-P-UP', value: 8.2, unit: 'bar' }],
    });
    expect(measurements[0]).toMatchObject({ value: null, quality: 'UNKNOWN' });
  });

  it.each([
    ['not json', 'INVALID_JSON'],
    ['[]', 'INVALID_PAYLOAD'],
    [{ ...base, schemaVersion: 2 }, 'UNSUPPORTED_SCHEMA_VERSION'],
    [{ ...base, messageId: undefined }, 'INVALID_PAYLOAD'],
    [{ ...base, timestamp: '2026-12-31T10:00:00' }, 'INVALID_TIMESTAMP'],
    [{ ...base, timestamp: 'yesterday' }, 'INVALID_TIMESTAMP'],
    [{ ...base, equipment: {} }, 'INVALID_PAYLOAD'],
    [{ ...base, faults: [{ equipmentId: 'DSL-01', type: 'PUMP_TRIP' }] }, 'INVALID_PAYLOAD'],
  ])('rejects %j', (body, reason) => {
    expect(() => decode(body)).toThrow(reason);
  });
});

describe('engineering values', () => {
  const point = {
    engineeringUnit: 'bar',
    scaleFactor: 0.1,
    scaleOffset: -1,
    spanMin: 0,
    spanMax: 16,
  };
  const measurement = { sensorId: 'S', value: 92, unit: 'bar', quality: 'VALID' as const };

  it('applies scaling', () => {
    expect(toEngineeringValue(point, measurement).value).toBeCloseTo(8.2);
  });
  it('rejects readings outside the sensor span or in the wrong unit', () => {
    const invalid = { value: null, quality: 'INVALID' };
    expect(toEngineeringValue(point, { ...measurement, value: 900 })).toEqual(invalid);
    expect(toEngineeringValue(point, { ...measurement, value: 0 })).toEqual(invalid);
    expect(toEngineeringValue(point, { ...measurement, unit: 'psi' })).toEqual(invalid);
  });
});

describe('equipment state', () => {
  const report = {
    equipmentId: 'X',
    mode: 'AUTO',
    running: 'STOPPED',
    trip: 'INACTIVE',
    quality: 'VALID',
  } as const;

  it('reports UNSUPPORTED, not normal, where no trip contact exists', () => {
    expect(equipmentState({ tripSupported: false }, report).tripFeedback).toBe('UNSUPPORTED');
  });
  it('discards values the device itself marks as bad', () => {
    expect(equipmentState({ tripSupported: true }, { ...report, quality: 'INVALID' })).toEqual({
      operatingMode: 'UNKNOWN',
      runningFeedback: 'UNKNOWN',
      tripFeedback: 'UNKNOWN',
      quality: 'INVALID',
    });
  });
});

describe('configuration', () => {
  const production = {
    NODE_ENV: 'production',
    DATABASE_URL: 'postgresql://x',
    JWT_SECRET: 'x'.repeat(40),
    MQTT_URL: 'mqtts://broker',
    MQTT_USERNAME: 'backend',
    MQTT_PASSWORD: 'secret',
  };
  it('accepts a complete production setup', () => {
    expect(new AppConfig(production).isProduction).toBe(true);
  });
  it.each([
    ['JWT_SECRET', ''],
    ['JWT_SECRET', 'short'],
    ['DATABASE_URL', ''],
    ['MQTT_PASSWORD', ''],
    ['MQTT_URL', 'mqtt://broker'],
    ['SIMULATION_ENABLED', 'true'],
    ['DEMO_USER_PASSWORD', 'anything'],
  ])('refuses to start in production with %s=%p', (key, value) => {
    expect(() => new AppConfig({ ...production, [key]: value })).toThrow(key);
  });
});

describe('login limiter', () => {
  it('blocks after five failures and recovers when the window passes', () => {
    const limiter = new LoginLimiter();
    for (let i = 0; i < 5; i += 1) limiter.recordFailure('1.1.1.1', 'a', 0);
    expect(() => limiter.assertAllowed('1.1.1.1', 'A', 1000)).toThrow('Too many');
    expect(() => limiter.assertAllowed('2.2.2.2', 'a', 1000)).not.toThrow();
    expect(() => limiter.assertAllowed('1.1.1.1', 'a', 16 * 60_000)).not.toThrow();
  });
});

it('keeps charts to a bounded number of points', () => {
  const day = 86_400_000;
  expect([1, 7, 30, 366].map((days) => stepFor(days * day))).toEqual([300, 1800, 7200, 86400]);
});

it('generates distinct passwords long enough to be accepted', () => {
  expect(generatePassword()).toMatch(/^\w{5}-\w{5}-\w{5}$/);
  expect(generatePassword()).not.toBe(generatePassword());
});

it('knows site time zone offsets', () => {
  expect(utcOffsetMinutes('Asia/Kolkata')).toBe(330);
  expect(utcOffsetMinutes('UTC')).toBe(0);
  expect(utcOffsetMinutes('America/New_York', new Date('2026-01-01'))).toBe(-300);
  expect(() => utcOffsetMinutes('Asia/Nowhere')).toThrow();
});
