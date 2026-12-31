# Les derniers écarts avec SmartWorkout, repris un par un : la machine, la prise et le trajet de chaque exercice. Ces règles passent avant les autres.
from regles_poses import *
from regles_poses import _mains
from regles_bas import M_caisse, M_barre_dos, M_cable_cheville, M_rampe, g_laterale, g_mollets, _4p
from familles_bas import _angle, _buste, _corps, _course, _vers_oeil
from familles import _col, M_cage_sous
import tirages as TR_
def fx(noms, K, mat, tour, pl, **k): ex(noms, K, mat, tour, pl, avant=True, **k)
def _ep(b, t, x=0.): return V(*b) + V(0, cs(t), sn(t)) * TR + V(x, 0, 0)
PIEDS_ = ("p", -.20, CH, .43); HAN = ("b", -.42, .06, .18, (.1, -.4, 1), (0, 0, -1), (-.7, .4, -.4)); PEND = (2, 7, 5, 0, 0)
def TETE1(x): return ("b", .150, .005, .108, (.22, .22, .95), (0, -.3, -.8), (.85, -.22, -.12))
def cote(a, g=False): return miroir(a) if g else a
# ---------------------------------------------------------------- un seul haltère à deux mains : il pend sous les paumes
PENDU_ = "Both palms are flat under the upper plate of the dumbbell, fingers around the handle: the dumbbell hangs straight down below his two hands."
def M_pendu(r=.074):
    """L'haltère debout, son disque du haut posé sur les deux paumes : il pend toujours droit sous les mains."""
    def x(f, d, m, p, q, E): c = (p.prise[D][0] + p.prise[G][0]) / 2; T = f if m.cache(c + BAS * .10) else m; haltere((c - HAUT * .060, HAUT, GA, AVANT), T, T, r)
    return x
def _paumes(h, a, x=.038, pole=(-.5, -.1, .8)):
    """h, a : la hauteur le long du corps et l'avance devant lui, depuis la nuque."""
    return ("b", h, a, x, pole)
def g_deux_mains(K, assis_=False, **o):
    """Extension des triceps au-dessus de la tête : les coudes restent en haut, l'haltère descend derrière la nuque."""
    def g(c, q):
        b = V(0, .50 if assis_ else H0, 0); t = 0; nu = V(*b) + HAUT * TR; e0, e1 = K; co_a = mel(e0[0], e1[0], q); f_a = mel(e0[1], e1[1], q); L = []
        for s in (-1, 1):
            epa = nu + V(s * c.epaule, .03, 0); co = epa + unit(V(-s * .16, cs(co_a), sn(co_a))) * c.bras; w = unit(V(-s * .40, cs(f_a), sn(f_a))); po = co + w * c.avantbras; po[0] = s * .052; v = po - co; po = co + unit(v) * c.avantbras; n = unit(HAUT - (HAUT @ GA) * GA); L.append(("m", *po, tuple(unit(co - (epa + po) / 2)), (0, 1, 0), (-s * .75, 0, -.65)))
        return corps(c, tuple(b), t, PIEDS_ if assis_ else f_(.14), miroir(PIEDS_ if assis_ else f_(.14)), L[0], L[1], tt=4, ep=(.03, 0), mains="ouvertes")
    return g
fx("Overhead Dumbbell Extension|Standing One Dumbbell French Press", g_deux_mains(((8, 232), (6, 372)), False), M_pendu(), 30, 5, tenue=PENDU_)
fx("Seated Dumbbell French Press", g_deux_mains(((8, 232), (6, 372)), True), tout(M_banc(80), M_pendu()), 30, 5, tenue=PENDU_)
def g_pullover_haltere(pieds="sol"):
    def g(c, q):
        b = V(0, .555, 0); nu = b - AVANT * TR; th = mel(176, 88, q); u = V(0, sn(th), cs(th)); L = []
        for s in (-1, 1): epa = nu + V(s * c.epaule, .02, 0); w = epa + u * BR * .955; w[0] = s * .050; L.append(("m", *w, (s * .9, .45 * sn(th) + .1, .35), (0, 1, 0), (-s * .70, 0, -.70)))
        j = ("p", -.20, CH, .42) if pieds == "sol" else (90, 4, 88, 12); return corps(c, tuple(b), -90, j, miroir(j), L[0], L[1], tt=0, mains="ouvertes")
    return g
fx("Dumbbell Pullover", g_pullover_haltere(), tout(M_banc(0), M_pendu()), -64, 12, tenue=PENDU_); fx("Dumbbell Pullover with Legs Raised", g_pullover_haltere("haut"), tout(M_banc(0), M_pendu()), -64, 12, tenue=PENDU_)
fx("Dumbbell Seated Triceps Extension", [S((0, .50, 0), -2, PIEDS_, aD=(172, 6, 122, 0, 0), ep=(.03, 0)), S((0, .50, 0), -2, PIEDS_, aD=(174, 3, 6, 0, 0), ep=(.03, 0))], tout(M_banc(80), M_halteres()), 32, 5)
# ---------------------------------------------------------------- hip thrust à la machine : le dossier bascule, un boudin sur les hanches, les pieds sur la plateforme
def M_hip_machine(f, d, m, p, q, E):
    b = (p.J[8] + p.J[11]) / 2; nu = p.J[1]; dos, dev = p.dos, p.dev; ch = (p.J[10] + p.J[13]) / 2; i = E["pres"]; s0 = 1 if i == G else -1; ax = V(0, .60, -.30)
    [f.tube(V(s * .27, .04, -.92), V(s * .27, .04, 1.02), .028, f.t["cadre2"]) for s in (-1, 1)]; [f.tube(V(-.27, .04, z), V(.27, .04, z), .026, f.t["cadre2"]) for z in (-.90, 1.0)]
    [(f.tube(V(s * .27, .04, -.86), V(s * .27, .74, -.42), .028, f.t["cadre"]), f.tube(V(s * .27, .04, -.10), V(s * .27, .74, -.42), .026, f.t["cadre"])) for s in (-1, 1)]; f.tube(V(-.27, .74, -.42), V(.27, .74, -.42), .024, f.t["cadre"])
    f.coussin(b + dos * .40 - dev * .150, GA, dos, dev, (.165, .30, .040)); f.tube(V(0, .74, -.42), b + dos * .40 - dev * .19, .026, f.t["cadre"]); f.coussin(V(0, .33, .02), GA, AVANT, HAUT, (.165, .16, .036)); f.tube(V(0, .04, .0), V(0, .30, .02), .028, f.t["cadre"])
    u = unit(V(0, .80, .60)); w = unit(V(0, .60, -.80)); c = ch - w * .098 + u * .03; f.boite(c, GA, u, w, (.27, .19, .014), f.t["coussin"]); f.tube(V(0, .04, .98), c - w * .02, .030, f.t["cadre"])
    pad = b + dev * .150 + dos * .02
    for s in (-s0, s0):
        T = m if s == s0 else f; P = V(s * .33, .78, -.45); e = pad + GA * s * .33; v = unit(e - P); T.tube(P, e, .024, T.t["cadre"]); k = P + unit(v * .35 - HAUT * .75) * .30; T.tube(P, k, .024, T.t["cadre"]); T.disque(k + GA * s * .07, GA, .165, .045, T.t["poids"]); T.tube(k, k + GA * s * .13, .016, T.t["acier"]); f.tube(V(s * .27, .74, -.42), P, .026, f.t["cadre2"])
    m.tube(pad - GA * .33, pad + GA * .33, .020, m.t["cadre"]); m.tube(pad - GA * .22, pad + GA * .22, .058, m.t["coussin"])
def HTM(b, t): return S(b, t, ("p", -.15, .465, .60, (-.12, 1, .25), (0, .76, .62)), aD=("b", -.44, .20, .215, (.1, -.6, .8), (0, -1, 0), (-.95, .15, -.3)), tt=14)
fx("Machine Hip Thrust|Plate-Loaded Glute Drive", [HTM((0, .515, -.02), -40), HTM((0, .83, .06), -80)], M_hip_machine, -84, 4)
# ---------------------------------------------------------------- landmine : le pied de la barre loin sur le côté, derrière, devant
def M_mine(piv, au_dela=.08, r=.17, poids=-.36, mains=None):
    """Une barre longue dont un bout reste au sol ; poids : où sont les disques par rapport aux mains."""
    piv = np.array(piv, float)
    def x(f, d, m, p, q, E):
        g = np.mean([p.prise[i][0] for i in ((D, G) if mains is None else mains)], 0); u = unit(g - piv); l = np.linalg.norm(g - piv); T = m if m.prof(g) > m.prof(p.J[1] * .5 + (p.J[8] + p.J[11]) / 4) - .02 else f
        f.boite(piv + V(0, -.01, 0), GA, HAUT, AVANT, (.12, .035, .12), f.t["cadre2"]); f.tube(piv, piv + V(0, .05, 0) + u * .30, .028, f.t["cadre"]); T.tube(piv, piv + u * (l + max(au_dela, poids + .16)), .0150, T.t["acier"]); T.tube(piv + u * (l + poids - .06), piv + u * (l + max(au_dela, poids + .12)), .022, T.t["acier"]); [T.disque(piv + u * (l + poids + k), u, r, .038, T.t["poids"]) for k in (0, .045)]
    return x
MINE_L = V(-1.62, .04, .18)
def g_mine_laterale(c, q):
    """La barre part de la hanche opposée et monte, bras tendu, jusqu'au-dessus de l'épaule."""
    b = V(0, H0, 0); ep = b + HAUT * TR - GA * c.epaule; a = ep + unit(V(.40, -.86, .36)) * (BR * .985 + .076); z = ep + unit(V(-.80, .62, .10)) * (BR * .985 + .076); u0, u1 = unit(a - MINE_L), unit(z - MINE_L); u = unit(tour_(u0, u1, q, HAUT) + AVANT * .23 * math.sin(math.pi * q)); r = mel(np.linalg.norm(a - MINE_L), np.linalg.norm(z - MINE_L), q); h = MINE_L + u * r; v = unit(h - ep); w = ep + v * min(np.linalg.norm(h - ep) - .076, BR * .985)
    co = deux_os(ep, w, c.bras, c.avantbras, V(-.4, -.35, -.6)); u_, v_ = unit(co - ep), unit(w - co); P = -unit(np.cross(v_, unit(h - MINE_L))); return corps(c, tuple(b), 2, f_(.17), f_(-.17, g=(.15, 0, 1)), ("s", u_, v_, unit(P - (P @ v_) * v_), v_), PEND, tt=2)
