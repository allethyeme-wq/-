import type { Clock } from '../common/clock.ts';
import { badRequest, conflict, notFound } from '../common/errors.ts';
import type { Actor, AuditService } from '../audit/service.ts';
import type { ConfigVersionRecord, Store } from '../store/store.ts';
import { ConfigConflict } from '../store/store.ts';
import { LIMITS } from './known-ids.generated.ts';
import type { RemoteConfig } from './validate.ts';
import { changedTopLevelKeys, defaultRemoteConfig, sameConfig, validateRemoteConfig } from './validate.ts';

export interface ConfigSnapshot {
  version: number;
  updatedAt: string;
  config: RemoteConfig;
}

export interface VersionInfo {
  version: number;
  createdAt: string;
  createdBy: string | null;
  note: string;
  rolledBackFrom: number | null;
}

const toInfo = (r: ConfigVersionRecord): VersionInfo => ({
  version: r.version,
  createdAt: r.createdAt,
  createdBy: r.createdByUsername,
  note: r.note,
  rolledBackFrom: r.rolledBackFrom,
});

function cleanNote(note: unknown): string {
  if (note === undefined || note === null || note === '') return '';
  if (typeof note !== 'string') throw badRequest('note must be a string');
  if (note.length > LIMITS.maxNoteLength) throw badRequest(`note must be at most ${LIMITS.maxNoteLength} characters`);
  return note.trim();
}

export class ConfigService {
  store: Store;
  clock: Clock;
  audit: AuditService;

  constructor(store: Store, clock: Clock, audit: AuditService) {
    this.store = store;
    this.clock = clock;
    this.audit = audit;
  }

  /** Creates version 1 from the safe defaults when the store is empty. */
  async ensureSeeded(): Promise<void> {
    if (await this.store.getLatestConfig()) return;
    try {
      await this.store.appendConfigVersion({
        document: defaultRemoteConfig(), createdBy: null, createdByUsername: null,
        note: 'Initial defaults', rolledBackFrom: null, expectedBase: null, at: this.clock.now().toISOString(),
      });
    } catch (e) {
      if (!(e instanceof ConfigConflict)) throw e; // another instance seeded first
    }
  }

  private async latest(): Promise<ConfigVersionRecord> {
    const r = await this.store.getLatestConfig();
    if (!r) {
      await this.ensureSeeded();
      const again = await this.store.getLatestConfig();
      if (!again) throw new Error('configuration store is empty');
      return again;
    }
    return r;
  }

  private snapshot(r: ConfigVersionRecord): ConfigSnapshot {
    // Re-validate on read: a document stored by an older server version is
    // normalised, and anything invalid falls back to safe defaults.
    const v = validateRemoteConfig(r.document);
    return { version: r.version, updatedAt: r.createdAt, config: v.value ?? defaultRemoteConfig() };
  }

  async getCurrent(): Promise<ConfigSnapshot> {
    return this.snapshot(await this.latest());
  }

  async getVersion(version: number): Promise<ConfigSnapshot & { info: VersionInfo }> {
    if (!Number.isInteger(version) || version < 1) throw badRequest('invalid version');
    const r = await this.store.getConfigVersion(version);
    if (!r) throw notFound(`Version ${version} not found`);
    return { ...this.snapshot(r), info: toInfo(r) };
  }

  async listVersions(limit: number): Promise<VersionInfo[]> {
    const n = Math.min(Math.max(Math.trunc(limit) || 30, 1), 200);
    return (await this.store.listConfigVersions(n)).map(toInfo);
  }

  async update(actor: Actor, input: { config: unknown; baseVersion: unknown; note?: unknown }): Promise<ConfigSnapshot & { unchanged: boolean }> {
    if (typeof input.baseVersion !== 'number' || !Number.isInteger(input.baseVersion) || input.baseVersion < 1) {
      throw badRequest('baseVersion (the version you edited) is required');
    }
    const note = cleanNote(input.note);
    const result = validateRemoteConfig(input.config);
    if (!result.value) throw badRequest('Invalid configuration', result.errors);

    const current = await this.latest();
    if (current.version !== input.baseVersion) {
      throw conflict('The configuration changed since you loaded it', { currentVersion: current.version });
    }
    const currentSnap = this.snapshot(current);
    if (sameConfig(currentSnap.config, result.value)) return { ...currentSnap, unchanged: true };

    let saved: ConfigVersionRecord;
    try {
      saved = await this.store.appendConfigVersion({
        document: result.value, createdBy: actor.adminId, createdByUsername: actor.username, note,
        rolledBackFrom: null, expectedBase: input.baseVersion, at: this.clock.now().toISOString(),
      });
    } catch (e) {
      if (e instanceof ConfigConflict) throw conflict('The configuration changed since you loaded it', { currentVersion: e.currentVersion });
      throw e;
    }
    await this.audit.record(actor, 'config.update', 'config', String(saved.version), {
      from: current.version, to: saved.version, changed: changedTopLevelKeys(currentSnap.config, result.value), note,
    });
    return { ...this.snapshot(saved), unchanged: false };
  }

  /** Rollback never rewrites history: it appends a new version copied from an old one. */
  async rollback(actor: Actor, input: { toVersion: unknown; note?: unknown }): Promise<ConfigSnapshot> {
    if (typeof input.toVersion !== 'number' || !Number.isInteger(input.toVersion) || input.toVersion < 1) throw badRequest('toVersion is required');
    const note = cleanNote(input.note) || `Rollback to version ${input.toVersion}`;
    const target = await this.store.getConfigVersion(input.toVersion);
    if (!target) throw notFound(`Version ${input.toVersion} not found`);
    const validated = validateRemoteConfig(target.document);
    if (!validated.value) throw badRequest('That version can no longer be validated', validated.errors);

    const current = await this.latest();
    if (current.version === target.version) throw badRequest('That version is already the current one');
    const currentSnap = this.snapshot(current);
    let saved: ConfigVersionRecord;
    try {
      saved = await this.store.appendConfigVersion({
        document: validated.value, createdBy: actor.adminId, createdByUsername: actor.username, note,
        rolledBackFrom: target.version, expectedBase: current.version, at: this.clock.now().toISOString(),
      });
    } catch (e) {
      if (e instanceof ConfigConflict) throw conflict('The configuration changed, try again', { currentVersion: e.currentVersion });
      throw e;
    }
    await this.audit.record(actor, 'config.rollback', 'config', String(saved.version), {
      from: current.version, restoredFrom: target.version, to: saved.version,
      changed: changedTopLevelKeys(currentSnap.config, validated.value),
    });
    return this.snapshot(saved);
  }
}
