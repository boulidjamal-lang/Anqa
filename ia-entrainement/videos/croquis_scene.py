# Le croquis complet d'un exercice, donné à l'IA qui dessine tout par-dessus : le bonhomme en silhouette, ses mains refermées sur ce qu'elles tiennent, la machine,
# les poids, le câble. Tout vient des formules (exos.py, familles*.py, materiel.py) : c'est lui qui fixe la posture, la prise et la machine ; le dessin, lui, est de l'IA.
import math, numpy as np, skia
import exos as X, materiel as mt, familles, poings, mains, muscles_croquis as mc; from exos import D, G, HAUT, GA, unit
from mouvement import DOIGTS
TEINTES = dict(mt.TEINTES, cadre=(208, 206, 214), cadre2=(180, 177, 188))      # l'acier des machines bien à part du fond : l'IA garde ces couleurs, et le détourage les voit
FOND = (242, 234, 219); PEAU = (253, 251, 247); POIL = (92, 62, 44)
def regler(nom):
    """Tout le corps et toute la machine dans l'image, comme SmartWorkout ; les poids libres gardent le gros plan du buste quand les jambes ne disent rien. Le cadre se mesure sur la scène."""
    e = X.EXOS[nom]
    if e.setdefault("reglage", 0): return e
    import regles; e["reglage"] = 1; mt.SCENES.pop(nom, None)
    l = regles.ligne(None).get(e["id"], [""] * 6)
    if e.get("buste") and l[5] not in ("barre", "haltere", "kettlebell"): e.pop("buste")
    e["geste"] = mains.ouvrir(e["geste"], mt.MATERIEL[nom], l[2], familles._corps())
    return e
def cadre(nom, pixels, c):
    """La caméra et le cadre de toute la scène. -> v, pt, prof, m, L, H, (x0, x1, y0, y1)"""
    e = regler(nom); v = X.Vue(e, c); x0, x1, y0, y1 = mt.SCENES[nom]; l, h = x1 - x0, y1 - y0; k = math.sqrt(pixels / (l * h)); L, H = max(16, round(l * k / 16) * 16), max(16, round(h * k / 16) * 16); m = min(L / l, H / h); ox, oy = (L - l * m) / 2, (H - h * m) / 2
    pt = lambda P: (lambda a: np.array([((a[0] - v.ox) / v.e - x0) * m + ox, (y1 - (v.oy - a[1]) / v.e) * m + oy]))(v.voir(P)[0]); return v, pt, lambda P: float(v.profondeur(P)[0]), m, L, H, (x0, x1, y0, y1)
def main_ouverte(t, M):
    """Une main à plat, d'après ses 21 points."""
    P = [np.asarray(t.pt(x), float) for x in M]; e = t.e
    for w, col in ((e, mt.ENCRE), (0, PEAU)):
        c = t.chemin([tuple(map(float, P[i])) for i in (0, 1, 2, 5, 9, 13, 17)]); x = t.trait(1, col); x.setStrokeWidth(2 * (.014 * t.m + w)); t.c.drawPath(c, x); t.c.drawPath(c, t.plein(col))
        for a, b in DOIGTS: x = t.trait(1, col); x.setStrokeWidth(2 * (.0092 * t.m + w)); t.c.drawPath(t.chemin([tuple(map(float, P[a])), tuple(map(float, P[b]))], False), x)
def couleurs_de(nom):
    import regles; e = X.EXOS[nom]; return mc.tous(e, regles.ligne(None).get(e["id"], [""] * 6), familles.MUSCLES)
