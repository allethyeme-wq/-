# Shared helpers for the adhkar builders (exec'd by build_hisn_json.py).
import json, re, glob, pathlib, unicodedata, collections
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
def load_quran(qtxt):
    quran = []
    for l in pathlib.Path(qtxt).read_text(encoding='utf-8').splitlines():
        m = re.match(r'^(\d+)\|(\d+)\|(.*)$', l)
        if m:
            sura, aya, raw = int(m[1]), int(m[2]), m[3]
            w = skel_words(raw)
            if aya == 1 and sura not in (1, 9) and w[:4] == BASMALA:
                w = w[4:]; raw = ' '.join(raw.split()[4:])
            quran.append((sura, aya, raw, w))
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
