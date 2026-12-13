#!/usr/bin/env python3
"""Per-item verification report (morning/evening) -> markdown on stdout.
Inputs: <seen_repo> <hadith_editions_dir> <quran_txt>. Never edits source text.
Matching is on letter skeletons (no diacritics); tashkeel is only measured, never completed."""
import json, re, sys, glob, pathlib, unicodedata, collections
seen, eds, qtxt = map(pathlib.Path, sys.argv[1:4])
DIAC = re.compile('[ً-ٰٟۖ-ۭـ]')
def skel_words(s):
    s = unicodedata.normalize('NFKC', s); s = DIAC.sub('', s)
    s = re.sub('[إأآٱ]', 'ا', s); s = s.replace('ى', 'ي').replace('ة', 'ه').replace('ؤ', 'و').replace('ئ', 'ي').replace('ء', '')
    return re.sub(r'[^ء-ي ]', ' ', s).split()
def grams(w, n=4): return [' '.join(w[i:i+n]) for i in range(max(1, len(w)-n+1))]
def tr(s):
    l = len(re.findall('[ء-ي]', s)); m = len(re.findall('[ً-ْ]', s)); return m/l if l else 0
# Quran
quran = []
for l in qtxt.read_text(encoding='utf-8').splitlines():
    m = re.match(r'^(\d+)\|(\d+)\|(.*)$', l)
    if m: quran.append((int(m[1]), int(m[2]), ' '.join(skel_words(m[3]))))
# Hadith index
H = []; idx = collections.defaultdict(set)
for f in sorted(glob.glob(str(eds / 'ara-*.json'))):
    name = pathlib.Path(f).stem
    if name.endswith('1'): continue  # ara-*1 duplicates (no-tashkeel variants)
    try: d = json.load(open(f, encoding='utf-8'))
    except Exception: continue
    for h in d.get('hadiths', []):
        w = skel_words(h.get('text', ''))
        if len(w) < 4: continue
        k = len(H); H.append((name, h.get('hadithnumber'), h.get('grades') or [], len(w)))
        for g in set(grams(w)): idx[g].add(k)
print(f'hadith corpus: {len(H)} hadiths from {len(set(h[0] for h in H))} editions\n')
# data
data = None
for p in seen.rglob('*.json'):
    try: d = json.loads(p.read_text(encoding='utf-8'))
    except Exception: continue
    if isinstance(d, list) and d and isinstance(d[0], dict) and 'content' in d[0]: data = d; break
rows = []; ok = 0
for i, it in enumerate(data):
    c = it.get('content') or ''; w = skel_words(c); gs = grams(w)
    cover = collections.Counter()
    for g in gs:
        for k in idx.get(g, ()): cover[k] += 1
    best = cover.most_common(1)
    hm = ''; hs = 0.0
    if best:
        k, n = best[0]; hs = n/len(gs); e, num, grades, _ = H[k]
        gr = ', '.join(f"{x.get('name')}: {x.get('grade')}" for x in grades) or 'لا درجة في البيانات'
        hm = f'{e} #{num} ({gr})'
    text = ' '.join(w); qref = ''
    for s, a, qs in quran:
        if len(qs) > 20 and (qs in text): qref = f'{s}:{a}'; break
    t = tr(c); cnt = it.get('count'); src = it.get('source') or ''
    reasons = []
    if hs < 0.6 and not qref: reasons.append('لا مطابقة مع مجموعة الأحاديث ولا مع Tanzil')
    if t < 0.8: reasons.append(f'التشكيل {t:.0%}')
    if not cnt: reasons.append('بلا عدد')
    if not src: reasons.append('بلا مصدر')
    st = 'مطابقة آلية أولية — يلزم تدقيق التشكيل بشرياً' if not reasons else 'قيد المراجعة: ' + '، '.join(reasons)
    ok += not reasons
    rows.append((it.get('order', i), (c[:45] + '…').replace('|', '/'), cnt, src[:50].replace('|', '/'), qref or '-', f'{hs:.0%}', hm or '-', f'{t:.0%}', st))
print(f'## الملخص: {ok} من {len(rows)} مطابقة آلية أولية (لا يُعتمد أي ذكر قبل المراجعة البشرية للتشكيل)\n')
print('| # | بداية النص | تكرار | المصدر في البيانات | آية (سورة:آية) | تطابق المتن | أقرب حديث (درجة) | تشكيل | الحالة |')
print('|---|---|---|---|---|---|---|---|---|')
for r in rows: print('| ' + ' | '.join(map(str, r)) + ' |')
