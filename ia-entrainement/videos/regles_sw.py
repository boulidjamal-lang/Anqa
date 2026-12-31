# Les écarts vus en comparant chaque exercice à SmartWorkout, planche après planche : le mouvement, la prise, la machine. Ces règles passent avant toutes les autres.
from regles_fin import *
from regles_fin import _ep
from regles_poses import _mains, _pl
from regles_bas import M_caisse, M_barre_dos, M_bande_cuisses, M_banc_marche, M_banc_travers, bande_autour
from familles_bas import _angle, _buste, _corps, _course, _vers_oeil, _post
from familles import _col, tient_montant
import tirages as TR_

# ---------------------------------------------------------------- outils
def couche(b, t, deg, jD, jG, aD, aG, **k):
    """Un corps roulé sur le côté : les membres placés dans l'espace (« p », « m », « s ») sont donnés tels qu'on les voit, puis ramenés avant la rotation."""
    x = V(0, cs(t), sn(t)); a = rad(deg); K = np.array([[0, -x[2], x[1]], [x[2], 0, -x[0]], [-x[1], x[0], 0]]); R_ = np.eye(3) + math.sin(a) * K + (1 - math.cos(a)) * K @ K; o = V(*b); P = lambda v: tuple(R_.T @ (V(*v) - o) + o); W = lambda v: None if v is None else tuple(R_.T @ V(*v))
    def c(m): return (m[0], *P(m[1:4]), *[W(v) for v in m[4:]]) if m[0] in ("p", "m") else ("s", *[W(v) for v in m[1:]]) if m[0] == "s" else m
    return S(b, t, c(jD), c(jG), c(aD), c(aG), roule=deg, **k)
def portique(f, x, z0, z1, haut=2.12, cadre=True):
    """Un côté de cage à squat : deux montants (en z0 et z1), leurs traverses, posés au sol."""
    for z in (z0, z1): f.tube(V(x, 0, z), V(x, haut, z), .032, f.t["cadre"], bouts=False)
    if cadre: f.tube(V(x, haut, z0), V(x, haut, z1), .028, f.t["cadre"])
    f.tube(V(x, .04, min(z0, z1) - .12), V(x, .04, max(z0, z1) + .12), .030, f.t["cadre2"])
def M_bande_montant(x, i=G, y=.16):
    """L'élastique noué au bas d'un montant de cage (celui que la main tient), l'autre bout autour de la cheville."""
    def m_(f, d, m, p, q, E):
        portique(f, x, -.01, -.95); k = p.J[10 + 3 * i]; u = unit(p.J[9 + 3 * i] - k); ch = k + u * .043; o = V(x, y, -.01); m.tube(ch - u * .025, ch + u * .025, .058, m.t["coussin"], bouts=False); m.tube(ch, o, .0085, ROUGE, reflet=False); f.tube(o - HAUT * .022, o + HAUT * .022, .037, f.t["coussin"], bouts=False)
    return m_
def M_montant_bande(P0, une=None, haut=2.12):
    """Un montant de cage où l'élastique est noué, à la hauteur de P0 ; l'autre bout dans les mains."""
    P0 = V(*P0)
    def x(f, d, m, p, q, E):
        s = 1 if P0[2] >= 0 else -1; portique(f, P0[0], P0[2], P0[2] + s * .80, haut); f.tube(P0 - HAUT * .022, P0 + HAUT * .022, .037, f.t["coussin"], bouts=False)
        for i in ((D, G) if une is None else (une,)): g, l, a, n = p.prise[i]; m.tube(P0, g - l * .02, .0080, ROUGE, reflet=False); m.tube(g - l * .058, g + l * .058, .0120, ROUGE, reflet=False)
    return x
def M_bancs_longs(x=.36, y=.46, z0=-.95, z1=.92, l=.120):
    """Deux bancs plats côte à côte, dans le sens du corps."""
    def b(f, d, m, p, q, E):
        for s in ((-1, 1) if E["pres"] == G else (1, -1)):
            f.coussin(V(s * x, y - .036, (z0 + z1) / 2), GA, AVANT, HAUT, (l, (z1 - z0) / 2, .036)); f.tube(V(s * x, .14, z0 + .16), V(s * x, .14, z1 - .16), .022, f.t["cadre2"])
            for z in (z0 + .16, z1 - .16): f.tube(V(s * x, .04, z), V(s * x, y - .07, z), .028, f.t["cadre"]); f.tube(V(s * x - .13, .03, z), V(s * x + .13, .03, z), .026, f.t["cadre2"])
    return b
BOIS, BOIS2 = (176, 148, 110), (150, 124, 92)
def chaise(f, x, z, dos, y=.45, l=.20):
    """Une chaise en bois, le dossier du côté « dos » (un vecteur à plat)."""
    c = V(x, y, z); u = unit(V(*dos)); w = np.cross(HAUT, u); f.boite(c - HAUT * .018, w, u, HAUT, (l, .20, .018), BOIS); e_ = l - .025
    for a in (-1, 1):
        for b in (-1, 1): e = c + w * a * e_ + u * b * .175; f.tube(e - HAUT * .02, V(e[0], .015, e[2]), .016, BOIS2)
        e = c + w * a * e_ + u * .185; f.tube(e, e + HAUT * .44 + u * .05, .016, BOIS2)
    for h in (.20, .32, .43): e = c + u * (.185 + .05 * h / .44) + HAUT * h; f.tube(e - w * e_, e + w * e_, .014, BOIS)

# ---------------------------------------------------------------- au sol : à plat ventre, sur le côté
BL = lambda y, c=(-.5, .5, -.4): ("m", -.20, y, 1.80, c, (0, -1, 0), (.06, 0, 1))      # les mains loin devant la tête
fx("Superman Push-Up", [PL(.180, yc=.150, aD=BL(.045), tt=-10), PL(.36, yc=.155, by=.035, aD=BL(.045), tt=-6)], M_support("tapis", z0=-.20, z1=2.05, l=.36), -62, 10, **O_)
SUPM = lambda t, a, e, y: S((0, y, 0), t, (t - 90 - e, 5, 3, 45), aD=(a, 12, 5, 0, -90), tt=-10); fx("Superman", [SUPM(89, 172, 0, .115), SUPM(70, 176, 13, .125)], M_support("tapis", z0=-1.05, z1=1.20, l=.36), -106, 10)
def M_curl_bande_banc(f, d, m, p, q, E):
    """Un banc derrière les pieds ; l'élastique, noué au bas de son pied, tient les deux chevilles."""
    tapis(f, -.98, .98, .34); M_banc_plat(.46, -2.35, -1.22)(f, d, m, p, q, E); o = V(0, .17, -1.32); f.tube(o - HAUT * .02, o + HAUT * .02, .040, f.t["coussin"], bouts=False)
    for i in (1 - E["pres"], E["pres"]): k = p.J[10 + 3 * i]; u = unit(p.J[9 + 3 * i] - k); ch = k + u * .045; T = m if i == E["pres"] else f; T.tube(ch, o, .0085, ROUGE, reflet=False); T.tube(ch - u * .025, ch + u * .025, .058, T.t["coussin"], bouts=False)
FRONT_ = ("m", -.05, .055, .68, (-1, 0, .7), (0, -1, 0), (1, 0, .2)); fx("Band Lying Leg Curl", [S((0, .115, 0), 89, (0, 4, f_a, 20), aD=FRONT_, tt=-4) for f_a in (4, 96)], M_curl_bande_banc, -106, 8)
# l'adduction sur le côté : appuyé sur le coude, la jambe du dessus pliée, son pied posé devant ; celle du dessous monte
HB_ = dict(b=(0, .20, 0), t=-76, deg=-90); SOLA = M_support("tapis", z0=-1.05, z1=1.08, l=.38)
SA_ = lambda a: couche(**HB_, jD=(0, -14 - a, 3, 20), jG=("s", (-.62, .42, .66), (.12, -.93, .35), (-.34, -.08, .94)), aD=("m", -.02, .295, -.755, (0, -1, -.6), (0, .6, .8), (.35, .75, -.45)), aG=("m", -.22, .045, -.30, (-.2, 1, -.4), (0, -1, 0), (-.75, 0, -.55)))
fx("Side Lying Hip Adduction", g_tete([SA_(0), SA_(19)], (-26, -26)), SOLA, 68, 12, **O_); fx("Side-Lying Hip Adduction Hold", g_tete([SA_(18), SA_(19)], (-26, -26)), SOLA, 68, 12, **O_)
# le crunch sur le côté : les jambes restent au sol l'une sur l'autre, le buste monte de côté
WS_ = lambda x, y, z: (y - .20, .20 - x, z); VS_ = lambda x, y, z: (y, -x, z)
CL_ = lambda a, tt: S((0, .20, 0), -90, (30, 2, 46, 30), (24, -11, 40, 30), aD=("m", *WS_(-.36, .045, -.40), VS_(-.2, .3, -1), VS_(0, -1, 0), VS_(-1, 0, .3)), aG=TETE, tl=a, tt=tt)
fx("Side Crunch", tourne_g(g_poses(CL_(0, 6), CL_(34, 12)), AVANT, 90, [0, .20, 0]), SOLA, 58, 24, vue="face", mains="ouvertes")

# ---------------------------------------------------------------- les abdos
QN = (90, 3, 90, 40); fx("Knee Tuck Crunch", [Z(3, QN, aD=CROIX, tt=12), Z(36, QN, aD=CROIX, tt=32)], TAPIS, -62, 12)
BANC_A = M_banc_plat(.46, -.86, .10, .15); BMA = lambda z=-.24, x=.185: ("m", -x, .485, z, (-.5, .3, -1), (0, -1, 0), (-.45, 0, -.9))
def SB_(t, jD, jG=None, aD=None, tt=4): a = lambda j: j if j is None else (j[0] + t,) + tuple(j[1:]); return S((0, .565, -.04), t, a(jD), a(jG), aD=aD or BMA(), tt=tt)
LJ, PL_ = (72, 3, 8, 45), (148, 3, 104, 35); LJ2 = (66, 3, 4, 45)
fx("Seated Alternate Crunches", [SB_(-16, PL_, LJ2), SB_(-36, LJ, LJ), SB_(-16, LJ2, PL_)], BANC_A, -58, 8, mains="ouvertes")
fx("Seated Reverse Circle Crunches", [SB_(-16, (122, 1, 6, 45), aD=BMA(-.20)), SB_(-30, (88, 26, 8, 45), aD=BMA(-.20)), SB_(-38, (62, 14, 8, 45), aD=BMA(-.20))], BANC_A, -46, 10, mains="ouvertes")
IO_ = lambda t, j, z, y=.045: Z(90 + t, j, aD=("m", -.25, y, z, (-.5, .1, -.9), (0, -1, 0), (-.5, 0, .85)), tt=2); fx("Leg In and Out", [IO_(-40, (1, 2, 5, 45), -.40), IO_(-17, (56, 3, 124, 30), -.28, .06)], TAPIS, -64, 10, mains="ouvertes")

# ---------------------------------------------------------------- pompes
DOS_MAIN = ("m", -.235, .050, NH + .02, (-.6, .3, -1), (0, 1, 0), (.95, 0, .30)); fx("Reverse Wrist Push-Up", [BASSE(aD=DOS_MAIN), VERTE(aD=DOS_MAIN)], SOLP, *PV, temps=[0, 1], **O_)
def PKB(y=.46, x=.33, h=None):
    """La pompe en pointe entre deux appuis surélevés : la tête descend entre eux."""
    k = lambda b, t: S(b, t, ("p", -(x - .02), y + .125, -.60, (-.1, -.3, 1), ORT), aD=("m", -x, y + .045, .56, (-.8, .55, -.4), (0, -1, 0), (.05, 0, 1)), tt=0); return [k((0, y + .82, -.10), 148), k((0, y + .56, .10), 163)]
fx("Pike Push-Up Between Benches", PKB(), M_bancs_longs(), -60, 8, **O_)
fx("Pike Push-Up Between Chairs", PKB(.45, .36), lambda f, d, m, p, q, E: [chaise(f, s * .42, z, (s, 0, 0)) for s in ((-1, 1) if E["pres"] == G else (1, -1)) for z in (-.62, .66)], -60, 10, **O_)
def M_paralleles(y=1.06, x=.27, l=.42):
    """Deux barres parallèles posées au sol."""
    def b(f, d, m, p, q, E):
        for s in ((-1, 1) if E["pres"] == G else (1, -1)):
            z = p.prise[G if s == 1 else D][0][2]; T = m if (s == 1) == (E["pres"] == G) else f; T.tube(V(s * x, y, z - l), V(s * x, y, z + l), .0190, T.t["cadre"])
            for k in (-1, 1): f.tube(V(s * x, y, z + k * l), V(s * (x + .04), .03, z + k * (l + .05)), .022, f.t["cadre"]); f.tube(V(s * x - .16, .025, z + k * (l + .05)), V(s * x + .20, .025, z + k * (l + .05)), .024, f.t["cadre2"])
    return b
PD_ = lambda ye, z: PLAN(ye, z, (-2, 2, 2, 60), yh=1.06, ouvre=.27, paume=(1, 0, 0), doigts=(0, -1, .25), coude=(-.25, .5, -1)); fx("Planche Dips", [PD_(1.06 + .455, .26), PD_(1.06 + .215, .27)], M_paralleles(), -62, 5)

