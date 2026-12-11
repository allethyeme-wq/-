#!/usr/bin/env node
// Usage:
//   node packages/shared/tool/generate.mjs           # (re)write generated files
//   node packages/shared/tool/generate.mjs --check   # fail if generated files are stale
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname } from 'node:path';
import { renderEverything } from './tokens.mjs';

const check = process.argv.includes('--check');
const files = renderEverything();

let stale = 0;
for (const [path, content] of Object.entries(files)) {
  if (check) {
    const current = existsSync(path) ? readFileSync(path, 'utf8') : null;
    if (current !== content) {
      stale++;
      console.error(`STALE: ${path}`);
    }
  } else {
    mkdirSync(dirname(path), { recursive: true });
    writeFileSync(path, content);
    console.log(`wrote ${path}`);
  }
}
if (check) {
  if (stale) {
    console.error('Generated files are out of date. Run: node packages/shared/tool/generate.mjs');
    process.exit(1);
  }
  console.log('Generated files are up to date.');
}
