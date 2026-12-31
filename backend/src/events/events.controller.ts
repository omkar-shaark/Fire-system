import { Controller, Get, Param, Query, UseGuards } from '@nestjs/common';
import { EventType, Prisma } from '@prisma/client';
import { IsEnum, IsOptional } from 'class-validator';
import { SiteAccessGuard } from '../auth/guards';
import { dateRange, HistoryQuery, toPage } from '../common/pagination';
import { PrismaService } from '../prisma/prisma.service';

class EventsQuery extends HistoryQuery {
  @IsOptional()
  @IsEnum(EventType)
  type?: EventType;
}

@Controller('api/v1/sites/:siteId/events')
@UseGuards(SiteAccessGuard)
export class EventsController {
  constructor(private readonly prisma: PrismaService) {}

  @Get()
  async list(@Param('siteId') siteId: string, @Query() query: EventsQuery) {
    const where: Prisma.EquipmentEventWhereInput = {
      siteId,
      equipmentId: query.equipmentId,
      eventType: query.type,
      occurredAt: dateRange(query),
      ...(query.groupId && {
        OR: [
          { equipment: { groupId: query.groupId } },
          { sensorPoint: { groupId: query.groupId } },
        ],
      }),
    };
    const [rows, total] = await this.prisma.$transaction([
      this.prisma.equipmentEvent.findMany({
        where,
        include: {
          equipment: { select: { displayName: true, equipmentIdentifier: true } },
          sensorPoint: { select: { displayName: true, sensorIdentifier: true } },
          controller: { select: { name: true } },
        },
        orderBy: [{ occurredAt: 'desc' }, { id: 'desc' }],
        skip: (query.page - 1) * query.pageSize,
        take: query.pageSize,
      }),
      this.prisma.equipmentEvent.count({ where }),
    ]);
    return toPage(
      rows.map((row) => ({
        id: row.id,
        eventType: row.eventType,
        faultType: row.faultType,
        previousValue: row.previousValue,
        currentValue: row.currentValue,
        late: row.late,
        occurredAt: row.occurredAt,
        receivedAt: row.receivedAt,
        equipmentId: row.equipmentId,
        source: row.sensorPoint?.displayName ?? row.equipment?.displayName ?? row.controller.name,
        sourceIdentifier:
          row.sensorPoint?.sensorIdentifier ?? row.equipment?.equipmentIdentifier ?? null,
      })),
      total,
      query,
    );
  }
}
