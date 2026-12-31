import { envelope, snapshot } from './payloads.js';

/**
 * `state` scenarios repeat one condition until stopped.
 * `run` scenarios script their own sequence.
 */
export const SCENARIOS = {
  normal: { about: 'Standby: all pumps in AUTO and stopped', state: {} },
  'hydrant-running': {
    about: 'Main hydrant pump running',
    state: { pumps: { 'HYD-MP-01': { running: true } } },
  },
  'sprinkler-running': {
    about: 'Main sprinkler pump running',
    state: { pumps: { 'SPR-MP-01': { running: true } } },
  },
  'jockey-running': {
    about: 'Hydrant and sprinkler jockey pumps running',
    state: { pumps: { 'HYD-JP-01': { running: true }, 'SPR-JP-01': { running: true } } },
  },
  'booster-running': {
    about: 'Terrace booster pump running',
    state: { pumps: { 'TER-BP-01': { running: true } } },
  },
  'diesel-running': {
    about: 'Diesel equipment running',
    state: { pumps: { 'DSL-01': { running: true } } },
  },
  'pump-trip': {
    about: 'Main hydrant pump tripped',
    state: { pumps: { 'HYD-MP-01': { trip: true } } },
  },
  'power-fault': {
    about: 'Power fault on the main sprinkler pump',
    state: { faults: { 'SPR-MP-01/POWER_FAULT': true } },
  },
  'diesel-fault': {
    about: 'Diesel equipment fault',
    state: { faults: { 'DSL-01/DIESEL_FAULT': true } },
  },
  'invalid-pressure': {
    about: 'Hydrant upper zone sensor sends an unusable value',
    state: { sensors: { 'HYD-P-UP': { value: 'NaN' } } },
  },
  'missing-battery': {
    about: 'Battery voltage reported as unavailable',
    state: { sensors: { 'DSL-BAT': { value: null, quality: 'UNKNOWN' } } },
  },
  'communication-loss': {
    about: 'Reports once, then drops off the network',
    async run(device) {
      await device.publish(snapshot(device.id));
      await device.pause(3);
      await device.vanish();
      device.log('Connection dropped. The dashboard should now show OFFLINE and UNKNOWN.');
    },
  },
  reconnection: {
    about: 'Drops off for 15 seconds, then returns',
    async run(device) {
      await SCENARIOS['communication-loss'].run(device);
      await device.pause(15);
      await device.connect();
      device.log('Reconnected');
      await device.repeat({});
    },
  },
  duplicate: {
    about: 'The same trip message delivered three times',
    async run(device) {
      const message = snapshot(device.id, { pumps: { 'HYD-MP-01': { trip: true } } });
      for (let i = 0; i < 3; i += 1) await device.publish(message);
      device.log(`Sent ${message.messageId} three times. One trip event should appear.`);
    },
  },
  'out-of-order': {
    about: 'A current message followed by two delayed ones',
    async run(device) {
      const minutesAgo = (minutes) => new Date(Date.now() - minutes * 60000);
      await device.publish(snapshot(device.id));
      for (const minutes of [10, 20]) {
        const pumps = { 'SPR-MP-01': { running: true } };
        await device.publish(snapshot(device.id, { pumps, at: minutesAgo(minutes) }));
      }
      device.log('Sprinkler pump must still show STOPPED; the old readings go to history only.');
    },
  },
  'running-with-fault': {
    about: 'Main hydrant pump running while tripped, with a power fault',
    state: {
      pumps: { 'HYD-MP-01': { running: true, trip: true } },
      faults: { 'HYD-MP-01/POWER_FAULT': true },
    },
  },
  history: {
    about: 'Extra: backfills chart history (use --hours, default 24, at most 160)',
    async run(device, { hours }) {
      const stepMinutes = hours <= 24 ? 5 : 30;
      const start = Date.now() - hours * 3600_000;
      let sent = 0;
      for (let at = start; at < Date.now(); at += stepMinutes * 60000) {
        await device.publish(snapshot(device.id, { at: new Date(at) }), 'telemetry', true);
        sent += 1;
      }
      device.log(`Sent ${sent} backdated messages covering ${hours} hours`);
      await device.publish(envelope(device.id), 'heartbeat');
    },
  },
};
