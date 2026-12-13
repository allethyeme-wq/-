#!/usr/bin/env python3
"""Builds docs/NAMES_99_FINAL_REVIEW.md and tools/names/uthaymeen_99.json from uthaymeen_99.txt
+ names_quran.txt (verified verse refs) + extra refs below. Quran refs are re-verified against Tanzil text."""
import json, re, pathlib
root = pathlib.Path(__file__).resolve().parents[2]
def n(s):
    s = re.sub('[ً-ٟؐ-ؚۖ-ٰۭـ]', '', s)
    s = re.sub('[ٱآأإ]', 'ا', s).replace('ى', 'ي').replace('ة', 'ه').replace('ؤ', 'ء').replace('ئ', 'ء')
    return s.replace('ا', '')
V = {}
for l in (root / 'packages/quran/assets/data/quran-uthmani.txt').read_text(encoding='utf-8').splitlines():
    m = re.match(r'^(\d+)\|(\d+)\|(.*)$', l)
    if m: V[(int(m[1]), int(m[2]))] = m[3]
qref = {}
for l in (root / 'tools/names/names_quran.txt').read_text(encoding='utf-8').splitlines():
    if l.strip():
        p = l.split('|'); qref[n(p[0])] = (int(p[1]), int(p[2]), p[3] if len(p) > 3 else None)
# extra Quran refs: name -> (sura, aya, word-form-as-it-occurs, note)
EXTRA = {
 'الإله': (2, 163, 'إلٰه', 'ورد منكّراً/مضافاً («وإلهكم إله واحد»، «إله الناس» ١١٤:٣)؛ تدخل الأداة في الاسم «الله» — مراجعة شرعية'),
 'الحافظ': (12, 64, 'حافظا', 'ورد تمييزاً («خير حافظاً») لا معرّفاً — صيغة مختلف فيها'),
 'الحفي': (19, 47, 'حفيا', 'تحفّظ الشيخ: تردد في إدراجه (ذكر من عدّه: ابن العربي والقرطبي وابن حجر وغيرهم)'),
 'المبين': (24, 25, 'المبين', ''),
 'العالم': (59, 22, 'عالم', 'ورد مضافاً («عالم الغيب والشهادة»)'),
 'القادر': (6, 65, 'القادر', ''),
 'المليك': (54, 55, 'مليك', 'ورد منكّراً («عند مليك مقتدر»)'),
 'الوارث': (21, 89, 'الوارثين', 'ورد في «خير الوارثين» وفي «نحن الوارثون/الوارثين» (١٥:٢٣، ٢٨:٥٨)'),
}
# Sunnah evidence (numbers = numbering of the open corpus used for matching; grades as given there)
SUN = {
 'الجميل': ('مسلم ٢٦٥ (ترقيم المدونة)', 'صحيح مسلم', ''),
 'الجواد': ('الترمذي ٢٧٩٩', 'ضعيف (شاكر، الألباني، الزبير علي زئي)', 'لا دليل صحيح في المدونة — **حالة: قيد المراجعة**'),
 'الحكم': ('أبو داود ٤٩٥٥، النسائي ٥٣٨٧', 'الألباني: صحيح', ''),
 'الحيي': ('الترمذي ٣٥٥٦، ابن ماجه ٣٨٦٥', 'الألباني: صحيح؛ الزبير: حسن', 'الصيغة «الحيي» (وليس «الحي» المكرر في النقل)'),
 'الرب': ('(القرآن) ١:٢ «رب العالمين»', 'قرآن', 'ورد مضافاً؛ ذكره الشيخ في قسم السنة غير مضاف — يلزم تثبيت دليل الإطلاق من الكتاب'),
 'الرفيق': ('مسلم، أبو داود ٤٨٠٧، ابن ماجه ٣٦٨٨', 'صحيح', ''),
 'السبوح': ('مسلم ١٠٩١ (٤٨٧)، أبو داود ٨٧٢', 'صحيح مسلم', ''),
 'السيد': ('أبو داود ٤٨٠٦', 'الألباني: صحيح', ''),
 'الشافي': ('البخاري ٥٧٤٢', 'صحيح البخاري', ''),
 'الطيب': ('مسلم ٢٣٤٦', 'صحيح مسلم', ''),
 'القابض': ('أبو داود ٣٤٥١، الترمذي ١٣١٤، ابن ماجه ٢٢٠٠', 'الألباني: صحيح', ''),
 'الباسط': ('أبو داود ٣٤٥١، الترمذي ١٣١٤، ابن ماجه ٢٢٠٠', 'الألباني: صحيح', ''),
 'المقدم': ('البخاري ٦٣١٧، أبو داود ١٥٠٩', 'صحيح', ''),
 'المؤخر': ('البخاري ٦٣١٧، أبو داود ١٥٠٩', 'صحيح', ''),
 'المحسن': ('لم يوجد في الكتب الستة/المدونة', '—', 'تحفّظ الشيخ: لم يجد رواة رواية الطبراني؛ ذكره القرطبي وابن القيم — **حالة: قيد المراجعة، لا يُعرض**'),
 'المعطي': ('البخاري ٣١١٦', 'صحيح البخاري', ''),
 'المنان': ('أبو داود ١٤٩٥، الترمذي ٣٥٤٤، النسائي ١٣٠٠', 'الألباني: صحيح', ''),
 'الوتر': ('مسلم ٦٨٠٩، أبو داود ١٤١٦، الترمذي ٤٥٣', 'الألباني: صحيح؛ الزبير: ضعيف في بعضها', 'مختلف في درجة بعض الطرق'),
}
rows, out, bad = [], [], []
for l in (root / 'tools/names/uthaymeen_99.txt').read_text(encoding='utf-8').splitlines():
    if not l.strip(): continue
    name, g = l.split('|'); k = n(name); item = {'name': name, 'group': g, 'status': 'موثّق', 'note': ''}
    if g == 'q':
        s, a, form, note = None, None, None, ''
        if name in EXTRA: s, a, form, note = EXTRA[name]
        elif k in qref: s, a, form = qref[k]; note = ''
        if s is None: bad.append(name); continue
        want = n(form or name); raw = form or name
        bare = want[1:] if re.match('^[اٱأإ]ل', raw) else want
        ok = any(bare in t and len(t) <= len(bare) + 4 for t in (n(w) for w in V[(s, a)].split()))
        if not ok: bad.append(f'{name} {s}:{a}')
        item.update(sura=s, aya=a, evidence=f'{s}:{a} (Tanzil)', note=note)
        if name in EXTRA: item['status'] = 'مختلف فيه / يحتاج مراجعة شرعية' if name != 'المبين' and name != 'القادر' else 'موثّق'
        if name == 'الحفي': item['status'] = 'مع تحفظ الشيخ'
    else:
        ev, grade, note = SUN[name]; item.update(evidence=ev, grade=grade, note=note)
        item['status'] = 'قيد المراجعة' if name in ('الجواد', 'المحسن') else ('يحتاج تثبيت' if name in ('الرب', 'الوتر') else 'موثّق')
    out.append(item)
