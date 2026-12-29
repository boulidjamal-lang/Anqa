# Le corps de chaque geste est-il possible ? Les angles de toutes ses articulations, image par image, ses mains sur le matériel, ses pieds au sol, et ce qui
# traverse son corps. usage : verifier_corps.py <sortie.tsv> app <cles_app.txt> <dossier des poses> | regles [id…]
import sys, os, re, math, numpy as np
ICI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, ICI)
import exos, materiel as mt
from exos import HAUT, D, G, unit
deg = math.degrees; ang = lambda a, b: deg(math.acos(max(-1, min(1, float(a @ b)))))
def tourner(a, b, v):
    """La plus petite rotation qui mène a sur b, appliquée à v."""
    x = np.cross(a, b); c = float(a @ b)
    if c < -.9999: return -v
    return v + np.cross(x, v) + np.cross(x, np.cross(x, v)) / (1 + c)

def angles(p):
    """Les angles d'une pose, en degrés, par nom ; « d », « g » : le côté."""
    J, r = p.J, {}; up, fr = unit(p.dos), unit(p.dev)
    for i, S, c in ((D, -1, "d"), (G, 1, "g")):
        out = p.lat * S; ep, co, po = J[2 + 3 * i:5 + 3 * i]; ha, ge, ch = J[8 + 3 * i:11 + 3 * i]; hu, av = unit(co - ep), unit(po - co); cu, ti = unit(ge - ha), unit(ch - ge); g, t, a, n = p.prise[i]
        r["coude", c] = ang(hu, av); r["bras_leve", c] = ang(hu, -up); r["bras_arriere", c] = deg(math.asin(max(-1, min(1, -hu @ fr)))); r["bras_croise", c] = deg(math.asin(max(-1, min(1, -hu @ out))))
        if 40 < r["coude", c] < 165:      # presque tendu, le pli du coude ne se voit pas
            w = unit(av - (av @ hu) * hu); r0, o0 = tourner(-up, hu, fr), tourner(-up, hu, out); r["avant_bras_devant", c] = float(w @ fr)
            if r["bras_leve", c] < 130: r["bras_rot", c] = deg(math.atan2(w @ o0, w @ r0))
            f = unit(-hu + (hu @ av) * av); e = np.cross(av, f) * -S; r["main_tournee", c] = deg(math.atan2(t @ e, t @ f))
        # le poignet : de combien la main s'écarte de l'avant-bras, vers la paume ou le dos (+/-), vers le pouce ou l'auriculaire (+/-)
        be = ang(a, av); w = a - (a @ av) * av; w = unit(w) if np.linalg.norm(w) > 1e-6 else n; r["poignet_plie", c], r["poignet_cote", c] = be * float(w @ tourner(a, av, n)), be * float(w @ tourner(a, av, t))
        r["hanche", c] = deg(math.atan2(cu @ fr, -(cu @ up))); r["ecart", c] = deg(math.asin(max(-1, min(1, cu @ out)))); r["genou", c] = ang(cu, ti)
        if r["genou", c] > 20: w = unit(ti - (ti @ cu) * cu); r["cuisse_rot", c] = deg(math.atan2(w @ tourner(-up, cu, out), w @ tourner(-up, cu, -fr)))
        pi = J[19 if i == D else 18] - ch; r["cheville", c] = ang(ti, unit(pi))
        if r["genou", c] > 20: k = unit(np.cross(ti, cu)); r["pied_tourne", c] = deg(math.asin(max(-1, min(1, unit(pi) @ k))))
        elif abs(ti @ unit(fr)) < .8: k = unit(np.cross(ti, fr)); r["pied_tourne", c] = deg(math.asin(max(-1, min(1, unit(pi) @ k))))
    hh = unit((J[16] + J[17]) / 2 - p.tete); r["cou", ""] = deg(math.atan2(hh @ fr, hh @ up)); r["regard", ""] = deg(math.atan2(p.regard @ p.lat, p.regard @ fr))
    return r
