# Le reste de la bibliothèque : haltérophilie, portés, traîneau, sauts, cardio, gymnastique, étirements, yoga, cou.
from regles_sol import *
from regles_sol import _pl
from familles_bas import _angle, _buste, _corps, _course, _vers_oeil, _post
from regles_haut import _poteau, R
from regles_bas import M_blocs, M_caisse, M_barre_dos
from familles_haut import _suspendu
H0 = CH + JB - .006; ORP = (0, -.75, .62)
def f_(x, z=0., y=CH, g=None, o=None): return ("p", -x, y, z, g or (-.15, 0, 1)) + ((o,) if o else ())
# ================================================================ haltérophilie : le trajet de la charge, étape par étape
def _mains(ch, x, y, z, coude, paume, doigts=None): a = ("m", -x, y, z, coude, paume, doigts); return dict(aD=a, aG=miroir(a))
TIRE = ((-.6, .1, -.7), (0, -.25, -1), (0, -1, .1)); TIREN = ((-.4, .1, -.9), (1, 0, -.1), (0, -1, .1))      # bras tendus : prise de barre (paumes vers soi) ou d'haltère (paumes face à face)
def etape(nom, x=.27, lat=False, une=None):
    """Une pose clé d'un mouvement d'haltérophilie. x : l'écart des mains ; lat : la charge est tenue de chaque côté (haltères), pas devant."""
    T_ = TIREN if lat else TIRE; dy = math.sqrt(max((BR * .985) ** 2 - (x - c_.epaule) ** 2, .04)); large = x > .4; zs = -.02 if lat else .115
    def tenu(b, t, e, dz=0., y=None, **k): nu = V(*b) + V(0, cs(t), sn(t)) * TR; return S(b, t, f_(e, **k.pop("p", {})), **_mains(0, x, nu[1] - dy if y is None else y, nu[2] + dz, *T_), **k)
    if nom == "sol": return tenu((0, .47 if large else .545, -.34), 66 if large else 60, .16, -.02, y=.225 if not lat else .20, tt=-24)
    if nom == "genoux": return tenu((0, .80, -.28), 53, .15, .0, tt=-20)
    if nom == "blocs": return tenu((0, .70, -.31), 52, .16, .0, tt=-22)
    if nom == "hanches": return tenu((0, .885, -.11), 23, .15, .02, tt=-8)
    if nom == "haut":       # debout sur la pointe, la charge tirée haut, coudes au-dessus des poignets
        y = 1.30 if not large else 1.22; return S((0, 1.005, .02), -4, f_(.15, -.02, .155, o=ORP), **_mains(0, x if not lat else .23, y, .17, (-.95, .75, -.15), (0, -.5, -1) if not lat else (.6, 0, -.8), (.25, -1, .1)))
    if nom == "rotation":   # les coudes passent sous la charge : l'avant-bras à l'horizontale, la main tourne avec lui
        return S((0, .895, -.07), 4, f_(.17), **(_mains(0, max(x, .245), 1.265, .205, (-.55, -.75, -.60), (0, -1, 0), (-.05, .05, 1)) if not lat else _mains(0, .235, 1.23, .20, (-.40, -.85, -.45), (1, 0, 0), (0, .05, 1))))
    if nom == "bascule":    # l'arraché : à hauteur du visage, la main passe au-dessus du coude
        return S((0, .955, -.04), 1, f_(.17, 0, .115), **(_mains(0, x, 1.50, .17, (-.35, -.85, -.45), (0, -1, .15), (0, .15, 1)) if not lat else _mains(0, .215, 1.49, .20, (-.55, -.75, -.40), (.55, -.85, .1), (0, .10, 1))))
    if nom in ("reception", "epaules", "flexion"):
        b, t, e = dict(reception=((0, .80, -.15), 11, .19), epaules=((0, H0, 0), 2, .16), flexion=((0, .855, -.05), 1, .16))[nom]; nu = V(*b) + V(0, cs(t), sn(t)) * TR
        return S(b, t, f_(e), **(_mains(0, max(x, .235), nu[1] + .030, nu[2] + .135, (-.25, -.35, 1), (0, .6, .6), (-.10, .78, -.55)) if not lat else _mains(0, .215, nu[1] + .005, nu[2] + .125, (-.3, -1, .35), (1, 0, .05), (0, 1, .05))))
    p = (-.55, 0, -.9), (0, 0, 1) if not lat else (1, 0, .1), (0, 1, .02)
    if nom in ("squat", "tenue", "tenue-basse", "fente"):
        b, t, j, g = dict(squat=((0, .43, -.20), 25, f_(.22, 0, g=(-.45, 0, 1)), None), tenue=((0, H0, 0), 2, f_(.16), None))[nom] if nom in ("squat", "tenue") else ((0, .84, -.10), 7, f_(.19), None) if nom == "tenue-basse" else ((0, .80, .02), 2, f_(.09, .36, g=(-.05, 0, 1)), ("p", .13, .125, -.44, (.1, -.3, 1), (0, -.7, .7))); nu = V(*b) + V(0, cs(t), sn(t)) * TR
        return S(b, t, j, g, **_mains(0, x, nu[1] + dy, nu[2] - .02, *p))
TM = {3: None, 4: [0, .32, .60, 1], 5: [0, .26, .44, .70, 1], 6: [0, .22, .44, .56, .70, 1], 7: [0, .15, .29, .46, .56, .70, 1], 8: [0, .13, .25, .38, .46, .56, .70, 1], 9: [0, .10, .20, .31, .38, .47, .60, .72, 1]}
def halt(noms, suite, mat, x=.27, lat=False, une=None, tour=-46, equip=None, vue=None, autre=("b", -.42, .06, .18, (.1, -.4, 1), (0, 0, -1), (-.7, .4, -.4))):
    K = [etape(k, x, lat) for k in suite.split()]
    if une is not None:
        for k in K: k["aG"] = autre
    if lat and une is not None:       # une seule charge, ramassée entre les pieds
        for k, n in zip(K, suite.split()):
            if n in ("sol", "genoux", "hanches", "blocs"): a = list(k["aD"]); a[1] = -.02 if n != "hanches" else -.06; a[3] += .04; k["aD"] = tuple(a)
    if une == G:                      # le bras qui travaille est du côté de l'œil : on voit la charge du début à la fin
        for k in K: k["aD"], k["aG"] = k["aG"], miroir(k["aD"])
    ex(noms, K, mat, tour, 4, equip, temps=TM.get(len(K)), **(dict(images=41) if len(K) > 3 else {}), **(dict(vue="face") if lat or vue else {}))
MB, HL = M_barre(.21, .545, .70, "mmd"), M_halteres(); KE, KE1, KEG = M_kettles(), M_kettles(seul=D), M_kettles(seul=G)
halt("Barbell Clean|Power Clean|Muscle Clean", "sol genoux hanches haut rotation reception epaules", MB); halt("Hang Clean|Hang Power Clean", "genoux hanches haut rotation reception epaules", MB, equip="barre poids_corps")
halt("Clean from Blocks|Power Clean from Blocks", "blocs hanches haut rotation reception epaules", tout(M_blocs(.12, .27), MB)); halt("Clean and Jerk", "sol genoux hanches haut rotation reception epaules flexion fente", MB)
halt("Barbell Clean and Press", "sol genoux hanches haut rotation reception epaules tenue", MB); halt("Barbell High Pull", "sol genoux hanches haut", MB); halt("Barbell Hang High Pull", "genoux hanches haut", MB)
halt("Kettlebell Sumo High Pull", "sol hanches haut", M_coupe("kettle"), x=.055, tour=-38, vue="face")
halt("Barbell Snatch|Power Snatch|Muscle Snatch", "sol genoux hanches haut bascule tenue-basse tenue", MB, x=.46); halt("Snatch", "sol genoux hanches haut bascule squat tenue", MB, x=.46); halt("Hang Snatch|Hang Snatch - Below Knees", "genoux hanches haut bascule squat tenue", MB, x=.46)
halt("Push Jerk|Power Jerk|Barbell Jerk", "epaules flexion tenue-basse tenue", MB, x=.28, tour=-42); halt("Split Jerk", "epaules flexion fente", MB, x=.28, tour=-50)
SB = [S((0, H0, 0), 3, f_(.20), aD=("b", .03, -.085, .46, (-.7, -.3, .2), (0, 1, 0), (1, 0, 0))), S((0, .43, -.20), 25, f_(.22, 0, g=(-.45, 0, 1)), aD=("b", .42, -.17, .28, (-.2, -.5, .6), (0, 1, 0), (1, .1, 0)))]; ex("Snatch Balance", SB, MB, -44, 4)
halt("Dumbbell Clean", "sol genoux hanches haut rotation reception epaules", HL, x=.27, lat=True); halt("Dumbbell Hang Power Clean", "genoux hanches haut rotation reception epaules", HL, x=.27, lat=True); halt("Dumbbell Clean and Press", "sol hanches haut rotation reception epaules tenue", HL, x=.25, lat=True)
halt("Dumbbell Snatch", "sol hanches haut bascule tenue-basse tenue", M_halteres(seul=G), x=.22, lat=True, une=G); halt("Kettlebell Clean", "sol hanches haut rotation epaules", KEG, x=.22, lat=True, une=G); halt("Kettlebell Snatch", "sol hanches haut bascule tenue", KEG, x=.22, lat=True, une=G)
halt("Kettlebell Clean and Jerk", "sol hanches haut rotation epaules flexion tenue", KEG, x=.22, lat=True, une=G); halt("Double Kettlebell Clean|Double Kettlebell Dead Clean", "sol hanches haut rotation epaules", KE, x=.24, lat=True)
halt("Double Kettlebell Jerk", "epaules flexion tenue-basse tenue", KE, x=.23, lat=True); halt("Double Kettlebell Split Jerk", "epaules flexion fente", KE, x=.23, lat=True, tour=-50); halt("Double Kettlebell Dead Split Snatch", "sol hanches haut bascule fente", KE, x=.23, lat=True, tour=-50)
def M_buche(): return lambda f, d, m, p, q, E: (lambda c: (m.tube(c - GA * .52, c + GA * .52, .115, (150, 124, 92)), [m.disque(c + GA * s * k, GA, .19, .04, m.t["poids"]) for s in (-1, 1) for k in (.58, .63)]))((p.prise[D][0] + p.prise[G][0]) / 2 + p.dev * .03)
halt("Log Clean and Press", "sol hanches reception epaules tenue", M_buche(), x=.20, lat=True)
# ================================================================ marcher, courir, porter
def MAR(s, aD=(6, 6, 10), aG=None, t=3, pas=.26, x=.10, dy=0., bal=0, **k):
    """Un pas : s = 1, le pied droit devant ; s = −1, le gauche ; s = 0, le pied qui passe."""
    av = lambda c: ("p", c * x, CH + dy + .02, pas, (0, .1, 1), (0, .28, .96)); ar = lambda c: ("p", c * x, CH + dy + .055, -pas * .92, (0, 0, 1), (0, -.62, .78)); b = (0, H0 + dy - .042, 0)
    if bal: aD, aG = (aD[0] - bal * s,) + tuple(aD[1:]), ((aG or aD)[0] + bal * s,) + tuple((aG or aD)[1:])
    if s == 0: return S((0, H0 + dy - .004, 0), t, ("p", -x * .9, CH + dy, 0, (0, 0, 1)), ("p", x * .9, CH + dy + .115, -.13, (0, 0, 1), (0, -.35, .94)), aD=aD, aG=aG, **k)
    return S(b, t, av(-1) if s > 0 else ar(-1), ar(1) if s > 0 else av(1), aD=aD, aG=aG, **k)
def marche(noms, mat=None, tour=-34, pl=4, equip=None, **k): ex(noms, [MAR(1, **k), MAR(0, **k), MAR(-1, **k)], mat, tour, pl, equip)
PEND = (3, 7, 4, 0, 0); marche("Walking Cardio|Walking", bal=22, aD=(4, 6, 14)); marche("Dumbbell Farmer Carry|Farmer's Walk|Farmer Walk", HL, aD=PEND)
marche("Unilateral Farmer Walk", KEG, aD=(4, 10, 10), aG=PEND); marche("Suitcase Carry", M_halteres(seul=G, r=.074), aD=(4, 10, 10), aG=PEND)
def M_cadre_porte(): return lambda f, d, m, p, q, E: [((m if i == E["pres"] else f).tube(p.prise[i][0] - AVANT * .62 + V(0, -.02, 0), p.prise[i][0] + AVANT * .62 + V(0, -.02, 0), .042, (150, 124, 92))) for i in (D, G)] + [f.tube(p.prise[D][0] * .5 + p.prise[G][0] * .5 + V(-.30, -.02, z), p.prise[D][0] * .5 + p.prise[G][0] * .5 + V(.30, -.02, z), .036, (150, 124, 92)) for z in (-.56, .56)]
marche("Timber Frame Carry", M_cadre_porte(), aD=(3, 10, 4, 0, 0), pas=.20); TOP = lambda x=.02: ("b", BR * .985, .0, x, (0, -1, .3), (0, 0, -1))
marche("Dumbbell Single-Arm Overhead Carry", M_halteres(seul=G), aG=TOP(), aD=("b", -.52, .0, .05, (0, -1, .3), (0, 0, -1))); marche("Double Dumbbell Overhead Carry", HL, aD=TOP()); marche("Overhead Kettlebell Carry", KEG, aG=TOP(), aD=("b", -.52, .0, .05, (0, -1, .3), (0, 0, -1)))
marche("Sandbag Bear Hug Carry", M_coupe("sac"), aD=("b", -.22, .245, .02, (-.6, .1, .9), (0, -1, 0), (0, .1, -1)), t=-2)
def M_sac_dos(): return lambda f, d, m, p, q, E: (f.coussin(p.J[1] - p.dos * .21 - p.dev * .185, p.lat, p.dos, p.dev, (.145, .215, .085), (92, 104, 84)), [m.tube(p.J[1] + p.lat * s * .115 + p.dos * .045 - p.dev * .03, p.J[1] + p.lat * s * .125 - p.dos * .20 + p.dev * .115, .015, (70, 78, 64)) for s in (-1, 1)])
marche("Rucking", M_sac_dos(), aD=(4, 6, 14), bal=18, tour=-52); marche("Heel-to-Toe Walk", aD=(8, 38, 6), pas=.115, x=.02, tour=-46)
def M_tapis_course(incl=0.):
    def x(f, d, m, p, q, E):
        a = AVANT * cs(incl) + HAUT * sn(incl); n = HAUT * cs(incl) - AVANT * sn(incl); o = V(0, .11, -.10); f.boite(o, GA, a, n, (.36, .82, .055), f.t["cadre2"]); f.boite(o + n * .058, GA, a, n, (.27, .80, .006), f.t["coussin"]); [f.tube(o + GA * s * .33 + a * .74, V(s * .33, 1.16 + .5 * sn(incl), .78), .028, f.t["cadre"]) for s in (-1, 1)]; [f.tube(V(s * .33, 1.02 + .5 * sn(incl), .76), V(s * .33, .98 + .4 * sn(incl), .38), .022, f.t["cadre2"]) for s in (-1, 1)]; f.boite(V(0, 1.20 + .5 * sn(incl), .80), GA, unit(V(0, .85, .5)), unit(V(0, .5, -.85)), (.34, .12, .03), f.t["cadre"])
    return x
marche("Treadmill Walk|Treadmill", M_tapis_course(), tour=-62, aD=(4, 6, 14), bal=22, dy=.09); 
def MARP(s, a=15, **k): r = MAR(s, dy=.09, t=9, aD=(4, 6, 14), bal=22, **k); r["jD"], r["jG"] = [tuple(j[:2]) + (j[2] + j[3] * sn(a),) + tuple(j[3:]) for j in (r["jD"], r["jG"])]; return r
ex("Incline Treadmill Walk|Treadmill Climbing", [MARP(1), MARP(0), MARP(-1)], M_tapis_course(15), -64, 2)
def COU(s, t=8, h=62, dy=0., av=.0, bras=34, k_=112, **k):
    """Une foulée de course : s = 1, le genou droit monte, la jambe gauche pousse."""
    g, d_ = (h, 2, k_ - 14, 12), (-14, 2, 16, 42); B = lambda e: (e, 9, 88, 20, 0); return S((0, H0 + .035 + dy, 0), t, g if s > 0 else d_, d_ if s > 0 else g, aD=B(-bras if s > 0 else bras + 8), aG=B(bras + 8 if s > 0 else -bras), **k)
def course(noms, mat=None, tour=-60, pl=3, equip=None, **k): ex(noms, [COU(1, **k), COU(-1, **k)], mat, tour, pl, equip)
course("Running|Run"); course("Sprint", h=82, t=14, bras=52); course("Jogging in Place", h=46, t=3, bras=24); course("High Knees|Hopping High Knee Tap", h=94, t=1, k_=112, bras=32); course("Treadmill Run", M_tapis_course(), dy=.09)
TF = lambda s: S((0, H0 - .004, 0), 4, (-4 if s > 0 else 2, 2, 118 if s > 0 else 8, 30), (2 if s > 0 else -4, 2, 8 if s > 0 else 118, 30), aD=(-20 if s > 0 else 34, 9, 84, 20), aG=(34 if s > 0 else -20, 9, 84, 20)); ex("Butt Kicks|Heel Flicks", [TF(1), TF(-1)], None, -62, 3)
ex("Double Leg Butt Kick", [S((0, .83, -.10), 14, f_(.12), aD=(-20, 9, 40)), S((0, 1.16, 0), 3, (-4, 3, 122, 40), aD=(30, 9, 84, 20))], None, -60, 3)
# ================================================================ sauts
ACR = lambda y=.56, z=-.26, t=38, e=.17, a=(-34, 8, 14): S((0, y, z), t, f_(e, g=(-.25, 0, 1)), aD=a, tt=-16)
def air(h, jD=(0, 3, 4, 60), a=(150, 14, 10), t=0, **k): return S((0, H0 + h, 0), t, jD, aD=a, **k)
ex("Countermovement Jump|Dumbbell Jump", [ACR(), air(.24)], None, -46, 4, "poids_corps"); ex("Dumbbell Jump", [ACR(a=(2, 8, 4)), air(.20, a=(2, 8, 4))], HL, -46, 4, "haltere")
ex("Tuck Jump|Knee Tuck Jump", [ACR(), air(.26, (108, 5, 112, 40), (62, 14, 36), 8)], None, -50, 4); ex("Star Jump", [ACR(e=.12, a=(30, 6, 30)), air(.22, (0, 32, 3, 55), (0, 128, 6, 0, 90))], None, 8, 4, mains="ouvertes")
ex("Pogo Jumps", [S((0, H0 - .02, 0), 2, f_(.11), aD=(10, 12, 80, 20)), S((0, H0 + .13, 0), 1, (0, 2, 3, 62), aD=(22, 12, 84, 20))], None, -44, 4)
ex("Frog Jump", [S((0, .36, -.14), 34, f_(.24, g=(-.75, 0, 1)), aD=("b", -.52, .14, -.10, (0, -.3, 1), (0, -1, 0)), tt=-16), air(.20, (12, 14, 14, 55), (150, 14, 10), 4)], None, -36, 5, images=41)
ex("Jumping Jacks|Star Jacks", [S((0, H0, 0), 0, (0, 2, 3, 8), aD=(0, 8, 4, 0, 0)), S((0, H0 - .015, 0), 0, (0, 23, 3, 12), aD=(0, 158, 10, 0, 0))], None, 8, 4, mains="ouvertes"); ex("Squat Jack", [S((0, .84, -.08), 14, f_(.10), aD=JOINTES), S((0, .60, -.20), 30, f_(.33, g=(-.6, 0, 1)), aD=JOINTES, tt=-10)], None, 14, 4)
ex("Skater Jumps", [S((-.34, .74, -.08), 28, ("p", -.40, CH, .02, (-.2, 0, 1)), ("p", .06, .24, -.40, (.2, -.4, 1), (0, -.6, -.8)), aD=(-26, 14, 30), aG=(58, 4, 30), tt=-10), S((.34, .74, -.08), 28, ("p", -.06, .24, -.40, (-.2, -.4, 1), (0, -.6, -.8)), ("p", .40, CH, .02, (.2, 0, 1)), aD=(58, 4, 30), aG=(-26, 14, 30), tt=-10)], None, 16, 5)
LH = lambda x, h, mat=None: [S((-x, H0 - .10, -.05), 12, ("p", -x - .09, CH, 0, (-.1, 0, 1)), ("p", -x + .09, CH, 0, (.1, 0, 1)), aD=(10, 14, 82, 20)), S((0, H0 + h, 0), 6, ("p", -.09, CH + h + .16, -.06, (-.1, 0, 1), (0, -.5, .86)), aD=(30, 16, 82, 20)), S((x, H0 - .10, -.05), 12, ("p", x - .09, CH, 0, (-.1, 0, 1)), ("p", x + .09, CH, 0, (.1, 0, 1)), aD=(10, 14, 82, 20))]
def M_plot(): return lambda f, d, m, p, q, E: (f.boite(V(0, .012, .0), GA, HAUT, AVANT, (.12, .012, .12), (214, 88, 70)), [f.tube(V(0, .02 + .055 * k, 0), V(0, .075 + .055 * k, 0), .085 - .018 * k, (235, 122, 95) if k != 2 else (240, 232, 218), reflet=False) for k in range(4)])
ex("Lateral Hops", LH(.24, .10), lambda f, d, m, p, q, E: f.boite(V(0, .006, .0), GA, HAUT, AVANT, (.014, .006, .42), (214, 88, 70)), 12, 9); ex("Lateral Cone Hops", LH(.28, .16), M_plot(), 12, 7)
ex("Lateral Bound", LH(.44, .12), None, 14, 5)
BO1 = M_caisse((0, .215, .52), (.32, .215, .26)); BJ = [ACR(), S((0, H0 + .40, .30), 18, ("p", -.12, .72, .40, (-.1, 0, 1)), aD=(96, 12, 14)), S((0, .97, .42), 24, ("p", -.13, .43 + CH, .54, (-.2, 0, 1)), aD=(58, 10, 20), tt=-8)]
ex("Box Jumps|Box Jump", BJ, BO1, -62, 6, images=41); ex("Bench Jump", BJ, M_banc_plat(.43, .22, .86, .17), -62, 6, images=41)
ex("Single-Leg Box Jump", [S((.03, .72, -.18), 34, ("p", -.06, CH, 0, (-.1, 0, 1)), ("p", .10, .26, -.34, (0, -.3, 1), (0, -.7, -.7)), aD=(-34, 8, 14), tt=-14), S((.03, H0 + .40, .30), 18, ("p", -.06, .72, .42, (-.1, 0, 1)), ("p", .10, .80, .06, (0, 0, 1)), aD=(96, 12, 14)), S((.03, .99, .42), 24, ("p", -.06, .43 + CH, .54, (-.2, 0, 1)), ("p", .10, .72, .20, (0, 0, 1), (0, -.7, -.7)), aD=(58, 10, 20), tt=-8)], BO1, -62, 6, images=41)
ex("Depth Jump", [S((0, H0 + .43, -.52), 4, ("p", -.12, .43 + CH, -.50, (-.1, 0, 1)), aD=(6, 8, 10)), S((0, .62, -.10), 34, f_(.16, .08), aD=(-34, 8, 14), tt=-14), S((0, H0 + .24, .12), 0, (0, 3, 4, 60), aD=(150, 14, 10))], M_caisse((0, .215, -.62), (.32, .215, .26)), -62, 5, images=41)
ex("Broad Jump", [S((0, .56, -.62), 42, f_(.15, -.36), aD=(-40, 8, 12), tt=-16), S((0, 1.10, .02), 22, (24, 3, 34, 40), aD=(140, 12, 12)), S((0, .58, .40), 40, f_(.16, .64), aD=(70, 10, 14), tt=-14)], None, -66, 5, images=41)
# ================================================================ cardio : machines
NOIR = (62, 58, 60)
def _manivelle(a, o, r=.165): return o + V(0, cs(a), sn(a)) * r
def _pedale(a, o, r, x=.115, y=.0): P = _manivelle(a, o, r); return ("p", x, P[1] + CH - .01 + y, P[2] - .055, (0, .7, 1))
def VELO(o, selle, t, mains_, r=.165, a0=20):
    """Un demi-tour de pédales : le pied droit pousse, le gauche remonte."""
    def cle(a): d_ = _pedale(a, o, r); g_ = _pedale(a + 180, o, r); return S(tuple(selle), t, ("p", -d_[1]) + d_[2:], g_, aD=mains_(a)[0], aG=mains_(a)[1])
    return [cle(a0 + 180 * k / 4) for k in range(5)]
