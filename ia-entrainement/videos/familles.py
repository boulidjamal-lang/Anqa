# Les autres exercices de la bibliothèque, par familles : un geste réglable (posture, prise, outil…) et son matériel ; le nom anglais de l'exercice choisit
# la famille et ses réglages. Chaque exercice ajouté ici s'appelle par son identifiant (« e123 ») dans EXOS, MATERIEL et SCENES.
import math, os, re, numpy as np
import exos as X_, materiel as mt
from exos import (V, unit, mel, arc, rad, HAUT, BAS, AVANT, GA, COTE, D, G, figure, debout, assis, bras_de, vers, deux_os, _buste, _poignet, _hanche_debout, _suspendu, _au_sol, EXOS)
from materiel import (barre_libre, haltere, colonne, poulie, etrier, tapis, pieds, siege, _course)
cs, sn = lambda a: math.cos(rad(a)), lambda a: math.sin(rad(a))

# ================================================================ postures : bassin, dos, devant, chevilles, genoux
def P_debout(c, q=0, penche=3., ecart=.13, avance=(0., 0.), plie=.012): return debout(c, penche, ecart, plie, avance)
def P_assis(c, dossier=-4., y=.50, pieds_=.43, ecart=.20): return assis(c, dossier, y, [V(-ecart, c.cheville, pieds_), V(ecart, c.cheville, pieds_)])
def P_allonge(c, incl=0., y=None, sol=False):
    """Allongé sur le dos : incl > 0, la tête plus haut ; < 0, plus bas ; sol : par terre, genoux pliés."""
    a = rad(incl); y = (.105 if sol else .555 - .0009 * max(incl, 0) + (.05 if incl < 0 else 0)) if y is None else y
    ch = [V(-.15, c.cheville, .47), V(.15, c.cheville, .47)] if sol else [V(-.24, c.cheville, .41 + .0008 * max(incl, 0)), V(.24, c.cheville, .41 + .0008 * max(incl, 0))]
    if incl < 0: ch = [V(-.13, .40, .43), V(.13, .40, .43)]
    return dict(bassin=V(0, y, 0), dos=HAUT * math.sin(a) - AVANT * math.cos(a), dev=HAUT * math.cos(a) + AVANT * math.sin(a), chev=ch, genoux=[unit(HAUT + AVANT * .6 + X * .22) for X in COTE])
def P_genoux(c, penche=2., demi=False, z=0.):
    """À genoux (demi : le pied gauche devant)."""
    dos, dev = _buste(penche); y = .055 + math.sqrt(c.femur ** 2 - .02 ** 2)
    g = lambda X: V(X[0] * .13, .055, z)                      # où est le genou au sol
    ch = [g(-GA) + V(0, .015, -c.tibia * .998), g(GA) + V(0, .015, -c.tibia * .998)]; ge = [BAS + AVANT * .4, BAS + AVANT * .4]; pt = [unit(-AVANT * .9 + BAS * .25) * c.pied] * 2
    if demi: ch[1] = V(.12, c.cheville, .42); ge[1] = AVANT + HAUT * .2; pt[1] = unit(AVANT * .97 + GA * .12) * c.pied - HAUT * c.cheville * .75
    return dict(bassin=V(0, y, z + .02), dos=dos, dev=dev, chev=ch, genoux=ge, pointes=pt)
def P_penche(c, angle=50., plie=1., ecart=.15):
    """Debout, hanches en arrière, le buste penché de tant de degrés."""
    dos, dev = _buste(angle); k = angle / 52.; b = V(0, _hanche_debout(c, ecart) - .075 * plie * k, -.27 * min(k, 1.25)); return dict(bassin=b, dos=dos, dev=dev, chev=[V(-ecart, c.cheville, 0), V(ecart, c.cheville, 0)], genoux=[unit(AVANT + X * .2) for X in COTE])
def P_ventre(c, incl=35., y=None):
    """À plat ventre sur un banc incliné (la poitrine contre le dossier). Banc bas : à cheval sur l'assise, les genoux pliés, la pointe des pieds au sol de chaque côté ; banc haut : les jambes tendues derrière."""
    dos, dev = _buste(90 - incl); L = (c.femur + c.tibia) * .997; b = V(0, .125 + L * sn(incl) if y is None else y, -.16)
    if incl < 12: return dict(bassin=V(0, .62, -.20), dos=dos, dev=dev, chev=[V(X[0] * .09, .60, -.20 - (c.femur + c.tibia) * .995) for X in COTE], genoux=[BAS, BAS], pointes=[unit(BAS * .8 - AVANT * .3) * c.pied] * 2)
    if incl < 42 and y is None: return dict(bassin=V(0, .80, -.16), dos=dos, dev=dev, chev=[V(X[0] * .20, .125, -.42) for X in COTE], genoux=[unit(AVANT + X * .25) for X in COTE], pointes=[unit(AVANT * .72 - HAUT * .72 + X * .08) * c.pied * .95 for X in COTE])
    return dict(bassin=b, dos=dos, dev=dev, chev=[V(X[0] * .12, .125, -.16 - L * cs(incl)) for X in COTE], genoux=[unit(BAS + AVANT) for X in COTE], pointes=[unit(AVANT * .75 - HAUT * .70) * c.pied * .95] * 2)
def P_penche_assis(c, angle=62.): b = P_assis(c, angle, .48, .30, .12); return b