# ce que le corps permet (degrés) : au-delà, on regarde
LIMITES = dict(coude=(-1, 150), bras_leve=(-1, 181), bras_arriere=(-91, 62), bras_croise=(-91, 52), bras_rot=(-102, 118), main_tournee=(-108, 108), poignet_plie=(-88, 65), poignet_cote=(-45, 30), hanche=(-42, 150), ecart=(-38, 72), genou=(-1, 156),
               cuisse_rot=(-75, 52), cheville=(10, 128), pied_tourne=(-48, 48), cou=(-65, 62), regard=(-80, 80))

class Espion(mt.Toile):
    """Une toile qui note les objets au lieu de les dessiner."""
    def __init__(s, nom, liste, pt, prof, m): super().__init__(8, 8, pt, prof, m, mt.TEINTES); s.nom, s.o = nom, liste
    def tube(s, P, Q, r, c, reflet=True, bouts=True): s.o.append(("tube", s.nom, np.array(P, float), np.array(Q, float), r, tuple(c)))
    def cable(s, pts, r=.0036): s.o.append(("cable", s.nom, [np.array(x, float) for x in pts]))
    def boite(s, c, ax, ay, az, dim, col, arrondi=0.): s.o.append(("boite", s.nom, np.array(c, float), unit(ax), unit(ay), unit(az), dim))
    def coussin(s, c, ax, ay, az, dim, col=None): s.o.append(("coussin", s.nom, np.array(c, float), unit(ax), unit(ay), unit(az), dim))
    def disque(s, c, axe, r, ep, col, trou=True): s.o.append(("disque", s.nom, np.array(c, float), unit(axe), r, ep))
def objets(nom, v, p, q, E):
    pt = lambda P: np.array(v.voir(P)[0][:2]); prof = lambda P: float(v.profondeur(P)[0]); L = []
    mt.MATERIEL[nom](*[Espion(k, L, pt, prof, v.e) for k in ("f", "d", "m")], p, q, E); return L
def seg(a, b, c, d):
    """La distance de deux segments, et où, sur le premier."""
    u, v, w = b - a, d - c, a - c; A, B, C, D_, E_ = u @ u, u @ v, v @ v, u @ w, v @ w; den = A * C - B * B; s = np.clip((B * E_ - C * D_) / den, 0, 1) if den > 1e-9 else 0.; t = np.clip((B * s + E_) / C, 0, 1) if C > 1e-9 else 0.; s = np.clip((B * t - D_) / A, 0, 1) if A > 1e-9 else 0.
    return float(np.linalg.norm(w + u * s - v * t)), float(s)
def chair(p):
    """Le corps en capsules : nom, bouts, rayon (m)."""
    J = p.J; ne, ba = J[1], (J[8] + J[11]) / 2; t = (J[16] + J[17]) / 2; R = [("tête", t, t + unit(p.regard) * .03, .095), ("cou", ne, p.tete, .052), ("buste", ba + (ne - ba) * .12, ba + (ne - ba) * .86, .105)]
    for i, c in ((D, "d"), (G, "g")): R += [("bras " + c, J[2 + 3 * i], J[3 + 3 * i], .042), ("avant-bras " + c, J[3 + 3 * i], J[4 + 3 * i], .034), ("cuisse " + c, J[8 + 3 * i] * .85 + J[9 + 3 * i] * .15, J[9 + 3 * i], .068), ("jambe " + c, J[9 + 3 * i], J[10 + 3 * i], .046)]
    return R
