#!/usr/bin/env python3
"""Lists Commons categories that look like nature sound categories, with audio file counts."""
import json, urllib.parse, urllib.request
UA = 'MishkatApp-content-research/1.0 (https://github.com/allethyeme-wq/-; contact via repo issues)'
def api(p):
    u = 'https://commons.wikimedia.org/w/api.php?' + urllib.parse.urlencode(p | {'format': 'json'})
    return json.load(urllib.request.urlopen(urllib.request.Request(u, headers={'User-Agent': UA}), timeout=60))
terms = ['rain sounds','thunder sounds','waterfall sounds','fire sounds','wind sounds','ocean sounds','sea sounds','bird sounds','river sounds','stream sounds','cave sounds','desert sounds','lake sounds','forest sounds','insect sounds','frog sounds','nature sounds','audio files of nature','sounds of water','crickets','cicadas','owls','nightingale']
out = ['# فئات كومنز المرشحة', '']
for t in terms:
    d = api({'action': 'query', 'list': 'search', 'srsearch': t, 'srnamespace': 14, 'srlimit': 8})
    for h in d['query']['search']:
        c = api({'action': 'query', 'titles': h['title'], 'prop': 'categoryinfo'})
        pg = list(c['query']['pages'].values())[0].get('categoryinfo', {})
        out.append(f"- [{t}] {h['title']} files={pg.get('files',0)} subcats={pg.get('subcats',0)}")
open('docs/SOUNDS_CATEGORIES.md', 'w', encoding='utf-8').write('\n'.join(out))
print('\n'.join(out))
