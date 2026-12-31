# Une main qui ne tient rien n'est pas un poing : elle s'ouvre. À plat au sol ou contre un mur, souple ailleurs (sur la hanche, à la tempe, le long du corps).
import re, copy, math, numpy as np, materiel as mt
from exos import unit, HAUT, BAS, D, G
# ce qu'elle serre n'est pas un tube (anneau, bord d'une table, pied, genou, sac…), ou c'est bien un poing (boxe, course, gainage sur les avant-bras)
SERRE = re.compile(r"\brings?\b(?! pike)|(front|back) lever|inverted|trap bar|bike|cycling|prowler|sled|dragon|leg raise.*bench|bench.*leg raise|^log |zercher|happy baby|foot hold|butterfly|forward fold|half frog|quad(riceps)? stretch|couch stretch|knee to chest|(machine|donkey) calf|figure 4|harness|barbell (hack|standing twist)|seated barbell|muscle.?up|pull around|captain|landmine (twist|viking|squat)|two-arm landmine|tire|cable twist|woodchop|reverse hyper|(rope|stair) climb|treadmill"
                   r"|punch|boxing|knuckle|jogging|running|sprint|rucking|knee tap|high knees|butt kicks|skater jump|shuffle|elliptical|^(weighted |kneeling )?plank$|plank hip dips|saw plank|dumbbell side bridge")
MUR = re.compile(r"\bwall\b|doorway")
def main_souple(w, a, n, l, k, pli=0.):
    """21 points d'une main ouverte ; pli : de combien chaque articulation se plie vers la paume, en degrés (0 : à plat)."""
    P = [(0., 0., 0.)]; B = ((.030, .088, (.034, .023, .018)), (.010, .092, (.040, .025, .019)), (-.010, .088, (.037, .023, .017)), (-.029, .080, (.026, .016, .014)))
    for f, (x, y) in enumerate(((.020, .028), (.045, .048), (.066, .062), (.082, .072))): P.append((x, y, .006 * f * pli / 14))
    for y, x, O in B:
        z, t = 0., 0.; P.append((x, y, z))
        for o in O: t += math.radians(pli); x += o * math.cos(t); z += o * math.sin(t); P.append((x, y, z))
    return np.array([w + k * (a * x + l * y + n * (z + .008)) for x, y, z in P])
def prises(p, r):
    """Quelles mains tiennent quelque chose : une barre, une poignée, le bord d'un poids ou d'un ballon."""
    R = []
    for i in (D, G):
        g = p.prise[i][0]; t = any(np.linalg.norm(g - C) < ray + .06 for C, ray in r.disques)
        for P, Q, ray in r.tubes:
            L = float(np.linalg.norm(Q - P))
            if t or L < .02 or ray > .045: continue
            w = (Q - P) / L; z = min(L, max(0., float((g - P) @ w))); t = np.linalg.norm(g - P - w * z) < .055
        R.append(bool(t))
    return R
def au_sol(p, i):
    """Où pointent les doigts d'une main posée au sol."""
    plat = lambda v: v * np.array([1., 0, 1.]); v = plat(p.J[4 + 3 * i] - p.J[2 + 3 * i]); d = plat(p.dos)
    if p.dos[1] < -.75: return unit(-plat(p.dev))      # la tête en bas
    if p.dev[1] > -.35 and np.linalg.norm(v) > .10: return unit(v)      # assis ou sur le dos : dans le prolongement du bras
    return unit(d) if np.linalg.norm(d) > .15 else unit(plat(p.dev))
def ouvrir(geste, mat, nom, c):
    """Le même geste, ses mains libres ouvertes. nom : en anglais, comme dans la bibliothèque."""
    nom = nom.lower()
    if SERRE.search(nom): return geste
    tient = [False, False]; fait = [False, False]
    for q in (0, .25, .5, .75, 1):
        p = geste(c, q); r = mt.Releve(); mat(r, r, r, p, q, {"pres": 0}); t = prises(p, r); tient = [a or b for a, b in zip(tient, t)]; fait = [a or b for a, b in zip(fait, getattr(p, "plates", (False, False)))]
    L = [i for i in (D, G) if not tient[i] and not fait[i]]
    if not L: return geste
    mur = bool(MUR.search(nom))
    def h(c, q):
        p = copy.copy(geste(c, q)); p.M, p.prise = list(p.M), list(p.prise); pl, so = list(getattr(p, "plates", (False, False))), [False, False]
        for i in L:
            g, t, a, n = p.prise[i]; w = p.J[4 + 3 * i]; s = min(1., max(0., (.21 - w[1]) / .07))
            if s > 0:
                d = au_sol(p, i); b = min(.75, max(0., (w[1] - .020) / .165)); d = d * math.sqrt(1 - b * b) - HAUT * b; a = unit(a * (1 - s) + d * s); m = unit(BAS - (BAS @ a) * a); n = unit(n * (1 - s) + m * s)
            n = unit(n - (n @ a) * a); l = np.cross(a, n) * (1 if i == D else -1); p.M[i] = main_souple(w, a, n, l, c.k, 0. if mur else 13. * (1 - s)); p.prise[i] = (w + c.k * (a * .076 + n * .030), l, a, n); pl[i] = True; so[i] = s < .5 and not mur
        p.plates, p.souples = tuple(pl), tuple(so); return p
    return h
