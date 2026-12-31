# Le matériel, dessiné par formule dans le style de l'encre : poulies, bancs, barres, machines. Tout est en 3D, dans le repère du geste (exos.py), vu par
# la même caméra que le bonhomme ; ce qui tient dans ses mains suit ses poings.
import math, numpy as np, skia
from exos import HAUT, BAS, AVANT, GA, D, G, V, unit, mel
ENCRE = (23, 18, 31)
# Une seule palette pour les deux fonds : la fonte et le cuir assez clairs pour se voir sur le sombre, assez foncés pour le clair ; le câble clair garde un bord d'encre.
TEINTES = dict(cadre=(222, 214, 201), cadre2=(196, 186, 171), coussin=(87, 77, 95), poids=(76, 69, 86), acier=(168, 160, 172), corde=(206, 178, 134), cable=(203, 193, 177), reflet=(255, 253, 248))
def _p(c, a=255): return skia.Color(int(c[0]), int(c[1]), int(c[2]), a)

class Toile:
    """Un calque transparent où l'on pose des formes en 3D ; `pt` : du monde aux pixels."""
    def __init__(s, L, H, pt, prof, m, teintes):
        s.L, s.H, s.pt, s.prof, s.m, s.t = L, H, pt, prof, m, teintes                 # m : pixels par mètre
        s.s = skia.Surface(L, H); s.c = s.s.getCanvas(); s.c.clear(skia.ColorTRANSPARENT); s.e = max(1.6, m * .0066)
    def trait(s, ep=1., c=ENCRE): return skia.Paint(AntiAlias=True, Style=skia.Paint.kStroke_Style, StrokeWidth=s.e * ep, Color=_p(c), StrokeJoin=skia.Paint.kRound_Join, StrokeCap=skia.Paint.kRound_Cap)
    def plein(s, c): return skia.Paint(AntiAlias=True, Style=skia.Paint.kFill_Style, Color=_p(c))
    def chemin(s, pts, ferme=True):
        p = skia.Path(); p.moveTo(*pts[0]); [p.lineTo(*q) for q in pts[1:]]
        if ferme: p.close()
        return p
    def forme(s, pts, c, ep=1.):
        p = s.chemin([tuple(map(float, q)) for q in pts]); s.c.drawPath(p, s.plein(c)); s.c.drawPath(p, s.trait(ep))
    fond = dessus = None; corps = ()      # le calque derrière le corps, celui devant tout ; le corps en capsules (voir `poser_corps`)
    def cache(s, P):
        """Ce point est-il derrière le corps, vu d'ici ? Près d'un poing, le bras qui tient ne compte pas."""
        q, z = np.asarray(s.pt(P)), s.prof(P); par_un_bras = devant_lui = False
        for a, b, za, zb, r, poing in s.corps:
            d = b - a; k = min(1., max(0., float((q - a) @ d) / max(float(d @ d), 1e-9))); e = za + (zb - za) * k - z; loin = float(np.hypot(*(q - a - d * k))) / s.m
            if e > r + .03 and loin < r * 1.35:
                if poing is None: return True      # le tronc, la tête ou une jambe le cache
                if np.linalg.norm(P - poing) > .17: par_un_bras = True
            elif e < -.02 and poing is None and loin < r * .9: devant_lui = True
        return par_un_bras and not devant_lui      # entre un bras et la poitrine : il reste devant, sinon la poitrine le cacherait
    def couper(s, pts):
        """Une ligne -> ses morceaux que le corps ne cache pas, ou None si rien n'est caché."""
        if s.fond is None or not s.corps: return None
        X = [np.asarray(pts[0], float)]
        for a, b in zip(pts, pts[1:]): n = max(1, int(np.linalg.norm(np.subtract(b, a)) / .02)); X += [np.asarray(a, float) + np.subtract(b, a) * k / n for k in range(1, n + 1)]
        v = [not s.cache(x) for x in X]; R = []; i = 0
        if all(v): return None
        while i < len(X):
            j = i
            while j < len(X) and v[j] == v[i]: j += 1
            if v[i] and j - i > 1: R.append(X[i:j])
            i = j
        return R
    def tube(s, P, Q, r, c, reflet=True, bouts=True):
        """Un tube : son rayon en mètres, un reflet le long du haut."""
        R = s.couper([P, Q])
        if R is not None:      # le corps en cache un bout : tout le tube derrière lui, et le reste à sa place
            s.fond.tube(P, Q, r, c, reflet, bouts); [s._tube(x[0], x[-1], r, c, reflet, False) for x in R]; return
        s._tube(P, Q, r, c, reflet, bouts)
    def _tube(s, P, Q, r, c, reflet=True, bouts=True):
        a, b = s.pt(P), s.pt(Q); d = b - a; l = np.linalg.norm(d); w = max(r * s.m, 1.2)
        if l < 1e-3: return
        u = d / l; n = np.array([-u[1], u[0]]); n = n if n[1] < 0 or (n[1] == 0 and n[0] < 0) else -n
        p = skia.Path(); p.moveTo(*a); p.lineTo(*b)
        cap = skia.Paint.kRound_Cap if bouts else skia.Paint.kButt_Cap
        t = s.trait(); t.setStrokeWidth(2 * w + 2 * s.e); t.setStrokeCap(cap); s.c.drawPath(p, t)
        t = s.trait(1, c); t.setStrokeWidth(2 * w); t.setStrokeCap(cap); s.c.drawPath(p, t)
        if reflet and w > 3.2:
            q = skia.Path(); q.moveTo(*(a + n * w * .38 + u * w * .3)); q.lineTo(*(b + n * w * .38 - u * w * .3)); t = s.trait(1, tuple(min(255, v + (255 - v) * .62) for v in c)); t.setStrokeWidth(max(w * .34, 1.)); s.c.drawPath(q, t)
            q = skia.Path(); q.moveTo(*(a - n * w * .62)); q.lineTo(*(b - n * w * .62)); t = s.trait(1, tuple(v * .72 for v in c)); t.setStrokeWidth(max(w * .24, .9)); s.c.drawPath(q, t)
    def cable(s, pts, r=.0036):
        R = s.couper(pts)
        if R is not None: s.fond.cable(pts, r); [s._cable(x, r) for x in R]; return
        s._cable(pts, r)
    def _cable(s, pts, r=.0036):
        a = [s.pt(P) for P in pts]; p = skia.Path(); p.moveTo(*a[0]); [p.lineTo(*q) for q in a[1:]]; ep = max(2 * r * s.m, 1.6)
        t = s.trait(); t.setStrokeWidth(ep + 1.5 * s.e); t.setStrokeCap(skia.Paint.kButt_Cap); s.c.drawPath(p, t)      # le bord d'encre : le câble se voit aussi devant le corps, et sur le fond clair
        t = s.trait(1, s.t["cable"]); t.setStrokeWidth(ep); s.c.drawPath(p, t)
    def boite(s, c, ax, ay, az, dim, col, arrondi=0.):
        """Un bloc : centre, trois axes, demi-dimensions. Les faces tournées vers l'œil, la plus claire en haut."""
        ax, ay, az = unit(ax), unit(ay), unit(az); a, b, h = dim; oeil = s.prof
        faces = []
        for u, v, w, du, dv, dw in ((ax, ay, az, a, b, h), (ay, az, ax, b, h, a), (az, ax, ay, h, a, b)):
            for sg in (-1, 1):
                n = w * sg; m = c + n * dw
                if oeil(m + n * .01) - oeil(m) <= .0009: continue
                pts = [s.pt(m + u * du * i + v * dv * j) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
                lum = 1.0 + .16 * max(n @ HAUT, 0) - .10 * abs(n @ GA); faces.append((oeil(m), pts, tuple(min(255, v * lum) for v in col)))
        for _, pts, cc in sorted(faces, key=lambda f: f[0]): s.forme(pts, cc)
    def coussin(s, c, ax, ay, az, dim, col=None):
        """Un coussin : le même bloc, aux angles arrondis, avec une couture claire."""
        col = col or s.t["coussin"]; ax, ay, az = unit(ax), unit(ay), unit(az); a, b, h = dim
        P = [s.pt(c + ax * a * i + ay * b * j + az * h * k) for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)]
        import cv2; en = cv2.convexHull(np.array(P, np.float32))[:, 0]; r = min(h, b, a) * s.m * .9
        p = s.chemin([tuple(map(float, q)) for q in en]); t = s.plein(col); t.setPathEffect(skia.CornerPathEffect.Make(r)); s.c.drawPath(p, t)
        t = s.trait(1.1); t.setPathEffect(skia.CornerPathEffect.Make(r)); s.c.drawPath(p, t)
        n = max(((az, 1), (az, -1)), key=lambda f: s.prof(c + f[0] * f[1] * .1)); m = c + n[0] * n[1] * h
        q = s.chemin([tuple(map(float, s.pt(m + ax * a * i * .82 + ay * b * j * .74))) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]); t = s.trait(.62, tuple(min(255, v + 62) for v in col)); t.setPathEffect(skia.CornerPathEffect.Make(r)); s.c.drawPath(q, t)
    def cercle(s, c, axe, r, n=64):
        axe = unit(axe); u = unit(np.cross(axe, HAUT if abs(axe @ HAUT) < .9 else GA)); v = np.cross(axe, u)
        return [s.pt(c + r * (u * math.cos(w) + v * math.sin(w))) for w in np.linspace(0, 2 * math.pi, n, endpoint=False)]
    def disque(s, c, axe, r, ep, col, trou=True):
        """Un disque épais (un poids, une poulie)."""
        if s.fond is not None and s.corps and s.cache(np.asarray(c, float)): u = unit(np.cross(axe, HAUT if abs(unit(axe) @ HAUT) < .9 else GA)); w = np.cross(unit(axe), u)
        else: u = None
        if u is not None and sum(s.cache(c + (u * a + w * b) * r * .7) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))) >= 2: s.fond.disque(c, axe, r, ep, col, trou); return
        axe = unit(axe); axe = axe if s.prof(c + axe * .1) > s.prof(c) else -axe; av, ar = c + axe * ep / 2, c - axe * ep / 2
        import cv2; en = cv2.convexHull(np.array(s.cercle(av, axe, r) + s.cercle(ar, axe, r), np.float32))[:, 0]
        s.forme(en, tuple(v * .8 for v in col)); s.forme(s.cercle(av, axe, r), col)
        p = s.chemin([tuple(map(float, q)) for q in s.cercle(av, axe, r * .74)]); s.c.drawPath(p, s.trait(.6, tuple(min(255, v + 58) for v in col)))
        if trou: s.forme(s.cercle(av, axe, min(r * .2, .026)), s.t["acier"], .8)
    def gommer(s, P, Q, r):
        """Efface le calque le long d'un membre qui passe devant : une barre entre les jambes, cachée par la jambe la plus proche."""
        t = s.trait(); t.setStrokeWidth(2 * r * s.m); t.setBlendMode(skia.BlendMode.kClear); p = skia.Path(); p.moveTo(*s.pt(P)); p.lineTo(*s.pt(Q)); s.c.drawPath(p, t)
    def image(s): return np.asarray(s.s.makeImageSnapshot().toarray(colorType=skia.kRGBA_8888_ColorType, alphaType=None) if False else s.s.toarray(colorType=skia.kRGBA_8888_ColorType))

