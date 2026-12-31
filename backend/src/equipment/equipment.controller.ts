import { Controller, Get, NotFoundException, Param, UseGuards } from '@nestjs/common';
import { isUUID } from 'class-validator';
import type { AuthenticatedUser } from '../auth/auth.service';
import { CurrentUser, SiteAccessGuard } from '../auth/guards';
import { PrismaService } from '../prisma/prisma.service';
import { DashboardService } from '../sites/dashboard.service';

@Controller('api/v1')
export class EquipmentController {
  constructor(
    private readonly prisma: PrismaService,
    private readonly dashboards: DashboardService,
  ) {}

  @Get('sites/:siteId/equipment')
  @UseGuards(SiteAccessGuard)
  async list(@Param('siteId') siteId: string) {
    return { data: await this.dashboards.equipmentList(siteId) };
  }

  @Get('equipment/:equipmentId')
  async detail(@CurrentUser() user: AuthenticatedUser, @Param('equipmentId') id: string) {
    const visible =
      isUUID(id) &&
      (await this.prisma.equipment.findFirst({
        where: { id, site: { memberships: { some: { userId: user.id, active: true } } } },
        select: { id: true },
      }));
    if (!visible) throw new NotFoundException('Equipment not found.');
    return this.dashboards.equipmentDetail(id);
  }
}
