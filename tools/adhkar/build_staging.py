#!/usr/bin/env python3
"""Hisn al-Muslim staging report. Input: HuggingFace M-AI-C/hisnulmuslim rows (268) + fawazahmed0 hadith editions + Tanzil.
Outputs: markdown report (text-free; 40-char excerpts only) and a staging JSON written OUTSIDE the repo (workflow artifact).
Nothing here is shipped: every item stays verified:false until a human reviewer approves its text, tashkeel and takhrij."""
import collections, glob, json, pathlib, re, sys, time, unicodedata, urllib.request
eds, qtxt, out_json, out_md = sys.argv[1:5]
UA = 'MishkatApp-content-research/1.0 (https://github.com/allethyeme-wq/-; contact via repo issues)'
DIAC = re.compile('[ً-ٰٟۖ-ۭـ]')
def skel_words(s):
    s = unicodedata.normalize('NFKC', s); s = DIAC.sub('', s)
    s = re.sub('[إأآٱ]', 'ا', s); s = s.replace('ى', 'ي').replace('ة', 'ه').replace('ؤ', 'و').replace('ئ', 'ي').replace('ء', '')
    return re.sub(r'[^ء-ي ]', ' ', s).split()
def grams(w, n=4): return [' '.join(w[i:i+n]) for i in range(max(1, len(w)-n+1))]
def tr(s):
    l = len(re.findall('[ء-ي]', s)); m = len(re.findall('[ً-ْ]', s)); return m/l if l else 0
rows = []
for off in range(0, 300, 100):
    u = f'https://datasets-server.huggingface.co/rows?dataset=M-AI-C%2Fhisnulmuslim&config=default&split=train&offset={off}&length=100'
    d = json.load(urllib.request.urlopen(urllib.request.Request(u, headers={'User-Agent': UA}), timeout=60)); rows += [r['row'] for r in d['rows']]; time.sleep(1)
quran = []
for l in pathlib.Path(qtxt).read_text(encoding='utf-8').splitlines():
    m = re.match(r'^(\d+)\|(\d+)\|(.*)$', l)
    if m: quran.append((int(m[1]), int(m[2]), ' '.join(skel_words(m[3]))))
H = []; idx = collections.defaultdict(set)
for f in sorted(glob.glob(eds + '/ara-*.json')):
    name = pathlib.Path(f).stem
    if name.endswith('1'): continue
    try: d = json.load(open(f, encoding='utf-8'))
    except Exception: continue
    for h in d.get('hadiths', []):
        w = skel_words(h.get('text', ''))
        if len(w) < 4: continue
        k = len(H); H.append((name, h.get('hadithnumber'), h.get('grades') or [])); [idx[g].add(k) for g in set(grams(w))]
staging, table = [], []
auto = 0
for i, r in enumerate(rows):
    ar = r.get('arabic') or ''; w = skel_words(ar); gs = grams(w)
    cover = collections.Counter()
    for g in gs:
        for k in idx.get(g, ()): cover[k] += 1
    best = cover.most_common(1); hs = 0.0; hm = ''; grades = []
    if best:
        k, n = best[0]; hs = n / len(gs); e, num, grades = H[k]; hm = f'{e} #{num}'
    text = ' '.join(w); qref = ''
    for s, a, qs in quran:
        if len(qs) > 20 and qs in text: qref = f'{s}:{a}'; break
    t = tr(ar)
    flags = []
    if hs < 0.6 and not qref: flags.append('لا مطابقة مع الأحاديث/Tanzil')
    if t < 0.8: flags.append(f'تشكيل {t:.0%}')
    ok = not flags; auto += ok
    staging.append({'order': i + 1, 'title': r.get('title'), 'arabic': ar, 'reference': r.get('reference'), 'hadithMatch': hm, 'hadithGrades': grades,
                    'quran': qref, 'matchScore': round(hs, 2), 'tashkeel': round(t, 2), 'autoFlags': flags, 'verified': False})
    table.append(f"| {i+1} | {str(r.get('title'))[:28]} | {(ar[:40]).replace('|','/')}… | {len(w)} | {qref or '-'} | {hs:.0%} | {hm or '-'} | {t:.0%} | {'تطابق آلي أولي' if ok else 'قيد المراجعة: ' + '، '.join(flags)} |")
chapters = len({r.get('title') for r in rows})
pathlib.Path(out_json).write_text(json.dumps({'schema': 1, 'source': 'M-AI-C/hisnulmuslim (staging only)', 'items': staging}, ensure_ascii=False, indent=1), encoding='utf-8')
pathlib.Path(out_md).write_text('\n'.join([
    '# تقرير تجهيز أذكار حصن المسلم (آلي، لا يُعتمد شيء قبل المراجعة البشرية)', '',
    f'- عدد النصوص: {len(rows)}، الأبواب (عناوين مميزة): {chapters}',
    f'- تطابق آلي أولي (مطابقة مجموعة الأحاديث أو Tanzil + تشكيل ≥٨٠٪): {auto} من {len(rows)}',
    f'- متوسط التشكيل: {sum(s["tashkeel"] for s in staging)/max(1,len(staging)):.0%}',
    '- المصدر المرحلي: مجموعة بيانات HuggingFace (ترخيصها غير مصرَّح به وأصلها مرجّح من sunnah.com)؛ لا تُنشر نصوصها في المستودع ولا في التطبيق قبل المراجعة؛ ملف التجهيز الكامل ناتج workflow فقط (artifact).',
    '- حقوق نص الذكر الأصلي (قرآن/حديث) غير مملوكة؛ ترتيب الكتاب وعناوين الأبواب وحواشي القحطاني مملوكة لأصحابها، وتشكيل الطبعة الرقمية يعود لمُعدّها.', '',
    '| # | الباب | بداية النص | كلمات | آية | تطابق المتن | أقرب حديث | تشكيل | الحالة |', '|---|---|---|---|---|---|---|---|---|', *table]), encoding='utf-8')
print(f'{len(rows)} rows, {chapters} chapters, {auto} auto-ok')
