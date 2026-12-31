// Builds messages in the provisional contract (docs/DEVICE_DATA_CONTRACT.md).
// This is NOT the real controller protocol.
import { randomBytes } from 'node:crypto';

const run = randomBytes(3).toString('hex');
let sequence = 0;

export const PUMPS = ['HYD-JP-01', 'HYD-MP-01', 'SPR-JP-01', 'SPR-MP-01', 'TER-BP-01', 'DSL-01'];

const BASE = {
  'HYD-P-UP': [8.2, 'bar'],
  'HYD-P-LOW': [8.4, 'bar'],
  'SPR-P-UP': [7.8, 'bar'],
  'SPR-P-LOW': [8.0, 'bar'],
  'DSL-BAT': [24.6, 'V'],
};

/** A slow drift, so charts show a plausible line. Demonstration data only. */
function drift(base, at) {
  const minutes = at.getTime() / 60000;
  return Number((base + 0.15 * Math.sin(minutes / 37) + 0.06 * Math.sin(minutes / 5)).toFixed(2));
}

export function envelope(controllerId, at = new Date()) {
  sequence += 1;
  return {
    schemaVersion: 1,
    simulated: true,
    messageId: `SIM-${run}-${String(sequence).padStart(6, '0')}`,
    controllerId,
    timestamp: at.toISOString(),
  };
}

/**
 * A full snapshot. `pumps` overrides equipment by id, `sensors` overrides
 * measurements by id (null omits one), `faults` maps "ID/TYPE" to active.
 */
export function snapshot(
  controllerId,
  { pumps = {}, sensors = {}, faults = {}, at = new Date() } = {},
) {
  const signals = {
    ...Object.fromEntries(PUMPS.map((id) => [`${id}/POWER_FAULT`, false])),
    'DSL-01/DIESEL_FAULT': false,
    ...faults,
  };
  return {
    ...envelope(controllerId, at),
    measurements: Object.entries(BASE)
      .filter(([id]) => sensors[id] !== null)
      .map(([sensorId, [base, unit]]) => ({
        sensorId,
        value: drift(base, at),
        unit,
        quality: 'VALID',
        ...sensors[sensorId],
      })),
    equipment: PUMPS.map((equipmentId) => ({
      equipmentId,
      mode: 'AUTO',
      running: false,
      trip: false,
      ...pumps[equipmentId],
    })),
    faults: Object.entries(signals).map(([key, active]) => {
      const [equipmentId, type] = key.split('/');
      return { equipmentId, type, active };
    }),
  };
}
