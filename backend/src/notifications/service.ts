import { randomUUID } from 'node:crypto';
import type { Actor, AuditService } from '../audit/service.ts';
import type { Clock } from '../common/clock.ts';
import { badRequest, conflict, notFound } from '../common/errors.ts';
import { LIMITS } from '../remote-config/known-ids.generated.ts';
import { isHttpsUrl } from '../remote-config/validate.ts';
import type { DeviceRecord, NotificationRecord, Store } from '../store/store.ts';
import type { PushProvider } from './provider.ts';

const PLATFORMS = ['android', 'ios'];
const hasControl = (s: string): boolean => /[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/.test(s);

export function validateDevice(input: any): { token: string; platform: 'android' | 'ios'; appVersion: string; locale: string } {
  if (typeof input !== 'object' || input === null) throw badRequest('body must be an object');
  const { token, platform, appVersion = '', locale = '' } = input;
  if (typeof token !== 'string' || token.length < 20 || token.length > 4096 || /\s/.test(token)) throw badRequest('token is invalid');
  if (!PLATFORMS.includes(platform)) throw badRequest('platform must be android or ios');
  if (typeof appVersion !== 'string' || appVersion.length > 20) throw badRequest('appVersion is invalid');
  if (typeof locale !== 'string' || locale.length > 20) throw badRequest('locale is invalid');
  return { token, platform, appVersion, locale };
}

export function validateNotification(input: any): { title: string; body: string; linkUrl: string; platforms: string[] } {
  if (typeof input !== 'object' || input === null) throw badRequest('body must be an object');
  const errors: string[] = [];
  const title = typeof input.title === 'string' ? input.title.trim() : '';
  const body = typeof input.body === 'string' ? input.body : '';
  const linkUrl = input.linkUrl === undefined ? '' : input.linkUrl;
  const platforms = input.platforms === undefined ? [] : input.platforms;
  if (title === '') errors.push('title is required');
  if (title.length > LIMITS.maxMessageTitleLength) errors.push(`title must be at most ${LIMITS.maxMessageTitleLength} characters`);
  if (body.length > 240) errors.push('body must be at most 240 characters');
  if (hasControl(title) || hasControl(body)) errors.push('text contains control characters');
  if (typeof linkUrl !== 'string' || (linkUrl !== '' && !isHttpsUrl(linkUrl))) errors.push('linkUrl must be an https URL');
  if (!Array.isArray(platforms) || platforms.some((p) => !PLATFORMS.includes(p as string))) errors.push('platforms must be android and/or ios');
  for (const k of Object.keys(input)) if (!['title', 'body', 'linkUrl', 'platforms'].includes(k)) errors.push(`unknown field "${k}"`);
  if (errors.length) throw badRequest('invalid notification', errors);
  return { title, body, linkUrl: linkUrl as string, platforms: platforms as string[] };
}

export class NotificationService {
  store: Store;
  clock: Clock;
  audit: AuditService;
  provider: PushProvider;

  constructor(store: Store, clock: Clock, audit: AuditService, provider: PushProvider) {
    this.store = store;
    this.clock = clock;
    this.audit = audit;
    this.provider = provider;
  }

  async registerDevice(input: unknown): Promise<void> {
    const d = validateDevice(input);
    const now = this.clock.now().toISOString();
    await this.store.upsertDevice({ id: randomUUID(), ...d, createdAt: now, updatedAt: now });
  }

  async unregisterDevice(input: unknown): Promise<void> {
    const token = (input as any)?.token;
    if (typeof token !== 'string' || token.length > 4096) throw badRequest('token is invalid');
    await this.store.deleteDeviceByToken(token);
  }

  async stats(): Promise<{ android: number; ios: number }> {
    const all = await this.store.listDevices();
    return { android: all.filter((d) => d.platform === 'android').length, ios: all.filter((d) => d.platform === 'ios').length };
  }

  async list(): Promise<NotificationRecord[]> {
    return this.store.listNotifications();
  }

  async create(actor: Actor, input: unknown): Promise<NotificationRecord> {
    const v = validateNotification(input);
    const now = this.clock.now().toISOString();
    const n: NotificationRecord = {
      id: randomUUID(), ...v, status: 'draft', sent: 0, failed: 0, createdBy: actor.adminId, createdAt: now, sentAt: null, provider: '',
    };
    await this.store.createNotification(n);
    await this.audit.record(actor, 'notification.create', 'notification', n.id, { title: n.title });
    return n;
  }

  /** Sends once; a notification already sent cannot be sent again (no accidental duplicates). */
  async send(actor: Actor, id: string): Promise<NotificationRecord> {
    const n = await this.store.getNotification(id);
    if (!n) throw notFound('Notification not found');
    if (n.status === 'sent') throw conflict('Notification was already sent');
    const devices = (await this.store.listDevices()).filter((d) => n.platforms.length === 0 || n.platforms.includes(d.platform));
    let sent = 0;
    let failed = 0;
    for (let i = 0; i < devices.length; i += 500) {
      const batch = devices.slice(i, i + 500);
      const r = await this.provider.send(batch.map((d) => ({ platform: d.platform, token: d.token })), { title: n.title, body: n.body, linkUrl: n.linkUrl });
      sent += r.sent;
      failed += r.failed;
      for (const t of r.invalidTokens) await this.store.deleteDeviceByToken(t);
    }
    const done: NotificationRecord = { ...n, status: 'sent', sent, failed, sentAt: this.clock.now().toISOString(), provider: this.provider.name };
    await this.store.updateNotification(done);
    await this.audit.record(actor, 'notification.send', 'notification', n.id, { sent, failed, provider: this.provider.name });
    return done;
  }
}
export type { DeviceRecord };