def M_pedalier(o, r=.165, a0=20): return lambda f, d, m, p, q, E: (f.disque(o, GA, .085, .03, f.t["cadre"]), [((m if s == (1 if E["pres"] == G else -1) else f).tube(o + GA * s * .06, _manivelle(a0 + 180 * q + (0 if s < 0 else 180), o, r) + GA * s * .06, .013, f.t["acier"]), (m if s == (1 if E["pres"] == G else -1) else f).boite(_manivelle(a0 + 180 * q + (0 if s < 0 else 180), o, r) + GA * s * .115 + V(0, -.012, 0), GA, HAUT, AVANT, (.050, .010, .055), NOIR)) for s in (-1, 1)])
def M_velo(o, selle, genre="route"):
    def x(f, d, m, p, q, E):
        b = V(*selle); f.tube(V(0, .05, b[2] - .22), V(0, .05, o[2] + .52), .030, f.t["cadre2"]); [f.tube(V(-.25, .045, z), V(.25, .045, z), .028, f.t["cadre2"]) for z in (b[2] - .20, o[2] + .50)]; f.tube(o, V(0, b[1] - .16, b[2] + .02), .034, f.t["cadre"]); f.coussin(b + V(0, -.125, .01), GA, AVANT, HAUT, (.085, .13, .030)); g = (p.prise[D][0] + p.prise[G][0]) / 2
        if genre == "couche": f.coussin(b + V(0, .20, -.20), GA, unit(V(0, 1, -.25)), unit(V(0, .25, 1)), (.17, .24, .040)); f.tube(b + V(0, -.16, -.06), b + V(0, .26, -.25), .026, f.t["cadre"]); f.tube(V(0, .05, b[2]), b + V(0, -.16, 0), .034, f.t["cadre"]); f.boite(o + V(0, .16, .12), GA, HAUT, AVANT, (.075, .24, .20), f.t["cadre"]); f.tube(o + V(0, .36, .14), V(0, 1.10, o[2] + .10), .028, f.t["cadre"]); f.boite(V(0, 1.14, o[2] + .09), GA, unit(V(0, .9, .4)), unit(V(0, .4, -.9)), (.17, .10, .022), f.t["cadre2"]); [m.tube(b + V(s * .24, -.08, .02), b + V(s * .24, .02, .16), .016, m.t["poids"]) for s in (-1, 1)]; return
        if genre == "air": f.disque(o + V(0, .16, .40), GA, .33, .09, f.t["cadre"]); [f.disque(o + V(0, .16, .40) + GA * s * .06, GA, .24, .02, f.t["coussin"], trou=True) for s in (-1, 1)]; [((m if i == E["pres"] else f).tube(V(s * .16, .42, o[2] + .10), p.prise[i][0] + V(0, .04, 0), .018, f.t["cadre"]), (m if i == E["pres"] else f).tube(p.prise[i][0] - p.prise[i][1] * .06, p.prise[i][0] + p.prise[i][1] * .06, .017, m.t["poids"])) for i, s in ((D, -1), (G, 1))]
        else: f.disque(V(0, .30, o[2] + .36), GA, .23, .05, f.t["poids"]); f.tube(o, V(0, .30, o[2] + .36), .030, f.t["cadre"]); f.tube(V(0, .30, o[2] + .34), g + V(0, -.05, -.02), .030, f.t["cadre"]); f.tube(g + V(-.20, -.02, 0), g + V(.20, -.02, 0), .016, f.t["poids"]); f.boite(g + V(0, .09, .09), GA, unit(V(0, .8, .6)), unit(V(0, .6, -.8)), (.10, .065, .018), f.t["cadre2"])
    return x
OV, SV = V(0, .30, .12), (0, 1.02, -.18); GD = lambda y, z, x=.19: (lambda a: (("m", -x, y, z, (-.5, -1, -.2), (0, -1, 0), (.2, -.1, 1)), ("m", x, y, z, (.5, -1, -.2), (0, -1, 0), (-.2, -.1, 1))))
ex("Stationary Bike|Cycling|Spin Bike", VELO(OV, SV, 34, GD(1.10, .44)), tout(M_velo(OV, SV), M_pedalier(OV)), -66, 4)
AIR = lambda a: (("m", -.21, 1.16, .30 + .12 * cs(a), (-.7, -1, -.4), (1, 0, 0), (0, .3, 1)), ("m", .21, 1.16, .30 - .12 * cs(a), (.7, -1, -.4), (-1, 0, 0), (0, .3, 1))); ex("Assault Bike|Assault Air Bike|Air Bike", VELO(OV, SV, 12, AIR), tout(M_velo(OV, SV, "air"), M_pedalier(OV)), -62, 4)
OC, SC_ = V(0, .44, .62), (0, .62, -.16); CO_ = lambda a: (("m", -.24, .60, -.02, (-.5, 0, -1), (1, 0, 0), (0, .2, 1)), ("m", .24, .60, -.02, (.5, 0, -1), (-1, 0, 0), (0, .2, 1))); ex("Recumbent Bike", VELO(OC, SC_, -16, CO_, .15), tout(M_velo(OC, SC_, "couche"), M_pedalier(OC, .15)), -64, 5)
def ELL(s):
    z = .24 * s; pD, pG = ("p", -.13, .34 + CH + (.03 if s > 0 else .10), z, (0, 0, 1)), ("p", .13, .34 + CH + (.10 if s > 0 else .03), -z, (0, 0, 1)); m_ = lambda x, u: ("m", x, 1.52, .40 + .15 * u, (np.sign(x) * .5, -1, -.4), (-np.sign(x), 0, 0), (0, .5, 1)); return S((0, .34 + H0 - .05, -.02), 6, pD, pG, aD=m_(-.24, -s), aG=m_(.24, s))
def M_ellipt(): return lambda f, d, m, p, q, E: (f.tube(V(0, .06, -.95), V(0, .06, .90), .036, f.t["cadre2"]), [f.tube(V(-.28, .05, z), V(.28, .05, z), .030, f.t["cadre2"]) for z in (-.92, .88)], f.disque(V(0, .42, -.72), GA, .30, .10, f.t["cadre"]), f.tube(V(0, .08, .62), V(0, 1.45, .74), .040, f.t["cadre"]), f.boite(V(0, 1.50, .74), GA, unit(V(0, .85, .5)), unit(V(0, .5, -.85)), (.15, .11, .025), f.t["cadre2"]), [(lambda T, k, h: (T.tube(V(s * .13, .40 - .12 * math.sin(math.pi * (k[2] + .3)), -.72), k + V(0, -.115, .28), .020, f.t["cadre"]), T.boite(k + V(0, -.095, .05), GA, HAUT, AVANT, (.065, .016, .17), NOIR), T.tube(k + V(0, -.115, .28), V(s * .22, .80, .62), .018, f.t["cadre"]), T.tube(V(s * .22, .80, .62), h + V(0, .05, 0), .018, f.t["cadre"]), T.tube(h + V(0, -.05, 0), h + V(0, .06, 0), .021, T.t["coussin"])))(m if i == E["pres"] else f, p.J[10 + 3 * i], p.prise[i][0]) for i, s in ((D, -1), (G, 1))])
ex("Elliptical Trainer|Elliptical", [ELL(1), ELL(-1)], M_ellipt(), -64, 4)
RA = lambda z, t, y, w: S((0, .43, z), t, ("p", -.10, .25, .72, (0, 1, .2), (0, .35, .94)), aD=("m", -.13, y, w, (-.55, -.2, -1), (0, -1, 0), (0, 0, 1)))
def M_rameur(): return lambda f, d, m, p, q, E: (lambda b, g: (f.tube(V(0, .22, -.92), V(0, .30, .62), .034, f.t["cadre"]), f.tube(V(-.22, .04, -.90), V(.22, .04, -.90), .026, f.t["cadre2"]), f.tube(V(0, .04, -.90), V(0, .22, -.90), .026, f.t["cadre"]), f.coussin(V(0, .325, b[2]), GA, AVANT, HAUT, (.15, .11, .028)), f.disque(V(0, .44, 1.06), GA, .28, .11, f.t["cadre"]), f.disque(V(0, .44, 1.06) + GA * .06, GA, .20, .02, f.t["coussin"]), f.tube(V(0, .30, .62), V(0, .44, 1.0), .034, f.t["cadre"]), f.tube(V(-.22, .04, 1.05), V(.22, .04, 1.05), .026, f.t["cadre2"]), f.tube(V(0, .04, 1.05), V(0, .20, 1.05), .026, f.t["cadre"]), f.boite(V(0, .24, .76), GA, unit(V(0, .8, .6)), unit(V(0, .6, -.8)), (.20, .13, .014), f.t["cadre2"]), m.cable([g, V(0, .60, .98)]), m.tube(g - GA * .20, g + GA * .20, .0155, m.t["poids"]), f.tube(V(0, .62, 1.0), V(0, .95, .98), .020, f.t["cadre"]), f.boite(V(0, 1.0, .96), GA, unit(V(0, .9, .4)), unit(V(0, .4, -.9)), (.09, .07, .016), f.t["cadre2"])))((p.J[8] + p.J[11]) / 2, (p.prise[D][0] + p.prise[G][0]) / 2)
ex("Rowing Machine|Rower", [RA(.30, 26, .68, .90), RA(-.10, 2, .70, .40), RA(-.12, -22, .74, -.02)], M_rameur(), -68, 5, temps=[0, .62, 1])
def M_skierg(): return lambda f, d, m, p, q, E: (f.boite(V(0, .035, .20), GA, HAUT, AVANT, (.30, .035, .62), f.t["cadre2"]), f.tube(V(0, .06, .74), V(0, 2.16, .74), .046, f.t["cadre"], bouts=False), f.disque(V(0, .62, .70), AVANT, .23, .10, f.t["cadre"]), f.boite(V(0, 1.42, .68), GA, HAUT, AVANT, (.09, .07, .02), f.t["cadre2"]), f.tube(V(-.20, 2.14, .70), V(.20, 2.14, .70), .026, f.t["cadre"]), [(m.cable([V(s * .17, 2.12, .68), p.prise[i][0]]), m.tube(p.prise[i][0] - p.prise[i][1] * .065, p.prise[i][0] + p.prise[i][1] * .065, .0165, m.t["poids"])) for i, s in ((D, -1), (G, 1))])
SK = lambda s: ("m", -.17, *s, (-.5, -.4, -.6), (1, 0, 0), (0, .2, 1)); ex("Ski Erg|Ski Ergometer", [S((0, H0 + .06, -.02), 2, f_(.12, y=CH + .07), aD=SK((1.92, .30))), S((0, .90, -.14), 24, f_(.12, y=CH + .07), aD=SK((1.28, .34))), S((0, .80, -.24), 48, f_(.12, y=CH + .07), aD=SK((.78, -.02)), tt=-12)], M_skierg(), -62, 4)
def M_escalier(): return lambda f, d, m, p, q, E: ([f.boite(V(0, .10 + .19 * k, -.30 + .26 * k), GA, HAUT, AVANT, (.30, .10 + .19 * k * .0 + .085 * (k > -1) * 0 + .0, .135), f.t["cadre2"]) for k in range(4)], [f.boite(V(0, .195 + .19 * k + .008, -.30 + .26 * k), GA, HAUT, AVANT, (.30, .010, .135), f.t["coussin"]) for k in range(4)], [(f.tube(V(s * .38, .04, -.52), V(s * .38, 1.45, .62), .028, f.t["cadre"]), f.tube(V(s * .38, .04, .62), V(s * .38, 1.62, .62), .034, f.t["cadre"]), f.tube(V(s * .38, .04, -.52), V(s * .38, .04, .64), .030, f.t["cadre2"])) for s in (-1, 1)], f.boite(V(0, 1.66, .62), GA, unit(V(0, .85, .5)), unit(V(0, .5, -.85)), (.40, .12, .03), f.t["cadre"]))
def ESC(q): z = lambda k: -.30 + .26 * k; y = lambda k: .205 + .19 * k + CH; a, b = (1, 2) if q == 0 else (3, 2); d_ = ("p", -.11, y(a), z(a) - .02, (0, .2, 1)); g_ = ("p", .11, y(b), z(b) - .02, (0, .2, 1)); return S((0, y(1.5 if q == 0 else 2.5) + .86 - .12, z(1.6 if q == 0 else 2.5) - .10), 12, d_, g_, aD=("m", -.36, 1.38 + .10 * q, .22 + .08 * q, (-.4, -.4, -1), (0, -1, 0), (0, .4, 1)))
ex("Stair Climber|Stairmaster", [ESC(0), dict(ESC(.5), jD=("p", -.11, .205 + .38 + CH + .06, .08, (0, .3, 1)), b=(0, .205 + .285 + CH + .80, .02)), ESC(1)], M_escalier(), -60, 5)
# ---------------------------------------------------------------- cordes, sac, corde à sauter
def M_ondes(double=False):
    def x(f, d, m, p, q, E):
        for i, s in ((D, -1), (G, 1)):
            g = p.prise[i][0]; o = V(s * .10, .05, 3.0); n = 26; ph = (q * math.pi if not double or i == D else q * math.pi) + (0 if double or i == D else math.pi); P = [g + (o - g) * (k / n) + HAUT * (.26 * math.sin(math.pi * min(1, k / 6)) * math.sin(ph + k * .85) * (1 - k / n) + (.02 if k else 0)) for k in range(n + 1)]; P = [V(a[0], max(a[1], .035), a[2]) for a in P]; T = m if i == E["pres"] else f
            for a, b in zip(P, P[1:]): T.tube(a, b, .021, (118, 92, 66), reflet=False)
            T.tube(g - p.prise[i][1] * .07, g + p.prise[i][1] * .07, .024, NOIR)
        f.disque(V(0, .06, 3.02), GA, .10, .05, f.t["poids"])
    return x
BRP = lambda yd, yg: S((0, .72, -.24), 28, f_(.20, g=(-.4, 0, 1)), aD=("m", -.20, yd, .42, (-.5, -.6, -.6), (1, 0, 0), (0, .2, 1)), aG=("m", .20, yg, .42, (.5, -.6, -.6), (-1, 0, 0), (0, .2, 1)), tt=-10)
ex("Battle Ropes|Battle Rope", [BRP(1.18, .74), BRP(.74, 1.18)], M_ondes(), -48, 6); ex("Battle Rope Double Slam", [dict(BRP(1.55, 1.55), b=(0, .86, -.12), t=8), BRP(.60, .60)], M_ondes(True), -48, 6)
def M_corde_sauter(tours=1):
    def x(f, d, m, p, q, E):
        a, b = p.prise[D][0], p.prise[G][0]; ph = 2 * math.pi * tours * q + math.pi * 1.0; u = V(0, math.cos(ph), math.sin(ph)); n = 28; P = [a + (b - a) * (k / n) * 1.0 + GA * math.sin(2 * math.pi * k / n) * (-.10) + u * 1.02 * math.sin(math.pi * k / n) ** .6 for k in range(n + 1)]; P = [V(c[0], max(c[1], .012), c[2]) for c in P]; dvt = math.sin(ph) * _vers_oeil(m)[2] > 0; T = m if dvt else f
        for c, e in zip(P, P[1:]): T.tube(c, e, .0065, (196, 92, 74), reflet=False)
        [m.tube(g[0] - g[2] * .02, g[0] + g[2] * .13, .014, m.t["poids"]) for g in p.prise]
    return x
CS = lambda y, k: S((0, H0 - .012 + y, 0), 2, (0, 2, 3 + k, 40 if y else 10), aD=(-4, 22, 62, 74, 0)); ex("Jump Rope|Jumping Rope", [CS(0, 3), CS(.085, 6), CS(0, 3)], M_corde_sauter(1), -30, 5); ex("Double Under|Double Unders", [CS(0, 6), CS(.17, 8), CS(0, 6)], M_corde_sauter(2), -30, 5)
GARDE = ("b", .02, .24, .06, (-1, .1, .5), (0, -.3, -1), (.9, .4, -.1))
def FRAPPE(d_, h=0): return S((0, H0 - .045, 0), 8, ("p", -.12, CH + .02, -.24, (-.2, 0, 1)), ("p", .12, CH, .20, (.1, 0, 1)), aD=("b", -.03 + h, BR * .97, -.14, (-.2, -.3, 1), (-1, 0, 0), (0, 1, 0)) if d_ else ("b", .02, .22, .05, (-1, .1, .5), (-.4, 0, -1), (.8, .6, 0)), aG=("b", .02, .22, .05, (-1, .1, .5), (-.4, 0, -1), (.8, .6, 0)) if d_ else ("b", -.03 + h, BR * .97, -.14, (-.2, -.3, 1), (-1, 0, 0), (0, 1, 0)), vr=30 if d_ else -26)
def M_sac_frappe(): return lambda f, d, m, p, q, E: (lambda o, r: (f.tube(V(0, 2.42, o[2]), V(0, 1.90, o[2]), .010, f.t["acier"]), [f.disque(V(0, y, o[2]), HAUT, r, .02, (176, 74, 58), trou=False) for y in (.62,)], f.boite(V(0, 1.22, o[2]), GA, HAUT, AVANT, (r * .93, .62, r * .93), (196, 92, 74), .9), f.disque(V(0, 1.85, o[2]), HAUT, r, .02, NOIR, trou=False), f.tube(V(0, 2.42, o[2] - .30), V(0, 2.42, o[2] + .5), .034, f.t["cadre"]), f.tube(V(0, 2.42, o[2] + .5), V(0, .04, o[2] + .5), .036, f.t["cadre"]), f.boite(V(0, .03, o[2] + .3), GA, HAUT, AVANT, (.28, .03, .34), f.t["cadre2"])))(V(0, 0, .80), .16)
ex("Alternating Punches|Shadow Boxing", [FRAPPE(1), FRAPPE(0)], None, -40, 4); ex("Punching Bag Boxing", [FRAPPE(1), FRAPPE(0)], M_sac_frappe(), -58, 4)
ex("Kickboxing", [S((0, H0 - .045, 0), 6, ("p", -.12, CH + .02, -.26, (-.2, 0, 1)), ("p", .12, CH, .20, (.1, 0, 1)), aD=GARDE), S((.04, H0 - .02, .10), -14, ("p", -.10, 1.16, .98, (-.3, .3, 1), (0, .95, .2)), ("p", .12, CH, .12, (.1, 0, 1)), aD=GARDE)], None, -56, 4)
# ================================================================ burpees et enchaînements au sol
DEB_ = lambda z, a=(4, 6, 8), **k: S((0, H0, z), 1, f_(.12, z), aD=a, **k)
def BUR(z=NH - .36, h=0., mains_=None): u = mains_ or au_sol(NH + .015); return [PL(jD=("p", -.10, .125, 0, (-.2, -1, .4), ORT), aD=u), S((0, .335, NH - .40), 46, ("p", -.12, .11, NH - .34, (-.35, .5, 1), (-.1, -.55, .8)), aD=u, tt=-14), S((0, H0 + h, NH - .22), 0, ("p", -.12, CH + h + (.05 if h else 0), NH - .24, (-.1, 0, 1), (0, -.75, .62) if h else (0, -.3, .95)), aD=("m", -.22, 2.02 + h, NH - .18, (-.5, 0, -.9), (0, 0, 1), (0, 1, .02)))]
ex("Burpee|Burpees", BUR(h=.20), SOLP, -62, 7, images=41)
HA = ("m", -.24, .105, NH + .02, (-.5, .2, -1), (1, 0, 0), (0, -1, .15)); PLH = dict(jD=("p", -.13, .125, 0, (-.2, -1, .4), ORT))
DV = [PL(.60, aD=HA, **PLH), S((0, .40, NH - .42), 52, ("p", -.20, .10, NH - .30, (-.45, .4, 1), (-.1, -.55, .8)), aD=HA, tt=-14), S((0, .86, NH - .34), 20, ("p", -.18, CH, NH - .26, (-.2, 0, 1), (0, -.3, .95)), aD=("m", -.26, 1.26, NH + .12, (-.8, .5, -.3), (1, 0, -.2), (.2, -.6, .4))), S((0, H0, NH - .26), 1, ("p", -.16, CH, NH - .26, (-.1, 0, 1), (0, -.3, .95)), aD=("m", -.24, 1.99, NH - .28, (-.6, 0, -.9), (1, 0, .1), (0, 1, .02)))]
ex("Devil Press|Dumbbell Devil Press", DV, tout(SOLP, HL), -58, 6, images=41); ex("Man Maker|Man Makers", [PL(.60, aD=("m", -.22, .34, NH - .18, (-.3, 1, -.8), (1, 0, 0), (0, -1, .15)), aG=miroir(HA), **PLH)] + [PL(.60, aD=HA, **PLH)] + DV[1:], tout(SOLP, HL), -58, 6, images=41)
# ================================================================ traîneau, pneu, pierres, corde lisse
def M_traineau(zf, pousse=False):
    """Le traîneau chargé ; zf : où il est selon q ; pousse : ses deux montants sont dans les mains."""
    def x(f, d, m, p, q, E):
        z = zf(p, q); [f.boite(V(s * .26, .045, z), GA, AVANT, HAUT, (.030, .50, .030), f.t["cadre"]) for s in (-1, 1)]; [f.boite(V(0, .085, z + k), GA, AVANT, HAUT, (.26, .035, .020), f.t["cadre2"]) for k in (-.30, 0, .30)]; f.tube(V(0, .10, z + .02), V(0, .62, z + .02), .024, f.t["acier"]); [f.disque(V(0, .14 + .058 * k, z + .02), HAUT, .225 - (.02 if k % 2 else 0), .050, f.t["poids"]) for k in range(4)]
        if pousse: [((m if i == E["pres"] else f).tube(V(s * .24, .06, z - .42), V(s * .24, 1.12, z - .42), .024, f.t["cadre"]), f.tube(V(s * .24, .60, z - .42), V(s * .24, .08, z - .05), .020, f.t["cadre"])) for i, s in ((D, -1), (G, 1))]
        else: k = V(0, .10, z + (.50 if p.prise[D][0][2] > z else -.50)); g = (p.prise[D][0] + p.prise[G][0]) / 2; [m.tube(p.prise[i][0], k, .012, (118, 92, 66), reflet=False) for i in (D, G)]
    return x
