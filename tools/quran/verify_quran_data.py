#!/usr/bin/env python3
"""Verifies the downloaded Quran sources before they are committed. Exits non-zero on any mismatch.

usage: verify_quran_data.py <data_dir>
  data_dir contains quran-uthmani.txt, quran-data.xml, UthmanicHafs.ttf, tafsir-muyassar.json
"""
import json, re, sys, xml.etree.ElementTree as ET
from pathlib import Path

d = Path(sys.argv[1])
errors = []
def check(cond, msg):
    print(("ok   " if cond else "FAIL ") + msg)
    if not cond: errors.append(msg)

# ---- Tanzil text
raw = (d / 'quran-uthmani.txt').read_text(encoding='utf-8')
lines = raw.splitlines()
ayat = {}
for l in lines:
    m = re.match(r'^(\d+)\|(\d+)\|(.*)$', l)
    if m: ayat[(int(m[1]), int(m[2]))] = m[3]
check(len(ayat) == 6236, f"6236 ayat in text (found {len(ayat)})")
check('Tanzil Quran Text (Uthmani' in raw and 'Creative Commons Attribution 3.0' in raw and 'CHANGING IT IS NOT ALLOWED' in raw,
      "Tanzil copyright block present and intact")
check(all(t.strip() for t in ayat.values()), "no empty ayah")

# ---- Metadata
root = ET.parse(d / 'quran-data.xml').getroot()
suras = root.find('suras').findall('sura')
check(len(suras) == 114, f"114 suras in metadata (found {len(suras)})")
counts = {int(s.get('index')): int(s.get('ayas')) for s in suras}
check(sum(counts.values()) == 6236, "metadata ayah counts sum to 6236")
check(all(all((i, a) in ayat for a in range(1, n + 1)) for i, n in counts.items()), "every sura has exactly its ayat 1..n in the text")
check(all(max(a for (s, a) in ayat if s == i) == n for i, n in counts.items()), "no extra ayat beyond metadata counts")
pages = root.find('pages').findall('page')
check(len(pages) == 604, f"604 pages (found {len(pages)})")
starts = [(int(p.get('sura')), int(p.get('aya'))) for p in pages]
check(starts[0] == (1, 1), "page 1 starts at 1:1")
check(all(starts[i] < starts[i + 1] for i in range(603)), "page starts strictly increasing")
check(all(st in ayat for st in starts), "every page start is a real ayah")
check([int(p.get('index')) for p in pages] == list(range(1, 605)), "page indexes are 1..604")
juz = root.find('juzs').findall('juz'); check(len(juz) == 30, f"30 juz (found {len(juz)})")
jst = [(int(j.get('sura')), int(j.get('aya'))) for j in juz]
check(jst[0] == (1, 1) and jst[29] == (78, 1), "juz 1 starts 1:1 and juz 30 starts 78:1")
q = root.find('hizbs') if root.find('hizbs') is not None else root.find('quarters')
quarters = q.findall('quarter'); check(len(quarters) == 240, f"240 hizb quarters (found {len(quarters)})")
qst = [(int(x.get('sura')), int(x.get('aya'))) for x in quarters]
check(all(qst[i] < qst[i + 1] for i in range(239)) and qst[0] == (1, 1), "quarters increasing from 1:1")
sajda = root.find('sajdas'); print("info sajdas:", len(sajda.findall('sajda')) if sajda is not None else 'n/a')

# ---- Font
from fontTools.ttLib import TTFont
f = TTFont(d / 'UthmanicHafs.ttf')
names = {n.nameID: n.toUnicode() for n in f['name'].names if n.nameID in (0, 1, 4, 5, 8, 13)}
print("font names:", names)
blob = " ".join(names.values()).lower()
check('uthman' in blob and ('quran' in blob or 'fahd' in blob or 'kfgqpc' in blob), "font name/copyright identifies the KFGQPC Uthmanic font")
cmap = set(f.getBestCmap().keys())
need = set()
for t in ayat.values():
    need.update(ord(c) for c in t)
need.discard(0x20)
missing = sorted(c for c in need if c not in cmap)
print("missing code points:", [f"U+{c:04X}" for c in missing])
check(not missing, "font covers every character used by the text")

# ---- Tafsir (QuranEnc Al-Muyassar)
t = json.loads((d / 'tafsir-muyassar.json').read_text(encoding='utf-8'))
tcount = {int(k): v['result'] for k, v in t['suras'].items()}
check(sorted(tcount) == list(range(1, 115)), "tafsir has all 114 suras")
check(all(len(tcount[i]) == counts[i] for i in counts), "tafsir ayah count equals text ayah count for every sura")
check(all(r['translation'].strip() for rs in tcount.values() for r in rs), "no empty tafsir entry")
check(all(int(r['sura']) == s and int(r['aya']) == i + 1 for s, rs in tcount.items() for i, r in enumerate(rs)), "tafsir entries are in order and match sura/aya")
print("tafsir meta:", json.dumps(t.get('meta', {}), ensure_ascii=False)[:400])

sys.exit(1 if errors else 0)
