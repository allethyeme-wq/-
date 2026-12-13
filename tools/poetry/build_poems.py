#!/usr/bin/env python3
"""Builds apps/mishkat/assets/data/poems.json from Arabic Wikisource (text CC BY-SA 4.0; the poets' works are public domain).
Only the verse text is taken (header templates dropped); tatweel (ـ, purely typographic) is removed; nothing else is altered."""
import json, pathlib, re, time, urllib.error, urllib.parse, urllib.request
UA = 'MishkatApp-content-research/1.0 (https://github.com/allethyeme-wq/-; contact via repo issues)'
root = pathlib.Path(__file__).resolve().parents[2]
POEMS = [  # id, page, poet, poet note, title
 ('lamiyat-arab', 'لامية العرب', 'الشنفرى', 'شاعر جاهلي', 'لامية العرب'),
 ('lamiyat-ajam', 'لامية العجم', 'الطغرائي', 'ت. نحو ٥١٥هـ', 'لامية العجم'),
 ('muallaqa-imru', 'معلقة امرئ القيس', 'امرؤ القيس', 'شاعر جاهلي', 'معلقة امرئ القيس'),
 ('muallaqa-antara', 'معلقة عنترة بن شداد', 'عنترة بن شداد', 'شاعر جاهلي', 'معلقة عنترة'),
 ('muallaqa-zuhair', 'أمن أم أوفى دمنة لم تكلم (معلقة)', 'زهير بن أبي سلمى', 'شاعر جاهلي', 'معلقة زهير'),
 ('muallaqa-tarafa', 'لخولة أطلال ببرقة ثهمد (معلقة)', 'طرفة بن العبد', 'شاعر جاهلي', 'معلقة طرفة'),
 ('yajarat-wadi', 'يا جارة الوادي', 'أحمد شوقي', 'ت. ١٣٥١هـ / ١٩٣٢م', 'يا جارة الوادي'),
 ('saja-layl', 'سجا الليل', 'أحمد شوقي', 'ت. ١٣٥١هـ / ١٩٣٢م', 'سجا الليل'),
]
def api(p):
    u = 'https://ar.wikisource.org/w/api.php?' + urllib.parse.urlencode(p | {'format': 'json'})
    for w in (1.5, 10, 30, 60):
        time.sleep(w)
        try: return json.load(urllib.request.urlopen(urllib.request.Request(u, headers={'User-Agent': UA}), timeout=60))
        except urllib.error.HTTPError as e:
            if e.code != 429: raise
    raise SystemExit('rl')
def clean(s): return re.sub(r'\s+', ' ', s.replace('ـ', '')).strip()
def parse(txt):
    rows = []
    m = re.search(r'\{\{أبيات\s*\|(.*?)\n?\}\}', txt, re.S)
    if m:
        for ln in m.group(1).split('\n'):
            if '\\\\' in ln:
                a, b = ln.split('\\\\', 1); rows.append((clean(a), clean(b)))
    if not rows:
        for ln in txt.split('\n'):
            if ln.startswith('|') and '||' in ln and not ln.startswith('|-'):
                a, b = ln[1:].split('||', 1); rows.append((clean(a), clean(b)))
    return [r for r in rows if r[0] and r[1] and '{{' not in r[0] + r[1] and '[[' not in r[0] + r[1]]
out, rep = [], ['# تقرير بناء الشعر', '']
for pid, page, poet, note, title in POEMS:
    d = api({'action': 'query', 'titles': page, 'prop': 'revisions', 'rvprop': 'content|ids', 'rvslots': 'main', 'redirects': 1})
    pg = list(d['query']['pages'].values())[0]
    if 'revisions' not in pg: rep.append(f'- {title}: الصفحة مفقودة'); continue
    r = pg['revisions'][0]; verses = parse(r['slots']['main']['*'])
    if len(verses) < 8: rep.append(f'- {title}: فشل التحليل ({len(verses)} بيتاً) — مستبعدة'); continue
    out.append({'id': pid, 'title': title, 'poet': poet, 'poetNote': note, 'verses': [list(v) for v in verses],
                'source': 'https://ar.wikisource.org/wiki/' + urllib.parse.quote(pg['title'].replace(' ', '_')), 'revision': r['revid'],
                'license': 'نص الشاعر من الملك العام؛ النقل الرقمي من ويكي مصدر العربية (CC BY-SA 4.0)'})
    rep.append(f'- {title}: {len(verses)} بيتاً، revision {r["revid"]}')
(root / 'apps/mishkat/assets/data/poems.json').write_text(json.dumps({'schema': 1, 'poems': out}, ensure_ascii=False, indent=1), encoding='utf-8')
(root / 'docs/POETRY_BUILD_REPORT.md').write_text('\n'.join(rep) + '\n\nلم تُراجع النصوص مقابل طبعة مطبوعة؛ هي منقولة كما في ويكي مصدر (مراجعة بشرية مطلوبة).\n', encoding='utf-8')
print('\n'.join(rep))
