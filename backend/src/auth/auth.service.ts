import { Injectable, Logger, UnauthorizedException } from '@nestjs/common';
import * as jwt from 'jsonwebtoken';
import { AppConfig } from '../common/app-config';
import { PrismaService } from '../prisma/prisma.service';
import { AuthProvider } from './auth-provider';
import { LoginLimiter } from './login-limiter';

const TOKEN = { issuer: 'saark-fire', audience: 'saark-fire-api' };

export interface AuthenticatedUser {
  /** Internal User.id. */
  id: string;
  userId: string;
  displayName: string;
  sessionId: string;
  sessionExpiresAt: Date;
}

@Injectable()
export class AuthService {
  private readonly logger = new Logger(AuthService.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly config: AppConfig,
    private readonly provider: AuthProvider,
    private readonly limiter: LoginLimiter,
  ) {}

  async login(userId: string, password: string, ip: string) {
    this.limiter.assertAllowed(ip, userId);
    const id = await this.provider.verify(userId, password);
    if (!id) {
      this.limiter.recordFailure(ip, userId);
      await this.audit(null, 'LOGIN_FAILED', { userId, ip });
      throw new UnauthorizedException('The user ID or password is incorrect.');
    }
    this.limiter.recordSuccess(ip, userId);
    const expiresAt = new Date(Date.now() + this.config.sessionTtlHours * 3600_000);
    const session = await this.prisma.session.create({ data: { userId: id, expiresAt } });
    await this.audit(id, 'LOGIN', { ip });
    const token = jwt.sign({ sid: session.id }, this.config.jwtSecret, {
      ...TOKEN,
      algorithm: 'HS256',
      subject: id,
      expiresIn: this.config.sessionTtlHours * 3600,
    });
    return { token, expiresAt };
  }

  /** Resolves a token to a live session, or null for any reason it is not one. */
  async authenticate(token: string | undefined): Promise<AuthenticatedUser | null> {
    if (!token) return null;
    let claims: jwt.JwtPayload;
    try {
      claims = jwt.verify(token, this.config.jwtSecret, {
        ...TOKEN,
        algorithms: ['HS256'],
      }) as jwt.JwtPayload;
    } catch {
      return null;
    }
    if (typeof claims.sid !== 'string') return null;
    const session = await this.prisma.session.findUnique({
      where: { id: claims.sid },
      include: { user: true },
    });
    if (
      !session ||
      session.revokedAt ||
      session.expiresAt <= new Date() ||
      !session.user.active ||
      session.userId !== claims.sub
    ) {
      return null;
    }
    return {
      id: session.user.id,
      userId: session.user.userId,
      displayName: session.user.displayName,
      sessionId: session.id,
      sessionExpiresAt: session.expiresAt,
    };
  }

  async logout(token: string | undefined) {
    const user = await this.authenticate(token);
    if (!user) return;
    await this.prisma.session.update({
      where: { id: user.sessionId },
      data: { revokedAt: new Date() },
    });
    await this.audit(user.id, 'LOGOUT', {});
  }

  private async audit(userId: string | null, action: string, metadata: object) {
    try {
      await this.prisma.auditLog.create({ data: { userId, action, metadata } });
    } catch (error) {
      this.logger.error(`Could not write audit entry ${action}`, String(error));
    }
  }
}
