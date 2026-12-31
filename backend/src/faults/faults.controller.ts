import { Controller, Get, Param, Query, UseGuards } from '@nestjs/common';
import { DataQuality, FaultStatus, FaultType, Prisma } from '@prisma/client';
import { IsEnum, IsOptional } from 'class-validator';
import { SiteAccessGuard } from '../auth/guards';
import { dateRange, HistoryQuery, toPage } from '../common/pagination';
import { PrismaService } from '../prisma/prisma.service';
import { DashboardService } from '../sites/dashboard.service';

class FaultsQuery extends HistoryQuery {
  @IsOptional()
  @IsEnum(FaultStatus)
  status?: FaultStatus;

  @IsOptional()
  @IsEnum(FaultType)
  type?: FaultType;
}

@Controller('api/v1/sites/:siteId/faults')
@UseGuards(SiteAccessGuard)
export class FaultsController {
  constructor(
    private readonly prisma: PrismaService,
    private readonly dashboards: DashboardService,
  ) {}

  @Get()
  async list(@Param('siteId') siteId: string, @Query() query: FaultsQuery) {
    const where: Prisma.FaultEventWhereInput = {
      siteId,
      status: query.status,
      faultType: query.type,
      equipmentId: query.equipmentId,
      occurredAt: dateRange(query),
      ...(query.groupId && {
        OR: [
          { equipment: { groupId: query.groupId } },
          { sensorPoint: { groupId: query.groupId } },
        ],
      }),
    };
    const [rows, total] = await this.prisma.$transaction([
      this.prisma.faultEvent.findMany({
        where,
        include: {
          equipment: { include: { group: true } },
          sensorPoint: { include: { group: true } },
          controller: true,
        },
        // ACTIVE sorts before CLEARED.
        orderBy: [{ status: 'asc' }, { occurredAt: 'desc' }, { id: 'desc' }],
        skip: (query.page - 1) * query.pageSize,
        take: query.pageSize,
      }),
      this.prisma.faultEvent.count({ where }),
    ]);
    const [active, groups] = await Promise.all([
      this.dashboards.activeFaults(siteId),
      this.prisma.equipmentGroup.findMany({
        where: { siteId },
        orderBy: { displayOrder: 'asc' },
      }),
    ]);
    const now = new Date();
    return {
      ...toPage(
        rows.map((row) => {
          const group = row.equipment?.group ?? row.sensorPoint?.group;
          const online = this.dashboards.connectivityOf(row.controller, now) === 'ONLINE';
          return {
            id: row.id,
            faultType: row.faultType,
            severity: row.severity,
            status: row.status,
            occurredAt: row.occurredAt,
            clearedAt: row.clearedAt,
            lastReportedAt: row.lastReportedAt,
            equipmentId: row.equipmentId,
            affected:
              row.sensorPoint?.displayName ?? row.equipment?.displayName ?? row.controller.name,
            group: group ? { id: group.id, name: group.name, type: group.type } : null,
            // Communication loss is observed by this backend, not by the device.
            dataQuality:
              online || row.faultType === FaultType.COMMUNICATION_LOSS
                ? DataQuality.VALID
                : DataQuality.STALE,
          };
        }),
        total,
        query,
      ),
      activeSummary: {
        total: active.length,
        site: active.filter((fault) => fault.groupId === null).length,
        groups: groups.map((group) => ({
          id: group.id,
          name: group.name,
          type: group.type,
          active: active.filter((fault) => fault.groupId === group.id).length,
        })),
      },
    };
  }
}
