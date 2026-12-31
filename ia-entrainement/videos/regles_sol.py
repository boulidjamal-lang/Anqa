# Du nom anglais d'un exercice d'abdos ou de gainage à son geste, son matériel et sa vue : au sol, suspendu, à genoux, debout, à la poulie, sur machine.
from familles_bas import *
from familles_bas import _angle, _buste, _corps, _course, _vers_oeil, _post
from regles_haut import *
from regles_haut import R, _poteau
from regles_bas import M_coupe, ROUGE
c_ = _corps(); BR = c_.bras + c_.avantbras; JB = c_.femur + c_.tibia; TR = c_.tronc; CH = c_.cheville
def ex(noms, g, mat=None, tour=-60, pl=14, equip=None, leve=None, temps=None, avant=False, **k):
    """Les exercices de ces noms (exacts, séparés par |) : leurs poses clés, leur matériel, leur vue."""
    g = g if callable(g) else g_poses(*g, leve=leve, temps=temps) if len(g) > 1 else g_tenue(g[0]); (R.append if not avant else lambda x: R.insert(0, x))((re.compile("^(?:" + "|".join(re.escape(x.strip().lower()) for x in noms.split("|")) + ")$"), None, equip and set(equip.split()), lambda l, n: (g, mat, tour, pl, dict(k))))
# ---------------------------------------------------------------- mains et jambes
TETE = ("b", .150, .005, .108, (.22, .22, .95), (0, -.3, -.8), (.85, -.22, -.12))            # les mains aux tempes, coudes ouverts
COUPE = ("b", -.20, .215, .055, (-1, -.1, .45), (0, 0, -1), (1, .2, 0))                      # une charge contre la poitrine
CROIX = (44, 12, 122, -58, 0); COTES = (-3, 10, 4, 0, -90); HAUTB = (174, 5, 4, 0, 0)
JOINTES = ("b", -.20, .38, .045, (-.7, -.1, .7), (0, 0, -1))                                  # les deux mains ensemble devant la poitrine
def pied(z=.42, x=.13, y=CH, g=(.1, 1, .4)): return ("p", -x, y, z, (-g[0], g[1], g[2]))
def bras_monde(a, ec=5, r=0): return (90 + r - 90 + a, ec, 4, 0, 0)                            # bras tendu ; a : 90 = vers le plafond quand on est couché
def Z(r, jD, jG=None, aD=TETE, aG=None, y=.105, z=0., **k):
    """Couché ou assis au sol : r = le buste relevé (0 à plat dos, 90 assis droit) ; jambes en angles du monde (levée, écartée, genou, pointe) ou pieds posés."""
    w = lambda j: j if j is None or j[0] == "p" else (j[0] + r,) + tuple(j[1:]); return S((0, y, z), r - 90, w(jD), w(jG), aD, aG, **k)
def ZN(r, jD, jG=None, aD=COTES, aG=None, ny=.115, nz=-.50, **k):
    """Le bassin décollé, les épaules au sol : r négatif = le bassin monte ; la nuque ne bouge pas."""
    if aD is COTES and aG is None: aD = ("m", -.30, .045, nz + .49, (-.6, .5, -.3), (0, -1, 0), (-.08, 0, 1)); k.setdefault("mains", "ouvertes")      # les bras restent à plat au sol quand le bassin monte
    return Z(r, jD, jG, aD, aG, y=ny - TR * sn(r), z=nz + TR * cs(r), **k)
def tourne_g(g, axe, deg, o): return lambda c, q: tourner(g(c, q), axe, deg(q) if callable(deg) else deg, o)
# ---------------------------------------------------------------- matériel
TAPIS = M_support("tapis", z0=-1.02, z1=.98, l=.34)
def M_disque_bras(r=.17): return lambda f, d, m, p, q, E: (lambda c: m.disque(c, unit(p.prise[D][0] + p.prise[G][0] - 2 * p.J[1]), r, .036, m.t["poids"]))((p.prise[D][0] + p.prise[G][0]) / 2)
def M_balle(r=.30, ou=None, c=None, col=(150, 168, 158), devant=False):
    """Un gros ballon : fixe (c) ou qui suit le corps (ou : la pose -> son centre)."""
    return lambda f, d, m, p, q, E: (m if devant else f).disque(V(*c) if c else ou(p), _vers_oeil(m), r, .004, col, trou=False)
def M_bande_pieds(): return lambda f, d, m, p, q, E: (lambda a, b: m.tube(a, b, .010, ROUGE, reflet=False))(p.J[19] * .5 + p.J[10] * .5, p.J[18] * .5 + p.J[13] * .5)
def M_cable_pieds(P0=(0, .14, 1.45)):
    def x(f, d, m, p, q, E): P = V(*P0); K = (p.J[10] + p.J[13]) / 2; [m.tube(p.J[10 + 3 * i] + V(-.05, .02, 0), p.J[10 + 3 * i] + V(.05, .02, 0), .030, (70, 66, 62)) for i in (D, G)]; c = _course(P, K, E, "c"); m.cable([K, P]); colonne(f, 0, P[2] + .28, c, haut=1.9); f.tube(V(0, P[1], P[2] + .26), P, .020, f.t["cadre2"]); poulie(f, P)
    return x
def M_decline(a, y):
    """Le banc décliné : la tête plus bas que le bassin, les genoux sur un rouleau, les pieds sous un autre."""
    def x(f, d, m, p, q, E):
        u = V(0, -sn(a), -cs(a)); w = V(0, cs(a), -sn(a)); o = V(0, y, 0) - w * .105; f.coussin(o + u * .36 - w * .04, GA, u, w, (.145, .50, .038)); g = (p.J[9] + p.J[12]) / 2; k = (p.J[10] + p.J[13]) / 2; b = o - u * .16 - w * .10; f.tube(o + u * .80 - w * .09, b, .028, f.t["cadre"]); f.tube(b, g + V(0, -.11, 0), .026, f.t["cadre"]); f.tube(g + V(0, -.11, 0), V(0, .04, g[2] + .02), .030, f.t["cadre"]); f.tube(V(-.28, .04, g[2] + .02), V(.28, .04, g[2] + .02), .028, f.t["cadre2"]); e = o + u * .72 - w * .10; f.tube(e, V(0, .04, e[2]), .026, f.t["cadre"]); f.tube(V(-.24, .04, e[2]), V(.24, .04, e[2]), .026, f.t["cadre2"])
        f.tube(g + V(-.20, -.085, .01), g + V(.20, -.085, .01), .046, f.t["coussin"]); m.tube(k + V(-.20, .02, .075), k + V(.20, .02, .075), .046, m.t["coussin"])
    return x
def decline(K, a=20, y=.72, **o): g = g_poses(*[dict(k, b=(0, y, 0)) for k in K]) if len(K) > 1 else g_tenue(dict(K[0], b=(0, y, 0))); return tourne_g(g, GA, -a, [0, y, 0])
def M_sangles_pieds(y=2.2, z=-.10, anneaux=False):
    def x(f, d, m, p, q, E):
        for i, s in ((D, -1), (G, 1)):
            t = m if i == E["pres"] else f; k = p.J[10 + 3 * i] * .6 + p.J[19 if i == D else 18] * .4; h = V(s * .09, y, z); t.tube(k + V(0, .10, 0), h, .0065, (196, 156, 60) if not anneaux else t.t["coussin"], reflet=False); t.tube(k + V(0, .10, 0), k + V(0, -.05, .02), .012, t.t["coussin"], reflet=False)
        f.tube(V(-.30, y, z), V(.30, y, z), .018, f.t["cadre"])
    return x
def M_disque_dos(): return lambda f, d, m, p, q, E: m.disque(p.J[1] * .55 + (p.J[8] + p.J[11]) / 2 * .45 - p.dev * .125, p.dev, .19, .040, m.t["poids"])
def M_roue():
    def x(f, d, m, p, q, E): a, b = p.prise[D][0], p.prise[G][0]; o = (a + b) / 2; u = unit(b - a); m.tube(a - u * .06, b + u * .06, .015, m.t["poids"]); m.disque(o, GA, .105, .045, m.t["poids"])
    return x
M_BLEU = (92, 122, 150)

