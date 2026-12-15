#!/usr/bin/env python3
"""Compressed-size breakdown of an APK: per top-level group and the largest entries. Usage: apk_size_report.py app.apk"""
import sys, zipfile, collections

z = zipfile.ZipFile(sys.argv[1])
infos = z.infolist()
total = sum(i.compress_size for i in infos)
groups = collections.Counter()
for i in infos:
    n = i.filename
    if n.startswith('assets/flutter_assets/'):
        parts = n.split('/')
        key = '/'.join(parts[:4]) if len(parts) > 4 else 'assets/flutter_assets (root files)'
    elif n.startswith('lib/'):
        key = '/'.join(n.split('/')[:2]) + ' (native)'
    else:
        key = n.split('/')[0] if '/' in n else n
    groups[key] += i.compress_size
mb = lambda b: f'{b/1048576:7.2f} MB'
print(f'APK compressed entries total: {mb(total)}  (file on disk may add signing overhead)')
print('\n== by group ==')
for k, v in groups.most_common(30):
    print(f'{mb(v)}  {v*100/total:5.1f}%  {k}')
print('\n== largest 30 entries ==')
for i in sorted(infos, key=lambda i: -i.compress_size)[:30]:
    print(f'{mb(i.compress_size)}  (raw {i.file_size/1048576:6.2f} MB)  {i.filename}')