def mesurer(nom, v, poses, qs):
    """Tout ce qui sort des limites, pour un geste. -> {mesure: (de combien ça dépasse, valeur, image)}"""
    A, X, E = [], {}, {"pres": 0 if float(v.profondeur(np.array([-.3, 1, 0]))[0]) > float(v.profondeur(np.array([.3, 1, 0]))[0]) else 1}
    def noter(k, depasse, val, t):
        if depasse > 0 and depasse > X.get(k, (0,))[0]: X[k] = (round(float(depasse), 1), round(float(val), 1), t)
    for t, (p, q) in enumerate(zip(poses, qs)):
        a = angles(p); A.append(a)
        for (k, c), x in a.items(): lo, hi = LIMITES.get(k, (-1e9, 1e9)); noter(f"{k} {c}".strip(), max(lo - x, x - hi), x, t)
        for c in "dg":
            if a["bras_leve", c] > 140 and a.get(("avant_bras_devant", c), -1) > .5: noter("avant-bras devant, bras en l'air " + c, a["avant_bras_devant", c] * 10, a["bras_leve", c], t)
        bas = min(p.J[j][1] for j in (10, 13, 18, 19)); noter("pied sous le sol", (-.012 - bas) * 100, bas * 100, t); bas = min(p.J[j][1] for j in (0, 1, 2, 3, 5, 6, 8, 11, 9, 12)); noter("corps sous le sol", (.02 - bas) * 100, bas * 100, t)
        O = objets(nom, v, p, q, E); T = [o for o in O if o[0] == "tube"]; S = chair(p)
        for i, c in ((D, "d"), (G, "g")):
            g, l, a_, n = p.prise[i]; b = [(seg(o[2], o[3], g, g + 1e-4)[0], ang(unit(o[3] - o[2]), l)) for o in T if o[4] < .031 and np.linalg.norm(o[3] - o[2]) > .05]; b = [(x, min(y, 180 - y)) for x, y in b if x < .06]
            if b: x, y = min(b, key=lambda z: z[0] * 1000 + z[1]); noter("barre à côté de la main " + c, (x - .022) * 100, x * 100, t); noter("barre de travers dans la main " + c, y - 14, y, t)
        for o in T:
            if o[4] > .031 or np.linalg.norm(o[3] - o[2]) < .10: continue
            for m, a1, b1, r in S:
                x, s = seg(o[2], o[3], a1, b1); w = o[2] + (o[3] - o[2]) * s; main = min(np.linalg.norm(w - p.prise[i][0]) for i in (0, 1))
                if main < .12 and m.startswith(("avant", "bras")): continue
                noter(f"{'barre' if o[1] != 'f' else 'tube du fond'} dans {m}", (r - .02 - x) * 100, (r + o[4] - x) * 100, t)
        for o in O:
            if o[0] != "disque" or o[4] < .05: continue
            for m, a1, b1, r in S:
                k = max((a1 + (b1 - a1) * z for z in (0, .25, .5, .75, 1)), key=lambda P: min(r + o[5] / 2 - abs((P - o[2]) @ o[3]), o[4] + r * .5 - np.linalg.norm((P - o[2]) - ((P - o[2]) @ o[3]) * o[3])))
                e = min(r + o[5] / 2 - abs((k - o[2]) @ o[3]), o[4] + r * .5 - np.linalg.norm((k - o[2]) - ((k - o[2]) @ o[3]) * o[3])); noter(f"disque dans {m}", (e - .03) * 100, e * 100, t)
    # le mouvement : pas de saut, des os qui gardent leur longueur, un pied posé qui ne glisse pas
    J = np.stack([p.J for p in poses]); d = np.linalg.norm(np.diff(J, axis=0), axis=2)
    for a, b in ((2, 3), (3, 4), (5, 6), (6, 7), (8, 9), (9, 10), (11, 12), (12, 13)): l = np.linalg.norm(J[:, a] - J[:, b], axis=1); noter("os qui change de longueur", (l.max() - l.min()) * 100 - .6, (l.max() - l.min()) * 100, int(l.argmax()))
    for j in range(2, 14): m = np.median(d[:, j]); t = int(d[:, j].argmax()); noter("saut", (d[t, j] * 100 - max(5.5, 3.2 * m * 100)) * 28 / max(len(poses) - 1, 1) if len(poses) > 20 else 0, d[t, j] * 100, t)
    for j in (10, 13):
        if J[:, j, 1].max() < .10 and J[:, j, 1].min() > .05: g = np.linalg.norm(J[:, j, [0, 2]] - J[0, j, [0, 2]], axis=1); noter("pied posé qui glisse", (g.max() - .025) * 100, g.max() * 100, int(g.argmax()))
    return X, A