def POU(s, t=48, y=.80):
    a, b = ("p", -.10, CH + .02, .10, (0, .2, 1), (0, -.35, .94)), ("p", .10, CH + .07, -.62, (0, 0, 1), (0, -.75, .66)); a2, b2 = ("p", -.10, CH + .07, -.62, (0, 0, 1), (0, -.75, .66)), ("p", .10, CH + .02, .10, (0, .2, 1), (0, -.35, .94)); nu = V(0, y, -.12) + V(0, cs(t), sn(t)) * TR; return S((0, y, -.12), t, a if s > 0 else a2, b if s > 0 else b2, aD=("m", -.24, .86, nu[2] + .42, (-.6, -.7, -.5), (0, .1, 1), (0, 1, .1)), tt=-20)
ZT = -.12 + TR * sn(48) + .42; ex("Sled Push|Prowler Sled", [POU(1), POU(-1)], M_traineau(lambda p, q: ZT + .42 + .02, True), -62, 4, loin=1.1)
def TIRR(s, aD=("m", -.20, .92, .02, (-.4, -.2, -1), (1, 0, 0), (0, -.4, -1)), t=26, sens=1): r = MAR(s, aD=aD, t=t, pas=.24); r["b"] = (0, .86, -.02); return r
ex("Sled Drag", [TIRR(1), TIRR(0), TIRR(-1)], M_traineau(lambda p, q: -1.42), -58, 5, loin=1.35)
RECU = lambda s: dict(S((0, .70, -.30), -14, ("p", -.12, CH, .16 if s > 0 else -.10, (-.1, .1, 1)), ("p", .12, CH, -.10 if s > 0 else .16, (.1, .1, 1)), aD=("m", -.16, .98, .46, (-.4, -.6, -.6), (1, 0, 0), (0, -.15, 1)))); ex("Sled Pull", [RECU(1), RECU(-1)], M_traineau(lambda p, q: 1.62), -58, 5, loin=1.35)
RWS = lambda q: S((0, .66, -.30), 22 - 22 * q, f_(.17, .10, g=(-.3, .1, 1)), aD=("m", -.18, .84 + .10 * q, .46 - .46 * q, (-.5, -.2, -1), (1, 0, 0), (0, -.2, 1))); ex("Sled Row", [RWS(0), RWS(1)], M_traineau(lambda p, q: 1.72 - .30 * q), -58, 5, loin=1.35)
RP = lambda a, b: S((0, .66, -.30), 8, f_(.17, .10, g=(-.3, .1, 1)), aD=("m", -.10, *a, (-.6, -.6, -.6), (1, 0, 0), (0, .1, 1)), aG=("m", .10, *b, (.6, -.6, -.6), (-1, 0, 0), (0, .1, 1))); ex("Sled Rope Pull", [RP((1.04, .42), (.94, .04)), RP((.94, .04), (1.04, .42))], M_traineau(lambda p, q: 1.62), -58, 5, loin=1.35)
def M_pneu():
    def x(f, d, m, p, q, E):
        a = 88 * min(1, max(0, q)); o = V(0, .13, 1.05); u = V(0, sn(a), -cs(a)); n = V(0, cs(a), sn(a)); c = o + u * .52 + n * .0; f.disque(c, n, .52, .22, (58, 55, 58), trou=False); f.disque(c + n * .115 * (1 if n @ _vers_oeil(f) > 0 else -1), n, .27, .008, (112, 106, 104), trou=False)
    return x
def PNE(q):
    a = 88 * q; o = V(0, .13, 1.05); w = o + V(0, sn(a), -cs(a)) * 1.04; z = w[2]; y = max(w[1], .14)
    return [S((0, .42, z - .40), 52, f_(.20, z - .30, g=(-.6, .2, 1)), aD=("m", -.26, .16, z - .02, (-.5, -.1, -1), (0, 1, .2), (0, 0, 1)), tt=-24), S((0, .80, z - .42), 24, ("p", -.14, CH, z - .52, (-.1, 0, 1)), ("p", .14, CH, z - .20, (.1, .1, 1)), aD=("m", -.26, y - .05, z - .10, (-.6, -.7, -.4), (0, .8, .6), (0, .6, .8))), S((0, .88, z - .42), 16, ("p", -.13, CH, z - .58, (-.1, 0, 1)), ("p", .13, CH, z - .28, (.1, .1, 1)), aD=("m", -.24, 1.20, z - .02, (-.6, -.7, -.4), (0, .1, 1), (0, 1, .1)))][0 if q < .2 else 1 if q < .8 else 2]
ex("Tire Flip", [PNE(0), PNE(.5), PNE(1)], M_pneu(), -60, 6)
def M_rocher(r=.20, plot=None): return lambda f, d, m, p, q, E: (plot and f.boite(V(0, plot / 2, .62), GA, HAUT, AVANT, (.26, plot / 2, .24), f.t["cadre2"]), m.disque((p.prise[D][0] + p.prise[G][0]) / 2 + p.dev * .02 + V(0, .04, 0), _vers_oeil(m), r, .004, (142, 136, 132), trou=False))
PIE = lambda y, z, x=.19: dict(aD=("m", -x, y, z, (-.8, .2, -.5), (1, .3, 0), (0, -.4, 1)), aG=("m", x, y, z, (.8, .2, -.5), (-1, .3, 0), (0, -.4, 1))); PS = [S((0, .56, -.34), 72, f_(.24, 0, g=(-.4, 0, 1)), tt=-10, **PIE(.20, .10)), S((0, .48, -.30), 34, f_(.24, 0, g=(-.5, 0, 1)), **PIE(.58, .14)), S((0, H0 - .03, -.03), -6, f_(.20), **PIE(1.16, .22))]
ex("Atlas Stones|Atlas Stone Trainer", PS, M_rocher(), -52, 5); ex("Atlas Stone Load", PS[:2] + [S((0, H0 - .02, .06), 6, f_(.18, .04), **PIE(1.24, .52))], M_rocher(.20, 1.0), -58, 5)
def M_fut(plot=1.0): return lambda f, d, m, p, q, E: (f.boite(V(0, plot / 2, .66), GA, HAUT, AVANT, (.28, plot / 2, .24), f.t["cadre2"]), (lambda c: (m.tube(c - GA * .25, c + GA * .25, .165, (176, 178, 178)), [m.disque(c + GA * s * .15, GA, .172, .022, (120, 122, 124), trou=False) for s in (-1, 1)]))((p.prise[D][0] + p.prise[G][0]) / 2 + p.dev * .03 + V(0, .03, 0)))
ex("Keg Load", PS[:2] + [S((0, H0 - .02, .08), 6, f_(.18, .04), **PIE(1.22, .56, .22))], M_fut(), -58, 5)
def M_corde_lisse(): return lambda f, d, m, p, q, E: (f.tube(V(0, .02, .20), V(0, 3.1, .20), .022, (150, 120, 84), reflet=False), f.disque(V(0, .03, .20), HAUT, .05, .05, (118, 92, 66), trou=False))
RC = lambda y, h, g, e, k: S((0, y, -.06), -6, (e, 2, k, 40), aD=("m", -.02, h, .17, (-.9, -.4, -.3), (1, .1, 0), (0, .5, 1)), aG=("m", .02, g, .17, (.9, -.4, -.3), (-1, .1, 0), (0, .5, 1))); ex("Rope Climb", [RC(.92, 1.92, 1.74, 74, 92), RC(1.14, 1.92, 1.74, 6, 14), RC(1.16, 1.92, 2.16, 24, 40)], M_corde_lisse(), -46, 3)
# ================================================================ gymnastique : barre, anneaux, appuis renversés
BY = 2.174; FIX = M_support("fixe")
def LEV(t, y, zn, jD=(0, 1, 2, 60), m=.24, prise=(0, 0, 1), coude=(-.4, .2, -1), jG=None, **k): return S((0, y - TR * cs(t), zn - TR * sn(t)), t, jD, jG, aD=("m", -m, BY, -.01, coude, prise), **k)
ex("Front Lever", [LEV(-90, 1.70, -.24)], FIX, -66, 3); ex("Tuck Front Lever", [LEV(-90, 1.70, -.24, (108, 2, 122, 30))], FIX, -66, 3); ex("Front Lever Pull-Up", [LEV(-90, 1.70, -.24), LEV(-88, 2.02, -.22, coude=(-.7, -.6, -.6))], FIX, -66, 3)
ex("Back Lever", [LEV(90, 1.71, .24, prise=(0, 0, 1), coude=(-.6, -.4, .2))], FIX, -66, 3)
def MUP(rings=False, poids_=False):
    h = 2.174; ap = ("m", -.25, 2.330, -.017); do, pa = (0, -.84, .55), (0, -.55, -.84)      # sous la barre : le poing au-dessus du poignet ; en appui dessus : l'inverse
    return [S((0, NY - TR, .02), 0, (4, 2, 6, 50), aD=("m", -.25, h, -.01, (-.9, -.2, -.35), (0, 0, 1), (0, 1, 0))), S((0, 2.06 - TR * cs(-16), -.24 - TR * sn(-16)), -16, (16, 2, 12, 50), aD=("m", -.25, h, -.01, (-.6, -.7, -.6), (0, 0, 1), (0, 1, 0))),
            S((0, 2.56 - TR * cs(38), .06 - TR * sn(38)), 38, (34, 2, 18, 50), aD=(*ap, (-.3, .55, -1), pa, do)), S((0, 2.330 + BR * .985 - TR * cs(13), -.02 - TR * sn(13)), 13, (16, 2, 8, 50), aD=(*ap, (-.4, 0, -1), pa, do))]
ex("Muscle Ups|Muscle-up", MUP(), FIX, -56, 2, temps=[0, .42, .66, 1], images=41); ex("Weighted Muscle-Up", MUP(), tout(FIX, lambda f, d, m, p, q, E: (lambda h: (m.tube(h + V(-.13, .03, .04), h + V(.13, .03, .04), .022, NOIR), m.cable([h + V(0, .0, .12), h + V(0, -.36, .14)]), m.disque(h + V(0, -.46, .14), _vers_oeil(m), .13, .04, m.t["poids"])))((p.J[8] + p.J[11]) / 2)), -56, 2, temps=[0, .42, .66, 1], images=41)
ex("Band Assisted Muscle-Up", MUP(), tout(FIX, lambda f, d, m, p, q, E: [f.tube(V(s * .05, 2.25, 0), (p.J[10] + p.J[13]) / 2 + V(s * .04, -.07, .02), .0075, ROUGE, reflet=False) for s in (-1, 1)]), -56, 2, temps=[0, .42, .66, 1], images=41)
def M_anneaux(y=3.05, x=.25): return M_sangles(y, 0., x, True)
ex("Ring Muscle Up", MUP(), M_anneaux(), -56, 2, temps=[0, .42, .66, 1], images=41); ex("Ring Support Hold", [MUP()[3]], M_anneaux(), -40, 2)
AW = lambda x, y: dict(S((x, y - TR, -.14), -10, (20, 2, 60, 40), aD=("m", -.34, BY, -.01, (-.5, -.8, -.4), (0, 0, 1)), cou=.3)); ex("Pull Around", [S((0, NY - TR, .02), 0, (14, 2, 40, 40), aD=("m", -.34, BY, -.01, (-.9, -.2, -.35), (0, 0, 1))), AW(-.20, 2.02), AW(.20, 2.02)], FIX, -20, 3)
def DRAP():
    """Le drapeau : le corps à l'horizontale, tenu à un poteau vertical."""
    k = S((0, 1.30, 0), 0, (0, 1, 1, 60), aD=("m", -.40, 1.30 + TR + .36, 0, (-.5, .2, -1), (0, 0, 1), (.1, .3, .95)), aG=("m", .40, 1.30 + TR + .36, 0, (.5, .2, -1), (0, 0, 1), (-.1, .3, .95)), tt=0); return tourne_g(g_tenue(k), AVANT, 90, [0, 1.30, 0])
ex("Flag|Human Flag", DRAP(), lambda f, d, m, p, q, E: f.tube(V(-(TR + .36 + .03), .0, .06), V(-(TR + .36 + .03), 2.35, .06), .030, f.t["cadre"]), 12, 3)
def PLAN(ye, lean, jD, yh=.045, bh=None, ouvre=.21, z0=0., coude=(-.4, .2, -1), t=90, doigts=(0, 0, 1), paume=(0, -1, 0)): return S((0, (bh or ye), z0 - TR), t, jD, aD=("m", -ouvre, yh, z0 - lean, coude, paume, doigts), tt=-26)
YP = lambda lean, yh=.045: yh + math.sqrt((BR * .985) ** 2 - lean ** 2)
SOLG = M_support("tapis", z0=-1.55, z1=.30, l=.40); ex("Full Planche|Planche", [PLAN(YP(.30), .30, (0, 1, 1, 60))], SOLG, -66, 7, mains="ouvertes"); ex("Straddle Planche", [PLAN(YP(.24), .24, (0, 40, 1, 60))], SOLG, -50, 14, mains="ouvertes")
ex("Lean Planche", [PL(h=NH), PL(.535, z=.21, h=NH)], SOLP, *PV, mains="ouvertes")
ex("Frog Planche|Crow Pose", [S((0, .56, -.40), 104, (122, 24, 128, 40), aD=("m", -.22, .045, -.02, (-.5, .6, -1), (0, -1, 0), (.1, 0, 1)), tt=-34)], SOLG, -58, 7, mains="ouvertes")
ex("Ring Tuck Planche", [S((0, 1.38, -TR), 88, (112, 3, 124, 40), aD=("m", -.23, 1.38 - .47, -.24, (-.5, .3, -1), (1, 0, 0)), tt=-24)], M_anneaux(2.45, .23), -60, 4)
ex("Elbow Lever", [S((0, .355, -.30), 88, (0, 2, 1, 60), aD=("m", -.13, .045, -.02, (-.15, .1, -1), (0, -1, 0), (-1, 0, .1)), tt=-24)], SOLG, -62, 8, mains="ouvertes")
def ATR(e=1., h=0., jD=(0, 1, 1, 62), jG=None, penche=0, mur=False, tete=False, x=.21):
    """L'équilibre : la tête en bas ; e = 1 : bras tendus ; h : descendu vers le sol."""
    y = .045 + BR * .985 * e if not tete else .235; t = 180 + penche; return S((0, y - TR * cs(t), 0 - TR * sn(t)), t, jD, jG, aD=("m", -x, .045, .02 + (.13 if e < .8 else 0) * 0, (-.6, .2, 1) if e < .9 else (-.7, 0, .5), (0, -1, 0), (.1, 0, -1)), tt=0)
MUR = lambda z: M_support("mur", z=z); SOLH = M_support("tapis", z0=-.55, z1=.45, l=.40)
ex("Handstand Hold", [ATR(), ATR(penche=1)], tout(SOLH, MUR(-.20)), 128, 5, vue="dos", mains="ouvertes"); ex("Freestanding Handstand", [ATR(penche=-1), ATR(penche=2)], SOLH, 34, 9, mains="ouvertes")
ex("Handstand Push-Up", [ATR(), ATR(.56)], tout(SOLH, MUR(-.20)), 128, 5, vue="dos", mains="ouvertes"); ex("Kipping Handstand Push-Up", [ATR(.52, jD=(64, 4, 96, 40)), ATR(.80, jD=(10, 2, 14, 60)), ATR()], tout(SOLH, MUR(-.20)), 124, 5, vue="dos", mains="ouvertes")
AH = lambda s: dict(ATR(jD=(10 * s, 3, 4, 60), jG=(-12 * s, 3, 8, 60)), aD=("m", -.20, .045 + (.10 if s > 0 else 0), .06 if s > 0 else -.04, (-.7, 0, .5), (0, -1, 0), (.1, 0, -1)), aG=("m", .20, .045 + (0 if s > 0 else .10), -.04 if s > 0 else .06, (.7, 0, .5), (0, -1, 0), (-.1, 0, -1))); ex("Handstand Walk", [AH(1), AH(-1)], SOLH, 30, 9, mains="ouvertes")
ex("Supported Headstand", [ATR(tete=True, x=.22), ATR(tete=True, x=.22, penche=1)], SOLH, 32, 7, mains="ouvertes")
ex("Wall Walk", [PL(jD=("p", -.09, .125, 0, (0, -1, .2), (0, -.4, -.9)), h=None), S((0, .95, .66), 142, ("p", -.09, 1.02, -.16, (0, -.2, 1), (0, -.3, -1)), aD=au_sol(1.06), tt=-10), S((0, .575 + TR * .985, .36), 172, ("p", -.09, 1.86, -.04, (0, 0, 1), (0, .5, -1)), aD=au_sol(.44), tt=-10)], tout(M_support("tapis", z0=-.10, z1=1.62, l=.36), MUR(-.22)), -58, 6, mains="ouvertes")
ex("Dolphin Pose", [S((0, .72, .40), 136, ("p", -.09, .10, 0, (0, 0, 1), (0, -.55, .83)), aD=("m", -.17, .045, 1.02, (0, -.4, -1), (0, -1, 0), (0, 0, 1)), tt=-4), S((0, .80, .40), 142, ("p", -.09, .10, 0, (0, 0, 1), (0, -.55, .83)), aD=("m", -.17, .045, 1.02, (0, -.4, -1), (0, -1, 0), (0, 0, 1)), tt=-4)], SOLP, -64, 9, mains="ouvertes")
ex("Body Tricep Press|Body-Up", [PL(.33, aD=("m", -.17, .045, NZ(.33) + .24, (-.2, -1, -.2), (0, -1, 0), (.05, 0, 1))), PL(.575, aD=("m", -.17, .045, NZ(.33) + .24, (-.2, -1, -.2), (0, -1, 0), (.05, 0, 1)))], SOLP, *PV, mains="ouvertes")
ex("Thoracic Bridge", [CR(.16, -56), S((.02, .52, .02), -84, ("p", -.16, CH, .40, (-.2, 1, .2)), aD=("m", -.23, .045, -.46, (-.5, .1, -1), (0, -1, 0), (-.5, 0, -.8)), aG=("b", .44, .20, -.10, (0, -.2, 1), (0, 0, -1)), vr=-34, tl=8)], M_support("tapis", z0=-.95, z1=.80, l=.36), -56, 9, mains="ouvertes")
# ================================================================ cou, mains, épaules
def g_tete(g, penche=(0, 0), tourne=(0, 0)):
    """La tête s'incline vers l'épaule droite (penche > 0) ou se tourne (tourne > 0 : à gauche)."""
    g = g if callable(g) else g_poses(*g) if len(g) > 1 else g_tenue(g[0], 0)
    def h(c, q):
        p = g(c, q); o = p.J[1] + p.dos * .045
        for axe, a in ((p.regard, mel(*penche, q)), (p.dos, mel(*tourne, q))):
            k = unit(axe); a = rad(a); K = np.array([[0, -k[2], k[1]], [k[2], 0, -k[0]], [-k[1], k[0], 0]]); R_ = np.eye(3) + math.sin(a) * K + (1 - math.cos(a)) * K @ K
            for i in (0, 14, 15, 16, 17): p.J[i] = R_ @ (p.J[i] - o) + o
            p.tete = R_ @ (p.tete - o) + o; p.regard = R_ @ p.regard
        return p
    return h