def poser_corps(f, d, m, p):
    """Les calques de devant connaissent le corps : ce qu'il cache ira sur celui du fond."""
    J = p.J; ne = J[1]; R = [((J[16] + J[17]) / 2, p.tete, .085, None), (ne, p.tete, .050, None), ((J[8] + J[11]) / 2, ne, .100, None), (J[8], J[11], .105, None)]
    for i in (D, G): R += [(J[8 + 3 * i], J[2 + 3 * i] + (ne - J[2 + 3 * i]) * .25 + (J[8 + 3 * i] - J[2 + 3 * i]) * .12, .080, None), (J[2 + 3 * i], J[3 + 3 * i], .044, p.prise[i][0]), (J[3 + 3 * i], J[4 + 3 * i], .034, p.prise[i][0]), (J[8 + 3 * i], J[9 + 3 * i], .070, None), (J[9 + 3 * i], J[10 + 3 * i], .046, None)]
    C = [(np.asarray(f.pt(a), float), np.asarray(f.pt(b), float), f.prof(a), f.prof(b), r, g) for a, b, r, g in R]
    for x in (d, m): x.fond, x.corps = f, C
    m.dessus = d

# ---------------------------------------------------------------- les éléments communs
def colonne(t, x, z, course=0., avant=1, haut=2.12, l=.21, pile=(.30, 1.12)):
    """Une colonne à poulie : deux montants, sa pile de poids (les plaques choisies montent avec le câble)."""
    c, c2 = t.t["cadre"], t.t["cadre2"]; X = GA; zz = V(0, 0, z); o = V(x, 0, z); course = min(course, max(.02, haut - .10 - pile[1]))      # les plaques ne sortent pas de la colonne
    t.tube(o - X * l + HAUT * .03, o + X * l + HAUT * .03, .028, c2)
    n = 9; h = (pile[1] - pile[0]) / n
    for k in range(n):
        leve = course if k >= n - 4 else 0.; t.boite(o + HAUT * (pile[0] + h * (k + .5) + leve), X, HAUT, AVANT, (l * .62, h * .44, .055), t.t["poids"])
    t.tube(o + HAUT * (pile[1] + course), o + HAUT * (haut - .03), .009, t.t["acier"], bouts=False)
    for s in (-1, 1): t.tube(o + X * l * s + HAUT * .0, o + X * l * s + HAUT * haut, .027, c, bouts=False)
    t.tube(o - X * (l + .02) + HAUT * haut, o + X * (l + .02) + HAUT * haut, .030, c)
