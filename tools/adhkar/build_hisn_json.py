#!/usr/bin/env python3
"""Adds the Hisn al-Muslim chapters (AhmedElaaserAI/islamic-data-json, MIT) to apps/mishkat/assets/data/adhkar.json.
Args: <islamic-data-json repo> <hadith_editions_dir> <quran_txt> <adhkar_json (read+write)>
Keeps every non-'hisn-' chapter untouched (e.g. the reviewed morning/evening chapter). Per item:
  verified : ALL the text is Quran (ayat inside ﴿﴾, optional basmala/ta'awwudh) and equals consecutive Tanzil ayat; the Tanzil text is used.
  auto     : skeleton matched a hadith in the open corpus (>=60% of 4-grams) AND tashkeel>=80%; the text is the source text
             UNCHANGED (never shortened); human tashkeel/takhrij review still required.
  pending  : everything else (hidden in the app, kept in the file for review).
The source dataset has no per-item references/grades; takhrij is only the automatic match (edition #number + corpus grades)."""
import json, re, sys, glob, pathlib, collections
sys.argv += [] ; repo, eds, qtxt, outp = map(pathlib.Path, sys.argv[1:5])
sys.path.insert(0, str(pathlib.Path(__file__).parent))
import importlib.util
# reuse helpers without running the Seen pipeline
src = (pathlib.Path(__file__).parent / 'adhkar_common.py').read_text(encoding='utf-8')
ns = {}; exec(compile(src, 'adhkar_common', 'exec'), ns)
skel_words, grams, tr, BASMALA, TAAWWUDH = ns['skel_words'], ns['grams'], ns['tr'], ns['BASMALA'], ns['TAAWWUDH']

quran = ns['load_quran'](qtxt)
H, idx = ns['load_hadith'](eds)
quran_range = ns['make_quran_range'](quran)
find = ns['make_quran_find'](qtxt)
QB = ns['qwords']('بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ')

def strip_prefix(w, pre):
    return w[len(pre):] if w[:len(pre)] == pre else w

def quran_only(content):
    """Return (ayat refs, lead_taawwudh) when the whole item is Quran; else None."""
    spans = re.findall('﴿(.*?)﴾', content, re.S)
    if not spans: return None
    outside = re.sub('﴿(.*?)﴾', ' ', content, flags=re.S)
    ow = skel_words(outside)
    lead = ow[:len(TAAWWUDH)] == TAAWWUDH
    if lead: ow = ow[len(TAAWWUDH):]
    while ow[:len(BASMALA)] == BASMALA: ow = ow[len(BASMALA):]
    # ignore pure instructions such as "ثلاث مرات" would be extra words -> then it's not Quran-only (kept as pending/auto)
    if ow: return None
    out = []
    for sp in spans:
        w = ns['qwords'](sp)
        if w[:len(QB)] == QB: w = w[len(QB):]
        r = find(w)
        if not r: return None
        out.append(r)
    return out, lead

d = json.loads(outp.read_text(encoding='utf-8'))
chapters = [c for c in d['chapters'] if not str(c['id']).startswith('hisn-')]
hisn = json.loads((repo / 'adhkar/hisn-almuslim.json').read_text(encoding='utf-8'))
cnt = collections.Counter()
new = []
for cat in hisn['categories']:
    if cat['id'] == 1: continue  # morning/evening: already built from its own source and kept as is
    items = []
    for it in cat['items']:
        c = it['text_ar'].strip(); count = it.get('count') or 1
        base = {'id': f"hisn-{cat['id']:03d}-{it['id']:02d}", 'count': int(count) if str(count).isdigit() else 1,
                'source': 'حصن المسلم من أذكار الكتاب والسنة — سعيد بن علي بن وهف القحطاني'}
        q = quran_only(c)
        if q:
            groups, lead = q
            def refs(g): return f"{g['sura']}:{g['a1']}" + (f"-{g['a2']}" if g['a2'] != g['a1'] else '') + (' (جزء من الآية)' if g['partial'] else '')
            base.update(text=' '.join('﴿' + g['text'] + '﴾' for g in groups), status='verified', grade='قرآن',
                        takhrij='؛ '.join(f'القرآن الكريم {refs(g)} (نص Tanzil كما هو)' for g in groups),
                        quranRef=';'.join(refs(g) for g in groups),
                        **({'preface': 'يُستعاذ بالله من الشيطان الرجيم قبل القراءة'} if lead else {}))
            cnt['verified'] += 1; items.append(base); continue
        w = skel_words(c); gs = grams(w); cover = collections.Counter()
        for g in gs:
            for k in idx.get(g, ()): cover[k] += 1
        hs = 0; ref = ''; grade = ''
        if cover:
            k, n = cover.most_common(1)[0]; hs = n / len(gs); e, num, grades = H[k]
            ref = f'{e} #{num}'; grade = '، '.join(f"{x.get('name')}: {x.get('grade')}" for x in grades)
        t = tr(c)
        ok = hs >= 0.6 and t >= 0.8 and len(w) >= 4
        base.update(text=c, status='auto' if ok else 'pending', takhrij=ref if ok else '', grade=grade if ok else '',
                    matchScore=round(hs, 2), tashkeel=round(t, 2), bestMatch=ref)
        cnt[base['status']] += 1; items.append(base)
    for x in items: x['verified'] = x['status'] == 'verified'
    new.append({'id': f"hisn-{cat['id']:03d}", 'title': cat['title_ar'].replace('ُل', 'ل') if False else cat['title_ar'],
                'source': 'حصن المسلم (islamic-data-json، MIT) + Tanzil؛ مطابقة آلية مع أحاديث مفتوحة', 'items': items})
d['chapters'] = chapters + new
outp.write_text(json.dumps(d, ensure_ascii=False, indent=1), encoding='utf-8')
print(dict(cnt), 'chapters:', len(new), 'with visible items:', sum(1 for c in new if any(i['status'] != 'pending' for i in c['items'])))