# ---------------------------------------------------------------- jambes : fessiers, ischios, adducteurs
def M_anneaux_pieds(y=2.2, z=.80):
    """Un anneau sous chaque talon, pendu par sa sangle."""
    def x(f, d, m, p, q, E):
        for i, s in ((D, -1), (G, 1)):
            t = m if i == E["pres"] else f; k = p.J[10 + 3 * i]; h = V(s * .11, y, z); u = unit(k - p.J[9 + 3 * i]); v = unit(h - k); w = unit(u - (u @ v) * v); c = k + v * .062 + w * .012; C = lambda: t.chemin([tuple(map(float, e)) for e in t.cercle(c, w, .098)]); t.tube(c + v * .098, h, .0065, t.t["coussin"], reflet=False); t.c.drawPath(C(), t.trait(5.6)); t.c.drawPath(C(), t.trait(3.2, t.t["corde"]))
        f.tube(V(-.30, y, z), V(.30, y, z), .018, f.t["cadre"])
    return x
pareil("Ring Leg Curl", "Suspension Leg Curl", tout(TAPIS, M_anneaux_pieds()))
def M_bande_kick(f, d, m, p, q, E):
    """L'élastique sous les deux mains, passé derrière la semelle du pied qui pousse."""
    tapis(f, -.80, .92, .34); a, o = p.J[13], p.J[18]; t = unit(o - a); s = unit(a - p.J[12]); n = unit(s - (s @ t) * t); w = (a + o) / 2 + n * .040; [(m if i == E["pres"] else f).tube(p.prise[i][0] + V(0, -.012, -.02), w, .0085, ROUGE, reflet=False) for i in (D, G)]; m.tube(w - GA * .05, w + GA * .05, .0095, ROUGE, reflet=False)
fx("Kneeling Resistance Band Glute Kickback", [QG(au_sol(.52), (80, 3, 88, 82), **O_), QG(au_sol(.52), (-14, 3, 5, 15), **O_)], M_bande_kick, -104, 8, **O_)
def HAB(a, tl): return S((0, .94, 0), 3, ("p", -.08, .085, 0), (6, a, 3, 5), (3, 9, 8), (3, 9, 8), tl=tl, cou=.6)
MB_ = lambda g, i, s: tient_montant(g, i, (s * .79, 1.40, -.01))
fx("Band Hip Abduction", MB_(g_poses(HAB(-3, 0), HAB(36, -4)), D, -1), M_bande_montant(-.79), 30, 5); fx("Resistance Band Hip Adduction|Banded Standing Hip Adduction", MB_(g_poses(HAB(26, 0), HAB(-12, 0)), G, 1), M_bande_montant(.79), -30, 5)
LB = lambda a, b: S((0, .94, 0), 1, (2, a, 3, 10) if a > 5 else ("p", -.10, CH, 0), (2, b, 3, 10) if b > 5 else ("p", .10, CH, 0), aD=(2, 9, 8), tl=(a - b) * .10, cou=.6); fx("Standing Hip Abduction", [LB(32, 0), LB(0, 0), LB(0, 32)], M_bande_cuisses("chevilles"), 12, 4)
# l'extension inversée : couché sur un banc incliné, la tête en bas ; les jambes montent dans la ligne du dos
def g_inverse_banc(t, b=(0, .88, -.10), main=("m", -.20, .40, .56, (-1, .1, .3), (1, 0, 0), (0, -1, .1))): return g_poses(S(b, t, (96, 3, 14, 4), aD=main, tt=-14), S(b, t, (-2, 3, 3, 50), aD=main, tt=-14))
def M_banc_tete_bas(t, bout=.62, assise=True):
    """Le dossier d'un banc incliné : les hanches en haut, la tête en bas ; l'assise au bout."""
    dos, dev = _buste(t)
    def x(f, d, m, p, q, E):
        b = (p.J[8] + p.J[11]) / 2; o = b + dev * .150; f.coussin(o + dos * .33, GA, dos, dev, (.140, .36, .036)); c = o + dos * .30 + dev * .05; f.tube(V(0, .04, -.34), V(0, .04, 1.02), .030, f.t["cadre2"]); [f.tube(V(-.24, .035, z), V(.24, .035, z), .028, f.t["cadre2"]) for z in (-.32, 1.0)]; f.tube(c, V(0, .05, c[2] - .10), .028, f.t["cadre"])
        if assise: e = o + dos * .74; f.coussin(V(0, .36, e[2] + .20), GA, AVANT, HAUT, (.140, .17, .036)); f.tube(V(0, .33, e[2] + .18), V(0, .05, e[2] + .30), .028, f.t["cadre"]); f.tube(o + dos * .60 + dev * .05, V(0, .32, e[2] + .14), .024, f.t["cadre"])
        else: e = o + dos * .86 + dev * .02; f.tube(o + dos * .40 + dev * .05, e, .028, f.t["cadre"]); f.tube(e, V(0, .05, e[2] + .10), .026, f.t["cadre"]); [f.tube(e + dos * k - GA * .21 - dev * .05, e + dos * k + GA * .21 - dev * .05, .046, f.t["coussin"]) for k in (-.10, .06)]; [f.tube(b + dev * .15 + GA * s * .13 + dos * .06, b + dev * .15 + GA * s * .30 + dos * .06, .020, f.t["poids"]) for s in (-1, 1)]
    return x
fx("Bench Reverse Hyperextension", g_inverse_banc(120), M_banc_tete_bas(120), -108, 6, vignette=0)
fx("45-Degree Reverse Hyperextension", g_inverse_banc(130, (0, .86, -.12), ("m", -.17, .27, .52, (-1, .1, -.1), (0, -1, .3), (.5, -.2, .8))), M_banc_tete_bas(130, assise=False), -108, 6, vignette=0)

# ---------------------------------------------------------------- des bras refaits sur un geste qui existe déjà
def bras_refaits(geste, spec, cotes=(D, G)):
    """Le même geste, mais les bras vont où dit spec(c, p, i, q) -> poignet, côté du coude, paume, doigts (None : dans l'axe de l'avant-bras)."""
    def h(c, q):
        p = geste(c, q); pl = list(getattr(p, "plates", (False, False)))
        for i in cotes:
            po, pole, n, do = spec(c, p, i, q); ep = p.J[2 + 3 * i]; po = V(*po); v = po - ep; l = float(np.linalg.norm(v)); m = (c.bras + c.avantbras) * .998; po = ep + v / l * m if l > m else po; co = deux_os(ep, po, c.bras, c.avantbras, V(*pole)); do = unit(V(*do)) if do is not None else unit(po - co); n = V(*n); n = unit(n - (n @ do) * do); pouce = np.cross(do, n) * (1 if i == D else -1)
            p.J[3 + 3 * i], p.J[4 + 3 * i] = co, po; p.prise[i] = (po + c.k * (do * .076 + n * .030), pouce, do, n); p.M[i] = X_.poing(po, do, n, pouce, c.k); pl[i] = False
        p.plates = tuple(pl); return p
    return h
def autre_geste(noms, modele, f, mat=None, vue=None, **o):
    """Comme un autre exercice de la bibliothèque (son nom anglais), son geste repris par f."""
    def r_(l, n):
        import regles; m = next(x for x in regles.ligne(None).values() if x[2].strip().lower() == modele.lower()); g, t, tour, pl, k = regles.decrire(m); tour, pl = vue or (tour, pl); return f(g), mat or t, tour, pl, dict(k, **o)
    R.insert(0, (re.compile("^(?:" + "|".join(re.escape(x.strip().lower()) for x in noms.split("|")) + ")$"), None, None, r_))
cote_ = lambda i: -1 if i == D else 1

# ---------------------------------------------------------------- dos
def PCH(a, aD, **k): u = lambda l: (0, .09 + l * cs(a), -l * sn(a)); return S(u(JB * .998), -a, ("p", -.10, .09, 0, (-.1, sn(a), cs(a)), (0, sn(a) * .96, cs(a))), aD=aD, **k)      # le corps droit, penché en arrière sur les talons
fx("Suspension Row", [PCH(46, ("m", -.17, 1.47, -.585, (-.3, -1, 0), (1, 0, 0), (0, .72, .70)), tt=6), PCH(23, ("b", -.17, .19, .215, (-1, -.8, .35), (0, 0, -1), (.35, .9, 0)), tt=4)], M_sangles(2.45, .42, .11), -104, 4)
def SIR_(a): y, z = .52 - JB * .998 * sn(a), .87 - JB * .998 * cs(a); return S((0, y, z), -90 - a, ("p", -.09, .52, .87, (0, 1, .2), (0, 1, .1)), aD=("m", -.205, .715, -.46, (-.75, -1, .25), (1, 0, 0), (0, 1, 0)), tt=6, cou=.12)
fx("Suspension Inverted Row", [SIR_(14), SIR_(-1)], tout(M_banc_plat(.42, .74, 1.62), M_sangles(2.35, -.46, .205)), -104, 5)
GENOU_ = ("p", .11, .07, -.58, (0, -1, .1), (0, -.35, -.94)); BKP = lambda aG, t: S((0, .47, -.05), t, ("p", -.11, CH, .36, (-.05, .1, 1)), GENOU_, aD=("m", -.15, .56, .28, (-.6, .2, -.6), (0, -1, 0), (.1, -.1, 1)), aG=aG, tt=-4)
fx("One-Arm Band Kneeling Lat Pulldown", [BKP(("m", .19, 1.19, .70, (.5, -1, -.2), (-1, 0, 0), (0, .45, .9)), 30), BKP(("m", .265, 1.00, .34, (.5, -1, -.5), (-1, 0, 0), (0, .75, .65)), 30)], tout(M_support("tapis", z0=-.85, z1=.62, l=.34), M_montant_bande((.12, 1.58, 1.34), G)), -116, 5)
BPB = lambda aD: S((0, .855, -.20), 74, f_(.16), aD=aD, tt=-14); fx("Band Bent Over Lat Pulldown", [BPB(("m", -.17, 1.055, .80, (-.6, -1, -.1), (.15, -1, 0), (0, .1, 1))), BPB(("m", -.265, .965, .42, (-1, -.55, -.5), (.35, -1, 0), (.1, .1, 1)))], M_montant_bande((0, 1.12, 1.46)), -112, 5)
fx("Dumbbell Rear Delt Row", g_appui_banc("pro", (.36, .10), True), tout(M_banc_plat(.46, -.62, .62, .14), M_halteres(seul=G)), -116, 8); pareil("Cable Rear Delt Row", "Seated Cable Wide Grip Row")
FKB = lambda aG: S((0, .80, -.12), 54, ("p", -.13, CH, .26, (-.1, 0, 1)), ("p", .13, .13, -.55, (.1, -.2, 1), (0, -.8, .6)), aD=("m", -.145, .575, .165, (-.8, 0, -.5), (.1, -1, -.2), (.1, -.35, 1)), aG=aG, tt=-10); fx("Bent Over Kettlebell Row", [FKB(("m", .19, .575, .30, (.4, 0, -1), (-1, 0, 0), (0, -1, 0))), FKB(("m", .215, .85, -.02, (.35, .5, -1), (-1, 0, 0), (0, -1, .1)))], M_kettles(seul=G), -112, 7)
SOLK = lambda x: ("m", -x, .325, .235, (-.6, 0, -.5), (1, 0, 0), (0, -1, 0)); HTK = lambda x: ("m", -x, .665, .02, (-.5, .6, -1), (1, 0, 0), (0, -1, .1)); GOR = lambda a, b, vr: S((0, .60, -.22), 58, f_(.34, g=(-.45, 0, 1)), aD=a, aG=miroir(b), vr=vr, tt=-14)
fx("Gorilla Row|Kettlebell Gorilla Row", [GOR(SOLK(.13), HTK(.21), -9), GOR(SOLK(.13), SOLK(.13), 0), GOR(HTK(.21), SOLK(.13), 9)], M_kettles(), -52, 8, vue="face")

# ---------------------------------------------------------------- épaules, triceps
HAUT_S = lambda c, p, i, q: (p.J[2 + 3 * i] + HAUT * BR * .985 - V(0, 0, .015), (cote_(i) * .9, 0, -.4), (0, 0, 1), (0, 1, 0))
autre_geste("Dumbbell Overhead Squat", "Barbell Overhead Squat", lambda g: bras_refaits(g, HAUT_S), M_halteres()); autre_geste("Dumbbell Overhead Lunge", "Dumbbell Lunges", lambda g: bras_refaits(g, HAUT_S), M_halteres())
BTE = M_montant_bande((0, .24, -1.02)); fx("Overhead Band Triceps Extension", [NB_(1, 0), NB_(0, 0)], BTE, 62, 5)
RDF = lambda aD: S((0, .86, -.16), 62, f_(.17), aD=aD, aG=(3, 9, 8), tt=-10); fx("One-Arm Cable Rear Delt Fly", tient_montant(g_poses(RDF(("m", .05, .62, .36, (-.7, .5, -.3), (.2, 0, -1), (.5, -1, .1))), RDF(("m", -.71, 1.12, .21, (-.2, .3, -1), (0, -.3, -1), (-1, 0, 0)))), G, (.76, 1.17, .29)), M_poulie((.68, .16, .46), "etrier", une=D), 24, 6)
def M_tsunami(x0=.62, demi=.98):
    """Une longue barre nue ; de chaque côté, un petit disque pend à une sangle."""
    def x(f, d, m, p, q, E):
        a, b = p.prise[D][0], p.prise[G][0]; o = (a + b) / 2; u = unit(b - a); m.tube(o - u * demi, o + u * demi, .0150, m.t["poids"])
        for s in (-1, 1): k = o + u * s * x0; e = k + BAS * .24; [m.tube(k + u * w * .018, e, .0060, (196, 156, 60), reflet=False) for w in (-1, 1)]; m.disque(e + BAS * .115, GA, .115, .036, m.t["poids"]); m.tube(e + BAS * .115 - GA * .03, e + BAS * .115 + GA * .03, .020, (196, 156, 60), reflet=False)
    return x
