import { randomUUID } from 'node:crypto';
import type { Clock } from '../common/clock.ts';
import { badRequest, notFound } from '../common/errors.ts';
import { compareVersions, parseVersion } from '../common/semver.ts';
import type { Actor, AuditService } from '../audit/service.ts';
import { LIMITS } from '../remote-config/known-ids.generated.ts';
import { isHttpsUrl } from '../remote-config/validate.ts';
import type { AnnouncementRecord, Store } from '../store/store.ts';

export const KINDS = ['message', 'ad'] as const;
export const TYPES = ['info', 'success', 'warning', 'urgent'] as const;
export const PLATFORMS = ['android', 'ios'] as const;

export type AnnouncementStatus = 'paused' | 'scheduled' | 'live' | 'expired';

export interface AdminAnnouncement extends AnnouncementRecord {
  status: AnnouncementStatus;
}

export interface PublicAnnouncement {
  id: string;
  kind: string;
  type: string;
  title: string;
  body: string;
  imageUrl: string;
  linkUrl: string;
  publishAt: string;
  expiresAt: string | null;
}

type Obj = Record<string, unknown>;
const isObj = (v: unknown): v is Obj => typeof v === 'object' && v !== null && !Array.isArray(v);
const hasControl = (s: string): boolean => /[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/.test(s);

function parseDate(errors: string[], path: string, v: unknown): string | null {
  if (typeof v !== 'string' || v.length > 40) {
    errors.push(`${path} must be an ISO date string`);
    return null;
  }
  const t = new Date(v);
  if (Number.isNaN(t.getTime())) {
    errors.push(`${path} is not a valid date`);
    return null;
  }
  return t.toISOString();
}

export function statusOf(a: AnnouncementRecord, now: Date): AnnouncementStatus {
  if (!a.active) return 'paused';
  if (new Date(a.publishAt).getTime() > now.getTime()) return 'scheduled';
  if (a.expiresAt !== null && new Date(a.expiresAt).getTime() <= now.getTime()) return 'expired';
  return 'live';
}

/** Validates a full announcement body (create) or the merged result (update). */
export function validateAnnouncement(
  input: unknown,
  now: Date,
): { value: Omit<AnnouncementRecord, 'id' | 'createdBy' | 'createdAt' | 'updatedAt'> | null; errors: string[] } {
  const errors: string[] = [];
  if (!isObj(input)) return { value: null, errors: ['body must be an object'] };
  const allowed = ['kind', 'type', 'title', 'body', 'imageUrl', 'linkUrl', 'platforms', 'minAppVersion', 'maxAppVersion', 'publishAt', 'expiresAt', 'active'];
  for (const k of Object.keys(input)) if (!allowed.includes(k)) errors.push(`unknown field "${k}"`);

  const kind = (input.kind ?? 'message') as string;
  if (!(KINDS as readonly string[]).includes(kind)) errors.push('kind must be message or ad');
  const type = (input.type ?? 'info') as string;
  if (!(TYPES as readonly string[]).includes(type)) errors.push('type must be info, success, warning or urgent');

  const text = (path: string, v: unknown, max: number, required: boolean): string => {
    if (v === undefined || v === null) v = '';
    if (typeof v !== 'string') { errors.push(`${path} must be a string`); return ''; }
    if (required && v.trim() === '') errors.push(`${path} is required`);
    if (v.length > max) errors.push(`${path} must be at most ${max} characters`);
    if (hasControl(v)) errors.push(`${path} contains control characters`);
    return v;
  };
  const title = text('title', input.title, LIMITS.maxMessageTitleLength, true).trim();
  const body = text('body', input.body, LIMITS.maxMessageBodyLength, false);
  const imageUrl = text('imageUrl', input.imageUrl, 500, false);
  const linkUrl = text('linkUrl', input.linkUrl, 500, false);
  if (imageUrl !== '' && !isHttpsUrl(imageUrl)) errors.push('imageUrl must be an https URL');
  if (linkUrl !== '' && !isHttpsUrl(linkUrl)) errors.push('linkUrl must be an https URL');

  const platforms: string[] = [];
  if (input.platforms !== undefined) {
    if (!Array.isArray(input.platforms)) errors.push('platforms must be an array');
    else {
      for (const p of input.platforms) {
        if (typeof p !== 'string' || !(PLATFORMS as readonly string[]).includes(p)) errors.push(`unknown platform "${String(p)}"`);
        else if (!platforms.includes(p)) platforms.push(p);
      }
    }
  }
  const minAppVersion = text('minAppVersion', input.minAppVersion, 20, false);
  const maxAppVersion = text('maxAppVersion', input.maxAppVersion, 20, false);
  if (minAppVersion !== '' && !parseVersion(minAppVersion)) errors.push('minAppVersion must look like 1.2.3');
  if (maxAppVersion !== '' && !parseVersion(maxAppVersion)) errors.push('maxAppVersion must look like 1.2.3');
  if (minAppVersion !== '' && maxAppVersion !== '') {
    const c = compareVersions(minAppVersion, maxAppVersion);
    if (c !== null && c > 0) errors.push('minAppVersion must not be greater than maxAppVersion');
  }

  const publishAt = input.publishAt === undefined || input.publishAt === null ? now.toISOString() : parseDate(errors, 'publishAt', input.publishAt);
  let expiresAt: string | null = null;
  if (input.expiresAt !== undefined && input.expiresAt !== null) expiresAt = parseDate(errors, 'expiresAt', input.expiresAt);
  if (publishAt && expiresAt && new Date(expiresAt).getTime() <= new Date(publishAt).getTime()) errors.push('expiresAt must be after publishAt');

  const active = input.active === undefined ? true : input.active;
  if (typeof active !== 'boolean') errors.push('active must be boolean');

  if (errors.length) return { value: null, errors };
  return {
    value: {
      kind: kind as 'message' | 'ad', type: type as 'info', title, body, imageUrl, linkUrl, platforms,
      minAppVersion, maxAppVersion, publishAt: publishAt as string, expiresAt, active: active as boolean,
    },
    errors: [],
  };
}

export function isVisibleTo(a: AnnouncementRecord, now: Date, platform: string | undefined, appVersion: string | undefined): boolean {
  if (statusOf(a, now) !== 'live') return false;
  if (a.platforms.length > 0 && (!platform || !a.platforms.includes(platform))) return false;
  if (a.minAppVersion !== '' || a.maxAppVersion !== '') {
    if (!appVersion || !parseVersion(appVersion)) return false;
    if (a.minAppVersion !== '') {
      const c = compareVersions(appVersion, a.minAppVersion);
      if (c === null || c < 0) return false;
    }
    if (a.maxAppVersion !== '') {
      const c = compareVersions(appVersion, a.maxAppVersion);
      if (c === null || c > 0) return false;
    }
  }
  return true;
}

const URGENCY: Record<string, number> = { urgent: 0, warning: 1, success: 2, info: 3 };

export class AnnouncementService {
  store: Store;
  clock: Clock;
  audit: AuditService;

  constructor(store: Store, clock: Clock, audit: AuditService) {
    this.store = store;
    this.clock = clock;
    this.audit = audit;
  }

  async listPublic(platform: unknown, appVersion: unknown): Promise<PublicAnnouncement[]> {
    const p = typeof platform === 'string' && (PLATFORMS as readonly string[]).includes(platform) ? platform : undefined;
    const v = typeof appVersion === 'string' && appVersion.length <= 20 ? appVersion : undefined;
    const now = this.clock.now();
    const all = await this.store.listAnnouncements();
    return all
      .filter((a) => isVisibleTo(a, now, p, v))
      .sort((x, y) => (URGENCY[x.type] ?? 9) - (URGENCY[y.type] ?? 9) || y.publishAt.localeCompare(x.publishAt))
      .slice(0, 50)
      .map((a) => ({
        id: a.id, kind: a.kind, type: a.type, title: a.title, body: a.body, imageUrl: a.imageUrl,
        linkUrl: a.linkUrl, publishAt: a.publishAt, expiresAt: a.expiresAt,
      }));
  }

  async listAdmin(): Promise<AdminAnnouncement[]> {
    const now = this.clock.now();
    return (await this.store.listAnnouncements()).map((a) => ({ ...a, status: statusOf(a, now) }));
  }

  async get(id: string): Promise<AdminAnnouncement> {
    const a = await this.store.getAnnouncement(id);
    if (!a) throw notFound('Message not found');
    return { ...a, status: statusOf(a, this.clock.now()) };
  }

  async create(actor: Actor, input: unknown): Promise<AdminAnnouncement> {
    const now = this.clock.now();
    const v = validateAnnouncement(input, now);
    if (!v.value) throw badRequest('Invalid message', v.errors);
    const record: AnnouncementRecord = {
      ...v.value, id: randomUUID(), createdBy: actor.adminId, createdAt: now.toISOString(), updatedAt: now.toISOString(),
    };
    await this.store.createAnnouncement(record);
    await this.audit.record(actor, 'message.create', 'message', record.id, { title: record.title, kind: record.kind });
    return { ...record, status: statusOf(record, now) };
  }

  /** Partial update: provided fields replace the stored ones, then everything is re-validated. */
  async update(actor: Actor, id: string, patch: unknown): Promise<AdminAnnouncement> {
    if (!isObj(patch)) throw badRequest('body must be an object');
    const existing = await this.store.getAnnouncement(id);
    if (!existing) throw notFound('Message not found');
    const now = this.clock.now();
    const merged: Obj = {
      kind: existing.kind, type: existing.type, title: existing.title, body: existing.body, imageUrl: existing.imageUrl,
      linkUrl: existing.linkUrl, platforms: existing.platforms, minAppVersion: existing.minAppVersion,
      maxAppVersion: existing.maxAppVersion, publishAt: existing.publishAt, expiresAt: existing.expiresAt, active: existing.active,
      ...patch,
    };
    const v = validateAnnouncement(merged, now);
    if (!v.value) throw badRequest('Invalid message', v.errors);
    const record: AnnouncementRecord = { ...existing, ...v.value, updatedAt: now.toISOString() };
    await this.store.updateAnnouncement(record);
    await this.audit.record(actor, 'message.update', 'message', id, { fields: Object.keys(patch) });
    return { ...record, status: statusOf(record, now) };
  }

  async remove(actor: Actor, id: string): Promise<void> {
    const existing = await this.store.getAnnouncement(id);
    if (!existing) throw notFound('Message not found');
    await this.store.deleteAnnouncement(id);
    await this.audit.record(actor, 'message.delete', 'message', id, { title: existing.title });
  }
}