fx("Landmine Lateral Raise", leve(g_mine_laterale, (1.62, .04, .18), ref="depart", cotes=(D,)), M_mine(MINE_L, .06, .13, -.30, (D,)), 14, 5, loin=1.45)
MINE_D = V(0, .04, -1.55)
def RDL(b, t, y, z): return S(b, t, f_(.20), **_mains(0, .055, y, z, (-.7, .1, -.6), (1, 0, -.1), (0, -1, .1)), tt=-16 if t > 20 else 0)
fx("Landmine Romanian Deadlift", [RDL((0, H0, 0), 4, .845, .145), RDL((0, .82, -.26), 62, .50, .21)], M_mine(MINE_D, .30, .17, .13), -62, 6, loin=1.35)
MINE_T = V(0, .04, 1.85)
def g_mine_tour(c, q):
    """Rotation landmine : bras tendus, le bout de la barre passe d'une hanche à l'autre par-dessus."""
    a = mel(-72, 72, q); h = V(.44 * sn(a), .88 + .50 * cs(a), .30 + .27 * cs(a)); L = [("m", *(h + V(s * .045, -.03 if s < 0 else .02, -.06)), (s * .7, -.6, -.4), (-s, 0, 0)) for s in (-1, 1)]; return corps(c, (0, H0 - .03, -.02), 6, f_(.22), f_(-.22, g=(.15, 0, 1)), *L, vr=a * .30, vh=a * .12, tt=2)
fx("Landmine Twist", g_mine_tour, M_mine(MINE_T, .06, .17, -.36), -58, 8, loin=1.35, vue="face")
# ---------------------------------------------------------------- debout, une charge
MARCHE_ = .30
fx("Jefferson Curl", [S((0, H0 + MARCHE_, 0), 3, f_(.12, y=CH + MARCHE_), aD=("m", -.17, H0 + MARCHE_ - .035, .15, (-.7, .1, -.5), (0, 0, -1), (0, -1, .05))), S((0, H0 + MARCHE_ - .008, -.14), 74, f_(.12, y=CH + MARCHE_), aD=("m", -.17, H0 + MARCHE_ - .42, .36, (-.7, .1, -.5), (0, 0, -1), (0, -1, 0)), tt=30), S((0, H0 + MARCHE_ - .015, -.20), 124, f_(.12, y=CH + MARCHE_), aD=("m", -.17, .26, .235, (-.7, .1, -.5), (0, 0, -1), (0, -1, 0)), tt=34)], tout(M_caisse((0, MARCHE_ / 2 - .006, .02), (.27, MARCHE_ / 2 - .006, .155)), M_halteres()), -62, 6, vue="face", temps=[0, .5, 1])
CZ = lambda e, f_a, m_: S((0, H0, 0), 0, f_(.13), aD=(e, 7, f_a, 0, m_)); fx("Zottman Curl", [CZ(2, 6, 88), CZ(12, 122, 88), CZ(14, 112, -70)], M_halteres(), 44, 3, temps=[0, .66, 1], buste=True)
fx("Snatch Shrug", [S((0, H0, 0), 3, f_(.15), aD=(6, 29, 3, 0, -90), ep=(-.02, .01)), S((0, H0, 0), 2, f_(.15), aD=(6, 29, 3, 0, -90), ep=(.075, -.01), cou=.2)], M_barre(.205, .66, .92, "ffd"), 150, 5)
NUQUE = ("b", .035, -.085, .33, (-1, -.10, .25), (0, 1, 0), (1, .1, 0))
def GM(b, t, **k): return S(b, t, f_(.16), aD=NUQUE, **k)
GMK = [GM((0, H0, 0), 3, tt=2), GM((0, .835, -.27), 74, tt=-26)]
fx("Cable Good Morning", GMK, M_poulie((0, .14, 1.25), "barre", demi=.42, haut=2.0), -58, 6)
def M_chaines_haut(x_=.50, y=2.15):
    """La barre pend au bout de deux chaînes, sous le portique : elle ne descend pas plus bas."""
    def x(f, d, m, p, q, E):
        c = (p.prise[D][0] + p.prise[G][0]) / 2
        for s in (-1, 1): h = V(s * x_, c[1], c[2]); n = int((y - h[1]) / .045); [f.disque(h + HAUT * (.045 * (k + .5)), GA if k % 2 else AVANT, .024, .010, f.t["acier"], trou=False) for k in range(n)]
        for s in (-1, 1): [f.tube(V(s * .82, 0, z), V(s * .82, y + .03, z), .032, f.t["cadre"], bouts=False) for z in (-.50, .45)]; f.tube(V(s * .82, y + .02, -.50), V(s * .82, y + .02, .45), .028, f.t["cadre"]); f.tube(V(s * .82, .04, -.50), V(s * .82, .04, .45), .028, f.t["cadre2"])
        f.tube(V(-.82, y + .02, c[2]), V(.82, y + .02, c[2]), .026, f.t["cadre"])
    return x
_gm = g_poses(*GMK); fx("Good Morning off Pins", _gm, tout(M_cage_sous(_gm), M_barre_dos()), -58, 6); fx("Hanging Bar Good Morning", _gm, tout(M_chaines_haut(), M_barre_dos()), -58, 6)
def M_haltere_nuque(r=.070): return lambda f, d, m, p, q, E: (lambda c: haltere((c, p.lat, p.dos, p.dev), f if f.prof(c) < f.prof(p.J[1]) else m, f if f.prof(c) < f.prof(p.J[1]) else m, r))(p.J[1] + p.dos * .045 - p.dev * .125)
DN = ("b", .030, -.125, .135, (-.15, .10, 1), (0, 0, -1), (.35, -.9, 0)); fx("Dumbbell Good Morning", [S((0, H0, 0), 2, f_(.16), aD=DN, tt=6), S((0, .835, -.27), 74, f_(.16), aD=DN, tt=-14)], M_haltere_nuque(), -112, 6, vue="dos")
fx("Dumbbell Standing Side Bend", [S((0, H0, 0), 2, f_(.17), aD=(3, 5, 4, 0, 0), aG=miroir(TETE), tl=-24), S((0, H0, 0), 2, f_(.17), aD=(3, 9, 4, 0, 0), aG=miroir(TETE), tl=12)], M_halteres(seul=D), 14, 4)
fx("Dumbbell Side Lunges", g_laterale("coupe", True, .52, .98), M_coupe("haltere"), 16, 6)
# ---------------------------------------------------------------- avant-bras : la main tourne, l'haltère n'est chargé que d'un côté
def M_marteau(i=D, r=.066):
    """Un haltère chargé d'un seul côté (le pouce) : c'est lui qui montre la rotation du poignet."""
    def x(f, d, m, p, q, E): g, l, a, n = p.prise[i]; T = d if m.prof(g + l * .14) > m.prof(g) + .02 else m; T.tube(g - l * .075, g + l * .165, .0135, T.t["acier"]); T.disque(g + l * .118, l, r, .056, T.t["poids"], trou=False); T.disque(g + l * .158, l, r * .70, .024, T.t["poids"])
    return x
def buste_releve(p, deg):
    """Le buste seul tourne autour du bassin : couché sur le côté, il s'appuie sur son coude, les jambes restent au sol."""
    k = tourner(p, GA, deg, (p.J[8] + p.J[11]) / 2); k.J[[8, 9, 10, 11, 12, 13, 18, 19]] = p.J[[8, 9, 10, 11, 12, 13, 18, 19]]; return k
def pose_main(geste, i, w, pole, n, a):
    """Une main posée à un endroit précis (repère du sol) : w le poignet, n la paume, a les doigts."""
    def h(c, q):
        p = geste(c, q); s = -1 if i == D else 1; ep = p.J[2 + 3 * i]; po = V(*w); v = po - ep; l = float(np.linalg.norm(v)); m = (c.bras + c.avantbras) * .998; po = ep + v / l * m if l > m else po
        a_ = unit(V(*a)); n_ = V(*n); n_ = unit(n_ - (n_ @ a_) * a_); t_ = -s * np.cross(a_, n_); p.J[3 + 3 * i] = X_.deux_os(ep, po, c.bras, c.avantbras, V(*pole)); p.J[4 + 3 * i] = po; p.prise[i] = (po + c.k * (a_ * .076 + n_ * .030), t_, a_, n_); p.M[i] = X_.poing(po, a_, n_, t_, c.k); return p
    return h
def g_tourne_poignet(m0, m1):
    """Couché sur le côté au sol, appuyé sur un coude, la tête dans la main ; l'autre coude collé au flanc, l'avant-bras devant, et la main tourne."""
    def g(c, q): return buste_releve(corps(c, (0, .165, 0), -90, (14, -1, 26, 20), (26, -7, 42, 20), (160, 15, 118, 10, 0), (-6, 4, 88, 6, mel(m0, m1, q)), roule=-90, tt=2), RELEVE)
    def h(c, q):      # l'arrière de la tête dans la paume, le coude au sol
        T = np.array(g(c, q).tete); n = unit(V(-.66, .40, .64)); a = unit(V(-.10, .86, -.50)); return pose_main(g, D, T - n * .140 - a * .070, (-.25, -.85, -.50), n, a)(c, q)
    return h