pareil("Tsunami Overhead Press", "Barbell Overhead Press", M_tsunami(), (-24, 4))
def M_plaque_face(r=.17):
    """Un disque tenu par ses bords, à deux mains : sa face regarde droit devant les bras."""
    def x(f, d, m, p, q, E): a, b = p.prise[D], p.prise[G]; m.disque((a[0] + b[0]) / 2, unit(a[2] + b[2]), r, .035, m.t["poids"])
    return x
def g_disque_devant(tourne=0.):
    """Le disque monte devant, bras tendus ; en haut il peut tourner comme un volant."""
    def g(c, q):
        u = min(1., q / .56) if tourne else q; u = u * u * (3 - 2 * u) if tourne else u; r = max(0., (q - .56) / .44) if tourne else 0.; r = rad(tourne * r * r * (3 - 2 * r)); a = rad(mel(16, 92, u)); b = V(0, H0 - .004, 0); nu = b + HAUT * TR; d_ = V(0, -math.cos(a), math.sin(a)); h_ = V(0, math.sin(a), math.cos(a)); L = []
        for s in (-1, 1): e = GA * s * math.cos(r) + h_ * s * math.sin(r); w = nu + d_ * BR * .955 + e * .175; L.append(("m", *w, tuple(GA * s * .8 - h_ * .7), tuple(-e), tuple(d_)))
        return corps(c, tuple(b), 0, f_(.13), miroir(f_(.13)), *L, tt=4)
    return g
fx("Plate Front Raise", g_disque_devant(), M_plaque_face(), 40, 5, buste=True); fx("Plate Front Raise Drive", g_disque_devant(58), M_plaque_face(), 36, 5, buste=True, images=41)

# ---------------------------------------------------------------- dips au banc : les jambes tendues, les talons posés
fx("Seated Triceps Bench Dip", g_dips_banc(pieds_=(.085, .82)), M_support("banc", y=.44, z=-.10, l=.40), -56, 6, mains="ouvertes")
def M_lest_cuisses(f, d, m, p, q, E): h, k = (p.J[8] + p.J[11]) / 2, (p.J[9] + p.J[12]) / 2; u = unit(k - h); n = unit(HAUT - (HAUT @ u) * u); m.disque(h + (k - h) * .52 + n * .092, n, .165, .038, m.t["poids"])
fx("Weighted Bench Dips", g_dips_banc(pieds_=(.085, .82)), tout(M_support("banc", y=.44, z=-.10, l=.40), M_lest_cuisses), -56, 6, mains="ouvertes")

# ---------------------------------------------------------------- jambes
HBA = lambda a: S((0, .56, -.02), -14, (76, a, 84, 0), aD=("m", -.20, .485, -.27, (-.5, .3, -1), (0, -1, 0), (-.45, 0, -.9)), cou=.4, mains="ouvertes")
fx("Seated Band Hip Abduction", [HBA(3), HBA(34)], tout(M_banc_plat(.46, -.95, .22, .15), M_bande_cuisses()), 52, 12, vue="face", muscles={"gluteal": 1})
def LIBRE_(c, p, i, q): s = cote_(i); return p.J[2 + 3 * i] + unit(V(s * mel(.80, .30, q), -mel(.55, 1, q), -mel(.55, .06, q))) * BR * .97, (0, .3, -1), (-s, 0, 0), None
autre_geste("Dumbbell Suitcase Deadlift", "Dumbbell Deadlift", lambda g: bras_refaits(g, LIBRE_, (D,)), M_halteres(seul=G))
TKP = lambda bas: S((0, H0 - .004, 0), 2, f_(.11), ("p", .11, .185, -.055, (0, 0, 1), (0, -.68, .73)) if bas else ("p", .11, CH, 0, (0, 0, 1), (0, -.40, .92)), aD=(60, 4, 6)); TKG = tient_montant(tient_montant(g_poses(TKP(1), TKP(0)), D, (-.21, 1.35, .64)), G, (.21, 1.35, .64))
def _manchon(m, p): k, h = p.J[12], p.J[11]; u = unit(h - k); o = k + u * .035; m.tube(o - u * .035, o + u * .035, .068, m.t["coussin"], bouts=False); return o
def M_tke(f, d, m, p, q, E): o = _manchon(m, p); P = V(.10, .50, .36); m.cable([o + AVANT * .06, P]); colonne(f, 0, .64, _course(P, o, E, "c"), haut=2.12); f.tube(V(.10, .50, .62), P, .020, f.t["cadre2"]); poulie(f, P)
def M_tke_bande(f, d, m, p, q, E): o = _manchon(m, p); [f.tube(V(s * .21, 0, .64), V(s * .21, 2.12, .64), .030, f.t["cadre"], bouts=False) for s in (-1, 1)]; f.tube(V(-.21, 2.12, .64), V(.21, 2.12, .64), .028, f.t["cadre"]); f.tube(V(-.21, .50, .64), V(.21, .50, .64), .022, f.t["cadre2"]); [f.tube(V(s * .21, .04, .40), V(s * .21, .04, .90), .028, f.t["cadre2"]) for s in (-1, 1)]; m.tube(o + AVANT * .06, V(.08, .50, .64), .0085, ROUGE, reflet=False)
fx("Cable Terminal Knee Extension", TKG, M_tke, -66, 5); fx("Terminal Knee Extension", TKG, M_tke_bande, -66, 5)
SQP = lambda c, p, i, q: (p.J[2 + 3 * i] * V(0, 1, 1) + V(cote_(i) * .125, 0, 0) + unit(V(0, -1, mel(.26, .62, q))) * BR * .955, (cote_(i), 0, -.3), (0, 0, -1), None); autre_geste("Cable Squat", "Goblet Squat", lambda g: bras_refaits(g, SQP), M_poulie((0, .16, 1.10), "barre", demi=.24), (-62, 5))
def M_haltere_pieds(f, d, m, p, q, E): k = (p.J[10] + p.J[13]) / 2; u = unit(k - (p.J[9] + p.J[12]) / 2); w = unit((p.J[19] + p.J[18]) / 2 - k); haltere((k + u * .085 + w * .085, u, w, GA), m, m, .072)
LDB = lambda f_a: S((0, .56, 0), -24, (90 - 24, 2, f_a, 25), aD=("m", -.205, .485, -.40, (-.4, .3, -1), (0, -1, 0), (-.35, 0, -.95)), tt=8, mains="ouvertes"); fx("Dumbbell Seated Leg Extension", [LDB(84), LDB(12)], tout(M_banc_plat(.46, -.98, .40, .15), M_haltere_pieds), -62, 6)
TIB = lambda a: S((0, H0 + .112, .005), 0, ("p", -.10, CH + .112, 0, (0, 0, 1), (0, sn(a), cs(a))), aD=("m", -.20, 1.44, .478, (-.6, -1, -.1), (0, 0, 1), (0, 1, 0)), mains="ouvertes"); fx("Standing Tibialis Raise", [TIB(-42), TIB(-1)], tout(M_caisse((0, .053, -.075), (.24, .047, .11)), M_support("mur", z=.535)), -100, 5, vue="face", muscles={"tibialis": 1})

# ---------------------------------------------------------------- sur le côté
def COTT(top=0.):
    """Gainage latéral bras tendu, la main droite au sol ; la jambe du dessus monte de « top » degrés."""
    ny, fy = .750, .125; hb = fy + (ny - fy) * JB / (TR + JB); al = math.degrees(math.asin((ny - fy) / (TR + JB))); z = .02 + JB * cs(al); ne = V(0, ny, z + TR * cs(al)); ep = ne + V(0, -cs(al), sn(al)) * c_.epaule
    return couche((0, hb, z), 90 - al, 90, (0, -4.8, 1, 8), (0, -4.8 + top, 1, 8), ("m", 0, .045, ep[2] + .02, (0, 0, -1), (0, -1, 0), (.9, 0, .3)), ("b", -.40, .02, .175, (.2, -.5, 1), (0, 0, -1), (-.6, .5, -.4)), tt=2)
fx("Side Plank Hip Abduction", [COTT(0), COTT(36)], SOLC, 64, 12, vue="dos")
AL_ = lambda a: couche(**HB_, jD=(28, -10, 84, 30), jG=(0, a, 2, 10), aD=("m", -.02, .295, -.755, (0, -1, -.6), (0, .6, .8), (.35, .75, -.45)), aG=("m", -.22, .045, -.30, (-.2, 1, -.4), (0, -1, 0), (-.75, 0, -.55)))
fx("Side Lying Hip Abduction", g_tete([AL_(4), AL_(50)], (-26, -26)), SOLA, -112, 12, **O_); fx("Side-Lying Hip Abduction Hold", g_tete([AL_(48), AL_(50)], (-26, -26)), SOLA, -112, 12, **O_)

# ---------------------------------------------------------------- élastiques : où ils sont vraiment noués
def M_bande_sous_banc(f, d, m, p, q, E):
    """L'élastique passe sous le banc ; un bout dans chaque main."""
    M_banc(0)(f, d, m, p, q, E); z = -.36; f.tube(V(-.165, .385, z), V(.165, .385, z), .0085, ROUGE, reflet=False)
    for i in (1 - E["pres"], E["pres"]): g, l, a, n = p.prise[i]; T = m if i == E["pres"] else f; e = V(cote_(i) * .165, .395, z); T.tube(e, g, .0085, ROUGE, reflet=False); m.tube(g - l * .055, g + l * .055, .0115, ROUGE, reflet=False)
DOS_CAGE = (0, 2.05, -.66); fx("Kneeling Band Abs Crunches", [GC(4, tt=8), GC(66, tt=22)], tout(TPG, M_bande(DOS_CAGE)), -62, 7); fx("Band Kneeling Twisting Crunch", [GC(4, tt=8), GC(58, tt=22, vr=-38)], tout(TPG, M_bande(DOS_CAGE)), -56, 9)
fx("Band Pulldown Behind Neck", g_tirage("genoux", .41, "pro", None, y1=None, nuque=True, z=(.06, -.05)), M_bande((0, 2.14, .04)), 160, 4); fx("Band Chest Fly", g_ecarte_poulie(1.30, -.08), M_bande((0, 1.36, -.92)), -42, 4)
pareil("Band Bench Chest Press", "Dumbbell Bench Press", M_bande_sous_banc)

# ================================================================ deuxième passage de comparaison
def repris(noms, f, equip=None):
    """Ce que la règle suivante décrit pour ces exercices, repris par f(geste, matériel, tour, plongée, options)."""
    def r_(l, n):
        for mo, mus, eq, g in R:
            if getattr(g, "reprise", False) or not mo.search(n) or not (mus is None or l[3] in mus) or not (eq is None or l[5] in eq): continue
            r = g(l, n)
            if r is not None and r[0] is not None: return f(*r[:4], dict(r[4]))
        return None
    r_.reprise = True; R.insert(0, (re.compile("^(?:" + "|".join(re.escape(x.strip().lower()) for x in noms.split("|")) + ")$"), None, equip and set(equip.split()), r_))
def vu(tour, pl=None, **o): return lambda g, m, t, p, k: (g, m, tour, p if pl is None else pl, {**k, **o})      # seul l'angle change
def avec(ajout, **o): return lambda g, m, t, p, k: (g, tout(ajout, m), t, p, {**k, **o})      # du matériel en plus
def renomme(noms, autre, equip=None, mat=None, f=None, vue=None, **o):
    """Décrit comme si l'exercice portait un autre nom anglais (et un autre matériel)."""
    def r_(l, n): import regles; l2 = list(l); l2[2] = autre; l2[5] = equip or l[5]; g, t, tour, pl, k = regles.decrire(l2); tour, pl = vue or (tour, pl); return (f(g) if f else g), mat or t, tour, pl, dict(k, **o)
    R.insert(0, (re.compile("^(?:" + "|".join(re.escape(x.strip().lower()) for x in noms.split("|")) + ")$"), None, None, r_))
def enchaine(g, cible, part=.55):
    """Le geste g en entier, puis les mains continuent jusqu'à cible(c, p, i) -> poignet, côté du coude, paume."""
    def h(c, q):
        if q <= part: u = q / part; return g(c, u)
        u = (q - part) / (1 - part); u = u * u * (3 - 2 * u); p = g(c, 1.); w0 = [p.J[4].copy(), p.J[7].copy()]
        def sp(c, p, i, q): w1, pole, n = cible(c, p, i); return w0[i] + (V(*w1) - w0[i]) * u, pole, n, None
        return bras_refaits(lambda c, q: p, sp)(c, q)
    return h
