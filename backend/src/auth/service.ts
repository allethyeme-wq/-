import { randomUUID } from 'node:crypto';
import type { Clock } from '../common/clock.ts';
import { badRequest, forbidden, unauthorized } from '../common/errors.ts';
import { dummyHash, hashPassword, passwordPolicyErrors, verifyPassword } from '../crypto/password.ts';
import { hashToken, newToken } from '../crypto/tokens.ts';
import type { AdminRecord, SessionRecord, Store } from '../store/store.ts';
import { ALL_PERMISSIONS, hasPermission } from './permissions.ts';

export interface AuthOptions {
  accessTtlMs: number;
  refreshTtlMs: number;
  maxFailedAttempts: number;
  lockMs: number;
}

export const DEFAULT_AUTH_OPTIONS: AuthOptions = {
  accessTtlMs: 30 * 60 * 1000,
  refreshTtlMs: 30 * 24 * 60 * 60 * 1000,
  maxFailedAttempts: 5,
  lockMs: 15 * 60 * 1000,
};

export interface PublicAdmin {
  id: string;
  username: string;
  permissions: string[];
}

export interface TokenPair {
  accessToken: string;
  accessExpiresAt: string;
  refreshToken: string;
  refreshExpiresAt: string;
}

export interface AuthContext {
  admin: PublicAdmin;
  sessionId: string;
}

const INVALID = 'Invalid username or password';

function toPublic(a: AdminRecord): PublicAdmin {
  return { id: a.id, username: a.username, permissions: [...a.permissions] };
}

export class AuthService {
  store: Store;
  clock: Clock;
  opts: AuthOptions;

  constructor(store: Store, clock: Clock, opts: Partial<AuthOptions> = {}) {
    this.store = store;
    this.clock = clock;
    this.opts = { ...DEFAULT_AUTH_OPTIONS, ...opts };
  }

  private issue(): { access: string; refresh: string; accessExpiresAt: string; refreshExpiresAt: string } {
    const now = this.clock.now().getTime();
    return {
      access: newToken(),
      refresh: newToken(),
      accessExpiresAt: new Date(now + this.opts.accessTtlMs).toISOString(),
      refreshExpiresAt: new Date(now + this.opts.refreshTtlMs).toISOString(),
    };
  }

  async login(usernameInput: unknown, passwordInput: unknown, userAgent = ''): Promise<{ admin: PublicAdmin; tokens: TokenPair }> {
    if (typeof usernameInput !== 'string' || typeof passwordInput !== 'string' || !usernameInput || !passwordInput) {
      throw badRequest('username and password are required');
    }
    if (usernameInput.length > 64 || passwordInput.length > 200) throw unauthorized(INVALID, 'invalid_credentials');
    const username = usernameInput.trim().toLowerCase();
    const admin = await this.store.findAdminByUsername(username);
    const now = this.clock.now();

    if (!admin) {
      await verifyPassword(passwordInput, await dummyHash()); // equalise timing
      throw unauthorized(INVALID, 'invalid_credentials');
    }
    const locked = admin.lockedUntil !== null && new Date(admin.lockedUntil).getTime() > now.getTime();
    if (locked || admin.disabled) {
      await verifyPassword(passwordInput, await dummyHash());
      throw unauthorized(INVALID, 'invalid_credentials'); // same answer: do not reveal state
    }

    const ok = await verifyPassword(passwordInput, admin.passwordHash);
    if (!ok) {
      const failed = admin.failedAttempts + 1;
      if (failed >= this.opts.maxFailedAttempts) {
        await this.store.updateAdminLoginState(admin.id, {
          failedAttempts: 0,
          lockedUntil: new Date(now.getTime() + this.opts.lockMs).toISOString(),
        });
      } else {
        await this.store.updateAdminLoginState(admin.id, { failedAttempts: failed, lockedUntil: null });
      }
      throw unauthorized(INVALID, 'invalid_credentials');
    }

    await this.store.updateAdminLoginState(admin.id, { failedAttempts: 0, lockedUntil: null });
    const t = this.issue();
    const session: SessionRecord = {
      id: randomUUID(),
      adminId: admin.id,
      accessHash: hashToken(t.access),
      accessExpiresAt: t.accessExpiresAt,
      refreshHash: hashToken(t.refresh),
      prevRefreshHash: null,
      refreshExpiresAt: t.refreshExpiresAt,
      createdAt: now.toISOString(),
      revokedAt: null,
      userAgent: userAgent.slice(0, 200),
    };
    await this.store.createSession(session);
    return {
      admin: toPublic(admin),
      tokens: {
        accessToken: t.access,
        accessExpiresAt: t.accessExpiresAt,
        refreshToken: t.refresh,
        refreshExpiresAt: t.refreshExpiresAt,
      },
    };
  }

