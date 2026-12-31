# Les muscles qui travaillent, posés en couleur sur le mannequin du croquis : l'IA voit où ils sont, puis les dessine à sa façon (sans ça, elle en oublie).
import math, numpy as np, skia
from exos import unit, D, G, _tourner
FORT, DOUX = (235, 122, 95), (244, 187, 164)      # celles du personnage de référence (corps_encre)
BRAS, AVANT_BRAS, CUISSE, JAMBE, TRONC = range(5)
def _perp(v, u): return v - (v @ u) * u
def _cote(v, u, sinon):
    """Une direction en travers de l'axe u ; quand elle se voit mal (membre tendu), l'autre prend le relais."""
    a = _perp(v, u); n = np.linalg.norm(a); k = min(1., n / .25); b = _perp(sinon, u); return unit(a / max(n, 1e-6) * k + unit(b if np.linalg.norm(b) > 1e-3 else np.cross(u, [.3, .5, .8])) * (1 - k) + 1e-6)
def _peau(t, grille, col):
    """Une nappe de points sur le corps (position, normale) : seule la partie tournée vers nous se peint."""
    c = skia.Path(); n, m = len(grille), len(grille[0]); X = [[np.asarray(t.pt(P), float) for P, _ in l] for l in grille]; V = [[t.prof(P + N * .02) > t.prof(P) + .0015 for P, N in l] for l in grille]
    for i in range(n - 1):
        for j in range(m - 1):
            if V[i][j] and V[i + 1][j] and V[i][j + 1] and V[i + 1][j + 1]:
                q = [X[i][j], X[i + 1][j], X[i + 1][j + 1], X[i][j + 1]]; aire = sum(q[k][0] * q[(k + 1) % 4][1] - q[(k + 1) % 4][0] * q[k][1] for k in range(4)); q = q if aire > 0 else q[::-1]; c.addPoly([skia.Point(*map(float, z)) for z in q], True)
    p = t.plein(col); t.c.drawPath(c, p); b = t.trait(1, col); b.setStrokeWidth(1.2); t.c.drawPath(c, b)      # un trait de la même couleur ferme les joints
def _membre(t, A, B, ra, rb, face, s0, s1, large, col, pointe=0.):
    """Une tache sur un membre, du côté `face`, entre s0 et s1 de sa longueur, large de ± `large` degrés ; pointe : de combien elle se resserre en bas."""
    u = unit(B - A); f = unit(_perp(face, u)); g = np.cross(u, f); S = np.linspace(s0, s1, 15); Z = np.linspace(-1, 1, 15); L = []
    for s in S: x = (s - s0) / (s1 - s0) * 2 - 1; a = math.radians(large) * math.sqrt(max(.04, 1 - abs(x) ** 3)) * (1 - pointe * (x + 1) / 2); C = A + (B - A) * s; r = ra + (rb - ra) * min(1., max(0., s)); L.append([(lambda n: (C + n * r * .97, n))(f * math.cos(a * z) + g * math.sin(a * z)) for z in Z])
    _peau(t, L, col)
def _tronc(t, p, sens, h0, h1, centre, large, col, forme=None):
    """Une tache sur le buste : devant (1) ou dans le dos (-1), de h0 à h1 (0 : le bassin, 1 : la nuque), centrée à `centre` degrés du milieu."""
    b = (p.J[8] + p.J[11]) / 2; ne = p.J[1]; H = np.linspace(h0, h1, 17); Z = np.linspace(-1, 1, 17); L = []
    for h in H:
        x = (h - h0) / (h1 - h0) * 2 - 1; a = large * math.sqrt(max(.05, 1 - abs(x) ** 4)) * (forme((x + 1) / 2) if forme else 1.); w, d = np.interp(h, (0, .3, .7, .95), (.172, .160, .195, .215)), np.interp(h, (0, .3, .7, .95), (.098, .100, .115, .100)); c = b + (ne - b) * h; l = []
        for z in Z: q = math.radians(centre + a * z); n = unit(p.lat * math.sin(q) / w + p.dev * sens * math.cos(q) / d); l.append((c + p.lat * w * math.sin(q) + p.dev * sens * d * math.cos(q), n))
        L.append(l)
    _peau(t, L, col)
def _boule(t, o, r, k, large, col, sauf=None):
    """Une calotte de ± `large` degrés autour de la direction k."""
    k = unit(k); g = unit(np.cross(k, [.31, .52, .79])); h = np.cross(k, g); f = lambda n: (o + n * r, n)
    _peau(t, [[f(unit(k * math.cos(a) + (g * math.cos(w) + h * math.sin(w)) * math.sin(a))) for w in np.linspace(0, 2 * math.pi, 25)] for a in np.linspace(.03, math.radians(large), 9)], col)
MEMES = ({"upper-back", "omoplate", "lower-back", "trapezius"}, {"calves", "tibialis"})      # une même région de la bibliothèque : la partie choisie par la règle est la bonne
FORTS = {"quadriceps", "chest", "gluteal"}      # ceux qui restent forts à côté du principal quand la règle les a choisis : les cuisses d'un soulevé de terre vu de face
def tous(e, l, noms):
    """Les muscles du croquis : le principal de la bibliothèque toujours, même quand le personnage de référence, vu de l'autre côté, ne peut pas le montrer. l : sa ligne ; noms : bibliothèque -> dessin."""
    mu = dict(e["muscles"]); p = noms.get(l[3]) if len(l) > 4 else None
    if p and mu.get(p) != 1 and not any(v == 1 and {m, p} <= g for m, v in mu.items() for g in MEMES): mu = {p: 1, **{m: v if m in FORTS and not e.get("auto") else 0 for m, v in mu.items() if m != p}}
    return mu
