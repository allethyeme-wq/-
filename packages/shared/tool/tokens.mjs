// Single source of truth for Mishkat design tokens.
// Loads, validates and renders the JSON tokens into Dart.
// Used by generate.mjs (CLI) and by the tests in ./test.
import { readFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

export const packageRoot = resolve(dirname(fileURLToPath(import.meta.url)), '..');
export const tokensDir = join(packageRoot, 'design', 'tokens');
export const generatedDir = join(packageRoot, 'lib', 'src', 'generated');

export const COLOR_KEYS = [
  'background', 'surface', 'surfaceAlt', 'primary', 'primaryEnd', 'onPrimary',
  'accent', 'textPrimary', 'textSecondary', 'outline', 'success', 'danger',
];
export const BUTTON_SHAPES = ['rounded', 'stadium', 'bevel', 'arch', 'continuous'];
export const BUTTON_FILLS = ['solid', 'gradient', 'outlined', 'tonal'];
export const NAV_SHAPES = ['pill', 'rounded', 'bevel'];
export const ALLOWED_CURVES = ['easeOutCubic', 'easeOut', 'easeIn', 'easeOutBack', 'easeInOut', 'linear'];
export const DURATION_KEYS = ['micro', 'button', 'page', 'overlay', 'celebrate'];

/** Functions that must each have their own icon (motion spec §13 + core sections). */
export const REQUIRED_ICON_KEYS = [
  'quran', 'surahs', 'juz', 'tafsir', 'recitation', 'repeat', 'bookmark', 'favorite',
  'adhkar', 'tasbih', 'prayer', 'share', 'download', 'search', 'settings', 'themes', 'sound',
  'namesOfAllah', 'learn', 'poetry', 'publishQuran', 'mediaLibrary',
];

export function loadJson(name) {
  return JSON.parse(readFileSync(join(tokensDir, name), 'utf8'));
}

// ---------- colour maths (WCAG 2.x) ----------
export function hexToRgb(hex) {
  const m = /^#([0-9A-Fa-f]{6})$/.exec(hex);
  if (!m) throw new Error(`Invalid hex colour: ${hex}`);
  const n = parseInt(m[1], 16);
  return [(n >> 16) & 255, (n >> 8) & 255, n & 255];
}

export function relativeLuminance(hex) {
  const lin = (c) => {
    const s = c / 255;
    return s <= 0.03928 ? s / 12.92 : Math.pow((s + 0.055) / 1.055, 2.4);
  };
  const [r, g, b] = hexToRgb(hex).map(lin);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

export function contrastRatio(a, b) {
  const la = relativeLuminance(a);
  const lb = relativeLuminance(b);
  const [hi, lo] = la >= lb ? [la, lb] : [lb, la];
  return (hi + 0.05) / (lo + 0.05);
}

// ---------- validation ----------
export function validateThemes(doc) {
  const errors = [];
  const ids = new Set();
  if (!Array.isArray(doc.themes)) return ['themes must be an array'];
  for (const t of doc.themes) {
    const where = `theme "${t.id}"`;
    if (!t.id || !/^[a-z][a-z0-9_]*$/.test(t.id)) errors.push(`${where}: invalid id`);
    if (ids.has(t.id)) errors.push(`${where}: duplicate id`);
    ids.add(t.id);
    if (!t.nameAr || typeof t.nameAr !== 'string') errors.push(`${where}: nameAr missing`);
    if (!['base', 'seasonal'].includes(t.kind)) errors.push(`${where}: kind must be base|seasonal`);
    if (!['light', 'dark'].includes(t.brightness)) errors.push(`${where}: brightness must be light|dark`);
    for (const k of COLOR_KEYS) {
      if (!/^#[0-9A-Fa-f]{6}$/.test(t.colors?.[k] ?? '')) errors.push(`${where}: colour "${k}" missing or not #RRGGBB`);
    }
    const b = t.button ?? {};
    if (!BUTTON_SHAPES.includes(b.shape)) errors.push(`${where}: button.shape invalid`);
    if (!BUTTON_FILLS.includes(b.fill)) errors.push(`${where}: button.fill invalid`);
    for (const [k, lo, hi] of [['radius', 0, 48], ['borderWidth', 0, 4], ['glow', 0, 1], ['elevation', 0, 8]]) {
      if (typeof b[k] !== 'number' || b[k] < lo || b[k] > hi) errors.push(`${where}: button.${k} must be a number in [${lo}, ${hi}]`);
    }
    if (!NAV_SHAPES.includes(t.nav?.shape)) errors.push(`${where}: nav.shape invalid`);
    if (typeof t.nav?.glass !== 'boolean') errors.push(`${where}: nav.glass must be boolean`);
    if (!t.ornament || typeof t.ornament !== 'string') errors.push(`${where}: ornament missing`);
  }
  if (!ids.has(doc.defaultThemeId)) errors.push('defaultThemeId does not match any theme');
  return errors;
}

export function validateMotion(doc) {
  const errors = [];
  for (const k of DURATION_KEYS) {
    const d = doc.durationsMs?.[k];
    if (!d || !(d.min <= d.default && d.default <= d.max)) errors.push(`duration "${k}" needs min <= default <= max`);
  }
  for (const [k, v] of Object.entries(doc.curves ?? {})) {
    if (!ALLOWED_CURVES.includes(v)) errors.push(`curve "${k}" uses unsupported curve "${v}"`);
  }
  for (const k of ['holdToConfirmMs', 'slideConfirmThreshold']) {
    const d = doc.interaction?.[k];
    if (!d || !(d.min <= d.default && d.default <= d.max)) errors.push(`interaction "${k}" needs min <= default <= max`);
  }
  return errors;
}

export function validateIcons(doc) {
  const errors = [];
  const icons = doc.icons ?? {};
  for (const k of REQUIRED_ICON_KEYS) if (!icons[k]) errors.push(`icon "${k}" missing`);
  const seen = new Map();
  for (const [k, v] of Object.entries(icons)) {
    if (!/^[a-z][a-z0-9_]*$/.test(v)) errors.push(`icon "${k}" has invalid Material icon name "${v}"`);
    if (seen.has(v)) errors.push(`icons "${seen.get(v)}" and "${k}" share the same symbol "${v}"`);
    seen.set(v, k);
    if (!/^[a-z][A-Za-z0-9]*$/.test(k)) errors.push(`icon key "${k}" must be a camelCase identifier`);
  }
  return errors;
}

// ---------- Dart rendering ----------
const HEADER = (src) => `// GENERATED CODE - DO NOT EDIT BY HAND.
// Source: ${src}
// Regenerate with: node packages/shared/tool/generate.mjs
`;

const dartString = (s) => `'${String(s).replace(/\\/g, '\\\\').replace(/'/g, "\\'").replace(/\$/g, '\\$')}'`;
const dartColor = (hex) => `Color(0xFF${hex.slice(1).toUpperCase()})`;
const dartNum = (n) => (Number.isInteger(n) ? `${n}.0` : `${n}`);

export function renderThemes(doc) {
  const themes = doc.themes.map((t) => {
    const c = t.colors;
    const colors = COLOR_KEYS.map((k) => `        ${k}: ${dartColor(c[k])},`).join('\n');
    return `  MishkatThemeSpec(
    id: ${dartString(t.id)},
    nameAr: ${dartString(t.nameAr)},
    isBase: ${t.kind === 'base'},
    brightness: Brightness.${t.brightness},
    palette: MishkatPalette(
${colors}
    ),
    button: ButtonTemplateSpec(
      shape: ButtonShapeKind.${t.button.shape},
      radius: ${dartNum(t.button.radius)},
      borderWidth: ${dartNum(t.button.borderWidth)},
      fill: ButtonFill.${t.button.fill},
      glow: ${dartNum(t.button.glow)},
      elevation: ${dartNum(t.button.elevation)},
    ),
    nav: NavTemplateSpec(shape: NavShapeKind.${t.nav.shape}, glass: ${t.nav.glass}),
    ornament: ${dartString(t.ornament)},
  ),`;
  }).join('\n');
  return `${HEADER('design/tokens/themes.json')}
import 'dart:ui' show Brightness, Color;

import '../theme/theme_spec.dart';

const String kDefaultThemeId = ${dartString(doc.defaultThemeId)};

const List<MishkatThemeSpec> kBuiltInThemeSpecs = <MishkatThemeSpec>[
${themes}
];
`;
}

export function renderMotion(doc) {
  const ranges = DURATION_KEYS.map((k) => {
    const d = doc.durationsMs[k];
    const name = `kDuration${k[0].toUpperCase()}${k.slice(1)}`;
    return `const MotionRange ${name} = MotionRange(${d.default}, ${d.min}, ${d.max});`;
  }).join('\n');
  const curves = Object.entries(doc.curves).map(([k, v]) => {
    const name = `kCurve${k[0].toUpperCase()}${k.slice(1)}`;
    return `const Curve ${name} = Curves.${v};`;
  }).join('\n');
  const h = doc.interaction.holdToConfirmMs;
  const s = doc.interaction.slideConfirmThreshold;
  return `${HEADER('design/tokens/motion.json')}
import 'package:flutter/animation.dart' show Curve, Curves;

import '../motion/motion_range.dart';

${ranges}

${curves}

const MotionRange kHoldToConfirmMs = MotionRange(${h.default}, ${h.min}, ${h.max});
const double kSlideConfirmThreshold = ${dartNum(s.default)};
const double kSlideConfirmThresholdMin = ${dartNum(s.min)};
const double kSlideConfirmThresholdMax = ${dartNum(s.max)};
`;
}

export function renderIcons(doc) {
  const keys = Object.keys(doc.icons);
  const enumBody = keys.map((k) => `  ${k},`).join('\n');
  const map = keys.map((k) => `  MishkatIconId.${k}: Icons.${doc.icons[k]},`).join('\n');
  return `${HEADER('design/tokens/icons.json')}
import 'package:flutter/material.dart' show IconData, Icons;

/// One identifier per app function. Every function has its own symbol.
enum MishkatIconId {
${enumBody}
}

const Map<MishkatIconId, IconData> kIconRegistry = <MishkatIconId, IconData>{
${map}
};
`;
}

/** Returns { relativeFileName: contents } for everything the generator owns. */
export function renderAll() {
  const themes = loadJson('themes.json');
  const motion = loadJson('motion.json');
  const icons = loadJson('icons.json');
  const errors = [
    ...validateThemes(themes).map((e) => `themes.json: ${e}`),
    ...validateMotion(motion).map((e) => `motion.json: ${e}`),
    ...validateIcons(icons).map((e) => `icons.json: ${e}`),
  ];
  if (errors.length) throw new Error(`Token validation failed:\n  - ${errors.join('\n  - ')}`);
  return {
    'theme_tokens.g.dart': renderThemes(themes),
    'motion_tokens.g.dart': renderMotion(motion),
    'icon_registry.g.dart': renderIcons(icons),
  };
}

// =====================================================================
// Remote configuration source of truth (ids + safe defaults)
// =====================================================================
export const repoRoot = resolve(packageRoot, '..', '..');
export const backendRemoteDir = join(repoRoot, 'backend', 'src', 'remote-config');

export function validateRemote(ids, defaults, themes, motion) {
  const errors = [];
  const listOk = (name, arr, re) => {
    if (!Array.isArray(arr) || arr.length === 0) { errors.push(`${name} must be a non-empty array`); return; }
    const seen = new Set();
    for (const v of arr) {
      if (typeof v !== 'string' || !re.test(v)) errors.push(`${name}: invalid id "${v}"`);
      if (seen.has(v)) errors.push(`${name}: duplicate id "${v}"`);
      seen.add(v);
    }
  };
  listOk('sections', ids.sections, /^[a-zA-Z][a-zA-Z0-9]*$/);
  listOk('features', ids.features, /^[a-zA-Z][a-zA-Z0-9]*$/);
  listOk('buttons', ids.buttons, /^[a-zA-Z][a-zA-Z0-9]*(\.[a-zA-Z][a-zA-Z0-9]*)+$/);

  const sameKeys = (label, obj, list) => {
    const a = Object.keys(obj ?? {}).sort().join(',');
    const b = [...list].sort().join(',');
    if (a !== b) errors.push(`defaults.${label} keys must equal remote_ids.${label}`);
  };
  sameKeys('sections', defaults.sections, ids.sections);
  sameKeys('features', defaults.features, ids.features);
  sameKeys('buttons', defaults.buttons, ids.buttons);
  for (const [k, v] of Object.entries(defaults.sections ?? {})) if (typeof v?.enabled !== 'boolean') errors.push(`defaults.sections.${k}.enabled must be boolean`);
  for (const [k, v] of Object.entries(defaults.features ?? {})) if (typeof v !== 'boolean') errors.push(`defaults.features.${k} must be boolean`);
  for (const [k, v] of Object.entries(defaults.buttons ?? {})) if (typeof v?.visible !== 'boolean') errors.push(`defaults.buttons.${k}.visible must be boolean`);
  if (defaults.schema !== 1) errors.push('defaults.schema must be 1');
  if (defaults.themes?.enabled !== null) errors.push('defaults.themes.enabled must be null (all themes enabled)');
  if (!defaults.texts || typeof defaults.texts !== 'object') errors.push('defaults.texts missing');
  for (const [k, v] of Object.entries(defaults.texts ?? {})) {
    if (!/^[a-z][a-zA-Z0-9_.]{0,63}$/.test(k)) errors.push(`defaults.texts key "${k}" invalid`);
    if (typeof v !== 'string' || v.length > ids.limits.maxTextValueLength) errors.push(`defaults.texts.${k} invalid`);
  }
  if (Object.keys(defaults.texts ?? {}).length > ids.limits.maxTexts) errors.push('too many default texts');
  if (!themes.themes.some((t) => t.kind === 'base')) errors.push('no base theme');
  for (const k of Object.keys(defaults.motion?.overrides ?? {})) if (!DURATION_KEYS.includes(k)) errors.push(`defaults.motion.overrides.${k} unknown`);
  return errors;
}

const tsHeader = (src) => `// GENERATED CODE - DO NOT EDIT BY HAND.
// Source: ${src}
// Regenerate with: node packages/shared/tool/generate.mjs
`;

function loadRemoteSources() {
  const ids = loadJson('remote_ids.json');
  const defaults = loadJson('remote_defaults.json');
  const themes = loadJson('themes.json');
  const motion = loadJson('motion.json');
  const errors = validateRemote(ids, defaults, themes, motion);
  if (errors.length) throw new Error(`Remote config validation failed:\n  - ${errors.join('\n  - ')}`);
  return { ids, defaults, themes, motion };
}

export function renderBackendRemote() {
  const { ids, defaults, themes, motion } = loadRemoteSources();
  const json = (v) => JSON.stringify(v, null, 2);
  const ranges = Object.fromEntries(DURATION_KEYS.map((k) => [k, { min: motion.durationsMs[k].min, max: motion.durationsMs[k].max }]));
  const known = `${tsHeader('design/tokens/remote_ids.json, themes.json, motion.json')}
export const KNOWN_SECTIONS: readonly string[] = ${json(ids.sections)};
export const KNOWN_FEATURES: readonly string[] = ${json(ids.features)};
export const KNOWN_BUTTONS: readonly string[] = ${json(ids.buttons)};
export const KNOWN_THEME_IDS: readonly string[] = ${json(themes.themes.map((t) => t.id))};
export const BASE_THEME_ID: string = ${JSON.stringify(themes.defaultThemeId)};
export const MOTION_RANGES: Readonly<Record<string, { min: number; max: number }>> = ${json(ranges)};
export const LIMITS = ${json(ids.limits)} as const;
`;
  const defs = `${tsHeader('design/tokens/remote_defaults.json')}
export const REMOTE_DEFAULTS = ${json(defaults)} as const;
`;
  return {
    [join(backendRemoteDir, 'known-ids.generated.ts')]: known,
    [join(backendRemoteDir, 'defaults.generated.ts')]: defs,
  };
}

export function renderDartRemote() {
  const { ids, defaults } = loadRemoteSources();
  const list = (arr) => `<String>[${arr.map((v) => dartString(v)).join(', ')}]`;
  const raw = JSON.stringify(defaults);
  if (raw.includes("'''")) throw new Error('defaults contain triple quotes');
  return `${HEADER('design/tokens/remote_ids.json, remote_defaults.json')}
const List<String> kRemoteSections = ${list(ids.sections)};
const List<String> kRemoteFeatures = ${list(ids.features)};
const List<String> kRemoteButtons = ${list(ids.buttons)};

/// Safe defaults used when the server cannot be reached and nothing is cached.
const String kRemoteDefaultsJson = r'''${raw}''';
`;
}

/** Returns { absolutePath: contents } for every generated file owned by the generator. */
export function renderEverything() {
  const out = {};
  for (const [name, content] of Object.entries(renderAll())) out[join(generatedDir, name)] = content;
  out[join(generatedDir, 'remote_defaults.g.dart')] = renderDartRemote();
  Object.assign(out, renderBackendRemote());
  return out;
}
