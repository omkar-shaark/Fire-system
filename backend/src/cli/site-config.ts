import { EquipmentGroupType, FaultType, MetricType, PrismaClient } from '@prisma/client';
import { utcOffsetMinutes } from '../common/timezone';

/** The file format for describing an installation. See docs/DEPLOYMENT_GUIDE.md. */
export interface SiteConfig {
  tenant: { id?: string; name: string };
  site: { id?: string; name: string; location?: string; timezone?: string };
  controllers: {
    hardwareIdentifier: string;
    name: string;
    adapter?: string;
    isSimulated?: boolean;
    staleTimeoutSeconds?: number;
  }[];
  groups: { name: string; type: EquipmentGroupType }[];
  equipment: {
    id: string;
    group: string;
    type: string;
    name: string;
    controller?: string;
    tripSupported?: boolean;
    faults?: FaultType[];
  }[];
  sensors: {
    id: string;
    group?: string;
    equipment?: string;
    controller?: string;
    metric: MetricType;
    unit: string;
    name: string;
    scaleFactor?: number;
    scaleOffset?: number;
    spanMin?: number;
    spanMax?: number;
    lowLimit?: number;
    highLimit?: number;
    limitsApprovedBy?: string;
  }[];
}

/**
 * Creates or updates an installation in one transaction. Safe to repeat: rows
 * match on their identifiers, nothing is deleted and history is untouched.
 */
export async function importSite(prisma: PrismaClient, config: SiteConfig) {
  return prisma.$transaction(
    async (tx) => {
      const tenant = await tx.tenant.upsert({
        where: { name: config.tenant.name },
        create: config.tenant,
        update: {},
      });
      const { id, name, ...siteFields } = config.site;
      // Throws on a misspelt zone instead of failing later, on every request.
      utcOffsetMinutes(siteFields.timezone ?? 'Asia/Kolkata');
      const site = await tx.site.upsert({
        where: { tenantId_name: { tenantId: tenant.id, name } },
        create: { id, name, tenantId: tenant.id, ...siteFields },
        update: siteFields,
      });
      const siteId = site.id;

      const controllers = new Map<string, string>();
      for (const { hardwareIdentifier, ...fields } of config.controllers) {
        const existing = await tx.controller.findUnique({ where: { hardwareIdentifier } });
        if (existing && existing.siteId !== siteId) {
          throw new Error(`Controller ${hardwareIdentifier} already belongs to another site`);
        }
        const row = await tx.controller.upsert({
          where: { hardwareIdentifier },
          create: { hardwareIdentifier, siteId, ...fields },
          update: fields,
        });
        controllers.set(hardwareIdentifier, row.id);
      }
      const groups = new Map<string, string>();
      for (const [displayOrder, group] of config.groups.entries()) {
        const row = await tx.equipmentGroup.upsert({
          where: { siteId_name: { siteId, name: group.name } },
          create: { siteId, displayOrder, ...group },
          update: { displayOrder, type: group.type },
        });
        groups.set(group.name, row.id);
      }
      const lookup = (map: Map<string, string>, key: string, what: string) => {
        const found = map.get(key);
        if (!found) throw new Error(`Unknown ${what} "${key}" in the site configuration`);
        return found;
      };
      const controllerFor = (key?: string) => {
        if (!key && controllers.size !== 1) {
          throw new Error('Name a "controller" for each item when a site has several');
        }
        return key ? lookup(controllers, key, 'controller') : [...controllers.values()][0];
      };

      const equipment = new Map<string, string>();
      for (const [displayOrder, item] of config.equipment.entries()) {
        const controllerId = controllerFor(item.controller);
        const fields = {
          groupId: lookup(groups, item.group, 'group'),
          equipmentType: item.type,
          displayName: item.name,
          displayOrder,
          tripSupported: item.tripSupported ?? true,
          supportedFaults: item.faults ?? [],
        };
        const row = await tx.equipment.upsert({
          where: {
            controllerId_equipmentIdentifier: { controllerId, equipmentIdentifier: item.id },
          },
          create: { siteId, controllerId, equipmentIdentifier: item.id, ...fields },
          update: fields,
        });
        equipment.set(item.id, row.id);
      }
      for (const [displayOrder, sensor] of config.sensors.entries()) {
        const controllerId = controllerFor(sensor.controller);
        const fields = {
          groupId: sensor.group ? lookup(groups, sensor.group, 'group') : null,
          equipmentId: sensor.equipment ? lookup(equipment, sensor.equipment, 'equipment') : null,
          metricType: sensor.metric,
          engineeringUnit: sensor.unit,
          displayName: sensor.name,
          displayOrder,
          scaleFactor: sensor.scaleFactor ?? 1,
          scaleOffset: sensor.scaleOffset ?? 0,
          spanMin: sensor.spanMin ?? null,
          spanMax: sensor.spanMax ?? null,
          lowLimit: sensor.lowLimit ?? null,
          highLimit: sensor.highLimit ?? null,
          limitsApprovedBy: sensor.limitsApprovedBy ?? null,
        };
        await tx.sensorPoint.upsert({
          where: { controllerId_sensorIdentifier: { controllerId, sensorIdentifier: sensor.id } },
          create: { siteId, controllerId, sensorIdentifier: sensor.id, ...fields },
          update: fields,
        });
      }
      return site;
    },
    { timeout: 30000 },
  );
}
