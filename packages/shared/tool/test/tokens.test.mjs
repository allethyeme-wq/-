import test from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import {
  contrastRatio, generatedDir, loadJson, renderAll, renderEverything,
  validateIcons, validateMotion, validateRemote, validateThemes, REQUIRED_ICON_KEYS,
} from '../tokens.mjs';

const themesDoc = loadJson('themes.json');
const motionDoc = loadJson('motion.json');
const iconsDoc = loadJson('icons.json');

test('theme tokens pass schema validation', () => {
  assert.deepEqual(validateThemes(themesDoc), []);
});

test('exactly one base (white) theme and ten seasonal themes', () => {
  const base = themesDoc.themes.filter((t) => t.kind === 'base');
  const seasonal = themesDoc.themes.filter((t) => t.kind === 'seasonal');
  assert.equal(base.length, 1);
  assert.equal(base[0].id, 'white');
  assert.equal(themesDoc.defaultThemeId, 'white');
  assert.equal(seasonal.length, 10);
});

test('the ten seasonal themes match the specification list', () => {
  const expected = [
    'ramadan', 'ramadan_nights', 'laylat_alqadr', 'eid_fitr', 'dhulqada',
    'dhulhijjah_ten', 'arafah', 'eid_adha', 'hijri_new_year', 'islamic_occasions',
  ];
  const actual = themesDoc.themes.filter((t) => t.kind === 'seasonal').map((t) => t.id);
  assert.deepEqual(actual, expected);
});

test('every theme has its own button template (not only a colour swap)', () => {
  const sigs = themesDoc.themes.map((t) => JSON.stringify(t.button));
  assert.equal(new Set(sigs).size, themesDoc.themes.length, 'two themes share an identical button template');
  const shapes = new Set(themesDoc.themes.map((t) => t.button.shape));
  const fills = new Set(themesDoc.themes.map((t) => t.button.fill));
  assert.ok(shapes.size >= 4, 'expected at least 4 different button shapes across themes');
  assert.ok(fills.size >= 4, 'expected at least 4 different button fills across themes');
});

test('text and control colours meet WCAG AA contrast in every theme', () => {
  const failures = [];
  const need = (theme, label, a, b, min) => {
    const r = contrastRatio(a, b);
    if (r < min) failures.push(`${theme.id}: ${label} ${a} on ${b} = ${r.toFixed(2)} (< ${min})`);
  };
  for (const t of themesDoc.themes) {
    const c = t.colors;
    need(t, 'textPrimary/background', c.textPrimary, c.background, 4.5);
    need(t, 'textPrimary/surface', c.textPrimary, c.surface, 4.5);
    need(t, 'textPrimary/surfaceAlt', c.textPrimary, c.surfaceAlt, 4.5);
    need(t, 'textSecondary/background', c.textSecondary, c.background, 4.5);
    need(t, 'textSecondary/surface', c.textSecondary, c.surface, 4.5);
    need(t, 'onPrimary/primary', c.onPrimary, c.primary, 4.5);
    need(t, 'onPrimary/primaryEnd', c.onPrimary, c.primaryEnd, 4.5);
    need(t, 'primary/background (non-text)', c.primary, c.background, 3);
    need(t, 'accent/background', c.accent, c.background, 3);
    need(t, 'success/background', c.success, c.background, 3);
    need(t, 'danger/background', c.danger, c.background, 3);
  }
  assert.deepEqual(failures, []);
});

test('tonal and outlined buttons stay legible (primary text on surface)', () => {
  const failures = [];
  for (const t of themesDoc.themes) {
    if (!['tonal', 'outlined'].includes(t.button.fill)) continue;
    const r = contrastRatio(t.colors.primary, t.colors.surface);
    if (r < 4.5) failures.push(`${t.id}: primary on surface = ${r.toFixed(2)}`);
  }
  assert.deepEqual(failures, []);
});

test('motion tokens respect the specification ranges', () => {
  assert.deepEqual(validateMotion(motionDoc), []);
  const spec = {
    micro: [120, 180], button: [180, 250], page: [220, 350], overlay: [200, 300], celebrate: [300, 500],
  };
  for (const [k, [lo, hi]] of Object.entries(spec)) {
    const d = motionDoc.durationsMs[k];
    assert.equal(d.min, lo, `${k}.min`);
    assert.equal(d.max, hi, `${k}.max`);
  }
});

test('icon registry covers required functions with a distinct symbol each', () => {
  assert.deepEqual(validateIcons(iconsDoc), []);
  for (const k of REQUIRED_ICON_KEYS) assert.ok(iconsDoc.icons[k], `missing icon ${k}`);
  const symbols = Object.values(iconsDoc.icons);
  assert.equal(new Set(symbols).size, symbols.length);
});

test('validation actually rejects bad tokens', () => {
  const bad = structuredClone(themesDoc);
  bad.themes[1].colors.primary = 'red';
  bad.themes[2].button.shape = 'hexagon';
  const errors = validateThemes(bad);
  assert.ok(errors.some((e) => e.includes('primary')));
  assert.ok(errors.some((e) => e.includes('button.shape')));
  const badIcons = structuredClone(iconsDoc);
  badIcons.icons.share = badIcons.icons.download;
  assert.ok(validateIcons(badIcons).some((e) => e.includes('share the same symbol')));
});

test('generated Dart files are in sync with the JSON tokens', () => {
  const files = renderAll();
  for (const [name, content] of Object.entries(files)) {
    const path = join(generatedDir, name);
    assert.ok(existsSync(path), `${name} not generated; run node packages/shared/tool/generate.mjs`);
    assert.equal(readFileSync(path, 'utf8'), content, `${name} is stale`);
  }
});

test('generated theme file contains all eleven themes', () => {
  const dart = renderAll()['theme_tokens.g.dart'];
  const count = (dart.match(/MishkatThemeSpec\(/g) || []).length;
  assert.equal(count, 11);
});

test('every generated file (Dart + backend) is in sync with the JSON sources', () => {
  for (const [path, content] of Object.entries(renderEverything())) {
    assert.ok(existsSync(path), `${path} not generated`);
    assert.equal(readFileSync(path, 'utf8'), content, `${path} is stale`);
  }
});

test('remote ids and defaults are consistent and reject drift', () => {
  const ids = loadJson('remote_ids.json');
  const defaults = loadJson('remote_defaults.json');
  assert.deepEqual(validateRemote(ids, defaults, themesDoc, motionDoc), []);
  const bad = structuredClone(defaults);
  delete bad.sections.quran;
  bad.features.tafsir = 'yes';
  bad.texts['Bad Key'] = 'x';
  const errors = validateRemote(ids, bad, themesDoc, motionDoc);
  assert.ok(errors.some((e) => e.includes('sections')));
  assert.ok(errors.some((e) => e.includes('features.tafsir')));
  assert.ok(errors.some((e) => e.includes('Bad Key')));
});

test('core sections from the specification exist remotely', () => {
  const ids = loadJson('remote_ids.json');
  for (const k of ['quran', 'adhkar', 'tasbih', 'prayer', 'learn', 'poetry', 'publishQuran', 'mediaLibrary', 'settings']) {
    assert.ok(ids.sections.includes(k), `section ${k} missing`);
  }
});