def corps(t, p, mu=None):
    """Le corps en silhouette : chaque membre, du plus loin au plus proche, en blanc cerné d'encre."""
    J = p.J; W = lambda P: np.asarray(t.pt(P), float); e = t.e; E = []
    def membre(A, B, ra, rb, apres=None): 
        def f():
            a, b = W(A), W(B); d = b - a; L = max(np.linalg.norm(d), 1e-6); n = np.array([-d[1], d[0]]) / L
            for w, col in ((e, mt.ENCRE), (0, PEAU)): q = t.chemin([tuple(map(float, z)) for z in (a + n * (ra * t.m + w), b + n * (rb * t.m + w), b - n * (rb * t.m + w), a - n * (ra * t.m + w))]); t.c.drawPath(q, t.plein(col)); [t.c.drawCircle(float(z[0]), float(z[1]), r * t.m + w, t.plein(col)) for z, r in ((a, ra), (b, rb))]
            if apres is not None: mc.taches(t, p, mu, *apres)
        return (t.prof(A) + t.prof(B)) / 2, f
    for i in (D, G):
        ep, co, po, ha, ge, ch = J[2 + 3 * i], J[3 + 3 * i], J[4 + 3 * i], J[8 + 3 * i], J[9 + 3 * i], J[10 + 3 * i]; bout = J[19 if i == D else 18]; talon = ch - unit(bout - ch) * .045
        E += [membre(ep, co, .058, .044, (mc.BRAS, i)), membre(co, po, .044, .027, (mc.AVANT_BRAS, i)), membre(ha, ge, .088, .056, (mc.CUISSE, i)), membre(ge, ch, .056, .036, (mc.JAMBE, i)), membre(talon - unit(ge - ch) * .04, bout, .034, .028)]
    ne, b = J[1], (J[8] + J[11]) / 2
    def tronc():
        import cv2
        P = [(J[2], .062), (J[5], .062), (J[8] + p.dos * .02, .095), (J[11] + p.dos * .02, .095), (b + p.dos * .24 + p.dev * .02, .115), (ne - p.dos * .12 + p.dev * .03, .115), (ne - p.dos * .12 - p.dev * .05, .10)]
        for w, col in ((e, mt.ENCRE), (0, PEAU)):
            Q = np.concatenate([[W(a) + (r * t.m + w) * np.array([math.cos(z), math.sin(z)]) for z in np.linspace(0, 2 * math.pi, 28, endpoint=False)] for a, r in P]).astype(np.float32); t.c.drawPath(t.chemin([tuple(map(float, z)) for z in cv2.convexHull(Q)[:, 0]]), t.plein(col))
    E.append((t.prof((ne + b) / 2), lambda: (tronc(), mc.taches(t, p, mu, mc.TRONC)))); E.append(membre(ne - p.dos * .03, (J[16] + J[17]) / 2, .058, .050))
    def tete():
        c = (J[16] + J[17]) / 2; h = unit(c - p.tete) if np.linalg.norm(c - p.tete) > 1e-3 else HAUT; o = W(c + h * .035); u = W(c + h * .10) - W(c); a = math.degrees(math.atan2(u[1], u[0])) + 90; f = p.regard; dev = W(c + f * .05) - W(c); cv = t.c
        cv.save(); cv.translate(float(o[0]), float(o[1])); cv.rotate(a); R = skia.Rect.MakeLTRB(-.078 * t.m, -.115 * t.m, .078 * t.m, .115 * t.m); cv.drawOval(R, t.plein(PEAU)); cv.save(); q = skia.Path(); q.addOval(R); cv.clipPath(q, skia.ClipOp.kIntersect, True); cv.drawRect(skia.Rect.MakeLTRB(-.09 * t.m, -.13 * t.m, .09 * t.m, -.055 * t.m), t.plein(POIL)); vers = 1 if (math.cos(math.radians(a)) * dev[0] + math.sin(math.radians(a)) * dev[1]) > 0 else -1; profil = abs(np.linalg.norm(dev)) / (.05 * t.m); dos = t.prof(c + f * .1) < t.prof(c)
        if dos: cv.drawRect(skia.Rect.MakeLTRB(-.09 * t.m, -.13 * t.m, .09 * t.m, .035 * t.m), t.plein(POIL))
        cv.drawRect(skia.Rect.MakeLTRB((-.09 if vers > 0 else .012) * t.m if profil > .45 else -.09 * t.m, -.13 * t.m, (-.012 if vers > 0 else .09) * t.m if profil > .45 else -.055 * t.m, .02 * t.m), t.plein(POIL))
        if not dos: cv.drawRect(skia.Rect.MakeLTRB(-.09 * t.m, .045 * t.m, .09 * t.m, .13 * t.m), t.plein(POIL))
        cv.restore(); x = t.trait(1); cv.drawOval(R, x); cv.restore()
    E.append((t.prof((J[16] + J[17]) / 2) + .02, tete))
    for _, f in sorted(E, key=lambda z: z[0]): f()
def derriere(P, p, pt, prof, m):
    """Cette main est-elle de l'autre côté du tronc, vu d'ici ? Toute la largeur du buste compte, pas seulement la colonne."""
    import cv2
    h, n = (p.J[8] + p.J[11]) / 2, p.J[1]; Q = np.concatenate([[np.asarray(pt(a), float) + r * m * np.array([math.cos(z), math.sin(z)]) for z in np.linspace(0, 2 * math.pi, 16, endpoint=False)] for a, r in ((p.J[2], .055), (p.J[5], .055), (p.J[8], .085), (p.J[11], .085), (n, .05))]).astype(np.float32)
    if cv2.pointPolygonTest(cv2.convexHull(Q), tuple(map(float, pt(P))), False) < 0: return False
    k = min(1., max(0., float((P - h) @ (n - h)) / float((n - h) @ (n - h)))); return prof(P) < prof(h + (n - h) * k) - .04