def colonne_cote(t, P, course=0., haut=2.12, l=.17, pile=(.30, 1.06)):
    """La colonne d'une poulie placée sur le côté : ses deux montants l'un derrière l'autre, la pile de poids entre eux."""
    s = 1 if P[0] > 0 else -1; o = V(P[0] + .080 * s, 0, P[2]); c, c2 = t.t["cadre"], t.t["cadre2"]; n = 9; h = (pile[1] - pile[0]) / n; course = min(course, max(.02, haut - .10 - pile[1]))
    def plaques():
        for k in range(n): t.boite(o + HAUT * (pile[0] + h * (k + .5) + (course if k >= n - 4 else 0.)), AVANT, HAUT, GA, (l * .64, h * .44, .052), t.t["poids"])
        t.tube(o + HAUT * (pile[1] + course), o + HAUT * (haut - .03), .009, t.t["acier"], bouts=False)
    t.tube(o - AVANT * (l + .07) + HAUT * .03, o + AVANT * (l + .07) + HAUT * .03, .030, c2); M = [(o + AVANT * l * k, (lambda k: lambda: t.tube(o + AVANT * l * k, o + AVANT * l * k + HAUT * haut, .027, c, bouts=False))(k)) for k in (-1, 1)]
    for _, f in sorted([(t.prof(x + HAUT), f) for x, f in M] + [(t.prof(o + HAUT), plaques)], key=lambda z: z[0]): f()
    t.tube(o - AVANT * (l + .02) + HAUT * haut, o + AVANT * (l + .02) + HAUT * haut, .030, c); t.tube(V(o[0], P[1], P[2]), V(*P), .018, c2)
def poulie(t, P, axe=GA, r=.052):
    t.disque(P, axe, r, .024, t.t["cadre2"]); 
def corde(t, prises, vers_, sens, longueur=.25):
    """Une corde à deux brins : du mousqueton aux poings, un nœud au bout. sens : +1 si elle entre du côté du pouce, −1 de l'autre."""
    g = [p[0] for p in prises]; m = (g[0] + g[1]) / 2; K = m + unit(vers_ - m) * longueur; c = t.t["corde"]
    for (q, l, a, n) in prises: t.tube(K, q + l * sens * .046, .0105, c, bouts=True); t.tube(q + l * sens * .046, q - l * sens * .062, .0115, c)
    for (q, l, a, n) in prises: t.boite(q - l * sens * .074, l, np.cross(l, a), a, (.015, .019, .019), t.t["coussin"])
    t.disque(K, GA, .013, .014, t.t["acier"], trou=False); return K
def etrier(t, prise, vers_, longueur=.17, l=.056):
    """Une poignée en étrier : la barre dans le poing, deux sangles jusqu'au câble."""
    q, p, a, n = prise; K = q + unit(vers_ - q) * longueur
    for s in (-1, 1): t.tube(q + p * l * s, K, .0065, t.t["coussin"], reflet=False)
    t.tube(q - p * (l + .004), q + p * (l + .004), .0135, t.t["poids"]); t.disque(K, GA, .012, .012, t.t["acier"], trou=False); return K

# ---------------------------------------------------------------- par exercice : ce qui est derrière lui, ce qui est devant, ce qui est dans ses mains.
# Chaque fonction reçoit les toiles (derriere, devant, mains) et la pose ; `course` : de combien le câble a tiré depuis le départ (m).
def _course(P0, K, etat, nom):
    d = np.linalg.norm(P0 - K); etat.setdefault(nom, d); return max(0., d - etat[nom])

def curl_corde(f, d, m, p, q, E):
    P0 = V(0, .16, .62); K = corde(m, p.prise, P0, -1); c = _course(P0, K, E, "c"); colonne(f, 0, .90, c); m.cable([K, P0 + V(0, .05, 0)]); poulie(f, P0)
def pousse_corde(f, d, m, p, q, E):
    P0 = V(0, 2.03, .50); K = corde(m, p.prise, P0, 1); c = _course(P0, K, E, "c"); colonne(f, 0, .92, c); f.tube(V(0, 2.12, .92), V(0, 2.12, .48), .030, f.t["cadre"]); poulie(f, P0); f.cable([P0, K]); m.cable([K, K + unit(P0 - K) * .1])
def nuque_corde(f, d, m, p, q, E):
    P0 = V(0, .42, -.64); K = corde(m, p.prise, P0, 1, .27); c = _course(P0, K, E, "c"); colonne(f, 0, -.88, c); poulie(f, P0); m.cable([K, P0])
def ecarte_poulie(f, d, m, p, q, E):
    for i, s in ((D, -1), (G, 1)):
        P0 = V(s * .84, .52, -.30); K = etrier(m, p.prise[i], P0); c = _course(P0, K, E, i); colonne_cote(f, P0, c); poulie(f, P0, AVANT); m.cable([K, P0])
def rotation_basse(f, d, m, p, q, E):
    P0 = V(.64, 1.10, .16); K = etrier(f, p.prise[D], P0); c = _course(P0, K, E, "c"); 
    for x in (.74, 1.00): f.tube(V(x, 0, .10), V(x, 2.12, .10), .028, f.t["cadre"], bouts=False)
    f.tube(V(.70, 2.12, .10), V(1.04, 2.12, .10), .030, f.t["cadre"]); 
    for k in range(9): f.boite(V(.87, .30 + .09 * (k + .5) + (c if k > 4 else 0), .10), GA, HAUT, AVANT, (.085, .040, .06), f.t["poids"])
    f.tube(V(.87, 1.11 + c, .10), V(.87, 2.08, .10), .009, f.t["acier"], bouts=False); f.tube(V(.76, 1.10, .13), P0, .019, f.t["cadre2"]); poulie(f, P0, AVANT); f.cable([K, P0])
def rotation_haute(f, d, m, p, q, E):
    x = float(p.prise[D][0][0]); P0 = V(x * .9, 1.12, .84); K = etrier(m, p.prise[D], P0); c = _course(P0, K, E, "c"); colonne(f, x * .9, 1.06, c); f.tube(V(x * .9, 1.12, 1.04), P0, .020, f.t["cadre2"]); poulie(f, P0); m.cable([K, P0])

def banc(f, y, z0, z1, l=.135):
    f.coussin(V(0, y - .035, (z0 + z1) / 2), GA, AVANT, HAUT, (l, abs(z1 - z0) / 2, .035))
def pieds(f, zs, y, l=.19):
    for z in zs: f.tube(V(0, y, z), V(0, .05, z), .026, f.t["cadre"]); f.tube(V(-l, .03, z), V(l, .03, z), .026, f.t["cadre"])
def developpe_couche(f, d, m, p, q, E):
    y = .555 - .115; f.tube(V(0, .14, .02), V(0, .14, -.62), .024, f.t["cadre2"]); pieds(f, (-.62, .02), y - .06); banc(f, y, .12, -.84)