if bad: raise SystemExit('UNVERIFIED: ' + ', '.join(bad))
(root / 'tools/names/uthaymeen_99.json').write_text(json.dumps({'schema': 1, 'source': 'القواعد المثلى — العثيمين، ملحق سرد تسعة وتسعين اسماً (اجتهاد الشيخ لا حصر قطعي)', 'names': out}, ensure_ascii=False, indent=1), encoding='utf-8')
md = ['# القائمة النهائية المقترحة — ٩٩ اسماً (قائمة العثيمين) — للمراجعة قبل النشر', '',
 '**تنبيه:** هذه قائمة اجتهادية جمعها الشيخ ابن عثيمين رحمه الله (٨١ من القرآن و١٨ من السنة) وليست حصراً قطعياً لأسماء الله ولا القائمة النبوية المعيّنة. الشيخ نفسه قرر أن الأسماء غير محصورة بعدد.', '',
 'حالات التوثيق: **موثّق** = دليل مطابق (آية في Tanzil أو حديث بدرجة)، **مع تحفظ الشيخ**، **مختلف فيه/يحتاج مراجعة**، **قيد المراجعة** = لا يُعرض حتى يُحسم.', '',
 '| # | الاسم | المصدر | الدليل | الدرجة | الحالة | ملاحظة |', '|---|---|---|---|---|---|---|']
for i, it in enumerate(out, 1):
    md.append(f"| {i} | {it['name']} | {'القرآن' if it['group']=='q' else 'السنة'} | {it['evidence']} | {it.get('grade','')} | {it['status']} | {it['note']} |")
from collections import Counter
c = Counter(i['status'] for i in out); md += ['', '## الإحصاء', *[f'- {k}: {v}' for k, v in c.items()]]
(root / 'docs/NAMES_99_FINAL_REVIEW.md').write_text('\n'.join(md) + '\n', encoding='utf-8')
print(len(out), dict(c))
