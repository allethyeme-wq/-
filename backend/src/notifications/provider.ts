import { createSign } from 'node:crypto';

export interface PushTarget {
  platform: 'android' | 'ios';
  token: string;
}
export interface PushPayload {
  title: string;
  body: string;
  linkUrl: string;
}
export interface PushResult {
  sent: number;
  failed: number;
  /** Tokens the push service reported as permanently invalid (to be removed). */
  invalidTokens: string[];
}
export interface PushProvider {
  readonly name: string;
  send(targets: PushTarget[], payload: PushPayload): Promise<PushResult>;
}

/** Development provider: records nothing outside memory and reaches no network. */
export class NoopProvider implements PushProvider {
  readonly name = 'noop';
  calls: { targets: PushTarget[]; payload: PushPayload }[] = [];
  async send(targets: PushTarget[], payload: PushPayload): Promise<PushResult> {
    this.calls.push({ targets, payload });
    return { sent: targets.length, failed: 0, invalidTokens: [] };
  }
}

export interface ServiceAccount {
  project_id: string;
  client_email: string;
  private_key: string;
}
type Fetch = (url: string, init: { method: string; headers: Record<string, string>; body: string }) => Promise<{ status: number; json(): Promise<any> }>;

const b64u = (b: Buffer | string): string => Buffer.from(b).toString('base64url');

/**
 * Firebase Cloud Messaging HTTP v1. FCM also delivers to iOS through APNs: the APNs auth key (.p8) is uploaded
 * to the Firebase project console, never to this repository or server. The service-account JSON is read from a
 * file path given by an environment variable (FCM_SERVICE_ACCOUNT_FILE) outside the repository.
 */
export class FcmProvider implements PushProvider {
  readonly name = 'fcm';
  private account: ServiceAccount;
  private fetchFn: Fetch;
  private now: () => number;
  private cached: { token: string; exp: number } | null = null;

  constructor(account: ServiceAccount, fetchFn: Fetch, now: () => number = () => Date.now()) {
    this.account = account;
    this.fetchFn = fetchFn;
    this.now = now;
  }

  private async accessToken(): Promise<string> {
    const t = Math.floor(this.now() / 1000);
    if (this.cached && this.cached.exp - 60 > t) return this.cached.token;
    const head = b64u(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
    const claim = b64u(JSON.stringify({
      iss: this.account.client_email,
      scope: 'https://www.googleapis.com/auth/firebase.messaging',
      aud: 'https://oauth2.googleapis.com/token',
      iat: t,
      exp: t + 3600,
    }));
    const sig = createSign('RSA-SHA256').update(`${head}.${claim}`).sign(this.account.private_key).toString('base64url');
    const res = await this.fetchFn('https://oauth2.googleapis.com/token', {
      method: 'POST',
      headers: { 'content-type': 'application/x-www-form-urlencoded' },
      body: `grant_type=${encodeURIComponent('urn:ietf:params:oauth:grant-type:jwt-bearer')}&assertion=${head}.${claim}.${sig}`,
    });
    const j = await res.json();
    if (res.status !== 200 || !j.access_token) throw new Error(`FCM auth failed (${res.status})`);
    this.cached = { token: j.access_token as string, exp: t + (Number(j.expires_in) || 3600) };
    return this.cached.token;
  }

  async send(targets: PushTarget[], payload: PushPayload): Promise<PushResult> {
    const token = await this.accessToken();
    const out: PushResult = { sent: 0, failed: 0, invalidTokens: [] };
    for (const t of targets) {
      const message: Record<string, unknown> = {
        token: t.token,
        notification: { title: payload.title, body: payload.body },
        data: payload.linkUrl ? { link: payload.linkUrl } : {},
      };
      const res = await this.fetchFn(`https://fcm.googleapis.com/v1/projects/${this.account.project_id}/messages:send`, {
        method: 'POST',
        headers: { authorization: `Bearer ${token}`, 'content-type': 'application/json' },
        body: JSON.stringify({ message }),
      });
      if (res.status === 200) out.sent++;
      else {
        out.failed++;
        if (res.status === 404 || res.status === 400) {
          const j = await res.json().catch(() => ({}));
          const code = JSON.stringify(j).includes('UNREGISTERED') || JSON.stringify(j).includes('INVALID_ARGUMENT');
          if (code) out.invalidTokens.push(t.token);
        }
      }
    }
    return out;
  }
}
