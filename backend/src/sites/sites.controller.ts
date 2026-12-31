import { Controller, Get, Param, UseGuards } from '@nestjs/common';
import type { AuthenticatedUser } from '../auth/auth.service';
import { CurrentUser, SiteAccessGuard } from '../auth/guards';
import { UsersService } from '../users/users.service';
import { DashboardService } from './dashboard.service';

@Controller('api/v1/sites')
export class SitesController {
  constructor(
    private readonly users: UsersService,
    private readonly dashboards: DashboardService,
  ) {}

  @Get()
  async list(@CurrentUser() user: AuthenticatedUser) {
    return { data: await this.users.sites(user.id) };
  }

  @Get(':siteId/dashboard')
  @UseGuards(SiteAccessGuard)
  dashboard(@Param('siteId') siteId: string) {
    return this.dashboards.dashboard(siteId);
  }
}
