#!/usr/bin/env python3
"""Writes the human-review packet for the adhkar: docs/adhkar_review/REVIEW_SHEET.md and reviews_template.csv.
The reviewer fills reviews.csv (id, verdict, reviewer, date, note, corrected_text) and tools/adhkar/apply_review.py promotes approved items."""
import json, csv, pathlib
root = pathlib.Path(__file__).resolve().parents[2]
d = json.loads((root / 'apps/mishkat/assets/data/adhkar.json').read_text(encoding='utf-8'))
out = root / 'docs/adhkar_review'; out.mkdir(parents=True, exist_ok=True)
rows = []; md = ['# ورقة مراجعة الأذكار', '',
 'لكل ذكر: قارن النص والتشكيل بطبعة مطبوعة موثوقة (حصن المسلم/الأصل الحديثي)، وتأكد من العدد والتخريج والدرجة، ثم اكتب الحكم في `reviews.csv`.',
 'الأحكام: `approved` (مطابق)، `corrected` (مع النص الصحيح في عمود corrected_text)، `rejected` (يُحذف/يبقى مخفياً).', '']
for ch in d['chapters']:
    md += [f"## {ch['title']}", '']
    for it in ch['items']:
        rows.append([it['id'], it.get('status'), it['count'], it['source'], it.get('takhrij', ''), it.get('grade', '')])
        md += [f"### {it['id']} — الحالة الآلية: `{it.get('status')}` — العدد: {it['count']}", '', it['text'], '',
               f"- المصدر المنقول: {it['source']}", f"- التخريج الآلي: {it.get('takhrij','')}", f"- الدرجات المنقولة: {it.get('grade','')}",
               f"- نسبة المطابقة: {it.get('matchScore','—')} · التشكيل: {it.get('tashkeel','—')}", '']
(out / 'REVIEW_SHEET.md').write_text('\n'.join(md), encoding='utf-8')
with open(out / 'reviews_template.csv', 'w', newline='', encoding='utf-8-sig') as f:
    w = csv.writer(f); w.writerow(['id', 'verdict', 'reviewer', 'date', 'note', 'corrected_text'])
    for r in rows: w.writerow([r[0], '', '', '', '', ''])
print('items:', len(rows))
