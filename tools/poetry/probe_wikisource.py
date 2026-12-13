#!/usr/bin/env python3
"""Probe Arabic Wikisource for classical poems: lists poem pages by famous poets with size and a text sample."""
import json, time, urllib.error, urllib.parse, urllib.request
UA = 'MishkatApp-content-research/1.0 (https://github.com/allethyeme-wq/-; contact via repo issues)'
def api(p):
    u = 'https://ar.wikisource.org/w/api.php?' + urllib.parse.urlencode(p | {'format': 'json'})
    for w in (1.5, 10, 30, 60):
        time.sleep(w)
        try: return json.load(urllib.request.urlopen(urllib.request.Request(u, headers={'User-Agent': UA}), timeout=60))
        except urllib.error.HTTPError as e:
            if e.code != 429: raise
    raise SystemExit('rl')
out = ['# استكشاف ويكي مصدر العربية (الشعر)', '']
for t in ['شعر', 'قصيدة', 'ديوان', 'معلقة', 'لامية', 'المتنبي', 'أحمد شوقي', 'ابن الرومي', 'الإمام الشافعي', 'أبو العلاء المعري']:
    d = api({'action': 'query', 'list': 'search', 'srsearch': t, 'srnamespace': 0, 'srlimit': 12, 'srprop': 'size|snippet'})
    out.append(f'## بحث: {t}')
    for h in d['query']['search']:
        out.append(f"- {h['title']} ({h['size']} bytes)")
d = api({'action': 'query', 'list': 'search', 'srsearch': 'قصائد', 'srnamespace': 14, 'srlimit': 20})
out.append('## تصنيفات')
for h in d['query']['search']: out.append(f"- {h['title']}")
open('docs/POETRY_WIKISOURCE_PROBE.md', 'w', encoding='utf-8').write('\n'.join(out))
print('\n'.join(out))
