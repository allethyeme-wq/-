import { AnnouncementService } from '../../src/announcements/service.ts';
import { AuditService } from '../../src/audit/service.ts';
import { AuthService, createAdmin } from '../../src/auth/service.ts';
import type { AuthOptions } from '../../src/auth/service.ts';
import type { Clock } from '../../src/common/clock.ts';
import { ConfigService } from '../../src/remote-config/service.ts';
import { MemoryStore } from '../../src/store/memory.ts';

export class FakeClock implements Clock {
  t: number;

  constructor(iso = '2026-12-11T10:00:00.000Z') {
    this.t = new Date(iso).getTime();
  }
  now(): Date {
    return new Date(this.t);
  }
  advance(ms: number): void {
    this.t += ms;
  }
}

export const STRONG = 'Correct-Horse-9-Battery';

export async function makeWorld(opts: Partial<AuthOptions> = {}) {
  const store = new MemoryStore();
  const clock = new FakeClock();
  const audit = new AuditService(store, clock);
  const auth = new AuthService(store, clock, opts);
  const config = new ConfigService(store, clock, audit);
  const messages = new AnnouncementService(store, clock, audit);
  await config.ensureSeeded();
  const admin = await createAdmin(store, { username: 'Owner', password: STRONG }, clock);
  const actor = { adminId: admin.id, username: admin.username };
  return { store, clock, audit, auth, config, messages, admin, actor };
}