DEBT = lambda aD=(3, 6, 8), aG=None, **k: DE(1, .13, aD=aD, aG=aG, **k); BU_ = dict(buste=True)
ex("Neck Side Stretch", g_tete([DEBT(aD=("b", .27, .01, -.085, (.75, .1, .9), (-.6, 0, -.6), (-.2, .1, -1)), aG=(3, 8, 6))], (4, 30)), None, 10, 3)
MF = ("b", .185, .150, .035, (-.55, .7, .7), (0, -1, 0), (.95, -.1, -.3)); ex("Isometric Neck Exercise - Front And Back", [DEBT(aD=MF, tt=-3), DEBT(aD=MF, tt=8)], None, -46, 3)
MT = ("b", .155, .045, .125, (-.35, .35, 1), (0, -.1, -1), (.95, .1, -.2)); ex("Isometric Neck Exercise - Sides|Isometric Neck Lateral Flexion", g_tete([DEBT(aD=MT, aG=(3, 8, 6))], (-3, 7)), None, 12, 3); ex("Chin Tuck Hold", [DEBT(tt=-6), DEBT(tt=11)], None, -58, 3)
CN = lambda tt: Z(0, pied(.40, .17), aD=CROIX, y=.565, z=-.12, tt=tt); ex("Neck Curl", [CN(-34), CN(34)], M_banc_plat(.46, -.62, .16), -66, 5)
NV = lambda tt, aD=(176, 14, 60, 40, 0): S((0, .565, -.30), 90, (0, 4, 4, 60), aD=aD, tt=tt); PN = lambda b, h: ("m", -.14, h, b, (-1, .2, .3), (.6, -.8, 0), (0, .2, -1))
ex("Weighted Lying Neck Extension", [NV(38, ("b", .235, -.075, .10, (.1, -.35, 1), (0, 1, 0), (.3, 0, -1))), NV(-20, ("b", .175, -.165, .10, (.1, -.35, 1), (0, 1, 0), (.3, 0, -1)))], tout(M_banc_plat(.46, -1.05, .10), lambda f, d, m, p, q, E: (lambda c, u: m.disque(c, u, .125, .035, m.t["poids"]))((p.prise[D][0] + p.prise[G][0]) / 2, unit(p.J[0] - (p.J[16] + p.J[17]) / 2))), -66, 6)
HHN = lambda tt: DE(52, .17, z=-.14, plie=.03, aD=("m", -.17, .60, .02, (-.6, .1, -.8), (0, -.5, -1), (.1, -.9, .4)), tt=tt)
def M_harnais():
    def x(f, d, m, p, q, E): b = (p.J[16] + p.J[17]) / 2; u = unit(p.J[14] + p.J[15] - 2 * b); h = unit(np.cross(u, GA)); h = h if h @ p.dos > 0 else -h; [m.tube(a, b_, .011, NOIR, reflet=False) for a, b_ in ((b + h * .055 - GA * .085, b + h * .055 + u * .10), (b + h * .055 + GA * .085, b + h * .055 + u * .10), (b + h * .055 - GA * .085, b - h * .04 - GA * .09), (b + h * .055 + GA * .085, b - h * .04 + GA * .09))]; k = b + V(0, -.40, 0) + u * .06; m.cable([b - h * .04 - GA * .09, k]); m.cable([b - h * .04 + GA * .09, k]); m.disque(k + V(0, -.12, 0), _vers_oeil(m), .125, .036, m.t["poids"])
    return x
ex("Head Harness Neck Extension", [HHN(42), HHN(-14)], M_harnais(), -58, 4)
ex("Kneeling Wrist Stretch", [S((0, .496, .06), 80, (74, 3, 82, 62), aD=("m", -.20, .045, .52, (-.3, .2, -1), (0, -1, 0), (-.1, 0, -1)), tt=-10), S((0, .455, -.16), 80, (100, 3, 110, 62), aD=("m", -.20, .045, .40, (-.3, .2, -1), (0, -1, 0), (-.1, 0, -1)), tt=-10)], M_support("tapis", z0=-.72, z1=.85, l=.34), -58, 10, mains="ouvertes")
def M_pince(): return lambda f, d, m, p, q, E: (f.tube(V(0, .05, .62), V(0, 1.30, .62), .036, f.t["cadre"]), f.boite(V(0, .04, .50), GA, HAUT, AVANT, (.30, .035, .30), f.t["cadre2"]), [(f.disque(V(s * .32, .92, .62), GA, .15, .05, f.t["poids"])) for s in (-1, 1)], (lambda y, z: (m.tube(V(-.26, y, z), V(.26, y, z), .0165, m.t["poids"]), m.tube(V(-.26, y - mel(.085, .040, q), z), V(.26, y - mel(.085, .040, q), z), .0165, m.t["acier"]), [f.tube(V(s * .27, y - .03, z), V(s * .27, .95, .62), .020, f.t["cadre"]) for s in (-1, 1)]))((p.prise[D][0] + p.prise[G][0])[1] / 2, (p.prise[D][0] + p.prise[G][0])[2] / 2))
ex("Machine Hand Grip", [DE(3, .16, aD=("m", -.16, 1.04, .30, (-.5, -.6, -.7), (0, -1, 0), (0, 0, 1)))], M_pince(), -48, 6)
def M_disques_cotes(r=.17): return lambda f, d, m, p, q, E: [((m if i == E["pres"] else f).disque(p.prise[i][0] + V(0, -r * .86, 0), GA, r, .045, f.t["poids"])) for i in (D, G)]
ex("Plate Pinch", [DE(2, .15, aD=(3, 9, 5, 0, 0)), DE(2, .15, aD=(3, 12, 8, 0, 0))], M_disques_cotes(), -40, 4)
def PWT(a): return DE(3, .15, aD=("m", -.135 * cs(a), 1.14 - .135 * sn(a), .36, (-.7, -.7, -.3), (1, 0, 0), (0, .2, 1)), aG=("m", .135 * cs(a), 1.14 + .135 * sn(a), .36, (.7, -.7, -.3), (-1, 0, 0), (0, .2, 1)))
ex("Plate Wrist Twist", [PWT(-52), PWT(52)], lambda f, d, m, p, q, E: (lambda c, u: (m.disque(c, AVANT, .145, .032, m.t["poids"])))((p.prise[D][0] + p.prise[G][0]) / 2, 0), 20, 5)
CI = lambda a, r=.17: DE(1, .13, aD=("b", r * cs(a) * 1.0, r * sn(a), .505, (0, -1, .2), (-1, 0, 0), None)); ex("Arm Circles|Arm Circle", [CI(a) for a in (0, 90, 180, 270, 360)], None, 20, 5, mains="ouvertes")
def M_bande_mains(): return lambda f, d, m, p, q, E: (lambda a, b, T: T.tube(a, b, .0085, ROUGE, reflet=False))(p.prise[D][0], p.prise[G][0], m if (p.prise[D][0] - p.J[1]) @ p.dev > 0 else f)
ex("Banded Shoulder Stretch", [DE(1, .13, aD=("b", -.36, .30, .19, (-.3, -.3, 1), (0, -1, 0), (-.4, .6, .2))), DE(1, .13, aD=("b", .45, .02, .24, (-.2, -.2, 1), (0, 1, 0), (1, 0, .3))), DE(1, .13, aD=("b", -.28, -.36, .22, (-.2, -.2, 1), (0, 1, 0), (-.6, -.5, .2)))], M_bande_mains(), -36, 5)
ex("Cross-Body Shoulder Stretch", [DE(1, .13, aD=("b", -.07, .34, -.26, (-.3, .6, .6), (0, -1, 0), (0, .2, -1)), aG=("b", .02, .30, .10, (-1, .3, .4), (0, -1, 0), (.8, 0, -.4))), DE(1, .13, aD=("b", -.05, .22, -.36, (-.3, .6, .5), (0, -1, 0), (0, .1, -1)), aG=("b", .02, .20, .02, (-1, .3, .4), (0, -1, 0), (.8, 0, -.4)))], None, 14, 4, mains="ouvertes")
ex("Dumbbell Hammer Curl to Press", [DE(2, .13, aD=(4, 5, 6, 0, 0)), DE(2, .13, aD=("b", -.02, .20, .20, (-1, -.1, .25), (0, 0, -1), (1, .1, 0))), DE(2, .13, aD=("b", BR * .985, .0, .19, (0, -.3, 1), (0, 0, -1), (1, 0, 0)))], HL, -36, 4)
HAL = lambda h, dv, x, xe, e=(-.4, .5, 1): dict(aD=("b", h, dv, -x + .055, e, (0, 0, -1), (-1, 0, 0)), aG=("b", h, dv, x + .055, e, (0, 0, -1), (-1, 0, 0)))
HK_ = [HAL(.10, .25, 0, 0), HAL(.24, .06, -.20, 0), HAL(.16, -.20, 0, 0, (.6, .3, 1)), HAL(.24, .06, .20, 0), HAL(.10, .25, 0, 0)]; ex("Kettlebell Halo|Kettlebell Around the Head Rotation", [DE(1, .15, **k) for k in HK_], lambda f, d, m, p, q, E: (lambda c, T: kettle((c, GA, HAUT, AVANT), T, T, .085, HAUT))((p.prise[D][0] + p.prise[G][0]) / 2, m if ((p.prise[D][0] + p.prise[G][0]) / 2 - p.J[1]) @ p.dev > -.02 else f), 24, 5)
ex("Kettlebell Turkish Get Ups", turc(), tout(M_support("tapis", z0=-1.0, z1=1.05, l=.40), M_kettles(seul=D)), -38, 9, images=49)
YF = tourne_g(g_poses(S((0, H0, 0), 0, (0, 2, 1, 10), aD=(86, 2, 4, 0, -90)), S((0, H0, 0), 0, (0, 2, 1, 10), aD=(150, 24, 4, 0, -90))), GA, lambda q: mel(-34, -22, q), [0, CH, 0]); ex("TRX Y-Fly", YF, M_sangles(2.45, .95, .12), -58, 4)
WA = lambda e, f: DE(0, .15, z=.0, aD=(e, 90 if e < 100 else 0, f)); ex("Wall Angel|Wall Angels", [DE(0, .15, aD=("b", .25, -.02, .42, (-.6, -.05, 1), (0, 1, 0), (1, 0, 0))), DE(0, .15, aD=("b", .49, -.02, .27, (-.1, -.05, 1), (0, 1, 0), (1, 0, -.1)))], MUR(-.17), 34, 4, mains="ouvertes")
# ---------------------------------------------------------------- couché sur le côté : épaule
def COTE_(aG, incl=0, y=.20, z=0., jG=(16, 0, 26, 40), aD=(128, 0, 40, 0, 0), **k):
    """Couché sur le côté droit ; c'est le bras gauche, au-dessus, qui travaille."""
    return S((0, y, z), 90 - incl, (22, 0, 34, 40), jG, aD=aD, aG=aG, roule=90, **k)
SLC = M_support("tapis", z0=-1.05, z1=1.0, l=.36); M_HG = M_halteres(seul=G)
ex("Side Lying External Rotation", [COTE_((0, -4, 90, -62, 0)), COTE_((0, -4, 90, 58, 0))], tout(SLC, M_HG), -62, 14, vue="face"); ex("Side-Lying Lateral Raise", [COTE_((2, 0, 6, 0, 0)), COTE_((0, 78, 6, 0, 0))], tout(SLC, M_HG), -62, 12, vue="face")
ex("Sleeper Stretch", [COTE_((8, 2, 20), aD=(88, 0, 90, 0, 0)), COTE_((8, 2, 20), aD=(88, 0, 90, -58, 0))], SLC, -62, 16, vue="face", mains="ouvertes")
ex("Powell Raise", [COTE_((78, -34, 5, 0, 0), y=.565 + .09), COTE_((86, 62, 5, 0, 0), y=.565 + .09)], tout(M_banc_plat(.46, -1.0, .75, .17), M_HG), -62, 8, vue="face"); ex("Incline Powell Raise", [COTE_((74, -34, 5, 0, 0), 32, .67, -.16), COTE_((86, 62, 5, 0, 0), 32, .67, -.16)], tout(M_banc_ventre(32), M_HG), -62, 6, vue="face")
# ================================================================ étirements et yoga : au sol, à genoux, debout
TPY = M_support("tapis", z0=-1.05, z1=1.05, l=.36); TPM = M_support("tapis", z0=-.75, z1=.95, l=.36); OUV = dict(mains="ouvertes")
def MS(x, y, z, c=(-.5, .2, -1), n=(0, -1, 0), d=(.05, 0, 1)): return ("m", -x, y, z, c, n, d)
def yo(noms, K, mat=TPM, tour=-60, pl=10, equip=None, **k): ex(noms, K, mat, tour, pl, equip, **{**OUV, **k})
def entre(a, b, q): return mix(a, b, q)
GEN = lambda a, t, aD, aG=None, x=3, **k: GN(a, t, aD, aG, x, **k)
ENF = lambda a, t, z, x=.16, **k: GEN(a, t, MS(x, .045, z, (-.8, .3, -.4)), tt=6, **k); yo("Child's Pose|Child’s Pose", [ENF(-28, 88, .74), ENF(-61, 101, .62)], M_support("tapis", z0=-.95, z1=.85, l=.36), -60, 11)
yo("Kneeling Lat Stretch|Puppy Pose", [ENF(0, 96, .92), ENF(-4, 118, .86)], M_support("tapis", z0=-.62, z1=1.10, l=.36), -60, 10)
BCP = lambda t, a: GEN(a, t, MS(.15, .515, .60, (-.6, -.9, .2), (0, -1, 0)), tt=8); yo("Bench Child's Pose|Bench Lat Stretch", [BCP(66, -2), BCP(94, -18)], (lambda f, d, m, p, q, E: (f.coussin(V(0, .425, .72), GA, AVANT, HAUT, (.52, .145, .036)), [(f.tube(V(s * .40, .40, .72), V(s * .40, .04, .72), .026, f.t["cadre"]), f.tube(V(s * .40, .03, .56), V(s * .40, .03, .88), .026, f.t["cadre2"])) for s in (-1, 1)])), -58, 8)
yo("Banded Lat Stretch", [S((0, .92, -.02), 40, f_(.13), aD=("m", -.09, 1.62, .55, (-.5, -.3, -.6), (.3, 0, 1), (0, .6, .8))), S((0, .84, -.34), 66, f_(.13), aD=("m", -.09, 1.42, .52, (-.5, -.3, -.6), (.3, 0, 1), (0, .4, .9)))], M_bande((0, 1.95, 1.30)), -60, 4, mains="poing")
yo("Standing Side Lat Stretch", [DE(0, .12, aD=("b", .50, .02, -.02, (0, .2, 1)), aG=("b", .46, .03, .02, (0, .2, 1))), DE(0, .12, x=-.05, aD=("b", .50, .02, -.02, (0, .2, 1)), aG=("b", .46, .03, .02, (0, .2, 1)), tl=30)], None, 10, 3)
CATV = lambda t, tt, y: S((0, .496, 0), t, (t, 3, 88, 82), aD=MS(.19, .045, .50), tt=tt); yo("Cat Cow|Cat Stretch", [CATV(74, 40, 0), CATV(88, -34, 0)], M_support("tapis", z0=-.68, z1=.95, l=.34), -60, 10)
yo("Corpse Pose", [Z(0, (2, 9, 2, 40), aD=(-3, 24, 5, 0, 90), tt=0), Z(0, (2, 10, 2, 44), aD=(-3, 26, 5, 0, 90), tt=1)], TPY, -52, 20)
yo("Mountain Pose", [DE(0, .07, aD=(1, 9, 3, 0, 90)), DE(-1, .07, aD=(0, 11, 2, 0, 90), tt=-4)], None, -18, 4)
def QPR(vr, aD, t=80, **k): return S((0, .496, 0), t, (t, 4, 88, 82), aD=aD, aG=("m", .19, .045, .50, (.45, .15, -1), (0, -1, 0), (-.08, 0, 1)), vr=vr, tt=-12, **k)
yo("Kneeling Back Rotation Stretch", [QPR(26, TETE), QPR(-46, TETE)], M_support("tapis", z0=-.68, z1=.95, l=.34), 44, 10); yo("Thread the Needle|Thread the Needle Flow", [QPR(-44, ("b", -.02, .02, .52, (0, -.2, .3), (0, 1, 0))), QPR(34, ("m", .46, .06, .34, (-.6, .2, .4), (0, 1, 0), (1, 0, 0)), 96)], M_support("tapis", z0=-.68, z1=.95, l=.40), 40, 11)
# ---------------------------------------------------------------- à plat ventre : le haut du dos
VE = lambda aD, t=84, tt=-8: S((0, .115, 0), t, (t - 92, 4, 3, 45), aD=aD, tt=tt); AVT = lambda h, dv, x, n=(0, 1, 0): ("b", h, dv, x, (-.1, -.4, 1), n)
yo("Prone Lat Pulldown", [VE((176, 14, 6, 0, 90)), VE(("b", .03, -.05, .33, (-1, -.3, .7), (0, 1, 0), (1, 0, 0)))], TPY, -58, 12); yo("Prone T Raise", [VE((2, 88, 4, 0, 0), 87), VE((-22, 86, 4, 0, 0), 80)], TPY, -50, 14)
yo("Prone W Raise", [VE(("b", .16, .01, .38, (-1, 0, .6), (.1, 0, -1), (1, 0, 0)), 87), VE(("b", .16, -.07, .37, (-1, -.40, .6), (.1, 0, -1), (1, -.1, 0)), 80)], TPY, -50, 14); yo("Reverse Snow Angel", [VE(("b", .53 * cs(a), -.03, c_.epaule + .53 * sn(a), (-.1 * cs(a), .3, 1), (0, 1, 0), (cs(a), 0, sn(a)))) for a in (12, 52, 90, 128, 164)], TPY, -44, 18)
yo("Prone Shoulder CARs|Prone Swimmer", [VE(("b", .53, -.02, .08, (0, .3, 1), (0, 1, 0), (1, 0, 0))), VE(("b", .10, -.07, .62, (-.2, -.3, 1), (0, 1, 0), (.2, 0, 1))), VE(("b", -.26, -.10, .34, (-.2, -.5, 1), (0, 1, 0), (-.7, 0, .3))), VE(("b", -.36, -.12, .06, (-.3, -.5, 1), (0, -1, 0), (-.4, 0, -1)))], TPY, -46, 16); SUM = lambda s: S((0, .125, 0), 76, (-29 if s > 0 else -15, 4, 3, 45), (-15 if s > 0 else -29, 4, 3, 45), aD=(160 if s > 0 else 178, 8, 4, 0, -90), aG=(178 if s > 0 else 160, 8, 4, 0, -90), tt=-10); yo("Superman Swimmers", [SUM(1), SUM(-1)], TPY, -58, 11)
def M_eau(): return lambda f, d, m, p, q, E: [m.tube(V(-.50 + .5 * j, .02, z), V(-.50 + .5 * j, .02, z + .12), .010, (150, 178, 190), reflet=False) for j in range(3) for z in np.arange(-1.1 + .1 * j, 1.1, .34)]
CR_ = lambda s: S((0, .24, 0), 88, (-7 if s > 0 else 7, 3, 6, 62), (7 if s > 0 else -7, 3, 6, 62), aD=(172, 6, 5, 0, -90) if s > 0 else (4, 8, 12, 0, -90), aG=(4, 8, 12, 0, -90) if s > 0 else (172, 6, 5, 0, -90), vr=20 * s, tt=-4); yo("Front Crawl Swimming", [CR_(1), dict(CR_(1), aD=(92, 6, 18, 0, -90), aG=("b", .10, -.34, .20, (-.2, -1, .8), (0, 1, 0)), vr=0, jD=(0, 3, 6, 62), jG=(0, 3, 6, 62)), CR_(-1)], M_eau(), -58, 12)
# ---------------------------------------------------------------- chien tête en bas, salutations
DOGG = lambda **k: S((0, .77, .558), 133.7, ("p", -.09, .10, 0, (0, .1, 1), (0, -.55, .83)), aD=au_sol(1.32), tt=-4, **k); UPD = S((0, .13, 1.06), 24, (24 - 90, 3, 2, 45), aD=au_sol(1.32), tt=-10); PLK = PL(jD=("p", -.09, .125, 0, (0, -1, .2), ORT), h=NH)
yo("Downward Dog", [dict(CHB(("p", -.09, .10, 0, (0, 0, 1), (0, -.55, .83))), b=(0, .80, .42), t=136), CHB(("p", -.09, .10, 0, (0, 0, 1), (0, -.55, .83)))], SOLP, -64, 9); yo("Downward Dog Pedal", [CHB(("p", -.09, .125, .06, (0, .2, 1), (0, -.8, .6))), dict(CHB(("p", -.09, .09, 0, (0, 0, 1), (0, -.45, .9))), jG=("p", .09, .125, .06, (0, .2, 1), (0, -.8, .6)))], SOLP, -60, 9)
yo("Three-Legged Downward Dog", [CHB(("p", -.09, .10, 0, (0, 0, 1), (0, -.55, .83))), CHB((-2, 3, 3, 50))], SOLP, -66, 8); yo("Downward Dog to Plank", [DOGG(), PLK], SOLP, -62, 9); yo("Downward Dog to Upward Dog", [DOGG(), UPD], SOLP, -62, 9)
yo("Sun Salutation A", [S((0, H0, 1.05), 0, f_(.09, 1.05), aD=("b", .50, .03, .02, (0, .2, 1))), S((0, .90, .98), 152, f_(.09, 1.05), aD=MS(.17, .10, 1.24)), PLK, UPD, DOGG()], SOLP, -62, 7, images=49); yo("Standing Downward Dog", [S((0, .93, -.10), 40, f_(.13), aD=MS(.20, 1.14, .62, (-.6, -.5, 0), (0, 0, 1), (0, 1, .2))), S((0, .90, -.30), 84, f_(.13), aD=MS(.20, 1.06, .72, (-.6, -.5, 0), (0, 0, 1), (0, 1, .2)))], MUR(.80), -60, 5)
PLI = lambda t, aD, z=-.08, y=.93, e=.08, **k: S((0, y, z), t, f_(e), aD=aD, **k); yo("Standing Forward Bend|Standing Forward Fold", [PLI(84, MS(.17, .46, .30)), PLI(158, MS(.17, .10, .17))], None, -62, 5); yo("Standing Forward Fold to Half Lift", [PLI(158, MS(.17, .10, .17)), PLI(92, MS(.15, .50, .14), -.14)], None, -62, 5)
yo("Wide-Legged Forward Fold", [S((0, .80, -.04), 60, f_(.46, g=(-.2, 0, 1)), aD=(20, 8, 8)), S((0, .80, -.10), 156, f_(.46, g=(-.2, 0, 1)), aD=MS(.18, .05, .10))], None, -28, 7); yo("Pyramid Pose", [S((0, .85, -.02), 64, f_(.08, .34), ("p", .10, CH, -.40, (.1, .1, 1)), aD=MS(.15, .62, .42)), S((0, .84, -.06), 128, f_(.08, .34), ("p", .10, CH, -.40, (.1, .1, 1)), aD=MS(.17, .10, .52))], None, -62, 6)
yo("Standing Split", [PLI(104, MS(.17, .28, .40), e=.07), S((-.02, .92, -.03), 142, ("p", -.05, CH, 0, (0, 0, 1)), (-26, 2, 3, 55), aD=MS(.17, .06, .32))], None, -64, 5); yo("Pilates Roll Down", [DEBT(aD=(2, 5, 4)), PLI(136, MS(.17, .16, .22))], None, -62, 5)
# ---------------------------------------------------------------- fentes au sol
AVP = lambda z=.36, x=.10: ("p", -x, CH, z, (-.05, .1, 1)); ARG = lambda z=-.68, x=.10: ("p", x, .07, z, (0, -1, .1), (0, -.35, -.94)); FB = lambda y, z, t, aD, zav=.36, zar=-.68, **k: S((0, y, z), t, AVP(zav), ARG(zar), aD=aD, **k); GEN_ = MS(.12, .60, .34, (-.8, -.2, -.6), (0, -1, 0))
yo("Kneeling Hip Flexor Stretch|Lunge Stretch|Half-Kneeling Hip Flexor Rock", [FB(.49, -.10, 6, GEN_, zar=-.52), FB(.40, .06, -2, GEN_, zar=-.62)], M_support("tapis", z0=-.95, z1=.62, l=.34), -62, 7); yo("Low Lunge", [FB(.49, -.10, 8, (6, 8, 6), zar=-.52), FB(.38, .06, -6, ("b", .50, .0, .05, (0, .2, 1)), zar=-.66)], M_support("tapis", z0=-.95, z1=.62, l=.34), -62, 6)
yo("Low Lunge to Half Split", [FB(.38, .06, 6, MS(.20, .08, .36), zar=-.62), S((0, .50, -.30), 92, ("p", -.10, .12, .46, (0, 1, .1), (0, .9, .4)), ("p", .10, .07, -.72, (0, -1, .1), (0, -.35, -.94)), aD=MS(.20, .06, .34))], M_support("tapis", z0=-.95, z1=.75, l=.36), -62, 8); yo("Downward Dog to Low Lunge", [DOGG(), S((0, .40, .84), 40, ("p", -.10, CH, 1.20, (-.2, .2, 1)), ("p", .10, .08, .12, (0, -1, .1), (0, -.35, -.94)), aD=MS(.24, .05, 1.26), tt=-14)], SOLP, -62, 9)
yo("Lizard Pose|Lizard Stretch", [S((0, .42, -.08), 62, ("p", -.30, CH, .38, (-.4, .3, 1)), ARG(-.86), aD=MS(.10, .05, .56), tt=-12), S((0, .30, -.02), 74, ("p", -.30, CH, .38, (-.5, .3, 1)), ARG(-.84), aD=MS(.12, .045, .74, (-.3, -1, .2), (0, -1, 0)), tt=-14)], M_support("tapis", z0=-1.0, z1=.92, l=.40), -56, 11)
FH = lambda y, z, t, aD, zav=.40, zar=-.62, **k: S((0, y, z), t, AVP(zav), ("p", .11, .125, zar, (0, -.2, 1), (0, -.8, .6)), aD=aD, **k); yo("Crescent Lunge", [FH(.72, -.06, 4, (30, 6, 5)), FH(.58, .02, -3, ("b", .50, .0, .08, (0, .2, 1)))], None, -58, 4); yo("Warrior I", [S((0, .72, -.06), 3, AVP(.40), ("p", .14, CH, -.58, (.2, 0, 1), (.6, -.1, .8)), aD=(30, 6, 5)), S((0, .60, .02), 0, AVP(.40), ("p", .14, CH, -.58, (.2, 0, 1), (.6, -.1, .8)), aD=("b", .50, .0, .10, (0, .2, 1)))], None, -52, 4)
PRI = ("b", -.20, .20, .012, (-1, 0, .9), (0, 0, -1), (1, .1, 0)); yo("Revolved Crescent Lunge", [FH(.70, -.04, 16, PRI), FH(.58, .02, 40, PRI, vr=-58)], None, -56, 5); yo("Revolved Chair Pose", [S((0, .74, -.22), 30, f_(.09), aD=PRI), S((0, .64, -.28), 44, f_(.09), aD=PRI, vr=-56)], None, -54, 5)
WGS = [FB(.44, -.02, 66, MS(.24, .05, .42), zar=-.84), dict(FB(.44, -.02, 60, MS(.24, .05, .42), zar=-.84), aD=("b", .02, -.10, .52, (0, -.2, .3), (0, 0, 1)), vr=-52)]; WGS[0]["jG"] = WGS[1]["jG"] = ("p", .10, .125, -.84, (0, -.6, 1), (0, -.85, .5)); yo("World’s Greatest Stretch|World's Greatest Stretch", WGS, M_support("tapis", z0=-1.0, z1=.75, l=.42), 46, 9)
# ---------------------------------------------------------------- cuisses : devant
TENU = lambda k, dehors=.06: (lambda p: ("m", p.J[10][0] - .03, p.J[10][1] + .055, p.J[10][2] - .01, (-.3, .3, -1), (0, 0, 1), (0, -.6, -.8)))(corps(c_, **{**k, "aD": (3, 6, 8)}))
def pris(k, **m): k = dict(k, **m); k["aD"] = TENU(k); return k
SQS = lambda f_, e, t=2, aG=(4, 16, 10): S((.02, H0 - .012, 0), t, (e, 1, f_, 40), ("p", .09, CH, 0, (0, 0, 1)), aD=(-30, 10, 30), aG=aG); yo("Standing Quad Stretch|Standing Quadriceps Stretch", [pris(SQS(126, 6)), pris(SQS(152, -6))], None, -58, 4)
yo("Dancer Pose", [pris(SQS(116, -4, 4, (60, 8, 6))), pris(SQS(84, -62, 34, (128, 6, 5)))], None, -62, 5)
yo("Lying Quadriceps Stretch", [pris(S((0, .115, 0), 86, (2, 3, 134, 40), (0, 4, 3, 45), aD=(-20, 8, 20), aG=(168, 20, 90, 60, 0), tt=-4)), pris(S((0, .115, 0), 86, (-4, 3, 156, 40), (0, 4, 3, 45), aD=(-20, 8, 20), aG=(168, 20, 90, 60, 0), tt=-4))], TPY, -58, 12)
def SLQ(f_, e):
    k = S((0, .20, 0), 90, (30, 0, 40, 40), (e, 0, f_, 40), aD=(128, 0, 40, 0, 0), aG=(-24, 6, 20), roule=90); return k