def developpe_incline(f, d, m, p, q, E):
    a = math.radians(38); dos = HAUT * math.sin(a) - AVANT * math.cos(a); dev = HAUT * math.cos(a) + AVANT * math.sin(a); b = V(0, .52, 0)
    f.tube(V(0, .12, .18), V(0, .12, -.70), .026, f.t["cadre2"]); pieds(f, (.18,), .34); pieds(f, (-.70,), .13); f.tube(V(0, .14, -.62), b + dos * .62 - dev * .19, .024, f.t["cadre"]); f.tube(V(0, .14, -.30), b + dos * .20 - dev * .19, .024, f.t["cadre"])
    f.coussin(b + dos * .42 - dev * .150, GA, dos, dev, (.135, .44, .035)); f.coussin(V(0, .52 - .150, .10), GA, AVANT, HAUT, (.15, .17, .035))
def siege(f, y, z=.04, l=.18, prof=.19):
    f.tube(V(0, y - .06, z), V(0, .06, z - .02), .032, f.t["cadre"]); f.coussin(V(0, y - .035, z), GA, AVANT, HAUT, (l, prof, .038))
def presse_pecs(f, d, m, p, q, E):
    b = V(0, .52, 0); colonne(f, .0, -.62, .30 * q, haut=1.62, pile=(.22, .98)); f.tube(V(0, .05, -.60), V(0, .05, .34), .030, f.t["cadre2"]); siege(f, .415); f.tube(V(0, .34, -.20), V(0, 1.12, -.36), .030, f.t["cadre"])
    dos = unit(V(0, .988, -.156)); dev = unit(V(0, .156, .988)); f.coussin(b + dos * .36 - dev * .150, GA, dos, dev, (.155, .33, .036))
    for i, s in ((D, -1), (G, 1)):
        g, l, a, n = p.prise[i]; bas_ = V(s * .40, .10, .22); t = m if i == E["pres"] else f; x_ = g[0] + s * .15; coude = V(x_ + s * .02, g[1] - .02, g[2] - .16)      # le pivot en bas, près du siège : le levier garde sa longueur
        t.tube(V(s * .03, .07, .22), bas_, .024, t.t["cadre2"]); t.disque(bas_, GA, .040, .05, t.t["cadre2"], trou=False); t.tube(bas_, coude, .025, t.t["cadre"]); t.tube(coude, V(x_, g[1], g[2]), .022, t.t["cadre"]); t.tube(V(x_, g[1], g[2]), g - l * .058, .0165, t.t["poids"]); t.tube(g - l * .058, g + l * .060, .0165, t.t["poids"])
def presse_triceps(f, d, m, p, q, E):
    f.tube(V(0, .05, -.32), V(0, .05, .92), .032, f.t["cadre2"]); siege(f, .455); f.tube(V(0, .05, -.30), V(0, .86, -.30), .028, f.t["cadre"]); f.coussin(V(0, .80, -.235), GA, HAUT, AVANT, (.14, .17, .034))
    f.tube(V(-.34, .05, .92), V(.34, .05, .92), .030, f.t["cadre2"])
    for i, s in ((D, -1), (G, 1)):
        g, l, a, n = p.prise[i]; t = m if i == E["pres"] else f; piv = V(s * .36, .49, .88); f.tube(V(s * .34, .05, .92), piv, .027, f.t["cadre"]); x = V(s * .37, g[1] + .015, g[2] + .10)
        t.tube(piv, x, .024, t.t["cadre"]); t.disque(piv + (x - piv) * .34 + V(s * .06, 0, 0), GA, .125, .045, t.t["poids"]); t.tube(x, V(g[0], g[1], g[2] + .07), .020, t.t["cadre"]); t.tube(V(g[0], g[1], g[2] + .07), V(g[0], g[1], g[2] - .065), .0165, t.t["poids"]); t.disque(piv, GA, .036, .05, t.t["acier"], trou=False)
def curl_pupitre(f, d, m, p, q, E):
    f.tube(V(0, .05, -.18), V(0, .05, .72), .032, f.t["cadre2"]); siege(f, .395); co = (p.J[3] + p.J[6]) / 2; ep = (p.J[2] + p.J[5]) / 2; u = unit(co - ep); n = unit(np.cross(u, GA)); n = n if n[1] > 0 else -n
    ce = ep + u * .245 - n * .098; pied = ce - n * .05 + u * .02; f.tube(V(0, .07, .56), pied, .030, f.t["cadre"]); m.tube(V(0, .52, .56 + (pied[2] - .56) * (.52 - .07) / (pied[1] - .07)), pied, .030, m.t["cadre"], bouts=False); m.coussin(ce, GA, u, n, (.25, .135, .036))
    piv = co - n * .01; g = [p.prise[i][0] for i in (D, G)]; loin = 1 - E["pres"]; s = -1 if loin == D else 1
    a = V(s * .44, piv[1], piv[2]); gg = (g[0] + g[1]) / 2; b = V(s * .44, gg[1], gg[2]); f.tube(V(s * .16, piv[1] - .05, piv[2] - .02), a, .020, f.t["cadre2"])
    f.disque(a + (b - a) * .60 + V(s * .05, 0, 0), GA, .150, .05, f.t["poids"]); f.tube(a, b, .021, f.t["cadre"]); f.disque(a, GA, .038, .045, f.t["acier"], trou=False)      # le levier et son disque montent avec les avant-bras
    f.tube(V(s * .45, gg[1], gg[2]), V(-s * .24, gg[1], gg[2]), .0165, f.t["poids"]); m.tube(V(s * .28, gg[1], gg[2]), V(-s * .24, gg[1], gg[2]), .0165, m.t["poids"])
    h = p.prise[E["pres"]][0]; d.tube(V(-s * .262, h[1], h[2]), V(-s * .345, h[1], h[2]), .021, d.t["poids"]); d.disque(V(-s * .345, h[1], h[2]), GA, .021, .012, d.t["acier"], trou=False)
def barre_fixe(f, d, m, p, q, E):
    y = 2.25; f.tube(V(-.62, y, .0), V(.62, y, .0), .0165, f.t["poids"])
    for s in (-1, 1): f.tube(V(s * .64, .0, .10), V(s * .64, y + .02, .10), .032, f.t["cadre"], bouts=False); f.tube(V(s * .64, y, .12), V(s * .62, y, -.01), .026, f.t["cadre2"])