BAS_ = lambda c, p, i, q: (p.J[2 + 3 * i] + BAS * BR * .985 + GA * cote_(i) * .02, (cote_(i) * .3, 0, -1), (-cote_(i), 0, 0), None)      # les bras pendent, droits
DEVANT_ = lambda c, p, i, q: (p.J[2 + 3 * i] + AVANT * BR * .97 + BAS * .03, (cote_(i) * .5, -1, 0), (0, -1, 0), None)      # tendus droit devant
NUQUE = lambda p: p.J[1]
# ---------------------------------------------------------------- ponts et hip thrusts
SOLB = dict(aD=("m", -.30, .045, -.01, (-.6, .5, -.3), (0, -1, 0), (-.08, 0, 1)), mains="ouvertes")      # les bras à plat au sol, le long du corps
def PW_(r, zD, zG): f_z = lambda z: ("p", -.13, CH + (.012 if z > .5 else 0), z, (-.1, 1, .4), (0, mel(-.42, .72, min(1, max(0, (z - .36) / .4))), .8)); return ZN(r, f_z(zD), miroir(f_z(zG)), tt=8, **SOLB)
fx("Glute Bridge Walkout", [PW_(-31, .34, .34), PW_(-27, .56, .34), PW_(-21, .56, .76), PW_(-13, .82, .76)], TAPIS, -100, 9, images=41)
GM_ = lambda d, g: ZN(-30, (100, 3, 92, 10) if d else pied(.38), (100, 3, 92, 10) if g else miroir(pied(.38)), tt=8, **SOLB); fx("Glute Bridge March", [GM_(1, 0), GM_(0, 0), GM_(0, 1)], TAPIS, -100, 9)
PB_ = ("p", -.11, .545, .40, (-.1, 1, .1), (0, .72, .69)); fx("Glute Bridge on Bench", [ZN(0, PB_, tt=8, **SOLB), ZN(-31, PB_, tt=8, **SOLB)], tout(M_support("tapis", z0=-1.02, z1=.24, l=.34), M_banc_marche(.46, .49)), -100, 8)
def tient_disque(g, r=.17):
    """Un disque posé sur les hanches, tenu à deux mains par ses bords."""
    c_h = lambda p: (p.J[8] + p.J[11]) / 2 + p.dev * .150 + p.dos * .075
    return bras_refaits(g, lambda c, p, i, q: (c_h(p) + p.lat * cote_(i) * .165 + p.dos * .085, tuple(p.lat * cote_(i) + p.dev * .35), tuple(-p.lat * cote_(i)), tuple(-p.dos))), lambda f, d, m, p, q, E: m.disque(c_h(p), p.dev, r, .038, m.t["poids"])
def _grenouille(g, m, t, p, k): g2, dq = tient_disque(g); return g2, tout(m, dq), t, p, {x: y for x, y in k.items() if x != "mains"}
repris("Frog Pump", _grenouille)
HTU = lambda b, t, j: S(b, t, ("p", -.12, CH, .46, (-.1, 1, .3)), j, aD=("m", -.62, .455, -.455, (-.2, .4, -.7), (0, -1, 0), (-1, 0, .05)), tt=12); fx("Single Leg Hip Thrust", [HTU((0, .215, -.03), -56, (58, 3, 76, 15)), HTU((0, .50, .05), -90, (96, 3, 92, 15))], M_banc_travers(), -104, 6)
fx("Kneeling Hip Thrust", [GN(-56, 14, CROIX, tt=2), GN(1, 2, CROIX, tt=2)], M_support("tapis", z0=-.85, z1=.40, l=.34), -112, 7)
# ---------------------------------------------------------------- pompes
repris("Archer Push-Up", vu(-24, 16)); fx("Push-Up Plus", [BASSE(), VERTE(), PL(.628, aD=PB(.225), ep=(0, .05), tt=-14)], SOLP, *PV, temps=[0, .62, 1], **O_)
fx("Hand-Release Push-Up", [VERTE(), PL(.150, aD=PB(), tt=-12), PL(.150, aD=("m", -.27, .175, NH - .04, (-.7, .6, -.7), (0, -1, 0), (.05, 0, 1)), tt=-12)], SOLP, *PV, temps=[0, .64, 1], **O_)
DGT = lambda x: ("m", -x, .112, NH + .02, (-.75, .45, -.75), (0, -.78, -.62), (.04, -.62, .78)); fx("Finger Push-Up", [BASSE(aD=DGT(.25)), VERTE(aD=DGT(.225))], SOLP, *PV, **O_)
fx("Cobra Push-Up", [BASSE(), S((0, .765, .57), 117, PF(.09, .125), aD=PB(.225), tt=-10)], SOLP, *PV, **O_)
HND = lambda **k: dict(aD=("m", -.235, .045, 1.09, (-.7, .5, -.7), (0, -1, 0), (.05, 0, 1)), **k); fx("Modified Hindu Push-Up", [S((0, .86, .44), 136, ("p", -.09, .11, 0, (0, 0, 1), ORT), tt=-2, **HND()), PL(.235, tt=-22, **HND())], SOLP, *PV, **O_)
# ---------------------------------------------------------------- gainage : la main touche le pied d'en face, le genou va au coude d'en face
def TOU(s):
    h = au_sol(NH - .015); k = dict(jD=("p", -.10, .125, 0, (0, -.3, 1), ORT), jG=("p", .055, .125, .50, (.35, .4, 1), ORT), aD=("m", .03, .175, .60, (-.5, .3, -.7), (.6, -.5, 0), (.25, -.55, -.75)), aG=miroir(h))
    if s < 0: k = dict(jD=miroir(k["jG"]), jG=miroir(k["jD"]), aD=h, aG=miroir(k["aD"]))
    return S((0, .725, .50), 118, tt=-2, **k)
fx("Toe Touches", [TOU(1), PL(aD=au_sol(NH - .015), by=.05), TOU(-1)], M_support("tapis", z0=-.18, z1=1.62, l=.36), -58, 11, **O_)
CXG = lambda s: (lambda a, b: PL(jD=a if s > 0 else b, jG=miroir(b if s > 0 else a), by=.07, vh=-16 * s, vr=0))(("p", .10, .24, .80, (.25, -.35, 1), (0, -.35, -.9)), ("p", -.10, .125, .05, (-.1, -1, .4), ORT)); fx("Opposite Side Elbow to Knee", [CXG(1), CXG(-1)], SOLP, -52, 11, **O_)
# ---------------------------------------------------------------- élastiques
MNU = ("b", -.055, .125, .165, (-.55, -1, .35), (-.3, 0, -1), (.75, .35, -.55))
def M_bande_nuque(f, d, m, p, q, E):
    """L'élastique, sous les deux pieds, passe derrière la nuque ; les mains le tiennent devant les épaules."""
    n0 = p.J[1] + p.dos * .055 - p.dev * .070
    for i in (1 - E["pres"], E["pres"]): T = m if i == E["pres"] else f; g = p.prise[i][0]; T.tube(p.J[10 + 3 * i] + V(0, -.075, .05), g, .0085, ROUGE, reflet=False); T.tube(g, n0 + p.lat * cote_(i) * .06, .0085, ROUGE, reflet=False)
    f.tube(p.J[10] + V(0, -.078, .05), p.J[13] + V(0, -.078, .05), .0085, ROUGE, reflet=False)
repris("Band Good Morning", lambda g, m, t, p, k: (bras_refaits(g, lambda c, p, i, q: (p.J[1] + p.dos * MNU[1] + p.dev * MNU[2] + p.lat * cote_(i) * MNU[3], tuple(p.dos * -.55 - p.dev * .1 + p.lat * cote_(i) * .5), tuple(-p.dev), tuple(p.dos * .8 - p.lat * cote_(i) * .3 + p.dev * .2))), M_bande_nuque, t, p, k))
LCS = lambda f_a, aD: S((0, H0 - .004, 0), 3, f_(.10), (-3, 2, f_a, 20), aD=aD); fx("Band Standing Leg Curl (Under Foot)", [LCS(5, (3, 9, 8)), LCS(100, (3, 9, 8))], lambda f, d, m, p, q, E: (lambda k, u, s: (m.tube(k - u * .02, k + u * .02, .055, ROUGE, bouts=False), [m.tube(k + GA * e, s + GA * e, .0085, ROUGE, reflet=False) for e in (-.03, .03)]))(p.J[13] + (p.J[12] - p.J[13]) * .09, unit(p.J[12] - p.J[13]), p.J[10] + V(.02, -.078, .05)), -106, 5)
def M_cage_mollet(f, d, m, p, q, E):
    k = p.J[13]; u = unit(p.J[12] - k); ch = k + u * .045; [f.tube(V(s * .21, 0, .64), V(s * .21, 2.12, .64), .030, f.t["cadre"], bouts=False) for s in (-1, 1)]; f.tube(V(-.21, 2.12, .64), V(.21, 2.12, .64), .028, f.t["cadre"]); f.tube(V(-.21, .16, .64), V(.21, .16, .64), .022, f.t["cadre2"]); [f.tube(V(s * .21, .04, .40), V(s * .21, .04, .90), .028, f.t["cadre2"]) for s in (-1, 1)]; m.tube(ch - u * .025, ch + u * .025, .058, m.t["coussin"], bouts=False); m.tube(ch, V(.08, .16, .64), .0085, ROUGE, reflet=False)
fx("Band Standing Leg Curl (Low Anchor)", tient_montant(tient_montant(g_poses(LCS(5, (60, 4, 6)), LCS(98, (60, 4, 6))), D, (-.21, 1.33, .64)), G, (.21, 1.33, .64)), M_cage_mollet, -106, 5)
def M_velo_bande(f, d, m, p, q, E): o = V(0, .16, 1.66); TAPIS(f, d, m, p, q, E); portique(f, 0, 1.66, 2.40); f.tube(o - HAUT * .022, o + HAUT * .022, .037, f.t["coussin"], bouts=False); [((m if i == E["pres"] else f)).tube(p.J[19 if i == D else 18] * .45 + p.J[10 + 3 * i] * .55, o, .0085, ROUGE, reflet=False) for i in (D, G)]
repris("Band Bicycle Crunches", lambda g, m, t, p, k: (g, M_velo_bande, t, p, k))
YPA = S((0, H0 - .02, 0), 0, f_(.14), aD=("b", .06, .10, .30, (-1, .05, .45), (0, 0, 1), (1, 0, .1)), tt=2); YPB = S((0, H0 - .02, 0), 0, f_(.14), aD=(166, 27, 4, 0, -90), ep=(.03, 0), tt=2); fx("Resistance Band Y Press", [YPA, YPB], M_bande((0, 1.10, 1.32)), -138, 4, vue="dos")
def M_bande_inverse(f, d, m, p, q, E): o = V(0, .06, -.32); [((m if i == E["pres"] else f)).tube(p.J[10 + 3 * i] * .6 + p.J[19 if i == D else 18] * .4, o + GA * cote_(i) * .05, .0085, ROUGE, reflet=False) for i in (D, G)]
fx("Band Reverse Hyperextension", g_inverse_banc(120), tout(M_banc_tete_bas(120), M_bande_inverse), -108, 6, vignette=0)
def M_chaise_(z=-.18, l=.23): return lambda f, d, m, p, q, E: chaise(f, 0, z, (0, 0, -1), .45, l)
SLB = lambda f_a: S((0, .555, -.08), -3, ("p", -.13, CH, .33), (86, 2, f_a, 15), aD=("m", -.17, .60, .14, (-.7, 0, -.5), (0, -1, 0), (.1, -.2, 1))); fx("Band Seated Leg Curl", [SLB(58), SLB(112)], tout(M_chaise_(-.12), lambda f, d, m, p, q, E: (lambda k, u: (m.tube(k + u * .02, k + u * .07, .058, m.t["coussin"], bouts=False), m.tube(k + u * .045, V(.12, .17, 1.40), .0085, ROUGE, reflet=False), portique(f, .12, 1.40, 2.20)))(p.J[13], unit(p.J[12] - p.J[13]))), -104, 5)
EXR = lambda r: S((0, H0 - .004, 0), 0, f_(.13), aD=(2, 5, 90, r, 0)); fx("Band Standing External Rotation", [EXR(-26), EXR(50)], lambda f, d, m, p, q, E: f.tube(p.prise[D][0], p.prise[G][0], .0095, ROUGE, reflet=False), 118, 10, vue="dos", buste=True)
# ---------------------------------------------------------------- squats, fentes, soulevés
M_POST = lambda x, z: lambda f, d, m, p, q, E: portique(f, x, z, z + .80)
autre_geste("Assisted Pistol Squat", "Pistol Squat", lambda g: tient_montant(g, G, (.40, .98, .30)), M_POST(.40, .30)); repris("Pistol Box Squat", lambda g, m, t, p, k: (bras_refaits(g, DEVANT_), M_caisse((0, .205, -.40), (.25, .199, .20)), t, p, k))
def _shrimp(): A = pris(S((.02, H0 - .012, 0), 3, (6, 1, 128, 40), ("p", .05, CH, 0, (0, 0, 1)), aD=(3, 6, 8), aG=(84, 4, 4, 0, -90))); B = pris(S((.02, .475, -.215), 33, (8, 1, 140, 40), ("p", .05, CH, 0, (0, 0, 1)), aD=(3, 6, 8), aG=(120, 4, 4, 0, -90))); return [A, B]
fx("Shrimp Squat", _shrimp(), None, -58, 5)
def TRX_(a): u = lambda l: (0, .09 + l * cs(a), -l * sn(a)); return S(u(JB * .998), -a, ("p", -.11, .09, 0, (-.1, sn(a), cs(a)), (0, sn(a) * .96 - .30, cs(a))), aD=("m", -.13, 1.645, -.055, (-.6, -1, 0), (1, 0, 0), (0, .5, .86)), tt=4)
fx("Suspension Squat", [TRX_(20), S((0, .50, -.36), 12, ("p", -.13, CH, 0, (-.25, 0, 1)), aD=("m", -.13, 1.365, .165, (-.6, -1, 0), (1, 0, 0), (0, .69, .72)), tt=-2)], M_sangles(2.45, 1.30, .11), -62, 4)
def LAP(s):
    k = dict(jD=("p", -.62, CH, 0, (-.1, 0, 1)), jG=("p", .36, CH, .02, (.35, 0, 1)), aD=("m", .20, .155, .33, (-.6, .3, -.5), (.2, -.2, -1), (.35, -.9, 0)), aG=(-64, 30, 4, 0, 0))
    if s < 0: k = dict(jD=miroir(k["jG"]), jG=miroir(k["jD"]), aD=miroir(k["aG"]), aG=miroir(k["aD"]))
    return S((.22 * s, .56, -.10), 80, tt=-16, **k)
