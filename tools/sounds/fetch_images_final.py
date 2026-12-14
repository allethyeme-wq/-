#!/usr/bin/env python3
"""Downloads the visually-reviewed picks (tools/sounds/image_picks.json), re-verifies the licence, resizes to 900px wide JPEG,
writes apps/mishkat/assets/sounds/img/<n>.jpg and images.json (category, author, licence, source)."""
import html, json, pathlib, re, subprocess, tempfile, time, urllib.error, urllib.parse, urllib.request
UA = 'MishkatApp-content-research/1.0 (https://github.com/allethyeme-wq/-; contact via repo issues)'
root = pathlib.Path(__file__).resolve().parents[2]; out = root / 'apps/mishkat/assets/sounds/img'; out.mkdir(parents=True, exist_ok=True)
def api(p):
    u = 'https://commons.wikimedia.org/w/api.php?' + urllib.parse.urlencode(p | {'format': 'json'})
    for w in (1.5, 10, 30, 60):
        time.sleep(w)
        try: return json.load(urllib.request.urlopen(urllib.request.Request(u, headers={'User-Agent': UA}), timeout=60))
        except urllib.error.HTTPError as e:
            if e.code != 429: raise
    raise SystemExit('rl')
def clean(s): return html.unescape(re.sub(r'<[^>]+>', '', s or '')).strip()
items = []
for i, (cat, key, fn) in enumerate(json.load(open(root / 'tools/sounds/image_picks.json', encoding='utf-8'))):
    d = api({'action': 'query', 'titles': 'File:' + fn, 'prop': 'imageinfo', 'iiprop': 'url|extmetadata', 'iiurlwidth': 1000})
    ii = list(d['query']['pages'].values())[0]['imageinfo'][0]
    m = ii['extmetadata']; lic = clean(m['LicenseShortName']['value'])
    if not lic.upper().startswith(('CC BY', 'CC0', 'PUBLIC DOMAIN', 'PD')) or 'NC' in lic.upper() or 'ND' in lic.upper(): print('REJECT', fn, lic); continue
    with tempfile.TemporaryDirectory() as td:
        src = pathlib.Path(td) / 'i.jpg'
        src.write_bytes(urllib.request.urlopen(urllib.request.Request(ii['thumburl'], headers={'User-Agent': UA}), timeout=120).read())
        dst = out / f'{key}.jpg'
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', str(src), '-vf', 'scale=900:-2', '-q:v', '5', str(dst)], check=True)
    items.append({'category': cat, 'file': f'assets/sounds/img/{key}.jpg', 'license': lic, 'author': clean(m.get('Artist', {}).get('value'))[:80],
                  'source': ii['descriptionurl'], 'title': fn, 'bytes': dst.stat().st_size})
    print('ok', key, lic, dst.stat().st_size // 1024, 'KB', flush=True); time.sleep(1.5)
(out / 'images.json').write_text(json.dumps({'schema': 1, 'items': items}, ensure_ascii=False, indent=1), encoding='utf-8')
