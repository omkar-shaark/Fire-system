import assert from 'node:assert/strict';
import { test } from 'node:test';
import { assertLocal } from '../src/device.js';
import { PUMPS, snapshot } from '../src/payloads.js';
import { SCENARIOS } from '../src/scenarios.js';

test('refuses remote brokers and non-development environments', () => {
  assert.doesNotThrow(() => assertLocal('mqtt://localhost:1883', 'development'));
  assert.throws(
    () => assertLocal('mqtts://fire.saarkerp.cloud:8883', 'development'),
    /local broker/,
  );
  assert.throws(() => assertLocal('mqtt://localhost:1883', 'production'), /production/);
});

test('always marks data as simulated and gives each message its own id', () => {
  const [a, b] = [snapshot('FIRE-001'), snapshot('FIRE-001')];
  assert.equal(a.simulated, true);
  assert.notEqual(a.messageId, b.messageId);
  assert.equal(a.equipment.length, PUMPS.length);
});

test('covers the sixteen required scenarios', () => {
  assert.equal(Object.keys(SCENARIOS).filter((name) => name !== 'history').length, 16);
});

test('a missing battery reading has no number', () => {
  const { measurements } = snapshot('FIRE-001', SCENARIOS['missing-battery'].state);
  assert.equal(measurements.find((m) => m.sensorId === 'DSL-BAT').value, null);
});
