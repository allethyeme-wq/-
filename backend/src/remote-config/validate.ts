import { REMOTE_DEFAULTS } from './defaults.generated.ts';
import {
  BASE_THEME_ID, KNOWN_BUTTONS, KNOWN_FEATURES, KNOWN_SECTIONS, KNOWN_THEME_IDS, LIMITS, MOTION_RANGES,
} from './known-ids.generated.ts';
import { compareVersions, parseVersion } from '../common/semver.ts';

export interface RemoteConfig {
  schema: 1;
  sections: Record<string, { enabled: boolean }>;
  features: Record<string, boolean>;
  buttons: Record<string, { visible: boolean }>;
  themes: { enabled: string[] | null };
  texts: Record<string, string>;
  developer: { name: string; bio: string; whatsappNumber: string; telegramUsername: string };
  motion: { overrides: Record<string, number> };
  update: { latestVersion: string; minSupportedVersion: string; url: string; notes: string };
  maintenance: { enabled: boolean; message: string };
}

export function defaultRemoteConfig(): RemoteConfig {
  return structuredClone(REMOTE_DEFAULTS) as unknown as RemoteConfig;
}

export interface ValidationResult {
  value: RemoteConfig | null;
  errors: string[];
}

const TOP_KEYS = ['schema', 'sections', 'features', 'buttons', 'themes', 'texts', 'developer', 'motion', 'update', 'maintenance'];
const TEXT_KEY = /^[a-z][a-zA-Z0-9_.]{0,63}$/;

