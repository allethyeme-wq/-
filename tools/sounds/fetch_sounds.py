#!/usr/bin/env python3
"""Downloads an explicit, human-curated list of Commons recordings (chosen after docs/SOUNDS_ANALYSIS*.md metrics),
verifies the licence again from the API (CC0/PD/CC BY/CC BY-SA only), normalises loudness, builds a seamless loop
(tail cross-faded into the head) and writes apps/mishkat/assets/sounds/*.mp3 + sounds.json (author/licence/source)."""
import html, json, pathlib, re, subprocess, tempfile, time, urllib.error, urllib.parse, urllib.request
UA = 'MishkatApp-content-research/1.0 (https://github.com/allethyeme-wq/-; contact via repo issues)'
root = pathlib.Path(__file__).resolve().parents[2]; out = root / 'apps/mishkat/assets/sounds'; out.mkdir(parents=True, exist_ok=True)
LIST = [  # (id, arabic category, arabic label, Commons file name)
 ('rain1', 'مطر', 'مطر في الغابة', 'Bourne woods rain 2020-05-10 0800.mp3'),
 ('rain2', 'مطر', 'مطر غزير', 'Heavy rain in Glenshaw, PA.ogg'),
 ('rain3', 'مطر', 'مطر على النافذة', 'Rain against the window.ogg'),
 ('rain4', 'مطر', 'مطر هادئ', 'Rain (1).ogg'),
 ('storm1', 'عواصف', 'عاصفة رعدية', 'Rhumphries - rbh-thunder-storm.ogg'),
 ('storm2', 'عواصف', 'زخات مع رعد', 'Medium shower accompanied by thunders.ogg'),
 ('storm3', 'عواصف', 'مطر ورعد وطيور', 'Rain thunder and birds.ogg'),
 ('storm4', 'عواصف', 'رعد قريب', 'Booming Thunder 2023-10-09 2-07-34 am.ogg'),
 ('fall1', 'شلالات', 'شلال متدفق', 'Catarata Pacchacc.flac'),
 ('fall2', 'شلالات', 'شلال جبلي', 'Catarata Paqchaq.flac'),
 ('sea1', 'بحر', 'أمواج الشاطئ', 'Lake Okeechobee Surf in April 2016.ogg'),
 ('sea2', 'بحر', 'شاطئ الحصى', 'On a pebble beach.ogg'),
 ('river1', 'أنهار', 'نهر صغير', 'A little river.ogg'),
 ('river2', 'أنهار', 'ماء النهر بين الجبال', 'Montes de Valsaín (RPS 01-11-2026) sonido del agua en el río Eresma.wav'),
 ('river3', 'أنهار', 'جدول ماء', 'Swale.ogg'),
 ('wind1', 'رياح', 'رياح عاتية', 'Howling wind.ogg'),
 ('wind2', 'رياح', 'رياح بين الصنوبر', 'Wind in Swedish pine forest at 25 mps.ogg'),
 ('wind3', 'رياح', 'نسيم وطيور', 'Gentle breeze and birds singing.ogg'),
 ('wind4', 'رياح', 'رياح وثلج ليلاً', '20221229 - Abisko Turiststation at night - Wind and snow.wav'),
 ('night1', 'ليل', 'ضفادع في الليل', 'Frogs croak calling chorus at night.ogg'),
 ('night2', 'ليل', 'جوقة ضفادع', 'Night Chorus of Frogs and Toads in Niger Delta.ogg'),
 ('night3', 'ليل', 'ليل مع مطر وحشرات', '2013-07-24 00-19-04hrs Chiang Mai Chang Khien rain animal sounds night time.ogg'),
 ('lake1', 'بحيرات', 'بركة هادئة', 'Nature sounds ambience in a Dordogne pond.ogg'),
 ('forest1', 'غابات', 'سكون الغابة', 'Forest ambience (Gravity Sound).wav'),
 ('forest2', 'غابات', 'فجر في الغابة', '20090610 0 ambience.ogg'),
 ('birds1', 'طيور', 'تغريد الصباح', 'Bourne woods 2020-05-04 0740.mp3'),
 ('birds2', 'طيور', 'طيور الغابة', 'Bourne woods 2020-05-13 0810.mp3'),
 ('birds3', 'طيور', 'طيور مع نسيم', 'Breeze birds and geese.ogg'),
 ('fire1', 'نار', 'نار الحطب', 'WWS Bonfireburning.ogg'),
 ('fire2', 'نار', 'عشب يحترق', 'Dry grass burning in open fireplace.ogg'),
 ('cave1', 'كهوف', 'قطرات في كهف', 'Water drops dripping.ogg'),
 ('insects1', 'حشرات', 'زيز الصيف', 'Cicada orni.ogg'),
]
def api(p):
    u = 'https://commons.wikimedia.org/w/api.php?' + urllib.parse.urlencode(p | {'format': 'json'})
    for w in (1.5, 10, 30, 60):
        time.sleep(w)
        try: return json.load(urllib.request.urlopen(urllib.request.Request(u, headers={'User-Agent': UA}), timeout=60))
        except urllib.error.HTTPError as e:
            if e.code != 429: raise
    raise SystemExit('rate limited')
