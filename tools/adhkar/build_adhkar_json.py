#!/usr/bin/env python3
"""Build apps/mishkat/assets/data/adhkar.json (morning/evening chapter) from Seen-Arabic (MIT) + checks.
Args: <seen_repo> <hadith_editions_dir> <quran_txt> <out_json>
status per item:
  verified  : the text is EXACTLY consecutive Tanzil ayat (text replaced by Tanzil's own text; no hand typing)
  auto      : skeleton matched a hadith in the open corpus (>=60%), has count+source, tashkeel>=80%  -> needs human tashkeel review
  pending   : anything else (hidden in the app, kept in the file)
Hadith corpus text is never copied; only edition/number/grades are recorded as takhrij references."""
import json, re, sys, glob, pathlib, unicodedata, collections
seen, eds, qtxt, out = map(pathlib.Path, sys.argv[1:5])
sys.path.insert(0, str(pathlib.Path(__file__).parent))
DIAC = re.compile('[ً-ٰٟۖ-ۭـ]')
def skel_words(s):
    s = unicodedata.normalize('NFKC', s); s = DIAC.sub('', s)
    s = re.sub('[إأآٱ]', 'ا', s); s = s.replace('ى', 'ي').replace('ة', 'ه').replace('ؤ', 'و').replace('ئ', 'ي').replace('ء', '')
    return re.sub(r'[^ء-ي ]', ' ', s).split()
def grams(w, n=4): return [' '.join(w[i:i+n]) for i in range(max(1, len(w)-n+1))]
def tr(s):
    l = len(re.findall('[ء-ي]', s)); m = len(re.findall('[ً-ْ]', s)); return m/l if l else 0
BASMALA = skel_words('بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ')
TAAWWUDH = skel_words('أَعُوذُ بِاللَّهِ مِنَ الشَّيطَانِ الرَّجِيمِ')
quran = []  # (sura, aya, raw, skeleton words)
for l in qtxt.read_text(encoding='utf-8').splitlines():
    m = re.match(r'^(\d+)\|(\d+)\|(.*)$', l)
    if m:
        sura, aya, raw = int(m[1]), int(m[2]), m[3]
        w = skel_words(raw)
        # Tanzil's file prefixes the basmala to ayah 1 of every sura except 1 and 9; it is not part of the ayah itself.
        if aya == 1 and sura not in (1, 9) and w[:4] == BASMALA:
            w = w[4:]; raw = ' '.join(raw.split()[4:])
        quran.append((sura, aya, raw, w))
H = []; idx = collections.defaultdict(set)
for f in sorted(glob.glob(str(eds / 'ara-*.json'))):
    name = pathlib.Path(f).stem
    if name.endswith('1'): continue
    try: d = json.load(open(f, encoding='utf-8'))
    except Exception: continue
    for h in d.get('hadiths', []):
        w = skel_words(h.get('text', ''))
        if len(w) < 4: continue
        k = len(H); H.append((name, h.get('hadithnumber'), h.get('grades') or []))
        for g in set(grams(w)): idx[g].add(k)
data = None
for p in seen.rglob('*.json'):
    try: d = json.loads(p.read_text(encoding='utf-8'))
    except Exception: continue
    if isinstance(d, list) and d and isinstance(d[0], dict) and 'content' in d[0]: data = d; break
print('seen keys:', sorted(data[0].keys()), 'items:', len(data))
def quran_range(words):
    """Return (list of ayat) if `words` equals consecutive ayat (optionally preceded by the basmala/ta'awwudh)."""
    n = len(words)
    for i, (s, a, raw, w) in enumerate(quran):
        if not w or words[:len(w)] != w: continue
        got = [i]; tot = len(w)
        while tot < n and i + len(got) < len(quran) and quran[i+len(got)][0] == s:
            nw = quran[i+len(got)][3]
            if words[tot:tot+len(nw)] != nw: break
            got.append(i+len(got)); tot += len(nw)
        if tot == n: return got
    return None
items = []; cnt = collections.Counter()
for i, it in enumerate(data):
    c = (it.get('content') or '').strip()
    # Quranic span: text inside the ornate brackets when present; otherwise the whole text minus a leading ta'awwudh.
    inner = re.search('﴿(.*?)﴾', c, re.S)
    w = skel_words(inner.group(1)) if inner else skel_words(c)
    lead_taawwudh = w[:len(TAAWWUDH)] == TAAWWUDH
    if lead_taawwudh: w = w[len(TAAWWUDH):]
    wq = w
    w = skel_words(c)
    count = it.get('count') or 1; src = (it.get('source') or '').strip()
    base = {'id': f"me-{int(it.get('order', i)):03d}" if str(it.get('order', i)).isdigit() else f'me-{i:03d}', 'count': int(count) if str(count).isdigit() else 1, 'source': src}
    # strip a leading ta'awwudh/basmala-free check on the Quran-only items
    rng = quran_range(wq)
    if rng:
        refs = [quran[k] for k in rng]
        base.update(text=' '.join(r[2] for r in refs), status='verified',
                    takhrij=f"القرآن الكريم، سورة {refs[0][0]} الآيات {refs[0][1]}–{refs[-1][1]} (نص Tanzil كما هو)", grade='قرآن', quranRef=f'{refs[0][0]}:{refs[0][1]}-{refs[-1][1]}',
                    **({'preface': 'يُستعاذ بالله من الشيطان الرجيم قبل القراءة'} if lead_taawwudh else {}))
        cnt['verified'] += 1; items.append(base); continue
    gs = grams(w); cover = collections.Counter()
    for g in gs:
        for k in idx.get(g, ()): cover[k] += 1
    best = cover.most_common(1); hs = 0; ref = ''; grade = ''
    if best:
        k, n = best[0]; hs = n/len(gs); e, num, grades = H[k]
        ref = f'{e} #{num}'; grade = '، '.join(f"{x.get('name')}: {x.get('grade')}" for x in grades)
    t = tr(c)
    ok = hs >= 0.6 and t >= 0.8 and src and count
    base.update(text=c, status='auto' if ok else 'pending', takhrij=ref, grade=grade, matchScore=round(hs, 2), tashkeel=round(t, 2))
    cnt[base['status']] += 1; items.append(base)
chap = {'id': 'morning-evening', 'title': 'أذكار الصباح والمساء', 'source': 'Seen-Arabic/Morning-And-Evening-Adhkar-DB (MIT) + Tanzil؛ مطابقة آلية مع مجموعة أحاديث مفتوحة', 'items': items}
for it in items: it['verified'] = it['status'] == 'verified'
out.write_text(json.dumps({'schema': 2, 'note': 'status: verified=مطابق لنص تنزيل حرفياً؛ auto=مطابقة آلية بانتظار تدقيق التشكيل؛ pending=مخفي.', 'chapters': [chap]}, ensure_ascii=False, indent=1), encoding='utf-8')
print(dict(cnt))
