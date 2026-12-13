#!/usr/bin/env python3
"""Builds apps/mishkat/assets/data/names_99.json (the app's list) and docs/NAMES_99_FINAL_REVIEW.md.
Base: Ibn Uthaymeen's 99 (uthaymeen_99.txt, transcribed). Two names without a sound proof in the checked corpus
(الجواد: Tirmidhi 2799 daif; المحسن: no authentic narration found) are replaced by names with explicit Quranic proof
(ذو الجلال والإكرام 55:27, مالك الملك 3:26). Quran refs verified against Tanzil text; Sunnah refs = numbering of the
open corpus (arabicnumber) + graders' grades. Meanings: original short wording (meanings.tsv)."""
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
D, R = 'disputed', 'reserved'
EXTRA = {  # name: (sura, aya, form, state, note)
 'الإله': (2, 163, 'إلٰه', D, 'ورد لفظ «إله» منكّراً أو مضافاً («إله الناس»)، واختُلف في عدّه اسماً مستقلاً مع «الله».'),
 'الحافظ': (12, 64, 'حافظا', D, 'ورد تمييزاً («خير حافظاً») لا معرّفاً، واختُلف في عدّه اسماً.'),
 'الحفي': (19, 47, 'حفيا', R, 'تردّد الشيخ ابن عثيمين في إدراجه؛ وممن ذكره في الأسماء ابن العربي والقرطبي وابن حجر.'),
 'المبين': (24, 25, 'المبين', '', ''),
 'العالم': (59, 22, 'عالم', D, 'ورد مضافاً («عالم الغيب والشهادة»)، واختُلف في عدّه اسماً مستقلاً.'),
 'القادر': (6, 65, 'القادر', '', ''),
 'المليك': (54, 55, 'مليك', D, 'ورد منكّراً («عند مليك مقتدر»)، واختُلف في عدّه اسماً.'),
 'الوارث': (21, 89, 'الوارثين', D, 'ورد في «خير الوارثين» و«نحن الوارثون»، واختُلف في عدّه اسماً.'),
 'ذو الجلال والإكرام': (55, 27, 'ذو', D, 'ورد وصفاً للرب مضافاً. تركه الشيخ ابن عثيمين من قائمته وذكره غيره؛ أُدخل بدلاً من اسم لم يثبت دليله.'),
 'مالك الملك': (3, 26, 'مالك', D, 'ورد مضافاً. تركه الشيخ ابن عثيمين من قائمته وذكره غيره؛ أُدخل بدلاً من اسم لم يثبت دليله.'),
}
S = {  # name: (evidence, grade, state, note)
 'الجميل': ('مسلم ٩١', 'صحيح مسلم', '', ''),
 'الحكم': ('أبو داود ٤٩٥٥؛ النسائي ٥٣٨٧', 'صححه الألباني', '', ''),
 'الحيي': ('الترمذي ٣٥٥٦؛ ابن ماجه ٣٨٦٥', 'صححه الألباني؛ حسّنه الزبير علي زئي', '', 'الصيغة «الحيي» (من الحياء).'),
 'الرب': ('القرآن ١:٢ «رب العالمين»', 'قرآن', R, 'ذكره الشيخ في قسم السنة؛ وروده في القرآن مضافاً، وتثبيت دليل إطلاقه من السنة قيد المراجعة.'),
 'الرفيق': ('أبو داود ٤٨٠٧؛ ابن ماجه ٣٦٨٨', 'صحيح', '', ''),
 'السبوح': ('مسلم ٤٨٧؛ أبو داود ٨٧٢', 'صحيح مسلم', '', ''),
 'السيد': ('أبو داود ٤٨٠٦', 'صححه الألباني', '', ''),
 'الشافي': ('البخاري ٥٧٤٢', 'صحيح البخاري', '', ''),
 'الطيب': ('مسلم ١٠١٥', 'صحيح مسلم', '', ''),
 'القابض': ('أبو داود ٣٤٥١؛ الترمذي ١٣١٤؛ ابن ماجه ٢٢٠٠', 'صححه الألباني', '', ''),
 'الباسط': ('أبو داود ٣٤٥١؛ الترمذي ١٣١٤؛ ابن ماجه ٢٢٠٠', 'صححه الألباني', '', ''),
 'المقدم': ('البخاري ٦٣١٧؛ مسلم ٧٧١؛ أبو داود ١٥٠٩', 'صحيح', '', ''),
 'المؤخر': ('البخاري ٦٣١٧؛ مسلم ٧٧١؛ أبو داود ١٥٠٩', 'صحيح', '', ''),
 'المعطي': ('البخاري ٣١١٦', 'صحيح البخاري', '', ''),
 'المنان': ('أبو داود ١٤٩٥؛ الترمذي ٣٥٤٤؛ النسائي ١٣٠٠', 'صححه الألباني', '', ''),
 'الوتر': ('مسلم ٢٦٧٧؛ أبو داود ١٤١٦؛ الترمذي ٤٥٣؛ ابن ماجه ١١٦٩', 'صحيح مسلم؛ صححه الألباني؛ ضعّف الزبير علي زئي بعض طرقه', '', 'الحديث: «إن الله وتر يحب الوتر».'),
}
REPL = {'الجواد': 'ذو الجلال والإكرام', 'المحسن': 'مالك الملك'}
M = dict(l.split('\t') for l in (root / 'tools/names/meanings.tsv').read_text(encoding='utf-8').splitlines() if l.strip())
out, bad = [], []
for l in (root / 'tools/names/uthaymeen_99.txt').read_text(encoding='utf-8').splitlines():
    if not l.strip(): continue
    name, g = l.split('|'); listed = name
    name = REPL.get(name, name); it = {'name': name, 'listedByShaykh': listed == name, 'state': '', 'note': ''}
    if name in S:
        ev, gr, st, nt = S[name]; it.update(group='sunnah' if name != 'الرب' else 'sunnah', evidence=ev, grade=gr, state=st, note=nt)
    else:
        if name in EXTRA: s, a, form, st, nt = EXTRA[name]
        else:
            if n(name) not in qref: bad.append(name); continue
            s, a, form = qref[n(name)]; st, nt = '', ''
        raw = form or name; want = n(raw)
        bare = want[1:] if re.match('^[اٱأإ]ل', raw) else want
        if not any(bare in t and len(t) <= len(bare) + 4 for t in (n(w) for w in V[(s, a)].split())): bad.append(f'{name} {s}:{a}')
        it.update(group='quran', sura=s, aya=a, evidence=f'{s}:{a}', state=st, note=nt)
    if name not in M: bad.append('no meaning: ' + name)
    it['meaning'] = M.get(name, '')
    if not it['listedByShaykh']: it['replacedFor'] = listed
    out.append(it)
