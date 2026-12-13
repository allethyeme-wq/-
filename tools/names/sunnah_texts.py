#!/usr/bin/env python3
"""For each Sunnah name: print the matched hadith excerpt (around the phrase), collection, numbers
(hadithnumber + arabicnumber + book reference from the corpus) and grades. Review material only."""
import re, sys, json, glob, pathlib
eds = sys.argv[1]
D = re.compile('[ً-ٰٟـ]')
def sk(s): return re.sub(r'\s+', ' ', re.sub('[^ء-ي ]', ' ', D.sub('', s)).replace('أ', 'ا').replace('إ', 'ا').replace('آ', 'ا').replace('ى', 'ي')).strip()
PH = {'الجميل': ['ان الله جميل'], 'الجواد': ['جواد يحب الجود'], 'الحكم': ['ان الله هو الحكم'], 'الحيي': ['ان ربكم حيي'],
 'الرفيق': ['ان الله رفيق'], 'السبوح': ['سبوح قدوس'], 'السيد': ['السيد الله'], 'الشافي': ['انت الشافي'], 'الطيب': ['ان الله طيب'],
 'القابض/الباسط': ['القابض الباسط'], 'المقدم/المؤخر': ['انت المقدم'], 'المحسن': ['ان الله محسن'], 'المعطي': ['والله المعطي'],
 'المنان': ['يا منان', 'انت المنان'], 'الحنان': ['يا حنان يا منان'], 'الوتر': ['ان الله وتر يحب الوتر', 'الله وتر يحب الوتر']}
WANT = ('bukhari', 'muslim', 'abudawud', 'tirmidhi', 'nasai', 'ibnmajah')
corpus = []
for f in sorted(glob.glob(eds + '/ara-*.json')):
    nm = pathlib.Path(f).stem
    if nm.endswith('1') or nm.endswith('.min') or nm.split('-')[1] not in WANT: continue
    for h in json.load(open(f, encoding='utf-8')).get('hadiths', []):
        corpus.append((nm, h, sk(h.get('text', ''))))
for name, phs in PH.items():
    print(f'\n### {name}')
    n = 0
    for nm, h, t in corpus:
        for ph in phs:
            i = t.find(ph)
            if i >= 0 and n < 4:
                n += 1; ref = h.get('reference') or {}
                gr = '، '.join(f"{g.get('name')}: {g.get('grade')}" for g in (h.get('grades') or [])) or 'لا درجة في البيانات'
                raw = re.sub(r'\s+', ' ', h.get('text', ''))
                print(f"- {nm} | hadithnumber={h.get('hadithnumber')} arabic={h.get('arabicnumber')} كتاب/باب={ref.get('book')}/{ref.get('hadith')} | {gr}")
                print(f"  > {raw[:260]}")
                break