# ---------------------------------------------------------------- crunchs au sol
P0 = pied()
ex("Crunch|Pulse Crunch", [Z(3, P0, tt=14), Z(33, P0, tt=34)], TAPIS, -60, 16)
ex("Weighted Ab Crunches", [Z(3, P0, aD=COUPE, tt=12), Z(33, P0, aD=COUPE, tt=26)], tout(TAPIS, M_coupe("haltere-couche")), -60, 16)
ex("Weighted Straight Arm Crunch", [Z(3, P0, aD=(93, 0, 3, 0, 0), tt=12), Z(33, P0, aD=(123, 0, 3, 0, 0), tt=24)], tout(TAPIS, M_disque_bras()), -60, 14)
ex("Weighted Wall Crunch", [Z(3, (90, 3, 90), aD=COUPE, tt=12), Z(33, (90, 3, 90), aD=COUPE, tt=26)], tout(TAPIS, M_support("mur", z=.545), M_coupe("disque")), -118, 14, vue="face")
CD = (24, 4, 92, 25); ex("Decline Crunch", decline([Z(3, CD, tt=12), Z(34, CD, tt=32)]), M_decline(20, .72), -66, 7)
ex("Weighted Decline Crunch", decline([Z(3, CD, aD=COUPE, tt=12), Z(34, CD, aD=COUPE, tt=26)]), tout(M_decline(20, .72), M_coupe("disque")), -66, 7)
ex("Decline Sit-Up", decline([Z(3, CD, aD=CROIX, tt=10), Z(82, CD, aD=CROIX, tt=14)]), M_decline(20, .72), -66, 7)
ex("Incline Twisting Sit Up", decline([Z(3, CD, tt=10), Z(80, CD, tt=14, vr=-38)]), M_decline(20, .72), -58, 7)
ex("Cross-Body Crunch", [Z(3, ("p", .07, .50, .27, (-1, .5, .1)), miroir(P0), tt=14), Z(34, ("p", .07, .50, .27, (-1, .5, .1)), miroir(P0), tt=28, vr=-30)], TAPIS, -52, 18)
ex("Twisting Crunch", [Z(3, P0, tt=14), Z(34, P0, tt=28, vr=-34)], TAPIS, -54, 18)
ex("Opposite side elbow to knee", [Z(3, (6, 3, 4, 40), miroir(P0), tt=12), Z(36, (72, 0, 108, 40), miroir(P0), tt=28, vr=-34)], TAPIS, -54, 16)
ex("Side Crunch", [Z(3, (52, -12, 92, 60), (52, -6, 92, 60), tt=12, vh=-62, y=.19), Z(30, (52, -12, 92, 60), (52, -6, 92, 60), tt=26, vh=-62, y=.19)], TAPIS, -40, 24)
BC = lambda s: Z(30, (82, 0, 112, 45) if s < 0 else (14, 2, 4, 45), (14, 2, 4, 45) if s < 0 else (82, 0, 112, 45), tt=26, vr=30 * s)
ex("Bicycle Crunch|Bicycle Crunches", [BC(-1), BC(1)], TAPIS, -58, 14); ex("Band Bicycle Crunches", [BC(-1), BC(1)], tout(TAPIS, M_bande_pieds()), -58, 14)
ex("Knee Tuck Crunch", [Z(4, (10, 2, 4, 50), tt=12), Z(38, (80, 4, 116, 45), tt=30)], TAPIS, -62, 14)
FR = ("p", -.045, .085, .40, (-1, .32, .05), (-.35, .1, .93)); ex("Frog Crunch", [Z(3, FR, tt=14), Z(33, FR, tt=32)], TAPIS, -40, 24)
ex("Toe Touch Crunch|Toe Touches", [Z(4, (89, 2, 3, 0), aD=(92, 2, 4), tt=12), Z(38, (89, 2, 3, 0), aD=(104, 2, 4), tt=26)], TAPIS, -64, 12)
ex("Stability Ball Crunch", [Z(-14, pied(.50, .17), y=.60, tt=10), Z(26, pied(.50, .17), y=.60, tt=30)], M_balle(.30, c=(0, .305, -.12)), -72, 8)
MA = ("m", -.26, .045, -.42, (-.5, .1, -.8), (0, -1, 0), (-.35, 0, 1)); AS = lambda j, g=None, r=48, **k: Z(r, j, g, aD=MA, **k)
ex("Seated Alternate Crunches", [AS((66, 2, 112, 40), (12, 2, 6, 45), tt=8), AS((12, 2, 6, 45), (66, 2, 112, 40), tt=8)], TAPIS, -62, 12, mains="ouvertes")
ex("Seated Reverse Circle Crunches", [AS((10, 1, 6, 50), tt=6), AS((34, 24, 30, 50), tt=6), AS((66, 2, 108, 50), tt=6)], TAPIS, -46, 16, mains="ouvertes")
ex("Leg In and Out|Bench Leg Pull-In", [AS((12, 1, 6, 50), tt=6), AS((64, 2, 114, 45), tt=6)], TAPIS, -64, 12, equip="poids_corps", mains="ouvertes")
ex("Cocoons", [Z(1, (4, 2, 2, 55), aD=HAUTB, tt=2), Z(40, (92, 5, 122, 45), aD=(74, 9, 10, 0, 0), tt=24)], TAPIS, -64, 14)
TA = lambda s: Z(22, pied(.36, .16), aD=(-2, 6 - 20 * s, 3, 0, 0), aG=(-2, 6 + 20 * s, 3, 0, 0), tt=20, tl=20 * s); ex("Alternate Heel Touchers|Ankle Taps", [TA(-1), TA(1)], TAPIS, -34, 30, mains="ouvertes")
# ---------------------------------------------------------------- relevés de buste
ex("Sit Up|Sit-Ups", [Z(3, P0, tt=10), Z(78, P0, tt=14)], TAPIS, -64, 12); ex("Janda Sit Up", [Z(3, P0, aD=CROIX, tt=10), Z(78, P0, aD=CROIX, tt=12)], TAPIS, -64, 12)
def HAUTS(r): return ("b", .50 * sn(r), .50 * cs(r) + .02, .045, (.8, -.2, -.3), (0, 0, -1))      # bras tendus vers le plafond, quel que soit l'angle du buste
ex("Weighted Sit Up", [Z(3, P0, aD=HAUTS(3), tt=8), Z(40, P0, aD=HAUTS(40), tt=10), Z(78, P0, aD=HAUTS(78), tt=8)], tout(TAPIS, M_coupe("haltere")), -64, 12)
ex("Otis-Up", [Z(3, P0, aD=(93, 0, 3, 0, 0), tt=8), Z(80, P0, aD=(170, 0, 3, 0, 0), tt=0)], tout(TAPIS, M_disque_bras()), -64, 10)
ex("Atomic Sit-Up", [Z(3, (5, 2, 3, 50), tt=8), Z(66, (66, 3, 116, 45), tt=14)], TAPIS, -64, 12)
ex("V Ups|V-Up|V-Ups", [Z(1, (3, 1, 2, 60), aD=HAUTB, tt=2), Z(56, (60, 1, 3, 60), aD=(76, 3, 4), tt=8)], TAPIS, -68, 12)
ex("Tuck-Up|Tuck Up", [Z(2, (4, 1, 2, 60), aD=HAUTB, tt=2), Z(64, (66, 3, 120, 45), aD=(66, 12, 8), tt=10)], TAPIS, -66, 12)
ex("V-Sit Crunch", [Z(28, (16, 1, 4, 60), aD=(60, 10, 4), tt=8), Z(58, (60, 2, 96, 45), aD=(66, 12, 6), tt=10)], TAPIS, -66, 12)
def M_ghd_abdos():
    return lambda f, d, m, p, q, E: (lambda b, k: (f.coussin(b + V(0, -.155, .10), GA, AVANT, HAUT, (.22, .13, .062)), f.tube(V(0, .05, b[2] + .06), b + V(0, -.22, .08), .034, f.t["cadre"]), f.tube(V(0, .05, b[2] - .30), V(0, .05, k[2] + .24), .032, f.t["cadre2"]), [f.tube(V(-.30, .05, z), V(.30, .05, z), .028, f.t["cadre2"]) for z in (b[2] - .28, k[2] + .22)], f.boite(k + V(0, .02, .125), GA, HAUT, AVANT, (.22, .15, .012), f.t["cadre"]), f.tube(V(0, .05, k[2] + .18), k + V(0, -.02, .15), .030, f.t["cadre"]), [m.tube(k + V(-.20, y, .02), k + V(.20, y, .02), .046, m.t["coussin"]) for y in (.085, -.085)]))((p.J[8] + p.J[11]) / 2, (p.J[10] + p.J[13]) / 2)
