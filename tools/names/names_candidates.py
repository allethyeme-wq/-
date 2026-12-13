#!/usr/bin/env python3
"""Evidence candidates for the Ibn Uthaymeen 99-name list (al-Qawa'id al-Muthla appendix).
Usage: names_candidates.py <epub> <quran_txt> <hadith_editions_dir>  -> markdown on stdout.
1) checks every name of tools/names/uthaymeen_99.txt appears in the book's list text (epub);
2) Quran names: candidate verses where the word occurs (Tanzil) — a scholar must confirm context;
3) Sunnah names: candidate hadiths (six books) containing the word with 'الله' + grades from the open corpus.
Nothing here is app content; it is review material."""
import re, sys, json, glob, zipfile, pathlib, html
epub, qtxt, eds = sys.argv[1:4]
root = pathlib.Path(__file__).resolve().parent
def n(s):
    s = re.sub('[ً-ٟؐ-ؚۖ-ٰۭـ]', '', s)
    s = re.sub('[ٱآأإ]', 'ا', s).replace('ى', 'ي').replace('ة', 'ه').replace('ؤ', 'ء').replace('ئ', 'ء')
    return s.replace('ا', '')
names = [l.strip().split('|') for l in (root / 'uthaymeen_99.txt').read_text(encoding='utf-8').splitlines() if l.strip()]
# 1) book text
z = zipfile.ZipFile(epub) if epub != '-' else None; txt = ''
for f in (z.namelist() if z else []):
    if f.endswith(('.html', '.xhtml', '.htm')):
        t = re.sub(r'<[^>]+>', ' ', z.read(f).decode('utf-8', 'ignore')); t = html.unescape(t)
        if 'سرد تسعة وتسعين' in t: txt += t
i = txt.find('سرد تسعة وتسعين'); seg = n(txt[i:i + 12000]) if i >= 0 else ''
print('## ١) مطابقة القائمة مع نص الكتاب (epub المكتبة الشاملة)\n')
print('مقطع القائمة موجود في الكتاب:', 'نعم' if seg else 'لا — لم يُحمَّل نص الكتاب (الموقع يرفض التحميل الآلي 403 ولم نلتفّ عليه)؛ القائمة منقولة من صفحات المكتبة الشاملة ٦٩٤٢/١١٧-١١٨ وتحتاج مطابقة بشرية مع الكتاب')
if seg:
    absent = [a for a, g in names if n(a) not in seg]
    print('أسماء من قائمتي المنقولة لم تظهر في مقطع الكتاب:', ('، '.join(absent) or 'لا شيء'))
    print('\nبداية المقطع كما في الكتاب (للتدقيق البصري):\n\n> ' + re.sub(r'\s+', ' ', txt[i:i + 700]))
# 2) Quran
V = []
for l in open(qtxt, encoding='utf-8'):
    m = re.match(r'^(\d+)\|(\d+)\|(.*)$', l)
    if m: V.append((int(m[1]), int(m[2]), [n(w) for w in m[3].split()]))
print('\n## ٢) أسماء القرآن: آيات مرشّحة (Tanzil) — السياق يحتاج تأكيداً شرعياً\n')
for a, g in names:
    if g != 'q': continue
    b = n(a); b = b[1:] if a.startswith(('ال', 'ٱل')) else b
    hits = [f'{s}:{ay}' for s, ay, ws in V if any(w in (b, 'ل' + b, 'ال' + b, 'ل' + n(a)) or w == n(a) or (w.startswith(('ل', 'و', 'لل')) and w.lstrip('ولل') == b) for w in ws)]
    print(f'- {a}: ' + ('، '.join(hits[:6]) + (f' (+{len(hits)-6})' if len(hits) > 6 else '') if hits else '**لا ورود نصي بهذه الصيغة**'))
# 3) Sunnah
H = []
for f in sorted(glob.glob(eds + '/ara-*.json')):
    nm = pathlib.Path(f).stem
    if nm.endswith('1') or nm.split('-')[1].split('.')[0] not in ('bukhari', 'muslim', 'abudawud', 'tirmidhi', 'nasai', 'ibnmajah'): continue
    for h in json.load(open(f, encoding='utf-8')).get('hadiths', []):
        H.append((nm, h.get('hadithnumber'), n(h.get('text', '')), h.get('grades') or []))
print('\n## ٣) أسماء السنة: أحاديث مرشّحة بعبارة الإثبات مع الدرجات (للمطابقة فقط، لا للتوزيع)\n')
PH = {'الجميل': ['ان الله جميل'], 'الجواد': ['جواد يحب الجود', 'ان الله جواد'], 'الحكم': ['ان الله هو الحكم'],
      'الحيي': ['ان ربكم حيي', 'ان الله حيي'], 'الرب': ['وانت الرب'], 'الرفيق': ['ان الله رفيق'], 'السبوح': ['سبوح قدوس'],
      'السيد': ['السيد الله'], 'الشافي': ['انت الشافي'], 'الطيب': ['ان الله طيب'], 'القابض': ['القابض الباسط', 'المسعر القابض'],
      'الباسط': ['القابض الباسط', 'الباسط الرازق'], 'المقدم': ['انت المقدم'], 'المؤخر': ['انت المؤخر'], 'المحسن': ['ان الله محسن', 'الله محسن يحب الاحسان', 'ان الله تعالي محسن'],
      'المعطي': ['والله المعطي', 'الله المعطي'], 'المنان': ['انت المنان', 'يا منان'], 'الوتر': ['ان الله وتر يحب الوتر', 'الله وتر يحب الوتر']}
H = []
for f in sorted(glob.glob(eds + '/ara-*.json')):
    nm = pathlib.Path(f).stem
    if nm.endswith('1') or nm.split('-')[1].split('.')[0] not in ('bukhari', 'muslim', 'abudawud', 'tirmidhi', 'nasai', 'ibnmajah', 'ahmad', 'malik'): continue
    for h in json.load(open(f, encoding='utf-8')).get('hadiths', []):
        H.append((nm, h.get('hadithnumber'), re.sub('[^ء-ي ]', ' ', re.sub('[\u064B-\u065F\u0670\u0640]', '', h.get('text', ''))).replace('أ', 'ا').replace('إ', 'ا').replace('آ', 'ا').replace('ى', 'ي'), h.get('grades') or []))
for a, g in names:
    if g != 's': continue
    c = [(nm, num, gr) for nm, num, t, gr in H if any(' '.join(ph.split()) in ' '.join(t.split()) for ph in PH.get(a, []))]
    print(f'- {a} ({len(c)}):')
    for nm, num, gr in [x for x in c if not x[0].endswith('.min')][:8]:
        print(f"  - {nm} #{num}: " + ('، '.join(f"{x.get('name')}: {x.get('grade')}" for x in gr) or 'لا درجة في البيانات'))