def clean(s): return html.unescape(re.sub(r'<[^>]+>', '', s or '')).strip()
def ok(lic):
    l = lic.upper(); return not ('NC' in l or 'ND' in l) and l.startswith(('CC BY', 'CC0', 'PUBLIC DOMAIN', 'PD'))
def dur(path):
    r = subprocess.run(['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', path], capture_output=True, text=True)
    return float(r.stdout.strip())
items = []
for sid, cat, label, fn in LIST:
    d = api({'action': 'query', 'titles': 'File:' + fn, 'prop': 'imageinfo', 'iiprop': 'url|extmetadata|size'})
    ii = (list(d['query']['pages'].values())[0].get('imageinfo') or [None])[0]
    if not ii: print('MISSING', fn); continue
    m = ii['extmetadata']; lic = clean(m.get('LicenseShortName', {}).get('value'))
    if not ok(lic): print('LICENCE REJECTED', fn, lic); continue
    artist = clean(m.get('Artist', {}).get('value'))[:80] or 'غير محدد'
    with tempfile.TemporaryDirectory() as td:
        src = pathlib.Path(td) / 'in'; dst = out / f'{sid}.mp3'
        src.write_bytes(urllib.request.urlopen(urllib.request.Request(ii['url'], headers={'User-Agent': UA}), timeout=180).read())
        T = min(dur(str(src)), 75.0); X = min(3.0, T / 4)
        fc = (f'[0:a]atrim=0:{T},asetpts=PTS-STARTPTS,aformat=sample_rates=44100:channel_layouts=mono[s];'
              f'[s]asplit[s1][s2];[s1]atrim={X}:{T},asetpts=PTS-STARTPTS[b];[s2]atrim=0:{X},asetpts=PTS-STARTPTS[a];'
              f'[b][a]acrossfade=d={X},loudnorm=I=-22:TP=-2:LRA=11[o]')
        rc = subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', str(src), '-filter_complex', fc, '-map', '[o]', '-ar', '44100', '-ac', '1', '-b:a', '64k', str(dst)]).returncode
    if rc or not dst.exists(): print('FFMPEG FAIL', fn); continue
    items.append({'id': sid, 'category': cat, 'title': label, 'file': f'assets/sounds/{sid}.mp3', 'license': lic, 'author': artist,
                  'source': ii.get('descriptionurl') or ii['url'], 'originalFile': fn, 'bytes': dst.stat().st_size, 'seconds': round(dur(str(dst)), 1),
                  'note': 'مقتطع حتى ٧٥ ثانية، موحَّد الشدة، وذيله مدمج بالبداية لتكرار سلس'})
    print('ok', sid, lic, dst.stat().st_size // 1024, 'KB', flush=True)
(out / 'sounds.json').write_text(json.dumps({'schema': 1, 'items': items}, ensure_ascii=False, indent=1), encoding='utf-8')
print(len(items), 'sounds', sum(i['bytes'] for i in items) // 1024, 'KB')