def rowing_t(f, d, m, p, q, E):
    g = (p.prise[D][0] + p.prise[G][0]) / 2; piv = V(0, .10, -1.30); u = unit(g + V(0, -.055, .0) - piv); bout = piv + u * (np.linalg.norm(g - piv) + .34)
    f.tube(V(-.30, .02, 0), V(.30, .02, 0), .02, f.t["cadre2"]); f.boite(piv + V(0, -.04, 0), GA, HAUT, AVANT, (.12, .05, .10), f.t["cadre2"]); f.tube(piv, bout, .016, f.t["acier"]); i = E["pres"]; ha, ge, ch = p.J[8 + 3 * i], p.J[9 + 3 * i], p.J[10 + 3 * i]
    l = np.linalg.norm(bout - piv); pts = np.array([m.pt(piv + u * l * k) for k in np.linspace(0, 1, 121)]); jambe = np.array([m.pt(a + (b - a) * k) for a, b in ((ha, ge), (ge, ch)) for k in np.linspace(0, 1, 61)])
    t_ = np.linalg.norm(pts[:, None] - jambe[None], axis=2).min(1).argmin() / 120 * l      # où la barre croise la jambe proche, à l'image
    m.tube(piv, piv + u * t_, .016, m.t["acier"], bouts=False); m.gommer(ha, ge, .092); m.gommer(ge, ch, .066); m.gommer(ha + V(0, -.02, -.035), ha + V(0, -.06, -.045), .125)
    for k, r in ((-.07, .17), (-.13, .17), (-.185, .13)): f.disque(bout + u * k, u, r, .036, f.t["poids"])
    B = piv + u * (np.linalg.norm(g - piv) + .02)
    for i in (D, G): h, l, a, n = p.prise[i]; f.tube(h + V(0, 0, .05), B + V(0, .01, .03), .0125, f.t["cadre2"]); f.tube(h - V(0, 0, .055), h + V(0, 0, .055), .0145, f.t["poids"])
def tirage_vertical(f, d, m, p, q, E):
    g = (p.prise[D][0] + p.prise[G][0]) / 2; P0 = V(0, 2.02, .30); c = _course(P0, g, E, "c"); colonne(f, 0, .80, c, haut=2.13, l=.22); f.tube(V(0, 2.12, .80), V(0, 2.12, .26), .032, f.t["cadre"]); poulie(f, P0); f.cable([P0, g + HAUT * .07]); f.tube(g + HAUT * .07, g + HAUT * .012, .010, f.t["acier"]); f.disque(g + HAUT * .075, GA, .015, .014, f.t["acier"], trou=False)
    f.tube(V(0, .05, .80), V(0, .05, -.10), .030, f.t["cadre2"]); f.tube(V(0, .30, .56), V(0, .72, .56), .026, f.t["cadre"]); f.coussin(V(0, .70, .34), GA, AVANT, HAUT, (.24, .060, .055))
    for s in (-1, 1): f.tube(g + GA * s * .36, V(s * .54, g[1] - .07, g[2] - .01), .0150, f.t["poids"])
    f.tube(g - GA * .36, g + GA * .36, .0150, f.t["poids"])
    d.tube(V(0, .06, .0), V(0, .36, .0), .032, d.t["cadre"]); d.coussin(V(0, .378, .02), GA, AVANT, HAUT, (.18, .19, .038))
def tirage_une_main(f, d, m, p, q, E):
    P0 = V(.10, .62, 1.18); K = etrier(m, p.prise[G], P0); c = _course(P0, K, E, "c"); colonne(f, 0, 1.36, c, haut=1.60, pile=(.26, .92)); f.tube(V(.10, .62, 1.34), P0, .020, f.t["cadre2"]); poulie(f, P0); m.cable([K, P0])
    f.tube(V(0, .07, 1.36), V(0, .07, -.20), .032, f.t["cadre2"]); pieds(f, (-.12,), .34); f.boite(V(0, .39, .93), GA, unit(V(0, .92, .38)), unit(V(0, .38, -.92)), (.27, .17, .012), f.t["cadre"]); f.tube(V(0, .09, .98), V(0, .34, .95), .026, f.t["cadre"]); f.coussin(V(0, .385, .10), GA, AVANT, HAUT, (.155, .34, .038))

# ---------------------------------------------------------------- barres, haltères, tapis
_RIEN = skia.Surface(8, 8)
class Releve(Toile):
    """Une toile qui ne dessine rien : elle note les barres et les poignées, pour savoir ce que chaque main tient."""
    def __init__(s): s.L = s.H = 8; s.m = 1.; s.t = TEINTES; s.e = 1.6; s.pt = lambda P: np.array([P[0], P[1]], float); s.prof = lambda P: float(P[2]); s.s = _RIEN; s.c = _RIEN.getCanvas(); s.tubes = []; s.couleurs = []; s.coussins = []; s.cables = []; s.disques = []
    def tube(s, P, Q, r, c, reflet=True, bouts=True): s.tubes.append((np.array(P, float), np.array(Q, float), r)); s.couleurs.append(c)
    def cable(s, pts, *a, **k): s.cables.append([np.array(P, float) for P in pts])
    def coussin(s, c, ax, ay, az, dim, *a, **k): s.coussins.append((np.array(c, float), [unit(np.array(x, float)) for x in (ax, ay, az)], dim))
    def disque(s, c, axe, r, *a, **k): s.disques.append((np.array(c, float), r))
    def boite(s, *a, **k): pass
    forme = boite
OLYMPIQUE = .675; MANCHON = 1.02      # une vraie barre : 1,31 m entre les deux premiers disques, des bouts qui dépassent (1,10 m ; un peu moins, pour le cadre)
def vraie_barre(l, disques, demi, longue=False):
    """Les disques à leur vraie place. Barre longue (grands disques, ou `longue` : celle d'une Smith, dont les disques sont toujours dehors) : 1,31 m entre eux. Petite barre : au moins 19 cm de barre nue entre chaque poing et son disque. l : la demi-distance des mains."""
    if longue: disques = tuple((a, max(r, .15)) for a, r in disques)
    x = max(OLYMPIQUE, l + .19) if disques[0][1] > .12 else max(disques[0][0], l + .24); d = x - disques[0][0]
    return tuple((a + d, r) for a, r in disques), max(MANCHON, x + .16) if disques[0][1] > .12 else demi + d