yo("Side Lying Quadriceps Stretch", [dict(SLQ(100, 6), aG=(-22, -4, 34, 0, 0)), dict(SLQ(132, -8), aG=(-30, -4, 30, 0, 0))], TPY, -58, 13)
def DEMI(y, z, ch, aD=GEN_, t=0, zav=.38, aG=None, o=(0, .6, -.8)): return S((0, y, z), t, AVP(zav), ("p", .10, ch[0], ch[1], (0, -1, .15), o), aD=aD, aG=aG)
hk = [DEMI(.46, -.04, (.40, -.44)), DEMI(.44, .02, (.484, -.24))]
for k in hk: k["aG"] = ("m", .12, k["jG"][2] + .04, k["jG"][3] + .03, (.4, .2, -1), (0, 0, 1), (0, -.6, -.8))
yo("Half Kneeling Quad Stretch", hk, M_support("tapis", z0=-.75, z1=.62, l=.34), -62, 7)
CS_ = [DEMI(.44, .04, (.485, -.20), t=34), DEMI(.44, .02, (.485, -.22), t=-5)]; yo("Couch Stretch", [dict(k, aG=(6, 10, 10)) for k in CS_], tout(M_support("tapis", z0=-.30, z1=.62, l=.34), MUR(-.345)), -62, 6)
BSS = lambda y, z: S((0, y, z), 4, AVP(.38), ("p", .10, .52, -.52, (0, -1, .2), (0, .1, -1)), aD=GEN_); yo("Bench Couch Stretch|Bench Bulgarian Split Stretch", [BSS(.62, -.04), BSS(.46, .02)], lambda f, d, m, p, q, E: (f.coussin(V(0, .425, -.64), GA, AVANT, HAUT, (.46, .145, .036)), [(f.tube(V(s * .36, .40, -.64), V(s * .36, .04, -.64), .026, f.t["cadre"]), f.tube(V(s * .36, .03, -.80), V(s * .36, .03, -.48), .026, f.t["cadre2"])) for s in (-1, 1)]), -62, 6)
yo("Hero Pose", [GEN(-72, 2, ("m", -.14, .33, .02, (-.6, -.3, -.6), (0, -1, 0), (.1, -.1, 1))), GEN(-76, 0, ("m", -.14, .31, .0, (-.6, -.3, -.6), (0, -1, 0), (.1, -.1, 1)), tt=-4)], M_support("tapis", z0=-.62, z1=.62, l=.36), -52, 10)
yo("Tree Pose", [S((.03, H0 - .008, 0), 0, ("p", .015, .34, .06, (-1, .1, .35), (.15, -1, 0)), ("p", .08, CH, 0, (0, 0, 1)), aD=PRI), S((.03, H0 - .008, 0), 0, ("p", .015, .62, .05, (-1, -.05, .3), (.1, -1, 0)), ("p", .08, CH, 0, (0, 0, 1)), aD=("b", .50, .02, .025, (0, .1, 1)))], None, 12, 4)
GR2 = lambda b, tl, aD, aG, **k: S(b, 0, ("p", -.50, CH, 0, (-1, .1, .15), (-1, -.1, .05)), ("p", .62, CH, 0, (.2, 0, 1), (.35, -.1, .93)), aD=aD, aG=aG, tl=tl, **k); BT = (2, 88, 3, 0, 90)
yo("Warrior II", [GR2((.02, .72, 0), 0, (2, 50, 3, 0, 90), (2, 50, 3, 0, 90)), GR2((-.10, .56, 0), 0, BT, BT)], None, 8, 4); yo("Extended Side Angle Pose", [GR2((-.10, .56, 0), 0, BT, BT), GR2((-.10, .56, 0), -52, ("m", -.40, .60, .06, (-.3, -1, .1), (0, -1, 0), (.5, 0, .8)), (2, 166, 4, 0, 0))], None, 8, 4)
TRI = lambda b, tl, aD, aG: S(b, 0, ("p", -.44, CH, 0, (-.5, 0, 1), (-1, -.1, .1)), ("p", .44, CH, 0, (.2, 0, 1), (.35, -.1, .93)), aD=aD, aG=aG, tl=tl); yo("Triangle Pose", [TRI((0, .845, 0), 0, BT, BT), TRI((.06, .84, 0), -74, (2, 86, 3, 0, 90), (2, 92, 3, 0, 90))], None, 8, 4)
yo("Half Moon Pose", [S((-.10, .80, 0), 0, ("p", -.14, CH, 0, (-.6, 0, 1), (-1, -.1, .2)), ("p", .55, .20, 0, (.2, 0, 1), (.3, -.6, .7)), aD=(2, 70, 3), aG=BT, tl=-50), S((-.10, H0 - .02, 0), 0, ("p", -.17, CH, 0, (-.6, 0, 1), (-1, -.1, .2)), (0, 87, 2, 10), aD=(2, 82, 3, 0, 90), aG=(2, 98, 3, 0, 90), tl=-82)], None, 8, 4)
yo("Warrior III|Downward Facing Balance", [S((0, H0 - .01, -.02), 22, ("p", -.05, CH, 0, (0, 0, 1)), (-16, 2, 4, 40), aD=(110, 4, 4)), S((0, H0 - .02, -.04), 86, ("p", -.05, CH, 0, (0, 0, 1)), (0, 1, 3, 30), aD=(172, 4, 4))], None, -62, 5, "poids_corps")
yo("Downward Facing Balance", [S((0, .70, 0), 92, (0, 5, 3, 45), aD=MS(.20, .16, .62)), S((0, .70, 0), 92, (0, 5, 3, 45), (-14, 5, 3, 45), aD=(168, 5, 5), aG=miroir(MS(.20, .16, .62)))], M_balle(.30, c=(0, .305, .06)), -62, 7, "autre")
AIG = lambda y, k, z: S((.02, y, z), 8, ("p", .20, .34 + k, .10, (.25, .1, 1), (.1, -.9, -.3)), ("p", .06, CH, 0, (.05, 0, 1)), aD=("b", .16, .27, .0, (-.7, .7, .1), (0, 0, 1), (1, 0, 0)), aG=("b", .20, .25, .03, (-.9, .8, .2), (0, 0, 1), (1, 0, 0))); yo("Eagle Pose", [AIG(.90, .06, -.04), AIG(.80, .0, -.12)], None, 16, 4)
yo("Garland Pose", [S((0, .56, -.16), 30, f_(.24, g=(-.7, 0, 1), o=(-.5, -.2, .85)), aD=PRI), S((0, .30, -.10), 20, f_(.24, g=(-.8, .2, 1), o=(-.5, -.2, .85)), aD=PRI)], None, 28, 6)
# ---------------------------------------------------------------- assis au sol
GENOU = ("b", -.40, .20, .10, (-.3, -.3, 1), (0, -1, 0), (0, .4, .1)); yo("Easy Pose|Lotus Pose", [ASS(("m", -.30, .27, .20, (-.8, -.3, -.4), (0, 1, 0), (-.3, 0, 1))), ASS(("m", -.30, .27, .20, (-.8, -.3, -.4), (0, 1, 0), (-.3, 0, 1)), r=91)], TPM, -22, 14)
PAP = lambda t, y=.0, h=.035: S((0, .105, 0), t, ("p", -h, .075, .27, (-1, .22, .1), (-.2, .1, .97)), aD=("m", -.05, .11, .33, (-.8, .2, -.3), (1, 0, 0), (0, -.2, 1)), tt=2); yo("Butterfly Stretch|Rocking Half Frog Stretch", [PAP(-4), PAP(14)], TPM, -20, 16); yo("Butterfly Lean Forward Stretch", [PAP(4), PAP(54)], TPM, -34, 14)
yo("Lying Butterfly Pose|Lying Adductor Stretch", [Z(0, ("p", -.035, .085, .34, (-1, .9, .1), (-.2, .1, .97)), aD=(-3, 30, 4, 0, 90)), Z(0, ("p", -.035, .085, .32, (-1, .16, .05), (-.2, .1, .97)), aD=(-3, 34, 4, 0, 90))], TPY, -40, 20)
PAS = lambda r, z, y=.16: Z(r, (0, 3, 2, 0), aD=("m", -.10, y, z, (-.6, .3, -.6), (0, -1, 0), (0, -.1, 1)), tt=4); yo("Seated Forward Fold", [PAS(94, .42), PAS(148, .80)], TPY, -62, 10); yo("Pilates Spine Stretch Forward", [Z(90, (0, 16, 1, 0), aD=(88, 2, 3)), Z(134, (0, 16, 1, 0), aD=("m", -.12, .18, .82, (-.6, .3, -.6), (0, -1, 0), (0, -.1, 1)), tt=14)], TPY, -58, 11)
JSS = lambda r, z: Z(r, ("p", .02, .075, .26, (-1, .15, .15), (.5, .1, .8)), (0, 6, 2, 0), aD=("m", .02, .16, z, (-.6, .3, -.6), (0, -1, 0), (.1, -.1, 1)), aG=("m", .18, .16, z, (.6, .3, -.6), (0, -1, 0), (0, -.1, 1)), tt=4); yo("Head-to-Knee Pose|Seated Single Leg Hamstring Stretch", [JSS(94, .42), JSS(146, .78)], TPY, -56, 12)
ECA = lambda r, z, y: Z(r, (0, 44, 2, 0), aD=("m", -.16, y, z, (-.6, .3, -.5), (0, -1, 0), (0, -.1, 1)), tt=4); yo("Seated Straddle Stretch", [ECA(90, .30, .06), ECA(138, .74, .05)], M_support("tapis", z0=-.55, z1=1.0, l=.55), -36, 16)
TOR = [Z(88, ("p", .20, .085, .28, (.0, 1, .15), (.1, 0, 1)), ("p", -.10, .075, .16, (1, .15, .5), (-1, 0, .2)), aD=("m", -.24, .05, -.16, (-.5, .2, -1), (0, -1, 0), (-.5, 0, -.8)), aG=("m", .02, .46, .34, (.7, -.2, .2), (-1, 0, 0), (0, .4, 1)), vr=v) for v in (6, -52)]; yo("Seated Spinal Twist", TOR, TPM, -26, 14)
P90 = lambda s, t=4, tb=None: S((0, .125, 0), t, ("p", -.18 + .42 * (s > 0) * 1.0, .075, .34 if s > 0 else -.32, (-1, .1, .5 if s > 0 else .2), (.8, 0, .3)), ("p", .18 - .42 * (s < 0) * 1.0, .075, -.32 if s > 0 else .34, (1, .1, .2 if s > 0 else .5), (-.8, 0, .3)), aD=("m", -.24, .05, -.30, (-.5, .2, -1), (0, -1, 0), (-.5, 0, -.8)))
yo("90/90 Hip Switch|90/90 Hip Switch with Hand Support", [P90(1, -16), S((0, .115, 0), -20, ("p", -.24, .085, .34, (0, 1, .1)), aD=("m", -.24, .05, -.30, (-.5, .2, -1), (0, -1, 0), (-.5, 0, -.8))), P90(-1, -16)], TPM, -14, 20)
def N90(t): k = P90(1, t); k["aD"] = ("m", -.20, .06, .40 if t > 20 else .22, (-.6, .2, -.6), (0, -1, 0), (0, 0, 1)); k["aG"] = ("m", .16, .06, .44 if t > 20 else .24, (.6, .2, -.6), (0, -1, 0), (0, 0, 1)); return k
yo("90 To 90 Stretch", [N90(8), N90(48)], TPM, -20, 18)
SHR = lambda s: S((0, .115, 0), -22, ("p", -.24 , .085, .36, (.55 if s else -.7, 1, .1), (-.2, 0, 1)), ("p", .24, .085, .36, (-.0 if s else .7, 1, .1), (.2, 0, 1)), aD=("m", -.24, .05, -.30, (-.5, .2, -1), (0, -1, 0), (-.5, 0, -.8))); yo("Seated Hip Internal Rotation", [SHR(0), SHR(1)], TPM, -10, 14); yo("Seated Hip External Rotation", [SHR(0), dict(SHR(0), jD=("p", -.12, .085, .36, (-1, .30, .1), (.2, 0, 1)))], TPM, -10, 14)
yo("Cow Face Pose", [S((0, .125, 0), 2, ("p", .30, .075, .02, (-.3, .35, 1), (1, 0, -.2)), ("p", -.30, .075, .06, (.3, .10, 1), (-1, 0, -.2)), aD=("b", .02, -.14, -.02, (1, -.2, .3), (0, -1, 0), (-1, 0, 0)), aG=("b", -.22, -.14, -.02, (-1, -.3, .7), (0, -1, 0), (1, 0, 0)))], TPM, 26, 12)
PIG = lambda t, aD, **k: S((0, .20, 0), t, ("p", .20, .075, .30, (-1, .0, .55), (.8, 0, .2)), (t - 86, 2, 3, 45), aD=aD, **k); yo("Pigeon Pose|Pigeon Stretch", [PIG(16, MS(.24, .05, .26)), PIG(78, MS(.17, .05, .74, (-.6, .2, -.4)), tt=6)], M_support("tapis", z0=-1.0, z1=.95, l=.38), -58, 12)
F4 = lambda t: S((0, .555, -.06), t, ("p", .20, .56, .34, (-1, .1, .25), (.9, -.2, .3)), ("p", .14, CH, .36, (.1, .2, 1)), aD=("b", -.32, .26, .10, (-.6, -.2, .9), (0, -1, 0), (0, .3, .2)), aG=("m", .16, .58, .32, (.6, .1, -.5), (0, -1, 0), (-.8, 0, .5)))
def M_chaise_simple(): return lambda f, d, m, p, q, E: (f.boite(V(0, .435, -.04), GA, AVANT, HAUT, (.21, .21, .018), (176, 148, 110)), [f.tube(V(s * .19, .43, z), V(s * .20, .02, z), .016, (150, 124, 92)) for s in (-1, 1) for z in (-.22, .14)], [f.tube(V(s * .19, .43, -.23), V(s * .19, .92, -.30), .016, (150, 124, 92)) for s in (-1, 1)], f.boite(V(0, .80, -.29), GA, HAUT, AVANT, (.19, .10, .010), (176, 148, 110)))
yo("Seated Figure 4 Stretch|Figure 4 Stretch on Chair", [F4(4), F4(42)], M_chaise_simple(), -40, 8); yo("Bench Figure-4 Glute Stretch", [F4(4), F4(42)], M_banc_plat(.46, -.32, .16, .17), -40, 8)
L4 = lambda e, r=0: Z(r, ("p", .10, .105 + .46 * sn(e) + .10, .10 + .30 * cs(e), (-1, .5, .1), (.9, .3, .2)), (e, 2, 92, 20), aD=("m", -.06, .30, .30 - .16 * sn(e - 40), (-1, .2, 0), (1, 0, .3), (.5, .3, .8)), aG=("m", .22, .32, .26 - .16 * sn(e - 40), (1, .2, 0), (-1, 0, .3), (-.4, .3, .8)), tt=6)
yo("Lying Figure 4 Stretch|Banded Figure-4 Stretch", [L4(72), L4(104)], TPY, -54, 16); G1 = lambda e, r=0, tt=6: Z(r, (e, 2, 124, 25), (3, 2, 2, 45), aD=("b", -.40, .40, .02, (-.6, .1, .9), (1, 0, -.5), (0, .3, -.6)), aG=("b", -.42, .40, -.10, (-.6, .1, .9), (1, 0, -.5), (0, .3, -.6)), tt=tt); yo("Lying Knee To Chest Stretch|Knee To Chest Stretch", [G1(84), G1(116, 6, 14)], TPY, -62, 13)
HBP = lambda e, a, f_2: (lambda k: dict(k, aD=("m", *(corps(c_, **k).J[10] + V(-.045, .02, .02)), (-1, .1, -.2), (1, 0, 0), (0, .3, 1))))(Z(14, (e, a, f_2, -4), aD=(60, 20, 10), tt=6)); HB2 = [dict(k, aG=miroir(k["aD"])) for k in (HBP(142, 27, 54), HBP(160, 30, 70))]; yo("Happy Baby Pose", HB2, TPY, -48, 16)
yo("Legs-Up-the-Wall Pose", [Z(0, (84, 3, 2, 10), aD=(-3, 34, 4, 0, 90)), Z(0, (88, 4, 2, 10), aD=(-3, 38, 4, 0, 90))], tout(M_support("tapis", z0=-1.0, z1=.12, l=.36), MUR(.20)), -118, 12, vue="face"); yo("Supine Spinal Twist", [Z(0, (6, 1, 3, 40), (88, 0, 90, 30), aD=(8, 84, 3, 0, 90), vh=-24, tt=2), Z(0, (6, 1, 3, 40), (88, 0, 90, 30), aD=(8, 84, 3, 0, 90), vh=-74, tt=2)], TPY, -30, 30)
yo("Fish Pose", [Z(4, (0, 2, 2, 50), aD=("m", -.17, .05, -.06, (-.3, -1, -.6), (0, -1, 0), (.1, 0, 1)), tt=0), Z(26, (0, 2, 2, 50), aD=("m", -.17, .05, -.06, (-.3, -1, -.6), (0, -1, 0), (.1, 0, 1)), tt=-52)], TPY, -62, 11); yo("Plow Pose", [ZN(-58, (150, 1, 3, 40), tt=54), ZN(-74, (213, 1, 2, 10), tt=70)], TPY, -70, 10)
yo("Bow Pose", [(lambda k: dict(k, aG=miroir(k["aD"])))(k) for k in [(lambda k: dict(k, aD=("m", *[float(x) for x in corps(c_, **k).J[10] + V(-.02, .05, .02)], (-.8, .1, .2), (0, 0, 1), (.2, -.6, -.6))))(S((0, .125, 0), t, (e, 9, f_2, 40), aD=(-30, 10, 10), tt=-12)) for t, e, f_2 in ((70, -20, 142), (44, -50, 128))]], TPY, -62, 11)
yo("Camel Pose", [GEN(0, 0, ("b", -.44, -.08, .13, (-.2, -1, .6), (0, 1, 0), (-1, 0, 0))), GEN(6, -52, ("m", -.13, .13, -.40, (-.4, .3, -1), (0, -1, 0), (0, -.2, -1)), tt=-24)], M_support("tapis", z0=-.72, z1=.42, l=.34), -62, 8)
yo("Sphinx Pose", [S((0, .105, 0), 78, (-13, 3, 2, 45), aD=("m", -.18, .045, .66, (-1, .1, -.5), (0, -1, 0), (0, 0, 1)), tt=-6), S((0, .105, 0), 62, (-28, 3, 2, 45), aD=("m", -.18, .045, .66, (-.2, -1, -.3), (0, -1, 0), (0, 0, 1)), tt=-8)], TPY, -62, 11); yo("Upward-Facing Dog", [CO(.115, 80, .26), CO(.125, 22, .26)], PV2, -66, 9)
# ---------------------------------------------------------------- planches renversées, hanches, balancements
RP_ = lambda e=0, jG=None: (lambda s_, r_: S((0, .105 + JB * s_ * 1.0, -JB * r_), -(90 - math.degrees(math.asin(s_))), (0, 2, 2, 45), jG, aD=("m", -.20, .045, -(JB + TR) * r_ - .02, (-.5, .1, -1), (0, -1, 0), (-.2, 0, 1)), tt=4))((.575 - .105) / (TR + JB), math.sqrt(1 - ((.575 - .105) / (TR + JB)) ** 2)); LV = lambda z: M_support("tapis", z0=-1.62, z1=.22, l=.34)
yo("Reverse Plank", [dict(RP_(), b=(0, .16, -.70), t=-40, jD=("p", -.09, .085, 0, (0, 1, .1), (0, .8, .6)), jG=("p", .09, .085, 0, (0, 1, .1), (0, .8, .6))), dict(RP_(), jD=("p", -.09, .085, 0, (0, 1, .1), (0, .2, 1)), jG=("p", .09, .085, 0, (0, 1, .1), (0, .2, 1)))], LV(0), -62, 9); yo("Pilates Leg Pull Back", [RP_(), RP_(0, (62, 2, 3, 45))], LV(0), -62, 9)
yo("Reverse Tabletop Hold|Reverse Tabletop Hip Pulses", [CR(.38, -70), CR(.47, -81)], M_support("tapis", z0=-.90, z1=.80, l=.33), -62, 9)
yo("Pilates Kneeling Side Kick", [S((0, .497, 0), 2, (2, -6, 88, 82), (-14, 70, 3, 40), aD=("m", -.50, .045, .02, (-.4, -.3, -1), (0, -1, 0), (-1, 0, .1)), aG=TETE, tl=-44), S((0, .497, 0), 2, (2, -6, 88, 82), (52, 64, 3, 10), aD=("m", -.50, .045, .02, (-.4, -.3, -1), (0, -1, 0), (-1, 0, .1)), aG=TETE, tl=-44)], M_support("tapis", z0=-.60, z1=.50, l=.62), 24, 9)
def COQ(ouvre): k = COT(HB0); k.update(b=(0, .32, .80), t=66, jD=(30, -9, 84, 62), jG=(30, -4 + ouvre, 84, 62)); return k
yo("Side Plank Clamshell", [COQ(0), COQ(40)], M_support("tapis", z0=.10, z1=1.75, l=.40), -58, 11)
HCH = lambda jD, jG=None, aG=("m", .62, 1.02, .05, (.5, -.6, -.4), (0, -1, 0), (.3, 0, 1)), t=2, **k: S((.03, H0 - .008, 0), t, jD, jG or ("p", .09, CH, 0, (0, 0, 1)), aD=("b", -.42, .05, .175, (.1, -.4, 1), (0, 0, -1), (-.7, .4, -.4)), aG=aG, **k)
def M_appui(): return lambda f, d, m, p, q, E: (f.tube(V(.62, .0, .10), V(.62, 1.02, .10), .026, f.t["cadre"]), f.tube(V(.62, 1.0, -.22), V(.62, 1.0, .42), .022, f.t["cadre"]), f.tube(V(.62, .03, -.22), V(.62, .03, .42), .024, f.t["cadre2"]))
yo("Front-to-Back Leg Swing|Leg Swings", [HCH((-30, 2, 10, 40), t=8), HCH((68, 2, 6, 10), t=-4)], M_appui(), -52, 4); yo("Lateral Leg Swing|Side Leg Swings", [HCH((14, -24, 4, 20)), HCH((4, 46, 4, 20), tl=6)], M_appui(), 6, 4)
yo("Hip Circles", [HCH((86, 4, 96, 20)), HCH((52, 58, 96, 20)), HCH((-20, 32, 70, 30))], M_appui(), -24, 4)
def M_banc_pied(): return lambda f, d, m, p, q, E: (f.coussin(V(0, .385, -.02), GA, AVANT, HAUT, (.46, .145, .036)), [(f.tube(V(s * .36, .36, -.02), V(s * .36, .04, -.02), .026, f.t["cadre"]), f.tube(V(s * .36, .03, -.18), V(s * .36, .03, .14), .026, f.t["cadre2"])) for s in (-1, 1)])
def COP2(hb):
    """Le pied du dessus sur le banc : la jambe d'en haut porte le bassin."""
    ny, fy = .508, .50; at = math.degrees(math.asin((ny - hb) / TR)); zb = .02 + math.sqrt(JB ** 2 - (fy - hb - .113) ** 2) * .985; e = math.degrees(math.asin((fy - hb - .113) / JB)); k = COT(HB0); k.update(b=(0, hb, zb), t=90 - at, jG=(4, e + at + 1, 8, 8), jD=(34, -at - 3, 62, 20)); return k
