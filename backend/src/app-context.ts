import { AnnouncementService } from './announcements/service.ts';
import { AuditService } from './audit/service.ts';
import { AuthService } from './auth/service.ts';
import { systemClock } from './common/clock.ts';
import type { Clock } from './common/clock.ts';
import { RateLimiter } from './common/rate-limiter.ts';
import { ConfigService } from './remote-config/service.ts';
import type { Store } from './store/store.ts';

export const APP_CONTEXT = 'APP_CONTEXT';

export interface AppContext {
  store: Store;
  clock: Clock;
  audit: AuditService;
  auth: AuthService;
  config: ConfigService;
  messages: AnnouncementService;
  loginLimiter: RateLimiter;
  publicLimiter: RateLimiter;
}

export async function buildContext(store: Store, clock: Clock = systemClock): Promise<AppContext> {
  const audit = new AuditService(store, clock);
  const ctx: AppContext = {
    store,
    clock,
    audit,
    auth: new AuthService(store, clock),
    config: new ConfigService(store, clock, audit),
    messages: new AnnouncementService(store, clock, audit),
    loginLimiter: new RateLimiter(20, 60_000, clock),
    publicLimiter: new RateLimiter(240, 60_000, clock),
  };
  await ctx.config.ensureSeeded();
  return ctx;
}