ex("GHD Sit-Up", [Z(-32, (2, 5, 8, 10), aD=(130, 8, 8), y=1.00, tt=2), Z(66, (2, 5, 8, 10), aD=(62, 6, 6), y=1.00, tt=8)], M_ghd_abdos(), -72, 5)
# ---------------------------------------------------------------- relevés de bassin et de jambes, couché
ex("Reverse Crunches|Reverse Crunch|Bent-Knee Hip Raise", [ZN(0, (80, 2, 100, 40)), ZN(-24, (128, 2, 112, 40))], TAPIS, -66, 12, mains="ouvertes")
ex("Cable Reverse Crunch", [ZN(0, (62, 2, 90, 30)), ZN(-24, (124, 2, 112, 30))], tout(TAPIS, M_cable_pieds()), -72, 10, mains="ouvertes")
ex("Bottoms Up", [ZN(0, (72, 1, 6, 50)), ZN(-40, (92, 1, 4, 50), tt=34)], TAPIS, -66, 10, mains="ouvertes"); ex("Bottom up rotation", [ZN(0, (86, 1, 4, 50)), ZN(-32, (92, 1, 4, 50), vh=34)], TAPIS, -46, 12, mains="ouvertes")
ex("Lying Stright Leg Raise|Lying Straight Leg Raise|Lying Leg Raise", [Z(0, (4, 1, 2, 55), aD=COTES), Z(0, (86, 1, 3, 55), aD=COTES)], TAPIS, -66, 12, mains="ouvertes")
AG = ("b", .20, -.05, .135, (.55, .75, .55), (0, .2, -1), (.4, -1, 0)); BH = .565
ex("Flat Bench Lying Leg Raise", [Z(0, (0, 1, 2, 55), aD=AG, y=BH), Z(0, (86, 1, 3, 55), aD=AG, y=BH)], M_banc_plat(.46, -.98, .10), -68, 7)
ex("Incline Bench Leg Raises", [Z(32, (-8, 1, 2, 55), aD=AG, y=.527), Z(32, (72, 1, 3, 55), aD=AG, y=.527)], M_banc(32, siege_=True), -68, 5)
ex("Seated Leg Raise", [Z(74, (2, 4, 1, 40), aD=("m", -.22, .045, -.02, (-.4, 0, -1), (0, -1, 0), (-.1, 0, 1))), Z(74, (30, 4, 1, 40), aD=("m", -.22, .045, -.02, (-.4, 0, -1), (0, -1, 0), (-.1, 0, 1)))], TAPIS, -64, 12, mains="ouvertes")
ex("Seated Flutter Kick", [AS((38, 2, 4, 55), (10, 2, 4, 55), tt=6), AS((10, 2, 4, 55), (38, 2, 4, 55), tt=6)], TAPIS, -62, 12, mains="ouvertes")
SC = lambda a, b, ea=2, eb=2, r=14, **k: Z(r, (a, ea, 3, 55), (b, eb, 3, 55), aD=(-10, 10, 4, 0, -90), tt=16, **k)
ex("Scissor Kicks|Flutter Kicks", [SC(46, 8), SC(8, 46)], TAPIS, -62, 12, mains="ouvertes"); ex("Horizontal Scissor Kicks", [SC(26, 26, 26, 26), SC(29, 21, -12, -12)], TAPIS, -30, 28, mains="ouvertes")
SS = lambda s: Z(26, (84, 1, 3, 55) if s else (10, 1, 3, 55), (10, 1, 3, 55) if s else (84, 1, 3, 55), aD=(100 if s else 84, 0, 14, 0, 0), aG=(100 if not s else 84, 0, 14, 0, 0), tt=22); ex("Scissors", [SS(1), SS(0)], TAPIS, -62, 12)
ex("Six-Inch Hold|Six Inch Hold", [Z(6, (12, 1, 2, 55), aD=COTES, tt=12)], TAPIS, -64, 12, mains="ouvertes")
HB = lambda **k: Z(20, (15, 1, 2, 60), **{**dict(aD=(170, 5, 3, 0, 0), tt=12), **k}); ex("Hollow Body Hold", [HB()], TAPIS, -66, 12)
ex("Weighted Hollow Body Hold", [HB(aD=(150, 0, 3, 0, 0))], tout(TAPIS, M_disque_bras(.15)), -66, 12); ex("Hollow Rock", tourne_g(g_tenue(HB(), 0), GA, lambda q: mel(-13, 11, q), [0, .55, 0]), TAPIS, -68, 10)
DB = lambda s: Z(0, (90, 3, 90, 20) if s else (14, 3, 6, 40), (14, 3, 6, 40) if s else (90, 3, 90, 20), aD=(166, 4, 3) if s else (90, 2, 3), aG=(90, 2, 3) if s else (166, 4, 3), tt=6)
DM = Z(0, (90, 3, 90, 20), aD=(90, 2, 3), tt=6); ex("Dead Bug", [DB(1), DM, DB(0)], TAPIS, -64, 14); ex("Weighted Dead Bug", [DB(1), DM, DB(0)], tout(TAPIS, M_halteres()), -64, 14)
ex("Dead Bug with Ball", [Z(0, (82, 4, 88, 20), aD=("b", -.24, .46, .16, (0, .4, 1), (-.3, .2, -1)), tt=8), Z(0, (14, 3, 6, 40), (82, 4, 88, 20), aD=("b", -.24, .46, .16, (0, .4, 1), (-.3, .2, -1)), aG=("b", .52, .06, .05, (0, .4, 1), (0, .3, -1)), tt=8)], tout(TAPIS, M_balle(.205, c=(0, .50, -.10), devant=False)), -64, 12, mains="ouvertes")
def DF(r, y=.575): return S((0, y - TR * sn(r), -.52 + TR * cs(r)), r - 90, (0, 1, 2, 55), aD=AG)
ex("Dragon Flag", [dict(DF(-62), tt=52), DF(-7)], M_banc_plat(.46, -1.02, .20), -70, 6)
WW = lambda s, r=0: Z(r, (90, 1, 4, 40), (90, 1, 4, 40), aD=(8, 82, 3, 0, 90), vh=56 * s, tt=4); ex("Supine Windshield Wipers|Lying Windshield Wipers", [WW(-1), WW(1)], TAPIS, -24, 22, mains="ouvertes")
ex("Lying Spinal Twist", [Z(0, (6, 1, 3, 40), (88, 0, 90, 30), aD=(8, 84, 3, 0, 90), vh=-24, tt=2), Z(0, (6, 1, 3, 40), (88, 0, 90, 30), aD=(8, 84, 3, 0, 90), vh=-74, tt=2)], TAPIS, -30, 30, mains="ouvertes")
ex("Pilates Hundred in V Position", [Z(28, (46, 2, 3, 60), aD=(20, 8, 3, 0, -90), tt=22), Z(28, (46, 2, 3, 60), aD=(38, 8, 3, 0, -90), tt=22)], TAPIS, -66, 12, mains="ouvertes")
ex("Pilates Roll Over", [ZN(0, (88, 1, 3, 50)), ZN(-66, (176, 1, 3, 50), tt=62)], TAPIS, -72, 10, mains="ouvertes")
SD = ("b", -.27, -.125, .085, (-.1, -1, .45), (.2, 1, -.1), (.9, .1, -.2)); ex("Shoulderstand Pose|Supported Shoulderstand", [ZN(-66, (110, 1, 3, 50), aD=SD, tt=62), ZN(-80, (92, 1, 2, 50), aD=SD, tt=76)], TAPIS, -74, 8, mains="ouvertes")
# ---------------------------------------------------------------- assis : équilibres et torsions
ex("Boat Pose|V-Sit", [Z(52, (30, 1, 60, 40), aD=(48, 6, 4, 0, 0), tt=4), Z(50, (44, 1, 3, 50), aD=(46, 6, 4, 0, 0), tt=4)], TAPIS, -66, 12, mains="ouvertes")
LS = lambda j: S((0, .345, -.05), 6, (90 - 6 + j, 1, 2, 60), aD=("m", -.245, .335, .0, (-.3, 0, -1), (1, 0, 0), (0, -1, 0))); ex("L-Sit", [LS(-2)], M_support("parallettes", m=.245, y=.26, z=0), -62, 9)
def RT(s, a=JOINTES, j=(40, 4, 82, 25), r=50): return Z(r, j, aD=a, aG=a, vr=46 * s, tt=4)
def RTp(s): return Z(50, pied(.50, .11), aD=JOINTES, vr=46 * s, tt=4)
ex("Russian Twist", [RT(-1), RT(1)], TAPIS, -34, 16); ex("Dumbbell Russian Twist", [RT(-1, j=(30, 4, 14, 25)), RT(1, j=(30, 4, 14, 25))], tout(TAPIS, M_coupe("haltere")), -34, 16); ex("Medicine Ball Russian Twist", [RT(-1, ("b", -.22, .36, .13, (-.7, 0, .7), (0, 0, -1))), RT(1, ("b", -.22, .36, .13, (-.7, 0, .7), (0, 0, -1)))], tout(TAPIS, M_coupe("ballon")), -34, 16)
ex("Weighted Russian Twist", [RT(-1), RT(1)], tout(TAPIS, M_coupe("disque")), -34, 16)
ex("Band Russian Twist", [RTp(-1), RTp(1)], tout(TAPIS, M_bande((-1.5, .55, .10))), 30, 14)
TAIL = ("p", .06, .075, .20, (-1, .25, .3), (1, 0, .1)); TAIL2 = ("p", -.02, .075, .33, (1, .25, .3), (-1, 0, .1))
ASS = lambda aD, vr=0, r=88, **k: Z(r, TAIL, TAIL2, aD=aD, vr=vr, **k)
ex("Sitting Twist", [ASS(("b", -.30, .25, .12, (-.6, 0, 1), (0, 0, -1)), -8), ASS(("b", -.30, .25, .12, (-.6, 0, 1), (0, 0, -1)), 52)], TAPIS, 24, 14); T_ = (4, 86, 3, 0, 90)
ex("Pilates Spine Twist", [Z(89, (0, 3, 1, 10), aD=T_, vr=-46), Z(89, (0, 3, 1, 10), aD=T_, vr=46)], TAPIS, -30, 18, mains="ouvertes")
ex("Pilates Saw", [Z(89, (0, 24, 1, 10), aD=T_, vr=0), Z(128, (0, 24, 1, 10), aD=(62, 30, 3, 0, 90), aG=(118, 24, 3, 0, 90), vr=-40, tt=10)], TAPIS, -34, 22, mains="ouvertes")
def AB(vr, aD, t=2, y=.555): return S((0, y, 0), t, ("p", -.20, CH, .43), aD=aD, vr=vr)
DOSB = ("b", .035, -.075, .40, (-.6, -.3, .25), (0, 1, 0), (1, 0, 0)); BP = M_banc_plat(.46, -.30, .34, .16)
ex("Seated Barbell Twist", [AB(-42, DOSB), AB(42, DOSB)], tout(BP, lambda f, d, m, p, q, E: (lambda o: f.tube(o - p.lat * .72, o + p.lat * .72, .0145, f.t["poids"]))(p.J[1] + p.dos * .035 - p.dev * .085)), 26, 8)
ex("Band Seated Twist", [AB(-40, JOINTES), AB(40, JOINTES)], tout(BP, M_bande((-1.45, 1.05, .10))), 28, 8)
# ================================================================ gainage : le corps droit au-dessus du sol
def _pl(ye, yc=.125, l=TR + JB - .001): s = (ye - yc) / l; return s, math.sqrt(1 - s * s)
def NZ(ye, yc=.160): return _pl(ye, yc)[1] * (TR + JB - .001)
def au_sol(z, x=.195, y=.045): return ("m", -x, y, z, (-.45, .15, -1), (0, -1, 0), (.08, 0, 1))
def avant_bras(z, x=.150, y=.045): return ("m", -x, y, z, (-.1, -1, -.2), (1, 0, 0))
def PL(ye=.575, jD=(0, 1.5, .5, 6), jG=None, aD=None, aG=None, yc=.160, z=0., bx=0., by=0., tt=-22, h=None, **k):
    """Gainé, face au sol, les orteils posés ; ye : la hauteur des épaules. h : où sont les mains (z)."""
    s, r = _pl(ye, yc); nz = z + r * (TR + JB - .001); a = aD or (au_sol((h or nz) + .015) if ye > .45 else avant_bras((h or nz) + .245)); return S((bx, yc + JB * s + by, z + JB * r), math.degrees(math.acos(s)), jD, jG, a, aG, tt=tt, **k)
