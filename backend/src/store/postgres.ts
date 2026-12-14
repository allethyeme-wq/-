import { Pool } from 'pg';
import type { PoolClient } from 'pg';
import type {
  AdminRecord, AnnouncementRecord, AuditRecord, ConfigVersionRecord, DeviceRecord, NotificationRecord, SessionRecord, Store,
} from './store.ts';
import { ConfigConflict } from './store.ts';

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const CONFIG_LOCK_KEY = 7001;

const iso = (d: Date | string | null): string | null => (d === null ? null : new Date(d).toISOString());
const isoReq = (d: Date | string): string => new Date(d).toISOString();

function adminFrom(r: any): AdminRecord {
  return {
    id: r.id, username: r.username, passwordHash: r.password_hash, permissions: r.permissions,
    disabled: r.disabled, failedAttempts: r.failed_attempts, lockedUntil: iso(r.locked_until), createdAt: isoReq(r.created_at),
  };
}
function sessionFrom(r: any): SessionRecord {
  return {
    id: r.id, adminId: r.admin_id, accessHash: r.access_hash, accessExpiresAt: isoReq(r.access_expires_at),
    refreshHash: r.refresh_hash, prevRefreshHash: r.prev_refresh_hash, refreshExpiresAt: isoReq(r.refresh_expires_at),
    createdAt: isoReq(r.created_at), revokedAt: iso(r.revoked_at), userAgent: r.user_agent,
  };
}
function configFrom(r: any): ConfigVersionRecord {
  return {
    version: r.version, document: r.document, createdBy: r.created_by, createdByUsername: r.created_by_username,
    note: r.note, rolledBackFrom: r.rolled_back_from, createdAt: isoReq(r.created_at),
  };
}
function announcementFrom(r: any): AnnouncementRecord {
  return {
    id: r.id, kind: r.kind, type: r.type, title: r.title, body: r.body, imageUrl: r.image_url, linkUrl: r.link_url,
    platforms: r.platforms, minAppVersion: r.min_app_version, maxAppVersion: r.max_app_version,
    publishAt: isoReq(r.publish_at), expiresAt: iso(r.expires_at), active: r.active, createdBy: r.created_by,
    createdAt: isoReq(r.created_at), updatedAt: isoReq(r.updated_at),
  };
}
function deviceFrom(r: any): DeviceRecord {
  return { id: r.id, platform: r.platform, token: r.token, appVersion: r.app_version, locale: r.locale, createdAt: isoReq(r.created_at), updatedAt: isoReq(r.updated_at) };
}
function notificationFrom(r: any): NotificationRecord {
  return {
    id: r.id, title: r.title, body: r.body, linkUrl: r.link_url, platforms: r.platforms, status: r.status, sent: r.sent, failed: r.failed,
    provider: r.provider, createdBy: r.created_by, createdAt: isoReq(r.created_at), sentAt: iso(r.sent_at),
  };
}
function auditFrom(r: any): AuditRecord {
  return {
    id: r.id, adminId: r.admin_id, adminUsername: r.admin_username, action: r.action, entity: r.entity,
    entityId: r.entity_id, details: r.details, at: isoReq(r.at),
  };
}

export class PostgresStore implements Store {
  readonly pool: Pool;

  constructor(pool: Pool) {
    this.pool = pool;
  }

  static connect(databaseUrl: string): PostgresStore {
    return new PostgresStore(new Pool({ connectionString: databaseUrl, max: 10 }));
  }

  async close(): Promise<void> {
    await this.pool.end();
  }

  async ping(): Promise<void> {
    await this.pool.query('SELECT 1');
  }

  // ---- admins
  async createAdmin(a: AdminRecord): Promise<void> {
    try {
      await this.pool.query(
        `INSERT INTO admins (id, username, password_hash, permissions, disabled, failed_attempts, locked_until, created_at)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8)`,
        [a.id, a.username, a.passwordHash, a.permissions, a.disabled, a.failedAttempts, a.lockedUntil, a.createdAt],
      );
    } catch (e: any) {
      if (e?.code === '23505') throw new Error('username already exists');
      throw e;
    }
  }
  async findAdminByUsername(username: string): Promise<AdminRecord | null> {
    const r = await this.pool.query('SELECT * FROM admins WHERE username = $1', [username]);
    return r.rows[0] ? adminFrom(r.rows[0]) : null;
  }
  async findAdminById(id: string): Promise<AdminRecord | null> {
    if (!UUID.test(id)) return null;
    const r = await this.pool.query('SELECT * FROM admins WHERE id = $1', [id]);
    return r.rows[0] ? adminFrom(r.rows[0]) : null;
  }
  async updateAdminLoginState(id: string, patch: { failedAttempts: number; lockedUntil: string | null }): Promise<void> {
    await this.pool.query('UPDATE admins SET failed_attempts = $2, locked_until = $3 WHERE id = $1', [id, patch.failedAttempts, patch.lockedUntil]);
  }
  async setAdminPassword(id: string, passwordHash: string): Promise<void> {
    await this.pool.query('UPDATE admins SET password_hash = $2 WHERE id = $1', [id, passwordHash]);
  }