def barre_libre(p, E, loin, milieu, pres, disques=((.545, .21), (.592, .21)), demi=.70, ep=.040, devant=False, ez=False):
    """Une barre chargée dans les deux poings : le côté loin de l'œil, entre les mains, le côté proche, chacun sur son calque. `devant` : le côté proche passe devant la main (vue de trois quarts dos : le disque la cache)."""
    g0, g1 = p.prise[D][0], p.prise[G][0]; u = unit(g1 - g0); c = (g0 + g1) / 2; disques, demi = vraie_barre(np.linalg.norm(g1 - g0) / 2, disques, demi, E.get("longue", False)); ez = ez or E.get("ez", False)
    if not devant and getattr(pres, "dessus", None) is not None:
        o, g = (-u, g0) if E["pres"] == D else (u, g1); k = c + o * disques[0][0]
        if pres.prof(k) > pres.prof(g) + .05 and np.linalg.norm(np.subtract(pres.pt(k), pres.pt(g))) < (disques[0][1] + .03) * pres.m: pres, devant = pres.dessus, True
    l = np.linalg.norm(g1 - g0) / 2; u = p.lat * np.sign(u @ p.lat) if l < .21 and getattr(p, "lat", None) is not None and abs(u @ p.lat) > .8 else u      # mains serrées : la barre reste droite, même si un poing dessiné est un peu plus haut
    r = .0140; a = milieu.t["acier"]; s = -1 if E["pres"] == D else 1
    def cote(t, o, main=.0):      # o : vers le dehors ; la face visible des disques est celle du dehors si elle regarde l'œil
        ext = [lambda: t.tube(c + o * (disques[0][0] - .03), c + o * demi, .020, a)]; x = [(lambda q: (lambda: t.disque(c + o * q[0], o, q[1], ep, t.t["poids"], trou=False)))(q) for q in disques]; inte = [lambda: t.tube(c + o * (l + main if main else l * .9), c + o * (disques[0][0] - .02), r, a, bouts=False), lambda: t.tube(c + o * (disques[0][0] - .045), c + o * (disques[0][0] - .02), .026, a)]
        for z in (inte + x + [lambda: t.tube(c + o * (disques[-1][0] + ep / 2), c + o * demi, .020, a)] if t.prof(c + o) > t.prof(c) else ext + x[::-1] + inte): z()
    cote(loin, -u * s)
    if ez:      # la barre EZ : coudée entre les mains et sous elles, dans le plan qui coupe l'avant-bras
        n = unit(p.prise[D][3] + p.prise[G][3]); n = unit(n - (n @ u) * u); h = .030; X = [-l - .10, -l - .055, -l + .045, -.030, .030, l - .045, l + .055, l + .10]; Y = [0, h, -h, h, h, -h, h, 0]; K = [c + u * x + n * y for x, y in zip(X, Y)]
        for i, (a0, a1) in enumerate(zip(K, K[1:])): (milieu if i in (2, 3, 4) else loin if (i < 2) == (s > 0) else pres).tube(a0, a1, r, a)
    else: milieu.tube(c - u * l, c + u * l, r, a, bouts=False)
    milieu.tube(c + u * s * l, c + u * s * (l + .06), r, a, bouts=False) if devant else None; cote(pres, u * s, .058 if devant else .0)
def haltere(prise, m, d, r=.064):
    """Un haltère dans un poing : le bout tourné vers l'œil passe devant la main (d), l'autre derrière (m)."""
    g, l, a, n = prise; l = l if m.prof(g + l) > m.prof(g) else -l; P = m.t["poids"]
    m.disque(g - l * .143, l, r * .70, .024, P, trou=False); m.disque(g - l * .103, l, r, .056, P, trou=False); m.tube(g - l * .08, g + l * .08, .0135, m.t["acier"], bouts=False)
    d.disque(g + l * .103, l, r, .056, P, trou=False); d.disque(g + l * .143, l, r * .70, .024, P)
def halteres(f, d, m, p, q, E, cache=False):
    """Les deux ; `cache` : celui du bras loin de l'œil passe derrière le corps tant qu'il pend."""
    i = E["pres"]; loin = 1 - i; z = p.prise[loin][0]; bas = cache and z[2] < .16; haltere(p.prise[loin], f if bas else m, f if bas else d); haltere(p.prise[i], m, d)
def tapis(f, z0, z1, l=.36): f.boite(V(0, .010, (z0 + z1) / 2), GA, AVANT, HAUT, (l, abs(z1 - z0) / 2, .010), f.t["cadre2"])

# ---------------------------------------------------------------- les 24 grands classiques
def squat(f, d, m, p, q, E): barre_libre(p, E, f, f, m)
def chandelles(f, i=0., x=.47):
    """Les deux montants d'un banc de développé, avec leurs crochets : la barre s'y repose entre deux séries. i : l'inclinaison du banc."""
    z, y = (-.80, 1.30) if i > 5 else (-.92, .90) if i < 0 else (-.80, 1.00); f.tube(V(-x, .035, z), V(x, .035, z), .028, f.t["cadre2"]); f.tube(V(0, .09, -.56), V(0, .045, z), .024, f.t["cadre2"])
    for s in sorted((-1, 1), key=lambda s: f.prof(V(s * x, 1, z))): f.tube(V(s * x, 0, z), V(s * x, y + .20, z), .028, f.t["cadre"]); f.tube(V(s * x, y, z), V(s * x, y, z + .090), .015, f.t["cadre2"]); f.tube(V(s * x, y, z + .090), V(s * x, y + .050, z + .098), .012, f.t["cadre2"])
def developpe_barre(f, d, m, p, q, E): chandelles(f); developpe_couche(f, d, m, p, q, E); barre_libre(p, E, f, m, d, ((.560, .135), (.604, .135)), .70)
def souleve(f, d, m, p, q, E): barre_libre(p, E, f, f, m, ((.530, .205), (.576, .205)), .68)
def rowing_barre(f, d, m, p, q, E): barre_libre(p, E, f, f, m, ((.540, .165), (.584, .165)), .68)
def militaire(f, d, m, p, q, E): barre_libre(p, E, m, m, d, ((.545, .165), (.588, .165)), .68)
def curl_barre(f, d, m, p, q, E): barre_libre(p, E, m, m, d, ((.440, .110), (.480, .110)), .56, .034)
def traction(f, d, m, p, q, E): barre_fixe(f, d, m, p, q, E)
def dips(f, d, m, p, q, E):
    y = 1.12
    for s in (-1, 1): f.tube(V(s * .275, 0, .66), V(s * .275, 1.46, .66), .032, f.t["cadre"], bouts=False); f.tube(V(s * .275, .03, .92), V(s * .275, .03, .10), .028, f.t["cadre2"])
    for h in (.36, 1.46): f.tube(V(-.30, h, .66), V(.30, h, .66), .026, f.t["cadre2"])
    f.coussin(V(0, 1.30, .60), GA, HAUT, AVANT, (.16, .15, .034))
    for i, s in ((D, -1), (G, 1)):
        g = p.prise[i][0]; t = m if i == E["pres"] else f; x = V(s * .275, y, .66); t.tube(x, V(g[0], g[1], .12), .0215, t.t["cadre"]); t.tube(V(g[0], g[1], .12), V(g[0], g[1], -.13), .0185, t.t["poids"])
