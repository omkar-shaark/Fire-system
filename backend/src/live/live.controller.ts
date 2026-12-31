import {
  Controller,
  Header,
  Logger,
  MessageEvent,
  OnApplicationShutdown,
  Param,
  Req,
  Sse,
  UseGuards,
} from '@nestjs/common';
import { concat, concatMap, filter, from, interval, merge, Observable, Subject, of } from 'rxjs';
import { catchError, map, startWith, switchMap, takeUntil, takeWhile, throttleTime } from 'rxjs';
import { AuthedRequest, assertSiteAccess, SiteAccessGuard, tokenFrom } from '../auth/guards';
import { AuthService } from '../auth/auth.service';
import { AppConfig } from '../common/app-config';
import { PrismaService } from '../prisma/prisma.service';
import { DashboardService } from '../sites/dashboard.service';
import { LiveBus } from './live-bus';

const REFRESH_MS = 5000;
const COALESCE_MS = 300;

/**
 * Server-Sent Events. EventSource cannot send an Authorization header, so the
 * browser authenticates with its same-origin HttpOnly cookie and no token ever
 * appears in a URL.
 *
 * Each "snapshot" event is a complete dashboard, so a client that reconnects
 * is correct after a single event and never has to replay missed ones.
 */
@Controller('api/v1/sites/:siteId/live')
export class LiveController implements OnApplicationShutdown {
  private readonly logger = new Logger(LiveController.name);
  private readonly shutdown = new Subject<void>();

  constructor(
    private readonly dashboards: DashboardService,
    private readonly bus: LiveBus,
    private readonly auth: AuthService,
    private readonly prisma: PrismaService,
    private readonly config: AppConfig,
  ) {}

  onApplicationShutdown() {
    this.shutdown.next();
  }

  @Sse()
  @UseGuards(SiteAccessGuard)
  @Header('X-Accel-Buffering', 'no')
  @Header('Cache-Control', 'no-store')
  stream(@Param('siteId') siteId: string, @Req() request: AuthedRequest): Observable<MessageEvent> {
    const token = tokenFrom(request, this.config);
    const changed = this.bus.changes.pipe(filter((id) => id === siteId));
    // The timer also surfaces readings that turn stale without any message.
    return merge(changed, interval(REFRESH_MS)).pipe(
      throttleTime(COALESCE_MS, undefined, { leading: true, trailing: true }),
      startWith(null),
      concatMap(() => from(this.nextEvent(token, siteId))),
      switchMap((event) =>
        event.type === 'session-expired' ? concat(of(event), of(null)) : of(event),
      ),
      takeWhile((event) => event !== null),
      map((event) => event as MessageEvent),
      catchError((error) => {
        // Ends the stream; the browser reconnects and starts from a snapshot.
        this.logger.error('Live stream failed', String(error));
        return of();
      }),
      takeUntil(this.shutdown),
    );
  }

  /** Access is checked again every time, so revocation takes effect at once. */
  private async nextEvent(token: string | undefined, siteId: string): Promise<MessageEvent> {
    const expired = { type: 'session-expired', data: {} };
    const user = await this.auth.authenticate(token);
    if (!user) return expired;
    try {
      await assertSiteAccess(this.prisma, user.id, siteId);
    } catch {
      return expired;
    }
    return { type: 'snapshot', data: await this.dashboards.dashboard(siteId) };
  }
}