RELEVE = 22      # le coude juste au sol
TAPIS_C = M_support("tapis", z0=-1.05, z1=1.0, l=.40)
TETE_MAIN = "His head rests in his right palm, right elbow on the floor. His left elbow stays against his side; only the wrist turns, rolling the dumbbell over."
fx("Dumbbell Lying Pronation", g_tourne_poignet(80, -45), tout(TAPIS_C, M_marteau(G)), 74, 20, vue="face", aussi=TETE_MAIN); fx("Dumbbell Lying Supination", g_tourne_poignet(-60, 70), tout(TAPIS_C, M_marteau(G)), 74, 20, vue="face", aussi=TETE_MAIN)
def g_supination_banc(m0, m1):
    """À genoux derrière un banc, penché dessus : l'avant-bras posé en travers, la main tourne ; l'autre main tient l'avant-bras."""
    def g(c, q):
        t = 34; b = V(0, .055 + c.femur * cs(6), -c.femur * sn(6)); nu = b + V(0, cs(t), sn(t)) * TR; epd = nu - GA * c.epaule; co = V(-.30, .575, .30); u = unit(co - epd); co = epd + u * c.bras; v = unit(V(.96, -.03, .22)); a = mel(m0, m1, q); n = HAUT * sn(a) - unit(np.cross(v, HAUT)) * cs(a); w = co + v * c.avantbras
        return corps(c, tuple(b), t, (t - 6 + 12, 5, 96, 60), (t - 6 + 12, 5, 96, 60), ("s", u, v, n, v), ("m", *(w - v * .06 + HAUT * .075 + V(.03, 0, -.02)), (.6, -.3, -.5), (0, -1, 0), (-.9, 0, .3)), tt=16)
    return g
fx("One-Arm Dumbbell Supination", g_supination_banc(-35, 80), tout(M_support("banc", y=.555, z=.40, l=.60, p=.150), M_marteau(D)), 24, 16, vue="face")
def _wc(a, x=.17): return dict(aD=("m", -x, .885, .165, (-.4, .1, -.9), (0, sn(a), cs(a)), (0, -cs(a), sn(a))))
fx("Cable Wrist Curl", [S((0, H0, 0), 4, f_(.14), **_wc(-18), tt=12), S((0, H0, 0), 4, f_(.14), **_wc(58), tt=12)], M_poulie((0, .14, 1.05), "barre", demi=.26), -46, 6, vue="face")
# ---------------------------------------------------------------- à genoux, puis debout d'un bond
KJ = [dict(GN(-46, 20, NUQUE), tt=-6), dict(GN(-6, 6, NUQUE), tt=0), dict(S((0, .70, -.06), 24, ("p", -.16, .235, -.20, (-.25, .2, 1), (0, -.55, .82)), aD=NUQUE)), dict(S((0, .50, -.20), 33, f_(.20, .04, g=(-.35, 0, 1)), aD=NUQUE), tt=-10), dict(S((0, H0, 0), 3, f_(.20, .04), aD=NUQUE))]
fx("Kneeling Jump Squat", KJ, tout(M_support("tapis", z0=-.72, z1=.42, l=.36), M_barre_dos()), -48, 6, temps=[0, .20, .38, .58, 1], images=41)
# ---------------------------------------------------------------- mollets
def g_mollet_un(c, q):
    """Assis, un seul pied sur la cale ; l'haltère est posé debout sur ce genou, les deux mains le tiennent."""
    f = rad(mel(-6, 38, q)); y = .10; ch = V(-.11, y + .02 + c.pied * math.sin(f), .50 - c.pied * math.cos(f)); to = (V(-.115, y + .02, .50) - ch) / c.pied; ge = X_.deux_os(V(-c.hanche, .52, 0), ch, c.femur, c.tibia, V(0, 1, .6)); k = ge + V(0, .075 + .055, -.045)
    return corps(c, (0, .52, 0), 8, ("p", *ch, (0, 1, .6), tuple(to)), ("p", .20, CH, .40, (.12, 1, .5)), ("m", *(k + V(-.030, .150, -.085)), (-.8, -.5, -.3), (.35, 0, .9), (.2, .05, 1)), ("m", *(k + V(.055, .115, -.075)), (.8, -.5, -.3), (-.8, 0, .5), (-.2, .05, 1)), tt=16)
def M_haltere_genou(f, d, m, p, q, E): haltere((p.J[9] + V(0, .185, -.045), HAUT, AVANT, GA), m, m, .068)
fx("Dumbbell Seated One-Leg Calf Raise|Single-Leg Seated Calf Raise with Dumbbell", g_mollet_un, tout(M_support("banc", y=.40, z=0, l=.28, p=.17), M_caisse((-.11, .05, .58), (.15, .044, .09)), M_haltere_genou), -62, 6)
def M_mollets_assise(f, d, m, p, q, E):
    """Machine à mollets assise : jambes tendues, la pédale pivote sous l'avant des pieds."""
    ch = (p.J[10] + p.J[13]) / 2; o = (p.J[19] + p.J[18]) / 2; u = unit(o - ch); w = unit(np.cross(GA, u)); w = w if w[2] > 0 else -w; c = ch + u * .075 + w * .060
    f.tube(V(0, .05, -.34), V(0, .05, 1.30), .032, f.t["cadre2"]); [f.tube(V(-.28, .04, z), V(.28, .04, z), .028, f.t["cadre2"]) for z in (-.34, 1.30)]; f.tube(V(0, .05, .02), V(0, .47, .02), .034, f.t["cadre"]); f.coussin(V(0, .520, .08), GA, AVANT, HAUT, (.18, .24, .038)); f.tube(V(0, .05, -.30), V(0, .86, -.24), .030, f.t["cadre"]); f.coussin(V(0, .86, -.165), GA, HAUT, AVANT, (.155, .17, .034))
    colonne(f, 0, 1.24, .16 * q, haut=1.62, pile=(.26, .98)); [f.tube(V(s * .25, .52, 1.20), V(s * .25, ch[1] - .01, ch[2] + .02), .024, f.t["cadre"]) for s in (-1, 1)]; f.tube(V(-.25, .52, 1.20), V(.25, .52, 1.20), .026, f.t["cadre2"]); [f.disque(V(s * .27, ch[1] - .01, ch[2] + .02), GA, .042, .03, f.t["cadre2"], trou=False) for s in (-1, 1)]; f.boite(c, GA, u, w, (.23, .135, .012), f.t["coussin"])
    for i in (D, G): g, l, a, n = p.prise[i]; T = m if i == E["pres"] else f; T.tube(g - l * .058, g + l * .058, .0165, T.t["poids"]); T.tube(g - l * .058, V(g[0] * .72, .47, g[2]), .016, T.t["cadre"])
MOL = lambda po: S((0, .655, 0), -4, (88 - 4 + 4 - 6, 4, 5, po), aD=("m", -.275, .640, .045, (-.5, 0, -1), (1, 0, 0), (0, -1, .15)), tt=6)
fx("Rotary Calf Raise", [MOL(-16), MOL(36)], M_mollets_assise, -66, 6)
def M_hack_mollets():
    """La machine à squat inclinée, dos au chariot ; l'avant des pieds au bord de la plateforme."""
    def x(f, d, m, p, q, E):
        nu = p.J[1]; b = (p.J[8] + p.J[11]) / 2; dos, dev = p.dos, p.dev; o = V(0, .16, .02); c = b + dos * .30 - dev * .155; w = unit(dos * .72 - dev * .0 + HAUT * .0); pl = o - dos * .02 + dev * .03; f.boite(pl + dev * .10 - dos * .012, GA, dev, dos, (.30, .15, .016), f.t["cadre2"]); r0 = o - dev * .27
        for e in (-1, 1): f.tube(r0 + GA * e * .30 - dos * .10, r0 + GA * e * .30 + dos * 2.02, .026, f.t["acier"])
        h = r0 + dos * 2.0; [f.tube(V(e * .30, .03, h[2] - .03), h + GA * e * .30, .028, f.t["cadre"]) for e in (-1, 1)]; [f.tube(V(e * .30, .03, .34), V(e * .30, .03, h[2] - .04), .028, f.t["cadre2"]) for e in (-1, 1)]; [f.tube(V(-.30, .03, z), V(.30, .03, z), .026, f.t["cadre2"]) for z in (.33, h[2] - .03)]; f.tube(V(0, .03, .30), pl + dev * .2 - dos * .03, .026, f.t["cadre"])
        f.coussin(c, GA, dos, dev, (.17, .37, .038)); [(m if (e == 1) == (E["pres"] == G) else f).coussin(nu + GA * e * .155 + dos * .070, GA, dev, dos, (.050, .085, .030)) for e in (-1, 1)]; [f.disque(c + GA * e * .36 - dos * .1, GA, .16, .05, f.t["poids"]) for e in (-1, 1)]
        for j, e in ((D, -1), (G, 1)): g, l, a_, n = p.prise[j]; T = m if j == E["pres"] else f; T.tube(nu + GA * e * .21 + dos * .070, g + l * .05, .014, T.t["cadre"]); T.tube(g - l * .058, g + l * .058, .0165, T.t["poids"])
    return x
def g_hack_mollets(c, q):
    a = 42; dos, dev = V(0, cs(a), -sn(a)), V(0, sn(a), cs(a)); o = V(0, .16, .02); f = mel(-14, 40, q); L = []
    for s in (-1, 1): L.append(o + GA * s * .11 - (dev * cs(f) - dos * sn(f)) * c.pied + dos * .02)
    ch = L[0] * .5 + L[1] * .5; b = ch + dos * (JB - .004); return corps(c, tuple(b), -a, ("p", *L[0], (0, .2, 1), tuple((o - GA * .11 + dos * .02 - L[0]) / c.pied)), ("p", *L[1], (0, .2, 1), tuple((o + GA * .11 + dos * .02 - L[1]) / c.pied)), ("b", .02, .115, .235, (-1, .2, .3), (0, 0, -1), (.2, 1, 0)), ("b", .02, .115, .235, (-1, .2, .3), (0, 0, -1), (.2, 1, 0)), tt=8)