def presse_cuisses(f, d, m, p, q, E):
    a = math.radians(38); dos, dev = HAUT * math.sin(a) - AVANT * math.cos(a), HAUT * math.cos(a) + AVANT * math.sin(a); b = V(0, .44, 0); w = math.radians(47); u = unit(HAUT * math.sin(w) + AVANT * math.cos(w)); t = unit(HAUT * math.cos(w) - AVANT * math.sin(w))
    c = (p.J[10] + p.J[13]) / 2 + u * .088 + t * .055; r0, r1 = b + u * .30 - t * .235, b + u * 1.20 - t * .235; i = E["pres"]; s = 1 if i == G else -1
    f.tube(V(0, .04, -.62), V(0, .04, 1.02), .032, f.t["cadre2"]); [f.tube(V(-.30, .04, z), V(.30, .04, z), .028, f.t["cadre2"]) for z in (-.60, 1.0)]
    f.tube(V(0, .05, -.56), b + dos * .60 - dev * .19, .026, f.t["cadre"]); f.tube(V(0, .05, -.10), b - dos * .15 - dev * .02, .028, f.t["cadre"])
    f.coussin(b + dos * .36 - dev * .150, GA, dos, dev, (.18, .38, .040)); f.coussin(b - dos * .125 + dev * .02, GA, dev, dos, (.18, .15, .036))
    for k in (-s, s): X = GA * k * .25; f.tube(V(k * .25, .05, 1.0), r1 + X, .026, f.t["cadre"]); f.tube(r0 + X, r1 + X, .024, f.t["acier"])
    f.disque(c - t * .22 - GA * s * .34 + u * .03, GA, .15, .05, f.t["poids"]); f.boite(c, GA, t, u, (.29, .215, .018), f.t["cadre"]); f.tube(c - t * .22 - GA * .36 + u * .03, c - t * .22 + GA * .36 + u * .03, .020, f.t["acier"]); f.disque(c - t * .22 + GA * s * .34 + u * .03, GA, .15, .05, f.t["poids"])
    for j in (D, G): g, l, a_, n = p.prise[j]; T = m if j == i else f; k = -1 if j == D else 1; T.tube(V(k * .20, .34, g[2] + .02), g - l * .055, .015, T.t["cadre"]); T.tube(g - l * .058, g + l * .058, .0165, T.t["poids"])
def hip_thrust(f, d, m, p, q, E):
    for s in (-1, 1): f.tube(V(s * .36, .36, -.45), V(s * .36, .04, -.45), .026, f.t["cadre"]); f.tube(V(s * .36, .03, -.62), V(s * .36, .03, -.28), .026, f.t["cadre2"])
    f.coussin(V(0, .378, -.455), GA, AVANT, HAUT, (.50, .145, .038)); barre_libre(p, E, f, m, d, ((.560, .135), (.604, .135)), .70)
def rowing_assis(f, d, m, p, q, E):
    g = [p.prise[i][0] for i in (D, G)]; c0 = (g[0] + g[1]) / 2; P0 = V(0, .62, 1.18); K = c0 + unit(P0 - c0) * .15; c = _course(P0, K, E, "c"); colonne(f, 0, 1.36, c, haut=1.60, pile=(.26, .92)); f.tube(V(0, .62, 1.34), P0, .020, f.t["cadre2"]); poulie(f, P0); f.cable([K, P0])
    for i in (D, G): h, l, a, n = p.prise[i]; t = m if i == E["pres"] else f; t.tube(h + l * .058, K, .0085, t.t["acier"], reflet=False); t.tube(h - l * .058, K, .0085, t.t["acier"], reflet=False); t.tube(h - l * .060, h + l * .060, .0155, t.t["poids"])
    f.disque(K, GA, .015, .014, f.t["acier"], trou=False)
    f.tube(V(0, .07, 1.36), V(0, .07, -.20), .032, f.t["cadre2"]); pieds(f, (-.12,), .34); f.boite(V(0, .39, .93), GA, unit(V(0, .92, .38)), unit(V(0, .38, -.92)), (.27, .17, .012), f.t["cadre"]); f.tube(V(0, .09, .98), V(0, .34, .95), .026, f.t["cadre"]); f.coussin(V(0, .385, .10), GA, AVANT, HAUT, (.155, .34, .038))
def developpe_epaules(f, d, m, p, q, E):
    a = math.radians(8); dos, dev = HAUT * math.cos(a) - AVANT * math.sin(a), AVANT * math.cos(a) + HAUT * math.sin(a); b = V(0, .50, 0)
    f.tube(V(0, .10, .20), V(0, .10, -.42), .026, f.t["cadre2"]); pieds(f, (.16, -.42), .10); f.tube(V(0, .10, .05), V(0, .36, .05), .030, f.t["cadre"]); f.tube(V(0, .12, -.36), b + dos * .30 - dev * .19, .024, f.t["cadre"]); f.coussin(b + dos * .34 - dev * .150, GA, dos, dev, (.145, .33, .036)); f.coussin(V(0, .50 - .150, .08), GA, AVANT, HAUT, (.16, .19, .036)); halteres(f, d, m, p, q, E)
def elevation(f, d, m, p, q, E): halteres(f, d, m, p, q, E, True)
def kickback(f, d, m, p, q, E):
    P0 = V(.24, .30, .74); K = etrier(m, p.prise[G], P0); c = _course(P0, K, E, "c"); colonne(f, .12, 1.04, c, haut=1.86); f.tube(V(.24, .30, 1.0), P0, .020, f.t["cadre2"]); poulie(f, P0); m.cable([K, P0])
def fente_halteres(f, d, m, p, q, E): i = E["pres"]; haltere(p.prise[1 - i], f, f); haltere(p.prise[i], m, d)
def fente_bulgare(f, d, m, p, q, E):
    for s in (-1, 1): f.tube(V(s * .32, .37, -.66), V(s * .32, .04, -.66), .026, f.t["cadre"]); f.tube(V(s * .32, .03, -.82), V(s * .32, .03, -.50), .026, f.t["cadre2"])
    f.coussin(V(0, .378, -.66), GA, AVANT, HAUT, (.42, .150, .038))
def _machine_jambes(f, d, m, p, q, E, penche, course):
    y = .64; a = math.radians(-penche); dos, dev = HAUT * math.cos(a) - AVANT * math.sin(a), AVANT * math.cos(a) + HAUT * math.sin(a); b = V(0, y, 0); i = E["pres"]
    colonne(f, 0, -.66, course, haut=1.52, pile=(.20, .92)); f.tube(V(0, .04, -.60), V(0, .04, .52), .032, f.t["cadre2"]); f.tube(V(-.30, .04, .50), V(.30, .04, .50), .028, f.t["cadre2"]); f.tube(V(0, .05, .08), V(0, .50, .08), .034, f.t["cadre"]); f.tube(V(0, .50, -.20), V(0, 1.10, -.36), .028, f.t["cadre"])
    f.coussin(b + dos * .36 - dev * .150, GA, dos, dev, (.165, .34, .038)); f.coussin(V(0, y - .125, .13), GA, AVANT, HAUT, (.20, .23, .040))
    for j in (D, G): g, l, a_, n = p.prise[j]; t = m if j == i else f; k = -1 if j == D else 1; t.tube(V(k * .20, y - .16, g[2] + .02), V(g[0], g[1] - .05, g[2] + .015), .015, t.t["cadre"]); t.tube(g - l * .058, g + l * .058, .0165, t.t["poids"])
    ge = (p.J[9] + p.J[12]) / 2; ch = (p.J[10] + p.J[13]) / 2; u = unit(ch - ge); v = unit(np.cross(GA, u)); v = v if v @ (AVANT + HAUT) > 0 else -v; return ge, ch, u, v, i
