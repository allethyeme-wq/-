import { randomUUID } from 'node:crypto';
import type { Clock } from '../common/clock.ts';
import type { AuditRecord, Store } from '../store/store.ts';

export interface Actor {
  adminId: string | null;
  username: string | null;
}

export class AuditService {
  store: Store;
  clock: Clock;

  constructor(store: Store, clock: Clock) {
    this.store = store;
    this.clock = clock;
  }

  async record(actor: Actor, action: string, entity: string, entityId: string, details: unknown = {}): Promise<void> {
    await this.store.appendAudit({
      id: randomUUID(),
      adminId: actor.adminId,
      adminUsername: actor.username,
      action,
      entity,
      entityId,
      details,
      at: this.clock.now().toISOString(),
    });
  }

  async list(limit: number): Promise<AuditRecord[]> {
    return this.store.listAudit(Math.min(Math.max(Math.trunc(limit) || 50, 1), 200));
  }
}
