import test from 'node:test';
import assert from 'node:assert/strict';
import { REMOTE_DEFAULTS } from '../src/remote-config/defaults.generated.ts';
import { KNOWN_SECTIONS, KNOWN_THEME_IDS } from '../src/remote-config/known-ids.generated.ts';
import { defaultRemoteConfig, sameConfig, validateRemoteConfig } from '../src/remote-config/validate.ts';
import { makeWorld } from './helpers/fixtures.ts';

const cfg = () => structuredClone(defaultRemoteConfig()) as any;
const invalid = (doc: unknown, fragment: string) => {
  const r = validateRemoteConfig(doc);
  assert.equal(r.value, null);
  assert.ok(r.errors.some((e) => e.includes(fragment)), `expected error containing "${fragment}", got ${JSON.stringify(r.errors)}`);
};

test('the shipped defaults are valid and unchanged by validation', () => {
  const r = validateRemoteConfig(REMOTE_DEFAULTS);
  assert.deepEqual(r.errors, []);
  assert.ok(sameConfig(r.value!, defaultRemoteConfig()));
});

test('every known theme and section can be toggled', () => {
  const c = cfg();
  for (const s of KNOWN_SECTIONS) c.sections[s].enabled = false;
  c.themes.enabled = [...KNOWN_THEME_IDS];
  const r = validateRemoteConfig(c);
  assert.deepEqual(r.errors, []);
});

test('unknown top-level keys, ids and wrong types are rejected', () => {
  invalid({ ...cfg(), extra: 1 }, 'unknown key');
  invalid({ ...cfg(), schema: 2 }, 'schema');
  invalid({ ...cfg(), sections: { ...cfg().sections, hacked: { enabled: true } } }, 'unknown id');
  invalid({ ...cfg(), features: { tafsir: 'yes' } }, 'features.tafsir');
  invalid({ ...cfg(), buttons: { 'quran.play': { visible: 1 } } }, 'buttons.quran.play');
  invalid('x', 'object');
  invalid(null, 'object');
});

test('missing known ids are filled from defaults (forward compatible)', () => {
  const c = cfg();
  delete c.sections.quran;
  const r = validateRemoteConfig(c);
  assert.deepEqual(r.errors, []);
  assert.equal(r.value!.sections.quran.enabled, true);
});

test('themes: unknown ids rejected; the base theme can never be hidden', () => {
  invalid({ ...cfg(), themes: { enabled: ['neon'] } }, 'unknown theme');
  invalid({ ...cfg(), themes: { enabled: 'all' } }, 'themes.enabled');
  const r = validateRemoteConfig({ ...cfg(), themes: { enabled: ['ramadan', 'ramadan'] } });
  assert.deepEqual(r.value!.themes.enabled, ['white', 'ramadan']);
  assert.equal(validateRemoteConfig({ ...cfg(), themes: { enabled: null } }).value!.themes.enabled, null);
});

test('texts: add, edit, delete; key and size rules', () => {
  const c = cfg();
  c.texts['custom.welcome'] = 'أهلاً بك';
  c.texts['developer.title'] = 'المطور';
  delete c.texts['update.title'];
  const r = validateRemoteConfig(c);
  assert.equal(r.value!.texts['custom.welcome'], 'أهلاً بك');
  assert.equal(r.value!.texts['update.title'], undefined);
  invalid({ ...cfg(), texts: { 'Bad Key': 'x' } }, 'invalid key');
  invalid({ ...cfg(), texts: { ok: 'x'.repeat(4001) } }, 'at most 4000');
  invalid({ ...cfg(), texts: { ok: 'a\u0000b' } }, 'control');
  invalid({ ...cfg(), texts: { ok: 5 } }, 'must be a string');
  const many: Record<string, string> = {};
  for (let i = 0; i < 301; i++) many[`k${i}`] = 'v';
  invalid({ ...cfg(), texts: many }, 'at most 300');
});

test('developer contact fields are validated (no arbitrary links)', () => {
  const ok = validateRemoteConfig({ ...cfg(), developer: { name: 'م', bio: 'نبذة', whatsappNumber: '966501234567', telegramUsername: 'my_user' } });
  assert.deepEqual(ok.errors, []);
  invalid({ ...cfg(), developer: { ...cfg().developer, whatsappNumber: '+966 50' } }, 'whatsappNumber');
  invalid({ ...cfg(), developer: { ...cfg().developer, telegramUsername: '@bad' } }, 'telegramUsername');
  invalid({ ...cfg(), developer: { ...cfg().developer, link: 'https://x' } }, 'unknown key');
});

test('motion overrides must stay inside the safe ranges', () => {
  assert.deepEqual(validateRemoteConfig({ ...cfg(), motion: { overrides: { button: 200, page: 300 } } }).errors, []);
  invalid({ ...cfg(), motion: { overrides: { button: 5 } } }, 'between 180 and 250');
  invalid({ ...cfg(), motion: { overrides: { page: 5000 } } }, 'between 220 and 350');
  invalid({ ...cfg(), motion: { overrides: { warp: 100 } } }, 'unknown key');
  invalid({ ...cfg(), motion: { overrides: { button: 200.5 } } }, 'integer');
});