fx("Plyo Side Lunge", [LAP(1), S((0, 1.05, -.02), 6, (4, 25, 5, 45), aD=(8, 30, 8), tt=2), LAP(-1)], None, 14, 6, images=33)
renomme("Kettlebell Rear Lunge", "Goblet Rear Lunge", "kettlebell")
def M_baton(f, d, m, p, q, E): b = (p.J[8] + p.J[11]) / 2; (m if m.prof(b - p.dev) > m.prof(b + p.dev) else f).tube(b - p.dos * .13 - p.dev * .135, b + p.dos * .86 - p.dev * .135, .0125, BOIS)
def _baton(c, p, i, q): b = (p.J[8] + p.J[11]) / 2; X = p.lat * cote_(i); h = b + p.dos * (TR + .055 if i == D else .045) - p.dev * .135; do = -X; n = p.dev if i == D else -p.dev; return h - do * .076 * c.k - n * .030 * c.k, tuple(X * .8 + (p.dos * .8 if i == D else -p.dos * .1) - p.dev * .5), tuple(n), tuple(do)
repris("Hip Hinge", lambda g, m, t, p, k: (bras_refaits(g, _baton), M_baton, t, p, k)); repris("Bodyweight Single-Leg Romanian Deadlift", lambda g, m, t, p, k: (bras_refaits(g, BAS_), m, t, p, k))
repris("Split Squat Front Foot Elevated", lambda g, m, t, p, k: (bras_refaits(g, BAS_), tout(m, M_halteres(True)), t, p, k), "poids_corps")
def M_sac_nuque(f, d, m, p, q, E): c = p.J[1] + p.dos * .045 - p.dev * .105; T = m if m.prof(c) > m.prof(p.J[1]) else f; T.tube(c - p.lat * .30, c + p.lat * .30, .085, (150, 122, 84)); [T.tube(c + p.lat * s * .30, c + p.lat * s * .345, .030, (120, 96, 64)) for s in (-1, 1)]
repris("Sandbag Forward Lunge", lambda g, m, t, p, k: (bras_refaits(g, lambda c, p, i, q: (p.J[1] + p.dos * .035 + p.dev * .02 + p.lat * cote_(i) * .305, tuple(p.lat * cote_(i) * .5 - p.dos + p.dev * .2), tuple(-p.dev), tuple(p.dos))), M_sac_nuque, t, p, {x: y for x, y in k.items() if x != "mains"}))
autre_geste("Sumo Deadlift with Short Pull", "Sumo Deadlift", lambda g: enchaine(g, lambda c, p, i: ((cote_(i) * .15, p.J[1][1] - .13, p.J[1][2] + .165), (cote_(i), .9, .1), (0, 0, -1)))); repris("Clean Pull", lambda g, m, t, p, k: (enchaine(g, lambda c, p, i: ((p.J[4 + 3 * i][0], p.J[1][1] - .33, p.J[1][2] + .15), (cote_(i), .5, -.4), (0, 0, -1)), .62), m, t, p, k))
repris("Sissy Squat", lambda g, m, t, p, k: (tient_montant(g, G, (.30, 1.02, .26)), M_POST(.30, .26), t, p, k))
JPU = lambda y, j, w: S((0, y, .02), 2, j, aD=("m", -.25, 1.924, -.01, (-.9, -.2, -.35), (0, 0, 1), (0, 1, 0)), cou=.4, tt=w); fx("Jumping Pull-Up", [JPU(.868, ("p", -.12, CH, .03, (-.1, 0, 1)), 8), JPU(1.30, (6, 2, 26, 50), 0)], M_support("fixe", y=2.0), 158, 0)
repris("Chair Sit-to-Stand", lambda g, m, t, p, k: (g, M_chaise_(-.42), t, p, k)); fx("Chair Dip", g_dips_banc(y=.45), M_chaise_(-.19, .27), -56, 6, mains="ouvertes"); fx("Feet-Elevated Bench Dip", g_dips_banc(pieds_=(.505, .87)), tout(M_support("banc", y=.44, z=-.10, l=.40), M_support("banc", y=.42, z=1.0, l=.34)), -56, 6, mains="ouvertes")
HCI = lambda x, z: S((x, .925, z), -z * 95, f_(.21, g=(-.2, 0, 1)), aD=HAN, tl=-x * 80, cou=.5); fx("Hip Circles", [HCI(.095, -.02), HCI(.06, .07), HCI(-.06, .07), HCI(-.095, -.02)], None, 14, 4)
fx("Standing Forward Bend|Standing Forward Fold", [S((0, H0 - .004, 0), 2, f_(.08), aD=(4, 6, 6)), PLI(84, MS(.17, .40, .36)), PLI(158, MS(.17, .10, .17))], None, -62, 5, mains="ouvertes")
def M_pinces(r=.17): return lambda f, d, m, p, q, E: [((m if i == E["pres"] else f)).disque(p.prise[i][0] + BAS * (r - .035), GA, r, .034, m.t["poids"]) for i in (1 - E["pres"], E["pres"])]
renomme("Plate Pinch Squat", "Dumbbell Squat", "haltere", M_pinces())
fx("Standing Chest Opener", [S((0, H0 - .004, 0), 1, f_(.13), aD=(3, 8, 8)), S((0, H0 - .008, .01), -8, f_(.13), aD=("b", -.40, -.135, .085, (-.2, -.7, 1), (0, 0, 1), (-.75, 0, -.6)), ep=(0, -.045), tt=-14)], None, -40, 4, buste=True, mains="ouvertes")
def _epaule_kettle():
    sol = S((0, .56, -.27), 48, f_(.20), aD=("m", -.17, .322, .20, (-.5, 0, -1), (1, 0, 0), (0, -1, 0)), tt=-16); r_ = ("b", -.075, .165, .125, (-.75, -.35, .55), (.15, .25, -1), (.85, .1, -.25)); return [sol, S((0, H0 - .05, -.02), 6, f_(.20), aD=r_), S((0, .62, -.22), 16, f_(.20), aD=r_), S((0, H0 - .004, 0), 0, f_(.20), aD=("b", .545, .02, .165, (0, .2, 1), (0, 0, 1), (1, 0, 0)), ep=(.03, 0))]
def _boule(p, q, k): u = unit(p.J[4 + 3 * k] - p.J[3 + 3 * k]); return -p.prise[k][3] * .75 + BAS * .60 + COTE[k] * .30 if u[1] > .1 else BAS
fx("Double Kettlebell Clean and Thruster", _epaule_kettle(), M_kettles(None, _boule), -36, 5, temps=[0, .34, .62, 1], images=41)
# ---------------------------------------------------------------- abdos, dos, cou, épaules
fx("Decline Sit-Up", decline([Z(3, CD, tt=10), Z(82, CD, tt=14)]), M_decline(20, .72), -66, 7)
OTA = ("b", -.13, .20, .170, (-.55, -.7, .6), (0, 0, -1), (1, 0, -.1)); fx("Otis-Up", [Z(3, P0, aD=OTA, tt=12), Z(76, P0, aD=("b", .50, .06, .170, (0, .4, 1), (0, 0, -1), (1, 0, 0)), tt=6)], tout(TAPIS, lambda f, d, m, p, q, E: m.disque((p.prise[D][0] + p.prise[G][0]) / 2, unit(p.dev * (1 - q) + HAUT * q * 1.2), .165, .036, m.t["poids"])), -62, 9)
from regles_haut import _table
TBR = lambda b, t: S(b, t, ("p", -.14, CH, .47, (-.1, 1, .3)), aD=("m", -.26, .925, -.50, (-.8, -.5, .3), (0, 0, 1), (0, 1, 0)), tt=6, cou=.15); fx("Table Inverted Row", [TBR((0, .20, -.03), -68), TBR((0, .635, .0), -72)], _table(), -104, 4)
def _front(p): y = (p.J[14] + p.J[15]) / 2; h = unit(y - p.tete - p.regard * ((y - p.tete) @ p.regard)); return y + h * .040 + p.regard * .050, h
def M_disque_front(f, d, m, p, q, E): c, h = _front(p); m.disque(c, p.regard, .125, .034, m.t["poids"])
fx("Neck Curl", bras_refaits(g_poses(*[Z(0, pied(.40, .17), aD=CROIX, y=.565, z=-.12, tt=tt) for tt in (-34, 34)]), lambda c, p, i, q: (lambda F, X: (F[0] + X * .150 - F[1] * .070 + p.regard * .015, tuple(X * .9 + p.dev * .5 - p.dos * .3), tuple(-X), tuple(F[1])))(_front(p), p.lat * cote_(i))), tout(M_banc_plat(.46, -.62, .16), M_disque_front), -66, 6)
fx("Kettlebell Front Raise", g_leve("debout:2", (.03, -1, .16), (.02, .06, 1), (0, 0, -1), (0, -1, 0), l=.97, m=.17, coude0=(.6, 0, -.8), coude1=(.8, -.6, 0)), M_kettles(), -46, 4, buste=True)
def g_moulin():
    def B(s):
        k = dict(aD=("m", .26, .255, .16, (-.5, .2, -.6), (0, -.3, -1), (.42, -.85, -.32)), aG=("m", .27, 1.44, .28, (.3, 0, -1), (0, 0, 1), (.1, 1, 0))); k = k if s > 0 else dict(aD=miroir(k["aG"]), aG=miroir(k["aD"])); return S((0, .86, -.16), 98, f_(.40, g=(-.25, 0, 1)), vr=55 * s, tt=-4, **k)
    return [B(1), S((0, .895, 0), 0, f_(.40, g=(-.25, 0, 1)), aD=(0, 88, 3, 0, -90)), B(-1)]
fx("Bodyweight Windmill", g_moulin(), None, 16, 5, mains="ouvertes", images=33)
repris("JM Press", avec(lambda f, d, m, p, q, E: mt.chandelles(f)))

# ================================================================ troisième passage : figures, abdos, étirements, charges portées
from regles_poses import M_traineau, TIRR, QPR, AVP, _suspendu
OUVERTES = dict(mains="ouvertes")
def main_hanche(c, p, i, q): X = p.lat * cote_(i); return p.J[1] - p.dos * .42 + p.dev * .06 + X * .18, tuple(p.dos * .1 - p.dev * .4 + X), tuple(-X), tuple(-p.dos * .7 + p.dev * .4 - X * .4)
GROUPE_ = lambda ec=4: (104, ec, 124, 50)
fx("Straddle Planche", [PLAN(YP(.24), .24, GROUPE_(16)), PLAN(YP(.24), .24, (0, 40, 1, 60))], SOLG, -50, 14, **OUVERTES); fx("Full Planche|Planche", [PLAN(YP(.30), .30, GROUPE_()), PLAN(YP(.30), .30, (0, 1, 1, 60))], SOLG, -66, 7, **OUVERTES)
def _drapeau():
    k = lambda ec: S((0, 1.30, 0), 0, (0, ec, 1, 60), (0, 1, 1, 60), aD=("m", -.40, 1.30 + TR + .36, 0, (-.5, .2, -1), (0, 0, 1), (.1, .3, .95)), aG=("m", .40, 1.30 + TR + .36, 0, (.5, .2, -1), (0, 0, 1), (-.1, .3, .95)), tt=0); return tourne_g(g_poses(k(44), k(1)), AVANT, 90, [0, 1.30, 0])
