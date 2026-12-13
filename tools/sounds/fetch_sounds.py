#!/usr/bin/env python3
"""Picks licence-clean nature sounds from Wikimedia Commons (CC0/PD/CC BY/CC BY-SA only), downloads, trims to <=90 s,
encodes mono 64 kbps MP3 (small app size), writes apps/mishkat/assets/sounds/*.mp3 + sounds.json with full attribution."""
import json, re, subprocess, sys, urllib.parse, urllib.request, html, pathlib, tempfile
UA = 'MishkatApp-content-research/1.0 (https://github.com/allethyeme-wq/-; contact via repo issues)'
root = pathlib.Path(__file__).resolve().parents[2]; out = root / 'apps/mishkat/assets/sounds'; out.mkdir(parents=True, exist_ok=True)
CATS = [('rain', 'مطر', 'rain'), ('thunderstorm', 'عاصفة رعدية', 'storm'), ('ocean waves', 'أمواج المحيط', 'waves'), ('sea waves beach', 'شاطئ البحر', 'beach'),
        ('wind', 'رياح', 'wind'), ('forest birds', 'طيور الغابة', 'forest'), ('birdsong', 'تغريد الطيور', 'birds'), ('river stream', 'جدول ماء', 'stream'),
        ('waterfall', 'شلال', 'waterfall'), ('crickets night', 'ليل وصراصير', 'night'), ('campfire', 'نار مشتعلة', 'fire'), ('lake water', 'ماء بحيرة', 'lake')]
RANK = {'CC0': 0, 'PUBLIC DOMAIN': 0, 'PD': 0, 'CC BY': 1, 'CC BY-SA': 2}
def api(p):
    u = 'https://commons.wikimedia.org/w/api.php?' + urllib.parse.urlencode(p | {'format': 'json'})
    return json.load(urllib.request.urlopen(urllib.request.Request(u, headers={'User-Agent': UA}), timeout=60))
def clean(s): return html.unescape(re.sub(r'<[^>]+>', '', s or '')).strip()
def rank(lic):
    l = lic.upper()
    if 'NC' in l or 'ND' in l: return None
    for k in ('CC BY-SA', 'CC BY', 'CC0', 'PUBLIC DOMAIN', 'PD'):
        if l.startswith(k): return RANK[k if k in RANK else 'CC0']
    return None
items, used = [], set()
for term, ar, ident in CATS:
    d = api({'action': 'query', 'generator': 'search', 'gsrsearch': f'{term} filetype:audio', 'gsrnamespace': 6, 'gsrlimit': 30,
             'prop': 'imageinfo', 'iiprop': 'url|size|mime|extmetadata|mediatype'})
    cands = []
    for p in (d.get('query', {}).get('pages', {}) or {}).values():
        ii = (p.get('imageinfo') or [{}])[0]
        if ii.get('mediatype') != 'AUDIO' or ii.get('size', 0) > 12_000_000 or ii.get('size', 0) < 150_000: continue
        m = ii.get('extmetadata', {}); lic = clean(m.get('LicenseShortName', {}).get('value')); r = rank(lic)
        if r is None or p['title'] in used: continue
        cands.append((r, ii['size'], p['title'], ii, lic, clean(m.get('Artist', {}).get('value'))[:80]))
    cands.sort(key=lambda c: (c[0], -c[1]))
    for n, (r, size, title, ii, lic, artist) in enumerate(cands[:2], 1):
        used.add(title); sid = f'{ident}{n}'
        with tempfile.TemporaryDirectory() as td:
            src = pathlib.Path(td) / 'in'
            try: src.write_bytes(urllib.request.urlopen(urllib.request.Request(ii['url'], headers={'User-Agent': UA}), timeout=120).read())
            except Exception as e: print('download failed', title, e); continue
            dst = out / f'{sid}.mp3'
            rc = subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', str(src), '-t', '90', '-ac', '1', '-ar', '44100', '-b:a', '64k',
                                 '-af', 'afade=t=in:d=1.5,areverse,afade=t=in:d=1.5,areverse', str(dst)]).returncode
        if rc != 0 or not dst.exists(): print('ffmpeg failed', title); continue
        items.append({'id': sid, 'category': ar, 'categoryId': ident, 'title': title[5:].rsplit('.', 1)[0], 'file': f'assets/sounds/{sid}.mp3',
                      'license': lic, 'author': artist or 'غير محدد', 'source': ii.get('descriptionurl') or ii['url'], 'bytes': dst.stat().st_size,
                      'note': 'اقتُطع حتى ٩٠ ثانية وحُوّل إلى MP3 أحادي مع تلاشٍ في الطرفين'})
        print('ok', sid, lic, dst.stat().st_size // 1024, 'KB')
(out / 'sounds.json').write_text(json.dumps({'schema': 1, 'items': items}, ensure_ascii=False, indent=1), encoding='utf-8')
print(len(items), 'sounds', sum(i['bytes'] for i in items) // 1024, 'KB total')