  // ---- sessions
  async createSession(s: SessionRecord): Promise<void> {
    await this.pool.query(
      `INSERT INTO sessions (id, admin_id, access_hash, access_expires_at, refresh_hash, prev_refresh_hash, refresh_expires_at, created_at, revoked_at, user_agent)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10)`,
      [s.id, s.adminId, s.accessHash, s.accessExpiresAt, s.refreshHash, s.prevRefreshHash, s.refreshExpiresAt, s.createdAt, s.revokedAt, s.userAgent],
    );
  }
  async findSessionByAccessHash(hash: string): Promise<SessionRecord | null> {
    const r = await this.pool.query('SELECT * FROM sessions WHERE access_hash = $1', [hash]);
    return r.rows[0] ? sessionFrom(r.rows[0]) : null;
  }
  async findSessionByRefreshHash(hash: string): Promise<SessionRecord | null> {
    const r = await this.pool.query('SELECT * FROM sessions WHERE refresh_hash = $1 OR prev_refresh_hash = $1 LIMIT 1', [hash]);
    return r.rows[0] ? sessionFrom(r.rows[0]) : null;
  }
  async updateSessionTokens(
    id: string,
    p: Pick<SessionRecord, 'accessHash' | 'accessExpiresAt' | 'refreshHash' | 'prevRefreshHash' | 'refreshExpiresAt'>,
  ): Promise<void> {
    await this.pool.query(
      `UPDATE sessions SET access_hash=$2, access_expires_at=$3, refresh_hash=$4, prev_refresh_hash=$5, refresh_expires_at=$6 WHERE id=$1`,
      [id, p.accessHash, p.accessExpiresAt, p.refreshHash, p.prevRefreshHash, p.refreshExpiresAt],
    );
  }
  async revokeSession(id: string, at: string): Promise<void> {
    await this.pool.query('UPDATE sessions SET revoked_at = $2 WHERE id = $1 AND revoked_at IS NULL', [id, at]);
  }
  async revokeAdminSessions(adminId: string, at: string): Promise<void> {
    await this.pool.query('UPDATE sessions SET revoked_at = $2 WHERE admin_id = $1 AND revoked_at IS NULL', [adminId, at]);
  }

  // ---- remote config
  async getLatestConfig(): Promise<ConfigVersionRecord | null> {
    const r = await this.pool.query('SELECT * FROM config_versions ORDER BY version DESC LIMIT 1');
    return r.rows[0] ? configFrom(r.rows[0]) : null;
  }
  async getConfigVersion(version: number): Promise<ConfigVersionRecord | null> {
    const r = await this.pool.query('SELECT * FROM config_versions WHERE version = $1', [version]);
    return r.rows[0] ? configFrom(r.rows[0]) : null;
  }
  async listConfigVersions(limit: number): Promise<ConfigVersionRecord[]> {
    const r = await this.pool.query('SELECT * FROM config_versions ORDER BY version DESC LIMIT $1', [limit]);
    return r.rows.map(configFrom);
  }
  async appendConfigVersion(input: {
    document: unknown; createdBy: string | null; createdByUsername: string | null; note: string;
    rolledBackFrom: number | null; expectedBase: number | null; at: string;
  }): Promise<ConfigVersionRecord> {
    const client: PoolClient = await this.pool.connect();
    try {
      await client.query('BEGIN');
      // Serialise writers so "latest version" cannot change between the check and the insert.
      await client.query('SELECT pg_advisory_xact_lock($1)', [CONFIG_LOCK_KEY]);
      const cur = await client.query('SELECT COALESCE(MAX(version), 0) AS v FROM config_versions');
      const current: number = Number(cur.rows[0].v);
      const currentVersion = current === 0 ? null : current;
      if (currentVersion !== input.expectedBase) {
        await client.query('ROLLBACK');
        throw new ConfigConflict(currentVersion);
      }
      const ins = await client.query(
        `INSERT INTO config_versions (version, document, created_by, created_by_username, note, rolled_back_from, created_at)
         VALUES ($1,$2::jsonb,$3,$4,$5,$6,$7) RETURNING *`,
        [current + 1, JSON.stringify(input.document), input.createdBy, input.createdByUsername, input.note, input.rolledBackFrom, input.at],
      );
      await client.query('COMMIT');
      return configFrom(ins.rows[0]);
    } catch (e) {
      if (!(e instanceof ConfigConflict)) {
        try { await client.query('ROLLBACK'); } catch { /* already rolled back */ }
      }
      throw e;
    } finally {
      client.release();
    }
  }