fx("Hack Squat Machine Calf Raise", g_hack_mollets, M_hack_mollets(), -66, 5)
# ---------------------------------------------------------------- debout sur un pied, une main au mur
def g_mollet_mur(c, q):
    f = rad(mel(3, 44, q)); ch = V(-.045, .028 + c.pied * math.sin(f), .10 - c.pied * math.cos(f)); y = ch[1] + JB - .002; return corps(c, (.05, y, ch[2] + .05), 3, ("p", *ch, (0, 0, 1), tuple((V(-.05, .028, .10) - ch) / c.pied)), (2, 2, 78, 60), (3, 7, 5, 0, 0), ("m", .27, 1.52, .435, (.5, -.8, -.2), (0, 0, 1), (.1, 1, 0)), cou=.4, mains="ouvertes")
def M_mur_cote(z=.53): return lambda f, d, m, p, q, E: f.boite(V(.22, 1.05, z), GA, HAUT, AVANT, (.50, 1.05, .03), f.t["cadre"])
def poing_d(g):
    """La main droite reste fermée sur l'haltère, la gauche est à plat."""
    def h(c, q): p = g(c, q); po, (g_, l, a, n) = p.J[4], p.prise[D]; p.M[D] = poing(po, a, n, l, c.k); p.plates = (False, True); return p
    return h
fx("Single-Leg Calf Raise with Dumbbell", poing_d(g_mollet_mur), tout(M_mur_cote(), M_halteres(seul=D)), 150, 4)
# ---------------------------------------------------------------- pectoraux
ATW = lambda h, a, x: S((0, .555, 0), -90, ("p", -.24, CH, .41, (-.3, 1, .2)), aD=("b", h, a, x, (0, -1, .1), (0, 1, 0)), tt=0)
fx("Dumbbell Around the World", [ATW(-.50, .06, .27), ATW(.0, .05, .70), ATW(.50, .06, .27)], tout(M_banc(0), M_halteres()), -44, 24)
def _tate(c, q): z = mel(0, 1, q); nu = V(0, .555, 0) - AVANT * TR; L = [("m", *(nu + V(s * mel(.075, .17, q), mel(.215, BR * .985, q), mel(.10, .02, q))), (s * 1., .10, .05), (0, 0, 1), None) for s in (-1, 1)]; return corps(c, (0, .555, 0), -90, ("p", -.24, CH, .41, (-.3, 1, .2)), ("p", .24, CH, .41, (.3, 1, .2)), *L)
fx("Tate Press", _tate, tout(M_banc(0), M_halteres()), -52, 18)
fx("Barbell Triceps Pullover", [S((0, .555, 0), -90, ("p", -.24, CH, .41, (-.3, 1, .2)), aD=("b", h, a, .19, po, pa, do), tt=t) for h, a, po, pa, do, t in ((.44, -.07, (.5, 1, .15), (.2, 1, 0), (.35, -1, 0), 0), (.44, .30, (.5, .8, .15), (-.6, .75, 0), None, 0), (.05, .53, (.6, .1, .5), (-1, 0, 0), (0, 1, 0), 0))], tout(M_banc(0), M_barre(.135, .56, .70, "fmd")), -64, 12)
def M_pec_deck(f, d, m, p, q, E):
    """Le pec deck à coussins : l'avant-bras à la verticale contre le coussin, qui tourne autour d'un axe au-dessus de l'épaule."""
    b = V(0, .50, 0); dos, dev = _buste(-8); f.tube(V(0, .05, -.56), V(0, .05, .44), .030, f.t["cadre2"]); [f.tube(V(-.28, .04, z), V(.28, .04, z), .028, f.t["cadre2"]) for z in (-.56, .44)]; siege(f, .395); colonne(f, 0, -.68, .28 * q, haut=1.95, pile=(.22, .98)); f.tube(V(0, .30, -.22), V(0, 1.90, -.36), .032, f.t["cadre"]); f.coussin(b + dos * .36 - dev * .150, GA, dos, dev, (.155, .33, .036)); f.tube(V(0, 1.90, -.36), V(0, 1.90, .02), .030, f.t["cadre"])
    for i, s in ((D, -1), (G, 1)):
        co, po = p.J[3 + 3 * i], p.J[4 + 3 * i]; g, l, a, n = p.prise[i]; T = m if i == E["pres"] else f; o = V(s * .20, 1.86, -.06); r = unit((co - o) * np.array([1, 0, 1.])); w = unit(np.cross(HAUT, r)) * s; w = w if True else w; k = (co * .55 + po * .45) - w * .075; e = V(k[0], 1.86, k[2]) + r * .03
        f.tube(V(0, 1.88, -.06), o, .026, f.t["cadre2"]); T.tube(o, e, .024, T.t["cadre"]); T.tube(e, V(e[0], po[1] + .16, e[2]), .022, T.t["cadre"]); T.tube(V(e[0], po[1] + .16, e[2]), k - w * .035 + HAUT * .04, .020, T.t["cadre"]); T.coussin(k, HAUT, r, w, (.155, .055, .032)); T.tube(g - l * .058, g + l * .058, .0165, T.t["poids"]); T.tube(g + l * .058, V(e[0], po[1] + .17, e[2]), .016, T.t["cadre"])
def g_pec_deck(c, q):
    L = []
    for s in (-1, 1): a = mel(-4, 76, q); u = unit(V(s * cs(a), -.04, sn(a))); w = V(-s * sn(a), 0, cs(a)); L.append(("s", u, unit(V(0, 1, 0) + w * .06), w, unit(V(0, 1, 0) + w * .06)))
    return corps(c, (0, .50, 0), -8, PIEDS_, miroir(PIEDS_), *L, cou=.5)
fx("Pec Deck Chest Fly", g_pec_deck, M_pec_deck, -40, 6)
# ---------------------------------------------------------------- machines à bras : la poignée tourne autour du coude
def _levier(T, piv, g, l, s, bras=.022, ecart=.075):
    """Un levier qui tourne autour de piv et porte la poignée g : il passe à côté du bras, la poignée en travers."""
    e = V(piv[0], g[1], g[2]); T.disque(piv, GA, .042, .05, T.t["cadre2"], trou=False); T.tube(piv, e, bras, T.t["cadre"]); T.tube(e, g - l * .058 if abs((g - l * .058 - e) @ GA) < abs((g + l * .058 - e) @ GA) else g + l * .058, .0165, T.t["cadre"]); T.tube(g - l * .058, g + l * .058, .0165, T.t["poids"])
def g_triceps_pupitre(c, q):
    """Machine à triceps : assis, les bras posés sur le pupitre devant soi, les avant-bras descendent jusqu'à être tendus."""
    b = V(0, .50, 0); t = 14; nu = b + V(0, cs(t), sn(t)) * TR; L = []
    for s in (-1, 1): ep = nu + V(s * c.epaule, 0, .03); u = unit(V(-s * .06, -.46, .88)); f = mel(118, 14, q); w0 = unit(HAUT - (HAUT @ u) * u); v = unit(u * cs(f) + w0 * sn(f)); n = -unit(np.cross(GA, v)); L.append(("s", u, v, n if n @ u > -2 else n, v))
    return corps(c, tuple(b), t, PIEDS_, miroir(PIEDS_), *L, ep=(0, .03), tt=12)
def M_triceps_pupitre(f, d, m, p, q, E):
    co = (p.J[3] + p.J[6]) / 2; ep = (p.J[2] + p.J[5]) / 2; u = unit(co - ep); n = unit(np.cross(u, GA)); n = n if n[1] > 0 else -n; c = ep + u * .20 - n * .085
    f.tube(V(0, .05, -.30), V(0, .05, 1.02), .032, f.t["cadre2"]); [f.tube(V(-.28, .04, z), V(.28, .04, z), .028, f.t["cadre2"]) for z in (-.30, 1.02)]; siege(f, .395); f.coussin(c, GA, u, n, (.27, .135, .034)); f.tube(V(0, .05, .55), c - n * .03, .032, f.t["cadre"]); colonne(f, 0, 1.0, .24 * q, haut=1.35, pile=(.22, .88)); f.tube(V(0, .92, .98), V(0, co[1] - .12, co[2] + .05), .026, f.t["cadre"])
    for i, s in ((D, -1), (G, 1)): g, l, a, n_ = p.prise[i]; T = m if i == E["pres"] else f; piv = V(s * .315, p.J[3 + 3 * i][1], p.J[3 + 3 * i][2]); f.tube(V(0, co[1] - .12, co[2] + .05), piv, .024, f.t["cadre"]); _levier(T, piv, g, l, s)
fx("Machine Triceps Extension", g_triceps_pupitre, M_triceps_pupitre, -58, 7)
def g_curl_machine(c, q): f = mel(12, 124, q); a = (mel(2, 10, q), 6, f, 0, 88); return corps(c, (0, .50, 0), -8, PIEDS_, miroir(PIEDS_), a, a, cou=.4)
def M_curl_machine(f, d, m, p, q, E):
    """Curl à la machine : le dos au dossier, les bras le long du corps, une poignée de chaque côté au bout d'un levier qui tourne au coude."""
    b = V(0, .50, 0); dos, dev = _buste(-8); f.tube(V(0, .05, -.62), V(0, .05, .40), .030, f.t["cadre2"]); [f.tube(V(-.36, .04, z), V(.36, .04, z), .028, f.t["cadre2"]) for z in (-.62, .40)]; siege(f, .395); f.tube(V(0, .30, -.20), V(0, 1.12, -.38), .030, f.t["cadre"]); f.coussin(b + dos * .36 - dev * .150, GA, dos, dev, (.155, .35, .036)); colonne(f, 0, -.70, .28 * q, haut=1.62, pile=(.22, .98))
    for i, s in ((D, -1), (G, 1)): g, l, a, n = p.prise[i]; T = m if i == E["pres"] else f; co = p.J[3 + 3 * i]; piv = V(s * .355, co[1], co[2]); f.tube(V(0, .72, -.34), V(s * .355, .72, -.34), .024, f.t["cadre2"]); f.tube(V(s * .355, .72, -.34), piv, .024, f.t["cadre"]); _levier(T, piv, g, l, s)
