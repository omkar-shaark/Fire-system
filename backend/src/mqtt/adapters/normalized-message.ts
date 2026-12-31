import {
  DataQuality,
  FaultType,
  OperatingMode,
  RunningFeedback,
  SignalState,
} from '@prisma/client';

export type TopicKind = 'telemetry' | 'events' | 'heartbeat' | 'status';

/** The hardware-independent form every adapter must produce. */
export interface NormalizedMessage {
  messageId: string;
  /** Identifier claimed in the payload. Checked against the topic, never trusted. */
  controllerId: string;
  timestamp: Date;
  simulated: boolean;
  /** Only set by status messages. */
  connection?: 'ONLINE' | 'OFFLINE';
  measurements: NormalizedMeasurement[];
  equipment: NormalizedEquipment[];
  faults: NormalizedFault[];
}

export interface NormalizedMeasurement {
  sensorId: string;
  /** Null when no usable number was reported. Never defaulted to zero. */
  value: number | null;
  unit: string | null;
  quality: DataQuality;
}

export interface NormalizedEquipment {
  equipmentId: string;
  mode: OperatingMode;
  running: RunningFeedback;
  trip: SignalState;
  quality: DataQuality;
}

export interface NormalizedFault {
  equipmentId: string;
  faultType: FaultType;
  state: SignalState;
}

/** The message cannot be used, and resending it would not help. */
export class MessageRejected extends Error {
  constructor(
    readonly reason: string,
    detail?: string,
  ) {
    super(detail ? `${reason}: ${detail}` : reason);
  }
}

/**
 * Turns one controller family's payloads into NormalizedMessage. When the real
 * controller protocol is known, add an adapter here, list it in
 * adapter-registry.ts and set Controller.adapter. Nothing downstream changes.
 */
export interface HardwareAdapter {
  readonly id: string;
  decode(kind: TopicKind, payload: Buffer, receivedAt: Date): NormalizedMessage;
}