def extension_jambes(f, d, m, p, q, E):
    ge, ch, u, v, i = _machine_jambes(f, d, m, p, q, E, -14, .24 * q); piv = V(0, ge[1] - .02, ge[2] - .02); r = ch - u * .055 + v * .085; s = 1 if i == G else -1
    f.tube(piv - v * .10, r - v * .17, .022, f.t["cadre"]); f.tube(r - v * .17, r - GA * s * .20, .018, f.t["cadre2"]); m.tube(r - GA * .185, r + GA * .185, .046, m.t["coussin"])
def curl_jambes(f, d, m, p, q, E):
    ge, ch, u, v, i = _machine_jambes(f, d, m, p, q, E, -16, .24 * q); piv = V(0, ge[1] - .02, ge[2] - .02); r = ch - u * .045 - v * .090; s = 1 if i == G else -1
    f.tube(V(-s * .25, piv[1], piv[2]), r - GA * s * .25, .022, f.t["cadre"]); f.disque(V(-s * .25, piv[1], piv[2]), GA, .06, .04, f.t["poids"]); f.tube(r - GA * .22, r + GA * .20, .046, f.t["coussin"])
    f.tube(V(0, .50, .50), V(0, ge[1] + .12, .40), .022, f.t["cadre"]); f.coussin(V(0, ge[1] + .118, .33), GA, AVANT, HAUT, (.21, .065, .045))
def marche(f, d, m, p, q, E): f.boite(V(0, .080, .215), GA, HAUT, AVANT, (.30, .080, .115), f.t["cadre2"]); f.boite(V(0, .166, .215), GA, HAUT, AVANT, (.30, .006, .115), f.t["coussin"])
def pompe(f, d, m, p, q, E): tapis(f, -.16, 1.52, .33)
def planche(f, d, m, p, q, E): tapis(f, -.16, 1.68, .30)
def crunch(f, d, m, p, q, E): tapis(f, -1.02, .60, .34)

def avec_halteres(banc_):
    """Le banc, et les deux haltères dans ses mains."""
    return lambda f, d, m, p, q, E: (banc_(f, d, m, p, q, E), halteres(f, d, m, p, q, E))
MATERIEL = {"curl-corde": curl_corde, "pousse-corde": pousse_corde, "nuque-corde": nuque_corde, "ecarte-poulie": ecarte_poulie, "rotation-basse": rotation_basse, "rotation-haute": rotation_haute,
            "developpe-couche": avec_halteres(developpe_couche), "developpe-incline": avec_halteres(developpe_incline), "presse-pecs": presse_pecs, "presse-triceps": presse_triceps, "curl-pupitre": curl_pupitre,
            "retractions": barre_fixe, "tractions": barre_fixe, "rowing-t": rowing_t, "tirage-vertical": tirage_vertical, "tirage-une-main": tirage_une_main,
            "squat": squat, "developpe-barre": developpe_barre, "souleve-terre": souleve, "souleve-roumain": souleve, "rowing-barre": rowing_barre, "militaire": militaire, "curl-barre": curl_barre, "traction": traction, "dips": dips,
            "presse-cuisses": presse_cuisses, "hip-thrust": hip_thrust, "rowing-assis": rowing_assis, "developpe-epaules": developpe_epaules, "elevation-laterale": elevation, "curl-marteau": elevation, "kickback": kickback,
            "fente-halteres": fente_halteres, "fente-bulgare": fente_bulgare, "extension-jambes": extension_jambes, "curl-jambes": curl_jambes, "mollets": marche, "pompe": pompe, "planche": planche, "crunch": crunch}
# Ce que la scène montre (mètres, dans la vue : gauche, droite, bas, haut), plus large que l'image du bonhomme pour laisser voir la machine.
SCENES = {"curl-corde": (-.47, .97, .755, 1.955), "pousse-corde": (-.48, 1.05, .74, 2.20), "nuque-corde": (-.62, 1.00, .74, 2.28), "ecarte-poulie": (-.82, 1.08, .70, 2.02), "rotation-basse": (-.98, .66, .74, 2.00), "rotation-haute": (-.66, .98, .74, 2.12),
          "developpe-couche": (-.86, .86, -.225, 1.33), "developpe-incline": (-.88, .92, -.215, 1.64), "presse-pecs": (-.88, .90, -.185, 1.68), "presse-triceps": (-1.14, .60, -.175, 1.54), "curl-pupitre": (-1.02, .50, -.155, 1.50),
          "retractions": (-.80, .84, .92, 2.40), "tractions": (-.80, .84, .92, 2.56), "rowing-t": (-.84, 1.14, -.08, 1.54), "tirage-vertical": (-.88, .72, .27, 2.20), "tirage-une-main": (-1.38, .60, -.06, 1.68),
          "squat": (-.80, .80, -.13, 1.96), "developpe-barre": (-.88, 1.04, -.27, 1.48), "souleve-terre": (-.90, .82, -.27, 1.93), "souleve-roumain": (-.88, .82, -.14, 1.93), "rowing-barre": (-.88, .72, -.10, 1.62), "militaire": (-.80, .86, .74, 2.42),
          "curl-barre": (-.62, .86, .74, 1.96), "traction": (-.80, .80, .92, 2.56), "dips": (-.94, .66, .10, 2.20), "presse-cuisses": (-1.24, .76, -.20, 1.66), "hip-thrust": (-.86, 1.06, -.08, 1.02), "rowing-assis": (-1.38, .60, -.06, 1.68),
          "developpe-epaules": (-.78, .78, -.23, 1.86), "elevation-laterale": (-1.06, 1.06, .74, 1.96), "curl-marteau": (-.60, .78, .74, 1.96), "kickback": (-1.22, .72, -.10, 1.94), "fente-halteres": (-.80, .84, -.14, 1.80), "fente-bulgare": (-.76, .96, -.14, 1.84),
          "extension-jambes": (-1.06, .88, -.14, 1.66), "curl-jambes": (-1.06, .88, -.14, 1.66), "mollets": (-.78, .78, -.10, 2.10), "pompe": (-1.84, .42, -.38, .92), "planche": (-2.06, .40, -.26, .70), "crunch": (-.96, 1.16, -.26, .86)}
# Le bas d'une image coupée aux hanches se fond dans la couleur de l'écran, sur cette hauteur (mètres) ; moins quand une main descend jusque-là.
FONDU = {"ecarte-poulie": .07, "rotation-basse": .10, "curl-barre": .06, "curl-marteau": .06, "elevation-laterale": .06}
# Couper la scène plus haut que l'image du bonhomme : à la taille quand tout se passe au-dessus de la tête (mètres).
BAS_SCENE = {"nuque-corde": 1.0, "rotation-basse": .92, "tirage-vertical": .27}
# Les machines à deux leviers : le poing proche se referme sur le sien, l'autre est derrière.
POING_PROCHE = {"presse-triceps", "dips", "presse-cuisses", "extension-jambes", "curl-jambes"}
