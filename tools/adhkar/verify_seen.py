#!/usr/bin/env python3
"""Read-only verification report for the Seen-Arabic morning/evening adhkar DB.
Usage: verify_seen.py <repo_dir> <hisn_pdf_text> <quran_txt>
Prints licence, structure and per-item checks. Never edits the source text."""
import json, re, sys, pathlib, unicodedata, glob

repo, pdf_txt, quran_txt = map(pathlib.Path, sys.argv[1:4])
print('== LICENSE'); 
for f in sorted(glob.glob(str(repo / 'LICENSE*'))): print(pathlib.Path(f).read_text(encoding='utf-8')[:400].replace('\n', ' | '))
print('== README (credits/sources/licence lines)')
for f in sorted(glob.glob(str(repo / 'README*'))):
    for i, l in enumerate(pathlib.Path(f).read_text(encoding='utf-8').splitlines()):
        if re.search(r'licen|credit|source|مصدر|رخصة|حقوق|copyright|MIT|verified|تحقق|reference|hadith', l, re.I): print(f'{pathlib.Path(f).name}:{i}: {l[:220]}')
print('== files'); 
files = [p for p in repo.rglob('*') if p.is_file() and '.git/' not in str(p) and p.suffix in ('.json', '.md', '.csv')]
for p in files[:40]: print(p.relative_to(repo), p.stat().st_size)

DIAC = re.compile('[ً-ٰٟۖ-ۭـ‌-‏‪-‮⁦-⁩]')
def skel(s):
    s = unicodedata.normalize('NFKC', s); s = DIAC.sub('', s)
    s = re.sub('[إأآٱ]', 'ا', s); s = s.replace('ى', 'ي').replace('ة', 'ه').replace('ؤ', 'و').replace('ئ', 'ي').replace('ء', '')
    return re.sub(r'[^ء-ي]', '', s)
def tashkeel_ratio(s):
    letters = len(re.findall('[ء-ي]', s)); marks = len(re.findall('[ً-ْ]', s))
    return marks / letters if letters else 0

pdf = skel(pdf_txt.read_text(encoding='utf-8', errors='ignore'))
pdf_tokens = set(re.findall('.{3,}', ''))  # placeholder
quran = [l.split('|', 2)[2] for l in quran_txt.read_text(encoding='utf-8').splitlines() if re.match(r'^\d+\|\d+\|', l)]
qskel = [skel(a) for a in quran]

data = None
for p in files:
    if p.suffix == '.json':
        try: d = json.loads(p.read_text(encoding='utf-8'))
        except Exception: continue
        if isinstance(d, list) and d and isinstance(d[0], dict) and 'content' in d[0]:
            data = d; print('== data file', p.relative_to(repo), len(d), 'items'); break
        if isinstance(d, dict):
            for v in d.values():
                if isinstance(v, list) and v and isinstance(v[0], dict) and 'content' in v[0]:
                    data = v; print('== data file', p.relative_to(repo), len(v), 'items'); break
        if data: break
if not data: print('NO DATA FILE FOUND'); sys.exit(0)
print('fields:', sorted(data[0].keys()))
print('sample:', json.dumps(data[0], ensure_ascii=False)[:700])
stats = dict(n=len(data), in_pdf=0, tashkeel_ok=0, has_source=0, has_count=0, quran_match=0)
rows = []
for i, it in enumerate(data):
    c = it.get('content', '') or ''
    sk = skel(c)
    in_pdf = bool(sk) and sk in pdf
    # fuzzy: share of 4-grams of words present in the PDF
    ws = re.sub(r'[ً-ٰٟۖ-ۭـ]', '', c).split()
    ng = [skel(' '.join(ws[k:k+3])) for k in range(max(1, len(ws) - 2))]
    frac = sum(1 for g in ng if g and g in pdf) / max(1, len(ng))
    tr = tashkeel_ratio(c)
    qm = any(sk and sk in q for q in qskel) or any(q and q in sk for q in qskel if len(q) > 25)
    stats['in_pdf'] += in_pdf; stats['tashkeel_ok'] += tr > 0.5; stats['quran_match'] += qm
    stats['has_source'] += bool(it.get('source')); stats['has_count'] += bool(it.get('count'))
    rows.append((it.get('order', i), it.get('type'), it.get('count'), round(tr, 2), in_pdf, round(frac, 2), qm, bool(it.get('source')), c[:40]))
print('== stats', json.dumps(stats))
print('== per item: order type count tashkeel inPdfExact pdf3gramFrac quranMatch hasSource text')
for r in rows: print(*r, sep=' | ')
