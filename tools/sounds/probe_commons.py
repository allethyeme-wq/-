#!/usr/bin/env python3
"""Lists audio files on Wikimedia Commons for nature-sound search terms with their per-file licences.
Review material only. Uses the public MediaWiki API with an honest User-Agent (Wikimedia policy)."""
import json, re, sys, urllib.parse, urllib.request, html
UA = 'MishkatApp-content-research/1.0 (https://github.com/allethyeme-wq/-; contact via repo issues)'
TERMS = ['rain', 'thunderstorm', 'ocean waves', 'sea waves beach', 'wind', 'forest birds', 'birdsong', 'river stream', 'waterfall',
         'crickets night', 'rainforest', 'desert wind', 'campfire', 'lake water', 'thunder']
OK = ('CC0', 'Public domain', 'PD', 'CC BY', 'CC BY-SA')
def api(params):
    url = 'https://commons.wikimedia.org/w/api.php?' + urllib.parse.urlencode(params | {'format': 'json'})
    with urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent': UA}), timeout=60) as r:
        return json.load(r)
def clean(s): return html.unescape(re.sub(r'<[^>]+>', '', s or '')).strip()
seen = {}
for t in TERMS:
    d = api({'action': 'query', 'generator': 'search', 'gsrsearch': f'{t} filetype:audio', 'gsrnamespace': 6, 'gsrlimit': 25,
             'prop': 'imageinfo', 'iiprop': 'url|size|mime|extmetadata|mediatype'})
    for p in (d.get('query', {}).get('pages', {}) or {}).values():
        ii = (p.get('imageinfo') or [{}])[0]
        if ii.get('mediatype') != 'AUDIO': continue
        m = ii.get('extmetadata', {})
        lic = clean(m.get('LicenseShortName', {}).get('value'))
        seen.setdefault(p['title'], dict(term=t, lic=lic, artist=clean(m.get('Artist', {}).get('value'))[:60], url=ii.get('url'), size=ii.get('size', 0), mime=ii.get('mime')))
print('| الكلمة | الملف | الترخيص | المؤلف | الحجم KB | مقبول مبدئياً |')
print('|---|---|---|---|---|---|')
for title, v in sorted(seen.items(), key=lambda kv: (kv[1]['term'], kv[0])):
    ok = any(v['lic'].upper().startswith(x.upper()) for x in OK) and 'NC' not in v['lic'].upper() and 'ND' not in v['lic'].upper()
    print(f"| {v['term']} | {title[5:]} | {v['lic']} | {v['artist']} | {v['size']//1024} | {'نعم' if ok else 'لا'} |")
print(f'\nالإجمالي: {len(seen)} ملفاً')