fx("Flag|Human Flag", _drapeau(), lambda f, d, m, p, q, E: (f.tube(V(-(TR + .36 + .03), .0, .06), V(-(TR + .36 + .03), 2.35, .06), .030, f.t["cadre"]), f.disque(V(-(TR + .39), .03, .06), HAUT, .26, .05, f.t["cadre2"], trou=False)), 12, 3)
fx("L-Sit", [LS(-2), S((0, .345, -.05), 6, (138, 1, 138, 25), aD=LS(0)["aD"])], M_support("parallettes", m=.245, y=.26, z=0), -62, 9)
INS_ = lambda h: S((0, 1.012 + h, 0), 180, (26, 5, 96, 40), aD=("m", -.275, 1.044, 0, (-.4, 0, 1), (1, 0, 0), (0, 1, 0)), ep=(h, 0)); fx("Inverted Shrug", [INS_(0), INS_(.055)], mt.dips, -72, 4, vue="dos")
fx("Side Lying External Rotation", [COTE_((0, -4, 90, -62, 0), y=.655), COTE_((0, -4, 90, 58, 0), y=.655)], tout(M_banc_plat(.46, -1.0, .75, .17), M_HG), -62, 10, vue="face")
# ---------------------------------------------------------------- abdos au sol et au banc
CI_ = lambda a, b: Z(5, (a, 2, 3, 50), (b, 2, 3, 50), tt=8, **SOLB); fx("Scissors", [CI_(46, 8), CI_(8, 46)], TAPIS, -62, 12)
HS_ = lambda a, b: Z(4, (18, a, 3, 50), (24, b, 3, 50), tt=8, **SOLB); fx("Horizontal Scissor Kicks", [HS_(-10, -10), HS_(20, 20), Z(4, (24, -10, 3, 50), (18, -10, 3, 50), tt=8, **SOLB)], TAPIS, -40, 26)
fx("Seated Flutter Kick", [SB_(-36, (100, 3, 6, 45), (68, 3, 6, 45)), SB_(-36, (68, 3, 6, 45), (100, 3, 6, 45))], BANC_A, -58, 8, **OUVERTES)
fx("Seated Leg Raise", [SB_(-38, (60, 2, 4, 45)), SB_(-18, (152, 3, 104, 35))], BANC_A, -58, 8, **OUVERTES)
fx("V-Sit Crunch", [IO_(-22, (1, 2, 3, 50), -.30, .055), IO_(-20, (70, 2, 4, 50), -.28, .06)], TAPIS, -62, 10, **OUVERTES)
fx("Six-Inch Hold", [Z(r, (a, 1, 3, 50), y=.565, tt=8, aD=("m", -.170, .430, -.06, (-.8, .3, -.4), (1, 0, 0), (.15, -.75, .6))) for r, a in ((2, 6), (10, 20))], M_banc_plat(.46, -.72, .14, .15), -62, 9)
fx("Incline Bench Leg Raises", [S((0, .537, 0), -70, (a + 20, 2, 4, 45), aD=("m", -.165, .665, -.70, (-.5, 1, -.2), (1, 0, 0), (.1, -.9, -.2)), tt=6) for a in (3, 88)], M_banc(20), -62, 7)
TORD = ("b", -.215, .185, .015, (-.75, -.1, .7), (0, 0, -1), (1, .15, 0)); fx("Sitting Twist", [Z(54, pied(.45), aD=TORD, vr=v, tt=4) for v in (42, -42)], TAPIS, -36, 14)
DTR = lambda v: S((0, H0 - .03, 0), 2, f_(.21, g=(-.2, 0, 1)), aD=("b", -.125, .300, .020, (.22, .10, 1), (-1, 0, 0), (0, .15, -1)), vr=v, cou=.4); fx("Standing Russian Twist", [DTR(48), DTR(-48)], None, 12, 4, **OUVERTES)
fx("Side Plank", [COTT(0)], SOLC, -66, 9); fx("Ring Pike", PIK(.42, .42), tout(SOLP, M_anneaux_pieds(2.15, .10)), -70, 7, **O_)
def CLA_(pole):
    al = 40; ne = V(0, .335 + TR * sn(al), .62 + TR * cs(al)); ep = ne + V(0, -cs(al), sn(al)) * c_.epaule
    return couche((0, .335, .62), 90 - al, 90, ("s", (.612, -.403, -.680), (-.832, -.023, -.555), (-.80, -.15, -.58)), ("p", -.09, .155, .165, pole, (-.80, -.12, -.58)), ("m", .02, .045, ep[2] + .10, (0, 0, -1), (0, -1, 0), (.9, 0, .3)), ("b", -.40, .02, .175, (.2, -.5, 1), (0, 0, -1), (-.6, .5, -.4)), tt=2)
fx("Side Plank Clamshell", [CLA_((1, -.15, -.2)), CLA_((.45, 1, -.1))], SOLC, 62, 20, vue="dos")
RVP = lambda b, t: S(b, t, ("p", -.09, .085, .870, (0, 1, .1), (0, .86, .5)), aD=("m", -.215, .045, -.40, (-.3, .1, -1), (0, -1, 0), (-.45, 0, .9)), tt=4); fx("Reverse Plank", [RVP((0, .118, .0), -38), RVP((0, .400, .058), -69)], TAPIS, -62, 9, **OUVERTES)
OU2 = lambda s: (lambda a, b: S((0, .655, .02 * s), 99, a if s > 0 else miroir(b), b if s > 0 else miroir(a), aD=au_sol(.40 if s > 0 else .66), aG=miroir(au_sol(.66 if s > 0 else .40)), tt=-22))(("p", -.13, .115, -.26, (-.2, -1, .5), (0, -.8, .6)), ("p", .13, .115, -.64, (.2, -1, .5), (0, -.85, .5))); fx("Bear Crawl", [OU2(1), OU2(-1)], M_support("tapis", z0=-.80, z1=1.02, l=.34), -58, 9, **O_)
# ---------------------------------------------------------------- hanches assises : le tibia tourne autour de la cuisse
def g_tibia(a0, a1):
    def g(c, q): a = rad(mel(a0, a1, q)); return corps(c, (0, .585, -.02), -2, ("p", -.14, CH, .41), ("s", (.06, -.03, .998), (math.sin(a), -math.cos(a), 0), (math.sin(a) * .28, -.28, .95)), ("m", -.27, .50, -.05, (-.7, .2, -.8), (0, -1, 0), (-.2, 0, .95)), ("m", .27, .50, -.05, (.7, .2, -.8), (0, -1, 0), (.2, 0, .95)), cou=.5, mains="ouvertes")
    return g
CAISSE_ = M_caisse((0, .235, -.04), (.34, .229, .24)); fx("Seated Hip Internal Rotation", g_tibia(-4, 38), CAISSE_, 24, 6); fx("Seated Hip External Rotation", g_tibia(6, -34), CAISSE_, 52, 8, vue="face", muscles={"gluteal": 1})
# ---------------------------------------------------------------- charges
KSH = [S((0, .50, -.22), 48, f_(.36, g=(-.55, 0, 1)), aD=("m", -.048, .335, .11, (-.6, .1, -.7), (0, 0, -1), (0, -1, 0)), tt=-18), S((0, .905, 0), 2, f_(.36, g=(-.35, 0, 1)), aD=("b", -.13, .185, .048, (.45, .1, 1), (0, 0, -1), (-1, -.1, .1)))]
from regles_haut import M_kettle_deux
fx("Kettlebell Sumo High Pull", KSH, M_kettle_deux(), -34, 6)
def M_sac_debout(f, d, m, p, q, E): c = p.J[1] - p.dos * .20 + p.dev * .245; T = m if m.prof(c) > m.prof(p.J[1] - p.dos * .20) else f; a, b = c + p.dos * .33, c - p.dos * .33; T.tube(a, b, .125, (150, 122, 84)); [T.tube(k - p.lat * .10, k + p.lat * .10, .018, (120, 96, 64)) for k in (a + p.dos * .05, b - p.dos * .05)]
ETR = lambda c, p, i, q: (p.J[1] - p.dos * (.17 + .07 * i) + p.dev * .375 + p.lat * cote_(i) * .06, tuple(p.lat * cote_(i) - p.dos * .5 + p.dev * .2), tuple(-p.dev), tuple(-p.lat * cote_(i)))
repris("Sandbag Bear Hug Carry", lambda g, m, t, p, k: (bras_refaits(g, ETR), M_sac_debout, t, p, {x: y for x, y in k.items() if x != "mains"}))
def M_traineau_harnais(f, d, m, p, q, E): z = -1.75; M_traineau(lambda p, q: z)(f, d, m, __import__("exos").Pose(p.J, p.M, [(V(0, .10, z + .50),) + tuple(x[1:]) for x in p.prise]), q, E); k = V(0, .10, z + .50); [((m if i == E["pres"] else f)).tube(p.J[1] + p.lat * cote_(i) * .10 + p.dos * .055 - p.dev * .02, k, .011, (196, 156, 60), reflet=False) for i in (1 - E["pres"], E["pres"])]; [((m if i == E["pres"] else f)).tube(p.J[1] + p.lat * cote_(i) * .10 + p.dos * .055 - p.dev * .02, p.prise[i][0], .014, m.t["coussin"], reflet=False) for i in (D, G)]
HRN = ("b", -.045, .125, .125, (-.6, -.75, .5), (0, 0, -1), (.75, .3, -.5)); fx("Sled Drag", [TIRR(s, aD=HRN, t=44) for s in (1, 0, -1)], M_traineau_harnais, -58, 5, loin=1.45)
repris("Medicine Ball Rotational Throw", avec(lambda f, d, m, p, q, E: f.boite(V(1.22, 1.05, .12), AVANT, HAUT, GA, (.66, 1.05, .03), f.t["cadre"])))
def haut_seul(g):
    def h(c, q): p = g(c, q); return bras_refaits(lambda c, q: p, HAUT_S, (D if p.J[4][1] > p.J[7][1] else G,))(c, q)
    return h
repris("Dumbbell Single-Arm Overhead Carry", lambda g, m, t, p, k: (haut_seul(g), m, t, p, k)); repris("Barbell Hang High Pull", lambda g, m, t, p, k: (enchaine(lambda c, q: g(c, min(1., q * .999)), lambda c, p, i: ((cote_(i) * .22, p.J[1][1] - .11, p.J[1][2] + .165), (cote_(i), .85, .1), (0, 0, -1)), .66), m, t, p, k))
def M_buche(f, d, m, p, q, E):
    """Une grosse bûche ; les mains la tiennent par ses poignées, au milieu."""
    a, b = p.prise[D], p.prise[G]; u = unit(b[0] - a[0]); c = (a[0] + b[0]) / 2 + unit(a[2] + b[2]) * .075; T = f if m.cache(c) else m; T.tube(c - u * .64, c + u * .64, .112, (170, 142, 104)); [T.tube(c + u * s * .64, c + u * s * .74, .034, T.t["acier"]) for s in (-1, 1)]
repris("Log Clean and Press", lambda g, m, t, p, k: (g, M_buche, t, p, k))
fx("Static Front Hold", (lambda g: lambda c, q: g(c, .955 + .045 * q))(g_disque_devant()), M_plaque_face(), 40, 5, buste=True)
# ---------------------------------------------------------------- étirements
SCC = lambda t, a, tt: GN(-60, t, a, tt=tt, **OUVERTES); fx("Seated Chest Clam", [SCC(22, ("b", .165, .085, .085, (-.1, .75, .45), (0, -.3, -.8), (.75, .1, -.2)), 26), SCC(-10, TETE, -20)], M_support("tapis", z0=-.95, z1=.55, l=.36), -38, 8, **OUVERTES)
TSP = lambda vr, aD, aG: S((0, .108, 0), 0, ("p", .17, CH, .28, (-.1, 1, .15), (.25, -.3, .92)), ("p", -.15, .07, .10, (.8, -.15, .9), (-.9, -.15, -.3)), aD=aD, aG=aG, vr=vr, **OUVERTES); fx("Seated Spinal Twist", [TSP(0, ("m", -.24, .045, -.30, (-.6, .2, -.6), (0, -1, 0), (-.5, 0, -.85)), ("m", .13, .49, .245, (.8, -.6, .1), (-1, 0, -.3), (-.4, -.5, .7))), TSP(-44, ("m", -.07, .045, -.38, (-.8, .2, -.5), (0, -1, 0), (-.2, 0, -.95)), ("m", -.14, .33, .30, (.3, .1, 1), (.4, 0, -1), (-.2, -.95, 0)))], TPY, -100, 11, **OUVERTES)
def _couche_pouce(c, p, i, q): w = p.J[4]; return w + HAUT * .075 + V(.02, 0, 0), (0, .5, -1), (0, -1, 0), (.75, -.5, .2)
repris("Sleeper Stretch", lambda g, m, t, p, k: (bras_refaits(g, _couche_pouce, (G,)), m, t, p, k)); repris("Bent Arm Chest Stretch", lambda g, m, t, p, k: (bras_refaits(g, main_hanche, (G,)), m, t, p, k))
LQS = lambda y, t, aD: S((0, y, 0), t, ("p", -.25, .075, .03, (.05, .12, 1), (-.15, -.2, -1)), ("p", .12, .085, .86, (0, 1, .1), (0, .82, .56)), aD=aD, tt=4, **OUVERTES); fx("Lying Quadriceps Stretch", [LQS(.150, -34, ("m", -.27, .045, -.37, (-.5, .2, -1), (0, -1, 0), (-.5, 0, -.85))), LQS(.140, -66, ("m", -.25, .055, -.21, (-.25, -1, -.7), (0, -1, 0), (-.05, 0, 1)))], TPY, -64, 10, **OUVERTES)
fx("Band Warm-Up Dynamic Shoulder Stretch", [S((0, H0 - .004, 0), 0, f_(.13), aD=(16, 22, 4, 0, -90)), S((0, H0 - .004, 0), 0, f_(.13), aD=(168, 30, 4, 0, -90), ep=(.03, 0))], lambda f, d, m, p, q, E: [m.tube(p.prise[D][0], p.prise[G][0], .0095, ROUGE, reflet=False)] + [m.tube(p.prise[i][0] - p.prise[i][1] * .05, p.prise[i][0] + p.prise[i][1] * .05, .0125, ROUGE, reflet=False) for i in (D, G)], 22, 4)
fx("Kneeling Back Rotation Stretch", [QPR(0, ("m", -.19, .045, .50, (-.45, .15, -1), (0, -1, 0), (.08, 0, 1))), QPR(-64, ("m", -.12, 1.27, .45, (-.3, 0, -1), (0, 0, 1), (0, 1, 0)))], M_support("tapis", z0=-.68, z1=.95, l=.36), 44, 10, **OUVERTES)
SF4 = lambda t, z, y=.045: S((0, .108, 0), t, ("p", .06, .515, .16, (-1, .25, .15), (.75, .35, .5)), ("p", .13, CH, .40, (.05, 1, .3)), aD=("m", -.24, y, z, (-.5, .2, -.9), (0, -1, 0), (-.5, 0, -.85)), tt=2, **OUVERTES); fx("Seated Figure 4 Stretch", [SF4(-34, -.38), SF4(-14, -.30, .07)], TPY, -112, 11, **OUVERTES)
fx("Lying Adductor Stretch", [Z(2, (88, 4, 4, 30), tt=6, **SOLB), Z(2, (84, 46, 4, 30), tt=6, **SOLB)], TPY, -28, 18)
RHF = lambda dz, dy: S((.04, .235 + dy, dz), 85, ("p", -.11, .105, dz - .855, (0, -1, .2), (0, -.35, -.94)), ("p", .52, .07, -.28, (.55, -.15, 1), (.55, -.1, -.83)), aD=avant_bras(.86), tt=-14, **OUVERTES); fx("Rocking Half Frog Stretch", [RHF(.06, 0), RHF(-.11, .03)], M_support("tapis", z0=-1.05, z1=1.02, l=.46), -44, 17, **OUVERTES)
WPH = S((0, H0 - .004, 0), 2, f_(.11, .06), f_(-.13, -.12), aD=("m", -.075, 1.33, .500, (-.7, -1, 0), (0, 0, 1), (.1, 1, 0)), tt=0, **OUVERTES); fx("Wall Pallof Hold", [WPH], M_support("mur", z=.565), -84, 4, vue="face", **OUVERTES)
CSB = lambda y, z, t: S((0, y, z), t, AVP(.40), ("p", .10, .515, -.40, (0, -1, .35), (0, .15, -1)), aD=(8, 8, 10), aG=("m", .24, .485, -.46, (.4, .2, -1), (0, -1, 0), (.1, 0, -1))); fx("Couch Stretch", [CSB(.50, -.02, 14), CSB(.46, .03, -4)], tout(M_support("tapis", z0=-.28, z1=.62, l=.36), M_banc_marche(.46, -.52)), -62, 7, **OUVERTES)
JHS = lambda b, t, w: S(b, t, ("p", -.09, CH, .30, (0, .3, 1), (0, .55, .84)), ("p", .10, CH, -.02, (.1, 0, 1)), aD=w, tt=-4); fx("Standing Hamstring Stretch", [JHS((0, H0 - .045, .03), 4, (4, 8, 8)), JHS((0, .83, -.15), 104, ("m", -.10, .30, .32, (-.6, .2, -1), (0, 0, -1), (.05, -.9, .4)))], None, -62, 5, **OUVERTES)

