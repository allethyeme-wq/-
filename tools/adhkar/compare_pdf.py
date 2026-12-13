#!/usr/bin/env python3
"""Letter-by-letter comparison (word alignment) of Seen-Arabic morning/evening texts vs a Hisn al-Muslim PDF extraction.
Usage: compare_pdf.py <seen_repo> <pdf_text_file> -> markdown. Never edits any text.
Per word: skeleton must match AND the diacritic set must match (order-insensitive, since PDF extraction may reorder marks)."""
import json, re, sys, pathlib, collections, difflib, unicodedata
seen, pdft = map(pathlib.Path, sys.argv[1:3])
MARK = re.compile('[ً-ٰٟۖ-ۭ]'); TAT = 'ـ'
def skel(w):
    w = unicodedata.normalize('NFKC', w); w = MARK.sub('', w).replace(TAT, '')
    w = re.sub('[إأآٱ]', 'ا', w).replace('ى', 'ي').replace('ة', 'ه')
    return re.sub('[^ء-ي]', '', w)
def marks(w): return ''.join(sorted(set(MARK.findall(unicodedata.normalize('NFKC', w)))))
def words(t): return [w for w in re.split(r'\s+', t) if skel(w)]
pw = words(pdft.read_text(encoding='utf-8', errors='ignore'))
ps = [skel(w) for w in pw]
tashkeel = sum(1 for w in pw if marks(w)) / max(1, len(pw))
sh = collections.defaultdict(list)
for i in range(len(ps) - 2): sh[tuple(ps[i:i+3])].append(i)
data = None
for p in seen.rglob('*.json'):
    try: d = json.loads(p.read_text(encoding='utf-8'))
    except Exception: continue
    if isinstance(d, list) and d and isinstance(d[0], dict) and 'content' in d[0]: data = d; break
print(f'PDF words: {len(pw)}؛ نسبة الكلمات المشكولة في الاستخراج: {tashkeel:.0%}\n')
print('| # | تغطية الكلمات | تطابق التشكيل (كلمة بكلمة) | كلمات مختلفة (نص التطبيق ⟵ الحصن) | الحالة |')
print('|---|---|---|---|---|')
ok = 0
for i, it in enumerate(data):
    iw = words(it.get('content') or ''); isk = [skel(w) for w in iw]
    votes = collections.Counter()
    for j in range(len(isk) - 2):
        for pos in sh.get(tuple(isk[j:j+3]), ()): votes[pos - j] += 1
    if not votes: print(f"| {it.get('order', i)} | 0% | - | لا موضع مطابق في PDF | قيد المراجعة |"); continue
    start = votes.most_common(1)[0][0]; lo = max(0, start - 4); hi = min(len(ps), start + len(isk) + 12)
    sm = difflib.SequenceMatcher(None, isk, ps[lo:hi], autojunk=False)
    matched = same = 0; diff = []
    for a, b, size in sm.get_matching_blocks():
        for k in range(size):
            matched += 1; x, y = iw[a + k], pw[lo + b + k]
            if marks(x) == marks(y): same += 1
            else: diff.append(f'{x} ⟵ {y}')
    cov = matched / len(isk); dr = same / matched if matched else 0
    st = 'مطابق للحصن (حرفاً وتشكيلاً) — يحتاج مراجعة بشرية نهائية' if cov >= .97 and dr >= .97 else 'قيد المراجعة'
    ok += st.startswith('مطابق')
    print(f"| {it.get('order', i)} | {cov:.0%} | {dr:.0%} | {'؛ '.join(diff[:5])} | {st} |")
print(f'\nالملخص: {ok} من {len(data)} مطابق للحصن في الهيكل والتشكيل.')