SOLP = M_support("tapis", z0=-.18, z1=1.62, l=.33); O_ = dict(mains="ouvertes"); PV = (-60, 11)
ex("High Plank", [PL()], SOLP, *PV, **O_)
def GN(a, t, aD, aG=None, x=3, y=0., **k):
    """À genoux : a = la cuisse penchée vers l'avant (0 droite, négatif : assis vers les talons) ; t = le buste."""
    return S((0, .055 + y + c_.femur * cs(a), c_.femur * sn(a)), t, (t - a, x, 90 - a, 80), aD=aD, aG=aG, **k)
KP = math.degrees(math.asin((.325 - .055) / (TR + c_.femur))); ex("Kneeling Plank", [GN(90 - KP, 90 - KP, avant_bras((TR + c_.femur) * cs(KP) + .245), tt=-20)], M_support("tapis", z0=-.52, z1=1.35, l=.33), *PV)
QP = lambda dz=0, **k: S((0, .555, .0), 84, ("p", -.12, .125, -.42, (0, -1, .4), (0, -.72, .69)), aD=au_sol(.53), tt=-18, **k); ex("Bear Plank", [QP()], M_support("tapis", z0=-.72, z1=.95, l=.33), -58, 11, **O_)
def OU(s): A_, B_ = ("p", -.12, .115, -.30, (0, -1, .5), (0, -.8, .6)), ("p", .12, .115, -.62, (0, -1, .5), (0, -.85, .5)); return dict(S((0, .545, .02 * s), 84, A_ if s > 0 else miroir(B_), B_ if s > 0 else miroir(A_), aD=au_sol(.40 if s > 0 else .70), aG=miroir(au_sol(.70 if s > 0 else .40)), tt=-18))
ex("Bear Crawl", [OU(1), OU(-1)], M_support("tapis", z0=-.72, z1=1.05, l=.33), -56, 11, **O_)
QG = lambda aD, jG, **k: S((0, .496, 0), 80, (80, 3, 88, 82), jG, aD=aD, aG=miroir(au_sol(.52)), tt=-16, **k)
ex("Bird Dog", [QG((94, 3, 14, 0, -90), (80, 3, 88, 82)), QG((172, 3, 4, 0, -90), (-9, 2, 4, 40))], M_support("tapis", z0=-1.05, z1=1.02, l=.33), -62, 10, **O_)
def BP2(a, e, **k): return PL(jG=(e, 1.5, .5, 6 if e > -3 else 40), aD=(a, 4, 4, 0, -90), aG=miroir(au_sol(NZ(.575) + .015)), **k)
ex("Bird Dog Plank", [BP2(104, 0), BP2(168, -14)], SOLP, *PV, **O_)
ex("TRX Single Leg Bird Dog", [PL(yc=.36, jD=(88, 2, 104, 20), jG=(0, 1.5, .5, 20), aD=(98, 4, 6, 0, -90), aG=miroir(au_sol(NZ(.575, .36) + .015))), PL(yc=.36, jD=(-14, 2, 3, 40), jG=(0, 1.5, .5, 20), aD=(168, 4, 4, 0, -90), aG=miroir(au_sol(NZ(.575, .36) + .015)))], tout(SOLP, lambda f, d, m, p, q, E: (lambda k, h: (f.tube(h, k + V(0, .09, 0), .0065, (196, 156, 60), reflet=False), m.tube(k + V(0, .09, 0), k + V(0, -.05, .02), .012, m.t["coussin"], reflet=False), f.tube(h - GA * .22, h + GA * .22, .018, f.t["cadre"])))(p.J[13] * .6 + p.J[18] * .4, V(.09, 2.1, -.12))), -60, 9, **O_)
ORT = (0, -.85, .5); PF = lambda x=.085, y=.155, z=0.: ("p", -x, y, z, (-.1, -1, .2), ORT)
HD_ = lambda s: PL(.325, jD=PF(), bx=.05 * s, by=-.055, vh=26 * s); ex("Plank Hip Dips", [HD_(-1), HD_(1)], SOLP, -46, 13)
ex("Plank Jack", [PL(jD=(0, 1.5, .5, 6)), PL(jD=(0, 19, .5, 6))], SOLP, -44, 16, **O_)
NB, NH = NZ(.325), NZ(.575); ex("Plank Up-Down", [PL(.325), PL(.45, aD=au_sol(NB), aG=miroir(avant_bras(NB + .225))), PL(aD=au_sol(NB), aG=miroir(au_sol(NB)))], SOLP, *PV)
ex("Saw Plank", [PL(.325, z=-.085, h=NB - .02), PL(.325, z=.065, h=NB - .02)], SOLP, *PV)
def TS(s): u = au_sol(NH + .015); e = ("m", .115, .545, NH + .055, (-.4, -.9, .3), (0, .5, -1), (1, .25, 0)); return PL(jD=(0, 12, .5, 6), aD=e if s < 0 else u, aG=miroir(e if s > 0 else u), bx=.0)
ex("Shoulder Tap|Shoulder Taps", [TS(-1), TS(0), TS(1)], SOLP, -44, 13, **O_)
ex("Weighted Plank", [PL(.325)], tout(SOLP, M_disque_dos()), *PV)
YB = .905; ex("Swiss Ball Plank", [PL(YB, aD=("m", -.13, .655, NZ(YB) + .20, (-.2, -1, -.2), (1, 0, 0)))], M_balle(.30, c=(0, .305, NZ(YB) + .085)), -66, 6)
TX = lambda x, z=-.20: ("m", x, .105, NH + z, (-.4, .3, -.8), (0, 0, -1), (0, -1, 0)); ex("Dumbbell Plank Pull-Through", [PL(jD=(0, 12, .5, 6), aD=TX(.30), aG=miroir(au_sol(NH + .015))), PL(jD=(0, 12, .5, 6), aD=TX(-.02, -.24), aG=miroir(au_sol(NH + .015))), PL(jD=(0, 12, .5, 6), aD=TX(-.40), aG=miroir(au_sol(NH + .015)))], tout(SOLP, M_halteres(seul=D)), -36, 15)
MCA, MCB = ("p", -.10, .17, .66, (0, -.1, 1), (0, -.8, .3)), ("p", -.085, .125, 0, (0, -1, .3), ORT); MC = lambda s: PL(jD=MCA if s else MCB, jG=miroir(MCB if s else MCA), by=.02); ex("Mountain climber|Mountain Climbers", [MC(1), PL(jD=("p", -.09, .155, .34, (0, -.7, 1), (0, -.8, .5)), by=.11), MC(0)], SOLP, *PV, **O_)
ACC = dict(b=(0, .335, NH - .40), t=46, jD=("p", -.12, .11, NH - .34, (-.35, .5, 1), (-.1, -.55, .8))); ACC = S(ACC["b"], ACC["t"], ACC["jD"], aD=au_sol(NH + .015), tt=-14)
ex("Squat Thrust|Squat Thrusts", [PL(jD=("p", -.10, .125, 0, (-.2, -1, .4), ORT)), ACC], SOLP, -62, 10, **O_)
CHB = lambda jD, **k: S((0, .88, .39), 142, jD, ("p", .09, .10, 0, (0, 0, 1), (0, -.55, .83)), aD=au_sol(1.03), tt=-6, **k)
GNV = lambda **k: S((0, .665, .50), 98, (112, 2, 112, 20), ("p", .09, .125, 0, (0, -.6, 1), ORT), aD=au_sol(1.03), tt=-14, **k)
ex("Downward Dog Knee Tuck", [CHB((46, 3, 8, 10)), GNV()], SOLP, -64, 9, **O_); ex("Downward Dog to Knee Drive", [CHB((-4, 3, 3, 50)), GNV()], SOLP, -66, 9, **O_)
def PIK(y, z1, sens=None, **k):
    a = PL(yc=y, jD=PF(.09, y, 0.)); a["jD"] = ("p", -.09, y, 0., (-.05, .2, 1), (0, -.2, -1)); return [dict(a), S((0, 1.01, NZ(.575, y) - .02 - .254), 150, ("p", -.09, y, z1, (-.05, .2, 1), (0, -.75, -.6)), aD=au_sol(NZ(.575, y) + .015), tt=-4)]