def epaule(c, b, i, m=(0, 0)): return bras_de(c, b, i, m)
def _angle(c, b, i, e, a, f, r=0., m=(0, 0)):
    """Le bras par ses angles, dans le repère du buste : e, levé vers l'avant (0 le long du corps, 90 devant, 180 au-dessus) ; a, écarté ; f, le coude plié ;
    r, l'avant-bras tourné vers le dehors. -> coude, poignet, sens du pli."""
    dos, dev = unit(b["dos"]), unit(b["dev"]); X = np.cross(dos, dev) * (-1 if i == D else 1); ep = epaule(c, b, i, m)
    u = cs(a) * (-dos * cs(e) + dev * sn(e)) + sn(a) * X; w0 = dos * sn(e) + dev * cs(e); w0 = unit(w0 - (w0 @ u) * u); v0 = np.cross(w0, u) * (1 if i == G else -1); w = w0 * cs(r) + v0 * sn(r)
    co = ep + u * c.bras; fa = u * cs(f) + w * sn(f); k = -u * sn(f) + w * cs(f); v = -w0 * sn(r) + v0 * cs(r); return ep, co, co + fa * c.avantbras, k, v
def bras_angles(c, b, spec, mont=(0, 0)):
    """spec par côté : (e, a, f, r, m) ; m : la main, 90 paume vers le pli (supination), 0 paume vers le corps (neutre), −90 pronation. -> ce que `figure` attend."""
    po, co, pa = [], [], []
    for i in (D, G): e, a, f, r, m = spec[i]; ep, k_, w, k, v = _angle(c, b, i, e, a, f, r, mont); po.append(w); co.append(vers(ep, k_, w)); pa.append(k * sn(m) - v * cs(m))
    return dict(poignets=po, coudes=co, paumes=pa, epaules=(mont, mont))
def melS(a, b, q): return tuple(mel(x, y, q) for x, y in zip(a, b))
def deux(a, b=None): return (a, b or a)

# ================================================================ matériel réglable
def tout(*l):
    y = lambda f, d, m, p, q, E: [x(f, d, m, p, q, E) for x in l if x]; y.levier = next((x.levier for x in l if getattr(x, "levier", None)), None); y.barre, y.smith = (any(getattr(x, a, False) for x in l) for a in ("barre", "smith")); return y
def M_banc(incl=0., y=.555, siege_=True):
    def x(f, d, m, p, q, E):
        if abs(incl) < 5: mt.developpe_couche(f, d, m, p, q, E); return
        a = rad(incl); dos = HAUT * math.sin(a) - AVANT * math.cos(a); dev = HAUT * math.cos(a) + AVANT * math.sin(a); b = V(0, y - .0009 * max(incl, 0) + (.05 if incl < 0 else 0), 0)
        if incl < 0:
            f.tube(V(0, .12, .40), V(0, .12, -.70), .026, f.t["cadre2"]); pieds(f, (.36,), .42); pieds(f, (-.66,), .30); f.coussin(b + dos * .36 - dev * .150, GA, dos, dev, (.135, .56, .035)); f.coussin(V(0, b[1] - .02, .30), GA, AVANT, HAUT, (.20, .055, .050)); return
        z = -.62 * cs(min(incl, 70)) - .12; f.tube(V(0, .12, .20), V(0, .12, z - .06), .026, f.t["cadre2"]); pieds(f, (.18,), .30); pieds(f, (z,), .13); f.tube(V(0, .14, z + .06), b + dos * .60 - dev * .19, .024, f.t["cadre"])
        f.coussin(b + dos * (.40 if incl < 60 else .36) - dev * .150, GA, dos, dev, (.140, .42 if incl < 60 else .36, .035)); f.coussin(V(0, b[1] - .150, .10), GA, AVANT, HAUT, (.155, .18, .035)); f.tube(V(0, .12, .06), V(0, b[1] - .18, .06), .028, f.t["cadre"])
    return x
def M_banc_plat(y=.46, z0=-.36, z1=.52, l=.135):
    """Un banc plat le long de z (assise à la hauteur y)."""
    def x(f, d, m, p, q, E): f.tube(V(0, .14, z0 + .10), V(0, .14, z1 - .10), .024, f.t["cadre2"]); pieds(f, (z0 + .10, z1 - .10), y - .06); mt.banc(f, y, z0, z1, l)
    return x
def M_banc_ventre(incl=35.):
    """Le banc incliné vu de l'autre côté : la poitrine s'y appuie."""
    def x(f, d, m, p, q, E):
        dos, dev = _buste(90 - incl); b = (p.J[8] + p.J[11]) / 2 if incl >= 12 else V(0, .62, -.20)
        if incl < 12: f.coussin(V(0, .62 - .150, -.19), GA, AVANT, HAUT, (.135, .87, .035)); f.tube(V(0, .14, -.88), V(0, .14, .52), .024, f.t["cadre2"]); pieds(f, (-.88, .52), .42); return      # jusque sous les tibias : ses jambes y reposent
        f.coussin(b + dos * .12 + dev * .150, GA, dos, dev, (.135, .33, .035)); ce = b + dos * .16 + dev * .19; f.tube(V(0, .05, ce[2] + .08), ce, .028, f.t["cadre"]); f.tube(V(0, .05, -.30), V(0, .05, .62), .028, f.t["cadre2"]); f.tube(V(-.24, .04, .60), V(.24, .04, .60), .026, f.t["cadre2"]); f.tube(V(-.24, .04, -.28), V(.24, .04, -.28), .026, f.t["cadre2"])
        if incl < 42: f.coussin(b + V(0, -.150, .02), GA, unit(V(0, .20, 1)), unit(V(0, 1, -.20)), (.115, .16, .034)); f.tube(V(0, .05, b[2] + .04), b + V(0, -.18, .04), .028, f.t["cadre"])      # l'assise, entre les cuisses
    return x