# ---------------------------------------------------------------- des coudes qui sautaient d'une image à l'autre : ils suivent la formule
IMPOSES = lambda g, m, t, p, k: (X_.bras_imposes(g), m, t, p, k)
repris("Band Pulldown Behind Neck|Wide Grip Rear Pull-Up", IMPOSES); repris("Kettlebell Around the Head Rotation|Kettlebell Halo", vu(24, 5, images=49))
# ---------------------------------------------------------------- pieds joints, bassin décollé
def CLM_(ouvre, z=.60, y=.225):
    """La coquille : sur le côté, face à nous, la tête sur le bras tendu, l'autre main au sol devant ; les talons ne se quittent pas, le genou du dessus s'ouvre."""
    return couche((0, y, 0), -90, -90, ("p", .0, .055, z, (-1, -.12, 0), (-.45, 0, .9)), ("p", -.02, .150, z - .01, (-.55, 1, .1) if ouvre else (-1, -.19, 0), (-.40, .36, .85) if ouvre else (-.45, 0, .9)),
                  ("m", -.05, .052, -1.045, (-.2, 1, 0), (0, -1, 0), (-.08, 0, -1)), ("m", -.27, .045, -.33, (-.1, .4, 1), (0, -1, 0), (-.75, 0, -.65)), mains="ouvertes")
SOLM = M_support("tapis", z0=-1.18, z1=.86, l=.40); fx("Clamshell", [CLM_(0), CLM_(1)], SOLM, 66, 24, vue="face", **O_); fx("Clamshell Hold", [CLM_(1), CLM_(1)], SOLM, 66, 24, vue="face", **O_)
fx("Band Lying Clamshells|Banded Clamshell", [CLM_(0, .68), CLM_(1, .68)], tout(SOLM, M_bande_cuisses()), 66, 24, vue="face", **O_)
RLC = lambda b, t, che, **k: S(b, t, ("p", -.10, *che, (0, 1, .1), (-.12, .86, .5)), aD=("m", -.25, .045, -.21, (-.4, .1, -1), (0, -1, 0), (-.85, 0, -.35)), **k)      # assis, les mains derrière ; puis le bassin se lève et avance, le rouleau remonte sous les mollets
fx("Roll Calves", [RLC((0, .100, 0), -18, (.235, .860)), RLC((0, .235, .25), -47, (.180, 1.115), tt=8)], tout(TPY, M_rouleau(lambda p, q: V(0, .075, mel(.65, .775, q)))), -80, 6, vue="face", **OUVERTES)
SDS = lambda r, l: ZN(r, (l, 1, 2, 50), tt=max(4, -r - 4)); fx("Shoulderstand Pose|Supported Shoulderstand", [SDS(0, 1), SDS(-12, 74), SDS(-80, 92)], M_support("tapis", z0=-.90, z1=1.02, l=.36), -72, 9, **OUVERTES)

# ================================================================ mesuré : la posture des deux images de SmartWorkout, vue de la même caméra ; et des machines dont les bras gardent leur longueur
# ---------------------------------------------------------------- l'elliptique : un vrai mécanisme (roue derrière, bielle qui porte la pédale, bras oscillant devant qui finit en poignée)
EL_C, EL_R, EL_L, EL_P, EL_B = V(0, .42, -.72), .22, 1.20, V(0, .98, .49), .66
def _ellipt(q, s):
    """s : -1, la jambe droite (en avant au départ, elle recule par le bas) ; 1, la gauche. -> bout sur la roue, pédale, bas du bras oscillant, poignée"""
    a = rad(-180 * q if s < 0 else 180 - 180 * q); R_ = EL_C + V(0, EL_R * math.sin(a), EL_R * math.cos(a)); v = EL_P - R_; d = float(np.linalg.norm(v)); u = v / d; k = (EL_L ** 2 - EL_B ** 2 + d * d) / (2 * d); h = math.sqrt(max(EL_L ** 2 - k * k, 0)); n = V(0, -u[2], u[1]); n = n if n[1] < 0 else -n; F_ = R_ + u * k + n * h
    w = unit(EL_P - F_); t = V(0, -w[2], w[1]); return R_, R_ + (F_ - R_) * .60, F_, EL_P + w * .56 - t * .15
def g_ellipt(c, q):
    J, A = [], []
    for s in (-1, 1):
        R_, K_, F_, H_ = _ellipt(q, s); av = max(0., -(K_[2]) / .22) * .10; J.append(("p", s * .13, K_[1] + .115 + av * .3, K_[2] - .02, (0, .05, 1), (0, -.30 - av * 2.2, .95))); A.append(("m", s * .24, H_[1] - .07, H_[2] - .075, (s * .55, -1, -.35), (-s, 0, 0), (0, .45, 1)))
    return corps(c, (0, .366 + .115 + c.tibia + c.femur - .095, -.03), 6, *J, *A, tt=-2, cou=.4)
def M_ellipt2(f, d, m, p, q, E):
    f.tube(V(0, .06, -1.02), V(0, .06, .86), .036, f.t["cadre2"]); [f.tube(V(-.28, .05, z), V(.28, .05, z), .030, f.t["cadre2"]) for z in (-1.0, .84)]; f.disque(EL_C, GA, .31, .12, f.t["cadre"]); f.tube(V(0, .08, .62), V(0, .98, .49), .042, f.t["cadre"]); f.tube(V(0, .98, .49), V(0, 1.42, .66), .036, f.t["cadre"]); f.boite(V(0, 1.47, .67), GA, unit(V(0, .85, .5)), unit(V(0, .5, -.85)), (.15, .11, .025), f.t["cadre2"]); f.tube(V(-.22, .98, .49), V(.22, .98, .49), .026, f.t["cadre2"])
    for i, s in ((D, -1), (G, 1)):
        T = m if i == E["pres"] else f; R_, K_, F_, H_ = [x + GA * s * .13 for x in _ellipt(q, s)]; Q = EL_P + GA * s * .22; F2 = V(s * .22, F_[1], F_[2]); g, l, a, n = p.prise[i]; h = V(s * .22, H_[1], H_[2]); T.disque(EL_C + GA * s * .09, GA, .055, .03, T.t["acier"], trou=False); T.tube(EL_C + GA * s * .11, R_, .016, T.t["acier"]); T.tube(R_, F_, .021, T.t["cadre"]); T.tube(F_, F2, .018, T.t["cadre"]); T.tube(F2, Q, .021, T.t["cadre"])
        T.boite(K_ + V(0, .030, .05), GA, HAUT, AVANT, (.065, .016, .17), NOIR); T.tube(Q, h - unit(h - Q) * .06, .021, T.t["cadre"]); T.tube(h - unit(h - Q) * .06, g - l * .06, .020, T.t["cadre"]); T.tube(g - l * .062, g + l * .072, .021, T.t["coussin"])
fx("Elliptical Trainer|Elliptical", g_ellipt, M_ellipt2, -66, 4)
# ---------------------------------------------------------------- bras : là où SmartWorkout les met
def fy(noms, K, mat, tour, pl, **k): ex(noms, K, mat, tour, pl, avant=True, **{**OUV, **k})
def POITRINE_(c, p, i, q): X = p.lat * cote_(i); return p.J[1] - p.dos * .15 + p.dev * .245 + X * .040, tuple(X - p.dos * .55), tuple(-X), tuple(p.dos * .85 + p.dev * .15 - X * .35)      # les mains jointes devant la poitrine
def _assis_debout(c, p, i, q):
    """Assis, les mains sur les cuisses ; debout, les bras le long du corps."""
    X = p.lat * cote_(i); ep, ha, ge = p.J[2 + 3 * i], p.J[8 + 3 * i], p.J[9 + 3 * i]; t = q * q * (3 - 2 * q); return mel(ha + (ge - ha) * .72 + HAUT * .080, ep - HAUT * .535 + X * .075 + AVANT * .03, t), tuple(X * .5 - AVANT * .6), tuple(mel(BAS, -X, t)), tuple(mel(AVANT, BAS, t))
BRAS_ = lambda spec: lambda g, m, t, p, k: (bras_refaits(g, spec), m, t, p, k)
repris("Chair Sit-to-Stand", lambda g, m, t, p, k: (bras_refaits(g, _assis_debout), M_chaise_(-.42), t, p, k)); repris("Wall Sit|Pistol Squat", BRAS_(DEVANT_)); repris("Sumo Squat", BRAS_(POITRINE_), "poids_corps"); repris("Reverse Nordic Curl", BRAS_(main_hanche))
repris("Hopping High Knee Tap", BRAS_(lambda c, p, i, q: (p.J[2 + 3 * i] - p.dos * .315 + p.dev * .265 - p.lat * cote_(i) * .03, tuple(-p.dos - p.dev * .5 + p.lat * cote_(i) * .3), tuple(-p.dos), tuple(p.dev)))); 
MDOS = ("m", -.055, 1.005, -.175, (-1, .1, -.35), (0, 0, -1), (1, -.25, 0)); fx("Neck Side Stretch", g_tete([DEBT(aD=MDOS)], (-30, 30)), None, 10, 3, **OUVERTES)
CLASP = ("b", -.125, .265, .020, (.12, .10, 1), (-1, 0, 0), (0, .15, -1)); fy("90/90 Hip Switch", [dict(P90(1, 2), aD=CLASP, aG=miroir(CLASP)), S((0, .115, 0), -6, ("p", -.27, .085, .34, (-.35, 1, .1)), aD=CLASP), dict(P90(-1, 2), aD=CLASP, aG=miroir(CLASP))], TPM, -14, 18)
# ---------------------------------------------------------------- barre landmine : longue de deux mètres, elle tourne autour de son pied
def g_landmine(b0, t0, b1, t1, piv, e=.17, y=-.16, z=.25, **k): return leve(g_poses(*[S(b, t, f_(e, g=(-.3, 0, 1)), aD=("b", y, z, .040, (-.3, -1, .35), (1, 0, 0), (.6, .8, 0)), **k) for b, t in ((b0, t0), (b1, t1))]), piv, ref="depart")
fx("Landmine Squat", g_landmine((0, H0 - .012, .05), 9, (0, .47, -.24), 20, (None, .04, 2.0)), M_landmine((0, .04, 2.0), .06), -52, 5, loin=1.8)
MLP = (.10, .04, 2.05); fx("Landmine Press", leve(g_pousse_devant("genoux", 42, G, "neutre", .20, .12), MLP, ref="depart", cotes=(G,)), lambda f, d, m, p, q, E: (tapis(f, -.62, .42, .34), M_landmine(MLP, .12)(f, d, m, p, q, E, [G])), -54, 6, loin=1.8)
# ---------------------------------------------------------------- poulie, kettlebell
HPT = lambda f_a: S((0, .80, -.12), 78, ("p", -.10, CH, .22), ("p", .10, .10, -.62, (0, -.2, 1), (0, -.42, .90)), aD=(150, 7, f_a, 0, 0), tt=-6); fx("High Pulley Overhead Triceps Extension", [HPT(116), HPT(8)], M_poulie((0, 2.02, -1.30), "corde"), -78, 5)
fx("Cable Pull Through", [S((0, .872, -.20), 80, f_(.23, g=(-.2, 0, 1)), aD=("m", -.085, .505, -.02, (-.5, .1, -.6), (1, 0, 0), (0, -.92, -.35)), tt=-16), S((0, H0 - .006, .01), 0, f_(.23, g=(-.2, 0, 1)), aD=("m", -.080, .835, .135, (-.7, .1, -.6), (1, 0, 0), (0, -1, .05)))], M_poulie((0, .20, -.95), "corde"), -108, 6)
CRD = lambda b, t, w, tt=0: S(b, t, f_(.14), aD=("m", -.19, *w, (-.6, .1, -.6), (0, -.35, -1), (0, -.86, .45)), tt=tt); fx("Cable Romanian Deadlift", [CRD((0, H0 - .004, 0), 2, (.985, .325)), CRD((0, .845, -.27), 64, (.625, .500), -14)], M_poulie((0, .16, 1.02), "barre", demi=.28), -118, 6)
def _kb(suite):
    """Une kettlebell d'une main : le départ est une charnière, la charge balancée entre les jambes ; l'autre main sur la hanche."""
    K = [etape(n, .22, True) for n in suite.split()]; libre_ = ("b", -.42, .06, .18, (.1, -.4, 1), (0, 0, -1), (-.7, .4, -.4))
    for k, n in zip(K, suite.split()):
        if n == "hanches": a = list(k["aD"]); a[1] = -.06; a[3] += .04; k["aD"] = tuple(a)
        k["aD"], k["aG"] = libre_, miroir(k["aD"])
    return [S((0, .845, -.25), 62, f_(.24, g=(-.25, 0, 1)), aD=libre_, aG=("m", .045, .615, .0, (.6, .2, -.6), (-1, 0, .1), (-.1, -.9, -.42)), tt=-20)] + K
