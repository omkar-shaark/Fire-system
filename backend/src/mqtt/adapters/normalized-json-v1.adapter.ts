import {
  DataQuality,
  FaultType,
  OperatingMode,
  RunningFeedback,
  SignalState,
} from '@prisma/client';
import {
  HardwareAdapter,
  MessageRejected,
  NormalizedMessage,
  TopicKind,
} from './normalized-message';

type Json = Record<string, unknown>;

const MAX_PAYLOAD_BYTES = 256 * 1024;
const MAX_ITEMS = 500;
const REPORTABLE_FAULTS: FaultType[] = [FaultType.POWER_FAULT, FaultType.DIESEL_FAULT];

/**
 * The provisional JSON contract used by the simulator
 * (docs/DEVICE_DATA_CONTRACT.md). It is not the real hardware protocol.
 *
 * Rule throughout: anything absent or unrecognised becomes UNKNOWN. It never
 * becomes false, zero, stopped or healthy.
 */
export class NormalizedJsonV1Adapter implements HardwareAdapter {
  readonly id = 'saark-normalized-v1';

  decode(kind: TopicKind, payload: Buffer, receivedAt: Date): NormalizedMessage {
    if (payload.length > MAX_PAYLOAD_BYTES) throw new MessageRejected('PAYLOAD_TOO_LARGE');
    let body: Json;
    try {
      body = JSON.parse(payload.toString('utf8'));
    } catch {
      throw new MessageRejected('INVALID_JSON');
    }
    if (!isObject(body)) throw new MessageRejected('INVALID_PAYLOAD', 'expected an object');
    if (body.schemaVersion !== 1) {
      throw new MessageRejected('UNSUPPORTED_SCHEMA_VERSION', String(body.schemaVersion));
    }
    const controllerId = identifier(body.controllerId, 'controllerId');
    const base = {
      controllerId,
      simulated: body.simulated === true,
      measurements: [],
      equipment: [],
      faults: [],
    };

    if (kind === 'status') {
      if (body.state !== 'ONLINE' && body.state !== 'OFFLINE') {
        throw new MessageRejected('INVALID_PAYLOAD', 'state must be ONLINE or OFFLINE');
      }
      // A last-will message is written when the device connects, so it cannot
      // carry the time of the disconnection. The arrival time is used instead.
      return {
        ...base,
        connection: body.state,
        messageId: `status-${receivedAt.getTime()}-${body.state}`,
        timestamp: receivedAt,
      };
    }

    const message = {
      ...base,
      messageId: identifier(body.messageId, 'messageId'),
      timestamp: timestamp(body.timestamp),
    };
    if (kind === 'heartbeat') return message;

    return {
      ...message,
      measurements: list(body.measurements, 'measurements').map((item) => {
        const quality = oneOf(DataQuality, item.quality);
        const usable = typeof item.value === 'number' && Number.isFinite(item.value);
        return {
          sensorId: identifier(item.sensorId, 'sensorId'),
          value: quality === DataQuality.VALID && usable ? (item.value as number) : null,
          unit: typeof item.unit === 'string' ? item.unit : null,
          // Claiming VALID without a real number is itself an invalid reading.
          quality:
            quality === DataQuality.VALID && !usable
              ? DataQuality.INVALID
              : (quality ?? DataQuality.UNKNOWN),
        };
      }),
      equipment: list(body.equipment, 'equipment').map((item) => ({
        equipmentId: identifier(item.equipmentId, 'equipmentId'),
        mode: oneOf(OperatingMode, item.mode) ?? OperatingMode.UNKNOWN,
        running:
          item.running === true
            ? RunningFeedback.RUNNING
            : item.running === false
              ? RunningFeedback.STOPPED
              : RunningFeedback.UNKNOWN,
        trip: signal(item.trip),
        quality:
          item.quality === undefined
            ? DataQuality.VALID
            : (oneOf(DataQuality, item.quality) ?? DataQuality.UNKNOWN),
      })),
      faults: list(body.faults, 'faults').map((item) => {
        const faultType = oneOf(FaultType, item.type);
        if (!faultType || !REPORTABLE_FAULTS.includes(faultType)) {
          throw new MessageRejected('INVALID_PAYLOAD', `fault type ${String(item.type)}`);
        }
        return {
          equipmentId: identifier(item.equipmentId, 'faults.equipmentId'),
          faultType,
          state: signal(item.active),
        };
      }),
    };
  }
}

const isObject = (value: unknown): value is Json =>
  typeof value === 'object' && value !== null && !Array.isArray(value);

function identifier(value: unknown, field: string): string {
  if (typeof value !== 'string' || !/^[\w.:-]{1,100}$/.test(value)) {
    throw new MessageRejected('INVALID_PAYLOAD', `${field} is missing or malformed`);
  }
  return value;
}

function timestamp(value: unknown): Date {
  // An explicit offset is required: a bare local time would be ambiguous.
  if (typeof value === 'string' && /^\d{4}-\d\d-\d\dT.*(Z|[+-]\d\d:\d\d)$/.test(value)) {
    const parsed = new Date(value);
    if (!Number.isNaN(parsed.getTime())) return parsed;
  }
  throw new MessageRejected('INVALID_TIMESTAMP', String(value).slice(0, 40));
}

function list(value: unknown, field: string): Json[] {
  if (value === undefined) return [];
  if (!Array.isArray(value) || value.length > MAX_ITEMS || !value.every(isObject)) {
    throw new MessageRejected('INVALID_PAYLOAD', `${field} must be a list of objects`);
  }
  return value;
}

function oneOf<T extends string>(options: Record<string, T>, value: unknown): T | undefined {
  return Object.values(options).find((option) => option === value);
}

function signal(value: unknown): SignalState {
  if (value === true) return SignalState.ACTIVE;
  if (value === false) return SignalState.INACTIVE;
  if (value === 'UNSUPPORTED') return SignalState.UNSUPPORTED;
  return SignalState.UNKNOWN;
}