ex("Ball Pike|Stability Ball Pike", PIK(.64, .32), M_balle(.285, ou=lambda p: (p.J[10] + p.J[13]) / 2 + V(0, -.355, .02)), -70, 7, **O_)
ex("Ring Pike", PIK(.42, .42), M_sangles_pieds(2.15, .10, True), -70, 7, **O_); ex("Suspension V-Ups", PIK(.42, .42), M_sangles_pieds(2.15, .10), -70, 7, **O_)
ex("Stability Ball Knee Tuck", [PIK(.64, .3)[0], S((0, .735, NZ(.575, .64) - .02 - .485), 108, ("p", -.09, .64, .50, (-.05, -.8, 1), (0, -.2, -1)), aD=au_sol(NZ(.575, .64) + .015), tt=-14)], M_balle(.285, ou=lambda p: (p.J[10] + p.J[13]) / 2 + V(0, -.355, .02)), -70, 7, **O_)
ex("Pilates Leg Pull Front", [PL(jG=(0, 1.5, .5, 6)), PL(jG=(-20, 1.5, .5, 45))], SOLP, *PV, **O_)
def COT(hb, top=0., aG=("b", -.40, .02, .175, (.2, -.5, 1), (0, 0, -1), (-.6, .5, -.4))):
    """Gainage latéral, l'avant-bras droit au sol : le bassin à la hauteur hb."""
    ny, fy = .508, .125; at = math.degrees(math.asin((ny - hb) / TR)); al = math.degrees(math.asin((hb - fy) / JB)); e = al - at; zb = math.sqrt(JB ** 2 - (hb - fy) ** 2); return S((0, hb, 1.33 - TR * cs(at)), 90 - at, (0, -4.8 + e, 1, 8), (0, -4.8 - e + top, 1, 8), aD=(0, 88, 90, 0, -90), aG=aG, roule=90)
HB0 = .125 + .383 * JB / (TR + JB); SOLC = M_support("tapis", z0=-.12, z1=1.62, l=.36)
ex("Side Plank", [COT(HB0)], SOLC, -66, 9); ex("Side Plank Hip Raise", [COT(.185), COT(HB0 + .03)], SOLC, -66, 9); ex("Side Plank Leg Lift Hold", [COT(HB0, 30)], SOLC, -66, 9)
CO = lambda y, t, z: S((0, y, 0), t, (t - 90, 3, 2, 45), aD=("m", -.215, .045, z, (-.3, .5, -1), (0, -1, 0), (.05, 0, 1)), tt=-8); PV2 = M_support("tapis", z0=-1.05, z1=.95, l=.33)
ex("Cobra Stretch|Cobra Pose", [CO(.105, 84, .36), CO(.105, 46, .36)], PV2, -66, 9, **O_); ex("Upward Dog|Upward Facing Dog", [CO(.115, 80, .26), CO(.125, 22, .26)], PV2, -66, 9, **O_)
CR = lambda y, t: S((0, y, 0), t, ("p", -.15, CH, .44, (-.1, 1, .3)), aD=("m", -.215, .045, -.50, (-.5, .1, -1), (0, -1, 0), (-.5, 0, -.8)), tt=-4); ex("Crab Pose", [CR(.155, -52), CR(.46, -80)], M_support("tapis", z0=-.90, z1=.80, l=.33), -62, 9, **O_)
def ROU(a, t, y, dy=0., **k):
    """À genoux, les mains sur la roue ou la barre (axe à la hauteur y) : elles restent bras tendus."""
    s = GN(a, t, HAUTB, y=dy, **k); n = V(*s["b"]) + V(0, cs(t), sn(t)) * TR; l = BR * .985; h = n[1] - y; z = n[2] + math.sqrt(max(l * l - h * h, 0)); k_ = ("m", -.10 if y < .12 else -.24, y - .01, z, (-.7, .3, -.5), (0, -1, 0), (0, -.35, 1)); return dict(s, aD=k_, aG=miroir(k_))
SOLR = M_support("tapis", z0=-.55, z1=.50, l=.33); RO = lambda y: [ROU(8, 68, y, tt=-10), ROU(58, 86, y, tt=-14)]
ex("Ab Wheel Rollout|Ab Wheel|Kneeling Ab Wheel Rollout", RO(.105), tout(SOLR, M_roue()), -66, 8); ex("Barbell Ab Rollout - On Knees|Barbell Rollout - Kneeling", RO(.150), tout(SOLR, M_barre(.150, .50, .66, "mmd")), -62, 8)
ex("Barbell Rollout from Bench", [ROU(6, 112, .165, .46), ROU(54, 100, .165, .46)], tout(M_banc_plat(.46, -.55, .32, .17), M_barre(.165, .50, .66, "mmd")), -64, 7)
# ================================================================ suspendu
NY = 2.174 - math.sqrt((BR * .996) ** 2 - .087 ** 2)
def SU(t, jD, jG=None, **k):
    """Suspendu à la barre : jambes en angles du monde (0 : vers le bas, 90 : devant)."""
    w = lambda j: j if j is None else (j[0] + t,) + tuple(j[1:]); z = .02 - .0035 * min(t, 0); return S((0, NY - TR * cs(t), z - TR * sn(t)), t, w(jD), w(jG), aD=("m", -.27, 2.174, -.01, (-.9, -.2, -.35), (0, 0, 1)), cou=.4, **k)
FX = M_support("fixe"); DR = (0, 2, 3, 50)
ex("Hanging Knee Raises|Hanging Knee Raise|Hanging Knee To Chest", [SU(0, DR), SU(-22, (112, 2, 108, 30))], FX, -52, 3); ex("Hanging Garhammer Raise", [SU(-14, (84, 2, 96, 30)), SU(-40, (136, 2, 116, 30))], FX, -56, 3)
ex("Hanging Knees to Elbows", [SU(0, DR), SU(-50, (154, 3, 112, 30))], FX, -56, 3); ex("Hanging Leg Raise|Hanging Straight Leg Raise", [SU(0, DR), SU(-16, (94, 1, 3, 50))], FX, -58, 3)
ex("Hanging Leg Raise To Bar|Toes To Bar", [SU(4, (-6, 1, 3, 50)), SU(-52, (162, 1, 4, 40))], FX, -60, 3); ex("Hanging Pike", [SU(0, DR), SU(-36, (132, 1, 3, 50))], FX, -60, 3)
ex("Weighted Hanging Leg Raise", [SU(0, DR), SU(-16, (92, 1, 3, 30))], tout(FX, lambda f, d, m, p, q, E: (lambda a, b, u: haltere(((a + b) / 2 + (p.J[19] + p.J[18] - a - b) * .28, u, unit(np.cross(u, GA)), GA), m, m, .062))(p.J[10], p.J[13], unit(p.J[10] + p.J[13] - p.J[9] - p.J[12]))), -56, 3)
ex("Hanging Oblique Knee Raise", [SU(0, DR), SU(-22, (108, 1, 104, 30), vh=46)], FX, -30, 3); ex("Hanging Knee Circles", [SU(-16, (72, 1, 96, 30), vh=-46), SU(-26, (118, 1, 108, 30), vh=0), SU(-16, (72, 1, 96, 30), vh=46)], FX, -24, 3)
ex("Hanging Half Windmill", [SU(-30, (118, 1, 4, 50), vh=-58), SU(-30, (118, 1, 4, 50), vh=58)], FX, -26, 3); HS = lambda s: SU(-12, (74 if s else 30, 1, 3, 50), (30 if s else 74, 1, 3, 50)); ex("Hanging Scissors Kicks|Hanging Scissor Kicks", [HS(1), HS(0)], FX, -58, 3)
def CC(t, j, **k): return S((0, 1.545 - TR * cs(t), -.02 - TR * sn(t)), t, (j[0] + t,) + tuple(j[1:]), aD=(4, 10, 86, 0, 0), ep=(.02, 0), **k)
def M_chaise():
    return lambda f, d, m, p, q, E: (f.coussin(V(0, 1.28, -.215), GA, HAUT, AVANT, (.17, .27, .042)), f.tube(V(0, .04, -.32), V(0, 2.02, -.32), .036, f.t["cadre"]), [f.tube(V(s * .32, .04, z), V(s * .32, .04, z2), .030, f.t["cadre2"]) for s in (-1, 1) for z, z2 in ((-.42, .42),)], f.tube(V(-.32, .04, -.32), V(.32, .04, -.32), .030, f.t["cadre2"]), [((m if (s > 0) == (E["pres"] == G) else f).coussin(V(s * .235, 1.205, .12), GA, AVANT, HAUT, (.055, .20, .030)), f.tube(V(0, 1.15, -.32), V(s * .235, 1.15, -.30), .026, f.t["cadre"]), f.tube(V(s * .235, 1.15, -.32), V(s * .235, 1.15, .26), .026, f.t["cadre"]), m.tube(V(s * .235, 1.16, .30), V(s * .235, 1.32, .31), .0165, m.t["poids"])) for s in (-1, 1)])
