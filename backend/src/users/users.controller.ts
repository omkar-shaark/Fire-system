import { Controller, Get } from '@nestjs/common';
import type { AuthenticatedUser } from '../auth/auth.service';
import { CurrentUser, Public } from '../auth/guards';
import { APP_VERSION, AppConfig } from '../common/app-config';
import { UsersService } from './users.service';

@Controller('api/v1')
export class UsersController {
  constructor(
    private readonly users: UsersService,
    private readonly config: AppConfig,
  ) {}

  @Get('me')
  async me(@CurrentUser() user: AuthenticatedUser) {
    return {
      id: user.id,
      userId: user.userId,
      displayName: user.displayName,
      readOnly: true,
      sessionExpiresAt: user.sessionExpiresAt,
      sites: await this.users.sites(user.id),
    };
  }

  /** Shown on the sign-in page, so it holds nothing sensitive. */
  @Public()
  @Get('app-info')
  appInfo() {
    return { version: APP_VERSION, support: this.config.support };
  }
}
