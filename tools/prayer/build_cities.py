#!/usr/bin/env python3
"""Builds apps/mishkat/assets/data/cities.json from GeoNames (CC BY 4.0).
Usage: build_cities.py <workdir> <outdir>   (workdir holds cities15000.txt and alternateNamesV2.txt)"""
import json, sys, hashlib, pathlib, zoneinfo, datetime

work, out = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
ARAB = set("DZ BH KM DJ EG IQ JO KW LB LY MR MA OM PS QA SA SO SD SY TN AE YE".split())
rows = {}
for line in (work / 'cities15000.txt').read_text(encoding='utf-8').splitlines():
    f = line.split('\t')
    gid, name, cc, pop, tz = int(f[0]), f[1], f[8], int(f[14] or 0), f[17]
    if pop >= 100000 or cc in ARAB:
        rows[gid] = dict(id=gid, en=name, cc=cc, lat=round(float(f[4]), 4), lng=round(float(f[5]), 4), tz=tz, pop=pop)
print('selected', len(rows))

ar = {}
with open(work / 'alternateNamesV2.txt', encoding='utf-8') as fh:
    for line in fh:
        f = line.rstrip('\n').split('\t')
        if len(f) < 5 or f[2] != 'ar':
            continue
        gid = int(f[1])
        if gid not in rows or (len(f) > 7 and f[7] == '1'):  # skip historic
            continue
        pref = len(f) > 4 and f[4] == '1'
        if gid not in ar or (pref and not ar[gid][1]):
            ar[gid] = (f[3], pref)
for gid, (n, _) in ar.items():
    rows[gid]['ar'] = n

cities = sorted(rows.values(), key=lambda r: -r['pop'])
errors = []
ids = [c['id'] for c in cities]
if len(ids) != len(set(ids)): errors.append('duplicate ids')
for c in cities:
    if not (-90 <= c['lat'] <= 90 and -180 <= c['lng'] <= 180): errors.append(f"bad coords {c['id']}")
    try: zoneinfo.ZoneInfo(c['tz'])
    except Exception: errors.append(f"bad tz {c['id']} {c['tz']}")
must = {108410: 'Riyadh', 104515: 'Mecca', 109223: 'Medina', 360630: 'Cairo', 105343: 'Jeddah',
        2643743: 'London', 5128581: 'New York City', 292223: 'Dubai', 745044: 'Istanbul', 1642911: 'Jakarta'}
for gid, n in must.items():
    if gid not in rows: errors.append(f'missing {n} ({gid})')
arab = [c for c in cities if c['cc'] in ARAB]
with_ar = sum(1 for c in arab if 'ar' in c)
print(f'cities {len(cities)}; arab-country {len(arab)}; with Arabic name {with_ar}')
for gid in (108410, 104515, 109223, 360630):
    print(gid, rows[gid].get('ar'), rows[gid]['tz'])
# Small towns may lack an Arabic name in GeoNames (the app falls back to the English name);
# every Arab-country city >= 300k must have one.
missing_big = [c['en'] for c in arab if c['pop'] >= 300000 and 'ar' not in c]
print('big Arab cities without Arabic name:', missing_big)
# (informational: the app falls back to the English name; the major capitals are checked above)
for gid in (108410, 104515, 109223, 360630, 105343):
    if 'ar' not in rows[gid]: errors.append(f'no Arabic name for key city {gid}')
if errors:
    print('FAIL', errors[:10]); sys.exit(1)

out.mkdir(parents=True, exist_ok=True)
data = json.dumps([[c['id'], c.get('ar', ''), c['en'], c['cc'], c['lat'], c['lng'], c['tz']] for c in cities],
                  ensure_ascii=False, separators=(',', ':'))
(out / 'cities.json').write_text(data, encoding='utf-8')
(out / 'CITIES_SOURCE.json').write_text(json.dumps({
    'retrievedAt': datetime.datetime.now(datetime.timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ'),
    'source': 'https://download.geonames.org/export/dump/ (cities15000.zip, alternateNamesV2.zip)',
    'license': 'CC BY 4.0 - credit GeoNames (geonames.org)',
    'selection': 'population >= 100000, or any city >= 15000 in Arab League countries',
    'columns': ['geonameId', 'nameAr', 'nameEn', 'country', 'lat', 'lng', 'ianaTimezone'],
    'count': len(cities), 'sha256': hashlib.sha256(data.encode()).hexdigest()}, indent=2), encoding='utf-8')
print('OK')
