import {
  DataQuality,
  EquipmentGroupType,
  FaultSeverity,
  FaultType,
  MetricType,
  OperatingMode,
  RunningFeedback,
  SignalState,
} from '@prisma/client';

export type Connectivity = 'ONLINE' | 'OFFLINE' | 'NEVER_SEEN' | 'UNKNOWN';

export interface EquipmentState {
  mode: OperatingMode;
  running: RunningFeedback;
  trip: SignalState;
}

export interface FaultSummary {
  id: string;
  faultType: FaultType;
  severity: FaultSeverity;
  occurredAt: Date;
}

export interface EquipmentView {
  id: string;
  equipmentIdentifier: string;
  equipmentType: string;
  displayName: string;
  groupId: string;
  connectivity: Connectivity;
  quality: DataQuality;
  /** What can be stated about the equipment now. UNKNOWN when stale. */
  current: EquipmentState;
  /** What was last reported, however long ago. Null if nothing ever was. */
  lastKnown: EquipmentState | null;
  sourceTimestamp: Date | null;
  faultSignals: { faultType: FaultType; state: SignalState }[];
  activeFaults: FaultSummary[];
}

export interface SensorView {
  id: string;
  sensorIdentifier: string;
  displayName: string;
  metricType: MetricType;
  unit: string;
  equipmentId: string | null;
  /** Null unless quality is VALID. */
  value: number | null;
  quality: DataQuality;
  lastValidValue: number | null;
  lastValidAt: Date | null;
  sourceTimestamp: Date | null;
}

export interface GroupView {
  id: string;
  type: EquipmentGroupType;
  name: string;
  activeFaults: number;
  sensors: SensorView[];
  equipment: EquipmentView[];
}

export interface Dashboard {
  serverTime: Date;
  site: { id: string; name: string; location: string | null; timezone: string };
  /** True when any controller on the site is a simulator. */
  simulation: boolean;
  ingestion: { brokerConnected: boolean };
  controllers: {
    id: string;
    hardwareIdentifier: string;
    name: string;
    connectivity: Connectivity;
    lastSeenAt: Date | null;
    staleTimeoutSeconds: number;
  }[];
  summary: {
    equipment: number;
    running: number;
    activeFaults: number;
    offline: number;
    /** Active faults belonging to the site rather than to one group. */
    siteFaults: number;
  };
  siteFaults: FaultSummary[];
  groups: GroupView[];
}