def dessiner(nom, p, q, cam, E, libre=None):
    """Une image du croquis. cam : ce que rend `cadre` ; E : ce que le matériel garde d'une image à l'autre ; libre : une liste où ranger la place du corps (voir `place_du_corps`)."""
    v, pt, prof, m, L, H, _ = cam; T = [mt.Toile(L, H, pt, prof, m, TEINTES) for _ in range(6)]; mt.poser_corps(*T[:3], p); mat = mt.MATERIEL[nom]; mat(*T[:3], p, q, E); f, d, me, co, mf, md = T
    corps(co, p, couleurs_de(nom)); tenu = poings.tenus(p, mat, q, E, E["pres"])
    for i in sorted((D, G), key=lambda i: prof(p.prise[i][0])):
        t = mf if me.cache(p.prise[i][0]) or derriere(p.prise[i][0], p, pt, prof, m) else md
        if getattr(p, "plates", (False, False))[i]: main_ouverte(t, p.M[i]); continue
        po, prise = p.J[4 + 3 * i], p.prise[i]
        if tenu[i] is not None: _, _, g1, l1 = tenu[i]; g, l, a, n = prise; a1 = unit(a - (a @ l1) * l1); n1 = np.cross(l1, a1); n1 = n1 if n1 @ n > 0 else -n1; po = g1 - (a1 * .076 + n1 * .030); prise = (g1, l1, a1, n1)
        poings.dessiner(t, po, prise, np.asarray(pt(p.J[4 + 3 * i]), float) - np.asarray(pt(p.J[3 + 3 * i]), float), tenu=tenu[i])
    if libre is not None: libre.append(place_du_corps(T, m))
    S = skia.Surface(L, H); c = S.getCanvas(); c.clear(skia.Color(*FOND)); [c.drawImage(t.s.makeImageSnapshot(), 0, 0) for t in (f, mf, co, me, md, d)]; return np.asarray(S.toarray(colorType=skia.kRGBA_8888_ColorType))[..., :3].copy()
def place_du_corps(T, m):
    """Là où l'IA dessine le corps d'elle-même, d'après le personnage et le squelette : la silhouette visible et un peu autour, moins les mains et le matériel, qu'elle reprend du croquis."""
    import cv2
    f, d, me, co, mf, md = [np.asarray(t.s.toarray(colorType=skia.kRGBA_8888_ColorType))[..., 3] > 60 for t in T]; dessus = me | md | d; vu = co & ~dessus; r = max(3, round(.055 * m))
    return cv2.dilate(vu.astype(np.uint8), cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * r + 1, 2 * r + 1))).astype(bool) & ~(((f | mf) & ~co) | dessus)
def squelette(p, cam):
    """Le même geste en squelette, à la même place : ce que le modèle suit."""
    import mouvement as mv
    v, pt, prof, m, L, H, (x0, x1, y0, y1) = cam; o = pt(np.zeros(3)) - np.array([(v.voir(np.zeros(3))[0][0] - v.ox) / v.e * m, -(v.oy - v.voir(np.zeros(3))[0][1]) / v.e * m])
    def f(a): a = np.array(a, float); a[:, 0], a[:, 1] = (a[:, 0] - v.ox) / v.e * m + o[0], -(v.oy - a[:, 1]) / v.e * m + o[1]; return a
    return mv.dessiner(L, H, f(v.corps(p)), [f(x) for x in v.mains(p)])
def scene(nom, Q, pixels=344000, c=None, libre=None):
    """Le croquis et le squelette pour chaque temps de Q. -> images, squelettes, cadre (et, dans `libre` s'il est donné, la place du corps à chaque temps)"""
    c = c or familles._corps(); cam = cadre(nom, pixels, c); E = {"pres": 0 if cam[2](np.array([-.3, 1, 0])) > cam[2](np.array([.3, 1, 0])) else 1}; g = X.EXOS[nom]["geste"]; P = [g(c, q) for q in Q]; return np.stack([dessiner(nom, p, q, cam, E, libre) for p, q in zip(P, Q)]), np.stack([squelette(p, cam) for p in P]), cam
if __name__ == "__main__":
    import sys, regles
    from PIL import Image
    L = []
    for n in sys.argv[2:]:
        k = next((k for k, e in X.EXOS.items() if e["id"] == n), n)
        if k not in X.EXOS: assert not regles.charger({k}), k
        a, b, _ = scene(k, (0, .5, 1), 150000); L.append(np.concatenate(list(a) + [b[0]], 1))
    W = max(x.shape[1] for x in L); Image.fromarray(np.concatenate([np.pad(x, ((0, 0), (0, W - x.shape[1]), (0, 0))) for x in L], 0)).save(sys.argv[1])