def M_barre(r=.135, x0=.56, demi=.70, ou="fmd", ez=False):
    """ou : les calques du côté loin, d'entre les mains, du côté proche (« m » devant lui, « f » derrière, « d » devant tout)."""
    def x(f, d, m, p, q, E): k = dict(f=f, d=d, m=m); barre_libre(p, E, k[ou[0]], k[ou[1]], k[ou[2]], ((x0, r), (x0 + .044, r)) if r > .12 else ((x0, r), (x0 + .040, r)), demi, .040 if r > .12 else .034, devant=ou == "ffd", ez=ez)
    x.barre = True; return x
def M_halteres(cache=False, r=.064, seul=None):
    def x(f, d, m, p, q, E):
        i = E["pres"]
        for k in ((1 - i, i) if seul is None else (seul,)):
            z = p.prise[k][0]; bas = (cache or seul is not None) and k != i and z[2] < .16; haltere(p.prise[k], f if bas else m, f if bas else d, r)
    return x
def kettle(prise, m, d, r=.092, bas=None):
    """Une kettlebell pendue au poing (ou retournée : bas = la direction de la boule)."""
    g, l, a, n = prise; b = unit(BAS if bas is None else bas); P = m.t["poids"]; ce = g + b * (.055 + r)
    if getattr(m, "fond", None) is not None and m.cache(ce): m = m.fond      # le corps la cache
    for s in (-1, 1): m.tube(g + l * s * .052, ce - b * r * .55 + l * s * .062, .0135, P, reflet=False)
    m.tube(g - l * .055, g + l * .055, .0145, P); ax = np.array([0, 0, 1.]); m.forme(m.cercle(ce, _vers_oeil(m), r), P); m.forme(m.cercle(ce + _vers_oeil(m) * .001, _vers_oeil(m), r * .52), tuple(min(255, v + 26) for v in P), .6)
def _vers_oeil(t):
    o = V(0, 1, 0); return unit(np.array([t.prof(o + e) - t.prof(o) for e in (GA, HAUT, AVANT)]))
def M_kettles(seul=None, bas=None, cache=False, r=.092):
    def x(f, d, m, p, q, E):
        i = E["pres"]
        for k in ((1 - i, i) if seul is None else (seul,)): z = p.prise[k][0]; loin = cache and k != i and z[2] < .16; b = bas(p, q, k) if callable(bas) else bas; kettle(p.prise[k], f if loin else m, f if loin else d, r, b)
    return x
def M_poulie(P0, prise="barre", x=0., une=None, devant=False, col=True, haut=2.12, demi=.30):
    """Un câble depuis la poulie P0 (la colonne derrière elle) jusqu'aux mains. prise : barre, corde, etrier, v ; une : la main qui tient ; deux étriers : P0 par côté."""
    P0 = np.array(P0, float)
    def y(f, d, m, p, q, E):
        T = m if devant else f; deuxp = P0.ndim == 2
        for i in (D, G):
            if prise == "etrier" and (une is None or une == i):
                Pi = P0[i] if deuxp else P0; K = etrier(m, p.prise[i], Pi); c = _course(Pi, K, E, i); m.cable([K, Pi])
                if col: _col(f, Pi, c, haut)
        if prise == "corde": K = mt.corde(m, p.prise, P0, 1 if P0[1] > 1.2 else -1); c = _course(P0, K, E, "c"); m.cable([K, P0]); col and _col(f, P0, c, haut)
        if prise in ("barre", "v"):
            g0, g1 = p.prise[D][0], p.prise[G][0]; g = (g0 + g1) / 2; u = unit(g1 - g0) if np.linalg.norm(g1 - g0) > .02 else GA; K = g + unit(P0 - g) * (.09 if prise == "barre" else .13); c = _course(P0, K, E, "c"); col and _col(f, P0, c, haut); m.cable([K, P0]); l = max(np.linalg.norm(g1 - g0) / 2 + .09, demi) if prise == "barre" else 0
            if prise == "barre" and E.get("ez"):
                n = unit(p.prise[D][3] + p.prise[G][3]); n = unit(n - (n @ u) * u); k = np.linalg.norm(g1 - g0) / 2; m.tube(K, g + n * .028, .009, m.t["acier"]); Z = [g + u * x + n * y for x, y in zip((-k - .10, -k - .045, -k + .045, -.03, .03, k - .045, k + .045, k + .10), (0, .026, -.026, .026, .026, -.026, .026, 0))]; [m.tube(a_, b_, .0150, m.t["poids"]) for a_, b_ in zip(Z, Z[1:])]
            elif prise == "barre": m.tube(K, g, .009, m.t["acier"]); m.tube(g - u * l, g + u * l, .0150, m.t["poids"])
            else:
                for i in (D, G): h, l_, a, n = p.prise[i]; m.tube(h + l_ * .058, K, .0085, m.t["acier"], reflet=False); m.tube(h - l_ * .058, K, .0085, m.t["acier"], reflet=False); m.tube(h - l_ * .06, h + l_ * .06, .0155, m.t["poids"])
            m.disque(K, GA, .014, .014, m.t["acier"], trou=False)
    y.barre = prise == "barre" and une is None; return y
def _col(f, P, c, haut):
    """La colonne de la poulie, du côté opposé au personnage (derrière la poulie)."""
    z = P[2]; s = 1 if z >= 0 else -1; loin = max(abs(z), abs(P[0]))
    if abs(P[0]) > abs(z): mt.colonne_cote(f, P, c, haut); poulie(f, P, AVANT); return
    if P[1] > 1.7: colonne(f, P[0], z + s * .40, c, haut=P[1] + .09); f.tube(V(P[0], P[1] + .09, z + s * .40), V(P[0], P[1] + .09, z - s * .02), .030, f.t["cadre"])
    else: colonne(f, P[0], z + s * .28, c, haut=haut); f.tube(V(P[0], P[1], z + s * .26), P, .020, f.t["cadre2"])
    poulie(f, P)