yo("Copenhagen Plank", [COP2(.40)], tout(M_support("tapis", z0=.35, z1=1.70, l=.36), M_banc_pied()), -60, 9); yo("Copenhagen Adduction", [COP2(.22), COP2(.42)], tout(M_support("tapis", z0=.35, z1=1.70, l=.36), M_banc_pied()), -60, 9)
RFR = lambda dz, t: S((0, .32 - dz * .12, .10 - .26 * dz), t, ("p", -.40, .08, -.38, (-.9, -.35, .9), (-.7, 0, -.7)), aD=("m", -.16, .045, .76, (-.3, -1, -.3), (0, -1, 0), (0, 0, 1)), tt=-12); yo("Rocking Frog", [RFR(0, 82), RFR(1, 92)], M_support("tapis", z0=-.65, z1=.95, l=.55), -40, 16)
CAQ = lambda x, a, b, v: S((x, H0 - .045, 0), 8, ("p", x + a[0], CH, a[1], (0, 0, 1)), ("p", x + b[0], CH + .02, b[1], (0, 0, 1)), aD=(20, 60, 40, 0, 0), vh=v); yo("Carioca Quick Step", [CAQ(-.30, (-.14, .0), (-.02, .20), -34), CAQ(0, (-.20, 0), (.20, 0), 0), CAQ(.30, (.22, .20), (.12, 0), 34)], None, 12, 5, mains="poing"); yo("Lateral Shuffle", [S((-.22, .72, -.16), 32, ("p", -.56, CH, 0, (-.3, 0, 1)), ("p", -.02, CH, 0, (.2, 0, 1)), aD=GARDE), S((0, .75, -.15), 30, ("p", -.12, CH, 0, (-.2, 0, 1)), ("p", .12, CH, 0, (.2, 0, 1)), aD=GARDE), S((.22, .72, -.16), 32, ("p", .02, CH, 0, (-.2, 0, 1)), ("p", .56, CH, 0, (.3, 0, 1)), aD=GARDE)], None, 14, 5, mains="poing")
# ---------------------------------------------------------------- jambes : derrière, mollets, chevilles
JT = lambda t, aD, y=.10, z=.52, mat=None: S((0, .90 if y > .2 else .84, -.10), t, ("p", -.09, y + CH, z, (0, .3, 1), (0, .8, .6)), ("p", .10, CH, -.12, (.1, 0, 1)), aD=aD); yo("Standing Hamstring Stretch", [JT(20, MS(.12, .74, .22), 0, .34), JT(58, MS(.12, .54, .40), 0, .34)], None, -62, 5)
yo("Bench Hamstring Stretch", [JT(6, MS(.12, .92, .26), .46, .66), JT(46, MS(.12, .72, .56), .46, .66)], lambda f, d, m, p, q, E: (f.coussin(V(0, .425, .72), GA, AVANT, HAUT, (.40, .145, .036)), [(f.tube(V(s * .32, .40, .72), V(s * .32, .04, .72), .026, f.t["cadre"]), f.tube(V(s * .32, .03, .56), V(s * .32, .03, .88), .026, f.t["cadre2"])) for s in (-1, 1)]), -62, 5)
yo("Kneeling Hamstring Stretch", [S((0, .49, -.06), 20, ("p", -.10, .10, .62, (0, 1, .1), (0, .8, .6)), ("p", .10, .07, -.48, (0, -1, .1), (0, -.35, -.94)), aD=MS(.16, .42, .30)), S((0, .49, -.12), 72, ("p", -.10, .10, .62, (0, 1, .1), (0, .8, .6)), ("p", .10, .07, -.54, (0, -1, .1), (0, -.35, -.94)), aD=MS(.20, .06, .50))], M_support("tapis", z0=-.80, z1=.85, l=.36), -62, 8)
def BIS(e, ec=1): k = Z(0, (e, ec, 3, 6), (3, 2, 2, 45), aD=(74, 6, 40, 0, 0), tt=4); return k
def M_bande_pied(): return lambda f, d, m, p, q, E: (lambda k: [m.tube(p.prise[i][0], k + GA * s * .045, .0085, ROUGE, reflet=False) for i, s in ((D, -1), (G, 1))] + [m.tube(k - GA * .05, k + GA * .05, .012, ROUGE, reflet=False)])(p.J[10] * .45 + p.J[19] * .55 + unit(p.J[10] - p.J[9]) * .05)
yo("Banded Hamstring Stretch", [BIS(56), BIS(92)], tout(TPY, M_bande_pied()), -62, 12); yo("Banded IT-Band Stretch", [BIS(84, 6), BIS(80, -44)], tout(TPY, M_bande_pied()), -30, 22)
ASB = lambda po: Z(80, (0, 5, 2, po), aD=("b", -.24, .20, .10, (-1, -.3, .5), (0, 0, -1), (.3, 1, 0))); yo("Banded Calf Stretch", [ASB(34), ASB(-16)], tout(TPY, M_bande_pied()), -60, 12); yo("Banded Ankle Stretch", [DEMI(.47, -.02, (.07, -.56), t=8, zav=.36, o=(0, -.35, -.94)), DEMI(.44, .08, (.07, -.52), t=14, zav=.36, o=(0, -.35, -.94))], tout(M_support("tapis", z0=-.80, z1=.62, l=.34), lambda f, d, m, p, q, E: (f.tube(V(-.10, .11, -1.15), p.J[10] + V(0, .01, 0), .010, ROUGE, reflet=False), m.tube(p.J[10] + V(-.05, .01, .035), p.J[10] + V(.05, .01, .035), .012, ROUGE, reflet=False), f.tube(V(-.10, .0, -1.18), V(-.10, .55, -1.18), .030, f.t["cadre"]))), -60, 7)
MOLL = lambda z, y, t: S((0, y, z), t, ("p", -.09, CH, .16, (0, .1, 1)), ("p", .10, CH, -.52, (.05, 0, 1)), aD=MS(.20, 1.26, .62, (-.6, -.5, -.3), (0, 0, 1), (0, 1, .1))); yo("Wall Calf Stretch", [MOLL(-.16, .90, 10), MOLL(-.02, .845, 16)], MUR(.72), -62, 4)
yo("Bench Calf Stretch|Bench Ankle Stretch", [MOLL(-.16, .90, 10), MOLL(-.02, .845, 16)], lambda f, d, m, p, q, E: (f.coussin(V(0, 1.02, .70), GA, HAUT, AVANT, (.16, .30, .040)), f.coussin(V(0, .48, .92), GA, AVANT, HAUT, (.16, .22, .040)), f.tube(V(0, .05, .60), V(0, .05, 1.25), .030, f.t["cadre2"]), f.tube(V(0, .05, .76), V(0, .74, .74), .030, f.t["cadre"]), [f.tube(V(-.24, .04, z), V(.24, .04, z), .026, f.t["cadre2"]) for z in (.62, 1.22)]), -62, 4)
def M_planche_eq(): return lambda f, d, m, p, q, E: (lambda a: (f.disque(V(0, .055, 0), AVANT, .055, .30, (150, 124, 92), trou=False), f.boite(V(0, .118, 0), GA * cs(a) + HAUT * sn(a), HAUT * cs(a) - GA * sn(a), AVANT, (.36, .012, .17), (176, 148, 110))))(mel(-8, 8, q))
BB_ = lambda s: S((.03 * s, .13 + H0 - .03, 0), 3, ("p", -.20, .13 + CH + .028 * -s, 0, (-.1, 0, 1)), ("p", .20, .13 + CH + .028 * s, 0, (.1, 0, 1)), aD=(6, 62 + 10 * s, 14, 0, 90), aG=(6, 62 - 10 * s, 14, 0, 90), tl=-4 * s); yo("Balance Board", [BB_(-1), BB_(1)], M_planche_eq(), 14, 6)
def M_rouleau(ou, r=.075): return lambda f, d, m, p, q, E: (lambda c: f.tube(c - GA * .30, c + GA * .30, r, (92, 122, 150)))(ou(p, q))
RLX = lambda dz: Z(66, (4, 3, 2, 40), aD=("m", -.21, .045, -.28, (-.5, .1, -1), (0, -1, 0), (-.4, 0, -.9)), y=.215, z=dz); yo("Roll Calves", [RLX(-.05), RLX(.07)], tout(TPY, M_rouleau(lambda p, q: V(0, .075, .60))), -62, 11)
yo("Glutes Roll", [Z(58, ("p", -.03, .47, .30, (-1, .5, .2), (.8, .3, .4)), ("p", .13, CH, .42, (.1, 1, .3)), aD=("m", -.22, .045, -.40, (-.5, .1, -1), (0, -1, 0), (-.4, 0, -.9)), y=.255, z=z) for z in (-.05, .06)], tout(TPY, M_rouleau(lambda p, q: V(0, .075, (p.J[8] + p.J[11])[2] / 2 * .5 + .0))), -58, 11)
yo("Roll Foot", [S((.03, H0 - .012, 0), 4, ("p", -.10, CH + .065, z, (-.1, .1, 1)), ("p", .10, CH, -.02, (0, 0, 1)), aD=(4, 14, 10)) for z in (.05, .22)], lambda f, d, m, p, q, E: m.disque((p.J[10] + p.J[19]) / 2 + V(0, -.085, 0), _vers_oeil(m), .035, .004, (196, 92, 74), trou=False), -52, 5)
# ---------------------------------------------------------------- poitrine, bras
def M_porte(): return lambda f, d, m, p, q, E: ([f.boite(V(s * .47, 1.05, .10), GA, HAUT, AVANT, (.045, 1.05, .07), (206, 184, 150)) for s in (-1, 1)], f.boite(V(0, 2.14, .10), GA, HAUT, AVANT, (.515, .045, .07), (206, 184, 150)))
POR = lambda z, t: S((0, H0 - .03, z), t, ("p", -.10, CH, .22, (0, .1, 1)), ("p", .11, CH, -.20, (.05, 0, 1)), aD=("m", -.43, 1.66, .03, (-1, -1.3, .1), (0, 0, 1), (0, 1, 0)), tt=-4); yo("Doorway Chest Stretch", [POR(-.06, 2), POR(.10, 4)], M_porte(), -28, 4)
MU1 = lambda vr, h, x: S((0, H0 - .01, 0), 1, ("p", -.12, CH, .06, (0, 0, 1)), ("p", .12, CH, -.06, (0, 0, 1)), aD=("m", -.60, h, x, (-.4, -.6, .3), (-1, 0, 0), (0, .8, -.6)), vr=vr); yo("Bent Arm Chest Stretch", [MU1(6, 1.62, .06), MU1(34, 1.62, -.02)], lambda f, d, m, p, q, E: f.boite(V(-.66, 1.05, .02), GA, HAUT, AVANT, (.03, 1.05, .20), f.t["cadre"]), 26, 4)
yo("Banded Chest Stretch", [DE(1, .13, aD=("b", -.04, -.165, .49, (-.3, -.3, .6), (0, 1, 0), None)), DE(-2, .13, aD=("b", -.05, -.34, .40, (-.3, -.2, .8), (0, 1, 0), None))], lambda f, d, m, p, q, E: (lambda a, b: f.tube(a, b, .0085, ROUGE, reflet=False))(p.prise[D][0], p.prise[G][0]), 22, 4, mains="poing"); yo("Standing Chest Opener|Standing Biceps Stretch", [DE(1, .13, aD=("b", -.50, -.12, -.03, (.1, -.5, 1), (0, 0, -1), (-1, -.1, 0))), DE(-2, .13, aD=("b", -.36, -.40, -.03, (.1, .1, 1), (0, 0, -1), (-.6, -.8, 0)), tt=-6)], None, -58, 4)
yo("Elbow Out Chest Stretch", [DE(1, .13, aD=("b", .10, .05, .14, (.1, .8, .8), (0, -.3, -.8), (.8, -.2, -.3))), DE(-2, .13, aD=("b", .10, -.03, .15, (.15, -.35, 1), (0, -.3, -.8), (.8, -.2, -.3)), tt=-4)], None, -30, 4); yo("Seated Chest Clam", [ASS(("b", .10, .05, .12, (.1, 1, .1), (0, -.3, -.8), (.8, -.2, -.3))), ASS(("b", .10, -.02, .15, (.15, -.3, 1), (0, -.3, -.8), (.8, -.2, -.3)))], TPM, -26, 14)
yo("Bench Chest Stretch", [Z(0, pied(.36, .20), aD=(70, 34, 10, 0, 90), y=.565), Z(0, pied(.36, .20), aD=(-12, 84, 12, 0, 90), y=.565)], M_banc_plat(.46, -.80, .14), -52, 9)
OBK = lambda aG, vr: S((0, .20, 0), 90, (82, 0, 86, 20), (82, 0, 86, 20), aD=(88, 2, 5, 0, 0), aG=aG, roule=90, vr=vr); yo("Open Book Stretch", [OBK((90, -14, 5, 0, 0), 0), OBK((60, 74, 5, 0, 0), 26), OBK((20, 96, 5, 0, 0), 62)], TPY, -46, 16)
TRE = lambda h, xg: DE(1, .13, aD=("b", h, -.09, -.02, (1, .1, .35), (0, 1, 0), (-1, 0, 0)), aG=("b", .235, -.02, xg, (.3, .3, 1), (-1, 0, 0), (0, -.2, -1))); yo("Overhead Triceps Stretch", [TRE(.06, .02), TRE(-.04, -.04)], None, 152, 4, vue="dos")
yo("Banded Triceps Stretch", [DE(1, .13, aD=("b", h, -.09, .06, (1, .1, .35), (0, 1, 0), (-1, 0, 0)), aG=("b", h2, -.13, -.0, (-.3, -.6, 1), (0, -1, 0), (1, 0, 0))) for h, h2 in ((.10, -.36), (-.03, -.42))], lambda f, d, m, p, q, E: (lambda a, b, T: T.tube(a, b, .0085, ROUGE, reflet=False))(p.prise[D][0], p.prise[G][0], m), 150, 4, vue="dos", mains="poing")
# ---------------------------------------------------------------- la machine à pull-over
def M_pullover():
    def x(f, d, m, p, q, E): siege(f, .445); f.coussin(V(0, .80, -.155), GA, unit(V(0, 1, -.10)), unit(V(0, .10, 1)), (.15, .30, .040)); f.tube(V(0, .05, -.55), V(0, .05, .62), .030, f.t["cadre2"]); f.tube(V(0, .05, -.30), V(0, 1.18, -.26), .034, f.t["cadre"]); colonne(f, 0, -.80, .30 * q, haut=1.75, pile=(.24, 1.0)); g = (p.prise[D][0] + p.prise[G][0]) / 2; o = p.J[1] + V(0, -.03, -.02); [(f.disque(o + GA * s * .33, GA, .085, .03, f.t["cadre"]), (m if (s > 0) == (E["pres"] == G) else f).tube(o + GA * s * .33, V(s * .33, g[1], g[2]), .020, f.t["cadre"])) for s in (-1, 1)]; m.tube(V(-.33, g[1], g[2]), V(.33, g[1], g[2]), .0165, m.t["poids"])
    return x
