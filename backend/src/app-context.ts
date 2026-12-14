import { AnnouncementService } from './announcements/service.ts';
import { AuditService } from './audit/service.ts';
import { AuthService } from './auth/service.ts';
import { systemClock } from './common/clock.ts';
import type { Clock } from './common/clock.ts';
import { NoopProvider } from './notifications/provider.ts';
import type { PushProvider } from './notifications/provider.ts';
import { NotificationService } from './notifications/service.ts';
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
  notifications: NotificationService;
  loginLimiter: RateLimiter;
  publicLimiter: RateLimiter;
}

export async function buildContext(store: Store, clock: Clock = systemClock, provider: PushProvider = new NoopProvider()): Promise<AppContext> {
  const audit = new AuditService(store, clock);
  const ctx: AppContext = {
    store,
    clock,
    audit,
    auth: new AuthService(store, clock),
    config: new ConfigService(store, clock, audit),
    messages: new AnnouncementService(store, clock, audit),
    notifications: new NotificationService(store, clock, audit, provider),
    loginLimiter: new RateLimiter(20, 60_000, clock),
    publicLimiter: new RateLimiter(240, 60_000, clock),
  };
  await ctx.config.ensureSeeded();
  return ctx;
}