ex("Captains Chair Knee Raises|Captain's Chair Knee Raises|Captain's Chair Leg Raise", [CC(0, DR), CC(-6, (104, 2, 104, 30))], M_chaise(), -50, 4); ex("Captain's Chair Straight Leg Raises", [CC(0, DR), CC(-6, (92, 1, 3, 50))], M_chaise(), -54, 4)
DBR = lambda t, j: S((0, 1.198 + BR * .985 - TR * cs(t), .0 - TR * sn(t)), t, (j[0] + t,) + tuple(j[1:]), aD=("m", -.275, 1.198, .0, (-.4, 0, -1), (1, 0, 0), (0, -1, 0)), ep=(.0, 0)); ex("Straight Leg Raise on Dip Bars", [DBR(2, DR), DBR(-4, (90, 1, 3, 50))], M_support("dips"), -52, 4)
# ================================================================ à genoux, debout, assis : poulies, élastiques, torsions, inclinaisons
def bras_vers(k, dD=None, dG=None, l=.985):
    """Remplace un bras par un bras tendu dans une direction du monde (la pose est mesurée d'abord)."""
    p = corps(c_, **{**{x: 0. for x in ()}, **k}); k = dict(k)
    for n, d, i in (("aD", dD, 2), ("aG", dG, 5)):
        if d is not None: w = p.J[i] + unit(np.array(d, float)) * BR * l; k[n] = ("m", *w, (-.5 if n == "aD" else .5, -.1, -.9), None, None)
    return k
def DE(t=2, e=.13, z=0., plie=.006, aD=(3, 6, 8), aG=None, x=0., **k): h = CH + math.sqrt((JB - plie) ** 2 - (e - c_.hanche) ** 2); return S((x, h, z), t, ("p", -e, CH, 0, (-.12, 0, 1)), aD=aD, aG=aG, **k)
HK = ("b", .02, .125, .075, (-.75, .35, .55), (0, -.3, -1), (.9, -.1, -.2))                 # la corde tenue de chaque côté du front
TPG = M_support("tapis", z0=-.60, z1=.42, l=.33); GC = lambda t, a=-14, **k: GN(a, t, HK, **k)
ex("Cable Crunch|Kneeling Cable Abs Crunches|Kneeling Cable Crunch", [GC(12, tt=8), GC(80, tt=22)], tout(TPG, M_poulie((0, 2.02, .70), "corde")), -58, 7); ex("Kneeling Band Abs Crunches", [GC(12, tt=8), GC(80, tt=22)], tout(TPG, M_bande((0, 2.05, .75))), -58, 7)
ex("Band Kneeling Twisting Crunch", [GC(12, tt=8), GC(70, tt=22, vr=-38)], tout(TPG, M_bande((0, 2.05, .75))), -52, 9)
LAT = lambda s, base=None: dict(tl=s); ex("Cable Kneeling Side Crunch", [GN(0, 2, ("b", .13, .05, .13, (-.2, .2, 1), (0, -.2, -1), (.9, 0, -.4)), ("b", -.42, .03, .175, (.1, -.4, 1), (0, 0, -1), (-.7, .4, -.4)), tl=16), GN(0, 2, ("b", .13, .05, .13, (-.2, .2, 1), (0, -.2, -1), (.9, 0, -.4)), ("b", -.42, .03, .175, (.1, -.4, 1), (0, 0, -1), (-.7, .4, -.4)), tl=-34)], tout(TPG, M_poulie((-.85, 2.02, .02), "etrier", une=D)), 14, 6)
def M_bosu(): return lambda f, d, m, p, q, E: (f.coussin(V(0, .115, -.12), GA, AVANT, HAUT, (.26, .26, .105), (92, 122, 150)), f.boite(V(0, .018, -.12), GA, AVANT, HAUT, (.29, .29, .016), (70, 66, 62)))
BO = lambda r, tl: Z(r, pied(.52, .17), aD=("b", .10, -.02, .10, (.2, .3, 1), (0, -.2, -1), (1, 0, 0)), y=.315, tl=tl, tt=18); ex("Bosu Ball Cable Crunch With Side Bends", [BO(-10, 0), BO(24, 0), BO(24, -20)], tout(M_bosu(), M_poulie((0, .30, -1.55), "corde")), -58, 14)
ex("Standing Cable Ab Crunch|Standing Cable Crunch", [DE(8, z=-.02, plie=.02, aD=HK, tt=6), DE(66, z=-.13, plie=.02, aD=HK, tt=18)], M_poulie((0, 2.05, -.55), "corde"), -62, 4)
ex("Band Standing Crunches", [DE(8, z=-.02, plie=.02, aD=HK, tt=6), DE(64, z=-.13, plie=.02, aD=HK, tt=18)], M_bande((0, 2.10, -.60)), -62, 4); ex("Band Standing Twisting Crunches", [DE(8, z=-.02, plie=.02, aD=HK, tt=6), DE(58, z=-.12, plie=.02, aD=HK, tt=18, vr=-38)], M_bande((0, 2.10, -.60)), -52, 5)
AS_ = lambda t, **k: S((0, .555, -.06), t, ("p", -.18, CH, .40, (0, 1, .5)), aD=HK, **k); ex("Seated Ab Cable Crunch|Cable Seated Crunch", [AS_(-4, tt=6), AS_(58, tt=20)], tout(M_banc_plat(.46, -.36, .22, .16), M_poulie((0, 1.95, -.72), "corde")), -62, 5)
def BB(v, y, z, x=0.): return ("m", x - .045, y, z, (-.6, -.7, .1), (1, 0, 0), (0, .35, 1))
def BB2(v, y, z, x=0.): return dict(aD=("m", x - .045, y, z, (-.7, -.8, -.1), (1, 0, 0), None), aG=("m", x + .045, y, z, (.7, -.8, -.1), (-1, 0, 0), None))      # la main dans le prolongement de l'avant-bras
PF_ = lambda z, y=1.22: DE(3, .17, plie=.02, **BB2(0, y, z)); PALLOF = [PF_(.26), PF_(.60)]
ex("Pallof Press|Cable Horizontal Pallof Press", PALLOF, M_poulie((-.92, 1.22, .10), "etrier", une=D), 34, 6); ex("Low Cable Horizontal Pallof Press", PALLOF, M_poulie((-.92, .35, .10), "etrier", une=D), 34, 6); ex("Band Pallof Press", PALLOF, M_bande((-1.35, 1.22, .10)), 34, 6)
ex("Wall Pallof Hold", [DE(3, .17, plie=.02, vr=-8, **BB2(0, 1.22, .50, -.16))], lambda f, d, m, p, q, E: f.boite(V(-.42, 1.05, .22), GA, HAUT, AVANT, (.03, 1.05, .62), f.t["cadre"]), 26, 6)
def CP(a, b, base=DE, K0=None, K1=None, **o): return [base(**{**dict(K0 or {}), **BB2(0, a[1], a[2], a[0])}), base(**{**dict(K1 or {}), **BB2(0, b[1], b[2], b[0])})]
def CPM(a, b, K0, K1, base=DE, haut=1.40, l=.56):
    """Les deux mains ensemble d'un côté à l'autre, bras tendus tout du long : au milieu elles passent loin devant, comme chez SmartWorkout."""
    y = (a[1] + b[1]) / 2; K = {k: ((K0.get(k, 0) + K1.get(k, 0)) / 2 if not isinstance(K0.get(k, K1.get(k)), tuple) else K0.get(k)) for k in {**K0, **K1}}; m = (0., y, math.sqrt(max(l * l - (haut - y) ** 2, .05)))
    return [base(**{**K0, **BB2(0, a[1], a[2], a[0])}), base(**{**K, **BB2(0, m[1], m[2], m[0])}), base(**{**K1, **BB2(0, b[1], b[2], b[0])})]
