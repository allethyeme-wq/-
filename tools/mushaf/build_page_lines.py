#!/usr/bin/env python3
"""Builds apps/mishkat/assets/data/page-lines.json (15-line Madani mushaf layout) WITHOUT touching Tanzil text.

Input : layout json (QUL / KFGQPC V4 1441H layout, CC BY 4.0; rows page_number,line_number,line_type,is_centered,
        first_word_id,last_word_id,surah_number), Tanzil quran-uthmani.txt, quran-data.xml (page starts).
Output: per page, per line: type, centered and, for ayah lines, segments [sura, aya, tokFrom, tokTo(excl), endMarker]
        referring to whitespace tokens of the Tanzil ayah text. Only numbers are stored; text stays Tanzil's.
Word ids of the layout = every word of an ayah, then one id for the ayah-end marker. The first ayah of each sura (except Fatiha) carries the 4 bismillah tokens in the Tanzil file; the layout shows
them as a separate basmallah line, so token ranges start after them. Tanzil tokens that are only
waqf/sign marks (no letters) are merged into the preceding word, which is how the printed mushaf counts them.
Everything is cross-checked; the script exits non-zero if any check fails.
"""
import json, re, sys, collections

LETTER = re.compile('[\u0621-\u063a\u0641-\u064a\u0671\u0679-\u06d3]')


def main(layout_path, tanzil_path, xml_path, out_path, report_path):
    rows = json.load(open(layout_path, encoding='utf-8-sig'))
    ayat = []  # (sura, aya, tokens)
    for l in open(tanzil_path, encoding='utf-8').read().splitlines():
        p = l.split('|')
        if len(p) == 3:
            ayat.append((int(p[0]), int(p[1]), p[2].split()))
    # units: id -> (sura, aya, tokFrom, tokTo, isMarker)
    units = {}
    uid = 0
    bas = ayat[0][2][:4]  # 1:1 bismillah tokens
    skip_of = {}
    for s, a, toks in ayat:
        skip = 4 if (a == 1 and s != 1 and toks[:4] == bas) else 0
        skip_of[(s, a)] = skip
        starts = []
        for i, t in enumerate(toks):
            if i < skip:
                continue
            if LETTER.search(t) or not starts:
                starts.append(i)
        for k, st in enumerate(starts):
            en = starts[k + 1] if k + 1 < len(starts) else len(toks)
            uid += 1
            units[uid] = (s, a, st, en, False)
        uid += 1
        units[uid] = (s, a, len(toks), len(toks), True)
    total = uid
    rep = [f'units built from Tanzil: {total}', f'layout max word id: {max(int(r["last_word_id"]) for r in rows if r["last_word_id"] != "")}']
    errors = []
    starts = {int(m.group(1)): (int(m.group(2)), int(m.group(3))) for m in re.finditer(r'<page index="(\d+)" sura="(\d+)" aya="(\d+)"', open(xml_path, encoding='utf-8').read())}
    first_unit_of_ayah = {}
    for u, (s, a, f, e, m) in units.items():
        first_unit_of_ayah.setdefault((s, a), u)
    pages = collections.defaultdict(list)
    for r in rows:
        pages[int(r['page_number'])].append(r)
    out = {}
    skipped = []
    drift = 0  # layout id - Tanzil unit index, as measured on the last accepted page
    def where(u):
        u = max(1, min(total, u))
        s_, a_, f_, e_, m_ = units[u]
        return f'{s_}:{a_}' + ('(end-marker)' if m_ else f' word#{sum(1 for k in range(first_unit_of_ayah[(s_, a_)], u) if not units[k][4]) + 1}')
    for p in range(1, 605):
        lines = sorted(pages[p], key=lambda r: int(r['line_number']))
        ids = [(int(r['first_word_id']), int(r['last_word_id'])) for r in lines if r['first_word_id'] != '']
        lo, hi = min(i[0] for i in ids), max(i[1] for i in ids)
        u0 = first_unit_of_ayah[starts[p]]
        u1 = (first_unit_of_ayah[starts[p + 1]] - 1) if p < 604 else total
        ok = (hi - lo) == (u1 - u0) and units[u1][4] and units[u0 + (hi - lo)][4]
        if not ok:
            ls, le = lo - drift, hi - drift  # layout range expressed in Tanzil unit space (using last known alignment)
            kind = 'same start, different length (word segmentation differs inside the page)' if ls == u0 else 'page start differs from Tanzil page boundary'
            skipped.append(f'page {p}: layout {hi - lo + 1} units vs {u1 - u0 + 1} | Tanzil page {where(u0)} .. {where(u1)} | layout page (aligned) {where(ls)} .. {where(le)} | {kind}')
            continue
        shift = u0 - lo
        drift = lo - u0
        pl = []
        for r in lines:
            t = r['line_type']
            c = 1 if str(r['is_centered']) in ('1', 'True', 'true') else 0
            if t == 'surah_name':
                pl.append({'t': 'h', 's': int(r['surah_number'])})
            elif t == 'basmallah':
                pl.append({'t': 'b'})
            else:
                f, l = int(r['first_word_id']) + shift, int(r['last_word_id']) + shift
                segs = []
                for u in range(f, l + 1):
                    s, a, tf, te, m = units[u]
                    if m:
                        if segs and segs[-1][0] == s and segs[-1][1] == a:
                            segs[-1][4] = 1
                        else:
                            segs.append([s, a, te, te, 1])
                    elif segs and segs[-1][0] == s and segs[-1][1] == a and segs[-1][3] == tf and not segs[-1][4]:
                        segs[-1][3] = te
                    else:
                        segs.append([s, a, tf, te, 0])
                pl.append({'t': 'a', 'c': c, 'g': segs})
        out[p] = pl
    rep.append(f'pages accepted (layout matches Tanzil word counts and page boundaries): {len(out)}/604')
    rep.append(f'pages kept as flowing text: {len(skipped)}')
    rep += skipped
    # coverage: every token of every ayah exactly once, in order, and every marker exactly once
    seen = collections.defaultdict(list)
    markers = collections.Counter()
    for p in sorted(out):
        for ln in out[p]:
            if ln['t'] == 'a':
                for s, a, tf, te, m in ln['g']:
                    if te > tf:
                        seen[(s, a)].append((tf, te))
                    if m:
                        markers[(s, a)] += 1
    done_pages = set(out)
    # ayat entirely on accepted pages must be fully covered; ayat touching skipped pages are not checked here
    for s, a, toks in ayat:
        sp = seen[(s, a)]
        if not sp:
            continue
        pos = skip_of[(s, a)]
        for tf, te in sp:
            if tf != pos:
                errors.append(f'{s}:{a} token gap/overlap at {tf} (expected {pos})')
                break
            pos = te
        else:
            if pos != len(toks):
                errors.append(f'{s}:{a} covers {pos}/{len(toks)} tokens')
        if markers[(s, a)] > 1:
            errors.append(f'{s}:{a} marker count {markers[(s, a)]}')
    rep.append(f'lines per accepted page: {dict(collections.Counter(len(v) for v in out.values()))}')
    rep.append('errors: %d' % len(errors))
    rep += errors
    open(report_path, 'w', encoding='utf-8').write('\n'.join(rep) + '\n')
    print('\n'.join(rep))
    if errors:
        sys.exit(1)
    json.dump({'source': 'KFGQPC Madani mushaf 15-line layout (QUL, CC BY 4.0)', 'pages': {str(p): out[p] for p in sorted(out)}},
              open(out_path, 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))


if __name__ == '__main__':
    main(*sys.argv[1:6])
