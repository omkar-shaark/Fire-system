import { Global, Module } from '@nestjs/common';
import { APP_GUARD } from '@nestjs/core';
import { AppConfig } from '../common/app-config';
import { PrismaService } from '../prisma/prisma.service';
import { AuthProvider } from './auth-provider';
import { AuthController } from './auth.controller';
import { AuthService } from './auth.service';
import { ReadOnlyGuard, SessionGuard } from './guards';
import { LocalAuthProvider } from './local-auth.provider';
import { LoginLimiter } from './login-limiter';

@Global()
@Module({
  controllers: [AuthController],
  providers: [
    AuthService,
    LoginLimiter,
    {
      provide: AuthProvider,
      inject: [AppConfig, PrismaService],
      useFactory: (config: AppConfig, prisma: PrismaService) => {
        if (config.authProvider === 'local') return new LocalAuthProvider(prisma);
        throw new Error(
          `AUTH_PROVIDER "${config.authProvider}" is not available in this release. Use "local".`,
        );
      },
    },
    { provide: APP_GUARD, useClass: SessionGuard },
    { provide: APP_GUARD, useClass: ReadOnlyGuard },
  ],
  exports: [AuthService],
})
export class AuthModule {}
