# Shared helpers for the adhkar builders (exec'd by build_hisn_json.py).
import json, re, glob, pathlib, unicodedata, collections
DIAC = re.compile('[ً-ٰٟۖ-ۭـ]')
def skel_words(s):
    s = unicodedata.normalize('NFKC', s); s = DIAC.sub('', s)
    s = re.sub('[إأآٱ]', 'ا', s); s = s.replace('ى', 'ي').replace('ة', 'ه').replace('ؤ', 'و').replace('ئ', 'ي').replace('ء', '')
    return re.sub(r'[^ء-ي ]', ' ', s).split()
def qn(w):
    """Uthmani script drops many alifs/waws that the common imla'i spelling writes (السموات/السموٰت, الصلاة/الصلوٰة). For matching against
    Tanzil ONLY, compare words with alif, waw and ya removed (also مولانا/مولىٰنا); the text that is shown is always Tanzil's own."""
    return w.replace('ا', '').replace('و', '').replace('ي', '')
def qwords(s): return [x for x in (qn(w) for w in skel_words(s)) if x]
def grams(w, n=4): return [' '.join(w[i:i+n]) for i in range(max(1, len(w)-n+1))]
def tr(s):
    l = len(re.findall('[ء-ي]', s)); m = len(re.findall('[ً-ْ]', s)); return m/l if l else 0
BASMALA = skel_words('بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ')
TAAWWUDH = skel_words('أَعُوذُ بِاللَّهِ مِنَ الشَّيطَانِ الرَّجِيمِ')
def load_quran(qtxt):
    quran = []
    for l in pathlib.Path(qtxt).read_text(encoding='utf-8').splitlines():
        m = re.match(r'^(\d+)\|(\d+)\|(.*)$', l)
        if m:
            sura, aya, raw = int(m[1]), int(m[2]), m[3]
            w = skel_words(raw)
            if aya == 1 and sura not in (1, 9) and w[:4] == BASMALA:
                w = w[4:]; raw = ' '.join(raw.split()[4:])
            quran.append((sura, aya, raw, [x for x in (qn(t) for t in w) if x]))
    return quran
def load_hadith(eds):
    H = []; idx = collections.defaultdict(set)
    for f in sorted(glob.glob(str(pathlib.Path(eds) / 'ara-*.json'))):
        name = pathlib.Path(f).stem
        if name.endswith('1'): continue
        try: d = json.load(open(f, encoding='utf-8'))
        except Exception: continue
        for h in d.get('hadiths', []):
            w = skel_words(h.get('text', ''))
            if len(w) < 4: continue
            k = len(H); H.append((name, h.get('hadithnumber'), h.get('grades') or []))
            for g in set(grams(w)): idx[g].add(k)
    return H, idx
def make_quran_range(quran):
    def quran_range(words):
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
    return quran_range

def make_quran_find(quran_txt):
    """Find a Hisn span inside the Quran: contiguous words within one sura, possibly starting/ending mid-ayah.
    Returns dict(sura, a1, a2, text, partial) with text composed ONLY of Tanzil's own tokens, or None."""
    import collections as _c
    bysura = _c.OrderedDict()
    for l in pathlib.Path(quran_txt).read_text(encoding='utf-8').splitlines():
        m = re.match(r'^(\d+)\|(\d+)\|(.*)$', l)
        if not m: continue
        sura, aya, raw = int(m[1]), int(m[2]), m[3]
        toks = raw.split()
        if aya == 1 and sura not in (1, 9) and skel_words(raw)[:4] == BASMALA: toks = toks[4:]
        bysura.setdefault(sura, []).extend((qn(''.join(skel_words(t))), t, aya) for t in toks)
    index = {}
    for s, toks in bysura.items():
        words = [(i, t[0]) for i, t in enumerate(toks) if t[0]]
        bysura[s] = (toks, words)
        d = {}
        for k, (i, w) in enumerate(words): d.setdefault(w, []).append(k)
        index[s] = d
    def find(span_words):
        if not span_words: return None
        for s, (toks, words) in bysura.items():
            for k in index[s].get(span_words[0], ()):
                if k + len(span_words) > len(words): continue
                if all(words[k + j][1] == span_words[j] for j in range(len(span_words))):
                    i0, i1 = words[k][0], words[k + len(span_words) - 1][0]
                    seg = toks[i0:i1 + 1]
                    a1, a2 = seg[0][2], seg[-1][2]
                    first_of_a1 = next(i for i, t in enumerate(toks) if t[2] == a1)
                    last_of_a2 = max(i for i, t in enumerate(toks) if t[2] == a2)
                    partial = not (i0 == first_of_a1 and i1 == last_of_a2)
                    return {'sura': s, 'a1': a1, 'a2': a2, 'text': ' '.join(t[1] for t in seg), 'partial': partial}
        return None
    return find