test('update section: versions and https url', () => {
  assert.deepEqual(validateRemoteConfig({ ...cfg(), update: { latestVersion: '1.2.0', minSupportedVersion: '1.0.0', url: 'https://example.com/app', notes: 'x' } }).errors, []);
  invalid({ ...cfg(), update: { latestVersion: '1.0', minSupportedVersion: '', url: '', notes: '' } }, 'latestVersion');
  invalid({ ...cfg(), update: { latestVersion: '1.0.0', minSupportedVersion: '2.0.0', url: '', notes: '' } }, 'must not be greater');
  invalid({ ...cfg(), update: { latestVersion: '', minSupportedVersion: '', url: 'http://example.com', notes: '' } }, 'https');
  invalid({ ...cfg(), update: { latestVersion: '', minSupportedVersion: '', url: 'javascript:alert(1)', notes: '' } }, 'https');
  invalid({ ...cfg(), update: { latestVersion: '', minSupportedVersion: '', url: 'https://user:pw@example.com/', notes: '' } }, 'https');
});

test('maintenance section', () => {
  assert.deepEqual(validateRemoteConfig({ ...cfg(), maintenance: { enabled: true, message: 'قريباً' } }).errors, []);
  invalid({ ...cfg(), maintenance: { enabled: 'yes', message: '' } }, 'maintenance.enabled');
});

test('seeding creates version 1 from defaults exactly once', async () => {
  const w = await makeWorld();
  await w.config.ensureSeeded();
  const versions = await w.config.listVersions(10);
  assert.equal(versions.length, 1);
  assert.equal(versions[0].version, 1);
  assert.ok(sameConfig((await w.config.getCurrent()).config, defaultRemoteConfig()));
});

test('update creates a new version, audits it, and reports unchanged for no-ops', async () => {
  const w = await makeWorld();
  const c = cfg();
  c.sections.poetry.enabled = false;
  c.texts['custom.hello'] = 'hi';
  const r = await w.config.update(w.actor, { config: c, baseVersion: 1, note: 'hide poetry' });
  assert.equal(r.version, 2);
  assert.equal(r.unchanged, false);
  assert.equal((await w.config.getCurrent()).config.sections.poetry.enabled, false);
  const audit = await w.audit.list(10);
  assert.equal(audit[0].action, 'config.update');
  assert.deepEqual((audit[0].details as any).changed.sort(), ['sections', 'texts']);
  const again = await w.config.update(w.actor, { config: c, baseVersion: 2 });
  assert.equal(again.unchanged, true);
  assert.equal(again.version, 2);
  assert.equal((await w.config.listVersions(10)).length, 2);
});

test('stale baseVersion is a 409 conflict and nothing is written', async () => {
  const w = await makeWorld();
  const a = cfg(); a.features.quizzes = false;
  const b = cfg(); b.features.tafsir = false;
  await w.config.update(w.actor, { config: a, baseVersion: 1 });
  await assert.rejects(w.config.update(w.actor, { config: b, baseVersion: 1 }), (e: any) => e.status === 409 && e.details.currentVersion === 2);
  assert.equal((await w.config.listVersions(10)).length, 2);
});

test('invalid update is a 400 with the list of problems, and nothing is written', async () => {
  const w = await makeWorld();
  const c = cfg(); c.motion.overrides.button = 1;
  await assert.rejects(w.config.update(w.actor, { config: c, baseVersion: 1 }), (e: any) => e.status === 400 && Array.isArray(e.details));
  await assert.rejects(w.config.update(w.actor, { config: cfg(), baseVersion: 'x' }), (e: any) => e.status === 400);
  await assert.rejects(w.config.update(w.actor, { config: cfg(), baseVersion: 1, note: 'n'.repeat(301) }), (e: any) => e.status === 400);
  assert.equal((await w.config.listVersions(10)).length, 1);
});

test('rollback restores an older document as a NEW version and keeps history', async () => {
  const w = await makeWorld();
  const v2 = cfg(); v2.sections.quran.enabled = false;
  await w.config.update(w.actor, { config: v2, baseVersion: 1 });
  const v3 = cfg(); v3.sections.quran.enabled = false; v3.texts['x.y'] = 'z';
  await w.config.update(w.actor, { config: v3, baseVersion: 2 });
  const back = await w.config.rollback(w.actor, { toVersion: 1 });
  assert.equal(back.version, 4);
  assert.equal(back.config.sections.quran.enabled, true);
  assert.equal(back.config.texts['x.y'], undefined);
  const versions = await w.config.listVersions(10);
  assert.deepEqual(versions.map((v) => v.version), [4, 3, 2, 1]);
  assert.equal(versions[0].rolledBackFrom, 1);
  assert.equal((await w.config.getVersion(3)).config.texts['x.y'], 'z', 'history is intact');
  assert.equal((await w.audit.list(1))[0].action, 'config.rollback');
});

test('rollback errors: unknown version, same version, bad input', async () => {
  const w = await makeWorld();
  await assert.rejects(w.config.rollback(w.actor, { toVersion: 99 }), (e: any) => e.status === 404);
  await assert.rejects(w.config.rollback(w.actor, { toVersion: 1 }), (e: any) => e.status === 400);
  await assert.rejects(w.config.rollback(w.actor, { toVersion: 'one' }), (e: any) => e.status === 400);
});

test('a corrupted stored document falls back to safe defaults for readers', async () => {
  const w = await makeWorld();
  w.store.configs[0].document = { schema: 99, junk: true };
  const snap = await w.config.getCurrent();
  assert.ok(sameConfig(snap.config, defaultRemoteConfig()));
});