def _cage_bande(f, P0):
    """Où l'élastique est noué : un montant de cage (deux quand il part de chaque côté), ou la barre du haut quand il pend au-dessus de lui."""
    L = [np.array(P, float) for P in ({tuple(map(float, P)) for P in P0} if np.ndim(P0) == 2 else [P0])]; L.sort(key=lambda P: P[0]); haut = max(2.12, max(P[1] for P in L) + .07); noeud = lambda P, u: f.tube(P - u * .022, P + u * .022, .037, f.t["coussin"], bouts=False)
    montant = lambda x, z, h: (f.tube(V(x, 0, z), V(x, h, z), .032, f.t["cadre"], bouts=False), f.tube(V(x, .04, z - .30), V(x, .04, z + .30), .030, f.t["cadre2"]))
    if len(L) == 2: [montant(P[0], P[2], haut) for P in L]; f.tube(V(L[0][0], haut, L[0][2]), V(L[1][0], haut, L[1][2]), .028, f.t["cadre"]); [noeud(P, HAUT) for P in L]; return
    P = L[0]
    if P[1] > 1.9 and abs(P[0]) < .4 and abs(P[2]) < .80: [montant(s * .64, P[2], P[1] + .02) for s in (-1, 1)]; f.tube(V(-.64, P[1], P[2]), V(.64, P[1], P[2]), .026, f.t["cadre"]); noeud(P, GA); return
    s = -1 if abs(P[0]) > abs(P[2]) else 1 if P[2] >= 0 else -1; z = P[2] + s * .80; [f.tube(V(P[0], 0, k), V(P[0], haut, k), .032, f.t["cadre"], bouts=False) for k in (P[2], z)]; f.tube(V(P[0], haut, P[2]), V(P[0], haut, z), .028, f.t["cadre"]); f.tube(V(P[0], .04, min(P[2], z) - .12), V(P[0], .04, max(P[2], z) + .12), .030, f.t["cadre2"]); noeud(P, HAUT)
def M_bande(P0=None, sous=False, r=.0068, devant=True, une=None):
    """Un élastique : du point P0, noué à une cage (ou de sous les pieds), aux mains."""
    def x(f, d, m, p, q, E):
        T = m if devant else f; C = (196, 92, 74)
        if not sous: _cage_bande(f, [P0[une]] if une is not None and np.ndim(P0) == 2 else P0)
        for i in ((D, G) if une is None else (une,)):
            g, l, a, n = p.prise[i]; o = (p.J[10 + 3 * i] + V(0, -.075, .06)) if sous else np.array(P0[i] if np.ndim(P0) == 2 else P0, float); T.tube(o, g - l * .045, r, C, reflet=False); T.tube(g - l * .05, g + l * .05, r * 1.2, C, reflet=False)
    return x
_RAIL = []      # (z des rails, côté des montants) pendant qu'un exercice se dessine : le bâti est vissé au sol
def guides(f, y, z, zm, haut=2.14, X=.595):
    """Le bâti d'une Smith machine : de chaque côté un montant (en zm), un guide d'acier (en z), et le chariot de la barre à la hauteur y."""
    if isinstance(_RAIL, list) and _RAIL and _RAIL[-1] == "note": _RAIL.insert(0, (float(z), float(zm))); return
    if _RAIL: z0, s = _RAIL[-1]; zm = z0 + abs(zm - z) * s; z = z0
    for s in (-1, 1):
        f.tube(V(s * X, .03, zm - .48), V(s * X, .03, zm + .48), .030, f.t["cadre2"]); f.tube(V(s * X, 0, zm), V(s * X, haut, zm), .036, f.t["cadre"], bouts=False); f.tube(V(s * X, .10, z), V(s * X, haut - .04, z), .0125, f.t["acier"])
        [f.tube(V(s * X, k, zm), V(s * X, k, z), .016, f.t["cadre2"]) for k in (.10, haut - .04)]; f.tube(V(s * X, y - .055, z), V(s * X, y + .055, z), .030, f.t["cadre2"])
    f.tube(V(-X, haut, zm), V(X, haut, zm), .032, f.t["cadre"])
def barre_guidee(m, f, E, y, z, r=.17):
    """Une barre de Smith qu'aucune main ne tient (sous un pied, sur les genoux) : elle traverse, ses disques dehors."""
    o = 1 if E["pres"] == G else -1; disques = lambda t, s, K: [t.disque(V(s * k, y, z), GA, r, .042, f.t["poids"]) for k in K]      # du plus loin au plus près de l'œil : le bout, les disques, la barre, les disques, l'autre bout
    f.tube(V(-o * .74, y, z), V(-o * .92, y, z), .0150, f.t["acier"]); disques(f, -o, (.745, .70)); m.tube(V(-o * .685, y, z), V(o * .70, y, z), .0150, m.t["acier"], bouts=False); disques(m, o, (.70, .745)); m.tube(V(o * .755, y, z), V(o * .92, y, z), .0150, m.t["acier"])
def M_smith(z=None):
    """La barre guidée : deux montants entre les mains et les disques, un guide de chaque côté où la barre coulisse. z : de quel côté de la barre sont les montants (-1 derrière lui, 1 devant ; sinon à l'opposé du corps)."""
    def x(f, d, m, p, q, E):
        g = (p.prise[D][0] + p.prise[G][0]) / 2; ba = (p.J[8] + p.J[11]) / 2; o = z if z is not None else (1 if g[2] > ba[2] + .16 and p.dos[1] > .5 and g[1] < p.J[1][1] - .25 else -1); zm = g[2] + o * .13
        guides(f, g[1], g[2], zm)
    x.smith = True; return x