  async refresh(refreshToken: unknown): Promise<{ admin: PublicAdmin; tokens: TokenPair }> {
    if (typeof refreshToken !== 'string' || !refreshToken || refreshToken.length > 200) throw unauthorized('Invalid refresh token', 'invalid_refresh');
    const hash = hashToken(refreshToken);
    const session = await this.store.findSessionByRefreshHash(hash);
    const nowDate = this.clock.now();
    if (!session) throw unauthorized('Invalid refresh token', 'invalid_refresh');
    const nowIso = nowDate.toISOString();

    if (session.revokedAt) throw unauthorized('Session ended', 'session_revoked');
    if (session.prevRefreshHash === hash) {
      // An old refresh token was replayed: assume theft, end the session.
      await this.store.revokeSession(session.id, nowIso);
      throw unauthorized('Refresh token reuse detected; please sign in again', 'token_reuse');
    }
    if (new Date(session.refreshExpiresAt).getTime() <= nowDate.getTime()) throw unauthorized('Session expired', 'session_expired');

    const admin = await this.store.findAdminById(session.adminId);
    if (!admin || admin.disabled) throw unauthorized('Account unavailable', 'session_revoked');

    const t = this.issue();
    await this.store.updateSessionTokens(session.id, {
      accessHash: hashToken(t.access),
      accessExpiresAt: t.accessExpiresAt,
      refreshHash: hashToken(t.refresh),
      prevRefreshHash: session.refreshHash,
      refreshExpiresAt: t.refreshExpiresAt,
    });
    return {
      admin: toPublic(admin),
      tokens: {
        accessToken: t.access,
        accessExpiresAt: t.accessExpiresAt,
        refreshToken: t.refresh,
        refreshExpiresAt: t.refreshExpiresAt,
      },
    };
  }

  async authenticate(accessToken: string | undefined): Promise<AuthContext> {
    if (!accessToken || accessToken.length > 200) throw unauthorized();
    const session = await this.store.findSessionByAccessHash(hashToken(accessToken));
    if (!session || session.revokedAt) throw unauthorized('Invalid or expired token', 'invalid_token');
    if (new Date(session.accessExpiresAt).getTime() <= this.clock.now().getTime()) throw unauthorized('Token expired', 'token_expired');
    const admin = await this.store.findAdminById(session.adminId);
    if (!admin || admin.disabled) throw unauthorized('Account unavailable', 'invalid_token');
    return { admin: toPublic(admin), sessionId: session.id };
  }

  async logout(ctx: AuthContext): Promise<void> {
    await this.store.revokeSession(ctx.sessionId, this.clock.now().toISOString());
  }

  require(ctx: AuthContext, permission: string): void {
    if (!hasPermission(ctx.admin.permissions, permission)) throw forbidden(`Missing permission: ${permission}`);
  }
}

export async function createAdmin(
  store: Store,
  input: { username: string; password: string; permissions?: string[] },
  clock: Clock,
): Promise<PublicAdmin> {
  const username = input.username.trim().toLowerCase();
  if (!/^[a-z0-9_.-]{3,32}$/.test(username)) throw badRequest('username must be 3-32 chars of a-z, 0-9, _ . -');
  const problems = passwordPolicyErrors(input.password, username);
  if (problems.length) throw badRequest(problems.join('; '));
  const permissions = input.permissions ?? [...ALL_PERMISSIONS];
  for (const p of permissions) if (!ALL_PERMISSIONS.includes(p)) throw badRequest(`unknown permission: ${p}`);
  if (await store.findAdminByUsername(username)) throw badRequest('username already exists');
  const record: AdminRecord = {
    id: randomUUID(),
    username,
    passwordHash: await hashPassword(input.password),
    permissions,
    disabled: false,
    failedAttempts: 0,
    lockedUntil: null,
    createdAt: clock.now().toISOString(),
  };
  await store.createAdmin(record);
  return toPublic(record);
}
