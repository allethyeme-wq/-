#!/usr/bin/env python3
"""Probe candidate Hisn al-Muslim datasets: repo tree, licence file, structure and coverage stats (no religious text is printed)."""
import json, re, time, urllib.error, urllib.request
UA = 'MishkatApp-content-research/1.0 (https://github.com/allethyeme-wq/-; contact via repo issues)'
def get(u, raw=False):
    for w in (1, 5, 20):
        try:
            b = urllib.request.urlopen(urllib.request.Request(u, headers={'User-Agent': UA}), timeout=60).read()
            return b if raw else json.loads(b)
        except urllib.error.HTTPError as e:
            if e.code in (404, 403): return None
            time.sleep(w)
    return None
out = ['# فحص مصادر حصن المسلم المرشحة', '']
DIAC = re.compile('[ً-ْٰ]')
def stats(texts):
    n = len(texts); ws = [w for t in texts for w in t.split() if re.search('[ء-ي]', w)]
    d = sum(1 for w in ws if DIAC.search(w))
    return f'{n} نصاً، {len(ws)} كلمة، مشكّل {100 * d // max(1, len(ws))}٪'
for repo in ['rn0x/hisn_almuslim_json', 'khalid-hussain/hisnulMuslimDB', 'alihmada/Islamic-APIs']:
    t = get(f'https://api.github.com/repos/{repo}/git/trees/HEAD?recursive=1')
    out.append(f'## {repo}')
    if not t: out.append('- لا يمكن الوصول إلى الشجرة'); continue
    files = [x for x in t['tree'] if x['type'] == 'blob']
    out.append(f'- ملفات: {len(files)}')
    for x in files[:25]: out.append(f"  - {x['path']} ({x.get('size', 0)} bytes)")
    lic = get(f'https://api.github.com/repos/{repo}/license')
    out.append(f"- الترخيص حسب GitHub: {lic['license']['spdx_id'] if lic else 'لا يوجد ملف ترخيص'}")
    for x in files:
        if x['path'].lower().endswith('.json') and 0 < x.get('size', 0) < 3_000_000 and 'package' not in x['path']:
            b = get(f'https://raw.githubusercontent.com/{repo}/HEAD/{x["path"]}', raw=True)
            if not b: continue
            try: j = json.loads(b)
            except Exception: continue
            def walk(o, acc):
                if isinstance(o, str): acc.append(o)
                elif isinstance(o, dict): [walk(v, acc) for v in o.values()]
                elif isinstance(o, list): [walk(v, acc) for v in o]
            acc = []; walk(j, acc)
            top = list(j.keys())[:8] if isinstance(j, dict) else f'list[{len(j)}]'
            out.append(f"- {x['path']}: بنية: {top}؛ {stats(acc)}")
            break
out.append('## HuggingFace M-AI-C/hisnulmuslim')
rows = []
for off in range(0, 300, 100):
    d = get(f'https://datasets-server.huggingface.co/rows?dataset=M-AI-C%2Fhisnulmuslim&config=default&split=train&offset={off}&length=100')
    if not d: break
    rows += [r['row'] for r in d['rows']]
out.append(f'- صفوف: {len(rows)}؛ حقول: {list(rows[0].keys()) if rows else None}')
if rows: out.append(f"- {stats([r.get('arabic', '') for r in rows])}؛ أبواب مميزة: {len({r.get('title') for r in rows})}")
open('docs/ADHKAR_SOURCES_PROBE.md', 'w', encoding='utf-8').write('\n'.join(out))
print('\n'.join(out))
