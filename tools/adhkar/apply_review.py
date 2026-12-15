#!/usr/bin/env python3
"""Applies a filled review CSV to adhkar.json.  Usage: apply_review.py reviews.csv
approved  -> status 'verified' + reviewedBy/reviewedOn
corrected -> text replaced by corrected_text (must be non-empty), then as approved
rejected  -> status 'pending' (hidden)
Rows with an empty verdict are ignored. Every change is recorded in the item (never silent)."""
import csv, json, sys, pathlib
root = pathlib.Path(__file__).resolve().parents[2]
p = root / 'apps/mishkat/assets/data/adhkar.json'
d = json.loads(p.read_text(encoding='utf-8'))
items = {it['id']: it for ch in d['chapters'] for it in ch['items']}
n = {'approved': 0, 'corrected': 0, 'rejected': 0}
for r in csv.DictReader(open(sys.argv[1], encoding='utf-8-sig')):
    v = (r.get('verdict') or '').strip().lower()
    if not v: continue
    it = items.get(r['id'])
    if it is None: sys.exit(f"unknown id {r['id']}")
    if v not in n: sys.exit(f"bad verdict {v} for {r['id']}")
    if v != 'rejected' and not (r.get('reviewer') or '').strip(): sys.exit(f"reviewer name required for {r['id']}")
    if v == 'corrected':
        t = (r.get('corrected_text') or '').strip()
        if not t: sys.exit(f"corrected_text required for {r['id']}")
        it['textBeforeReview'] = it['text']; it['text'] = t
    if v == 'rejected': it['status'] = 'pending'; it['verified'] = False
    else:
        it['status'] = 'verified'; it['verified'] = True
        it['reviewedBy'] = r['reviewer'].strip(); it['reviewedOn'] = (r.get('date') or '').strip()
    if (r.get('note') or '').strip(): it['reviewNote'] = r['note'].strip()
    n[v] += 1
p.write_text(json.dumps(d, ensure_ascii=False, indent=1), encoding='utf-8')
print(n)
