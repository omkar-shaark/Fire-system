import {
  CanActivate,
  createParamDecorator,
  ExecutionContext,
  ForbiddenException,
  Injectable,
  NotFoundException,
  SetMetadata,
  UnauthorizedException,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import type { Request } from 'express';
import { isUUID } from 'class-validator';
import { AppConfig } from '../common/app-config';
import { PrismaService } from '../prisma/prisma.service';
import { AuthenticatedUser, AuthService } from './auth.service';

export type AuthedRequest = Request & { user: AuthenticatedUser };

const PUBLIC = 'saark:public';
/** Marks a route that needs no session. Everything else requires one. */
export const Public = () => SetMetadata(PUBLIC, true);

export const CurrentUser = createParamDecorator(
  (_: unknown, ctx: ExecutionContext) => ctx.switchToHttp().getRequest<AuthedRequest>().user,
);

export function sessionCookieName(config: AppConfig) {
  // The __Host- prefix makes browsers enforce Secure, Path=/ and no Domain.
  return config.isProduction || config.nodeEnv === 'staging' ? '__Host-saark_fire' : 'saark_fire';
}

export function tokenFrom(request: Request, config: AppConfig): string | undefined {
  const header = request.headers.authorization;
  if (header?.startsWith('Bearer ')) return header.slice(7);
  return request.cookies?.[sessionCookieName(config)];
}

/** Applied globally: no session, no access. */
@Injectable()
export class SessionGuard implements CanActivate {
  constructor(
    private readonly reflector: Reflector,
    private readonly auth: AuthService,
    private readonly config: AppConfig,
  ) {}

  async canActivate(context: ExecutionContext) {
    const isPublic = this.reflector.getAllAndOverride<boolean>(PUBLIC, [
      context.getHandler(),
      context.getClass(),
    ]);
    if (isPublic) return true;
    const request = context.switchToHttp().getRequest<AuthedRequest>();
    const user = await this.auth.authenticate(tokenFrom(request, this.config));
    if (!user) throw new UnauthorizedException('Your session has ended. Please sign in again.');
    request.user = user;
    return true;
  }
}

/**
 * Applied globally: this API is read-only. A write route added by mistake is
 * refused here even if its own author forgot to protect it.
 */
@Injectable()
export class ReadOnlyGuard implements CanActivate {
  constructor(private readonly reflector: Reflector) {}

  canActivate(context: ExecutionContext) {
    const request = context.switchToHttp().getRequest<Request>();
    if (['GET', 'HEAD', 'OPTIONS'].includes(request.method)) return true;
    const isPublic = this.reflector.getAllAndOverride<boolean>(PUBLIC, [
      context.getHandler(),
      context.getClass(),
    ]);
    if (isPublic) return true; // sign-in and sign-out only
    throw new ForbiddenException('This application provides read-only access.');
  }
}

/** Requires an active membership of the site named in the :siteId parameter. */
@Injectable()
export class SiteAccessGuard implements CanActivate {
  constructor(private readonly prisma: PrismaService) {}

  async canActivate(context: ExecutionContext) {
    const request = context.switchToHttp().getRequest<AuthedRequest>();
    await assertSiteAccess(this.prisma, request.user.id, String(request.params.siteId));
    return true;
  }
}

/**
 * A site the user cannot see and a site that does not exist give the same
 * answer, so site ids cannot be probed.
 */
export async function assertSiteAccess(prisma: PrismaService, userId: string, siteId: string) {
  const member =
    isUUID(siteId) &&
    (await prisma.siteMembership.findFirst({ where: { userId, siteId, active: true } }));
  if (!member) throw new NotFoundException('Site not found.');
}