def _fesse(t, p, i, col):
    X = p.lat * (-1 if i == D else 1); ha, ge = p.J[8 + 3 * i], p.J[9 + 3 * i]; u = unit(ge - ha); dr = _tourner(-p.dos, u, p.dev); f = unit(_perp(dr, u)); _boule(t, ha + X * .004, .101, -p.dev * .8 - f * .5 + X * .25, 84, col); _boule(t, ha + X * .006 + p.dos * .015, .100, X * .86 - p.dev * .34 + p.dos * .36, 46, col)      # le grand fessier derrière, le moyen sur le côté de la hanche
def _epaule(t, p, i, col):
    X = p.lat * (-1 if i == D else 1); u = unit(p.J[3 + 3 * i] - p.J[2 + 3 * i]); _boule(t, p.J[2 + 3 * i] + u * .012, .0625, X * .8 + p.dos * .35 + u * .25, 88, col)
def taches(t, p, mu, ou, i=None):
    """Les taches d'un morceau du corps (`ou`, côté i), à dessiner juste après lui."""
    if not mu: return
    J = p.J; col = lambda m: FORT if mu[m] else DOUX; X = p.lat * (-1 if i == D else 1)
    if ou in (BRAS, AVANT_BRAS):
        ep, co, po = J[2 + 3 * i], J[3 + 3 * i], J[4 + 3 * i]; u, v = unit(co - ep), unit(po - co); bi = _cote(v, u, _tourner(-p.dos, u, p.dev))
        if ou == AVANT_BRAS: "forearm" in mu and _membre(t, co, po, .044, .027, _cote(-u, v, bi), .04, .80, 178, col("forearm")); return
        if "biceps" in mu: _membre(t, ep, co, .058, .044, bi, .26, .95, 82, col("biceps"))
        if "triceps" in mu: _membre(t, ep, co, .058, .044, -bi + _perp(X, u) * (.0 if "biceps" in mu else .45), .16, .92, 92, col("triceps"))
        if "deltoids" in mu: _membre(t, ep - u * .035, co, .064, .046, X + p.dos * .3, .0, .46, 150, col("deltoids"), .75); _epaule(t, p, i, col("deltoids"))
    elif ou in (CUISSE, JAMBE):
        ha, ge, ch = J[8 + 3 * i], J[9 + 3 * i], J[10 + 3 * i]; to = unit(J[19 if i == D else 18] - ch); u, v = unit(ge - ha), unit(ch - ge); dr = _tourner(-p.dos, u, p.dev); f = _perp(to, u); dos_c = _cote(v, u, -(unit(f) if np.linalg.norm(f) > .45 and f @ dr > 0 else dr))
        if ou == JAMBE:
            av = _cote(to, v, -_cote(-u, v, dos_c)) if abs(float(u @ v)) > .97 else _cote(-(-u), v, to); av = _cote(to, v, av)
            if "calves" in mu: _membre(t, ge, ch, .056, .036, -av, .06, .64, 92, col("calves"), .3)
            if "tibialis" in mu: _membre(t, ge, ch, .056, .036, av, .10, .85, 55, col("tibialis"))
            return
        if "quadriceps" in mu: _membre(t, ha, ge, .088, .056, -dos_c, .12, .97, 92, col("quadriceps"))
        if "hamstring" in mu: _membre(t, ha, ge, .088, .056, dos_c, .24, .97, 84, col("hamstring"))
        if "adductors" in mu: _membre(t, ha, ge, .088, .056, -X, .06, .72, 62, col("adductors"), .5)
        if "gluteal" in mu: _fesse(t, p, i, col("gluteal"))
    elif ou == TRONC:
        for m, f in (("chest", lambda c: [_tronc(t, p, 1, .60, .93, s * 34, 31, c) for s in (-1, 1)]), ("abs", lambda c: _tronc(t, p, 1, .06, .60, 0, 34, c)), ("obliques", lambda c: [_tronc(t, p, 1, .08, .54, s * 66, 27, c) for s in (-1, 1)]),
                     ("upper-back", lambda c: [_tronc(t, p, -1, .30, .88, s * 47, 42, c, lambda x: .45 + .55 * min(1., x * 1.7)) for s in (-1, 1)]), ("omoplate", lambda c: [_tronc(t, p, -1, .60, .88, s * 40, 26, c) for s in (-1, 1)]),
                     ("lower-back", lambda c: _tronc(t, p, -1, .0, .38, 0, 36, c)), ("trapezius", lambda c: (_tronc(t, p, -1, .52, 1.02, 0, 52, c, lambda x: .16 + .84 * x), [_membre(t, J[1] + p.dos * .050 + p.lat * s * .040, (J[2] if s < 0 else J[5]) * .72 + J[1] * .28 + p.dos * .030, .034, .030, p.dos, .0, 1., 125, c) for s in (-1, 1)])),
                     ("gluteal", lambda c: [_fesse(t, p, i, c) for i in (D, G)]), ("deltoids", lambda c: [_epaule(t, p, i, c) for i in (D, G)])):
            if m in mu: f(col(m))