def M_cage(h, z=0., prof=.46):
    """La cage à squat : quatre montants, une barre de sécurité à la hauteur h de chaque côté, où la barre se pose ; les disques restent dehors."""
    def x(f, d, m, p, q, E):
        X = .595
        for s in (-1, 1):
            for k in (-1, 1): f.tube(V(s * X, 0, z + k * prof), V(s * X, 2.14, z + k * prof), .032, f.t["cadre"], bouts=False)
            f.tube(V(s * X, 2.12, z - prof), V(s * X, 2.12, z + prof), .028, f.t["cadre"]); f.tube(V(s * X, .04, z - prof), V(s * X, .04, z + prof), .028, f.t["cadre2"]); f.tube(V(s * X, h, z - prof - .05), V(s * X, h, z + prof + .05), .020, f.t["acier"])
        f.tube(V(-X, 2.12, z - prof), V(X, 2.12, z - prof), .028, f.t["cadre"])
    return x
def M_cage_sous(g, prof=.46):
    """La cage dont les barres de sécurité arrêtent la barre au plus bas du geste g."""
    h = []
    def x(f, d, m, p, q, E):
        if not h: c = _corps(); b = min(((a := g(c, t).prise)[D][0] + a[G][0] for t in (0, .5, 1)), key=lambda k: k[1]) / 2; h.append(M_cage(b[1] - .036, b[2], prof))
        h[0](f, d, m, p, q, E)
    return x
def M_landmine(piv=(0, .04, 1.55), au_dela=.10, r=.17):
    """Une barre dont un bout reste au sol : de piv aux mains, les disques juste après."""
    piv = np.array(piv, float)
    def x(f, d, m, p, q, E, mains=None):
        g = np.mean([p.prise[i][0] for i in (D, G)] if mains is None else [p.prise[i][0] for i in mains], 0); u = unit(g - piv); l = np.linalg.norm(g - piv); f.boite(piv + V(0, -.01, 0), GA, HAUT, AVANT, (.10, .035, .10), f.t["cadre2"]); m.tube(piv, piv + u * (l + au_dela), .0150, m.t["acier"]); m.tube(piv + u * (l - .34), piv + u * (l + .02), .022, m.t["acier"])
        for k in (-.36, -.41): m.disque(piv + u * (l + k), u, r, .038, m.t["poids"])
    return x

# ================================================================ inscription : le cadrage de la scène se mesure tout seul
_RAYONS = {2: .062, 5: .062, 3: .044, 6: .044, 8: .095, 11: .095, 9: .056, 12: .056, 10: .115, 13: .115, 16: .12, 17: .12, 18: .034, 19: .034}      # la silhouette autour des articulations
def cadrer(nom, mat):
    """Le bonhomme en entier, et le matériel autour jusqu'à trois quarts de mètre."""
    e = EXOS[nom]; c = _corps(); v = X_.Vue(e, c); x0, x1, y0, y1 = v.cadre; x0, x1, y0, y1 = x0 + .07, x1 - .07, y0 + .02, y1 + .015; m = 60.; L = 300; pt = lambda P: (lambda a: np.array([(a[0] - v.ox) / v.e * m + L / 2, L / 2 - ((v.oy - a[1]) / v.e - v.cy) * m]))(v.voir(P)[0]); prof = lambda P: float(v.profondeur(P)[0]); E = {"pres": 0 if prof(V(-.3, 1, 0)) > prof(V(.3, 1, 0)) else 1}
    B, H = [], []
    for q in (0, .17, .33, .5, .67, .83, 1):
        T = [mt.Toile(L, L, pt, prof, m, mt.TEINTES) for _ in range(3)]; mat(*T, e["geste"](c, q), q, E); a = np.maximum.reduce([t.image()[..., 3] for t in T]) > 60; ys, xs = np.where(a)
        if len(ys): B.append(((xs.min() - L / 2) / m, (xs.max() + 1 - L / 2) / m, v.cy + (L / 2 - ys.max() - 1) / m, v.cy + (L / 2 - ys.min()) / m))
        p = e["geste"](c, q)
        for P, r in [(p.J[i], r) for i, r in _RAYONS.items()] + [(x, .016) for M in p.M for x in M]: a = pt(P); a = (a[0] - L / 2) / m, v.cy + (L / 2 - a[1]) / m; H.append((a[0] - r, a[0] + r, a[1] - r, a[1] + r))
    H = np.array(H); x0, x1, y0, y1 = min(x0, H[:, 0].min() - .05), max(x1, H[:, 1].max() + .05), min(y0, H[:, 2].min() - .04), max(y1, H[:, 3].max() + .04)
    if B:      # toute la machine si l'homme reste assez grand, sinon ce qui est près de lui
        B = np.array(B); F = min(x0, B[:, 0].min() - .06), max(x1, B[:, 1].max() + .06), min(y0, B[:, 2].min() - .05), max(y1, B[:, 3].max() + .05)
        mx, my = e.get("loin", 1.05), .60; P = max(F[0], x0 - mx), min(F[1], x1 + mx), max(F[2], y0 - my), min(F[3], y1 + my); aire = lambda z: (z[1] - z[0]) * (z[3] - z[2])
        x0, x1, y0, y1 = next((z for z in (F, (*F[:2], *P[2:]), (*P[:2], *F[2:])) if aire(z) < 1.3 * aire(P)), P)
    if x1 - x0 < .78 * (y1 - y0): k = (.78 * (y1 - y0) - (x1 - x0)) / 2; x0, x1 = x0 - k, x1 + k
    if y1 - y0 < .52 * (x1 - x0): k = (.52 * (x1 - x0) - (y1 - y0)); y0, y1 = y0 - k * .35, y1 + k * .65
    return (x0, x1, y0, y1)