  // ---- announcements
  async createAnnouncement(a: AnnouncementRecord): Promise<void> {
    await this.pool.query(
      `INSERT INTO announcements (id, kind, type, title, body, image_url, link_url, platforms, min_app_version, max_app_version, publish_at, expires_at, active, created_by, created_at, updated_at)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16)`,
      [a.id, a.kind, a.type, a.title, a.body, a.imageUrl, a.linkUrl, a.platforms, a.minAppVersion, a.maxAppVersion, a.publishAt, a.expiresAt, a.active, a.createdBy, a.createdAt, a.updatedAt],
    );
  }
  async getAnnouncement(id: string): Promise<AnnouncementRecord | null> {
    if (!UUID.test(id)) return null;
    const r = await this.pool.query('SELECT * FROM announcements WHERE id = $1', [id]);
    return r.rows[0] ? announcementFrom(r.rows[0]) : null;
  }
  async updateAnnouncement(a: AnnouncementRecord): Promise<void> {
    await this.pool.query(
      `UPDATE announcements SET kind=$2, type=$3, title=$4, body=$5, image_url=$6, link_url=$7, platforms=$8, min_app_version=$9,
         max_app_version=$10, publish_at=$11, expires_at=$12, active=$13, updated_at=$14 WHERE id=$1`,
      [a.id, a.kind, a.type, a.title, a.body, a.imageUrl, a.linkUrl, a.platforms, a.minAppVersion, a.maxAppVersion, a.publishAt, a.expiresAt, a.active, a.updatedAt],
    );
  }
  async deleteAnnouncement(id: string): Promise<boolean> {
    if (!UUID.test(id)) return false;
    const r = await this.pool.query('DELETE FROM announcements WHERE id = $1', [id]);
    return (r.rowCount ?? 0) > 0;
  }
  async listAnnouncements(): Promise<AnnouncementRecord[]> {
    const r = await this.pool.query('SELECT * FROM announcements ORDER BY created_at DESC');
    return r.rows.map(announcementFrom);
  }

  // ---- push devices + notifications
  async upsertDevice(d: DeviceRecord): Promise<void> {
    await this.pool.query(
      `INSERT INTO devices (id, platform, token, app_version, locale, created_at, updated_at) VALUES ($1,$2,$3,$4,$5,$6,$7)
       ON CONFLICT (token) DO UPDATE SET platform=EXCLUDED.platform, app_version=EXCLUDED.app_version, locale=EXCLUDED.locale, updated_at=EXCLUDED.updated_at`,
      [d.id, d.platform, d.token, d.appVersion, d.locale, d.createdAt, d.updatedAt],
    );
  }
  async deleteDeviceByToken(token: string): Promise<boolean> {
    const r = await this.pool.query('DELETE FROM devices WHERE token = $1', [token]);
    return (r.rowCount ?? 0) > 0;
  }
  async listDevices(): Promise<DeviceRecord[]> {
    const r = await this.pool.query('SELECT * FROM devices ORDER BY created_at');
    return r.rows.map(deviceFrom);
  }
  async createNotification(n: NotificationRecord): Promise<void> {
    await this.pool.query(
      `INSERT INTO notifications (id, title, body, link_url, platforms, status, sent, failed, provider, created_by, created_at, sent_at)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12)`,
      [n.id, n.title, n.body, n.linkUrl, n.platforms, n.status, n.sent, n.failed, n.provider, n.createdBy, n.createdAt, n.sentAt],
    );
  }
  async getNotification(id: string): Promise<NotificationRecord | null> {
    if (!UUID.test(id)) return null;
    const r = await this.pool.query('SELECT * FROM notifications WHERE id = $1', [id]);
    return r.rows[0] ? notificationFrom(r.rows[0]) : null;
  }
  async updateNotification(n: NotificationRecord): Promise<void> {
    await this.pool.query('UPDATE notifications SET status=$2, sent=$3, failed=$4, provider=$5, sent_at=$6 WHERE id=$1', [n.id, n.status, n.sent, n.failed, n.provider, n.sentAt]);
  }
  async listNotifications(): Promise<NotificationRecord[]> {
    const r = await this.pool.query('SELECT * FROM notifications ORDER BY created_at DESC LIMIT 200');
    return r.rows.map(notificationFrom);
  }

  // ---- audit
  async appendAudit(a: AuditRecord): Promise<void> {
    await this.pool.query(
      `INSERT INTO audit_log (id, admin_id, admin_username, action, entity, entity_id, details, at) VALUES ($1,$2,$3,$4,$5,$6,$7::jsonb,$8)`,
      [a.id, a.adminId, a.adminUsername, a.action, a.entity, a.entityId, JSON.stringify(a.details ?? {}), a.at],
    );
  }
  async listAudit(limit: number): Promise<AuditRecord[]> {
    const r = await this.pool.query('SELECT * FROM audit_log ORDER BY at DESC, id DESC LIMIT $1', [limit]);
    return r.rows.map(auditFrom);
  }
}