BU = CPM((-.44, 1.72, .20), (.46, .72, .34), K0=dict(t=0, e=.20, plie=.02, vr=-34), K1=dict(t=22, e=.20, plie=.05, z=-.06, vr=36))
ex("Cable Woodchopper|Cable Twist (up down)", BU, M_poulie((-1.20, 2.02, .06), "etrier", une=D), 24, 5); ex("High To Low Band Woodchopper", BU, M_bande((-1.25, 2.08, .06)), 24, 5); ex("Weighted Woodchopper", CPM((-.40, 1.74, .16), (.44, .44, .34), K0=dict(t=0, e=.24, plie=.02, vr=-34), K1=dict(t=46, e=.24, plie=.17, z=-.16, vr=34), haut=1.32), M_coupe("haltere"), 24, 5)
ex("Cable Judo Flip", CP((-.34, 1.50, .13), (.42, .62, .42), K0=dict(t=-2, e=.20, plie=.03, vr=-44), K1=dict(t=40, e=.20, plie=.06, z=-.12, vr=40)), M_poulie((-1.10, 1.95, -.25), "corde"), 28, 5)
HT = CPM((-.52, 1.24, .28), (.52, 1.24, .28), K0=dict(t=2, e=.20, plie=.02, vr=-52), K1=dict(t=2, e=.20, plie=.02, vr=52)); ex("Cable Twist (horizontal)", HT, M_poulie((-1.30, 1.24, .06), "etrier", une=D), 24, 6); ex("Band Twist (horizontal)", HT, M_bande((-1.35, 1.24, .06)), 24, 6)
GH = lambda **k: GN(0, k.pop("t", 2), k.pop("aD"), k.pop("aG"), **k); KW = CPM((-.42, 1.36, .20), (.42, .46, .32), dict(t=0, vr=-34), dict(t=22, vr=34), GH, .98); ex("Kneeling Cable Woodchop", KW, tout(TPG, M_poulie((-1.15, 1.85, .06), "etrier", une=D)), 24, 7)
def DG_(**k): return S((0, .505, 0), k.pop("t", 2), (90, 4, 88, 0), (k.get("t", 2), 3, 88, 82), **{x: v for x, v in k.items()})
ex("Band Half Kneeling Chop", CP((-.42, 1.36, .20), (.42, .50, .34), base=DG_, K0=dict(t=0, vr=-32), K1=dict(t=14, vr=32)), tout(TPG, M_bande((-1.20, 1.85, .06))), 26, 7)
RB = lambda v: Z(4, pied(.40, .20), y=.50, z=.10, vr=v, tt=2, aD=("b", -.02, .48, .045, (-.2, -.6, .8), (0, 0, -1), (0, 1, 0))); ex("Cable Russian Twists", [RB(-50), RB(50)], tout(M_balle(.27, c=(0, .275, -.34)), M_poulie((-1.35, 1.0, -.38), "etrier", une=D)), -32, 12)
LT = lambda x, y, z, v: DE(5, .22, plie=.05, z=-.04, vr=v, aD=("m", x - .045, y, z, (-.8, -.6, -.1), (.6, 0, -.8), None), aG=("m", x + .045, y, z, (.8, -.6, -.1), (-.6, 0, -.8), None))
ex("Landmine Twist", [LT(-.50, .94, .34, -34), LT(0, 1.42, .52, 0), LT(.50, .94, .34, 34)], M_landmine((0, .04, 2.05), .08, .17), 158, 7, vue="dos")
def TD(v, aD, aG=None, **k): return DE(2, .19, plie=.01, vr=v, aD=aD, aG=aG, **k)
M_BNU = lambda f, d, m, p, q, E: (lambda o: [f.tube(o - p.lat * .74, o + p.lat * .74, .0145, f.t["poids"])] + [f.disque(o + p.lat * s * k, p.lat, .11, .035, f.t["poids"]) for s in (-1, 1) for k in (.56, .60)])(p.J[1] + p.dos * .035 - p.dev * .085)
ex("Barbell Standing Twist", [TD(-46, DOSB), TD(46, DOSB)], M_BNU, 24, 5); ex("Torso Twists", [TD(-46, ("b", -.17, .22, .10, (-.1, .2, 1), (0, -1, 0), (0, 0, -1))), TD(46, ("b", -.17, .22, .10, (-.1, .2, 1), (0, -1, 0), (0, 0, -1)))], None, 24, 5, **O_)
ex("Standing Russian Twist", [TD(-50, JOINTES), TD(50, JOINTES)], None, 24, 5)
def IN(s, t=1, main="cote", **k):
    """Penché sur le côté (s > 0 : à gauche), la main droite chargée qui pend, l'autre sur la hanche."""
    a = (2, 4 - s, 3, 0, 0); return DE(t, .15, aD=a, aG=("b", -.42, .06, .18, (.1, -.4, 1), (0, 0, -1), (-.7, .4, -.4)) if main == "cote" else (2, 4 + s, 3, 0, 0), tl=s, **k)
ex("Dumbbell Standing Side Bend|Dumbbell Side Bend", [IN(-24), IN(18)], M_halteres(seul=D), 14, 4)
ex("Band Standing Side Bend", [IN(-20), IN(22)], lambda f, d, m, p, q, E: (lambda g, o: (m.tube(o, g[0] - g[1] * .04, .0072, ROUGE, reflet=False), m.tube(g[0] - g[1] * .05, g[0] + g[1] * .05, .010, ROUGE, reflet=False)))(p.prise[D], p.J[10] + V(-.02, -.07, .05)), 14, 4)
ex("Barbell Side Bend", [DE(3, .17, aD=DOSB, tl=-26), DE(3, .17, aD=DOSB, tl=26)], M_BNU, 12, 4); ex("Standing Side Bend Flow", [DE(0, .15, aD=(176, 3, 5), tl=-28), DE(0, .15, aD=(176, 3, 5), tl=28)], None, 10, 4, **O_)
def g_flexion_laterale(K):
    """Sur le banc à 45°, de profil : la hanche droite sur le coussin, le buste descend sur le côté puis remonte."""
    g = g_poses(*[S((0, .93, .02), 44, ("p", -.05, .315, -.60, (0, .7, .7), (0, -.55, .8)), aD=TETE, aG=CROIX, tl=x) for x in K]); d_ = unit(HAUT * cs(44) + AVANT * sn(44)); return tourne_g(g, d_, 90, [0, .93, .02])
from regles_bas import M_45
ex("45-Degree Side Bend", g_flexion_laterale((-34, 16)), M_45(), -96, 4, vue="face")
ex("Abdominal Vacuum", [DE(14, .15, z=-.05, plie=.02, aD=("b", -.44, .06, .16, (.1, -.5, 1), (0, 0, -1), (-.7, .4, -.4)), tt=10)], None, -34, 4)
def OB(croise): return [DE(2, .12, aD=TETE), S((.02, CH + JB - .012, 0), 10, (86, 2 if croise else 28, 104, 20), ("p", .10, CH, 0, (.1, 0, 1)), aD=TETE, vr=-34 if croise else 0, tl=0 if croise else -16, tt=12)]
AB_ = lambda s: S((.02 * s, CH + JB - .012, 0), 12, (88, 2, 104, 20) if s > 0 else ("p"[:0] or 2, 2, 3, 0), (2, 2, 3, 0) if s > 0 else (88, 2, 104, 20), aD=TETE, vr=-30 * s, tt=12)
ex("Standing Air Bike", [AB_(1), AB_(-1)], None, 24, 4); ex("Standing Oblique Crunch", [S((.02, CH + JB - .012, 0), 2, (8, 14, 14, 10), (2, 2, 3, 0), aD=TETE, tl=8), S((.02, CH + JB - .012, 0), 6, (78, 34, 104, 20), (6, 2, 3, 0), aD=TETE, tl=-20, tt=10)], None, 12, 4)
def MOU(charge):
    """Le moulin : le bras droit reste à la verticale, la main gauche descend le long de la jambe gauche."""
    a = DE(2, .34, plie=.004); b = DE(46, .34, plie=.004, x=-.10, z=-.10, tl=34, vr=-52); return [bras_vers(a, (0, 1, 0), (.18, -1, .05)), bras_vers(b, (0, 1, 0), (.12, -1, .12))]
ex("Bodyweight Windmill", MOU(0), None, 18, 4, **O_); ex("Dumbbell Windmill", MOU(1), M_halteres(seul=D), 18, 4); ex("Kettlebell Windmill", MOU(1), M_kettles(seul=D), 18, 4)
ex("Medicine Ball Rotational Throw", CP((-.36, .92, .20), (.42, 1.24, .42), K0=dict(t=12, e=.24, plie=.06, z=-.05, vr=-50), K1=dict(t=6, e=.24, plie=.03, vr=48)), M_coupe("ballon"), 22, 5)
SL = lambda t, z, pl, a, x=.09: DE(t, .16, plie=pl, z=z, aD=(a, 0, 14, 0, 0)); ex("Medicine Ball Slam", [S((0, .955, 0), -4, ("p", -.16, CH, 0, (-.1, 0, 1)), aD=("b", .46, .10, .10, (-.1, .3, 1), (0, 0, -1))), S((0, .66, -.30), 52, ("p", -.16, CH, 0, (-.2, 0, 1)), aD=("b", -.28, .42, .10, (-.3, -.3, 1), (0, 0, -1)))], M_coupe("ballon"), -50, 5)
# ---------------------------------------------------------------- machines
def M_crunch_assis():
    def x(f, d, m, p, q, E): siege(f, .445); f.tube(V(0, .05, -.60), V(0, .05, .66), .030, f.t["cadre2"]); f.coussin(V(0, .74, -.135), GA, HAUT, AVANT, (.16, .20, .040)); f.tube(V(0, .05, -.30), V(0, 1.02, -.30), .034, f.t["cadre"]); colonne(f, 0, -.78, .26 * q, haut=1.65, pile=(.24, 1.0)); o = (p.J[8] + p.J[11]) / 2; c = p.J[1] + p.dos * .01 - p.dev * .17; h = c + p.dos * .20; [(f.tube(V(s * .33, .05, -.02), o + GA * s * .33, .026, f.t["cadre2"]), f.disque(o + GA * s * .35, GA, .055, .04, f.t["cadre2"], trou=False), f.tube(o + GA * s * .33, h + GA * s * .33, .022, f.t["cadre"])) for s in (-1, 1)]; f.tube(h - GA * .33, h + GA * .33, .022, f.t["cadre"]); f.tube(V(-.33, .05, -.02), V(.33, .05, -.02), .026, f.t["cadre2"]); f.coussin(c, GA, p.dos, p.dev, (.15, .085, .035)); [(m.tube(p.prise[i][0] - p.prise[i][1] * .06, p.prise[i][0] + p.prise[i][1] * .06, .0165, m.t["poids"]), f.tube(c + p.dos * .20 + GA * s * .205, p.prise[i][0], .016, f.t["cadre"])) for i, s in ((D, -1), (G, 1))]
    return x