_C = []
def _corps():
    if not _C:
        import json, mouvement as mv; c = mv.Corps(1.80); f = os.path.join(os.path.dirname(os.path.abspath(__file__)), "corps.json"); f = f if os.path.exists(f) else os.path.join(os.path.dirname(os.path.abspath(__file__)), "prog", "corps.json"); vars(c).update(json.load(open(f))); _C.append(c)
    return _C[0]
MUSCLES = dict(pectoraux="chest", epaules="deltoids", triceps="triceps", biceps="biceps", avant_bras="forearm", trapezes="trapezius", dos="upper-back", lombaires="lower-back", abdos="abs", quadriceps="quadriceps", ischios="hamstring", fessiers="gluteal", mollets="calves", adducteurs="adductors")
FACE = {"chest", "abs", "biceps", "quadriceps", "deltoids", "adductors", "forearm", "triceps", "obliques", "tibialis"}; DOS = {"upper-back", "trapezius", "lower-back", "hamstring", "gluteal", "calves", "triceps", "forearm", "deltoids", "adductors", "omoplate"}
# le cardio : la bibliothèque ne nomme pas de muscle ; ceux que SmartWorkout colore, par genre d'effort
CARDIO = [(re.compile(r), {k: int(v) for k, v in (x.split(":") for x in m.split())}) for r, m in (("rowing", "quadriceps:1 deltoids:0 biceps:0"), ("ski", "deltoids:1 triceps:0 abs:0 quadriceps:0"), ("rope", "deltoids:1 forearm:0 abs:0"), ("boxing|punch", "deltoids:1 triceps:0 abs:0"), ("burpee|wall ball", "quadriceps:1 deltoids:0 chest:0"), ("jumping jack|star jump", "quadriceps:1 deltoids:0 calves:0"), ("air bike|elliptical", "quadriceps:1 deltoids:0 calves:0"), ("shuffle|skater|lateral|squat jack|frog", "quadriceps:1 adductors:0 calves:0"), ("butt kick", "quadriceps:1 hamstring:0"), ("", "quadriceps:1 calves:0"))]
class Scenes(dict):
    """Le cadrage d'un exercice de famille : mesuré à la première demande."""
    def __missing__(s, nom): s[nom] = r = cadrer(nom, mt.MATERIEL[nom]); return r
if not isinstance(mt.SCENES, Scenes):      # les classiques à la barre longue : leur cadre se mesure aussi, jusqu'au bout de la barre
    mt.SCENES = Scenes({k: v for k, v in mt.SCENES.items() if mt.MATERIEL.get(k) not in (mt.squat, mt.developpe_barre, mt.souleve, mt.rowing_barre, mt.militaire, mt.hip_thrust)})
def accorder(geste, mat):
    """La main se met dans l'axe de la barre ou de la poignée qu'elle tient : c'est le matériel, dessiné à blanc, qui dit où elle passe."""
    geste = X_.prise_tenue(geste)
    def h(c, q):
        p = geste(c, q)
        if mat is None or X_.BRUT or getattr(mat, "libre", False): return p      # libre : une corde qui passe d'une main à l'autre
        for _ in range(2):
            r = mt.Releve(); mat(r, r, r, p, q, {"pres": 0}); bouge = False
            for i, s in ((D, -1), (G, 1)):
                if getattr(p, "plates", (False, False))[i]: continue
                g, t, a, n = p.prise[i]; B = []
                for P, Q, ray in r.tubes:
                    l = float(np.linalg.norm(Q - P))
                    if ray > .031 or l < .10: continue
                    w = (Q - P) / l; k = min(l, max(0., float((g - P) @ w))); e = float(np.linalg.norm(g - P - w * k)); x = math.degrees(math.acos(min(1., abs(float(w @ t)))))
                    if e < .035 and x < 62: B.append((e * 1000 + x, x, w))
                if not B: continue
                _, x, w = min(B, key=lambda z: z[0])
                if x < 1.5: continue
                t2 = w if w @ t > 0 else -w; a2 = a - (a @ t2) * t2
                if np.linalg.norm(a2) < .3: continue
                a2 = unit(a2); n2 = X_.croix(t2 * -s, a2); po = p.J[4 + 3 * i]; p.prise[i] = (po + c.k * (a2 * .076 + n2 * .030), t2, a2, n2); p.M[i] = X_.poing(po, a2, n2, t2, c.k); bouge = True
            if not bouge: break
        for i, s in ((D, -1), (G, 1)):      # ce qu'elle tient la suit (haltère, poignée souple, pierre) : la main ne casse pas sur le côté
            if getattr(p, "plates", (False, False))[i]: continue
            g, t, a, n = p.prise[i]; po = p.J[4 + 3 * i]; av = unit(po - p.J[3 + 3 * i]); dev_ = -math.degrees(math.asin(max(-1., min(1., float(av @ t)))))
            if -44 <= dev_ <= 36: continue
            fixe = False
            for P, Q, ray in r.tubes:
                l = float(np.linalg.norm(Q - P))
                if ray > .031 or l < .10: continue
                w = (Q - P) / l; k = min(l, max(0., float((g - P) @ w)))
                if np.linalg.norm(g - P - w * k) < .035 and abs(float(w @ t)) > .97 and (l > .30 or np.linalg.norm((P + Q) / 2 - g) > .02): fixe = True
            if fixe: continue
            f_ = rad(dev_ - 36 if dev_ > 0 else dev_ + 44); a, t = a * math.cos(f_) - t * math.sin(f_), t * math.cos(f_) + a * math.sin(f_); p.prise[i] = (po + c.k * (a * .076 + n * .030), t, a, n); p.M[i] = X_.poing(po, a, n, t, c.k)
        return p
    return h
