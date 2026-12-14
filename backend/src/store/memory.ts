import type {
  AdminRecord, AnnouncementRecord, AuditRecord, ConfigVersionRecord, DeviceRecord, NotificationRecord, SessionRecord, Store,
} from './store.ts';
import { ConfigConflict } from './store.ts';

const clone = <T>(v: T): T => structuredClone(v);

/** In-memory Store used by unit tests and for running without a database. */
export class MemoryStore implements Store {
  admins: Map<string, AdminRecord> = new Map();
  sessions: Map<string, SessionRecord> = new Map();
  configs: ConfigVersionRecord[] = [];
  announcements: Map<string, AnnouncementRecord> = new Map();
  audit: AuditRecord[] = [];
  devices: Map<string, DeviceRecord> = new Map();
  notifications: Map<string, NotificationRecord> = new Map();

  async createAdmin(admin: AdminRecord): Promise<void> {
    for (const a of this.admins.values()) if (a.username === admin.username) throw new Error('username already exists');
    this.admins.set(admin.id, clone(admin));
  }
  async findAdminByUsername(username: string): Promise<AdminRecord | null> {
    for (const a of this.admins.values()) if (a.username === username) return clone(a);
    return null;
  }
  async findAdminById(id: string): Promise<AdminRecord | null> {
    const a = this.admins.get(id);
    return a ? clone(a) : null;
  }
  async updateAdminLoginState(id: string, patch: { failedAttempts: number; lockedUntil: string | null }): Promise<void> {
    const a = this.admins.get(id);
    if (a) {
      a.failedAttempts = patch.failedAttempts;
      a.lockedUntil = patch.lockedUntil;
    }
  }
  async setAdminPassword(id: string, passwordHash: string): Promise<void> {
    const a = this.admins.get(id);
    if (a) a.passwordHash = passwordHash;
  }

  async createSession(session: SessionRecord): Promise<void> {
    this.sessions.set(session.id, clone(session));
  }
  async findSessionByAccessHash(hash: string): Promise<SessionRecord | null> {
    for (const s of this.sessions.values()) if (s.accessHash === hash) return clone(s);
    return null;
  }
  async findSessionByRefreshHash(hash: string): Promise<SessionRecord | null> {
    for (const s of this.sessions.values()) if (s.refreshHash === hash || s.prevRefreshHash === hash) return clone(s);
    return null;
  }
  async updateSessionTokens(id: string, patch: Pick<SessionRecord, 'accessHash' | 'accessExpiresAt' | 'refreshHash' | 'prevRefreshHash' | 'refreshExpiresAt'>): Promise<void> {
    const s = this.sessions.get(id);
    if (s) Object.assign(s, patch);
  }
  async revokeSession(id: string, at: string): Promise<void> {
    const s = this.sessions.get(id);
    if (s && !s.revokedAt) s.revokedAt = at;
  }
  async revokeAdminSessions(adminId: string, at: string): Promise<void> {
    for (const s of this.sessions.values()) if (s.adminId === adminId && !s.revokedAt) s.revokedAt = at;
  }

  async getLatestConfig(): Promise<ConfigVersionRecord | null> {
    const last = this.configs[this.configs.length - 1];
    return last ? clone(last) : null;
  }
  async getConfigVersion(version: number): Promise<ConfigVersionRecord | null> {
    const found = this.configs.find((c) => c.version === version);
    return found ? clone(found) : null;
  }
  async listConfigVersions(limit: number): Promise<ConfigVersionRecord[]> {
    return this.configs.slice(-limit).reverse().map(clone);
  }
  async appendConfigVersion(input: {
    document: unknown; createdBy: string | null; createdByUsername: string | null; note: string;
    rolledBackFrom: number | null; expectedBase: number | null; at: string;
  }): Promise<ConfigVersionRecord> {
    const latest = this.configs[this.configs.length - 1];
    const currentVersion = latest ? latest.version : null;
    if (currentVersion !== input.expectedBase) throw new ConfigConflict(currentVersion);
    const record: ConfigVersionRecord = {
      version: (currentVersion ?? 0) + 1,
      document: clone(input.document),
      createdBy: input.createdBy,
      createdByUsername: input.createdByUsername,
      note: input.note,
      rolledBackFrom: input.rolledBackFrom,
      createdAt: input.at,
    };
    this.configs.push(record);
    return clone(record);
  }

  async createAnnouncement(a: AnnouncementRecord): Promise<void> {
    this.announcements.set(a.id, clone(a));
  }
  async getAnnouncement(id: string): Promise<AnnouncementRecord | null> {
    const a = this.announcements.get(id);
    return a ? clone(a) : null;
  }
  async updateAnnouncement(a: AnnouncementRecord): Promise<void> {
    if (this.announcements.has(a.id)) this.announcements.set(a.id, clone(a));
  }
  async deleteAnnouncement(id: string): Promise<boolean> {
    return this.announcements.delete(id);
  }
  async listAnnouncements(): Promise<AnnouncementRecord[]> {
    return [...this.announcements.values()].map(clone).sort((x, y) => y.createdAt.localeCompare(x.createdAt));
  }

  async appendAudit(record: AuditRecord): Promise<void> {
    this.audit.push(clone(record));
  }
  async listAudit(limit: number): Promise<AuditRecord[]> {
    return this.audit.slice(-limit).reverse().map(clone);
  }

  async upsertDevice(d: DeviceRecord): Promise<void> {
    const cur = this.devices.get(d.token);
    this.devices.set(d.token, clone(cur ? { ...cur, platform: d.platform, appVersion: d.appVersion, locale: d.locale, updatedAt: d.updatedAt } : d));
  }
  async deleteDeviceByToken(token: string): Promise<boolean> {
    return this.devices.delete(token);
  }
  async listDevices(): Promise<DeviceRecord[]> {
    return [...this.devices.values()].map(clone);
  }
  async createNotification(n: NotificationRecord): Promise<void> {
    this.notifications.set(n.id, clone(n));
  }
  async getNotification(id: string): Promise<NotificationRecord | null> {
    const n = this.notifications.get(id);
    return n ? clone(n) : null;
  }
  async updateNotification(n: NotificationRecord): Promise<void> {
    if (this.notifications.has(n.id)) this.notifications.set(n.id, clone(n));
  }
  async listNotifications(): Promise<NotificationRecord[]> {
    return [...this.notifications.values()].map(clone).sort((x, y) => y.createdAt.localeCompare(x.createdAt));
  }
}
