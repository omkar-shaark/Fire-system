import { HttpException, HttpStatus, Injectable } from '@nestjs/common';

const WINDOW_MS = 15 * 60 * 1000;
/** Failed attempts allowed per window. */
const LIMITS = { pair: 5, ip: 30, user: 50 };

/**
 * Counts failed logins in memory. That is enough for the single backend
 * instance this release deploys; several instances would need a shared store.
 */
@Injectable()
export class LoginLimiter {
  private readonly failures = new Map<string, { count: number; resetAt: number }>();

  private keys(ip: string, userId: string): [string, number][] {
    const user = userId.toLowerCase();
    return [
      [`pair|${ip}|${user}`, LIMITS.pair],
      [`ip|${ip}`, LIMITS.ip],
      [`user|${user}`, LIMITS.user],
    ];
  }

  assertAllowed(ip: string, userId: string, now = Date.now()) {
    for (const [key, limit] of this.keys(ip, userId)) {
      const entry = this.failures.get(key);
      if (entry && entry.resetAt > now && entry.count >= limit) {
        const minutes = Math.ceil((entry.resetAt - now) / 60000);
        throw new HttpException(
          `Too many failed sign-in attempts. Try again in ${minutes} minute${minutes === 1 ? '' : 's'}.`,
          HttpStatus.TOO_MANY_REQUESTS,
        );
      }
    }
  }

  recordFailure(ip: string, userId: string, now = Date.now()) {
    if (this.failures.size > 10000) {
      for (const [key, entry] of this.failures) {
        if (entry.resetAt <= now) this.failures.delete(key);
      }
    }
    for (const [key] of this.keys(ip, userId)) {
      const entry = this.failures.get(key);
      if (entry && entry.resetAt > now) entry.count += 1;
      else this.failures.set(key, { count: 1, resetAt: now + WINDOW_MS });
    }
  }

  recordSuccess(ip: string, userId: string) {
    this.failures.delete(this.keys(ip, userId)[0][0]);
  }
}