def glisser(p, c, i, v):
    """La main i déplacée de v, telle quelle ; le coude suit."""
    ep, co, po = p.J[2 + 3 * i], p.J[3 + 3 * i], p.J[4 + 3 * i]; g, l, a, n = p.prise[i]; k = co - (ep + po) / 2; k = k if np.linalg.norm(k) > .02 else -p.dos * .6 - p.dev * .5 + p.lat * (-.4 if i == D else .4); po = po + v; w = po - ep; d = float(np.linalg.norm(w)); m = (c.bras + c.avantbras) * .998; po = ep + w / d * m if d > m else po
    p.J[3 + 3 * i], p.J[4 + 3 * i] = deux_os(ep, po, c.bras, c.avantbras, k), po; p.prise[i] = (po + c.k * (a * .076 + n * .030), l, a, n); p.M[i] = X_.poing(po, a, n, l, c.k); return p
def leve(geste, P, off=(0., 0., 0.), ref="milieu", cotes=(D, G), plat=False, large=None):
    """Un bras de machine ne s'allonge pas : la main suit l'arc autour du pivot P (x compté vers le dehors ; None : l'axe est dans ce sens-là), à distance constante. off : de la poignée au bout du levier.
    ref : la longueur gardée, celle du départ ou la moyenne ; plat : la poignée tourne à la même hauteur ; large : elle reste à cet écart du milieu."""
    axes = [j for j in range(3) if P[j] is not None]; r = {}
    def h(c, q):
        def d(p, i): s = np.array([-1 if i == D else 1, 1, 1.]); return ((p.prise[i][0] + np.array(off) * s) - np.array([x or 0. for x in P]) * s)[axes]
        if not r:
            K = [geste(c, x) for x in ((0,) if ref == "depart" else (0, .25, .5, .75, 1))]
            for i in cotes: r[i] = float(np.mean([np.linalg.norm(d(k, i)) for k in K])); r["y", i] = float(np.mean([k.prise[i][0][1] for k in K]))
        p = geste(c, q)
        for i in cotes: v = d(p, i); w = np.zeros(3); w[axes] = v * (r[i] / np.linalg.norm(v) - 1); w[1] = r["y", i] - p.prise[i][0][1] if plat else w[1]; w[0] = (-large if i == D else large) - p.prise[i][0][0] if large and np.linalg.norm(p.prise[i][0] - geste(c, 0 if q > .5 else 1).prise[i][0]) > .03 else w[0]; np.linalg.norm(w) > 1e-4 and glisser(p, c, i, w)
        return p
    return h
def prise_fixe(geste, m=None):
    """Les mains ne glissent pas sur la barre : le même écart du début à la fin (celui du départ, ou m de chaque côté)."""
    r = []
    def h(c, q):
        if not r: g = geste(c, 0); r.append(m or float(np.linalg.norm(g.prise[D][0] - g.prise[G][0])) / 2)
        p = geste(c, q); a, b = p.prise[D][0], p.prise[G][0]; u = unit(b - a); o = (a + b) / 2; glisser(p, c, D, o - u * r[0] - a); return glisser(p, c, G, o + u * r[0] - b)
    return h
def decaler(p, c, dz):
    """Tout le corps avancé de dz, les pieds restent où ils sont : les genoux suivent, et le bassin descend si la jambe est trop courte."""
    H = [p.J[8 + 3 * i].copy() for i in (D, G)]; K = [p.J[9 + 3 * i] - (H[i] + p.J[10 + 3 * i]) / 2 for i in (D, G)]; L = (c.femur + c.tibia) * .9985; dy = 0.
    for i in (D, G): v = H[i] + V(0, 0, dz) - p.J[10 + 3 * i]; h = float(v[0] ** 2 + v[2] ** 2); dy = min(dy, math.sqrt(max(L * L - h, .01)) - float(v[1]))
    if min(p.J[9][1], p.J[12][1]) < .16:      # à genoux, ce sont les genoux qui restent en place : le bassin tourne autour d'eux
        G_ = [p.J[9 + 3 * i].copy() for i in (D, G)]; dy = min(float(G_[i][1]) + math.sqrt(max(c.femur ** 2 - float((H[i] + V(0, 0, dz) - G_[i])[0] ** 2 + (H[i] + V(0, 0, dz) - G_[i])[2] ** 2), .001)) - float(H[i][1]) for i in (D, G))
    else: G_ = None
    w = V(0, dy, dz); tous = [j for j in range(20) if j not in (9, 10, 12, 13, 18, 19)]; p.J[tous] = p.J[tous] + w; p.M = [m + w for m in p.M]; p.prise = [(x[0] + w, *x[1:]) for x in p.prise]; p.tete = p.tete + w
    for i in (D, G): p.J[9 + 3 * i] = G_[i] if G_ else deux_os(p.J[8 + 3 * i], p.J[10 + 3 * i], c.femur, c.tibia, K[i] if np.linalg.norm(K[i]) > .02 else p.dev)
    return p
def sur_rails(geste, corps_=False, part=.5):
    """À la Smith, la barre monte et descend à la verticale : les mains la suivent, ou tout le corps quand elle repose sur lui. part : où sont les rails, du départ (0) à l'arrivée (1)."""
    r = []; z = lambda p: float((p.prise[D][0] + p.prise[G][0])[2]) / 2
    def h(c, q):
        if not r: r.append(mel(z(geste(c, 0)), z(geste(c, 1)), part))
        p = geste(c, q); d = r[0] - z(p)
        if corps_: return decaler(p, c, d)
        for i in (D, G): glisser(p, c, i, V(0, 0, d))
        return p
    return h
