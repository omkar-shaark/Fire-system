-- CreateSchema
CREATE SCHEMA IF NOT EXISTS "public";

-- CreateEnum
CREATE TYPE "SiteRole" AS ENUM ('SAARK_ADMIN', 'CLIENT_VIEWER');

-- CreateEnum
CREATE TYPE "EquipmentGroupType" AS ENUM ('HYDRANT', 'SPRINKLER', 'TERRACE_BOOSTER', 'DIESEL', 'OTHER');

-- CreateEnum
CREATE TYPE "OperatingMode" AS ENUM ('AUTO', 'MANUAL', 'OFF', 'UNKNOWN');

-- CreateEnum
CREATE TYPE "RunningFeedback" AS ENUM ('RUNNING', 'STOPPED', 'UNKNOWN');

-- CreateEnum
CREATE TYPE "SignalState" AS ENUM ('ACTIVE', 'INACTIVE', 'UNKNOWN', 'UNSUPPORTED');

-- CreateEnum
CREATE TYPE "DataQuality" AS ENUM ('VALID', 'INVALID', 'STALE', 'UNKNOWN', 'UNSUPPORTED');

-- CreateEnum
CREATE TYPE "MetricType" AS ENUM ('PRESSURE', 'VOLTAGE', 'OTHER');

-- CreateEnum
CREATE TYPE "ConnectionState" AS ENUM ('NEVER_SEEN', 'ONLINE', 'OFFLINE');

-- CreateEnum
CREATE TYPE "FaultType" AS ENUM ('PUMP_TRIP', 'POWER_FAULT', 'DIESEL_FAULT', 'COMMUNICATION_LOSS', 'INVALID_SENSOR_READING', 'PRESSURE_FAULT');

-- CreateEnum
CREATE TYPE "FaultSeverity" AS ENUM ('WARNING', 'CRITICAL');

-- CreateEnum
CREATE TYPE "FaultStatus" AS ENUM ('ACTIVE', 'CLEARED');

-- CreateEnum
CREATE TYPE "EventType" AS ENUM ('PUMP_RUNNING', 'PUMP_STOPPED', 'MODE_CHANGED', 'TRIP_REPORTED', 'FAULT_REPORTED', 'FAULT_CLEARED', 'CONTROLLER_CONNECTED', 'CONTROLLER_DISCONNECTED');

-- CreateTable
CREATE TABLE "Tenant" (
    "id" UUID NOT NULL,
    "name" TEXT NOT NULL,
    "createdAt" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "Tenant_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "User" (
    "id" UUID NOT NULL,
    "authProvider" TEXT NOT NULL DEFAULT 'local',
    "authProviderUid" TEXT,
    "userId" TEXT NOT NULL,
    "displayName" TEXT NOT NULL,
    "passwordHash" TEXT,
    "active" BOOLEAN NOT NULL DEFAULT true,
    "createdAt" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "User_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "Session" (
    "id" UUID NOT NULL,
    "userId" UUID NOT NULL,
    "createdAt" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "expiresAt" TIMESTAMPTZ(3) NOT NULL,
    "revokedAt" TIMESTAMPTZ(3),

    CONSTRAINT "Session_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "Site" (
    "id" UUID NOT NULL,
    "tenantId" UUID NOT NULL,
    "name" TEXT NOT NULL,
    "location" TEXT,
    "timezone" TEXT NOT NULL DEFAULT 'Asia/Kolkata',
    "createdAt" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "Site_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "SiteMembership" (
    "id" UUID NOT NULL,
    "userId" UUID NOT NULL,
    "siteId" UUID NOT NULL,
    "role" "SiteRole" NOT NULL DEFAULT 'CLIENT_VIEWER',
    "active" BOOLEAN NOT NULL DEFAULT true,

    CONSTRAINT "SiteMembership_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "Controller" (
    "id" UUID NOT NULL,
    "siteId" UUID NOT NULL,
    "hardwareIdentifier" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "adapter" TEXT NOT NULL DEFAULT 'saark-normalized-v1',
    "isSimulated" BOOLEAN NOT NULL DEFAULT false,
    "active" BOOLEAN NOT NULL DEFAULT true,
    "connectionState" "ConnectionState" NOT NULL DEFAULT 'NEVER_SEEN',
    "lastSeenAt" TIMESTAMPTZ(3),
    "staleTimeoutSeconds" INTEGER,
    "createdAt" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "Controller_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "EquipmentGroup" (
    "id" UUID NOT NULL,
    "siteId" UUID NOT NULL,
    "name" TEXT NOT NULL,
    "type" "EquipmentGroupType" NOT NULL,
    "displayOrder" INTEGER NOT NULL DEFAULT 0,

    CONSTRAINT "EquipmentGroup_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "Equipment" (
    "id" UUID NOT NULL,
    "siteId" UUID NOT NULL,
    "controllerId" UUID NOT NULL,
    "groupId" UUID NOT NULL,
    "equipmentIdentifier" TEXT NOT NULL,
    "equipmentType" TEXT NOT NULL,
    "displayName" TEXT NOT NULL,
    "displayOrder" INTEGER NOT NULL DEFAULT 0,
    "tripSupported" BOOLEAN NOT NULL DEFAULT true,
    "supportedFaults" "FaultType"[] DEFAULT ARRAY[]::"FaultType"[],

    CONSTRAINT "Equipment_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "SensorPoint" (
    "id" UUID NOT NULL,
    "siteId" UUID NOT NULL,
    "controllerId" UUID NOT NULL,
    "groupId" UUID,
    "equipmentId" UUID,
    "sensorIdentifier" TEXT NOT NULL,
    "metricType" "MetricType" NOT NULL,
    "engineeringUnit" TEXT NOT NULL,
    "displayName" TEXT NOT NULL,
    "displayOrder" INTEGER NOT NULL DEFAULT 0,
    "scaleFactor" DOUBLE PRECISION NOT NULL DEFAULT 1,
    "scaleOffset" DOUBLE PRECISION NOT NULL DEFAULT 0,
    "spanMin" DOUBLE PRECISION,
    "spanMax" DOUBLE PRECISION,
    "lowLimit" DOUBLE PRECISION,
    "highLimit" DOUBLE PRECISION,
    "limitsApprovedBy" TEXT,

    CONSTRAINT "SensorPoint_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "EquipmentStatus" (
    "equipmentId" UUID NOT NULL,
    "operatingMode" "OperatingMode" NOT NULL DEFAULT 'UNKNOWN',
    "runningFeedback" "RunningFeedback" NOT NULL DEFAULT 'UNKNOWN',
    "tripFeedback" "SignalState" NOT NULL DEFAULT 'UNKNOWN',
    "quality" "DataQuality" NOT NULL DEFAULT 'UNKNOWN',
    "sourceTimestamp" TIMESTAMPTZ(3) NOT NULL,
    "receivedAt" TIMESTAMPTZ(3) NOT NULL,
    "updatedAt" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "EquipmentStatus_pkey" PRIMARY KEY ("equipmentId")
);