PUL = lambda e: S((0, .555, -.02), -4, ("p", -.16, CH, .42), aD=(e, 0, 22, 0, -90)); ex("Machine Pullover|Pullover Machine", [PUL(150), PUL(30)], M_pullover(), -60, 5)
ISH = lambda e: S((0, 1.198 + BR * .985 - e - TR * cs(4), -TR * sn(4)), 4, (16, 2, 40, 45), aD=("m", -.275, 1.198, .0, (-.4, 0, -1), (1, 0, 0), (0, -1, 0)), ep=(e, 0)); ex("Inverted Shrug", [ISH(.062), ISH(-.012)], M_support("dips"), 146, 4, vue="dos")

# ---------------------------------------------------------------- reprises de règles plus anciennes (elles passent devant)
def ACC_(x, lat): k = etape("epaules", x, lat); a = etape("squat", x, lat); dy = a["b"][1] - k["b"][1]; dz = a["b"][2]; t = rad(a["t"]); g = k["aD"]; nu0 = V(*k["b"]) + V(0, cs(k["t"]), sn(k["t"])) * TR; nu1 = V(*a["b"]) + V(0, math.cos(t), math.sin(t)) * TR; w = V(*g[1:4]) + nu1 - nu0; m = ("m", *w) + tuple(g[4:]); a.update(aD=m, aG=miroir(m)); return a
def pieds_fixes(K, e=.20):
    """Les pieds ne bougent pas du squat à la fin."""
    for k in K: k["jD"] = f_(e, 0, g=(-.45, 0, 1)); k["jG"] = miroir(k["jD"])
    return K
def THR(noms, mat, x, lat, equip): K = pieds_fixes([ACC_(x, lat), etape("epaules", x, lat), etape("tenue", x, lat)]); ex(noms, K, mat, -42, 4, equip, avant=True, images=41)
THR("Barbell Thruster", M_barre(.165, .56, .72, "mmd"), .28, False, "barre"); THR("Dumbbell Thruster", HL, .23, True, "haltere"); THR("Kettlebell Thruster|Double Kettlebell Thruster", KE, .23, True, "kettlebell")
WB = [dict(ACC_(.13, True)), dict(etape("epaules", .13, True)), dict(etape("tenue", .13, True))]
for k, h, z in zip(WB, (-.16, -.16, 0), (.10, .10, .10)): a = list(k["aD"]); a[1] = -.125; a[2] += h; a[3] += z; k["aD"] = tuple(a); k["aG"] = miroir(tuple(a))
ex("Wall Ball|Wall Ball Shot", pieds_fixes(WB), tout(MUR(.95), lambda f, d, m, p, q, E: m.disque((p.prise[D][0] + p.prise[G][0]) / 2 + V(0, .05, .03), _vers_oeil(m), .150, .004, (150, 168, 158), trou=False)), -58, 4, avant=True, images=41)
ex("Dip Shrugs", [ISH(.062), ISH(-.012)], M_support("dips"), 146, 4, vue="dos", avant=True)
ex("Band Pass Through Shoulders", [DE(1, .13, aD=("b", -.36, .30, .24, (-.3, -.3, 1), (0, -1, 0), (-.4, .6, .2))), DE(1, .13, aD=("b", .45, .02, .30, (-.2, -.2, 1), (0, 1, 0), (1, 0, .3))), DE(1, .13, aD=("b", -.28, -.36, .28, (-.2, -.2, 1), (0, 1, 0), (-.6, -.5, .2)))], M_bande_mains(), -36, 5, avant=True)

# ================================================================ revus d'après les consignes de l'app : ces noms tombaient dans une règle trop large
def revu(noms, K, mat=None, tour=-60, pl=11, **k): ex(noms, K, mat, tour, pl, avant=True, **k)
def pareil(noms, modele, mat=None, vue=None, **o):
    """Ces exercices se montrent comme un autre de la bibliothèque (son nom anglais), avec son matériel ou un autre."""
    def f(l, n):
        import regles; m = next(x for x in regles.ligne(None).values() if x[2].strip().lower() == modele.lower()); g, t, tour, pl, k = regles.decrire(m); tour, pl = vue or (tour, pl); return g, mat or t, tour, pl, dict(k, **o)
    R.insert(0, (re.compile("^(?:" + "|".join(re.escape(x.strip().lower()) for x in noms.split("|")) + ")$"), None, None, f))
def membres(p, c, bras=(None, None), jambes=(None, None)):
    """Une pose dont on remplace un bras (poignet, sens du coude, paume, doigts) ou une jambe (cheville, sens du genou, pointe)."""
    J = p.J.copy(); M, P = list(p.M), list(p.prise)
    for i in (D, G):
        if bras[i] is not None:
            w, pole, n, do = bras[i]; ep = J[2 + 3 * i]; v = w - ep; l = np.linalg.norm(v); m = (c.bras + c.avantbras) * .9985; w = ep + v / l * m if l > m else w; co = deux_os(ep, w, c.bras, c.avantbras, np.asarray(pole, float)); do = unit(w - co) if do is None else unit(do); n = unit(n - (n @ do) * do); pouce = np.cross(do, n) * (1 if i == D else -1)
            J[3 + 3 * i], J[4 + 3 * i] = co, w; M[i] = poing(w, do, n, pouce, c.k); P[i] = (w + c.k * (do * .076 + n * .030), pouce, do, n)
        if jambes[i] is not None: ch, pole, to = jambes[i]; J[9 + 3 * i] = deux_os(J[8 + 3 * i], ch, c.femur, c.tibia, np.asarray(pole, float)); J[10 + 3 * i] = ch; J[19 if i == D else 18] = ch + unit(to) * c.pied
    r = Pose(J, M, P); [setattr(r, k, getattr(p, k)) for k in ("tete", "regard", "lat", "dos", "dev")]; return r

# ---- rowing renégat : en planche sur deux haltères, un coude monte, puis l'autre ; et sur un banc, la jambe opposée tendue
def RENE(s, y=.105, ye=.640):
    n = NZ(ye); sol = ("m", -.20, y, n + .015, (-.45, .15, -1), (1, 0, 0), (0, -1, 0)); haut = ("m", -.245, ye - .15, n - .27, (-.35, 1, -.55), (1, 0, 0), (0, -1, 0)); return PL(ye, jD=(0, 12, .5, 6), aD=haut if s < 0 else sol, aG=miroir(haut if s > 0 else sol))
revu("Renegade Row|Alternate Renegade Row", [RENE(-1), RENE(0), RENE(1)], tout(SOLP, M_halteres()), -52, 13); revu("Kettlebell Renegade Row", [RENE(s, .245, .775) for s in (-1, 0, 1)], tout(SOLP, M_kettles()), -52, 13)
def BDR(q): y = .46; k = S((0, .496 + y, 0), 80, (80, 3, 88, 82), (-9, 2, 4, 40), aG=("m", .10, .045 + y, .52, (.45, .15, -1), (0, -1, 0), (-.08, 0, 1)), tt=-14); k["aD"] = ("m", -.24, .50, .47, (-.3, .5, -1), (1, 0, 0), (0, -1, 0)) if q == 0 else ("m", -.25, .87, .19, (-.35, 1, -.55), (1, 0, 0), (0, -1, 0)); return k
revu("Dumbbell Bird Dog Row", [BDR(0), BDR(1)], tout(M_banc_plat(.46, -.62, .74, .16), M_halteres(seul=D)), -62, 9)

# ---- étirements
pareil("Rear Deltoid Stretch", "Cross-Body Shoulder Stretch"); pareil("Band Warm-Up Dynamic Shoulder Stretch", "Banded Shoulder Stretch"); pareil("Banded Calf Stretch", "Banded Hamstring Stretch")
CBS = [DE(1, .13, aD=("b", -.07, .36, -.22, (-.3, .6, .6), (0, -1, 0), (0, .2, -1)), aG=(3, 6, 8)), DE(1, .13, aD=("b", -.05, .22, -.36, (-.3, .6, .5), (0, -1, 0), (0, .1, -1)), aG=(3, 6, 8))]
revu("Banded Rear Delt Stretch", CBS, tout(lambda f, d, m, p, q, E: f.tube(V(1.15, 0, .16), V(1.15, 1.75, .16), .032, f.t["cadre"]), M_bande((1.15, 1.40, .16), une=D)), 14, 4)
revu("Banded Adductor Stretch", [BIS(84, 6), BIS(70, 58)], tout(TPY, M_bande_pied()), -28, 26)
def ADB(y, x): return S((x, y, 0), 1, ("p", x - .09 - math.sqrt(.838 ** 2 - (y - .52) ** 2), .52, 0, (0, .3, 1), (-.25, .9, .35)), ("p", .13, CH, 0, (.35, 0, 1), (.35, -.35, .9)), aD=("b", -.42, .06, .18, (.1, -.4, 1), (0, 0, -1), (-.7, .4, -.4)))
revu("Bench Adductor Stretch", [ADB(.86, .04), ADB(.72, -.02)], lambda f, d, m, p, q, E: (f.coussin(V(-.86, .425, 0), GA, AVANT, HAUT, (.15, .50, .036)), [(f.tube(V(-.86, .40, z), V(-.86, .04, z), .026, f.t["cadre"]), f.tube(V(-1.02, .03, z), V(-.70, .03, z), .026, f.t["cadre2"])) for z in (-.38, .38)]), 16, 6)
def PFW(y, t, z=-.16): return S((0, y, z), t, ("p", -.27, CH, 0, (-.8, .3, 1), (-.45, -.3, .85)), aD=("m", -.30, .11, .13, (-.6, .2, -.4), (.3, -.6, -.7), (.2, -.8, .5)))
revu("Deep Squat to Wide Fold with Foot Hold", [PFW(.31, 58), PFW(.60, 100), PFW(.86, 146)], None, -44, 8)
BCS = lambda a, t: GN(a, t, ("m", -.24, .475, -.385, (-.35, .4, -1), (0, -1, 0), (-.2, 0, -1)), tt=6)
revu("Bench Chest Stretch", [BCS(-14, 0), BCS(-32, 13)], tout(M_support("tapis", z0=-.62, z1=.40, l=.34), lambda f, d, m, p, q, E: (f.coussin(V(0, .425, -.50), GA, AVANT, HAUT, (.52, .145, .036)), [(f.tube(V(s * .40, .40, -.50), V(s * .40, .04, -.50), .026, f.t["cadre"]), f.tube(V(s * .40, .03, -.66), V(s * .40, .03, -.34), .026, f.t["cadre2"])) for s in (-1, 1)])), -58, 7, mains="ouvertes")

# ---- hanches et gainage
def g_recul(c, q): return g_poses(S((0, .935, -.06), 10, ("p", -.10, .085, -.03), (16, 2, 10, 10), aD=("m", -.13, 1.08, .40, (-.6, -1, -.2), (0, -.2, 1), (0, 1, .3)), cou=.45), S((0, .935, -.06), 16, ("p", -.10, .085, -.03), (-32, 3, 5, 25), aD=("m", -.13, 1.08, .40, (-.6, -1, -.2), (0, -.2, 1), (0, 1, .3)), cou=.45))(c, q)
M_montant = lambda z=.48: lambda f, d, m, p, q, E: ([f.tube(V(s * .13, 0, z), V(s * .13, 1.78, z), .026, f.t["cadre"]) for s in (-1, 1)], f.tube(V(-.13, 1.76, z), V(.13, 1.76, z), .026, f.t["cadre"]), f.tube(V(-.34, .03, z), V(.34, .03, z), .028, f.t["cadre2"]))
revu("Leg Lift", g_recul, M_montant(), -112, 5); revu("Hip Extension with Bands", g_recul, tout(M_montant(), lambda f, d, m, p, q, E: (lambda k: (f.tube(V(.13, .12, .48), k, .0085, ROUGE, reflet=False), m.tube(k - GA * .05, k + GA * .05, .016, ROUGE, reflet=False)))(p.J[13] + V(0, .03, 0))), -112, 5)
def M_bande_bassin():
    def x(f, d, m, p, q, E):
        b = (p.J[8] + p.J[11]) / 2 + p.dev * .135; [f.tube(V(s * .46, .05, b[2]), b + GA * s * .15, .0085, ROUGE, reflet=False) if (s == 1) != (E["pres"] == G) else m.tube(V(s * .46, .05, b[2]), b + GA * s * .15, .0085, ROUGE, reflet=False) for s in (-1, 1)]; m.tube(b - GA * .15, b + GA * .15, .0085, ROUGE, reflet=False)
        for s in (-1, 1): t = f if (s == 1) != (E["pres"] == G) else m; haltere((V(s * .46, .062, b[2]), AVANT, HAUT, GA), t, t, .062)
    return x
pareil("Hip Lift with Band", "Glute Bridge", tout(M_support("tapis", z0=-.98, z1=.66), M_bande_bassin()))
revu("Plank Alternating Leg Lift", [PL(jD=(-16, 1.5, .5, 35), jG=(0, 1.5, .5, 6)), PL(), PL(jG=(-16, 1.5, .5, 35))], SOLP, *PV, **O_); revu("Side Plank Hip Abduction", [COT(HB0), COT(HB0, 34)], SOLC, -66, 9)
def EXB(t): return S((0, .715, -.10), t, ("p", -.17, .115, -.67, (0, -1, .3), (0, -.8, .6)), aD=("b", -.03, .205, .075, (-.6, -.6, .8), (0, 0, -1), (1, .2, 0)), tt=-8)
revu("Weighted Ball Hyperextension", [EXB(106), EXB(70)], tout(M_balle(.30, c=(0, .305, .10)), M_coupe("disque")), -60, 8)
def HRS(b, t): return S(b, t, ("p", -.11, b[1] + .795, .03, (-.05, .2, 1), (0, .1, -1)), aD=("m", -.19, .47, -.02, (-1, .1, -.6), (1, 0, 0), (0, 0, 1)), tt=6)
def M_smith_pieds():
    def x(f, d, m, p, q, E):
        k = (p.J[10] + p.J[13]) / 2; y, z = k[1] + .10, k[2] - .07; [f.tube(V(s * .80, 0, z), V(s * .80, 2.12, z), .034, f.t["cadre"], bouts=False) for s in (-1, 1)]; [f.tube(V(s * .80, .03, z - .38), V(s * .80, .03, z + .38), .030, f.t["cadre2"]) for s in (-1, 1)]; f.tube(V(-.80, 2.12, z), V(.80, 2.12, z), .032, f.t["cadre"])
        m.tube(V(-.88, y, z), V(.88, y, z), .0150, m.t["acier"]); [((m if (s == 1) == (E["pres"] == G) else f)).disque(V(s * k_, y, z), GA, .17, .042, f.t["poids"]) for s in (-1, 1) for k_ in (.60, .645)]
    return x
revu("Smith Machine Hip Raise", [HRS((0, .565, 0), -90), HRS((0, .69, -.02), -104)], tout(M_banc_plat(.46, -.86, .16, .15), M_smith_pieds()), -72, 6, allonge=True)
LFR = lambda k_, y=.555: Z(0, (4, 2, 3, 40) if k_ == 0 else (118, 3, 122, 25), aD=("b", .13, -.02, .115, (.6, .2, 1), (0, 0, -1), (.3, -.8, 0)), y=y if k_ == 0 else y + .035)
revu("Bench Leg Pull-In", [LFR(0), LFR(1)], M_banc_plat(.46, -.98, .12), -66, 9)
KEN = lambda k_: S((0, .112, 0), 86, (-4, 3, 6, 45) if k_ == 0 else (-4, 3, 112, 25), aD=("m", -.17, .05, .62, (-1, .1, -.2), (0, -1, 0), (.75, 0, .6)), tt=-10)
def M_poulie_chevilles(z=-1.32):
    def x(f, d, m, p, q, E): P = V(0, .14, z); K = (p.J[10] + p.J[13]) / 2; [m.tube(p.J[10 + 3 * i] - GA * .05, p.J[10 + 3 * i] + GA * .05, .032, (70, 66, 62)) for i in (D, G)]; c = _course(P, K, E, "c"); m.cable([K, P]); colonne(f, 0, z - .28, c, haut=1.7); f.tube(V(0, .14, z - .26), P, .020, f.t["cadre2"]); poulie(f, P)
    return x
revu("Cable Leg Curl", [KEN(0), KEN(1)], tout(M_support("tapis", z0=-1.02, z1=.92, l=.33), M_poulie_chevilles()), -66, 11)

# ---- poignets sur un banc : à genoux, les avant-bras posés, les mains dépassent
def g_poignets_banc(prise):
    def g(c, q):
        b = P_genoux(c); dos, dev = _buste(46); a = rad(-26); b.update(bassin=V(0, .055 + c.femur * math.cos(a), c.femur * math.sin(a)), dos=dos, dev=dev)
        def f(i, X, ep): t = mel(-46, 42, q); w = V(X[0] * .17, .545, ep[2] + .43); u = unit(AVANT * cs(t) + HAUT * sn(t)); n = unit(HAUT * cs(t) - AVANT * sn(t)); return w, BAS + X * .15 - AVANT * .3, n if prise == "sup" else -n, u
        return mains(c, b, f, cou=.35, tete=rad(8))
    return g
M_banc_genoux = lambda f, d, m, p, q, E: (lambda z: (f.coussin(V(0, .470, z), GA, AVANT, HAUT, (.50, .140, .036)), [(f.tube(V(s * .38, .44, z), V(s * .38, .04, z), .026, f.t["cadre"]), f.tube(V(s * .38, .03, z - .16), V(s * .38, .03, z + .16), .026, f.t["cadre2"])) for s in (-1, 1)]))((p.J[4] + p.J[7])[2] / 2 - .165)
for pr_, no_ in (("pro", "Palms-Down"), ("sup", "Palms-Up")):
    revu(f"{no_} Dumbbell Wrist Curl Over A Bench", g_poignets_banc(pr_), tout(M_banc_genoux, M_halteres()), -56, 9); revu(f"{no_} Wrist Curl Over A Bench|{no_} Barbell Wrist Curl Over A Bench", g_poignets_banc(pr_), tout(M_banc_genoux, M_barre(.110, .38, .50)), -56, 9)

# ---- bras, épaules, pectoraux
pareil("Bradford/Rocky Presses", "Barbell Bradford Press"); pareil("Chair Squat", "Smith Chair Squat"); pareil("Band Hip Abduction", "Seated Band Hip Abduction"); pareil("Barbell Reverse Grip Forearm Curl", "EZ-Bar Reverse Grip Biceps Curl"); pareil("Cable Rope Rear-Delt Rows", "Seated Face Pull"); pareil("Elevated Cable Rows", "Seated Cable Row")
revu("Band High Anchor Wide Row", g_rowing("debout:8", .42, "pro", (.13, .15), dir0=(.42, .90), coude=.9), tout(lambda f, d, m, p, q, E: (f.tube(V(0, 0, 1.30), V(0, 2.12, 1.30), .034, f.t["cadre"]), f.tube(V(-.30, .03, 1.30), V(.30, .03, 1.30), .028, f.t["cadre2"])), M_bande((0, 1.95, 1.28))), -122, 5)
def g_antigravite(c, q):
    b = P_ventre(c, 35); f = lambda i, X, ep: (mel(ep + AVANT * .23 + X * .13 - HAUT * .06, ep + (AVANT + X * .10) * L_(c) * .985, q), X * .9 + BAS * .4 - AVANT * .2, BAS, AVANT); return mains(c, b, f, cou=.5, tete=rad(4))