fx("Machine Biceps Curl", g_curl_machine, M_curl_machine, -40, 6)
def M_support_bras(f, d, m, p, q, E):
    """La plaque posée sur le ventre, tenue par une sangle autour du cou : les coudes s'y appuient."""
    c = p.J[1] - p.dos * .285 + p.dev * .135; P = m.t["poids"]; m.boite(c, GA, HAUT, AVANT, (.19, .058, .007), P); [m.boite(c + GA * s * .235 - AVANT * .030, unit(GA * s * .8 - AVANT * .6), HAUT, unit(AVANT * .8 + GA * s * .6), (.060, .058, .007), P) for s in (-1, 1)]; [m.tube(c + V(s * .10, .055, 0), p.J[1] + V(s * .080, .035, .055), .008, m.t["coussin"], reflet=False) for s in (-1, 1)]; M_halteres()(f, d, m, p, q, E)
AB_ = lambda e, f_a: S((0, H0, 0), 0, f_(.13), aD=(e, 9, f_a, 0, 88)); fx("Arm Blaster Biceps Dumbbell Curl", [AB_(10, 8), AB_(16, 126)], M_support_bras, 40, 3, buste=True)
def g_poignets_machine(c, q):
    """Debout, les avant-bras posés sur le coussin, la main monte et descend au bout."""
    t = 10; b = V(0, H0, -.02); nu = b + V(0, cs(t), sn(t)) * TR; a = mel(-34, 40, q); L = []
    for s in (-1, 1): ep = nu + V(s * c.epaule, 0, 0); u = unit(V(s * .10, -.90, .42)); v = unit(V(-s * .10, -.10, 1)); do = unit(V(-s * .06, sn(a), cs(a))); n = unit(np.cross(GA, do)); n = n if n[1] > 0 else -n; L.append(("s", u, v, n, do))
    return corps(c, tuple(b), t, f_(.14), miroir(f_(.14)), *L, tt=12)
def M_poignets_machine(f, d, m, p, q, E):
    co, po = (p.J[3] + p.J[6]) / 2, (p.J[4] + p.J[7]) / 2; c = (co * .45 + po * .55) - V(0, .072, 0); u = unit(po - co); g = (p.prise[D][0] + p.prise[G][0]) / 2; f.coussin(c, GA, u, HAUT, (.24, .125, .034)); f.tube(V(0, .05, c[2]), c - V(0, .03, 0), .034, f.t["cadre"]); f.tube(V(0, .05, -.10), V(0, .05, 1.05), .032, f.t["cadre2"]); [f.tube(V(-.26, .04, z), V(.26, .04, z), .028, f.t["cadre2"]) for z in (-.10, 1.05)]
    colonne(f, 0, .92, .16 * q, haut=.86, pile=(.16, .62)); f.tube(V(0, .84, .92), V(0, .84, g[2]), .022, f.t["cadre"]); m.cable([g, V(0, .84, g[2])]); m.tube(g - GA * .22, g + GA * .22, .0165, m.t["poids"])
fx("Wrist Curl on Machine", g_poignets_machine, M_poignets_machine, -56, 7)
# ---------------------------------------------------------------- abdos à la corde : les mains aux tempes
CORDE = ("b", .125, .055, .125, (-.35, .75, .45), (0, -.25, -1), (.75, .30, .10))
fx("Standing Cable Ab Crunch", [S((0, H0, 0), 4, f_(.14), aD=CORDE, tt=6), S((0, H0 - .06, -.13), 66, f_(.14), aD=CORDE, tt=26)], M_poulie((0, 2.02, -.62), "corde"), -62, 4)
fx("Seated Ab Cable Crunch", [S((0, .555, 0), 2, PIEDS_, aD=CORDE, tt=6), S((0, .555, -.02), 58, PIEDS_, aD=CORDE, tt=26)], tout(M_banc_plat(.46, -.26, .22, .16), M_poulie((0, 1.95, -.72), "corde")), -62, 5)
fx("Cable Kneeling Side Crunch", [GN(2, 8, CORDE, tt=4), GN(-22, 72, CORDE, tt=26, vr=40)], tout(M_support("tapis", z0=-.62, z1=.42, l=.34), M_poulie((0, 1.98, .82), "corde")), -50, 8)
# ---------------------------------------------------------------- épaules
_h = lambda x, h, a, po, pa, do=None: ("b", h, a, x, po, pa, do)
def EP(aD, **k): return S((0, H0, 0), 0, f_(.14), aD=aD, **k)
POL = [EP((2, 9, 88, 0, 0)), EP((10, 48, 58, 0, 0)), EP((8, 88, 6, 0, 0))]; fx("Dumbbell Poliquin Lateral Raise", POL, M_halteres(), 24, 4, buste=True)
def M_disques_mains(r=.115): return lambda f, d, m, p, q, E: [(m if i == E["pres"] else m).disque(p.prise[i][0] + p.prise[i][2] * (r * .72), p.prise[i][3], r, .030, m.t["poids"]) for i in (1 - E["pres"], E["pres"])]
fx("Lu Raises", [EP(_h(.275, -BR * .985, .02, (0, -1, .5), (0, 0, -1))), EP(_h(c_.epaule + BR * .985, .0, .04, (0, -1, 0), (-1, 0, 0))), EP(_h(.250, BR * .985, .02, (.0, .3, 1), (0, 0, -1)), ep=(.03, 0))], M_disques_mains(), 24, 4, buste=True)
fx("Lateral to Front Raise", [EP(_h(.275, -BR * .985, .03, (0, -1, .5), (0, 0, -1))), EP(_h(c_.epaule + BR * .985, -.03, .05, (0, -1, .1), (-1, 0, 0))), EP(_h(.185, -.02, BR * .985, (0, 0, 1), (-1, 0, 0)))], M_halteres(), 36, 5, buste=True)
def g_cuban_un(c, q):
    """Un bras à l'horizontale sur le côté, le coude plié : l'avant-bras passe du bas vers le haut."""
    a = mel(-78, 84, q); u = unit(V(-1, .02, .16)); v = unit(V(-.02, sn(a), cs(a) * .98 + .02)); n = unit(np.cross(GA, v)) * 1; n = -n; return corps(c, (0, H0, 0), 2, f_(.14), f_(-.14, g=(.15, 0, 1)), ("s", u, v, n, v), HAN)
fx("Dumbbell Cuban Rotation", g_cuban_un, M_halteres(seul=D), 20, 5, buste=True)
def _assis(k): z = dict(k); z.update(b=(0, .50, 0), jD=PIEDS_, jG=miroir(PIEDS_)); return z
CUB = [EP((3, 12, 5, 0, 0)), EP(("s", (-1, 0, .10), (0, -1, .10), (0, 0, -1), (0, -1, .10)), aG=("s", (1, 0, .10), (0, -1, .10), (0, 0, -1), (0, -1, .10))), EP(("s", (-1, .02, .12), (0, 1, .04), (0, 0, 1), (0, 1, .04)), aG=("s", (1, .02, .12), (0, 1, .04), (0, 0, 1), (0, 1, .04))), EP(("s", (-.16, 1, .02), (.10, 1, 0), (0, 0, 1), (.10, 1, 0)), aG=("s", (.16, 1, .02), (-.10, 1, 0), (0, 0, 1), (-.10, 1, 0)))]
def _u(k): z = dict(k); [z.__setitem__(n, ("s", *(tuple(unit(np.array(x, float))) for x in z[n][1:]))) for n in ("aD", "aG") if z[n][0] == "s"]; return z
fx("Seated Cuban Press", [_assis(_u(k)) for k in CUB], tout(M_banc_plat(.46, -.30, .20, .16), M_halteres()), 24, 5, temps=[0, .30, .62, 1])
def g_rot_externe(c, q):
    """Assis en travers d'un banc, le pied droit dessus, le coude posé sur ce genou : l'avant-bras passe de l'horizontale à la verticale."""
    b = V(.02, .555, 0); t = 6; nu = b + V(0, cs(t), sn(t)) * TR; ep = nu - GA * c.epaule; ge = V(-.37, .925, .20); co = ge + V(-.02, .062, .02); u = unit(co - ep); a = mel(-8, 84, q); v = unit(V(.96 * cs(a), sn(a), .28 * cs(a) + .05)); n = unit(np.cross(v, unit(V(-.28, 0, .96)))); n = -n if n[1] * cs(a) + 0 > 0 else n; return corps(c, tuple(b), t, ("p", -.55, .545, .26, (-.05, 1, .30), (-.55, -.45, .80)), ("p", .22, CH, .42, (.1, 1, .4)), ("s", u, v, n, v), ("m", .34, .60, -.02, (.6, 0, -.9), (0, -1, 0), (.5, -.2, .8)), tl=-3)
fx("Seated Shoulder External Rotation", g_rot_externe, tout(M_support("banc", y=.460, z=0, l=.72, p=.155), M_halteres(seul=D)), 24, 7)
fx("Seated Dumbbell Shrugs", [S((0, .50, .02), -26, PIEDS_, aD=(-26, 9, 4, 0, 0), ep=(-.03, .02), cou=.3), S((0, .50, .02), -26, PIEDS_, aD=(-26, 9, 4, 0, 0), ep=(.075, .0), cou=.4)], tout(M_banc(64), M_halteres()), -34, 5, vue="face", muscles={"trapezius": 1})
# ---------------------------------------------------------------- triceps et pectoraux à la poulie
KAT = lambda h, a, x, po, pa, do: S((0, H0, 0), 2, f_(.13, .06), f_(-.13, -.10, g=(.15, 0, 1)), aD=("b", h, a, x, po, pa, do)); PX = [(1.10, 1.02, -.30), (-1.10, 1.02, -.30)]
def M_croise(P, y0=None):
    """Deux câbles qui se croisent : la main droite tient celui de gauche, et l'inverse."""
    def x(f, d, m, p, q, E):
        for i in (D, G): Pi = V(*P[i]); T = f if p.prise[i][0][2] < p.J[1][2] + .02 and P[i][2] < 0 else m; K = etrier(m, p.prise[i], Pi); c = _course(Pi, K, E, i); T.cable([K, Pi]); mt.colonne_cote(f, Pi, c); poulie(f, Pi, AVANT)
    return x