-- CreateTable
CREATE TABLE "FaultSignalStatus" (
    "equipmentId" UUID NOT NULL,
    "faultType" "FaultType" NOT NULL,
    "state" "SignalState" NOT NULL DEFAULT 'UNKNOWN',
    "sourceTimestamp" TIMESTAMPTZ(3) NOT NULL,
    "receivedAt" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "FaultSignalStatus_pkey" PRIMARY KEY ("equipmentId","faultType")
);

-- CreateTable
CREATE TABLE "SensorStatus" (
    "sensorPointId" UUID NOT NULL,
    "numericValue" DOUBLE PRECISION,
    "quality" "DataQuality" NOT NULL,
    "lastValidValue" DOUBLE PRECISION,
    "lastValidAt" TIMESTAMPTZ(3),
    "sourceTimestamp" TIMESTAMPTZ(3) NOT NULL,
    "receivedAt" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "SensorStatus_pkey" PRIMARY KEY ("sensorPointId")
);

-- CreateTable
CREATE TABLE "TelemetryReading" (
    "id" UUID NOT NULL,
    "sensorPointId" UUID NOT NULL,
    "numericValue" DOUBLE PRECISION,
    "quality" "DataQuality" NOT NULL,
    "sourceTimestamp" TIMESTAMPTZ(3) NOT NULL,
    "receivedAt" TIMESTAMPTZ(3) NOT NULL,
    "sourceMessageId" TEXT NOT NULL,

    CONSTRAINT "TelemetryReading_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "EquipmentEvent" (
    "id" UUID NOT NULL,
    "siteId" UUID NOT NULL,
    "equipmentId" UUID,
    "sensorPointId" UUID,
    "controllerId" UUID NOT NULL,
    "eventType" "EventType" NOT NULL,
    "faultType" "FaultType",
    "previousValue" TEXT,
    "currentValue" TEXT,
    "late" BOOLEAN NOT NULL DEFAULT false,
    "sourceMessageId" TEXT,
    "occurredAt" TIMESTAMPTZ(3) NOT NULL,
    "receivedAt" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "EquipmentEvent_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "FaultEvent" (
    "id" UUID NOT NULL,
    "siteId" UUID NOT NULL,
    "equipmentId" UUID,
    "sensorPointId" UUID,
    "controllerId" UUID NOT NULL,
    "faultType" "FaultType" NOT NULL,
    "severity" "FaultSeverity" NOT NULL,
    "status" "FaultStatus" NOT NULL DEFAULT 'ACTIVE',
    "activeKey" TEXT,
    "occurredAt" TIMESTAMPTZ(3) NOT NULL,
    "clearedAt" TIMESTAMPTZ(3),
    "lastReportedAt" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "FaultEvent_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "ProcessedMessage" (
    "controllerId" UUID NOT NULL,
    "messageId" TEXT NOT NULL,
    "receivedAt" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "ProcessedMessage_pkey" PRIMARY KEY ("controllerId","messageId")
);

