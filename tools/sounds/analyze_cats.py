#!/usr/bin/env python3
"""Phase 1: lists licence-ok audio files of curated Commons categories, downloads each to a temp dir and measures it
with ffmpeg (duration, loudness, peak, silence gaps, spectral flatness). Writes docs/SOUNDS_ANALYSIS.md for review."""
import html, json, pathlib, re, subprocess, sys, tempfile, time, urllib.error, urllib.parse, urllib.request
UA = 'MishkatApp-content-research/1.0 (https://github.com/allethyeme-wq/-; contact via repo issues)'
CATS = {
 'rain': ['Sounds of rain'], 'storm': ['Audio files of thunder'],
 'water': ['Sounds of water', 'Sounds of water wheels'], 'sea': ['Sounds of Sea'],
 'birds': ['Sounds of birds', 'Singing birds'], 'fire': ['Sounds of burning'],
 'nature': ['Audio files of nature in Kenya', 'Audio files of nature in Thailand', 'Audio files of nature in Namibia'],
 'insects': ['Cicada orni'],
}
BAD = re.compile(r'music|song|speech|reading|read by|interview|quintet|quartet|symphony|concerto|anthem|lecture|voice|spoken|podcast|opera|sonata|choir|radio|news|address|LL-Q|pronunciation', re.I)
def api(p):
    u = 'https://commons.wikimedia.org/w/api.php?' + urllib.parse.urlencode(p | {'format': 'json'})
    for w in (1.5, 10, 30, 60, 120):
        time.sleep(w)
        try: return json.load(urllib.request.urlopen(urllib.request.Request(u, headers={'User-Agent': UA}), timeout=60))
        except urllib.error.HTTPError as e:
            if e.code != 429: raise
    raise SystemExit('rate limited')
def clean(s): return html.unescape(re.sub(r'<[^>]+>', '', s or '')).strip()
def ok(lic):
    l = lic.upper()
    return not ('NC' in l or 'ND' in l) and l.startswith(('CC BY', 'CC0', 'PUBLIC DOMAIN', 'PD'))
def members(cat, depth=1):
    res, subs, cont = [], [], {}
    while True:
        d = api({'action': 'query', 'list': 'categorymembers', 'cmtitle': 'Category:' + cat, 'cmtype': 'file|subcat', 'cmlimit': 200} | cont)
        for m in d['query']['categorymembers']:
            (subs if m['title'].startswith('Category:') else res).append(m['title'])
        if 'continue' in d: cont = d['continue']
        else: break
    if depth: 
        for s in subs[:12]: res += members(s[9:], depth - 1)
    return res
def info(titles):
    out = {}
    for i in range(0, len(titles), 40):
        d = api({'action': 'query', 'titles': '|'.join(titles[i:i+40]), 'prop': 'imageinfo', 'iiprop': 'url|size|mediatype|extmetadata'})
        for p in d['query']['pages'].values():
            ii = (p.get('imageinfo') or [None])[0]
            if ii: out[p['title']] = ii
    return out
def measure(path):
    r = subprocess.run(['ffmpeg', '-hide_banner', '-t', '90', '-i', path, '-af', 'volumedetect,silencedetect=n=-50dB:d=1.5,aspectralstats=measure=flatness,ametadata=print:key=lavfi.aspectralstats.1.flatness:file=-', '-f', 'null', '-'], capture_output=True, text=True)
    t = r.stderr
    g = lambda k: (re.search(k + r':\s*(-?[\d.]+)', t) or [None, None])[1]
    dur = re.search(r'Duration: (\d+):(\d+):([\d.]+)', t)
    d = int(dur[1]) * 3600 + int(dur[2]) * 60 + float(dur[3]) if dur else 0
    fl = [float(x) for x in re.findall(r'flatness=([\d.e+-]+)', r.stdout)]
    return dict(dur=d, mean=g('mean_volume'), peak=g('max_volume'), gaps=t.count('silence_start'), flat=sum(fl) / len(fl) if fl else None)
import os
SEARCH = {'waterfall': ['waterfall sound', 'cascade water falling', 'waterfall recording'], 'sea': ['sea waves recording', 'ocean waves crashing beach', 'surf waves shore sound'],
          'river': ['river flowing sound', 'mountain stream recording', 'brook babbling'], 'wind': ['wind blowing recording', 'wind in trees ambience', 'wind howling'],
          'lake': ['lake ambience', 'lake shore water lapping', 'pond ambience frogs'], 'cave': ['cave dripping water', 'cave ambience', 'dripping water'],
          'desert': ['desert wind', 'desert ambience night', 'sand wind'], 'night': ['crickets night recording', 'night ambience insects', 'frogs chorus night'],
          'forest': ['forest ambience', 'dawn chorus woodland']}
def search_titles(terms):
    out = []
    for t in terms:
        d = api({'action': 'query', 'list': 'search', 'srsearch': t + ' filetype:audio', 'srnamespace': 6, 'srlimit': 25})
        out += [h['title'] for h in d['query']['search']]
    return out
if os.environ.get('MODE') == 'search':
    CATS = {k: [] for k in SEARCH}
    members = lambda c, depth=1: []
    _orig = None
rows = ['# تحليل مقاطع الأصوات الطبيعية', '', '| فئة | ملف | ترخيص | مدة | متوسط dB | ذروة dB | فجوات صمت | مسطّحية الطيف | وصف |', '|---|---|---|---|---|---|---|---|---|']
for cid, cats in CATS.items():
    titles = []
    for c in cats: titles += members(c)
    if os.environ.get('MODE') == 'search': titles = search_titles(SEARCH[cid])
    titles = [t for t in dict.fromkeys(titles) if t.lower().endswith(('.ogg', '.oga', '.mp3', '.wav', '.flac', '.opus')) and not BAD.search(t)]
    inf = info(titles)
    n = 0
    for t, ii in inf.items():
        m = ii.get('extmetadata', {}); lic = clean(m.get('LicenseShortName', {}).get('value'))
        if not ok(lic) or not (200_000 < ii['size'] < 15_000_000) or n >= 14: continue
        with tempfile.TemporaryDirectory() as td:
            f = pathlib.Path(td) / 'a'
            try: f.write_bytes(urllib.request.urlopen(urllib.request.Request(ii['url'], headers={'User-Agent': UA}), timeout=120).read())
            except Exception as e: print('dl fail', t, e); continue
            time.sleep(1.5)
            ms = measure(str(f))
        n += 1
        desc = clean(m.get('ImageDescription', {}).get('value'))[:90].replace('|', '/')
        fl = f"{ms['flat']:.3f}" if ms['flat'] is not None else '?'
        rows.append(f"| {cid} | {t[5:]} | {lic} | {ms['dur']:.0f} | {ms['mean']} | {ms['peak']} | {ms['gaps']} | {fl} | {desc} |")
        print(rows[-1], flush=True)
pathlib.Path('docs/SOUNDS_ANALYSIS2.md' if os.environ.get('MODE') == 'search' else 'docs/SOUNDS_ANALYSIS.md').write_text('\n'.join(rows), encoding='utf-8')
