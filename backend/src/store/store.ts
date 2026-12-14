// Storage contract. Implemented by MemoryStore (tests, local use) and
// PostgresStore (production). Services depend only on this interface.

export interface AdminRecord {
  id: string;
  username: string;
  passwordHash: string;
  permissions: string[];
  disabled: boolean;
  failedAttempts: number;
  lockedUntil: string | null;
  createdAt: string;
}

export interface SessionRecord {
  id: string;
  adminId: string;
  accessHash: string;
  accessExpiresAt: string;
  refreshHash: string;
  prevRefreshHash: string | null;
  refreshExpiresAt: string;
  createdAt: string;
  revokedAt: string | null;
  userAgent: string;
}

export interface ConfigVersionRecord {
  version: number;
  document: unknown;
  createdBy: string | null;
  createdByUsername: string | null;
  note: string;
  rolledBackFrom: number | null;
  createdAt: string;
}

export interface AnnouncementRecord {
  id: string;
  kind: 'message' | 'ad';
  type: 'info' | 'success' | 'warning' | 'urgent';
  title: string;
  body: string;
  imageUrl: string;
  linkUrl: string;
  platforms: string[];
  minAppVersion: string;
  maxAppVersion: string;
  publishAt: string;
  expiresAt: string | null;
  active: boolean;
  createdBy: string | null;
  createdAt: string;
  updatedAt: string;
}

export interface DeviceRecord {
  id: string;
  platform: 'android' | 'ios';
  token: string;
  appVersion: string;
  locale: string;
  createdAt: string;
  updatedAt: string;
}

export interface NotificationRecord {
  id: string;
  title: string;
  body: string;
  linkUrl: string;
  platforms: string[];
  status: 'draft' | 'sent';
  sent: number;
  failed: number;
  provider: string;
  createdBy: string | null;
  createdAt: string;
  sentAt: string | null;
}

export interface AuditRecord {
  id: string;
  adminId: string | null;
  adminUsername: string | null;
  action: string;
  entity: string;
  entityId: string;
  details: unknown;
  at: string;
}

export interface Store {
  // admins
  createAdmin(admin: AdminRecord): Promise<void>;
  findAdminByUsername(username: string): Promise<AdminRecord | null>;
  findAdminById(id: string): Promise<AdminRecord | null>;
  updateAdminLoginState(id: string, patch: { failedAttempts: number; lockedUntil: string | null }): Promise<void>;
  setAdminPassword(id: string, passwordHash: string): Promise<void>;

  // sessions
  createSession(session: SessionRecord): Promise<void>;
  findSessionByAccessHash(hash: string): Promise<SessionRecord | null>;
  /** Matches the current OR the previous refresh hash (to detect reuse). */
  findSessionByRefreshHash(hash: string): Promise<SessionRecord | null>;
  updateSessionTokens(id: string, patch: Pick<SessionRecord, 'accessHash' | 'accessExpiresAt' | 'refreshHash' | 'prevRefreshHash' | 'refreshExpiresAt'>): Promise<void>;
  revokeSession(id: string, at: string): Promise<void>;
  revokeAdminSessions(adminId: string, at: string): Promise<void>;

  // remote config (append-only, versioned)
  getLatestConfig(): Promise<ConfigVersionRecord | null>;
  getConfigVersion(version: number): Promise<ConfigVersionRecord | null>;
  listConfigVersions(limit: number): Promise<ConfigVersionRecord[]>;
  /**
   * Atomically appends a version. Throws ConfigConflict when the latest
   * version number differs from expectedBase (null = store must be empty).
   */
  appendConfigVersion(input: {
    document: unknown;
    createdBy: string | null;
    createdByUsername: string | null;
    note: string;
    rolledBackFrom: number | null;
    expectedBase: number | null;
    at: string;
  }): Promise<ConfigVersionRecord>;

  // announcements
  createAnnouncement(a: AnnouncementRecord): Promise<void>;
  getAnnouncement(id: string): Promise<AnnouncementRecord | null>;
  updateAnnouncement(a: AnnouncementRecord): Promise<void>;
  deleteAnnouncement(id: string): Promise<boolean>;
  listAnnouncements(): Promise<AnnouncementRecord[]>;

  // push devices + notifications
  /** Inserts, or refreshes the existing row with the same token. */
  upsertDevice(d: DeviceRecord): Promise<void>;
  deleteDeviceByToken(token: string): Promise<boolean>;
  listDevices(): Promise<DeviceRecord[]>;
  createNotification(n: NotificationRecord): Promise<void>;
  getNotification(id: string): Promise<NotificationRecord | null>;
  updateNotification(n: NotificationRecord): Promise<void>;
  listNotifications(): Promise<NotificationRecord[]>;

  // audit
  appendAudit(record: AuditRecord): Promise<void>;
  listAudit(limit: number): Promise<AuditRecord[]>;
}

/** Raised by appendConfigVersion when the caller's base version is stale. */
export class ConfigConflict extends Error {
  currentVersion: number | null;

  constructor(currentVersion: number | null) {
    super('Config version conflict');
    this.name = 'ConfigConflict';
    this.currentVersion = currentVersion;
  }
}
