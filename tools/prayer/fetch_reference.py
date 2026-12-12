#!/usr/bin/env python3
"""Fetches independent reference prayer times (AlAdhan API) for verification fixtures.
Verification data only - never shipped in the app. No retries after a refusal."""
import json, sys, time, urllib.request, urllib.parse, datetime, pathlib

out = pathlib.Path(sys.argv[1])
# (name, lat, lng, tz, [(aladhan method, school)], dates)  - avoids Ramadan (Umm al-Qura +30 min rule)
SUMMER_OK = ['2026-06-21', '2026-09-23', '2026-12-12', '2026-12-21']
HIGH = ['2026-09-23', '2026-12-12']
CITIES = [
    ('Riyadh', 24.7136, 46.6753, 'Asia/Riyadh', [(4, 0), (3, 0)], SUMMER_OK),
    ('Makkah', 21.3891, 39.8579, 'Asia/Riyadh', [(4, 0)], SUMMER_OK),
    ('Madinah', 24.4709, 39.6122, 'Asia/Riyadh', [(4, 0)], SUMMER_OK),
    ('Cairo', 30.0444, 31.2357, 'Africa/Cairo', [(5, 0)], SUMMER_OK),
    ('Karachi', 24.8607, 67.0011, 'Asia/Karachi', [(1, 0), (1, 1)], SUMMER_OK),
    ('Dubai', 25.2048, 55.2708, 'Asia/Dubai', [(3, 0)], SUMMER_OK),
    ('Jakarta', -6.2088, 106.8456, 'Asia/Jakarta', [(3, 0)], SUMMER_OK),
    ('Casablanca', 33.5731, -7.5898, 'Africa/Casablanca', [(3, 0)], SUMMER_OK),
    ('Sydney', -33.8688, 151.2093, 'Australia/Sydney', [(3, 0)], SUMMER_OK),
    ('NewYork', 40.7128, -74.0060, 'America/New_York', [(2, 0)], SUMMER_OK),
    ('Toronto', 43.6532, -79.3832, 'America/Toronto', [(2, 0)], HIGH),
    ('London', 51.5074, -0.1278, 'Europe/London', [(3, 0)], HIGH),
    ('Istanbul', 41.0082, 28.9784, 'Europe/Istanbul', [(3, 0)], SUMMER_OK),
]
res = []
for name, lat, lng, tz, methods, dates in CITIES:
    for d in dates:
        dd = datetime.date.fromisoformat(d)
        for method, school in methods:
            q = urllib.parse.urlencode(dict(latitude=lat, longitude=lng, method=method, school=school, timezonestring=tz))
            url = f"https://api.aladhan.com/v1/timings/{dd.strftime('%d-%m-%Y')}?{q}"
            with urllib.request.urlopen(url, timeout=30) as r:   # fail loudly on any refusal
                j = json.load(r)
            t = j['data']['timings']
            res.append(dict(city=name, lat=lat, lng=lng, tz=tz, date=d, aladhanMethod=method, school=school,
                            timings={k: t[k].split(' ')[0] for k in ('Fajr', 'Sunrise', 'Dhuhr', 'Asr', 'Maghrib', 'Isha')}))
            time.sleep(0.4)
out.parent.mkdir(parents=True, exist_ok=True)
out.write_text(json.dumps(dict(
    source='https://aladhan.com/prayer-times-api (AlAdhan / Islamic Network) - independent reference for verification only',
    retrievedAt=datetime.datetime.now(datetime.timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ'),
    entries=res), indent=1), encoding='utf-8')
print('entries', len(res))