fx("Kettlebell Clean", _kb("hanches haut rotation epaules"), KEG, -46, 4, temps=TM[5], images=41, vue="face"); fx("Kettlebell Snatch", _kb("hanches haut bascule tenue"), KEG, -46, 4, temps=TM[5], images=41, vue="face")
# ---------------------------------------------------------------- au sol, au banc
fy("Downward Dog", [PLK, DOGG()], SOLP, -64, 9); fx("Lean Planche", [PL(.547, z=.17, h=NH), PL(.480, z=.30, h=NH)], SOLP, *PV, **O_)
_F = avant_bras(NZ(.325, .36) + .245); fx("TRX Single Leg Bird Dog", [PL(.325, yc=.36, jD=(66, 2, 104, 20), jG=(0, 1.5, .5, 20), aD=_F, aG=miroir(_F)), PL(.325, yc=.36, jD=(-12, 2, 3, 40), jG=(0, 1.5, .5, 20), aD=(170, 4, 4, 0, -90), aG=miroir(_F))], tout(SOLP, lambda f, d, m, p, q, E: (lambda k, h: (f.tube(h, k + V(0, .09, 0), .0065, (196, 156, 60), reflet=False), m.tube(k + V(0, .09, 0), k + V(0, -.06, .02), .0125, m.t["coussin"], reflet=False)))(p.J[13], V(.09, 1.55, p.J[13][2]))), -62, 9, **O_)
LZ = lambda b, t, aD: S(b, t, ("p", -.30, CH, .38, (-.5, .3, 1)), ARG(-.86), aD=aD, tt=-14); fy("Lizard Pose|Lizard Stretch", [LZ((0, .42, -.08), 62, MS(.12, .05, .56)), LZ((0, .345, -.06), 92, avant_bras(.715, .13))], M_support("tapis", z0=-1.0, z1=.98, l=.42), -56, 11)
_WG = dict(FB(.42, -.02, 74, MS(.22, .05, .50), zar=-.84), jG=("p", .10, .125, -.84, (0, -.6, 1), (0, -.85, .5)), tt=-10); fy("World’s Greatest Stretch|World's Greatest Stretch", [_WG, bras_vers(dict(FB(.42, -.02, 62, MS(.22, .05, .46), zar=-.84), jG=_WG["jG"], vr=-62), (-.18, 1, -.05))], M_support("tapis", z0=-1.0, z1=.75, l=.42), 46, 9)
fx("Atomic Sit-Up", [Z(3, (6, 2, 3, 50), tt=8), Z(58, (80, 3, 94, 30), tt=14)], TAPIS, -64, 12); fx("Tuck-Up|Tuck Up", [Z(2, (4, 1, 2, 60), aD=HAUTB, tt=2), Z(60, (66, 3, 90, 45), aD=(66, 12, 8), tt=10)], TAPIS, -66, 12, **OUVERTES)
fx("Flat Bench Lying Leg Raise", [Z(0, (a, 1, 3, 55), aD=("m", -.190, .470, -.02, (-1, .35, -.1), (1, .3, 0), (.12, -.30, .92)), y=BH) for a in (0, 88)], M_banc_plat(.46, -.98, .10), -68, 7)
fx("Hanging Half Windmill", [SU(-30, (108, 2, 102, 40), vh=-54), SU(-30, (108, 2, 102, 40), vh=54)], FX, -26, 3)
_AST = ("p", -.30, .125, -.80, (-.5, -.6, .5), (0, -.75, .62)); fx("Weighted Lying Neck Extension", [dict(NV(38, ("b", .235, -.075, .10, (.1, -.35, 1), (0, 1, 0), (.3, 0, -1))), jD=_AST, jG=miroir(_AST)), dict(NV(-20, ("b", .175, -.165, .10, (.1, -.35, 1), (0, 1, 0), (.3, 0, -1))), jD=_AST, jG=miroir(_AST))], tout(M_banc_plat(.46, -.80, .10), lambda f, d, m, p, q, E: (lambda c, u: m.disque(c, u, .125, .035, m.t["poids"]))((p.prise[D][0] + p.prise[G][0]) / 2, unit(p.J[0] - (p.J[16] + p.J[17]) / 2))), -66, 6)
OBC = lambda jG, aG, tl: S((.05, CH + JB - .012, 0), 3, (2, -4, 3, 0), jG, aD=("b", -.42, .06, .18, (.1, -.4, 1), (0, 0, -1), (-.7, .4, -.4)), aG=aG, tl=tl, tt=4); fx("Standing Oblique Crunch", [OBC((4, 10, 6, 10), (0, 84, 88, 84, 0), -4), OBC((58, 48, 104, 20), (4, 58, 98, 78, 0), 15)], None, 12, 4, **OUVERTES)
_PC = ("b", -.045, .275, .285, (-.25, -.95, .85), (-.4, 0, -1), (.95, .2, -.1)); fx("Machine Lying Crunch", [Z(r, ("p", -.14, .32, .50, (0, 1, .3)), aD=_PC, y=.505, tt=a) for r, a in ((2, 4), (36, 16))], M_crunch_couche(), -64, 8)
PKO = lambda b, t: S(b, t, ("p", -.09, .565, -.54, (-.1, -.3, 1), ORT), aD=("m", -.25, .045, .30, (-.8, .5, -.45), (0, -1, 0), (.05, 0, 1)), tt=2); fx("Pike Push-Up On Bench", [PKO((0, .865, .25), 172), PKO((0, 1.07, .12), 163)], M_support("banc", y=.44, z=-.56, l=.34), -62, 7, **O_)
fx("Frog Planche|Crow Pose", [S((0, .64, -.34), 116, (128, 24, 146, 40), aD=("m", -.22, .045, .0, (-.5, .5, -1), (0, -1, 0), (.1, 0, 1)), tt=-40)], SOLG, -58, 7, **O_)
def M_traineau_corde(f, d, m, p, q, E):
    """Le traîneau au bout d'une seule corde : elle passe d'une main à l'autre, puis traîne au sol derrière lui."""
    i = D if p.prise[D][0][2] > p.prise[G][0][2] else G; a, b = p.prise[i], p.prise[1 - i]; C_ = (118, 92, 66); M_traineau(lambda p, q: 1.75)(f, d, m, __import__("exos").Pose(p.J, p.M, [a, a]), q, E); m.tube(a[0], b[0], .012, C_, reflet=False); f.tube(b[0], V(.30, .30, -.55), .012, C_, reflet=False); f.tube(V(.30, .30, -.55), V(.34, .02, -1.05), .012, C_, reflet=False)
RP2 = lambda a, b: S((0, .64, -.38), 47, f_(.19, .02, g=(-.3, .1, 1)), aD=("m", -.07, *a, (-.6, -.5, -.6), (1, 0, 0), (0, -.55, .83)), aG=("m", .07, *b, (.6, -.5, -.6), (-1, 0, 0), (0, -.55, .83)), tt=-12); M_traineau_corde.libre = True; fx("Sled Rope Pull", [RP2((.73, .45), (.76, .10)), RP2((.76, .10), (.73, .45))], M_traineau_corde, -62, 5, loin=1.6)
def M_dossier_banc(f, d, m, p, q, E):
    """Un banc, le dossier relevé vers lui : les mains se posent sur le haut du dossier."""
    h, b = V(0, 1.00, .76), V(0, .47, 1.12); u = unit(h - b); f.coussin((h + b) / 2, GA, u, unit(np.cross(GA, u)), (.135, .31, .035)); f.coussin(V(0, .455, 1.36), GA, AVANT, HAUT, (.135, .20, .035)); f.tube(V(0, .05, .80), V(0, .05, 1.56), .028, f.t["cadre2"]); [f.tube(V(-.24, .04, z), V(.24, .04, z), .026, f.t["cadre2"]) for z in (.80, 1.54)]; f.tube(V(0, .05, 1.42), V(0, .42, 1.36), .028, f.t["cadre"]); f.tube(V(0, .06, .96), (h + b) / 2 + V(0, -.05, .04), .026, f.t["cadre"])
SDD = lambda b, t: S(b, t, f_(.13), aD=("m", -.105, 1.055, .700, (-.7, -.4, -.2), (0, -1, 0), (.05, 0, 1)), tt=0); fy("Standing Downward Dog", [SDD((0, .925, -.17), 74), SDD((0, .905, -.27), 92)], M_dossier_banc, -72, 5)
def M_patins(f, d, m, p, q, E): tapis(f, -.95, .95, .36); z = (p.J[10][2] + p.J[13][2]) / 2; f.boite(V(0, .010, z + .02), GA, HAUT, AVANT, (.21, .008, .115), f.t["coussin"])      # une plaque mince qui glisse sous les deux talons
repris("Sliding Leg Curl", lambda g, m, t, p, k: (g, M_patins, t, p, k))
# hip thrust au poids du corps : les bras étendus sur le banc, de chaque côté
def _sur_banc(c, p, i, q): X = GA * cote_(i); return V(0, .455, -.455) + X * .62, tuple(X * .2 - AVANT * .7 + HAUT * .4), (0, -1, 0), tuple(X + AVANT * .05)
repris("Hip Thrust", BRAS_(_sur_banc), "poids_corps"); repris("Mini Band Hip Thrust", BRAS_(_sur_banc))
# ---------------------------------------------------------------- relecture des mains et de quatre postures (31 décembre)
NUQUE_ = ("b", -.041, -.115, .40, (-.6, -.3, .25), (0, 1, 0), (1, 0, 0))      # les poings sur la barre posée derrière la nuque
M_NUQUE = lambda f, d, m, p, q, E: (lambda o: [f.tube(o - p.lat * .98, o + p.lat * .98, .0145, f.t["acier"])] + [f.disque(o + p.lat * s * k, p.lat, .165, .040, f.t["poids"]) for s in (-1, 1) for k in (.665, .710)])(p.J[1] + p.dos * .035 - p.dev * .085)
fy("Barbell Side Bend", [DE(3, .17, aD=NUQUE_, tl=-26), DE(3, .17, aD=NUQUE_, tl=26)], M_NUQUE, 12, 4); fy("Barbell Standing Twist", [TD(-46, NUQUE_), TD(46, NUQUE_)], M_NUQUE, 24, 5)
repris("Weighted Dead Bug", lambda g, m, t, p, k: (g, tout(TAPIS, M_disques_mains(.13)), t, p, k))
def g_rowing_large(posture, m0=.06):
    """Rowing coudes écartés : à l'arrivée le bras est droit sur le côté, l'avant-bras pend."""
    def g(c, q):
        b = _post(c, posture); dos, dev = unit(b["dos"]), unit(b["dev"])
        def f(i, X, ep):
            e_ = b["bassin"] + dos * c.tronc + X * c.epaule + dev * mel(.04, -.03, q); w0 = e_ + X * m0 + BAS * math.sqrt((L_(c) * .985) ** 2 - m0 ** 2); w1 = e_ + X * c.bras * .97 + BAS * c.avantbras * .98; return mel(w0, w1, q), unit(X - dev * .35), -dos, None
        return mains(c, b, f, ep=((0, mel(.04, -.03, q)),) * 2, tete=rad(-6), cou=.35)
    return g
fx("Incline Bench Dumbbell Wide Row", g_rowing_large("ventre:35"), tout(M_banc_ventre(35), M_halteres()), -118, 8)
repris("Assisted Pistol Squat", lambda g, m, t, p, k: (bras_refaits(g, lambda c, x, i, q: (x.J[2] + V(-.07, -.50, .10), (-.4, 0, -1), (1, 0, 0), None), (D,)), m, t, p, k))
def M_bande_cuisse(f, d, m, p, q, E):
    """Une bande passée derrière la cuisse gauche, un bout dans chaque main."""
    h, k = p.J[11], p.J[12]; u = unit(k - h); T = h + (k - h) * .66; loin = unit(np.cross(GA, u)); loin = loin * (1 if loin[2] > 0 else -1); A, B, F = T - GA * .085 + loin * .035, T + GA * .085 + loin * .035, T + loin * .092
    [f.tube(a, b, .0085, ROUGE, reflet=False) for a, b in ((A, F), (F, B))]; [t.tube(p.prise[i][0], a, .0085, ROUGE, reflet=False) for i, a, t in ((D, A, f), (G, B, m))]; [m.tube(p.prise[i][0] - p.prise[i][1] * .05, p.prise[i][0] + p.prise[i][1] * .05, .011, ROUGE, reflet=False) for i in (D, G)]
def _tire_cuisse(c, x, i, q): k = x.J[11] + (x.J[12] - x.J[11]) * .66; return k + V(-.10 if i == D else .10, .02, -.27), (cote_(i) * .8, -.6, -.2), (-cote_(i), 0, 0), (0, .1, 1)
repris("Banded Figure-4 Stretch", lambda g, m, t, p, k: (bras_refaits(g, _tire_cuisse), tout(m, M_bande_cuisse), t, p, k))
