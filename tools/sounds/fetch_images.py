#!/usr/bin/env python3
"""Backdrop photos per sound category from Wikimedia Commons (Featured/Quality pictures only; CC0/PD/CC BY/CC BY-SA).
Writes candidates to build/img_candidates (jpeg 640px) + docs/SOUND_IMAGES_CANDIDATES.md for visual review; final pick is by explicit list."""
import html, json, pathlib, re, subprocess, sys, tempfile, time, urllib.error, urllib.parse, urllib.request
UA = 'MishkatApp-content-research/1.0 (https://github.com/allethyeme-wq/-; contact via repo issues)'
root = pathlib.Path(__file__).resolve().parents[2]
TERMS = {'rain': 'rain drops', 'storm': 'thunderstorm lightning', 'waterfall': 'waterfall', 'sea': 'sea waves beach', 'river': 'river stream',
         'wind': 'windy field grass', 'night': 'night sky stars', 'lake': 'lake mountains reflection', 'forest': 'forest sunlight trees',
         'birds': 'bird branch', 'fire': 'campfire flames', 'cave': 'cave', 'insects': 'cicada', 'desert': 'desert dunes'}
import os
if os.environ.get('TERMS_JSON'): TERMS = json.loads(os.environ['TERMS_JSON'])
def api(p):
    u = 'https://commons.wikimedia.org/w/api.php?' + urllib.parse.urlencode(p | {'format': 'json'})
    for w in (1.5, 10, 30, 60):
        time.sleep(w)
        try: return json.load(urllib.request.urlopen(urllib.request.Request(u, headers={'User-Agent': UA}), timeout=60))
        except urllib.error.HTTPError as e:
            if e.code != 429: raise
    raise SystemExit('rl')
def clean(s): return html.unescape(re.sub(r'<[^>]+>', '', s or '')).strip()
def ok(l):
    l = l.upper(); return not ('NC' in l or 'ND' in l) and l.startswith(('CC BY', 'CC0', 'PUBLIC DOMAIN', 'PD'))
outdir = root / 'build/img_candidates'; outdir.mkdir(parents=True, exist_ok=True)
rep = ['# مرشحو صور الخلفيات (ويكيميديا كومنز — صور مميزة/جودة)', '']
for cid, term in TERMS.items():
    got = 0
    for cat in ('Featured pictures on Wikimedia Commons', 'Quality images'):
        d = api({'action': 'query', 'generator': 'search', 'gsrsearch': f'{term} incategory:"{cat}" filetype:bitmap', 'gsrnamespace': 6, 'gsrlimit': 12,
                 'prop': 'imageinfo', 'iiprop': 'url|size|mime|extmetadata', 'iiurlwidth': 640})
        for p in (d.get('query', {}).get('pages', {}) or {}).values():
            ii = (p.get('imageinfo') or [{}])[0]
            if ii.get('mime') not in ('image/jpeg',) or ii.get('width', 0) < 2000 or got >= 5: continue
            m = ii['extmetadata']; lic = clean(m.get('LicenseShortName', {}).get('value'))
            if not ok(lic): continue
            fn = f'{cid}_{got + 1}.jpg'
            try: (outdir / fn).write_bytes(urllib.request.urlopen(urllib.request.Request(ii['thumburl'], headers={'User-Agent': UA}), timeout=90).read())
            except Exception as e: print('dl fail', e); continue
            time.sleep(1.5); got += 1
            rep.append(f"| {fn} | {p['title'][5:]} | {lic} | {clean(m.get('Artist', {}).get('value'))[:60]} | {ii.get('descriptionurl')} |")
            print(rep[-1], flush=True)
(root / ('docs/SOUND_IMAGES_CANDIDATES2.md' if os.environ.get('TERMS_JSON') else 'docs/SOUND_IMAGES_CANDIDATES.md')).write_text('\n'.join(rep), encoding='utf-8')
# contact sheets (one per category) so they can be reviewed visually
for cid in TERMS:
    fs = sorted(outdir.glob(f'{cid}_*.jpg'))
    if not fs: continue
    cmd = ['ffmpeg', '-y', '-loglevel', 'error']
    for f in fs: cmd += ['-i', str(f)]
    fl = ''.join(f'[{i}:v]scale=320:200:force_original_aspect_ratio=increase,crop=320:200[v{i}];' for i in range(len(fs)))
    fl += ''.join(f'[v{i}]' for i in range(len(fs))) + f'hstack=inputs={len(fs)}[o]'
    subprocess.run(cmd + ['-filter_complex', fl, '-map', '[o]', str(outdir / f'sheet_{cid}.jpg')])
