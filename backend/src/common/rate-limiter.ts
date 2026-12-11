import type { Clock } from './clock.ts';

export interface RateResult {
  allowed: boolean;
  retryAfterSec: number;
}

/** Fixed-window counter per key. In-memory: fine for one server process. */
export class RateLimiter {
  limit: number;
  windowMs: number;
  clock: Clock;
  hits: Map<string, { start: number; count: number }>;

  constructor(limit: number, windowMs: number, clock: Clock) {
    this.limit = limit;
    this.windowMs = windowMs;
    this.clock = clock;
    this.hits = new Map();
  }

  hit(key: string): RateResult {
    const now = this.clock.now().getTime();
    if (this.hits.size > 10000) this.sweep(now);
    const entry = this.hits.get(key);
    if (!entry || now - entry.start >= this.windowMs) {
      this.hits.set(key, { start: now, count: 1 });
      return { allowed: true, retryAfterSec: 0 };
    }
    entry.count += 1;
    if (entry.count > this.limit) {
      return { allowed: false, retryAfterSec: Math.max(1, Math.ceil((entry.start + this.windowMs - now) / 1000)) };
    }
    return { allowed: true, retryAfterSec: 0 };
  }

  sweep(now: number): void {
    for (const [k, v] of this.hits) if (now - v.start >= this.windowMs) this.hits.delete(k);
  }
}