type Obj = Record<string, unknown>;
const isObj = (v: unknown): v is Obj => typeof v === 'object' && v !== null && !Array.isArray(v);
const hasControl = (s: string): boolean => /[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/.test(s);

function str(errors: string[], path: string, v: unknown, max: number, allowEmpty = true): string {
  if (typeof v !== 'string') {
    errors.push(`${path} must be a string`);
    return '';
  }
  if (v.length > max) errors.push(`${path} must be at most ${max} characters`);
  if (!allowEmpty && v.trim() === '') errors.push(`${path} must not be empty`);
  if (hasControl(v)) errors.push(`${path} contains control characters`);
  return v;
}

export function isHttpsUrl(v: string, max = 500): boolean {
  if (v.length > max) return false;
  try {
    const u = new URL(v);
    return u.protocol === 'https:' && u.hostname.includes('.') && !u.username && !u.password;
  } catch {
    return false;
  }
}

/**
 * Validates and normalises a configuration document.
 * - Unknown top-level keys and unknown ids are rejected.
 * - Missing known ids are filled from the safe defaults (forward compatible).
 * - The base (white) theme can never be disabled.
 */
export function validateRemoteConfig(input: unknown): ValidationResult {
  const errors: string[] = [];
  if (!isObj(input)) return { value: null, errors: ['config must be an object'] };
  for (const k of Object.keys(input)) if (!TOP_KEYS.includes(k)) errors.push(`unknown key "${k}"`);
  if (input.schema !== 1) errors.push('schema must be 1');

  const out = defaultRemoteConfig();

  const mapIds = <T>(name: string, known: readonly string[], raw: unknown, read: (id: string, v: unknown) => T | undefined, target: Record<string, T>) => {
    if (raw === undefined) return;
    if (!isObj(raw)) { errors.push(`${name} must be an object`); return; }
    for (const [id, v] of Object.entries(raw)) {
      if (!known.includes(id)) { errors.push(`${name}: unknown id "${id}"`); continue; }
      const r = read(id, v);
      if (r !== undefined) target[id] = r;
    }
  };
  mapIds('sections', KNOWN_SECTIONS, input.sections, (id, v) => {
    if (!isObj(v) || typeof v.enabled !== 'boolean') { errors.push(`sections.${id}.enabled must be boolean`); return undefined; }
    return { enabled: v.enabled };
  }, out.sections);
  mapIds('features', KNOWN_FEATURES, input.features, (id, v) => {
    if (typeof v !== 'boolean') { errors.push(`features.${id} must be boolean`); return undefined; }
    return v;
  }, out.features);
  mapIds('buttons', KNOWN_BUTTONS, input.buttons, (id, v) => {
    if (!isObj(v) || typeof v.visible !== 'boolean') { errors.push(`buttons.${id}.visible must be boolean`); return undefined; }
    return { visible: v.visible };
  }, out.buttons);

  if (input.themes !== undefined) {
    if (!isObj(input.themes) || !('enabled' in input.themes)) errors.push('themes.enabled is required');
    else {
      const en = input.themes.enabled;
      if (en === null) out.themes.enabled = null;
      else if (Array.isArray(en)) {
        const ids: string[] = [];
        for (const id of en) {
          if (typeof id !== 'string' || !KNOWN_THEME_IDS.includes(id)) errors.push(`themes.enabled: unknown theme "${String(id)}"`);
          else if (!ids.includes(id)) ids.push(id);
        }
        if (!ids.includes(BASE_THEME_ID)) ids.unshift(BASE_THEME_ID); // base can never be hidden
        out.themes.enabled = ids;
      } else errors.push('themes.enabled must be null or an array of theme ids');
    }
  }

  if (input.texts !== undefined) {
    if (!isObj(input.texts)) errors.push('texts must be an object');
    else {
      const entries = Object.entries(input.texts);
      if (entries.length > LIMITS.maxTexts) errors.push(`texts: at most ${LIMITS.maxTexts} entries`);
      const texts: Record<string, string> = {};
      for (const [k, v] of entries) {
        if (!TEXT_KEY.test(k)) errors.push(`texts: invalid key "${k}"`);
        const s = str(errors, `texts.${k}`, v, LIMITS.maxTextValueLength);
        texts[k] = s;
      }
      out.texts = texts; // full replacement: deleting a key removes it
    }
  }

  if (input.developer !== undefined) {
    if (!isObj(input.developer)) errors.push('developer must be an object');
    else {
      const d = input.developer;
      for (const k of Object.keys(d)) if (!['name', 'bio', 'whatsappNumber', 'telegramUsername'].includes(k)) errors.push(`developer: unknown key "${k}"`);
      out.developer.name = str(errors, 'developer.name', d.name ?? '', 200);
      out.developer.bio = str(errors, 'developer.bio', d.bio ?? '', LIMITS.maxDeveloperFieldLength);
      const wa = str(errors, 'developer.whatsappNumber', d.whatsappNumber ?? '', 20);
      if (wa !== '' && !/^\d{7,15}$/.test(wa)) errors.push('developer.whatsappNumber must be 7-15 digits (international format, no + or spaces)');
      out.developer.whatsappNumber = wa;
      const tg = str(errors, 'developer.telegramUsername', d.telegramUsername ?? '', 40);
      if (tg !== '' && !/^[A-Za-z][A-Za-z0-9_]{4,31}$/.test(tg)) errors.push('developer.telegramUsername must be 5-32 chars (letters, digits, _), without @');
      out.developer.telegramUsername = tg;
    }
  }

  if (input.motion !== undefined) {
    if (!isObj(input.motion) || (input.motion.overrides !== undefined && !isObj(input.motion.overrides))) errors.push('motion.overrides must be an object');
    else {
      const ov: Record<string, number> = {};
      for (const [k, v] of Object.entries((input.motion.overrides ?? {}) as Obj)) {
        const range = MOTION_RANGES[k];
        if (!range) { errors.push(`motion.overrides: unknown key "${k}"`); continue; }
        if (typeof v !== 'number' || !Number.isInteger(v) || v < range.min || v > range.max) {
          errors.push(`motion.overrides.${k} must be an integer between ${range.min} and ${range.max}`);
          continue;
        }
        ov[k] = v;
      }
      out.motion.overrides = ov;
    }
  }

  if (input.update !== undefined) {
    if (!isObj(input.update)) errors.push('update must be an object');
    else {
      const u = input.update;
      for (const k of Object.keys(u)) if (!['latestVersion', 'minSupportedVersion', 'url', 'notes'].includes(k)) errors.push(`update: unknown key "${k}"`);
      const latest = str(errors, 'update.latestVersion', u.latestVersion ?? '', 20);
      const min = str(errors, 'update.minSupportedVersion', u.minSupportedVersion ?? '', 20);
      if (latest !== '' && !parseVersion(latest)) errors.push('update.latestVersion must look like 1.2.3');
      if (min !== '' && !parseVersion(min)) errors.push('update.minSupportedVersion must look like 1.2.3');
      if (latest !== '' && min !== '') {
        const c = compareVersions(min, latest);
        if (c !== null && c > 0) errors.push('update.minSupportedVersion must not be greater than latestVersion');
      }
      const url = str(errors, 'update.url', u.url ?? '', 500);
      if (url !== '' && !isHttpsUrl(url)) errors.push('update.url must be an https URL');
      out.update = { latestVersion: latest, minSupportedVersion: min, url, notes: str(errors, 'update.notes', u.notes ?? '', 2000) };
    }
  }

  if (input.maintenance !== undefined) {
    if (!isObj(input.maintenance) || typeof input.maintenance.enabled !== 'boolean') errors.push('maintenance.enabled must be boolean');
    else out.maintenance = { enabled: input.maintenance.enabled, message: str(errors, 'maintenance.message', input.maintenance.message ?? '', 1000) };
  }

  return errors.length ? { value: null, errors } : { value: canonical(out), errors: [] };
}

/** Deterministic key order so equal documents serialise identically. */
export function canonical(c: RemoteConfig): RemoteConfig {
  const sortObj = <T>(o: Record<string, T>): Record<string, T> => Object.fromEntries(Object.keys(o).sort().map((k) => [k, o[k]]));
  return {
    schema: 1,
    sections: sortObj(c.sections),
    features: sortObj(c.features),
    buttons: sortObj(c.buttons),
    themes: { enabled: c.themes.enabled },
    texts: sortObj(c.texts),
    developer: { name: c.developer.name, bio: c.developer.bio, whatsappNumber: c.developer.whatsappNumber, telegramUsername: c.developer.telegramUsername },
    motion: { overrides: sortObj(c.motion.overrides) },
    update: { ...c.update },
    maintenance: { ...c.maintenance },
  };
}

export function sameConfig(a: RemoteConfig, b: RemoteConfig): boolean {
  return JSON.stringify(canonical(a)) === JSON.stringify(canonical(b));
}

export function changedTopLevelKeys(a: RemoteConfig, b: RemoteConfig): string[] {
  const ca = canonical(a) as unknown as Record<string, unknown>;
  const cb = canonical(b) as unknown as Record<string, unknown>;
  return TOP_KEYS.filter((k) => JSON.stringify(ca[k]) !== JSON.stringify(cb[k]));
}