fx("Katana Triceps Extension", [KAT(.120, -.075, .115, (.55, .15, 1), (0, 1, 0), (0, -.35, -1)), KAT(.46, -.03, .46, (-.2, -.2, 1), (0, 1, 0), None)], M_croise(PX), 14, 4)
fx("Lying Cross Lateral Cable Fly", [Z(0, pied(.44), aD=("b", .02, .50, -.14, (0, .2, 1), (-.8, 0, -.2)), tt=4), Z(0, pied(.44), aD=("b", .02, .055, c_.epaule + BR * .985, (0, 1, 0), (0, 0, 1)), tt=4)], tout(M_support("tapis", z0=-1.0, z1=.62, l=.40), M_croise([(1.12, .16, -.50), (-1.12, .16, -.50)])), -22, 26)
def g_press_around(c, q):
    """Un bras pousse devant et en travers du corps, l'autre main posée sur la poitrine."""
    r = mel(24, -14, q); return corps(c, (0, .845, .02), 8, ("p", -.12, CH + .03, -.42, (-.1, 0, 1), (-.12, -.62, .75)), ("p", .11, CH, .30, (.1, 0, 1)), ("b", mel(-.085, -.03, q), mel(.14, BR * .97, q), mel(.33, -.10, q), (-.5, -.2, .9), (-.2, 0, -1) if q < 2 else None, None), ("b", -.13, .125, -.02, (-.6, .3, .9), (0, -1, 0), (.25, 0, -1)), vr=r * .9)
fx("Cable Press Around", g_press_around, M_poulie((-.42, 1.32, -1.05), "etrier", une=D), 40, 5)
def _slerp(u, v, q):
    u, v = unit(np.array(u, float)), unit(np.array(v, float)); a = math.acos(max(-1., min(1., float(u @ v)))); return unit((u * math.sin(a * (1 - q)) + v * math.sin(a * q)) / math.sin(a))
def g_triceps_travers(c, q):
    """Le bras droit à l'horizontale en travers de la poitrine, l'autre main sous le coude ; l'avant-bras plié vers la joue se tend du côté opposé."""
    b = V(0, H0, 0); ep = b + HAUT * TR - GA * c.epaule; u = unit(V(.52, -.06, .84)); co = ep + u * c.bras; v = _slerp((.46, .62, -.52), (.86, .06, .50), q); w = co + v * c.avantbras; pole = tuple(unit(co - (ep + w) / 2) if q < .97 else V(-.3, -1, .3))
    return corps(c, tuple(b), 0, f_(.15, .06), f_(-.15, -.04, g=(.15, 0, 1)), ("m", *w, pole, tuple(V(.25, -.35, -.9) * (1 - q) + V(0, -1, 0) * q)), ("m", *(co + V(.085, -.075, -.045)), (.6, -1, .1), (0, 1, .05), (-1, -.05, .35)), cou=.4)
fx("One-Arm Cable Cross Body Triceps Extension", g_triceps_travers, M_poulie((-1.02, 1.64, -.12), "etrier", une=D), 26, 5, vue="face", aussi="His left hand supports the right elbow from below.")
def M_corde_une(P0, i):
    """La corde de la poulie basse, un seul brin dans la main."""
    P0 = np.array(P0, float)
    def x(f, d, m, p, q, E): K = mt.corde(m, [p.prise[i]] * 2, P0, -1); c = _course(P0, K, E, i); m.cable([K, P0]); _col(f, P0, c, 2.12)
    return x
def HC_(f_a): return S((0, H0 - .012, -.03), 5, f_(.12, -.14), f_(-.12, .10, g=(.1, 0, 1)), aD=("m", -.11, 1.27, .515, (-.5, -.9, -.3), (1, 0, 0), (0, .1, 1)), aG=(3 + f_a * .05, 5, f_a, 0, 0), tt=-4)
fx("One-Arm Hammer Cable Curl", [HC_(16), HC_(122)], M_corde_une((.10, .16, .34), G), -34, 4, vue="face", aussi="His right arm reaches forward and his right hand holds the steel upright of the machine for support.")
# ---------------------------------------------------------------- fessiers : la jambe pousse en arrière
COUDES = ("m", -.150, .045, .66, (-.1, -1, -.6), (0, -1, 0), (.05, 0, 1))
def _smith_fessier(y): return S((0, .500, 0), 104, ("p", -.12, y, -.33, (-.05, -1, .55), (0, .02, -1)), ("p", .12, .075, -.415, (0, -1, .4), (0, -.35, -.94)), aD=COUDES, tt=-34)
def M_smith_talon(f, d, m, p, q, E): ch, to = p.J[10], p.J[19]; y = max(ch[1], to[1]) + .062; z = ch[2] * .45 + to[2] * .55; guides(f, y, z, z - .16); barre_guidee(m, f, E, y, z, .17)
fx("Smith Machine Glute Kickback", [_smith_fessier(.66), _smith_fessier(.98), _smith_fessier(1.245)], tout(M_support("tapis", z0=-.72, z1=.92, l=.36), M_smith_talon), -106, 7, mains="ouvertes")
HB_ = .47 + .055 + c_.femur
def _banc_fessier(j): return S((0, HB_, 0), 76, j, ("p", .10, .47 + .060, -.425, (0, -1, .4), (0, -.35, -.94)), aD=("m", -.17, .47 + .040, .60, (-.4, .1, -.9), (0, -1, 0), (.05, 0, 1)), tt=-24)
fx("Glute Cable Kickback", [_banc_fessier((62, 3, 34, 10)), _banc_fessier((-4, 4, 5, 30))], tout(M_banc_plat(.47, -.50, .74, .15), M_cable_cheville((-.16, .14, 1.42), D)), 104, 7, mains="ouvertes")
def M_fessier_pedale(f, d, m, p, q, E):
    """Debout, les avant-bras sur le coussin ; le pied pousse une pédale en arrière."""
    av = (p.J[3] + p.J[4] + p.J[6] + p.J[7]) / 4; f.tube(V(0, .05, -.55), V(0, .05, .92), .032, f.t["cadre2"]); [f.tube(V(-.30, .04, z), V(.30, .04, z), .028, f.t["cadre2"]) for z in (-.55, .92)]; f.coussin(av - V(0, .078, 0), GA, AVANT, HAUT, (.24, .17, .034)); f.tube(V(0, .05, .56), av - V(0, .10, 0), .034, f.t["cadre"]); f.boite(V(.10, .075, -.02), GA, HAUT, AVANT, (.12, .018, .20), f.t["cadre2"])
    f.tube(V(0, .05, -1.16), V(0, .05, -.50), .032, f.t["cadre2"]); colonne(f, 0, -1.12, .22 * q, haut=1.74, pile=(.22, .98)); ch, to = p.J[10], p.J[19]; u = unit(to - ch); w = unit(np.cross(u, GA)); w = w if w[1] < 0 or w[2] < -.3 else -w; c = (ch + to) / 2 + w * .062; piv = V(-.11, 1.69, -.76); c = c + V(0, .0, -.01); f.tube(V(0, 1.72, -1.12), piv, .030, f.t["cadre"]); f.disque(piv, GA, .055, .07, f.t["cadre2"], trou=False); f.tube(piv, c, .022, f.t["cadre"]); m.tube(c - GA * .11, c + GA * .11, .046, m.t["coussin"])
    for i in (D, G): g, l, a, n = p.prise[i]; m.tube(g - l * .058, g + l * .062, .0165, m.t["poids"]); m.tube(g - l * .058, V(g[0] * .75, av[1] - .05, av[2] + .12), .015, m.t["cadre"])
APPUI = ("m", -.155, 1.075, .60, (-.3, -1, -.5), (1, 0, 0), (0, .25, 1)); FP = lambda j: S((.02, .925, -.02), 30, j, ("p", .10, CH + .02, -.02), aD=APPUI, tt=-16)
fx("Glute Machine Kickback", [FP(("p", -.11, .50, -.10, (0, .2, 1), (0, -.35, .94))), FP(("p", -.11, .33, -.62, (0, .1, 1), (0, -.90, .40)))], M_fessier_pedale, 112, 5)
fx("Cable Diagonal Kickback", [S((0, .935, -.06), 20, ("p", -.06, CH, -.03), (24, -2, 6, 10), aD=("m", -.17, 1.12, .44, (-.4, -1, -.2), (0, 0, 1)), cou=.45), S((0, .935, -.06), 24, ("p", -.06, CH, -.03), (-26, 40, 4, 25), aD=("m", -.17, 1.12, .44, (-.4, -1, -.2), (0, 0, 1)), cou=.45)], tout(M_cable_cheville((.11, .16, .82), G), M_rampe()), -146, 7)
# ---------------------------------------------------------------- barre : du sol aux épaules, dans le dos, tirée large
def _clean():
    K = [etape(k) for k in "sol genoux hanches haut rotation".split()]; b, t = (0, .46, -.17), 16; nu = _ep(b, t); K.append(S(b, t, f_(.21, 0, g=(-.42, 0, 1)), **_mains(0, .235, nu[1] + .030, nu[2] + .135, (-.25, -.25, 1), (0, .6, .6), (-.10, .78, -.55)))); K.append(etape("epaules")); return K
