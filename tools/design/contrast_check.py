#!/usr/bin/env python3
"""WCAG contrast of white text over each category photo under the app's dark scrim (alpha 0.10 top -> 0.62 bottom).
Banner: 3:1 crop (360x120 dp), text in the bottom 35%.  Player bar: ~2.1:1 crop, title in the top 30% (scrim ~0.10-0.30), controls lower.
Reports mean and 95th-percentile luminance (worst bright spots) -> contrast ratio. Fails (exit 1) when the banner's p95 contrast < 3.0 (large bold text)."""
import json, pathlib, sys
from PIL import Image
root = pathlib.Path(__file__).resolve().parents[2]; img_dir = root / 'apps/mishkat/assets/sounds/img'
def lum(c):
    def f(v):
        v /= 255; return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4
    return 0.2126 * f(c[0]) + 0.7152 * f(c[1]) + 0.0722 * f(c[2])
def region(im, aspect, y0, y1, a0, a1):
    w, h = im.size; ch = min(h, int(w / aspect)); top = (h - ch) // 2
    crop = im.crop((0, top, w, top + ch)).resize((120, max(1, int(120 / aspect))))
    W, H = crop.size; ls = []
    for y in range(int(H * y0), int(H * y1)):
        a = a0 + (a1 - a0) * y / (H - 1)
        for x in range(W):
            p = crop.getpixel((x, y))[:3]; ls.append(lum([v * (1 - a) for v in p]))
    ls.sort(); return sum(ls) / len(ls), ls[int(len(ls) * 0.95)]
ratio = lambda l: 1.05 / (l + 0.05)
items = json.load(open(img_dir / 'images.json', encoding='utf-8'))['items']
out = ['| فئة | لافتة: متوسط | لافتة: أسوأ ٩٥٪ | شريط المشغّل: أسوأ ٩٥٪ (الجزء السفلي) |', '|---|---|---|---|']; bad = []
for it in items:
    im = Image.open(root / 'apps/mishkat' / it['file']).convert('RGB')
    m, p = region(im, 3.0, 0.6, 1.0, 0.10 + 0.52 * 0.6, 0.62)
    _, pb = region(im, 2.1, 0.5, 1.0, 0.10 + 0.52 * 0.5, 0.62)
    out.append(f"| {it['category']} | {ratio(m):.1f} | {ratio(p):.1f} | {ratio(pb):.1f} |")
    if ratio(p) < 3.0 or ratio(pb) < 3.0: bad.append(it['category'])
print('\n'.join(out)); print('FAIL:', bad or 'none')
(root / 'docs/SOUND_IMAGES_CONTRAST.md').write_text('# تباين النص الأبيض فوق صور الأصوات (WCAG)\n\nالحد: ≥٤٫٥ نص عادي، ≥٣ نص كبير/عريض.\n\n' + '\n'.join(out) + f"\n\nمخفقة: {bad or 'لا شيء'}\n", encoding='utf-8')
sys.exit(1 if bad else 0)
