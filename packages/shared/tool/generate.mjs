#!/usr/bin/env node
// Usage:
//   node packages/shared/tool/generate.mjs           # (re)write generated Dart files
//   node packages/shared/tool/generate.mjs --check   # fail if generated files are stale
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { generatedDir, renderAll } from './tokens.mjs';

const check = process.argv.includes('--check');
const files = renderAll();
mkdirSync(generatedDir, { recursive: true });

let stale = 0;
for (const [name, content] of Object.entries(files)) {
  const path = join(generatedDir, name);
  if (check) {
    const current = existsSync(path) ? readFileSync(path, 'utf8') : null;
    if (current !== content) {
      stale++;
      console.error(`STALE: ${path}`);
    }
  } else {
    writeFileSync(path, content);
    console.log(`wrote ${path}`);
  }
}
if (check) {
  if (stale) {
    console.error('Generated Dart files are out of date. Run: node packages/shared/tool/generate.mjs');
    process.exit(1);
  }
  console.log('Generated Dart files are up to date.');
}