fx("Clean Squat", _clean(), MB, -46, 4, temps=TM[7], images=41)
fx("Snatch Pull", [etape(k, .46) for k in "sol genoux hanches haut".split()], MB, -46, 4, temps=TM[4], vue="face")
def _hack_smith(b, t): nu = _ep(b, t); return S(b, t, f_(.17, .10), **_mains(0, .235, nu[1] - BR * .975, -.125, (-.5, .1, -.85), (0, 0, -1), (0, -1, 0)), cou=.4)
def M_barre_derriere(f, d, m, p, q, E): barre_libre(p, E, f, f, f, ((.545, .185), (.592, .185)), .74)
fx("Smith Hack Squat", [_hack_smith((0, H0 - .012, -.02), 2), _hack_smith((0, .50, .02), 14)], tout(M_smith(-1), M_barre_derriere), 40, 5)
# ---------------------------------------------------------------- tirage au visage, paumes vers le haut
def g_visage_supination(c, q):
    """Paumes vers le plafond au départ, vers le visage à la fin : les coudes s'ouvrent, les mains de chaque côté de la tête."""
    L = []
    for s_ in (-1, 1): u0, v0, u1, v1 = unit(V(-s_ * .22, .05, 1)), unit(V(-s_ * .10, .05, 1)), unit(V(s_ * .92, .05, .38)), unit(V(-s_ * .70, .70, .08)); u, v = tour_(u0, u1, q, AVANT), tour_(v0, v1, q, HAUT); n0, n1 = unit(HAUT - (HAUT @ v0) * v0), unit(-AVANT + (AVANT @ v1) * v1); L.append(("s", u, v, *tour_main(n0, v0, n1, v1, q)))
    return corps(c, (0, H0 - .01, 0), -3, f_(.13, .07), f_(-.13, -.09, g=(.15, 0, 1)), *L, cou=.5)
fx("Cable Supinated Face Pull", g_visage_supination, M_poulie((0, 1.66, 1.25), "corde"), 128, 5)
# ---------------------------------------------------------------- développé au sol : les jambes tendues, les coudes touchent le sol
def _sol(q): return S((0, .105, 0), -90, (0, 9, 2, 20), aD=("b", mel(-.175, -.02, q), mel(.215, BR * .985, q), mel(.365, .30, q), (-.25, -1, .55), (-1, 0, 0), (0, 1, 0)), tt=2)
fx("Barbell Floor Press", [_sol(0), _sol(1)], tout(M_support("tapis", z0=-1.0, z1=1.02, l=.42), M_barre(.21, .56, .70, "fmd")), -52, 22)
# ---------------------------------------------------------------- presse à cuisses horizontale : la plateforme est fixe, c'est le siège qui recule
def g_presse_h(c, q):
    z = mel(-.36, -.70, q); b = V(0, .60, z); t = -26; f_z = .185; return corps(c, tuple(b), t, ("p", -.15, .74, f_z - .02, (-.15, 1, .1), (0, .97, .20)), ("p", .15, .74, f_z - .02, (.15, 1, .1), (0, .97, .20)), ("m", -.27, .565, z + .10, (-.6, .2, -.8), (1, 0, 0), (0, -.5, .85)), ("m", .27, .565, z + .10, (.6, .2, -.8), (-1, 0, 0), (0, -.5, .85)), cou=.4)
def M_presse_h(f, d, m, p, q, E):
    b = (p.J[8] + p.J[11]) / 2; dos, dev = p.dos, p.dev; zf = .285
    for s in (-1, 1): f.tube(V(s * .17, .30, -1.05), V(s * .17, .30, zf + .02), .020, f.t["acier"]); f.tube(V(s * .17, .04, -1.02), V(s * .17, .30, -1.02), .026, f.t["cadre"]); f.tube(V(s * .17, .04, -1.02), V(s * .17, .04, zf + .30), .028, f.t["cadre2"])
    [f.tube(V(-.32, .04, z), V(.32, .04, z), .028, f.t["cadre2"]) for z in (-1.02, zf + .30)]; f.boite(V(0, .80, zf), GA, HAUT, AVANT, (.29, .30, .016), f.t["cadre"]); colonne(f, 0, zf + .22, .30 * q, haut=1.72, pile=(.30, 1.02)); f.tube(V(0, .30, zf + .02), V(0, .60, zf + .04), .028, f.t["cadre"])
    f.boite(V(0, .335, b[2]), GA, HAUT, AVANT, (.20, .022, .20), f.t["cadre2"]); f.tube(V(0, .35, b[2]), V(0, .44, b[2] + .02), .034, f.t["cadre"]); f.coussin(V(0, .470, b[2] + .03), GA, AVANT, HAUT, (.18, .19, .038)); f.coussin(b + dos * .36 - dev * .150, GA, dos, dev, (.165, .34, .038)); f.tube(V(0, .35, b[2] - .14), b + dos * .30 - dev * .185, .026, f.t["cadre"])
    for i in (D, G): g, l, a, n = p.prise[i]; T = m if i == E["pres"] else f; T.tube(g - l * .058, g + l * .058, .0165, T.t["poids"]); T.tube(V(g[0] * .72, .45, g[2] - .02), g - l * .055, .015, T.t["cadre"])
fx("Lever Horizontal Leg Press", g_presse_h, M_presse_h, -66, 6)
fx("Seated Barbell Twist", [AB(-42, DOSB), AB(42, DOSB)], tout(BP, lambda f, d, m, p, q, E: (lambda o, u: [f.tube(o - u * .84, o + u * .84, .0145, f.t["acier"])] + [(f if s * (1 if E["pres"] == G else -1) < 0 else d).disque(o + u * s * k, u, .145, .034, m.t["poids"]) for s in (-1, 1) for k in (.600, .642)])(p.J[1] + p.dos * .035 - p.dev * .085, p.lat)), 26, 8)
def g_kayak(c, q):
    """Debout, presque droit, les bras tendus : la barre descend de devant les épaules jusqu'aux cuisses."""
    a = mel(88, 14, q); b = V(0, H0 - .02, -.05); t = 12; nu = _ep(tuple(b), t); L = [("m", *(nu + V(s * .205, -BR * .975 * cs(a), .02 + BR * .975 * sn(a))), (s * .9, -.3, -.3), tuple(unit(V(0, -sn(a), -cs(a))))) for s in (-1, 1)]; return corps(c, tuple(b), t, f_(.13), miroir(f_(.13)), *L, tt=2)
fx("Cable Thibaudeau Kayak Row", g_kayak, M_poulie((0, 1.98, 1.02), "barre", demi=.30), -66, 4)
fx("Box Squat", g_squat("dos", .22, 1.0, 36, .36), tout(M_caisse((0, .200, -.42), (.25, .194, .19)), M_barre_dos()), -40, 6, vue="face")
fx("Weighted Hanging Leg Raise", [S((0, 1.18, 0), 0, (2, 3, 6, 30), aD=("m", -.24, 2.20, 0, (-.6, 0, -.8), (0, 0, 1), (0, 1, 0))), S((0, 1.20, .04), -8, (86, 4, 78, 20), aD=("m", -.24, 2.20, 0, (-.6, 0, -.8), (0, 0, 1), (0, 1, 0)), tt=10)], tout(M_support("fixe", y=2.245), lambda f, d, m, p, q, E: (lambda a, b: haltere(((a + b) / 2 + V(0, -.01, 0), GA, HAUT, AVANT), m, m, .060))(p.J[10] * .5 + p.J[19] * .5, p.J[13] * .5 + p.J[18] * .5)), -46, 3)
# ---------------------------------------------------------------- un haltère en travers, une paume à plat sur chaque bout
BOUTS_ = "Each open palm presses on one end plate of the dumbbell, fingers spread: the dumbbell lies sideways between his two hands."
def M_entre(r=.074):
    """L'haltère en travers, tenu par ses deux bouts."""
    def x(f, d, m, p, q, E): a, b = p.prise[D][0], p.prise[G][0]; T = f if m.cache((a + b) / 2) else m; haltere(((a + b) / 2, unit(b - a), HAUT, AVANT), T, T, r)
    return x
def RB_(s): return Z(46, (12, 4, 12, 25), aD=("b", -.29, .29, .172, (-.8, -.3, .6), (0, 0, -1), (-.1, 1, 0)), vr=42 * s, tt=4, mains="ouvertes")
fx("Dumbbell Russian Twist", [RB_(-1), RB_(1)], tout(TAPIS, M_entre(.090)), -36, 15, tenue=BOUTS_)
def CP_(r, tt): return Z(r, pied(), aD=("b", .02, .25, .170, (-.35, 1, .55), (0, 0, -1), (.95, .25, 0)), tt=tt, mains="ouvertes")
fx("Weighted Ab Crunches", [CP_(3, 12), CP_(33, 26)], tout(TAPIS, M_entre()), -60, 16, tenue=BOUTS_)
# ---------------------------------------------------------------- triceps à la poulie : dos à la poulie basse, la barre au-dessus de la tête ; à un bras, l'autre main tient la machine
def NB_(f_a, e): return S((0, H0 - .035, .02), 14, f_(.12, .24), f_(-.12, -.26, g=(.1, 0, 1)), aD=("b", *((.075, -.155) if f_a else (.545, .03)), .13, (.1, 1, .35), (0, 1, 0) if f_a else (0, .9, .3), (.2, -1, 0) if f_a else (1, -.1, 0)), tt=-4, ep=(.03, 0))
fx("Overhead Cable Triceps Extension (Bar)", [NB_(1, 0), NB_(0, 0)], M_poulie((0, .20, -1.0), "barre", demi=.24), 62, 5)
def PU_(f_a): return S((0, H0 - .02, -.03), 15, f_(.11, -.20), f_(-.12, .14, g=(.1, 0, 1)), aD=(2, 4, f_a, 0, 0), aG=("m", .05, 1.27, .515, (.5, -.9, -.3), (-1, 0, 0), (0, .1, 1)), tt=-8)
fx("One-Arm Cable Triceps Pushdown", [PU_(104), PU_(8)], M_poulie((-.16, 2.03, .22), "etrier", une=D), 118, 4, aussi="His left arm reaches forward and his left hand holds the steel upright of the machine for support.")
# ---------------------------------------------------------------- à la ceinture : squat à la machine, mollets à la poulie
MARCHE_C = .12
def taille_(T, p, y=.085, h=.026):
    """La ceinture autour de la taille : la moitié qu'on voit."""
    o = (p.J[8] + p.J[11]) / 2 + p.dos * y; A = [2 * math.pi * k / 72 for k in range(72)]; N = [p.lat * math.cos(a) + p.dev * math.sin(a) for a in A]; z = [T.prof(o + n * .1) >= T.prof(o) for n in N]
    if all(z) or not any(z): return
    k0 = next(k for k in range(72) if z[k] and not z[k - 1]); K = [k % 72 for k in range(k0, k0 + 72) if z[k % 72]]; P = [o + p.lat * math.cos(A[k]) * .178 + p.dev * math.sin(A[k]) * .122 for k in K]; T.forme([T.pt(x + p.dos * h) for x in P] + [T.pt(x - p.dos * h) for x in P[::-1]], T.t["coussin"])
