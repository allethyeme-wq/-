#!/usr/bin/env python3
"""Builds apps/mishkat/assets/data/names_quran.json from tools/names/names_quran.txt.
Each row = name | sura | aya [| expected word form]. The name is accepted ONLY if its word
(normalised, no tashkeel) occurs in the Tanzil verse text of that sura:aya. Failures abort.
No Quranic text or meaning is written: verse text and tafsir are read from the bundled files at runtime."""
import json, re, sys, pathlib, unicodedata
root = pathlib.Path(__file__).resolve().parents[2]
def norm(s):
    s = re.sub('[ً-ٟؐ-ؚۖ-ٰۭـ]', '', s)
    s = re.sub('[ٱآأإ]', 'ا', s).replace('ى', 'ي').replace('ة', 'ه').replace('ؤ', 'ء').replace('ئ', 'ء')
    return s.replace('ا', '')
verses = {}
for l in (root / 'packages/quran/assets/data/quran-uthmani.txt').read_text(encoding='utf-8').splitlines():
    m = re.match(r'^(\d+)\|(\d+)\|(.*)$', l)
    if m: verses[(int(m[1]), int(m[2]))] = norm(m[3])
out, bad = [], []
for l in (root / 'tools/names/names_quran.txt').read_text(encoding='utf-8').splitlines():
    if not l.strip(): continue
    p = l.split('|'); name, s, a = p[0], int(p[1]), int(p[2])
    want = norm(p[3] if len(p) > 3 else name)
    v = verses.get((s, a), '')
    raw = (p[3] if len(p) > 3 else name)
    bare = want[1:] if re.match('^[\u0627\u0671\u0623\u0625]\u0644', raw) else want
    ok = any(t in (want, bare, 'ل' + want, 'لل' + bare, 'و' + want)
             or (bare in t and len(t) <= len(bare) + 4 and not t.startswith('ب' + bare) and len(bare) >= 3)
             for t in v.split())
    (out if ok else bad).append({'name': name, 'sura': s, 'aya': a} if ok else l)
if bad: print('NOT VERIFIED:', *bad, sep='\n  '); sys.exit(1)
dst = root / 'apps/mishkat/assets/data/names_quran.json'
dst.write_text(json.dumps({'schema': 1, 'names': out}, ensure_ascii=False, indent=0), encoding='utf-8')
print(len(out), 'names verified ->', dst)