PM = ("b", .13, .10, .185, (-.75, .6, .3), (0, 0, -1), (.2, .9, 0)); AM = lambda t, **k: S((0, .555, 0), t, ("p", -.15, CH + .02, .42), aD=PM, **k); ex("Ab Crunch Machine|Machine Abdominal Crunches", [AM(-4, tt=4), AM(44, tt=20)], M_crunch_assis(), -60, 5)
def M_crunch_couche():
    return lambda f, d, m, p, q, E: (f.coussin(V(0, .40, .02), GA, AVANT, HAUT, (.17, .20, .038)), f.coussin(p.J[1] * .55 + V(*[0, .505, 0]) * .45 - p.dev * .15, GA, p.dos, p.dev, (.17, .27, .036)), f.tube(V(0, .05, -.75), V(0, .05, .62), .030, f.t["cadre2"]), f.tube(V(0, .05, .05), V(0, .37, .05), .032, f.t["cadre"]), f.tube(V(0, .20, .05), V(0, .30, .56), .026, f.t["cadre"]), [f.tube(V(-.26, .05, z), V(.26, .05, z), .026, f.t["cadre2"]) for z in (-.72, .60)], m.tube(p.J[10] * .5 + p.J[13] * .5 + V(-.19, .06, .06), p.J[10] * .5 + p.J[13] * .5 + V(.19, .06, .06), .044, m.t["coussin"]), [f.disque(V(s * .24, .60, -.40), GA, .15, .045, f.t["poids"]) for s in (-1, 1)], [(m.tube(p.prise[i][0] - p.prise[i][1] * .06, p.prise[i][0] + p.prise[i][1] * .06, .0165, m.t["poids"]), f.tube(p.J[1] - p.dev * .17 + GA * s * .18, p.prise[i][0], .018, f.t["cadre"])) for i, s in ((D, -1), (G, 1))])
MC_ = lambda r, **k: Z(r, ("p", -.14, .32, .50, (0, 1, .3)), aD=PM, y=.505, **k); ex("Machine Lying Crunch", [MC_(2, tt=4), MC_(38, tt=18)], M_crunch_couche(), -64, 8)
def M_rotation(debout_=False):
    def x(f, d, m, p, q, E): b = (p.J[8] + p.J[11]) / 2; h = unit(p.J[11] - p.J[8]); w = np.cross(h, HAUT); f.coussin(V(0, b[1] - .125, b[2] + .03), h, unit(w), HAUT, (.19, .19, .040)); f.tube(V(0, .05, b[2]), V(0, b[1] - .16, b[2]), .040, f.t["cadre"]); f.tube(V(0, .05, -.55), V(0, .05, .58), .030, f.t["cadre2"]); f.tube(V(0, .05, .55), V(0, 1.62, .55), .034, f.t["cadre"]); [f.tube(V(-.26, .05, z), V(.26, .05, z), .026, f.t["cadre2"]) for z in (-.52, .56)]; f.coussin(V(0, p.J[1][1] - .14, p.J[1][2] + .20), GA, HAUT, AVANT, (.15, .11, .035)); f.tube(V(0, p.J[1][1] - .14, p.J[1][2] + .22), V(0, p.J[1][1] - .14, .55), .026, f.t["cadre"]); [(f.tube(V(s * .02, p.J[1][1] - .02, .50), p.prise[i][0] + V(0, 0, .02), .018, f.t["cadre"]), m.tube(p.prise[i][0] - p.prise[i][1] * .06, p.prise[i][0] + p.prise[i][1] * .06, .0165, m.t["poids"])) for i, s in ((D, -1), (G, 1))]; colonne(f, .0, .86, .22 * (.5 - abs(q - .5)) * 2, haut=1.7, pile=(.24, 1.0))
    return x
RO_ = lambda v: S((0, .575, 0), 2, (90, 7, 90, 0), aD=("b", -.02, .30, .27, (-1, -.2, .5), (0, 0, -1), (1, .1, 0)), vh=v); ex("Seated Machine Trunk Rotation|Rotary Torso", [RO_(-42), RO_(42)], M_rotation(), 150, 8, vue="dos")
def M_coaster():
    def x(f, d, m, p, q, E):
        k = (p.J[9] + p.J[12]) / 2; o = V(0, 1.02, .04); R_ = .72; A = [o + R_ * V(0, -cs(a), sn(a)) for a in range(-46, 62, 6)]; [f.tube(a + GA * s * .07, b + GA * s * .07, .016, f.t["acier"]) for a, b in zip(A, A[1:]) for s in (-1, 1)]; f.coussin(k + V(0, -.075, -.04), GA, unit(p.J[9] - p.J[10]), HAUT, (.17, .17, .035)); [f.tube(V(s * .26, .04, -.62), V(s * .26, .04, .80), .028, f.t["cadre2"]) for s in (-1, 1)]; f.tube(A[0], V(0, .04, -.56), .028, f.t["cadre"]); f.tube(A[-1], V(0, .04, .74), .028, f.t["cadre"]); f.tube(V(0, .04, .74), V(0, 1.24, .60), .034, f.t["cadre"]); f.tube(V(-.27, 1.16, .60), V(.27, 1.16, .60), .026, f.t["cadre"]); [(f.coussin(V(s * .22, 1.12, .40), GA, AVANT, HAUT, (.05, .16, .028)), f.tube(V(s * .22, 1.09, .60), V(s * .22, 1.09, .26), .020, f.t["cadre"]), m.tube(V(s * .22, 1.13, .55), V(s * .22, 1.28, .56), .0165, m.t["poids"])) for s in (-1, 1)]; f.tube(V(-.26, .04, .74), V(.26, .04, .74), .028, f.t["cadre2"]); f.tube(V(-.26, .04, -.58), V(.26, .04, -.58), .028, f.t["cadre2"])
    return x
CT = lambda a: (lambda n, t, e, f_: S((n[0], n[1] - TR * cs(t), n[2] - TR * sn(t)), t, (e + t, 4, f_, 62), aD=("m", -.22, 1.20, .52, (-.3, -1, -.2), (1, 0, 0), (0, 1, .2)), tt=6))(V(0, 1.42, .16), 16, *a); ex("Knee Raise Ab Coaster", [CT((-18, 84)), CT((66, 116))], M_coaster(), -58, 6)
# ---------------------------------------------------------------- relevé turc
def turc():
    b = lambda x, z, y=.085: ("p", x, y, z, (.15, 1, .3)); jD = ("p", -.18, CH, .42, (-.2, 1, .3)); T_ = lambda k: bras_vers(dict(k, aD=(90, 5, 3)), (0, 1, 0))
    K = [dict(S((0, .105, 0), -88, jD, b(.30, .86, .07), aG=("m", .50, .05, -.20, (.4, -.5, -.5), (0, -1, 0))), tt=8), dict(S((0, .115, 0), -14, jD, b(.30, .86, .07), aG=("m", .36, .045, -.26, (.5, 0, -.8), (0, -1, 0)))), dict(S((0, .50, .02), 4, jD, ("p", .13, .07, -.42, (0, -1, .6), (0, -.45, -.9)), aG=("m", .30, .52, .10, (.5, -.1, -.8), (-1, 0, 0)))), dict(S((0, CH + JB - .006, .18), 2, ("p", -.14, CH, .24, (-.1, 0, 1)), ("p", .14, CH, .16, (0, -.1, 1)), aG=("m", .29, .93, .22, (.5, -.1, -.8), (-1, 0, 0))))]
    return [T_(k) for k in K]
ex("Turkish Get Up|Turkish Get-Up", turc(), tout(M_support("tapis", z0=-1.0, z1=1.05, l=.40), M_kettles(seul=D)), -38, 9, images=49)
ex("Butt-Ups", [PL(.325, jD=PF()), S((0, .565, .925), 118, PF(z=.10), aD=avant_bras(NB + .245), tt=-10)], SOLP, *PV)