def calques(v, poses, qs, nom):
    """Ce qui est dessiné du mauvais côté du corps : un objet plus loin que lui posé par-dessus, ou plus près et caché derrière. -> {mesure: (part des images, part cachée, image)}"""
    E = {"pres": 0 if float(v.profondeur(np.array([-.3, 1, 0]))[0]) > float(v.profondeur(np.array([.3, 1, 0]))[0]) else 1}; voir = lambda P: np.array(v.voir(P)[0][:2]) / v.e; pr = lambda P: float(v.profondeur(P)[0]); N = {}
    for t in range(0, len(poses), max(1, len(poses) // 9)):
        p = poses[t]; O = objets(nom, v, p, qs[t], E); S = [(m, voir(a), voir(b), pr(a), pr(b), r) for m, a, b, r in chair(p)]; F = {"par-dessus": [0, 0, ""], "caché": [0, 0, ""]}
        for o in O:
            if o[0] == "tube": P = [o[2] + (o[3] - o[2]) * k for k in np.linspace(0, 1, 13)]; w = np.linalg.norm(o[3] - o[2]) / 13
            elif o[0] == "disque": P = [o[2]] * 4; w = o[4] / 2
            elif o[0] == "cable": P = [a + (b - a) * k for a, b in zip(o[2], o[2][1:]) for k in np.linspace(0, 1, 25)]; w = sum(np.linalg.norm(b - a) for a, b in zip(o[2], o[2][1:])) / 25
            else: continue
            for x in P:
                q, z = voir(x), pr(x); pres_main = min(np.linalg.norm(x - p.prise[i][0]) for i in (0, 1)) < .07
                for m, a, b, za, zb, r in S:
                    if pres_main and m.startswith(("avant", "bras")): continue
                    d = b - a; k = float(np.clip((q - a) @ d / max(d @ d, 1e-9), 0, 1))
                    if np.linalg.norm(q - a - d * k) > r * .7: continue
                    e = za + (zb - za) * k - z
                    if o[1] != "f" and e > r + .03: F["par-dessus"][0] += w; F["par-dessus"][2] = f"{o[0]} sur {m}"; break
                    if o[1] == "f" and e < -r - .03: F["caché"][0] += w; F["caché"][2] = f"{o[0]} derrière {m}"; break
        for k, (l, _, quoi) in F.items():
            if l > .06: n = N.setdefault(k, [0, 0., t, quoi]); n[0] += 1; (n.__setitem__(1, l), n.__setitem__(2, t), n.__setitem__(3, quoi)) if l > n[1] else None
    return {f"{k} ({x[3]})": (x[0], round(x[1] * 100), x[2]) for k, x in N.items()}

def un(tache):
    import poses_fichier
    nom, f = tache
    try:
        if nom not in exos.EXOS:
            i0 = next((k for k, e in exos.EXOS.items() if e["id"] == nom), None)
            if i0 is None: import regles; assert not regles.charger({nom}), "pas de règle"
            else: nom = i0
        e = exos.EXOS[nom]; c = CORPS[0]; v = exos.Vue(e, c)
        if f: v, P, q = poses_fichier.lire(f, exos)
        else: q = [k / 14 for k in range(15)]; P = [e["geste"](c, x) for x in q]
        return tache[0], {**mesurer(nom, v, P, q)[0], **calques(v, P, q, nom)}
    except Exception as ex: import traceback; return tache[0], {"ERREUR": (999, 0, traceback.format_exc().split("\n")[-4][-90:] + repr(ex)[:80])}
CORPS = []
if __name__ == "__main__":
    from multiprocessing import Pool; from corps_encre import corps_mesure; import regles
    CORPS.append(corps_mesure()); sortie, quoi, *a = sys.argv[1:]
    if quoi == "app": T = [(l.split()[0], f"{a[1]}/{l.split()[1]}.npz") for l in open(a[0])]; T = [(i, f) for i, f in T if os.path.exists(f)]
    else: T = [(i, None) for i in (a or list(regles.ligne(None)))]
    regles.charger({i for i, _ in T} - {e['id'] for e in exos.EXOS.values()})      # une fois pour toutes, avant de partager le travail
    with Pool(4) as p, open(sortie, "w") as s:
        for n, x in p.imap_unordered(un, T, 8):
            for k, (e, val, t) in sorted(x.items(), key=lambda z: -z[1][0]): s.write(f"{n}\t{k}\t{e}\t{val}\t{t}\n")
            s.flush()
    print(len(T), "gestes")