if bad or len(out) != 99 or len({i['name'] for i in out}) != 99: raise SystemExit(f'ERRORS: {bad} count={len(out)}')
data = {'schema': 1, 'count': 99,
 'basis': 'اجتهاد في جمع ٩٩ اسماً اعتماداً على قائمة الشيخ ابن عثيمين في «القواعد المثلى»، وليست حصراً لأسماء الله ولا القائمة النبوية المعيّنة',
 'names': out}
(root / 'apps/mishkat/assets/data/names_99.json').write_text(json.dumps(data, ensure_ascii=False, indent=0), encoding='utf-8')
lab = {'': 'ثابت الدليل', D: 'مختلف في عدّه', R: 'مع تحفظ/قيد المراجعة'}
md = ['# أسماء الله الحسنى — قائمة التطبيق (٩٩) وتوثيقها', '', data['basis'] + '.', '',
 'أُدخل «ذو الجلال والإكرام» و«مالك الملك» بدل «الجواد» (حديثه الوحيد ضعيف) و«المحسن» (لا رواية ثابتة وجدتها). تفاصيل الاستبدال في الملاحظات.', '',
 '| # | الاسم | الدليل | الدرجة | الحالة | ملاحظة | المعنى |', '|---|---|---|---|---|---|---|']
for i, it in enumerate(out, 1):
    md.append(f"| {i} | {it['name']} | {it['evidence']}{' (Tanzil)' if it['group']=='quran' else ''} | {it.get('grade','')} | {lab[it['state']]} | {it['note']}{' — بدل «'+it['replacedFor']+'»' if 'replacedFor' in it else ''} | {it['meaning']} |")
(root / 'docs/NAMES_99_FINAL_REVIEW.md').write_text('\n'.join(md) + '\n', encoding='utf-8')
from collections import Counter; print(len(out), Counter(i['state'] for i in out))
