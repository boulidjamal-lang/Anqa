# Planche des exercices demandés (ids, ou /motif/ du nom anglais) : départ et fin, avec le matériel. usage : voir_familles.py <colonnes> <sortie> <id|/motif/>…
import sys, traceback; import os
ICI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, ICI)
W = os.environ.get("WAN", os.path.expanduser("~/wan"))      # les modèles (telecharger.sh) et, dans prog/, ce qui est calculé
import re, numpy as np, regles, exos, materiel as mt; from PIL import Image, ImageDraw
from familles import _corps, V
import exos as X
col, sortie = int(sys.argv[1]), sys.argv[2]; B = regles.ligne(None); ids = []
for a in sys.argv[3:]: ids += [i for i, l in B.items() if re.search(a[1:-1], l[2].lower())] if a.startswith("/") else [a]
c = _corps(); H = 190; O = []
for i in ids:
    try:
        i0 = i; i = next((k for k, e in exos.EXOS.items() if e["id"] == i), i)
        if i not in exos.EXOS: r = regles.charger({i}); assert not r, "pas de règle"
        e = exos.EXOS[i]; v = X.Vue(e, c); x0, x1, y0, y1 = mt.SCENES[i]; m = H / (y1 - y0); L = round((x1 - x0) * m); im = []
        pt = lambda P: (lambda a: np.array([(a[0] - v.ox) / v.e * m - x0 * m, y1 * m - ((v.oy - a[1]) / v.e) * m]))(v.voir(P)[0]); prof = lambda P: float(v.profondeur(P)[0]); E = {"pres": 0 if prof(V(-.3, 1, 0)) > prof(V(.3, 1, 0)) else 1}
        for q in (0, .5, 1):
            T = [mt.Toile(L, H, pt, prof, m, mt.TEINTES) for _ in range(3)]; p = e["geste"](c, q); mt.MATERIEL[i](*T, p, q, E); k = Image.new("RGBA", (L, H), (242, 234, 219, 255)); k.alpha_composite(Image.fromarray(T[0].image())); f = Image.new("RGBA", (L * 2, H * 2)); dr = ImageDraw.Draw(f); J = [pt(z) * 2 for z in p.J]
            for a, b in ((2, 3), (3, 4), (5, 6), (6, 7), (8, 9), (9, 10), (11, 12), (12, 13), (2, 5), (8, 11), (2, 8), (5, 11), (1, 0), (10, 19), (13, 18)): dr.line([tuple(J[a]), tuple(J[b])], fill=(235, 122, 95, 255) if a not in (5, 6, 11, 12, 13) else (214, 88, 70, 255), width=max(3, int(.05 * m * 2)))
            r = .10 * m * 2; h = J[0] * .3 + (J[16] + J[17]) / 2 * .7; dr.ellipse((h[0] - r, h[1] - r * 1.2, h[0] + r, h[1] + r * 1.2), fill=(107, 74, 58, 255)); n = J[0]; dr.ellipse((n[0] - 3, n[1] - 3, n[0] + 3, n[1] + 3), fill=(255, 255, 255, 255)); k.alpha_composite(f.resize((L, H), Image.LANCZOS)); k.alpha_composite(Image.fromarray(T[2].image())); k.alpha_composite(Image.fromarray(T[1].image())); im.append(k.convert("RGB"))
        o = Image.new("RGB", (sum(x.width for x in im) + 4, H)); X_ = 0
        for x in im: o.paste(x, (X_, 0)); X_ += x.width + 2
    except Exception as ex: o = Image.new("RGB", (300, H), (200, 120, 110)); print(i0, B[i0][2], repr(ex)[:160], traceback.format_exc().split("\n")[-4][:140] if "règle" not in repr(ex) else "")
    ImageDraw.Draw(o).text((3, 2), B[i0][2][:46] if i0 in B else i, fill=(190, 40, 20)); O.append(o)
L = max(1500, max(o.width for o in O) * 1); lig = [[]]; x = 0
for o in O:
    if x + o.width > col: lig.append([]); x = 0
    lig[-1].append(o); x += o.width + 6
g = Image.new("RGB", (max(sum(o.width + 6 for o in r) for r in lig), len(lig) * (H + 6)), (60, 60, 60))
for j, r in enumerate(lig):
    x = 0
    for o in r: g.paste(o, (x, j * (H + 6))); x += o.width + 6
g.save(sortie); print(g.size, len(O))
