#!/usr/bin/env python3
"""Fetches wikitext of chosen Arabic Wikisource poem pages and reports structure (first lines) for review."""
import json, re, sys, time, urllib.error, urllib.parse, urllib.request
UA = 'MishkatApp-content-research/1.0 (https://github.com/allethyeme-wq/-; contact via repo issues)'
PAGES = ['لامية العرب', 'لامية العجم', 'معلقة امرئ القيس', 'معلقة عنترة بن شداد', 'أمن أم أوفى دمنة لم تكلم (معلقة)', 'ديوان الإمام الشافعي', 'يا جارة الوادي', 'سجا الليل', 'ديوان الخنساء (مطبعة التقدم، 1930)']
def api(p):
    u = 'https://ar.wikisource.org/w/api.php?' + urllib.parse.urlencode(p | {'format': 'json'})
    for w in (1.5, 10, 30, 60):
        time.sleep(w)
        try: return json.load(urllib.request.urlopen(urllib.request.Request(u, headers={'User-Agent': UA}), timeout=60))
        except urllib.error.HTTPError as e:
            if e.code != 429: raise
    raise SystemExit('rl')
out = ['# هيكل صفحات الشعر (ويكي مصدر)', '']
for t in PAGES:
    d = api({'action': 'query', 'titles': t, 'prop': 'revisions', 'rvprop': 'content|ids', 'rvslots': 'main', 'redirects': 1})
    pg = list(d['query']['pages'].values())[0]
    if 'revisions' not in pg: out.append(f'## {t}: مفقودة'); continue
    r = pg['revisions'][0]; txt = r['slots']['main']['*']
    out.append(f"## {pg['title']} (rev {r['revid']}, {len(txt)} chars)\n```\n{txt[:1100]}\n```")
open('docs/POETRY_STRUCTURE.md', 'w', encoding='utf-8').write('\n'.join(out))