def visse(geste, mat):
    """Le bâti d'une Smith ne bouge pas : ses rails sont mesurés une fois, puis restent là."""
    r = []
    def y(f, d, m, p, q, E):
        E.setdefault("longue", True)
        if not r:
            Z = []; c = _corps()
            for x in (0, .25, .5, .75, 1):
                _RAIL.append("note")
                try: e = mt.Releve(); mat(e, e, e, geste(c, x), x, {"pres": 0}); Z += [z for z in _RAIL if z != "note"][:1]
                finally: _RAIL.clear()
            r.append((sum(a for a, _ in Z) / len(Z), 1 if sum(b - a for a, b in Z) > 0 else -1) if Z else None)
        if r[0] is None: return mat(f, d, m, p, q, E)
        _RAIL.append(r[0])
        try: return mat(f, d, m, p, q, E)
        finally: _RAIL.clear()
    y.levier, y.barre = getattr(mat, "levier", None), getattr(mat, "barre", False); return y
SMITH_CORPS = re.compile(r"squat|lunge|good morning|calf raise(?!.*hands)|zercher|kneeling hip thrust")      # la barre repose sur lui
def tient_montant(geste, i, P, pole=(0, -1, -.25)):
    """La main libre tient un montant vertical de la machine, au point P : le pouce en haut, les doigts autour du tube."""
    def h(c, q):
        p = geste(c, q); s = -1 if i == D else 1; ep = p.J[2 + 3 * i]; T = V(*P); a = T - ep; a[1] = 0; a = unit(a); n = X_.croix(HAUT * -s, a); po = T - c.k * (a * .076 + n * .030); v = po - ep; l = float(np.linalg.norm(v)); m = (c.bras + c.avantbras) * .998
        if l > m: po = ep + v / l * m
        p.J[3 + 3 * i] = deux_os(ep, po, c.bras, c.avantbras, V(*pole)); p.J[4 + 3 * i] = po; p.prise[i] = (po + c.k * (a * .076 + n * .030), HAUT.copy(), a, n); p.M[i] = X_.poing(po, a, n, HAUT, c.k); pl = list(getattr(p, "plates", (False, False))); pl[i] = False; p.plates = tuple(pl); p.montant = i; return p
    return h
def inscrire(ligne, geste, mat, tour, plongee=4, vue=None, muscles=None, **k):
    """ligne : (id, français, anglais, muscle, seconds…). vue : d'après l'angle ; muscles : ceux de la bibliothèque qui se voient de ce côté."""
    if mat is not None and re.search(r"\bez\b", ligne[2].lower()):      # « EZ » dans son nom : la barre est coudée, au bout d'un câble aussi
        droit = mat; mat = lambda f, d, m, p, q, E: (E.setdefault("ez", True), droit(f, d, m, p, q, E)); mat.levier, mat.barre = getattr(droit, "levier", None), getattr(droit, "barre", False)
    nom = ligne[0]; p = MUSCLES.get(ligne[3]); ventre = (lambda q: float(q.dev[1]))(geste(_corps(), .5)) if muscles is None else 0      # où regarde son ventre : 1 en haut, -1 en bas
    if vue is None and muscles is None and abs(tour) <= 95 and p in DOS - FACE and ventre < .5: tour = math.copysign(180 - abs(tour), tour)      # son muscle est derrière : la caméra passe derrière aussi (sauf couché sur le dos)
    vue = vue or ("dos" if abs(tour) > 95 else "face"); vus = DOS if vue == "dos" else FACE; mu = {}
    if muscles is None:
        mu = {p: 1} if p in vus else {}
        if ligne[3] == "cardio": mu = next(m for r, m in CARDIO if re.search(r, ligne[2].lower()))
        for s in [MUSCLES.get(x) for x in ligne[4].split(",") if x]:
            if s and s in vus and s not in mu and len(mu) < 3: mu[s] = 0 if mu else 1
        if vue == "face" and mu.get("abs") and ventre < -.5: mu["obliques"] = mu["abs"]      # à plat ventre, les abdos ne se voient que par le côté
        if vue == "dos" and mu.get("gluteal") and ventre > .5 and "hamstring" not in mu: mu["hamstring"] = 0      # un pont, vu de côté : les fessiers sont dessous, les ischios qui aident se voient
    else: mu = muscles
    geste = accorder(geste, mat)      # la main dans l'axe de ce qu'elle tient, puis : le bras de la machine garde sa longueur, les mains ne glissent pas sur la barre
    if getattr(mat, "levier", None): geste = leve(geste, **mat.levier)
    if getattr(mat, "barre", False): geste = prise_fixe(geste)
    n_ = ligne[2].lower()
    if mat is not None and ("smith" in n_ or n_.strip() == "chair squat"):
        if getattr(mat, "smith", False): geste = sur_rails(geste, bool(SMITH_CORPS.search(n_)), 0. if re.search("good morning|shoulder press|overhead press|neck press", n_) else .5)
        mat = visse(geste, mat)
    EXOS[nom] = dict(id=nom, geste=geste, vue=vue, muscles=mu, tour=tour, plongee=plongee, **({"profil": True} if vue == "dos" and abs(tour) < 135 else {}), **({"auto": True} if muscles is None else {}), **k); mt.MATERIEL[nom] = mat or (lambda *a: None)
    if k.get("fondu"): mt.FONDU[nom] = EXOS[nom].pop("fondu")
EXOS["developpe-barre"]["geste"] = prise_fixe(EXOS["developpe-barre"]["geste"])      # les mains ne glissent pas sur la barre
