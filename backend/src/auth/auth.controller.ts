import { Body, Controller, ForbiddenException, HttpCode, Post, Req, Res } from '@nestjs/common';
import { IsIn, IsNotEmpty, IsOptional, IsString, MaxLength } from 'class-validator';
import type { CookieOptions, Request, Response } from 'express';
import { AppConfig } from '../common/app-config';
import { AuthService } from './auth.service';
import { Public, sessionCookieName, tokenFrom } from './guards';

class LoginDto {
  @IsString()
  @IsNotEmpty()
  @MaxLength(100)
  userId: string;

  @IsString()
  @IsNotEmpty()
  @MaxLength(200)
  password: string;

  /**
   * "cookie" (default) sets an HttpOnly cookie that page scripts cannot read.
   * "bearer" returns the token instead, for non-browser clients such as a
   * future BMS backend.
   */
  @IsOptional()
  @IsIn(['cookie', 'bearer'])
  tokenDelivery?: 'cookie' | 'bearer';
}

@Public()
@Controller('api/v1/auth')
export class AuthController {
  constructor(
    private readonly auth: AuthService,
    private readonly config: AppConfig,
  ) {}

  @Post('login')
  @HttpCode(200)
  async login(
    @Body() dto: LoginDto,
    @Req() request: Request,
    @Res({ passthrough: true }) response: Response,
  ) {
    this.assertTrustedOrigin(request);
    const { token, expiresAt } = await this.auth.login(
      dto.userId.trim(),
      dto.password,
      request.ip ?? 'unknown',
    );
    if (dto.tokenDelivery === 'bearer') return { expiresAt, accessToken: token };
    response.cookie(sessionCookieName(this.config), token, {
      ...this.cookieOptions(),
      expires: expiresAt,
    });
    return { expiresAt };
  }

  @Post('logout')
  @HttpCode(204)
  async logout(@Req() request: Request, @Res({ passthrough: true }) response: Response) {
    this.assertTrustedOrigin(request);
    await this.auth.logout(tokenFrom(request, this.config));
    response.clearCookie(sessionCookieName(this.config), this.cookieOptions());
  }

  private cookieOptions(): CookieOptions {
    return {
      httpOnly: true,
      sameSite: 'strict',
      secure: sessionCookieName(this.config).startsWith('__Host-'),
      path: '/',
    };
  }

  /** Second layer against cross-site requests, behind SameSite=Strict. */
  private assertTrustedOrigin(request: Request) {
    const origin = request.headers.origin;
    if (!origin || this.config.corsOrigins.includes(origin)) return;
    if (URL.canParse(origin) && new URL(origin).host === request.headers.host) return;
    throw new ForbiddenException('Request origin is not allowed.');
  }
}