revu("Anti-Gravity Press", g_antigravite, tout(M_banc_ventre(35), M_barre(.110, .42, .54)), -62, 8)
def g_hausse_incline(c, q):
    av = mel(-.025, .075, q); b = P_allonge(c, 32); f = lambda i, X, ep: (ep + X * .10 + HAUT * L_(c) * .985, BAS + X * .3, AVANT, None); return mains(c, b, f, ep=((0, av), (0, av)), tete=rad(4), cou=.12)
revu("Barbell Incline Shoulder Raise", g_hausse_incline, tout(M_banc(32), M_barre(.135, .56, .70)), -62, 13)
def M_banc_front():
    def x(f, d, m, p, q, E): t = (p.J[14] + p.J[15]) / 2 * .5 + p.J[0] * .5 + p.regard * .10; u = unit(V(0, .30, 1.)); f.coussin(t + V(0, -.045, .10), GA, u, unit(np.cross(GA, u)) * -1, (.14, .20, .034)); f.tube(t + V(0, -.09, .14), V(0, .05, t[2] + .26), .028, f.t["cadre"]); f.tube(V(0, .05, t[2] - .06), V(0, .05, t[2] + .62), .028, f.t["cadre2"]); [f.tube(V(-.24, .04, t[2] + z), V(.24, .04, t[2] + z), .026, f.t["cadre2"]) for z in (-.04, .60)]
    return x
pareil("Bent Over Dumbbell Rear Delt Raise With Head On Bench", "Bent Over Dumbbell Lateral Raise", tout(M_banc_front(), M_halteres()))
def g_jambes_levees(g):
    def h(c, q): p = g(c, q); return membres(p, c, jambes=[(p.J[8 + 3 * i] + HAUT * c.femur * .985 + AVANT * (.07 + c.tibia * .99) + HAUT * .02, HAUT + AVANT * .2, HAUT * .75 + AVANT * .65) for i in (D, G)])
    return h
def _pull_leve(l, n):
    import regles; m = next(x for x in regles.ligne(None).values() if x[2].strip().lower() == "dumbbell pullover"); g, t, tour, pl, k = regles.decrire(m); return g_jambes_levees(g), t, tour, pl, k
R.insert(0, (re.compile("^dumbbell pullover with legs raised$"), None, None, _pull_leve))
def BWF(x, ye, zm=NZ(.66) + .015): return PL(ye, jD=(0, 8, .5, 6), aD=("m", -x, .165, zm, (-.6, .3, -.7), (1, 0, 0), (0, -1, 0)))
def M_deux_barres():
    def x(f, d, m, p, q, E):
        for i in (1 - E["pres"], E["pres"]): t = m if i == E["pres"] else f; g = p.prise[i][0]; g = V(g[0], .115, g[2]); t.tube(g - AVANT * .62, g + AVANT * .62, .0145, t.t["acier"]); [t.disque(g + AVANT * k, AVANT, .115, .036, t.t["poids"]) for k in ((-.42, -.46, .42, .46) if t.prof(g + AVANT) > t.prof(g) else (.46, .42, -.42, -.46))]
    return x
revu("Bodyweight Flyes", [BWF(.13, .69), BWF(.60, .47)], tout(M_support("tapis", z0=-.18, z1=1.95, l=.72), M_deux_barres()), -46, 15)
def g_sangles_pecs(ecarte):
    """Face au sol, penché, les mains dans les sangles : les bras s'ouvrent (écarté), ou les coudes se plient (développé)."""
    def g(c, q):
        a = rad(mel(38, 56, q)); dos = AVANT * math.sin(a) + HAUT * math.cos(a); dev = AVANT * math.cos(a) - HAUT * math.sin(a); P = V(0, .11, -.70); b = P + dos * (c.femur + c.tibia - .002); S_ = dict(bassin=b, dos=dos, dev=dev, chev=[P + X * .09 for X in COTE], genoux=[AVANT, AVANT]); po, co, pa = [], [], []
        for i in (D, G):
            X = COTE[i]; ep = bras_de(c, S_, i); L = L_(c) * .985; w0 = ep + unit(dev - X * .12) * L
            if ecarte: t = rad(mel(-6, 74, q)); w = ep + unit(dev * math.cos(t) + X * math.sin(t)) * L * mel(1, .97, q); co.append(X * .5 + BAS * .3 - dev * .6); pa.append(unit(-X * math.cos(t) + dev * math.sin(t)))
            else: w = mel(w0 + X * .05, ep + X * .19 + dev * .13 - dos * .10, q); co.append(X * .8 - dos * .5 - dev * .2); pa.append(-dos * .2 + dev)
            po.append(w)
        return figure(c, poignets=po, coudes=co, paumes=pa, pointes=[unit(AVANT * .8 - HAUT * .5) * c.pied] * 2, tete=rad(-8), cou=.1, **S_)
    return g
revu("Suspension Chest Fly", g_sangles_pecs(True), M_sangles(2.30, -.10, .14), -48, 4); revu("Suspension Chest Press", g_sangles_pecs(False), M_sangles(2.30, -.10, .14), -58, 4)
def g_triceps_barre(c, q):
    """Penché sur une barre fixe : les coudes se plient, la tête passe sous la barre."""
    a = rad(mel(37, 51, q)); dos = AVANT * math.sin(a) + HAUT * math.cos(a); dev = AVANT * math.cos(a) - HAUT * math.sin(a); P = V(0, .11, -1.02); b = P + dos * (c.femur + c.tibia - .002); H = V(0, .86, .26); S_ = dict(bassin=b, dos=dos, dev=dev, chev=[P + X * .08 for X in COTE], genoux=[AVANT, AVANT]); po, co, pa, do = [], [], [], []
    for i in (D, G): X = COTE[i]; po.append(H + X * .17 + V(0, .07, -.02)); co.append(BAS + X * .25 - AVANT * .1); pa.append(unit(BAS * .5 + AVANT)); do.append(None)
    return figure(c, poignets=po, coudes=co, paumes=pa, doigts=do, pointes=[unit(AVANT * .8 - HAUT * .5) * c.pied] * 2, tete=rad(6), cou=.05, **S_)
revu("Body Tricep Press", g_triceps_barre, lambda f, d, m, p, q, E: (lambda h: (m.tube(V(-.70, h[1], h[2]), V(.70, h[1], h[2]), .0150, m.t["acier"]), [(f.tube(V(s * .62, 0, h[2] + .05), V(s * .62, 1.75, h[2] + .05), .032, f.t["cadre"]), f.tube(V(s * .62, .03, h[2] - .30), V(s * .62, .03, h[2] + .40), .028, f.t["cadre2"])) for s in (-1, 1)]))((p.prise[D][0] + p.prise[G][0]) / 2), -58, 4)

# ---- pompes : chacune son geste, pas la pompe ordinaire
PB = lambda x=.25, z=0., n=NH: ("m", -x, .045, n + .015 + z, (-.75, .45, -.75), (0, -1, 0), (.05, 0, 1)); BASSE = lambda **k: PL(.215, **{**dict(aD=PB(), tt=-16), **k}); VERTE = lambda **k: PL(**{**dict(aD=PB(.225)), **k})
VOL = lambda y, aD, **k: PL(y, yc=y - .07, jD=k.pop("jD", (-3, 5, 2, 50)), aD=aD, **k)
revu("Superman Push-Up", [BASSE(), VERTE(), VOL(.62, (172, 9, 3, 0, -90))], SOLP, *PV, temps=[0, .5, 1], **O_)
CLAP = lambda y, x, h: PL(y, aD=("m", -x, h, NZ(y) + .05, (-.9, .2, -.4), (1, 0, 0) if x < .1 else (0, -1, 0), (0, -.35, .94)), tt=-18)
revu("Clap Push-Up|Clap Push-Ups", [BASSE(), VERTE(), CLAP(.74, .02, .40)], SOLP, *PV, temps=[0, .5, 1], **O_); revu("Plyometric Push-Up", [BASSE(), VERTE(), CLAP(.70, .235, .20)], SOLP, *PV, temps=[0, .55, 1], **O_)
revu("Clock Push-Up", [BASSE(lacet=-13), CLAP(.66, .235, .16), BASSE(lacet=13)], M_support("tapis", z0=-.18, z1=1.62, l=.62), -46, 17, **O_)
revu("Jack Push-Up", [VERTE(), BASSE(jD=(0, 19, .5, 6))], SOLP, -46, 16, **O_); revu("Cross Arms Push-Up", [PL(aD=("m", .075, .045, NH + .05, (-.6, .2, -1), (0, -1, 0), (.25, 0, 1)), aG=("m", -.075, .045, NH - .03, (.6, .2, -1), (0, -1, 0), (-.25, 0, 1))), PL(.235, aD=("m", .075, .045, NH + .05, (-.9, .4, -.6), (0, -1, 0), (.25, 0, 1)), aG=("m", -.075, .045, NH - .03, (.9, .4, -.6), (0, -1, 0), (-.25, 0, 1)), tt=-16)], SOLP, -50, 14, **O_)
SERP = S((0, .118, .80), 26, PF(), aD=PB(.225), tt=-10); PIQ = S((0, .79, .485), 133, PF(), aD=PB(.225), tt=-6); RAS = S((0, .34, .68), 108, PF(), aD=PB(.25), tt=-10)
revu("Cobra Push-Up", [VERTE(), BASSE(), SERP], SOLP, *PV, temps=[0, .5, 1], **O_); revu("Modified Hindu Push-Up", [PIQ, RAS, SERP], SOLP, *PV, temps=[0, .5, 1], images=41, **O_)
def INC(d_, g_):
    h = (d_ + g_) / 2; z = (h * h + .7056 - 1.0816) / (2 * h); y = .10 + math.sqrt(max(.7056 - z * z, 0)) - .012; t = 90 + math.degrees(math.atan2(y - .045, h - z)); return S((0, y, z), t, PF(.10, .125) if h > .6 else ("p", -.10, CH + .01, 0, (0, 0, 1), (0, -.35, .94)), aD=PB(.205, d_ - NH - .015), aG=miroir(PB(.205, g_ - NH - .015)), tt=-2)
revu("Inchworm Push-Up", [INC(.42, .42), INC(.78, .50), INC(.80, 1.08), VERTE(jD=PF(.10)), BASSE(jD=PF(.10))], M_support("tapis", z0=-.30, z1=1.62, l=.33), -62, 9, temps=[0, .25, .5, .75, 1], images=41, **O_)
LATP = lambda: PL(.755, yc=.135, jD=("p", .02, .10, 0, (0, -.2, 1), (.8, -.1, .5)), jG=("p", -.02, .185, .03, (0, -.2, 1), (.8, -.1, .5)), aD=("m", -.02, .045, NZ(.755, .135) + .02, (-.2, .1, -1), (0, -1, 0), (.7, 0, .7)), aG=("m", .02, 1.46, NZ(.755, .135) + .02, (0, .2, -1), (0, 0, 1), (0, 1, 0)), vr=82, vh=78, tt=0)
revu("Push-Up to Side Plank", [BASSE(), VERTE(), LATP()], SOLP, -58, 11, temps=[0, .45, 1], images=41, **O_)
revu("Bird Dog Push-Up", [BASSE(jD=(0, 6, .5, 6)), VERTE(jD=(0, 6, .5, 6)), PL(jD=(0, 6, .5, 6), jG=(-16, 4, 2, 40), aD=(166, 6, 4, 0, -90), aG=miroir(PB(.20)))], SOLP, *PV, temps=[0, .5, 1], **O_)
revu("Full Planche Push-Up", [PLAN(YP(.30), .30, (0, 1, 1, 60)), PLAN(.235, .34, (0, 1, 1, 60), coude=(-.5, .7, -1))], SOLG, -66, 7, mains="ouvertes")

# ---- dips au sol
CRD = lambda y, t: S((0, y, 0), t, ("p", -.15, CH, .44, (-.1, 1, .3)), aD=("m", -.215, .045, -.49, (-.4, .5, -1), (0, -1, 0), (0, 0, 1)), tt=0); revu("Crab Dips", [CRD(.40, -69), CRD(.205, -65)], M_support("tapis", z0=-.90, z1=.80, l=.33), -62, 9, **O_)
revu("Reverse Plank Dips", [dict(RP_(), jD=("p", -.09, .085, 0, (0, 1, .1), (0, .8, .6)), jG=("p", .09, .085, 0, (0, 1, .1), (0, .8, .6))), dict(RP_(), b=(0, .205, -.825), t=-64, jD=("p", -.09, .085, 0, (0, 1, .1), (0, .8, .6)), jG=("p", .09, .085, 0, (0, 1, .1), (0, .8, .6)), aD=("m", -.20, .045, -(JB + TR) * math.sqrt(1 - ((.575 - .105) / (TR + JB)) ** 2) - .02, (-.35, .5, -1), (0, -1, 0), (-.2, 0, 1)))], LV(0), -62, 9, **O_)
revu("Planche Dips", g_dips(penche=(34, 62)), mt.dips, -56, 3)
revu("Prone Y Raise", [VE((150, 24, 4, 0, 0), 87), VE((176, 26, 4, 0, 0), 79)], TPY, -52, 14)

# ---- kettlebells : fente et développé, une seule cloche
RACK_ = ("b", -.10, .145, .105, (-.1, -1, .45), (-.35, 0, -1), (.75, .5, -.25)); HAUT_ = ("b", .535, .02, .20, (0, .2, 1), (0, 1, 0), (1, 0, 0)); HANCHE_ = ("b", -.42, .06, .18, (.1, -.4, 1), (0, 0, -1), (-.7, .4, -.4))
def FEN(bas, pousse, z): return S((0, .505, 0), 3, (90, 4, 88, 0), (3, 3, 88, 82), aD=HANCHE_, aG=HAUT_ if pousse else RACK_) if bas else S((0, .905, z), 2, ("p", -.10, CH, z, (-.1, 0, 1)), aD=HANCHE_, aG=HAUT_ if pousse else RACK_)
revu("Kettlebell Lunge Press", [FEN(0, 0, -.42), FEN(1, 1, 0)], M_kettles(G), -44, 5, leve=(D, .10)); revu("Kettlebell Offset Reverse Lunge and Press", [FEN(0, 0, .42), FEN(1, 0, 0), FEN(1, 1, 0)], M_kettles(G), -44, 5, temps=[0, .6, 1], images=37)
def _front_une(l, n):
    import regles; m = next(x for x in regles.ligne(None).values() if x[2].strip().lower() == "double kettlebell front squat"); g, t, tour, pl, k = regles.decrire(m)
    def h(c, q): p = g(c, q); return membres(p, c, bras=(((p.J[2] + unit(AVANT - GA * .55 + HAUT * .05) * L_(c) * .985), BAS, BAS, None), None))
    return h, M_kettles(G, lambda p, q, k_: -p.prise[k_][3] * .8 + BAS * .55), tour, pl, k
R.insert(0, (re.compile("^one arm kettlebell front squat$"), None, None, _front_une))
KPG = lambda pos: ("b", -.19, .245, .30, (-.3, -1, .3), (-1, 0, 0), (0, 1, 0)) if pos == 0 else ("b", .0, .54, .20, (-.3, -.2, 1), (-1, 0, 0), (0, 1, 0))
revu("One Arm Kettlebell Floor Glute Bridge Press", [Z(0, pied(.42, .15), aD=COTES, aG=KPG(0), tt=4), ZN(-27, pied(.42, .15), aD=COTES, aG=KPG(1), tt=2)], tout(TAPIS, M_kettles(G)), -62, 12)
MOLH = lambda y, o: S((0, y + .845, 0), 1, ("p", -.105, y, 0, (-.1, 0, 1), o), aD=("m", -.13, 1.20, .40, (-.6, -1, -.2), (0, -.2, 1), (0, 1, .3)))
revu("Calf Raise On A Dumbbell", [MOLH(.112, (-.06, -.08, 1)), MOLH(.205, (-.05, -.60, .80))], tout(M_montant(), lambda f, d, m, p, q, E: [(f.tube(V(s * .105 - .05, .058, .135), V(s * .105 + .05, .058, .135), .014, f.t["acier"]), [f.disque(V(s * .105 + k, .058, .135), GA, .056, .030, f.t["poids"], trou=False) for k in ((-.066, .066) if f.prof(GA) > f.prof(-GA) else (.066, -.066))]) for s in ((-1, 1) if f.prof(GA) > f.prof(-GA) else (1, -1))]), -60, 5)
def _scapula(l, n):
    """Le bras reste tendu : seule l'épaule recule et remonte."""
    import regles; m = next(x for x in regles.ligne(None).values() if x[2].strip().lower() == "one-arm dumbbell row"); g, t, tour, pl, k = regles.decrire(m)
    def h(c, q):
        p = g(c, 0); i = min((D, G), key=lambda j: p.prise[j][0][1]); p.J[2 + 3 * i] = p.J[2 + 3 * i] + HAUT * mel(-.035, .060, q) - unit(p.dos) * .0; b = [None, None]; b[i] = (p.J[2 + 3 * i] + BAS * L_(c) * .985, AVANT * -1 + BAS * .2, p.prise[i][3], BAS); return membres(p, c, bras=b)
    return h, t, tour, pl, k
R.insert(0, (re.compile("^one-arm dumbbell bent over scapula row$"), None, None, _scapula))
revu("Dumbbell Side Bridge", [COT(.185), COT(HB0 + .03)], tout(SOLC, M_halteres(seul=G)), -66, 9)
# ---- d'après le nom français et les consignes : couché, à genoux
def PRON(t0, t1): return [S((0, .112, 0), 88, (-2, 3, 3, 45), aD=("m", -.19, .165, TR + .525, (-.7, .4, 0), (sn(t), -cs(t), 0), (0, 0, 1)), tt=-14) for t in (t0, t1)]
revu("Dumbbell Lying Pronation", PRON(100, 8), tout(M_support("tapis", z0=-1.02, z1=1.28, l=.36), M_halteres()), -58, 14); revu("One-Arm Dumbbell Supination", PRON(8, 100), tout(M_support("tapis", z0=-1.02, z1=1.28, l=.36), M_halteres()), -58, 14)
pareil("Landmine Press", "One-Arm Landmine Half Kneeling Shoulder Press")
revu("Dumbbell Lying Supination", [COTE_((0, -4, 90, -62, 0), y=.655), COTE_((0, -4, 90, 58, 0), y=.655)], tout(M_banc_plat(.46, -1.0, .75, .17), M_HG), -62, 9, vue="face")
# ---- couché à plat ventre, les bras devant : vu d'un peu plus de face et de haut, l'image est moins étirée
def g_rotation_ventre(c, q):
    """À plat ventre sur un banc, le bras gauche à l'équerre sur le côté : l'avant-bras pend, puis monte vers l'avant (l'épaule tourne) ; la tête repose sur l'autre main."""
    b = P_ventre(c, 0.); dos, dev = unit(b["dos"]), unit(b["dev"]); nu = b["bassin"] + dos * c.tronc; ep = nu + GA * c.epaule; e = ep + GA * c.bras * .999; a = rad(mel(2, 82, q)); s_ = dev * math.cos(a) + dos * math.sin(a); w = e + s_ * c.avantbras
    return figure(c, b["bassin"], dos, dev, b["chev"], b["genoux"], [nu + dos * .13 + dev * .075 + GA * .02, w], [-GA + dos * .5 - dev * .1, e - (ep + w) / 2], [dev, -dos * math.cos(a) + dev * math.sin(a)], pointes=b["pointes"], doigts=(unit(GA + dos * .3), None), tete=rad(-6), cou=0., ouvertes=(True, False))
revu("Dumbbell Lying Pronation", X_.bras_imposes(g_rotation_ventre), tout(M_banc_ventre(0), M_HG), -114, 12); pareil("One-Arm Dumbbell Supination", "Dumbbell Lying Supination")
BOS = lambda r, tl: Z(r, pied(.52, .17), aD=("b", -.02, .155, .055, (-.8, -.5, .5), (0, .3, -1), (.9, .2, 0)), y=.315, tl=tl, tt=20); revu("Bosu Ball Cable Crunch With Side Bends", [BOS(-6, 0), BOS(30, 0), BOS(30, -20)], tout(M_bosu(), M_poulie((0, .30, -1.45), "corde")), -58, 12)
revu("One-Arm Dumbbell Incline Lateral Raise", [COTE_((4, 0, 6, 0, 0), 32, .67, -.16), COTE_((0, 80, 6, 0, 0), 32, .67, -.16)], tout(M_banc_ventre(32), M_HG), -62, 6, vue="face")
def _appui_penche(l, n):
    """Penché, la main libre posée sur un banc devant."""
    import regles; m = next(x for x in regles.ligne(None).values() if x[2].strip().lower() == "one-arm rear delt fly" or x[2].strip().lower() == "bent over dumbbell lateral raise"); g, t, tour, pl, k = regles.decrire(m)
    def h(c, q): p = g(c, q); return membres(p, c, bras=(None, (V(.13, .62, p.J[5][2] + .10), GA * .5 - AVANT * .4, BAS, unit(AVANT + BAS * .1))))
    def b(f, d, m_, p, q, E): z = p.J[5][2] + .16; f.coussin(V(0, .545, z), GA, AVANT, HAUT, (.42, .145, .036)); [(f.tube(V(s * .32, .52, z), V(s * .32, .04, z), .026, f.t["cadre"]), f.tube(V(s * .32, .03, z - .16), V(s * .32, .03, z + .16), .026, f.t["cadre2"])) for s in (-1, 1)]
    return h, tout(b, M_halteres(seul=D)), tour, pl, k
R.insert(0, (re.compile("^one-arm dumbbell supported bent over lateral raise$"), None, None, _appui_penche))