def M_squat_ceinture(f, d, m, p, q, E):
    """Un portique devant, ses deux poignées à hauteur de poitrine ; un levier chargé passe entre les jambes, une sangle le relie à la ceinture."""
    h = (p.J[8] + p.J[11]) / 2; e = V(0, h[1] - .40, h[2] * .35 + .06); P = V(0, .22, 1.02); u = unit(P - e); f.boite(V(0, MARCHE_C / 2, -.02), GA, HAUT, AVANT, (.40, MARCHE_C / 2, .34), f.t["cadre2"]); i = E["pres"]; s0 = 1 if i == G else -1
    for s in (-s0, s0): f.tube(V(s * .40, .04, .36), V(s * .40, .04, 1.16), .030, f.t["cadre2"]); f.tube(V(s * .40, .04, .56), V(s * .40, 1.62, .66), .034, f.t["cadre"]); f.tube(V(s * .40, .04, 1.10), V(s * .40, 1.62, .70), .030, f.t["cadre"])
    f.tube(V(-.40, 1.62, .68), V(.40, 1.62, .68), .030, f.t["cadre"]); f.tube(V(-.40, .04, 1.12), V(.40, .04, 1.12), .028, f.t["cadre2"]); f.tube(V(0, .04, 1.12), P, .028, f.t["cadre"])
    f.tube(P, e, .026, f.t["cadre"]); k = P - u * .36; [f.disque(k + GA * s * .10, GA, .19, .05, f.t["poids"]) for s in (-s0, s0)]
    [m.tube(h + p.lat * s * .13 + p.dev * .06, e, .011, m.t["coussin"]) for s in (-1, 1)]; taille_(m, p)
    for s in (D, G): g = p.prise[s][0]; x = -1 if s == D else 1; T = m if s == i else f; T.tube(V(x * .40, g[1], .64), V(x * .40, g[1], g[2]), .018, T.t["cadre"]); T.tube(V(x * .40, g[1], g[2]), V(x * .17, g[1], g[2]), .0165, T.t["poids"])
def SC_(b, t, tt): return S(b, t, f_(.17, 0, y=CH + MARCHE_C, g=(-.30, 0, 1)), aD=("m", -.27, 1.29, .43, (-.6, -1, -.2), (0, -1, .1), (0, 0, 1)), tt=tt)
fx("Machine Belt Squat", [SC_((0, H0 + MARCHE_C - .004, -.02), 2, 0), SC_((0, .56, -.30), 24, -12)], M_squat_ceinture, -118, 6, aussi="A thick belt around his hips is linked by a strap to the lever between his feet.")
def M_mollet_ceinture(f, d, m, p, q, E):
    """La colonne devant lui, sa poulie basse ; le câble part de la ceinture ; les orteils sur une marche."""
    h = (p.J[8] + p.J[11]) / 2 + p.dos * .085; P = V(0, .30, .26); K = h + p.dev * .185 + BAS * .03; taille_(m, p); m.tube(h + p.dev * .11, K, .010, m.t["acier"]); c = _course(P, K, E, "c"); m.cable([K, P]); _col(f, P, c, 2.05); f.boite(V(0, .080, .215), GA, HAUT, AVANT, (.30, .074, .115), f.t["cadre2"])
def g_mollet_colonne(c, q):
    p = g_mollets("hanches", False, .16)(c, q); j = [("p", *p.J[10 + 3 * i], (0, 0, 1), tuple((p.J[19 if i == D else 18] - p.J[10 + 3 * i]) / c.pied)) for i in (D, G)]; b = (p.J[8] + p.J[11]) / 2
    return corps(c, tuple(b), 2, *j, *[("m", s * .235, 1.24, .54 - .076, (s * .5, -1, -.4), (-s, 0, 0), (0, .10, 1)) for s in (-1, 1)], cou=.5)
fx("Cable Standing Calf Raise", g_mollet_colonne, M_mollet_ceinture, -112, 4, tenue="Both hands hold the two steel uprights of the column. The cable is clipped to the thick belt around his waist.")
# ---------------------------------------------------------------- lombaires à la machine : assis, un rouleau dans le haut du dos, un autre aux reins
def M_rouleaux(f, d, m, p, q, E):
    b = (p.J[8] + p.J[11]) / 2; siege(f, .445); f.tube(V(0, .05, -.62), V(0, .05, .72), .030, f.t["cadre2"]); [f.tube(V(-.27, .04, z), V(.27, .04, z), .026, f.t["cadre2"]) for z in (-.60, .70)]; A = V(0, .60, -.20); o = b + p.dos * .37 - p.dev * .185
    f.tube(V(0, .05, .60), V(0, .20, .56), .026, f.t["cadre"]); f.tube(V(-.24, .20, .56), V(.24, .20, .56), .024, f.t["coussin"]); f.tube(V(-.20, .62, -.185), V(.20, .62, -.185), .062, f.t["coussin"]); f.tube(V(0, .05, -.30), V(0, .62, -.22), .030, f.t["cadre"])
    for s in (-1, 1): f.tube(b + GA * s * .27, o + GA * s * .27, .022, f.t["cadre"]); f.disque(b + GA * s * .29, GA, .055, .04, f.t["cadre2"], trou=False); f.tube(V(s * .27, .05, -.02), b + GA * s * .27, .026, f.t["cadre2"])
    f.tube(o - GA * .27, o + GA * .27, .022, f.t["cadre"]); f.tube(o - GA * .20, o + GA * .20, .064, f.t["coussin"]); colonne(f, 0, -.72, .26 * q, haut=1.5, pile=(.20, .92))
def LB_(t): return S((0, .55, 0), t, ("p", -.13, .285, .47, (0, 1, .4)), aD=(40, 10, 124, -58, 0), cou=.35)
fx("Lever Back Extension", [LB_(24), LB_(-20)], M_rouleaux, -112, 5)
# ---------------------------------------------------------------- à quatre pattes : la cuisse s'ouvre, puis la jambe se tend sur le côté
fx("Fire Hydrant Kick", [_4p(), _4p(jG=(84, 60, 90, 50)), _4p(jG=(84, 74, 5, 40))], M_support("tapis", z0=-.75, z1=.75), -160, 14, temps=[0, .55, 1], vue="dos", mains="ouvertes", images=33, aussi="One knee lifts out to the side, then that leg straightens out to the side.")
# ---------------------------------------------------------------- repris sur SmartWorkout : curl dos à la poulie, un pied devant ; haussements à la machine ; triceps assis
def BY_(e, f_a): return S((0, H0 - .035, .02), 6, f_(.11, .20), f_(-.11, -.24, g=(.1, 0, 1)), aD=(-8, 9, 12, 0, 0), aG=(e, 4, f_a, 0, 90), tt=-2)
fx("Bayesian Cable Curl", [BY_(-32, 12), BY_(-4, 128)], M_poulie([(-.26, .30, -.85), (.26, .30, -.85)], "etrier", une=G), -58, 4)
def M_haussements(f, d, m, p, q, E):
    """Un cadre bas derrière lui ; de chaque côté un levier chargé d'un disque, qui pivote au fond et finit par une poignée le long de la cuisse."""
    [f.tube(V(s * .44, .035, -.86), V(s * .44, .035, .12), .030, f.t["cadre2"]) for s in (-1, 1)]; f.tube(V(-.44, .035, -.84), V(.44, .035, -.84), .030, f.t["cadre2"]); f.tube(V(-.44, .60, -.80), V(.44, .60, -.80), .026, f.t["cadre"])
    for i, s in sorted(((D, -1), (G, 1)), key=lambda z: z[0] == E["pres"]):
        T = m if i == E["pres"] else f; g, l, a, n = p.prise[i]; T.tube(V(s * .44, .035, -.80), V(s * .44, .68, -.80), .030, T.t["cadre"]); pv = V(s * .44, .62, -.80); k = V(s * .42, g[1] - .02, g[2] - .22); T.tube(pv, k, .024, T.t["cadre"]); T.tube(k, g - AVANT * .075, .020, T.t["cadre"]); T.tube(g - AVANT * .075, g + AVANT * .075, .0165, T.t["poids"])
        T.disque(pv + (k - pv) * .62 + GA * s * .070, GA, .175, .055, T.t["poids"])
fx("Machine Shrugs", [S((0, H0, 0), 3, f_(.13), aD=(3, 11, 3, 0, 0), ep=(-.02, .01)), S((0, H0, 0), 2, f_(.13), aD=(3, 11, 3, 0, 0), ep=(.075, -.01), cou=.2)], M_haussements, -116, 6)
def FH_(e, f_a): return S((0, .50, -.02), -8, PIEDS_, aD=(e, 5, f_a, 0, -90), ep=(.03, 0), tt=6)
fx("Seated Cable Horizontal French Press", [FH_(128, 122), FH_(124, 22)], tout(M_banc(80), M_poulie((0, 1.90, -.92), "barre", demi=.24)), -56, 6, vue="face")
def T1_(f_a): return S((0, .50, 0), 0, PIEDS_, aD=(174, 6, f_a, 0, 0), aG=miroir(HAN), ep=(.03, 0))
fx("One-Arm Overhead Triceps Extension", [T1_(124), T1_(6)], tout(M_banc_plat(.42, -.62, .20, .16), M_halteres(seul=D)), 34, 6, vue="face", aussi="His left hand rests on his hip.")