-- CreateTable
CREATE TABLE "AuditLog" (
    "id" UUID NOT NULL,
    "userId" UUID,
    "action" TEXT NOT NULL,
    "metadata" JSONB,
    "createdAt" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "AuditLog_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "Tenant_name_key" ON "Tenant"("name");

-- CreateIndex
CREATE UNIQUE INDEX "User_userId_key" ON "User"("userId");

-- CreateIndex
CREATE UNIQUE INDEX "User_authProvider_authProviderUid_key" ON "User"("authProvider", "authProviderUid");

-- CreateIndex
CREATE INDEX "Session_userId_idx" ON "Session"("userId");

-- CreateIndex
CREATE INDEX "Session_expiresAt_idx" ON "Session"("expiresAt");

-- CreateIndex
CREATE UNIQUE INDEX "Site_tenantId_name_key" ON "Site"("tenantId", "name");

-- CreateIndex
CREATE INDEX "SiteMembership_siteId_idx" ON "SiteMembership"("siteId");

-- CreateIndex
CREATE UNIQUE INDEX "SiteMembership_userId_siteId_key" ON "SiteMembership"("userId", "siteId");

-- CreateIndex
CREATE UNIQUE INDEX "Controller_hardwareIdentifier_key" ON "Controller"("hardwareIdentifier");

-- CreateIndex
CREATE INDEX "Controller_siteId_idx" ON "Controller"("siteId");

-- CreateIndex
CREATE UNIQUE INDEX "Controller_id_siteId_key" ON "Controller"("id", "siteId");

-- CreateIndex
CREATE UNIQUE INDEX "EquipmentGroup_id_siteId_key" ON "EquipmentGroup"("id", "siteId");

-- CreateIndex
CREATE UNIQUE INDEX "EquipmentGroup_siteId_name_key" ON "EquipmentGroup"("siteId", "name");

-- CreateIndex
CREATE INDEX "Equipment_siteId_idx" ON "Equipment"("siteId");

-- CreateIndex
CREATE UNIQUE INDEX "Equipment_id_siteId_key" ON "Equipment"("id", "siteId");

-- CreateIndex
CREATE UNIQUE INDEX "Equipment_controllerId_equipmentIdentifier_key" ON "Equipment"("controllerId", "equipmentIdentifier");

-- CreateIndex
CREATE INDEX "SensorPoint_siteId_idx" ON "SensorPoint"("siteId");

-- CreateIndex
CREATE UNIQUE INDEX "SensorPoint_id_siteId_key" ON "SensorPoint"("id", "siteId");

-- CreateIndex
CREATE UNIQUE INDEX "SensorPoint_controllerId_sensorIdentifier_key" ON "SensorPoint"("controllerId", "sensorIdentifier");

-- CreateIndex
CREATE INDEX "TelemetryReading_sensorPointId_sourceTimestamp_idx" ON "TelemetryReading"("sensorPointId", "sourceTimestamp");

-- CreateIndex
CREATE INDEX "TelemetryReading_sourceTimestamp_idx" ON "TelemetryReading"("sourceTimestamp");

-- CreateIndex
CREATE UNIQUE INDEX "TelemetryReading_sensorPointId_sourceMessageId_key" ON "TelemetryReading"("sensorPointId", "sourceMessageId");

-- CreateIndex
CREATE INDEX "EquipmentEvent_siteId_occurredAt_idx" ON "EquipmentEvent"("siteId", "occurredAt" DESC);

-- CreateIndex
CREATE INDEX "EquipmentEvent_equipmentId_occurredAt_idx" ON "EquipmentEvent"("equipmentId", "occurredAt" DESC);

-- CreateIndex
CREATE UNIQUE INDEX "FaultEvent_activeKey_key" ON "FaultEvent"("activeKey");

-- CreateIndex
CREATE INDEX "FaultEvent_siteId_status_idx" ON "FaultEvent"("siteId", "status");

-- CreateIndex
CREATE INDEX "FaultEvent_siteId_occurredAt_idx" ON "FaultEvent"("siteId", "occurredAt" DESC);

-- CreateIndex
CREATE INDEX "ProcessedMessage_receivedAt_idx" ON "ProcessedMessage"("receivedAt");

-- CreateIndex
CREATE INDEX "AuditLog_createdAt_idx" ON "AuditLog"("createdAt");

-- AddForeignKey
ALTER TABLE "Session" ADD CONSTRAINT "Session_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Site" ADD CONSTRAINT "Site_tenantId_fkey" FOREIGN KEY ("tenantId") REFERENCES "Tenant"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SiteMembership" ADD CONSTRAINT "SiteMembership_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SiteMembership" ADD CONSTRAINT "SiteMembership_siteId_fkey" FOREIGN KEY ("siteId") REFERENCES "Site"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Controller" ADD CONSTRAINT "Controller_siteId_fkey" FOREIGN KEY ("siteId") REFERENCES "Site"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "EquipmentGroup" ADD CONSTRAINT "EquipmentGroup_siteId_fkey" FOREIGN KEY ("siteId") REFERENCES "Site"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Equipment" ADD CONSTRAINT "Equipment_siteId_fkey" FOREIGN KEY ("siteId") REFERENCES "Site"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Equipment" ADD CONSTRAINT "Equipment_controllerId_siteId_fkey" FOREIGN KEY ("controllerId", "siteId") REFERENCES "Controller"("id", "siteId") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Equipment" ADD CONSTRAINT "Equipment_groupId_siteId_fkey" FOREIGN KEY ("groupId", "siteId") REFERENCES "EquipmentGroup"("id", "siteId") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SensorPoint" ADD CONSTRAINT "SensorPoint_siteId_fkey" FOREIGN KEY ("siteId") REFERENCES "Site"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SensorPoint" ADD CONSTRAINT "SensorPoint_controllerId_siteId_fkey" FOREIGN KEY ("controllerId", "siteId") REFERENCES "Controller"("id", "siteId") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SensorPoint" ADD CONSTRAINT "SensorPoint_groupId_siteId_fkey" FOREIGN KEY ("groupId", "siteId") REFERENCES "EquipmentGroup"("id", "siteId") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SensorPoint" ADD CONSTRAINT "SensorPoint_equipmentId_siteId_fkey" FOREIGN KEY ("equipmentId", "siteId") REFERENCES "Equipment"("id", "siteId") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "EquipmentStatus" ADD CONSTRAINT "EquipmentStatus_equipmentId_fkey" FOREIGN KEY ("equipmentId") REFERENCES "Equipment"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "FaultSignalStatus" ADD CONSTRAINT "FaultSignalStatus_equipmentId_fkey" FOREIGN KEY ("equipmentId") REFERENCES "Equipment"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SensorStatus" ADD CONSTRAINT "SensorStatus_sensorPointId_fkey" FOREIGN KEY ("sensorPointId") REFERENCES "SensorPoint"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "TelemetryReading" ADD CONSTRAINT "TelemetryReading_sensorPointId_fkey" FOREIGN KEY ("sensorPointId") REFERENCES "SensorPoint"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "EquipmentEvent" ADD CONSTRAINT "EquipmentEvent_siteId_fkey" FOREIGN KEY ("siteId") REFERENCES "Site"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "EquipmentEvent" ADD CONSTRAINT "EquipmentEvent_equipmentId_siteId_fkey" FOREIGN KEY ("equipmentId", "siteId") REFERENCES "Equipment"("id", "siteId") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "EquipmentEvent" ADD CONSTRAINT "EquipmentEvent_sensorPointId_siteId_fkey" FOREIGN KEY ("sensorPointId", "siteId") REFERENCES "SensorPoint"("id", "siteId") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "EquipmentEvent" ADD CONSTRAINT "EquipmentEvent_controllerId_siteId_fkey" FOREIGN KEY ("controllerId", "siteId") REFERENCES "Controller"("id", "siteId") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "FaultEvent" ADD CONSTRAINT "FaultEvent_siteId_fkey" FOREIGN KEY ("siteId") REFERENCES "Site"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "FaultEvent" ADD CONSTRAINT "FaultEvent_equipmentId_siteId_fkey" FOREIGN KEY ("equipmentId", "siteId") REFERENCES "Equipment"("id", "siteId") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "FaultEvent" ADD CONSTRAINT "FaultEvent_sensorPointId_siteId_fkey" FOREIGN KEY ("sensorPointId", "siteId") REFERENCES "SensorPoint"("id", "siteId") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "FaultEvent" ADD CONSTRAINT "FaultEvent_controllerId_siteId_fkey" FOREIGN KEY ("controllerId", "siteId") REFERENCES "Controller"("id", "siteId") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "ProcessedMessage" ADD CONSTRAINT "ProcessedMessage_controllerId_fkey" FOREIGN KEY ("controllerId") REFERENCES "Controller"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "AuditLog" ADD CONSTRAINT "AuditLog_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE SET NULL ON UPDATE CASCADE;

