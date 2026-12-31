# Du nom anglais d'un exercice du bas du corps à son geste, son matériel et sa vue.
from familles_bas import *
from familles_bas import _angle, _buste, _poignet, _bras_squat, _corps, _course, _vers_oeil, _post
from regles_haut import *
from regles_haut import R, _poteau
from familles import _col
import tirages as TR
ROUGE = (196, 92, 74)
# ---------------------------------------------------------------- matériel du bas
def M_coupe(quoi="haltere"):
    """La charge tenue contre la poitrine."""
    def x(f, d, m, p, q, E):
        a, b = p.prise[D], p.prise[G]; c = (a[0] + b[0]) / 2
        if quoi == "haltere": haltere((c - HAUT * .085, HAUT, GA, AVANT), m, m, .072)
        elif quoi == "haltere-couche": haltere((c + p.dev * .01, p.lat, HAUT, AVANT), m, m, .072)      # couché : en travers, posé sur la poitrine
        elif quoi == "kettle": kettle((c, GA, HAUT, AVANT), m, m, .088, BAS)
        elif quoi == "ballon": m.disque(c + p.dev * .03, _vers_oeil(m), .125, .004, (150, 168, 158), trou=False)
        elif quoi == "sac": m.coussin(c + p.dev * .05 - HAUT * .02, GA, HAUT, p.dev, (.27, .10, .09), (150, 124, 92))
        elif quoi == "pierre": m.disque(c + p.dev * .08, _vers_oeil(m), .19, .004, (142, 136, 132), trou=False)
        elif quoi == "disque": m.disque(c + p.dev * .02, p.dev, .17, .036, m.t["poids"])
    return x
def M_barre_dos(r=.21): return lambda f, d, m, p, q, E: barre_libre(p, E, f, m if f.prof((p.prise[D][0] + p.prise[G][0]) / 2) > f.prof(p.J[1]) + .02 else f, d, ((.545, r), (.592, r)), devant=True)
def M_barre_devant(r=.205, ou="mmd"): return M_barre(r, .545, .70, ou)
def M_barre_coudes(r=.205):
    """La barre dans le creux des coudes (Zercher)."""
    def x(f, d, m, p, q, E): from exos import Pose; k = [(p.J[3 + 3 * i] + p.dev * .06 + HAUT * .05, GA, HAUT, AVANT) for i in (D, G)]; barre_libre(Pose(p.J, p.M, k), E, m, m, d, ((.545, r), (.592, r)))
    return x
def M_caisse(c, t): return M_support("boite", c=c, t=t)
def M_cales(h=.045): return lambda f, d, m, p, q, E: f.boite(V(0, h / 2, -.03), GA, HAUT, AVANT, (.32, h / 2, .075), f.t["cadre2"])
def M_estrade(h=.09, e=.40): return lambda f, d, m, p, q, E: f.boite(V(0, h / 2, .02), GA, HAUT, AVANT, (e, h / 2, .20), f.t["cadre2"])
def M_blocs(z=.12, y=.28): return lambda f, d, m, p, q, E: [f.boite(V(s * .56, y / 2, z), GA, HAUT, AVANT, (.12, y / 2, .20), (206, 178, 134)) for s in (-1, 1)]
def bande_autour(T, a, b, w, r=.072, h=.022, col=ROUGE):
    """Une bande élastique qui fait le tour des deux jambes (centres a et b, axe w) : la moitié qu'on voit, avec sa largeur."""
    w = unit(w); e1 = b - a; e1 = e1 - (e1 @ w) * w; e1 = unit(e1) if np.linalg.norm(e1) > .02 else unit(np.cross(w, [.3, .5, .8])); e2 = np.cross(w, e1); A = [2 * math.pi * k / 60 for k in range(60)]; N = [e1 * math.cos(x) + e2 * math.sin(x) for x in A]; P = [(b if n @ e1 > 1e-6 else a) + n * r for n in N]
    v = [T.prof(p + n * .05) > T.prof(p) for p, n in zip(P, N)]
    if all(v) or not any(v): return
    k0 = next(k for k in range(60) if v[k] and not v[k - 1]); Q = [P[k % 60] for k in range(k0, k0 + 60) if v[k % 60]]; T.forme([T.pt(x + w * h) for x in Q] + [T.pt(x - w * h) for x in Q[::-1]], col)
def M_bande_cuisses(ou="genoux"):
    """La mini-bande : juste au-dessus des genoux, ou aux chevilles."""
    def x(f, d, m, p, q, E): k = 9 if ou == "genoux" else 10; t = .80 if ou == "genoux" else .88; a, b = [p.J[k - 1 + 3 * i] + (p.J[k + 3 * i] - p.J[k - 1 + 3 * i]) * t for i in (D, G)]; w = sum(unit(p.J[k + 3 * i] - p.J[k - 1 + 3 * i]) for i in (D, G)); bande_autour(m, a, b, w if np.linalg.norm(w) > .3 else HAUT, .070 if ou == "genoux" else .048)
    return x
def M_cable_cheville(P0, i=G, bande=False, col=True):
    P0 = np.array(P0, float)
    def x(f, d, m, p, q, E): ch = p.J[10 + 3 * i] + (p.J[9 + 3 * i] - p.J[10 + 3 * i]) * .10; m.tube(ch - unit(p.J[9 + 3 * i] - p.J[10 + 3 * i]) * .025, ch + unit(p.J[9 + 3 * i] - p.J[10 + 3 * i]) * .025, .058, m.t["coussin"], bouts=False); (m.tube(ch, P0, .0075, ROUGE, reflet=False) if bande else m.cable([ch, P0])); (col and not bande) and __import__("familles")._col(f, P0, _course(P0, ch, E, "c"), 2.12); bande and f.tube(V(P0[0], .0, P0[2]), V(P0[0], .5, P0[2]), .03, f.t["cadre"])
    return x
def M_ceinture(P0=(0, .06, .02)): return lambda f, d, m, p, q, E: (lambda h: (m.tube(h + V(-.13, .03, .04), h + V(.13, .03, .04), .024, m.t["coussin"]), m.tube(h + V(0, .0, .06), V(*P0), .008, m.t["acier"]), f.boite(V(0, .06, .02), GA, HAUT, AVANT, (.42, .06, .26), f.t["cadre2"]), f.disque(V(0, .02, -.55), GA, .17, .05, f.t["poids"])))((p.J[8] + p.J[11]) / 2)
def M_montants(haut=1.14):
    """Deux montants fixes que ses mains tiennent."""
    def x(f, d, m, p, q, E):
        for i, s in ((D, -1), (G, 1)): g = p.prise[i][0]; T = m if i == E["pres"] else f; T.tube(V(g[0], .04, g[2]), V(g[0], haut, g[2]), .019, T.t["cadre"])
    return x
def M_levier_squat():
    """La machine à squat à la ceinture : le levier chargé passe entre les pieds, une sangle le relie à la poignée en V."""
    def x(f, d, m, p, q, E):
        a, b = p.prise[D], p.prise[G]; g = (a[0] + b[0]) / 2; k = g + BAS * .13; z = -.02; bout = V(0, max(.10, k[1] - .22), z); piv = V(0, .20, 1.15); u = bout - piv
        f.tube(V(-.34, .04, 1.15), V(.34, .04, 1.15), .030, f.t["cadre2"]); f.tube(V(0, .04, -.30), V(0, .04, 1.15), .030, f.t["cadre2"]); f.tube(V(0, .04, 1.15), piv, .034, f.t["cadre"]); f.tube(piv, bout, .026, f.t["cadre"])
        for s in (-E_s(E), E_s(E)): f.disque(piv + u * .42 + GA * s * .07, GA, .17, .045, f.t["poids"])
        m.tube(k, bout, .013, m.t["coussin"], reflet=False); [m.tube(h + l * .055, k, .0085, m.t["acier"], reflet=False) for h, l, _, _ in (a, b)]; [m.tube(h - l * .06, h + l * .06, .0155, m.t["poids"]) for h, l, _, _ in (a, b)]
    return x
def E_s(E): return 1 if E["pres"] == G else -1
def M_presse(angle, dos_, y, une=None):
    """La presse : le dossier, le chariot sur ses rails, dans la direction de la poussée."""
    def x(f, d, m, p, q, E):
        a = rad(dos_); dos, dev = HAUT * math.sin(a) - AVANT * math.cos(a), HAUT * math.cos(a) + AVANT * math.sin(a); b = V(0, y, 0); u = HAUT * sn(angle) + AVANT * cs(angle); t = HAUT * cs(angle) - AVANT * sn(angle); k = [i for i in (D, G) if une is None or i == une]; ch = np.mean([p.J[10 + 3 * i] for i in k], 0); c = V(0, 0, 0) + ch * np.array([0, 1, 1]) + u * .088 + t * .055; i = E["pres"]; s = 1 if i == G else -1
        bas = .235 if angle > 20 else .20; r0, r1 = b + u * .30 - t * bas, b + u * 1.20 - t * bas
        if angle < 75: f.tube(V(0, .04, -.62 if angle > 20 else -.40), V(0, .04, 1.02 if angle > 20 else 1.30), .032, f.t["cadre2"]); [f.tube(V(-.30, .04, z), V(.30, .04, z), .028, f.t["cadre2"]) for z in (-.60 if angle > 20 else -.38, 1.0 if angle > 20 else 1.28)]; f.tube(V(0, .05, -.10), b - dos * .15 - dev * .02, .028, f.t["cadre"]); f.tube(V(0, .05, -.50 if angle > 20 else -.36), b + dos * .55 - dev * .19, .026, f.t["cadre"])
        f.coussin(b + dos * .36 - dev * .150, GA, dos, dev, (.18, .38, .040)); angle < 75 and f.coussin(b - dos * .125 + dev * .02, GA, dev, dos, (.18, .15, .036))
        for e in (-s, s):
            X = GA * e * .25
            if angle > 75: f.tube(V(e * .36, .0, r0[2]), V(e * .36, 1.55, r0[2]), .026, f.t["cadre"], bouts=False)
            else: f.tube(V(e * .25, .05, r1[2] + .02), r1 + X, .026, f.t["cadre"]); f.tube(r0 + X, r1 + X, .024, f.t["acier"])
        f.disque(c - t * (.22 if angle < 75 else 0) - GA * s * .36 + u * .03, GA if angle < 75 else GA, .15, .05, f.t["poids"]); f.boite(c, GA, t, u, (.29, .215, .018), f.t["cadre"]); f.tube(c - t * (.22 if angle < 75 else 0) - GA * .38 + u * .03, c - t * (.22 if angle < 75 else 0) + GA * .38 + u * .03, .020, f.t["acier"]); f.disque(c - t * (.22 if angle < 75 else 0) + GA * s * .36 + u * .03, GA, .15, .05, f.t["poids"])
        for j in (D, G): g, l, a_, n = p.prise[j]; T = m if j == i else f; T.tube(g - l * .058, g + l * .058, .0165, T.t["poids"]); T.tube(V(g[0] * .72, g[1] - .09, g[2] + .02), g - l * .055, .015, T.t["cadre"])
    return x
def M_presse_verticale(X=.50, z=.24):
    """La presse verticale : il est couché dessous ; la plateforme monte droit, tenue par un chariot entre deux guides, ses disques dehors."""
    def x(f, d, m, p, q, E):
        ch = (p.J[10] + p.J[13]) / 2; b = (p.J[8] + p.J[11]) / 2; y = ch[1] + .095; h = b[1] - .125; k = lambda s: m if (s == 1) == (E["pres"] == G) else f
        guides(f, y + .03, z, z + .13, haut=1.86, X=X); f.tube(V(-X, .05, z + .13), V(X, .05, z + .13), .028, f.t["cadre2"])
        f.tube(V(0, .05, z + .13), V(0, .05, -.86), .030, f.t["cadre2"]); f.tube(V(-.24, .03, -.84), V(.24, .03, -.84), .028, f.t["cadre2"]); [f.tube(V(0, .05, a), V(0, h - .03, a), .026, f.t["cadre"]) for a in (-.10, -.70)]
        f.coussin(V(0, h, -.40), GA, AVANT, HAUT, (.19, .52, .036))
        s = -1 if E["pres"] == G else 1; f.tube(V(s * (X + .15), y + .03, z), V(s * (X + .27), y + .03, z), .018, f.t["acier"]); [f.disque(V(s * (X + o), y + .03, z), GA, .17, .042, f.t["poids"]) for o in (.155, .11)]; f.tube(V(s * X, y + .03, z), V(s * (X + .10), y + .03, z), .018, f.t["acier"], bouts=False)
        f.boite(V(0, y, ch[2] - .06), GA, AVANT, HAUT, (.30, .22, .018), f.t["cadre"]); [f.tube(V(j * .20, y + .03, ch[2] - .20), V(j * .20, y + .03, z), .018, f.t["cadre2"]) for j in (-1, 1)]; f.tube(V(-X, y + .03, z), V(X, y + .03, z), .022, f.t["acier"])
        s = -s; m.tube(V(s * X, y + .03, z), V(s * (X + .12), y + .03, z), .018, f.t["acier"], bouts=False); [m.disque(V(s * (X + o), y + .03, z), GA, .17, .042, f.t["poids"]) for o in (.11, .155)]; m.tube(V(s * (X + .17), y + .03, z), V(s * (X + .27), y + .03, z), .018, f.t["acier"])
        for j in (D, G): g, l, a_, n = p.prise[j]; T = k(-1 if j == D else 1); T.tube(g - l * .058, g + l * .058, .0165, T.t["poids"]); f.tube(V(g[0] * .55, h - .02, g[2]), g - l * .055, .015, f.t["cadre"])
    return x
def g_presse_jambes(angle=47, dos_=38, y=.44, e=.17, une=None, mollets=False, fond=.47):
    def g(c, q):
        a = rad(dos_); dos, dev = HAUT * math.sin(a) - AVANT * math.cos(a), HAUT * math.cos(a) + AVANT * math.sin(a); b = V(0, y, 0); u = HAUT * sn(angle) + AVANT * cs(angle); t = HAUT * cs(angle) - AVANT * sn(angle); k = [b + u * (mel(fond, .845, q) if not mollets else mel(.835, .845 + .0, q)) + t * mel(.03, 0, q) + X * e for X in COTE]; pt = [unit(t * .97 + X * .2) * c.pied + u * c.cheville * .75 for X in COTE]
        if mollets: f = mel(-14, 38, q); pt = [(t * cs(f) + u * sn(f)) * c.pied + u * c.cheville * .55 for X in COTE]; k = [b + u * .845 + X * e for X in COTE]
        if une is not None: j = 1 - une; k[j] = b + COTE[j] * .14 + AVANT * .30 + (HAUT * (.085 - y) if angle < 60 else HAUT * -.02) + AVANT * .12; pt[j] = unit(AVANT * .97) * c.pied - HAUT * c.cheville * .75
        return figure(c, b, dos, dev, k, [unit(-AVANT * .75 + HAUT * .8 + X * (.28 + max(0, e - .2) * 2)) if une is None or i == une else HAUT + AVANT * .4 for i, X in enumerate(COTE)], [V(X[0] * .285, y - .01, .045) for X in COTE], [X * .55 - AVANT * .8 for X in COTE], [-X * .9 + BAS * .3 for X in COTE], pointes=pt, doigts=(unit(AVANT + BAS * .5),) * 2, tete=rad(10), cou=.35)
    return g
def g_hack(angle=-32, devant=False, tenue="poignees", talons=0.):
    """Squat à la machine inclinée : le dos glisse le long des rails."""
    base = g_squat(tenue, .17, 1.05, 0, .22 if not devant else .10)
    def g(c, q): p = base(c, q); b = (p.J[8] + p.J[11]) / 2; dz = b[2] + .02; from exos import Pose; p.J[[9, 12]] = p.J[[9, 12]]; return tourner(p, GA, angle if not devant else -angle, V(0, .085, 0))
    return g
def M_hack(angle=-32, devant=False):
    def x(f, d, m, p, q, E):
        nu = p.J[1]; b = (p.J[8] + p.J[11]) / 2; a0 = rad(angle if not devant else -angle); dos, dev = V(0, math.cos(a0), math.sin(a0)), V(0, -math.sin(a0), math.cos(a0)); s = -1 if not devant else 1; c = b + dos * .30 + dev * s * .155; pl = (p.J[10] + p.J[13]) / 2 - dos * .10 + dev * .06; f.boite(pl, GA, dev, dos, (.32, .20, .016), f.t["cadre2"])
        for e in (-1, 1): r = GA * e * .30; f.tube(pl + r + dev * s * .24 - dos * .05, pl + r + dev * s * .24 + dos * 1.95, .026, f.t["acier"])
        h = pl + dev * s * .24 + dos * 1.95; [f.tube(V(e * .30, .02, h[2] + (-.05 if not devant else .05)), h + GA * e * .30, .028, f.t["cadre"]) for e in (-1, 1)]; f.tube(V(-.30, .03, pl[2]), V(-.30, .03, h[2]), .028, f.t["cadre2"]); f.tube(V(.30, .03, pl[2]), V(.30, .03, h[2]), .028, f.t["cadre2"])
        f.coussin(c, GA, dos, dev, (.17, .36, .038)); [(m if (e == 1) == (E["pres"] == G) else f).coussin(nu + GA * e * .15 + dos * .085, GA, dev, dos, (.055, .075, .032)) for e in (-1, 1)]; [f.disque(c + GA * e * .36 - dos * .1, GA, .16, .05, f.t["poids"]) for e in (-1, 1)]
        for j, e in ((D, -1), (G, 1)): g, l, a_, n = p.prise[j]; T = m if j == E["pres"] else f; T.tube(nu + GA * e * .20 + dos * .085, g + l * .05, .014, T.t["cadre"]); T.tube(g - l * .058, g + l * .058, .0165, T.t["poids"])
    return x

SQ = (38, 5)
@regle(r"stretch|pose\b|couch|cat cow|rock(er|ing)?\b(?!.*calf)|fold|opener|clam$|flow", None)
def _(l, n): return None
# ---------------------------------------------------------------- squats
@regle(r"hack squat|v-squat|pendulum squat", "quadriceps fessiers mollets")
def _(l, n):
    if "calf" in n: return None
    if l[5] == "barre": return g_squat("cotes", .17, 1.0, 16, .12, talons=.045), tout(M_cales(), _hack_barre()), -50, 6, {}      # de face, comme SmartWorkout : les cuisses se voient, la barre passe derrière
    if "smith" in n: return g_squat("dos", .16, 1.0, 6, .02), tout(M_smith(), M_barre_dos()), *SQ, {}
    r = "reverse" in n; return g_hack(devant=r), M_hack(devant=r), -56, 5, {}
def _hack_barre(): return lambda f, d, m, p, q, E: barre_libre(__import__("exos").Pose(p.J, p.M, [(p.prise[i][0] * np.array([1, 1, 0]) + V(0, 0, -.16), *p.prise[i][1:]) for i in (D, G)]), E, m, m, d, ((.545, .205), (.592, .205)))
@regle(r"pistol|shrimp|skater squat|patrick step|poliquin step|peterson", "quadriceps")
def _(l, n):
    if "jump" in n: return None
    if "patrick" in n or "poliquin" in n: return g_une_jambe("boite", "hanches", 1.25, .18), M_caisse((.12, .09, .02), (.18, .085, .20)), -52, 5, {}
    box = "box" in n; t = "tendus" if "weighted" not in n else "coupe"; ty = "crevette" if "shrimp" in n else "patineur" if "skater" in n else "pistolet"; mat = [M_support("banc", y=.42, z=-.42, l=.36) if box else None, M_coupe("kettle") if "weighted" in n else None, M_sangles(2.3, 1.05, .10) if "assisted" in n else None]
    if "assisted" in n: t = "sangles"
    return g_une_jambe(ty, t if ty != "crevette" else "tendus", (.42 if ty == "pistolet" else .68 if ty == "patineur" else .97) if not box else .98 if ty == "pistolet" else .9), tout(*mat), -58, 5, {}
@regle(r"sissy", None)
def _(l, n): return g_sissy("croises" if "weighted" in n else "hanches"), M_coupe("disque") if "weighted" in n else None, -66, 4, {}
@regle(r"wall sit|chair pose", "quadriceps")
def _(l, n):
    if "smith" in n: return g_squat("dos", .16, 1.0, 4, .0), tout(M_smith(), M_barre_dos()), *SQ, {}
    if "chair pose" in n: return g_tenue(S((0, .625, -.235), 31, ("p", -.075, .085, 0, (-.05, 0, 1)), aD=(166, 6, 4, 0, -90), cou=.35)), None, -62, 4, {}
    g0 = g_squat("croises", .15, 1.0, 0, 0, mur=.44); return (lambda c, q: g0(c, .985 + .015 * q)), M_support("mur", z=-.18), -58, 5, {}
@regle(r"sit-to-stand|^chair squat$", None)
def _(l, n): return (lambda c, q: g_squat("croises", .16, 1.02, 34, .36)(c, 1 - q)), M_support("banc", y=.42, z=-.42, l=.30), -58, 5, {}
@regle(r"cossack|lateral lunge|side lunge|side split squat|plyo side", "quadriceps adducteurs fessiers")
def _(l, n):
    e = l[5]; co = "cossack" in n or "split" in n; t = "dos" if e == "barre" else "coupe" if e == "haltere" and "side" not in n or "weighted" in n else "entre" if e == "haltere" else "croises"
    return g_laterale(t, not co, .52, .98 if not co else 1.0), M_barre_dos() if e == "barre" else M_coupe() if t == "coupe" else M_halteres() if e == "haltere" else None, 16, 6, {}
def M_banc_marche(h=.42, z=.36):
    """Un banc plat posé en travers, devant lui."""
    return lambda f, d, m, p, q, E: ([(f.tube(V(s * .36, .035, z - .17), V(s * .36, .035, z + .17), .026, f.t["cadre2"]), f.tube(V(s * .36, .04, z), V(s * .36, h - .08, z), .028, f.t["cadre"])) for s in (-1, 1)], f.coussin(V(0, h - .042, z), GA, AVANT, HAUT, (.52, .150, .040)))
@regle(r"step[- ]?ups?\b|step up|monte", None)
def _(l, n):
    e = l[5]; t = "dos" if e == "barre" else "cotes" if e in ("haltere", "poulie", "kettlebell") else "hanches"; h = .42; sa = "jump" in n; co = "lateral" in n
    mat = [M_caisse((0 if not co else .30, h / 2, .36 if not co else 0), (.30 if not co else .20, h / 2 - .006, .22)) if co or sa or re.search("box|poliquin", n) else M_banc_marche(h, .36), M_barre_dos() if e == "barre" else M_halteres(True) if e == "haltere" else M_poulie([(-.3, .15, .95), (.3, .15, .95)], "etrier") if e == "poulie" else None]
    return g_monte(t, h, "knee" in n or sa, co), tout(*mat), -54 if not co else 22, 5, {}
@regle(r"bulgarian|rear foot", "quadriceps fessiers")
def _(l, n):
    if "stretch" in n: return None
    e = l[5]; t = "dos" if e == "barre" or "smith" in n else "cotes" if e in ("haltere", "kettlebell") else "hanches"
    if "bag" in n: return g_fente("avant", "epaules"), M_coupe("sac"), -58, 5, {}
    sa = "jump" in n; g = g_fente("bulgare", t); g_ = (lambda c, q: tourner(g(c, 1 - q), HAUT, 0, V(0, 0, 0))) if sa else g
    return g_, tout(mt.fente_bulgare, M_smith() if "smith" in n else None, M_barre_dos() if t == "dos" else M_halteres(True) if e == "haltere" else M_kettles(cache=True) if e == "kettlebell" else None), -58, 5, {}
@regle(r"lunges?\b|split squat", "quadriceps fessiers cardio ischios")
def _(l, n):
    if re.search("stretch|crescent|low lunge|revolved|with twist$|twist", n) and not re.search("kettlebell rotational|with twist", n): return None
    e = l[5]; smith = "smith" in n; ov = "overhead" in n; gob = "goblet" in n or e == "autre"; t = "au-dessus" if ov else "coupe" if gob else "dos" if e == "barre" or smith else "cotes" if e in ("haltere", "kettlebell") else "hanches"; pr = "press" in n
    ty = "croisee" if "curtsy" in n else "arriere" if re.search("rear|reverse|off step", n) else "statique" if "split" in n else "avant"; h = .15 if re.search("elevated|on step|off step", n) else 0.; sa = .3 if re.search("jump|plyo", n) else 0.; tw = 55 if re.search("twist|rotational", n) else 0
    if tw: t = "coupe"
    if pr: t = "epaules"
    if e == "machine" and not smith: return None
    mat = [M_smith() if smith else None, M_support("tapis", z0=-.80, z1=.78) if h else None, (M_caisse((.10, h / 2, .38), (.22, h / 2, .20)) if h else None), M_barre_dos() if t == "dos" else M_barre_haut() if ov and e == "barre" else M_halteres() if ov else M_coupe("sac" if "sandbag" in n else "kettle" if e == "kettlebell" else "haltere") if t == "coupe" and e != "poids_corps" else M_halteres(True) if e == "haltere" else M_kettles(cache=True) if e == "kettlebell" and not pr else M_kettles(None, lambda p, q, k: -p.prise[k][3] * .8 + BAS * .55) if pr else M_sangles(2.3, 1.0, .10) if "trx" in n else None]
    if "trx" in n: return g_fente("bulgare", "hanches"), (lambda f, d, m, p, q, E: [m.tube(V(0, 2.3, -.5), p.J[10] + V(s * .05, .02, -.05), .0065, (196, 156, 60), reflet=False) for s in (-1, 1)]), -58, 5, {}
    return g_fente(ty, t, h, 0, sa, tw, fin=(30, 0.) if smith and ty == "arriere" else None), tout(*mat), -58, 5, {}
def M_barre_haut(r=.165): return M_barre(r, .60, .74, "mmd")
@regle(r"thruster|wall ball", None)
def _(l, n):
    e = l[5]; bal = "wall ball" in n; t0 = "devant-barre" if e == "barre" else "epaules" if e in ("haltere", "kettlebell") else "coupe"
    def g(c, q):
        if q < .5: return g_squat(t0, .19, .96, 26, .20)(c, 1 - q * 2)
        p = q * 2 - 1; return g_epaules("large", "barre" if e == "barre" else "kettle" if e == "kettlebell" else "neutre", .27)(c, p)
    if bal: return (lambda c, q: g_squat("coupe", .19, .96, 26, .20)(c, 1 - q * 2) if q < .5 else g_leve("debout:0", (.05, -.30, .55), (.02, .98, .18), (-1, 0, 0), (-1, 0, 0), l=mel(.62, .97, q * 2 - 1), monde=True, m=.11)(c, q * 2 - 1)), tout(M_support("mur", z=.95), (lambda f, d, m, p, q, E: m.disque((p.prise[D][0] + p.prise[G][0]) / 2 + p.dev * .04, _vers_oeil(m), .155, .004, (150, 168, 158), trou=False))), -62, 4, {}
    return g, M_barre_haut() if e == "barre" else M_halteres() if e == "haltere" else M_kettles(None, lambda p, q, k: -p.prise[k][3] * .8 + BAS * .55), -40, 4, dict(images=33)
@regle(r"squat", None)
def _(l, n):
    e = l[5]; k = dict(e=.19, fond=.96); mat = []; tour, pl = SQ
    if re.search("thrust$|jack|atlas|calf|deadlift", n): return None
    sumo = re.search("sumo|plate pinch|stepbox", n); av = re.search("front squat|clean squat|bench front", n); t = "dos" if e in ("barre", "machine") else "coupe" if "goblet" in n or e in ("kettlebell",) else "cotes" if e == "haltere" else "tendus"
    if av: t = "devant-barre" if e in ("barre", "machine") else "epaules"
    if "overhead" in n: t = "au-dessus"; k.update(e=.24)
    if "zercher" in n: t = "zercher"
    if "landmine" in n: t = "coupe"
    if "safety" in n: t = "poignees"
    if e == "autre" and "sissy" not in n: t = "coupe" if "plate" in n else "croises"
    if e == "elastique" or e == "poulie": t = "epaules" if e == "elastique" else "coupe"
    if "belt" in n: t = "montants"
    if re.search("trx|suspension", n): t = "sangles"
    if "jefferson" in n: return g_souleve(.30, .05, .60, -.08, 14, (.02, .02), 1.0, "neutre"), (lambda f, d, m, p, q, E: (lambda c: barre_libre(__import__("exos").Pose(p.J, p.M, [(c + V(0, 0, -.12), AVANT, BAS, GA), (c + V(0, 0, .12), AVANT, BAS, GA)]), E, m, m, d, ((.50, .205), (.546, .205)), .66))((p.prise[D][0] + p.prise[G][0]) / 2)), 40, 5, {}
    if "kneeling" in n: return g_squat_genoux("jump" in n), tout(M_smith() if "smith" in n else None, M_barre_dos()) if e in ("barre", "machine") else None, -48 if e in ("barre", "machine") else -58, 5, {}
    if sumo: k.update(e=.36, fond=1.0, pointes=1.0); t = "entre" if e in ("haltere", "kettlebell") or "stepbox" in n else t; k.update(penche=20, recul=.14)
    if "wide" in n: k.update(e=.32, pointes=.8)
    if "narrow" in n or "cyclist" in n: k.update(e=.10, pointes=.2)
    if re.search("cyclist|heel-elevated", n): k.update(talons=.055, penche=22, recul=.12); mat.append(M_cales(.055))
    if re.search("full|deep|hindu|high-bar", n): k.update(fond=.70 if "high" not in n else .82)
    if re.search("half squat|quarter|pin squat|pin front|anderson", n): k.update(fond=1.35 if "half" in n else 1.0)
    if "lowbar" in n or "low bar" in n: k.update(penche=46, recul=.30)
    if t in ("devant-barre", "coupe", "au-dessus", "zercher", "epaules", "poignees"): k.setdefault("penche", 24 if t != "zercher" else 32); k.setdefault("recul", .20)
    if t == "tendus" and e == "poids_corps": k.setdefault("penche", 34)
    if re.search(r"\bbox\b|bench$|to a? ?bench|squat to|bench front", n): mat.append(M_support("banc", y=.40, z=-.44, l=.34)); k.update(fond=1.0, recul=.36, penche=38)
    if re.search(r"\bpins?\b|anderson", n): mat.append("cage")
    if "jump" in n or n == "dumbbell jump": k.update(saut=.26, fond=1.12); t = "tendus" if e == "poids_corps" else t
    if "wall" in n: mat += [M_support("mur", z=-.46), lambda f, d, m, p, q, E: f.disque((p.J[8] + p.J[11]) / 2 + V(0, .20, -.27), _vers_oeil(f), .19, .004, (150, 168, 158), trou=False)]; k.update(penche=2, recul=.02, fond=1.0)
    if "stepbox" in n: mat += [lambda f, d, m, p, q, E: [f.boite(V(s * .36, .09, .03), GA, HAUT, AVANT, (.12, .09, .20), f.t["cadre2"]) for s in (-1, 1)]]; k.update(talons=.18)
    if "band" in n and e == "barre": mat.append(M_bandes_barre())
    if "chain" in n: mat.append(M_chaines())
    smith = "smith" in n; smith and mat.append(M_smith())
    ch = {"dos": M_barre_dos(), "devant-barre": M_barre_devant(), "au-dessus": M_barre_haut(.205) if e != "haltere" else M_halteres(), "zercher": M_barre_coudes(), "coupe": M_coupe("kettle" if e == "kettlebell" else "disque" if e == "autre" else "haltere"), "cotes": M_halteres(True), "entre": M_charge_entre(e), "epaules": M_halteres() if e == "haltere" else M_kettles(None, lambda p, q, k_: -p.prise[k_][3] * .8 + BAS * .55) if e == "kettlebell" else M_bande(sous=True), "sangles": M_sangles(2.3, 1.05, .10)}.get(t)
    if t in ("poignees", "montants"): ch = tout(M_ceinture(), M_montants()) if "belt" in n else _barre_securite()
    if "landmine" in n: ch = M_landmine((0, .04, 1.55), .06)
    if e == "poulie": ch = M_poulie((0, .14, .95), "v")
    if e == "poids_corps" and t not in ("sangles", "zercher"): ch = M_coupe() if "goblet" in n else None
    if "trap bar" in n: return g_souleve(.17, .33, .62, -.22, 38, (.02, .02), .3, "neutre") if "jump" not in n else (lambda c, q: g_souleve(.17, .33, .62, -.22, 38, (.02, .02), .3, "neutre")(c, q)), M_trap(), 38, 6, {}
    g = g_squat(t, **k); mat = [M_cage_sous(g) if x == "cage" else x for x in mat]; return (g if n != "zercher squat hold" else lambda c, q: g(c, .94 + .06 * q)), tout(*mat, ch), tour, pl, {}
def _barre_securite(): return lambda f, d, m, p, q, E: (lambda c: (barre_libre(__import__("exos").Pose(p.J, p.M, [(c + GA * s * .2, GA, HAUT, AVANT) for s in (-1, 1)]), E, f, f, m, ((.545, .21), (.592, .21))), [m.tube(c + GA * s * .13, p.prise[D if s < 0 else G][0], .020, m.t["coussin"]) for s in (-1, 1)]))(p.J[1] + p.dos * .045 - p.dev * .085)
def M_charge_entre(e):
    def x(f, d, m, p, q, E):
        a, b = p.prise[D], p.prise[G]; c = (a[0] + b[0]) / 2
        if e == "kettlebell": kettle((c, GA, BAS, AVANT), m, m, .10)
        elif e == "haltere": haltere((c - HAUT * .12, HAUT, GA, AVANT), m, m, .075)
        elif e == "barre": barre_libre(p, E, m, m, d, ((.530, .205), (.576, .205)), .68)
    return x
def g_squat_genoux(saut=False):
    def g(c, q):
        dos, dev = _buste(mel(4, 32, q)); y = .055; k = [V(X[0] * .16, y, 0) for X in COTE]; ch = [V(X[0] * .16, .06, -c.tibia * .995) for X in COTE]; a = rad(mel(3, 63, q)); b = V(0, y + c.femur * math.cos(a) * 1.0, -c.femur * math.sin(a)); po, co, pa, do = _bras_squat(c, b, dos, dev, "dos"); p = figure(c, b, dos, dev, ch, [AVANT + BAS] * 2, po, co, pa, pointes=[unit(-AVANT + BAS * .1) * c.pied] * 2, doigts=do, cou=.7); return p
    return g

# ---------------------------------------------------------------- soulevés, charnières
SO = (-38, 8); SUMO = (-30, 8); DEVANT = dict(vue="face", muscles={"quadriceps": 1, "adductors": 0, "forearm": 0})      # de face, comme SmartWorkout : on voit les deux mains sur la barre, devant les tibias
@regle(r"jefferson curl", None)
def _(l, n): return g_charniere(112, .02, .16, m=.10, zb=(.12, .16)), tout(M_caisse((0, .10, .02), (.36, .10, .22)) if False else None, M_halteres()), *SO, {}
@regle(r"good morning|hip hinge", None)
def _(l, n):
    e = l[5]; s = "seated" in n; t = "dos" if e in ("barre", "machine") else "croises" if e in ("haltere", "poulie") else "hanches"
    if s: return g_poses(S((0, .50, 0), -2, ("p", -.24, .085, .40, (0, 1, .5)), aD=("m", -.40, 1.02, -.12, (-.2, -1, -.2), (0, 0, 1), (0, 1, 0))), S((0, .50, 0), 58, ("p", -.24, .085, .40, (0, 1, .5)), aD=("m", -.40, .84, .42, (-.2, -1, -.6), (0, -.8, .5), (0, .5, .8)))), tout(M_banc_plat(.42, -.28, .26, .17), M_barre_dos()), -136, 7, {}
    return g_charniere(72, .06, .28, tenue=t), tout(M_smith() if "smith" in n else None, M_barre_dos() if t == "dos" else M_coupe() if e == "haltere" else M_bande_nuque() if e == "elastique" else M_barre_dos_poulie((0, .16, -.80)) if e == "poulie" else None), -136 if t == "dos" else SO[0], SO[1], {}      # de profil, le disque cacherait la tête
def M_barre_dos_poulie(P0):
    P0 = np.array(P0, float)
    def x(f, d, m, p, q, E): c = p.J[1] - p.dev * .105 - p.dos * .01; m.tube(c - p.lat * .32, c + p.lat * .32, .0165, m.t["poids"]); m.disque(c - p.dev * .02, GA, .016, .014, m.t["acier"], trou=False); k = _course(P0, c, E, "c"); _col(f, P0, k, 2.12); m.cable([c - p.dev * .02, P0])
    return x
def M_bande_nuque():
    """L'élastique part de sous les pieds, monte devant, passe sur les épaules et derrière la nuque."""
    def x(f, d, m, p, q, E):
        for i, s in ((D, -1), (G, 1)): a = p.J[1] - p.dos * .01 + p.dev * .115 + GA * s * .10; b = p.J[1] + p.dos * .070 + GA * s * .090; c = p.J[1] + p.dos * .035 - p.dev * .125; m.tube(p.J[10 + 3 * i] + V(0, -.07, .12), a, .0085, ROUGE, reflet=False); m.tube(a, b, .0085, ROUGE, reflet=False); m.tube(b, c + GA * s * .02, .0085, ROUGE, reflet=False)
    return x
@regle(r"pull[- ]through", None)
def _(l, n):
    if "plank" in n: return None
    def g(c, q): return g_balance(-.0)(c, 0) if False else _tire_entre(c, q)
    return g, M_poulie((0, .20, -.95), "corde"), -112, 6, {}
def _tire_entre(c, q):
    dos, dev = _buste(mel(66, 0, q)); e = .20; h = c.cheville + math.sqrt((c.tibia + c.femur - .006) ** 2 - (e - c.hanche) ** 2); b = V(0, mel(h - .09, h, q), mel(-.27, 0, q)); S_ = dict(bassin=b, dos=dos, dev=dev, chev=[V(X[0] * e, c.cheville, 0) for X in COTE], genoux=[unit(AVANT + X * .3) for X in COTE]); th = mel(-24, 16, q)
    def f(i, X, ep): u = unit(BAS * cs(th) + AVANT * sn(th)); w = ep + u * L_(c) * .985; w[0] = X[0] * .07; return w, X * .7, -X, None
    return mains(c, S_, f, cou=.45)
@regle(r"swing", "ischios fessiers")
def _(l, n):
    if re.search("leg swing|side leg", n): return None
    u = G if une_(n) else None; am = "american" in n; return g_balance(.95 if am else .0, u), M_kettles(u) if u is not None else M_kettle_deux() if l[5] == "kettlebell" else M_haltere_deux(), -114, 6, {}
@regle(r"romanian|stiff[- ]leg|straight[- ]leg deadlift|kickstand|b stance|single[- ]leg.*deadlift|single leg dumbbell deadlift", None)
def _(l, n):
    e = l[5]; st = re.search("stiff|straight", n); une = re.search("single", n); ks = re.search("kickstand|b stance", n); k = dict(p1=84 if st else 70, plie=.03 if st else .085, recul=.20 if st else .29)
    if "sumo" in n: k.update(e=.34, m=.16)
    if une or ks: k.update(une=bool(une), appui=bool(ks), p1=76)
    if e in ("haltere", "kettlebell"): k.update(m=.200 if e == "haltere" else .165, zb=(.165, .155))      # tenus devant les cuisses, paumes vers soi
    if e == "poids_corps": k.update(tenue="hanches" if une else "barre")
    sol = .12 if "deficit" in n else 0.; k["sol"] = sol
    ch = M_barre(.205, .53, .68, "ffd") if e in ("barre",) or "smith" in n else M_halteres() if e == "haltere" else M_kettles() if e == "kettlebell" else M_poulie((0, .16, .90), "barre", demi=.28) if e == "poulie" else M_bande(sous=True) if e == "elastique" else M_levier_squat() if e == "machine" else None
    if "landmine" in n: ch = M_landmine((0, .04, 1.45), .06); k.update(m=.045, tenue="halt", zb=(.17, .20))
    if n == "sumo romanian deadlift": ch = M_barre(.205, .53, .68, "ffd")
    return g_charniere(**k), tout(M_smith() if "smith" in n else None, M_estrade(sol) if sol else None, ch), *(SUMO if "sumo" in n else SO), {}
@regle(r"deadlift|rack pull|clean pull|snatch pull|dead clean pull|suitcase deadlift", None)
def _(l, n):
    e = l[5]; k = {}; mat = []; ch = M_barre(.205, .53, .68, "ffd")
    if re.search("clean|snatch", n) and "grip" not in n and "pull" not in n: pass
    if "sumo" in n: k.update(e=.40, m=.14, pointes=.9, kz=(.110, .040, .015), kx=.94, ep=.02)
    if "snatch" in n: k.update(m=.44, ep=.03)
    if "rack pull" in n or "from blocks" in n: k.update(yb=.43, kz=(.055, .038, .012)); mat.append(M_blocs())
    if "deficit" in n: k.update(sol=.09); mat.append(M_estrade(.09))
    if e in ("haltere", "kettlebell"):
        k.update(m=.285 if "sumo" not in n else .05, prise="neutre", zb=(.05, .03) if "sumo" not in n else (.06, .13), yb=.27 if "sumo" not in n else .36, kz=(.150, .060, .012) if "sumo" not in n else (.10, .05, .015), ep=.05); ch = M_halteres(True) if e == "haltere" and "sumo" not in n else M_charge_entre(e)
        if e == "kettlebell": k.update(m=.05, e=.22 if "sumo" not in n else .40, zb=(.05, .14), yb=.36)
        if "suitcase" in n: k.update(m=.285)
    if e == "poulie": ch = M_poulie((0, .14, .80), "barre", demi=.28)
    if e == "elastique": ch = M_bande(sous=True); k.update(m=.285, prise="neutre", zb=(.05, .03), yb=.27, ep=.05)
    if "trap" in n: return g_souleve(.17, .33, .62, -.22, 38, (.02, .02), .3, "neutre"), M_trap(), -38, 7, DEVANT
    if "band" in n and e == "barre": mat.append(M_bandes_barre(.62, "reverse" not in n))
    if "chain" in n: mat.append(M_chaines(.60))
    if e == "haltere" and "sumo" in n: k.update(m=.115); ch = M_halteres()
    return g_tire(**k), tout(*mat, ch), *(SUMO if "sumo" in n else SO), dict(vignette=11, **DEVANT)
# ---------------------------------------------------------------- machines à jambes
@regle(r"leg press|vertical leg press|donkey calf|calf (leg )?press", None)
def _(l, n):
    cal = "calf" in n; u = G if re.search("single|one", n) else None
    if "donkey" in n: return None
    if "smith" in n: return g_presse_jambes(90, 6, .13, .15, None, cal, .50), tout(M_support("tapis", z0=-1.0, z1=.40), lambda f, d, m, p, q, E: (lambda y, z: (guides(f, y, z, z + .13), barre_guidee(m, f, E, y, z)))(p.J[10][1] + .10, p.J[10][2])), -122, 12, dict(allonge=True, vue="face")
    if "vertical" in n: return g_presse_jambes(90, 6, .30, .15, None, cal, .50), M_presse_verticale(), -122, 12, dict(allonge=True, vue="face")
    h = "horizontal" in n; e = .30 if "wide" in n else .09 if "narrow" in n else .17; a, d_, y = (16, 44, .47) if h else (47, 38, .44); return g_presse_jambes(a, d_, y, e, u, cal), M_presse(a, d_, y, u), -66, 8, dict(vue="dos", ) if False else {}
@regle(r"leg extension|terminal knee", None)
def _(l, n):
    u = G if re.search("single", n) else None
    if "terminal" in n: return g_poses(S((0, .915, 0), 4, ("p", -.12, .085, -.10), ("p", .12, .085, .04), aD=(3, 6, 8)), S((0, .932, 0), 2, ("p", -.12, .085, -.10), ("p", .12, .085, .04), aD=(3, 6, 8))) if False else _tke(), (lambda f, d, m, p, q, E: (m.tube(V(0, .50, .95), p.J[12] + V(0, .02, -.07), .0085, ROUGE if l[5] == "elastique" else (203, 193, 177), reflet=False), f.tube(V(0, 0, .97), V(0, 1.9, .97), .034, f.t["cadre"]))), -66, 4, {}
    if l[5] == "haltere": return X_.extension_jambes, tout(M_banc_plat(.51, -.32, .34, .17), lambda f, d, m, p, q, E: haltere(((p.J[10] + p.J[13]) / 2 + V(0, -.02, .06), GA, AVANT, HAUT), m, m, .07)), -58, 6, {}
    g = (lambda c, q: _une_machine(c, mel(-8, 86, q), -8)) if u is not None else X_.extension_jambes; return g, mt.extension_jambes if u is None else _ext_une(), -58, 6, {}
def _tke():
    def g(c, q): h = c.cheville + c.tibia + c.femur; b = V(0, h - mel(.05, .004, q), 0); dos, dev = _buste(3); return figure(c, b, dos, dev, [V(-.11, c.cheville, 0), V(.11, c.cheville, 0)], [AVANT, AVANT], *_bras_squat(c, b, dos, dev, "hanches")[:3], doigts=_bras_squat(c, b, dos, dev, "hanches")[3], cou=.6)
    return g
def _une_machine(c, th, autre):
    a, b = X_._assis_machine(c, th), X_._assis_machine(c, autre); a.J[[8, 9, 10, 19]] = b.J[[8, 9, 10, 19]]; return a
def _ext_une():
    def x(f, d, m, p, q, E): from exos import Pose; J = p.J.copy(); J[[8, 9, 10]] = J[[11, 12, 13]] * np.array([-1, 1, 1]); mt.extension_jambes(f, d, m, Pose(J, p.M, p.prise), q, E)
    return x
@regle(r"leg curl|lying curl$|hamstring curl|nordic|glute-ham|ham raise", None)
def _(l, n):
    e = l[5]; u = G if re.search("single", n) else None
    if "nordic" in n and "reverse" not in n: return g_nordique(), tout(M_support("tapis", z0=-.70, z1=1.3), lambda f, d, m, p, q, E: m.tube((p.J[10] + p.J[13]) / 2 + V(-.24, .10, 0), (p.J[10] + p.J[13]) / 2 + V(.24, .10, 0), .042, m.t["coussin"])), -108, 10, {}
    if "reverse nordic" in n: return g_nordique(True), tout(M_support("tapis", z0=-.70, z1=.6), M_coupe("disque") if "weighted" in n else None), -62, 11, {}
    if "glute-ham" in n: return g_nordique(ghd=True), tout(M_ghd(), (lambda f, d, m, p, q, E: [m.tube(V(s * .10, .08, .30), p.J[1] + p.dos * .02 + p.dev * .10 + GA * s * .09, .0085, ROUGE, reflet=False) for s in (-1, 1)]) if "band" in n else None), -108, 4, {}
    if re.search("ball|sliding|ring|suspension|stability", n): b = "ball" in n; y = .30 if b else .08 if "slid" in n else .30; return g_pont_curl(y), tout(M_support("tapis", z0=-.95, z1=.95), (lambda f, d, m, p, q, E: f.disque(V(0, .20, (p.J[10][2] + p.J[13][2]) / 2 - .02), _vers_oeil(f), .20, .004, (150, 168, 158), trou=False)) if b else (lambda f, d, m, p, q, E: [m.tube(p.J[10 + 3 * i] + V(0, -.03, 0), V(s * .1, 1.9, .80), .0065, (196, 156, 60), reflet=False) for i, s in ((D, -1), (G, 1))]) if "slid" not in n else (lambda f, d, m, p, q, E: [m.boite(p.J[10 + 3 * i] + V(0, -.06, .0), GA, HAUT, AVANT, (.07, .010, .09), ROUGE) for i in (D, G)])), -104, 6, {}
    if "seated" in n: 
        if e == "elastique": return X_.curl_jambes_assis, tout(M_banc_plat(.51, -.32, .34, .17), lambda f, d, m, p, q, E: [m.tube(p.J[10 + 3 * i], V(0, .55, 1.25), .0075, ROUGE, reflet=False) for i in (D, G)]), -104, 4, {}
        return (X_.curl_jambes_assis if u is None else (lambda c, q: _une_machine_c(c, q))), mt.curl_jambes if u is None else _curl_une(), -104, 4, {}
    if "standing" in n or e == "poulie": return g_curl_debout(), tout(M_cable_cheville((.12, .16, .85), G, e == "elastique") if "under foot" not in n else (lambda f, d, m, p, q, E: m.tube(p.J[10] + V(.02, -.07, .05), p.J[13], .0085, ROUGE, reflet=False)), M_rampe(1.05)) if e in ("poulie", "elastique") else M_curl_debout(), -108, 5, {}
    g = g_poses(S((0, .665, 0), 90, (0, 3, 6, 40), aD=("m", -.245, .235, .50, (-1, .1, -.3), (1, 0, 0), (0, -1, 0)), tt=-12), S((0, .675, 0), 90, (0, 3, 112 if u is None else 6, 10), (0, 3, 112, 10), aD=("m", -.245, .235, .50, (-1, .1, -.3), (1, 0, 0), (0, -1, 0)), tt=-12))
    return g, M_curl_couche(e), -106, 8, {}
def _curl_une():
    def x(f, d, m, p, q, E): from exos import Pose; J = p.J.copy(); J[[8, 9, 10]] = J[[11, 12, 13]] * np.array([-1, 1, 1]); mt.curl_jambes(f, d, m, Pose(J, p.M, p.prise), q, E)
    return x
def _une_machine_c(c, q): a, b = X_._assis_machine(c, mel(84, -18, q), penche=-16), X_._assis_machine(c, -4, penche=-16); a.J[[8, 9, 10, 19]] = b.J[[8, 9, 10, 19]]; return a
def g_nordique(renverse=False, ghd=False):
    """Le corps droit des genoux à la tête, il bascule autour des genoux."""
    def g(c, q):
        a = mel(3, 62, q) if not renverse else mel(2, -58, q); y = .055
        if ghd: a = mel(94, 8, q); y = .86
        k = V(0, y, 0); dos, dev = _buste(a); b = k + dos * (c.femur - .001); ch = [V(X[0] * .10, y + (.02 if not ghd else .0), -c.tibia * .998) for X in COTE]; S_ = dict(bassin=b, dos=dos, dev=dev, chev=ch, genoux=[BAS + AVANT * .8] * 2, pointes=[unit(-AVANT * .96 + BAS * .22) * c.pied if not ghd else unit(-AVANT * .3 + BAS * .9) * c.pied] * 2)
        def f(i, X, ep):
            if renverse or ghd: nu = b + dos * c.tronc; return nu - dos * .06 + dev * .17 - X * .10, dev * .8 - dos * .5 + X * .4, -dev, unit(-X + dos * .4)
            return ep + unit(dev * .55 - dos * .75 + X * .1) * L_(c) * .62, -dos + X * .5, dev, None
        return mains(c, S_, f, cou=.2)
    return g
def M_ghd():
    def x(f, d, m, p, q, E): f.tube(V(0, .05, -.60), V(0, .05, .50), .032, f.t["cadre2"]); [f.tube(V(-.28, .04, z), V(.28, .04, z), .028, f.t["cadre2"]) for z in (-.58, .48)]; f.tube(V(0, .05, .10), V(0, .62, .10), .034, f.t["cadre"]); f.disque(V(0, .685, .10), GA, .105, .34, f.t["coussin"], trou=False); f.tube(V(0, .05, -.50), V(0, .80, -.50), .030, f.t["cadre"]); [m.tube(V(-.20, .86 + k, -.40), V(.20, .86 + k, -.40), .042, m.t["coussin"]) for k in (.075, -.105)]; f.boite(V(0, .82, -.58), GA, HAUT, AVANT, (.24, .17, .014), f.t["cadre"])
    return x
def g_pont_curl(yp):
    def g(c, q):
        nu = V(0, .095, -.62); by = mel(.24, .34, q); dz = math.sqrt(c.tronc ** 2 - (by - nu[1]) ** 2); b = V(0, by, nu[2] + dz); dos = unit(nu - b); dev = unit(np.cross(dos, GA)); dev = dev if dev[1] > 0 else -dev; z = mel(b[2] + math.sqrt((c.femur + c.tibia) ** 2 * .985 - (by - yp - .085) ** 2), b[2] + .40, q)
        return figure(c, b, dos, dev, [V(X[0] * .09, yp + .085, z) for X in COTE], [HAUT + AVANT * .2] * 2, [V(X[0] * .345, .045, -.115) for X in COTE], [X, X] if False else [COTE[0] * .4 + HAUT * .2, COTE[1] * .4 + HAUT * .2], [BAS, BAS], pointes=[unit(HAUT * .85 + AVANT * .45) * c.pied] * 2, tete=rad(6), cou=.0, ouvertes=True)
    return g
def M_curl_couche(e):
    def x(f, d, m, p, q, E):
        f.coussin(V(0, .665 - .150, .30), GA, AVANT, HAUT, (.17, .66, .038)); f.tube(V(0, .05, -.30), V(0, .05, .80), .030, f.t["cadre2"]); [(f.tube(V(0, .05, z), V(0, .47, z), .030, f.t["cadre"]), f.tube(V(-.24, .04, z), V(.24, .04, z), .026, f.t["cadre2"])) for z in (-.22, .78)]
        for i in (D, G): h, l, a, n = p.prise[i]; (m if i == E["pres"] else f).tube(h - l * .065, h + l * .065, .0165, m.t["poids"])
        g = (p.prise[D][0] + p.prise[G][0]) / 2; f.tube(p.prise[D][0], p.prise[G][0], .016, f.t["cadre"]); f.tube(V(0, g[1], g[2]), V(0, .47, g[2]), .022, f.t["cadre"])      # les poignées, sous le banc
        ch = p.J[13]; ge = p.J[12]; u = unit(ch - ge); v = unit(np.cross(GA, u)); v = v if v @ (HAUT + AVANT * .3) > 0 else -v
        if e == "haltere": haltere(((p.J[10] + p.J[13]) / 2 + u * .06, GA, u, v), m, m, .07); return
        if e == "elastique": [m.tube(p.J[10 + 3 * i], V(0, .30, -1.35), .0075, ROUGE, reflet=False) for i in (D, G)]; return
        r = V(0, ch[1], ch[2]) - u * .05 + v * .088; s = 1 if E["pres"] == G else -1; piv = V(0, ge[1] - .02, ge[2]); f.tube(piv - GA * s * .26, r - GA * s * .26, .022, f.t["cadre"]); f.disque(piv - GA * s * .28, GA, .07, .04, f.t["poids"]); m.tube(r - GA * .24, r + GA * .20, .046, m.t["coussin"]); colonne(f, 0, 1.32, .26 * q, haut=1.35, pile=(.20, .86))
    return x
def g_curl_debout():
    return g_poses(S((0, .918, -.05), 16, ("p", -.11, .085, -.02), (6, 2, 6, 10), aD=("m", -.17, 1.12, .42, (-.4, -1, -.2), (0, 0, 1)), tt=-6, cou=.4), S((0, .918, -.05), 16, ("p", -.11, .085, -.02), (2, 2, 104, 10), aD=("m", -.17, 1.12, .42, (-.4, -1, -.2), (0, 0, 1)), tt=-6, cou=.4))
def M_curl_debout():
    def x(f, d, m, p, q, E): f.tube(V(0, .04, -.30), V(0, .04, .62), .032, f.t["cadre2"]); f.tube(V(0, .04, .50), V(0, 1.18, .46), .034, f.t["cadre"]); f.coussin(V(0, .74, .185), GA, HAUT, AVANT, (.17, .16, .036)); f.tube(V(-.22, 1.15, .46), V(.22, 1.15, .46), .017, f.t["poids"]); ge, ch = p.J[12], p.J[13]; u = unit(ch - ge); v = unit(np.cross(GA, u)); v = v if v[2] < 0 or v[1] > 0.5 else -v; r = ch - u * .05 + v * .085; f.tube(ge + GA * -.02 + V(0, 0, .05), r - v * .05, .020, f.t["cadre"]); m.tube(r - GA * .10, r + GA * .10, .044, m.t["coussin"]); colonne(f, 0, .80, .26 * q, haut=1.5, pile=(.20, .92))
    return x

# ---------------------------------------------------------------- hanches
@regle(r"hip thrust|glute bridge|butt lift|bridge$|hip lift|glute drive|hip raise$|hip extension with bands|frog pump|glute bridge.*(walkout|march)|bridge on bench|stability ball hip bridge", "fessiers quadriceps abdos ischios")
def _(l, n):
    e = l[5]; u = re.search("single", n); banc = re.search("thrust|on bench", n) and "kneeling" not in n
    if "kneeling" in n: return g_squat_genoux(), (tout(M_smith() if "smith" in n else None, M_barre_dos()) if e in ("barre", "machine") else (lambda f, d, m, p, q, E: m.tube((p.J[8] + p.J[11]) / 2 + p.dev * .10, V(0, .5, -1.05), .010, ROUGE, reflet=False)) if e == "elastique" else M_support("tapis", z0=-.72, z1=.52, l=.34)), -134 if e in ("barre", "machine") else -108, 5, {}
    if "side plank" in n or "bent-knee" in n: return None
    ch = M_hanches("barre" if e == "barre" or "smith" in n else "haltere" if e == "haltere" else "kettle" if e == "kettlebell" else "bande" if e == "elastique" else "disque" if "weighted" in n else None)
    if banc or e == "machine": return (X_.hip_thrust if e in ("barre", "machine") else g_pont(True, bool(u))), tout(M_banc_travers(), M_smith_hanches() if "smith" in n else M_machine_hanches() if e == "machine" else None, ch if "smith" in n or e != "machine" else None), -97, 2, {}
    g = g_pont(False, bool(u) or "march" in n, "frog" in n, 1.0, "ball" in n, "walkout" in n, tient=.27 if e == "barre" or "smith" in n else .19 if "weighted" in n and e != "haltere" else .15 if e == "haltere" else .055 if e == "kettlebell" else None); return g, tout(M_support("tapis", z0=-.98, z1=.66), (lambda f, d, m, p, q, E: f.disque(V(0, .24, .50), _vers_oeil(f), .24, .004, (150, 168, 158), trou=False)) if "ball" in n else None, ch), -98, 10, {}
def g_pont(banc=False, une=False, frog=False, amp=1., ballon=False, marche=False, tient=None):
    """tient : l'écart des deux mains quand elles gardent la charge posée au pli des hanches (sinon les bras sont à plat le long du corps)."""
    def g(c, q):
        if banc:
            a = rad(mel(34, 0, q)); dos, dev = -AVANT * math.cos(a) + HAUT * math.sin(a), HAUT * math.cos(a) + AVANT * math.sin(a); appui = V(0, .415, -.36); nu = appui + dos * .13 + dev * .115; b = nu - dos * c.tronc; z = .455
        else: nu = V(0, mel(.095, .125, q), -.50); by = mel(.105, .36, q); b = V(0, by, nu[2] + math.sqrt(c.tronc ** 2 - (by - nu[1]) ** 2)); dos = unit(nu - b); dev = unit(np.cross(dos, GA)); dev = dev if dev[1] > 0 else -dev; z = .42 if not frog else .30
        yp = .085 if not ballon else .50; ch = [V(X[0] * (.14 if not frog else .06), yp, z if not marche else mel(z, z + .32, q)) for X in COTE]; ge = [unit(HAUT + AVANT * .4 + X * (.12 if not frog else 1.6)) for X in COTE]; pt = [None, None]; pt = [unit(AVANT * .97 + X * (.2 if not frog else 1.)) * c.pied - HAUT * c.cheville * .75 for X in COTE]
        if une: u = unit(-dos * .9 + dev * mel(.55, .10, q)); ch[D] = b - GA * c.hanche + u * (c.femur + c.tibia) * .985; ge[D] = dev; pt[D] = unit(dev * .9 - dos * .3) * c.pied
        if tient and not banc: a_ = unit(dev * .30 - dos * .95); po = [_poignet(c, b + dev * .150 + X * tient, a_, -dev) for X in COTE]; return figure(c, b, dos, dev, ch, ge, po, [X * .8 - dev * .3 for X in COTE], [-dev, -dev], pointes=pt, doigts=(a_, a_), tete=rad(4) + 1.12 * math.asin(max(-1., min(1., (b[1] - nu[1]) / c.tronc))), cou=0.)
        po = [V(X[0] * .345, .045, nu[2] + .505) if not banc else b + dev * .13 + X * .17 + dos * .02 for X in COTE]; return figure(c, b, dos, dev, ch, ge, po, [X * .5 + HAUT * .2 for X in COTE] if not banc else [X * .85 - dev * .3 for X in COTE], [BAS, BAS] if not banc else [-dev, -dev], pointes=pt, tete=rad(mel(18, 38, q)) if banc else rad(4) + 1.12 * math.asin(max(-1., min(1., (b[1] - nu[1]) / c.tronc))), cou=0., ouvertes=not banc)
    return g
def M_banc_travers(): return lambda f, d, m, p, q, E: ([(f.tube(V(s * .36, .36, -.45), V(s * .36, .04, -.45), .026, f.t["cadre"]), f.tube(V(s * .36, .03, -.62), V(s * .36, .03, -.28), .026, f.t["cadre2"])) for s in (-1, 1)], f.coussin(V(0, .378, -.455), GA, AVANT, HAUT, (.50, .145, .038)))
def M_hanches(quoi):
    """La charge posée au pli des hanches."""
    def x(f, d, m, p, q, E):
        b = (p.J[8] + p.J[11]) / 2; c = b + p.dev * .145 - p.dos * .0
        if quoi == "barre": barre_libre(p if np.linalg.norm(p.prise[D][0] - c) < .45 else __import__("exos").Pose(p.J, p.M, [(c + GA * s * .3, GA, HAUT, AVANT) for s in (-1, 1)]), E, f, m, d, ((.560, .135), (.604, .135)), .70)
        elif quoi == "haltere": haltere((c, GA, p.dev, p.dos), m, m, .075)
        elif quoi == "kettle": kettle((c + p.dev * .02, GA, p.dev, p.dos), m, m, .085, p.dos * .7 + p.dev * .4)
        elif quoi == "disque": m.disque(c, p.dev, .18, .036, m.t["poids"])
        elif quoi == "bande": M_bande_cuisses()(f, d, m, p, q, E)
    return x if quoi else None
def M_smith_hanches(): return lambda f, d, m, p, q, E: (lambda b: guides(f, b[1] + p.dev[1] * .145, b[2] + p.dev[2] * .145, b[2] + p.dev[2] * .145 + .16))((p.J[8] + p.J[11]) / 2)
def M_machine_hanches():
    def x(f, d, m, p, q, E): b = (p.J[8] + p.J[11]) / 2 + p.dev * .165; m.coussin(b, GA, p.dos, p.dev, (.20, .075, .050)); piv = V(0, .12, -.95); s = 1 if E["pres"] == G else -1; f.tube(V(-s * .34, piv[1], piv[2]), b - GA * s * .34, .024, f.t["cadre"]); f.tube(b - GA * s * .34, b, .022, f.t["cadre"]); f.disque(b - GA * s * .42, GA, .17, .05, f.t["poids"]); f.tube(V(-.40, .04, -.95), V(.40, .04, -.95), .030, f.t["cadre2"])
    return x
QP = dict(aD=("m", -.18, .04, .50, (0, .3, -1), (0, -1, 0), (0, 0, 1)), mains="ouvertes", tt=-14)
def _4p(jD=(90, 0, 90, 82), jG=(90, 0, 90, 82), **k): return S((0, .505, 0), 88, jD, jG, **{**QP, **k})
@regle(r"kickback|donkey kick|hip extension$|leg pull back|glute kickback|standing cable hip", "fessiers")
def _(l, n):
    e = l[5]
    if e in ("poulie", "machine") or re.search("standing|balance", n):
        dg = 24 if "diagonal" in n else 4; g = g_poses(S((0, .935, -.06), 22, ("p", -.10, .085, -.03), (30, 2, 14, 10), aD=("m", -.17, 1.12, .44, (-.4, -1, -.2), (0, 0, 1)), cou=.45), S((0, .935, -.06), 24, ("p", -.10, .085, -.03), (-34, dg, 6, 25), aD=("m", -.17, 1.12, .44, (-.4, -1, -.2), (0, 0, 1)), cou=.45))
        if "smith" in n: return g_poses(_4p(), _4p(jG=(-4, 0, 78, 10))), tout(M_support("tapis", z0=-.75, z1=.75), M_smith_pied()), -104, 7, dict(mains="ouvertes")
        if e == "machine": return g, tout(_appui_debout(), lambda f, d, m, p, q, E: (lambda t: (f.tube(V(.0, 1.0, .10), t + V(-.08, 0, 0), .024, f.t["cadre"]), m.tube(t - GA * .12, t + GA * .12, .046, m.t["coussin"])))(p.J[13] + (p.J[12] - p.J[13]) * .15 + V(0, .0, -.07))), -112, 5, {}
        return g, tout(M_cable_cheville((.11, .16, .82), G, e == "elastique"), M_rampe(1.02, e == "elastique")), -112, 5, {}
    dr = "pull back" in n; g = g_poses(_4p(), _4p(jG=(-6, 0, 88 if "donkey" in n or e == "elastique" else 8, 10))) if not dr else None
    return g, tout(M_support("tapis", z0=-.75, z1=.75), M_bande_cuisses() if e == "elastique" else None), -104, 9, dict(mains="ouvertes")
def M_rampe(fin=1.02, pieds_=False): return lambda f, d, m, p, q, E: (lambda g: (pieds_ and [f.tube(V(s * .27, 0, fin), V(s * .27, g[1] + .16, fin), .030, f.t["cadre"]) for s in (-1, 1)], f.tube(V(-.30, g[1], g[2]), V(.30, g[1], g[2]), .0175, f.t["poids"]), [f.tube(V(s * .27, g[1], g[2]), V(s * .27, g[1], fin), .020, f.t["cadre2"]) for s in (-1, 1)]))((p.prise[D][0] + p.prise[G][0]) / 2)
def _appui_debout(): return lambda f, d, m, p, q, E: (f.tube(V(0, .04, -.20), V(0, .04, .62), .032, f.t["cadre2"]), f.tube(V(0, .04, .50), V(0, 1.20, .48), .034, f.t["cadre"]), f.tube(V(-.24, 1.14, .47), V(.24, 1.14, .47), .018, f.t["poids"]), f.coussin(V(0, .98, .26), GA, HAUT, AVANT, (.16, .12, .034)))
def M_smith_pied(): return lambda f, d, m, p, q, E: (lambda y, z: (guides(f, y, z, z - .14), barre_guidee(m, f, E, y, z)))(p.J[18][1] + .04, p.J[18][2])
@regle(r"fire hydrant", None)
def _(l, n): return g_poses(_4p(), _4p(jG=(84, 62, 90, 60))), tout(M_support("tapis", z0=-.75, z1=.75), M_bande_cuisses() if l[5] == "elastique" else None), -166, 14, dict(mains="ouvertes", vue="dos")
def _cote(jD, jG, aD=None, aG=None, y=.215, **k):
    """Allongé sur le côté droit, face à la caméra (tour > 0) ou de dos (tour < 0)."""
    return S((0, y, 0), -90, jD, jG, aD or (168, 6, 96, 0, 0), aG or (34, -2, 74, 0, -90), roule=-90., tt=0., **k)
@regle(r"clam", None)
def _(l, n):
    if "seated chest" in n: return None
    if "side plank" in n: return None
    a = _cote((52, 0, 88, 20), (52, 0, 88, 20)); b = _cote((52, 0, 88, 20), ("p", .113, .258, .622, (1, .35, 0), (0, -.55, .84))); a = _cote((52, 0, 88, 20), ("p", .113, .258, .622, (.04, 1, 0), (0, -.55, .84))); g = g_poses(a, b) if "hold" not in n else g_tenue(b); return g, tout(M_support("tapis", z0=-.95, z1=.80), M_bande_cuisses() if l[5] == "elastique" else None), 62, 24, dict(vue="face")
@regle(r"side[- ]lying (hip )?(abduction|adduction)|leg lift$|side leg lift|side lying hip|side-lying hip", None)
def _(l, n):
    ad = "adduction" in n; hold = "hold" in n; a = _cote((2, 2, 6, 10), (0, 2, 4, 10)); b = _cote((2, 2, 6, 10), (-3, 36, 4, 10))
    if ad: a = _cote((0, 0, 4, 10), (46, 6, 92, 20)); b = _cote((0, -24, 4, 10), (46, 6, 92, 20))
    return g_poses(a, b) if not hold else g_tenue(b), M_support("tapis", z0=-.95, z1=1.05), 68 if ad else -112, 12, {}
@regle(r"abduct|adduct", None)
def _(l, n):
    e = l[5]; ad = "adduct" in n
    if "copenhagen" in n or n == "lying adductor stretch": return None
    if e == "machine" or "seated" in n:
        a0, a1 = (40, 4) if ad else (5, 40); f0 = lambda a: S((0, .56, 0), -10, (84, a, 84, 0), aD=("m", -.29, .56, .02, (-.4, 0, -1), (1, 0, 0), (0, -.7, .7)), cou=.6); return g_poses(f0(a0), f0(a1)), tout(M_ecarteur(ad) if e == "machine" else M_banc_plat(.42, -.28, .26, .17), M_bande_cuisses() if e == "elastique" else None), 24, 9, {}
    dr = ("p", -.08, .085, 0); m0 = ("m", -.45, 1.02, .12, (-1, -.3, 0), (0, -1, 0)) if e != "poids_corps" else None; ar = (("m", -.47, 1.08, .10, (-.6, -1, 0), (0, -1, 0)), ("m", c_x(.21), 1.03, .035, (1, 0, -.5), (-1, -.3, -.2), (-.3, -.5, .75)))
    st = lambda a, tl: S((0, .94, 0), 3, dr, (4 if not ad else 10, a, 3, 5), *ar, tl=tl, cou=.6); g = g_poses(st(26, 0), st(-14, 0)) if ad else g_poses(st(3, 0), st(36, -6)); P0 = (.95, .14, .02) if ad else (-.85, .14, .02)
    if e == "poulie":      # une main sur la colonne elle-même, comme SmartWorkout ; le câble passe devant la jambe d'appui
        s = 1 if ad else -1; st = lambda a, tl: S((0, .94, 0), 3, dr, (12, a, 3, 5), ("m", -c_x(.21), 1.03, .035, (-1, 0, -.5), (1, -.3, -.2), (.3, -.5, .75)), ar[1], tl=tl, cou=.6); g = g_poses(st(22, 0), st(-14, 0)) if ad else g_poses(st(3, 0), st(36, -6))
        return tient_montant(g, G if ad else D, (s * .70, 1.30, -.01)), M_cable_cheville((s * .62, .16, .16), G), 14, 5, {}
    return g, tout(M_cable_cheville(P0, G, e == "elastique") if e != "poids_corps" else None, lambda f, d, m, p, q, E: f.tube(V(-.50, 0, .10), V(-.50, 1.4, .10), .032, f.t["cadre"])), 14, 5, {}
def c_x(v): return v
def M_ecarteur(ad):
    def x(f, d, m, p, q, E):
        b = V(0, .56, 0); dos, dev = _buste(-10); f.tube(V(0, .04, -.50), V(0, .04, .50), .032, f.t["cadre2"]); f.tube(V(0, .05, .05), V(0, .42, .05), .034, f.t["cadre"]); f.coussin(V(0, .435, .08), GA, AVANT, HAUT, (.20, .20, .040)); f.coussin(b + dos * .36 - dev * .150, GA, dos, dev, (.165, .34, .038)); f.tube(V(0, .42, -.16), b + dos * .5 - dev * .19, .028, f.t["cadre"]); f.tube(V(0, .04, .05), V(0, .04, 1.22), .030, f.t["cadre2"]); colonne(f, 0, 1.24, .22 * q, haut=1.32, pile=(.20, .86))      # la pile de poids devant les pieds, comme sur les machines des salles
        for i, s in ((D, -1), (G, 1)): ge, ha = p.J[9 + 3 * i], p.J[8 + 3 * i]; u = unit(ge - ha); n = unit(np.cross(HAUT, u)) * s; n = n if n[0] * s > 0 else -n; t = m if i == E["pres"] else f; c = ge - u * .06 + n * (.105 if not ad else -.095) + V(0, .0, 0); t.coussin(c, u, HAUT, n, (.085, .085, .026)); f.tube(V(s * .14, .34, .10), c + BAS * .10, .020, f.t["cadre"]); h, l, a, k = p.prise[i]; t.tube(h - l * .055, h + l * .055, .0165, t.t["poids"]); t.boite(p.J[10 + 3 * i] + V(0, -.095, .06), GA, HAUT, AVANT, (.07, .010, .12), t.t["cadre2"])
    return x
@regle(r"monster walk|sumo walk|lateral (band )?walk", None)
def _(l, n):
    fw = "forward" in n; dos = lambda x, y, z, z2: dict(b=(x, .80, 0), t=22, jD=("p", y, .085, z2, (-.3, 0, 1)), jG=("p", z, .085, z2 * -1, (.3, 0, 1)), aD=("m", x - .05, 1.13, .22, (-.6, -1, 0), (1, 0, 0)), aG=("m", x + .05, 1.13, .22, (.6, -1, 0), (-1, 0, 0)), cou=.6)
    g = g_poses(dos(0, -.17, .17, 0), dos(.16, -.17, .46, 0), leve=(G, .06)) if not fw else g_poses(dos(0, -.20, .20, -.16), dos(0, -.20, .20, .16)); return g, M_bande_cuisses(), 20, 6, {}

# ---------------------------------------------------------------- mollets
def g_mollets(tenue="hanches", une=False, marche=.16, penche=2, m=None):
    def g(c, q):
        f = rad(mel(4, 52, q)); ch = [V(X[0] * .105, marche + .020 + c.pied * math.sin(f), .11 - c.pied * math.cos(f)) for X in COTE]; y = ch[0][1] + c.tibia + c.femur - .0015; b = V(0, y, ch[0][2] + .045); dos, dev = _buste(penche); ge = [AVANT, AVANT]; pt = [V(0, marche + .020, .11) + X * .115 - k for X, k in zip(COTE, ch)]
        if une: ch[D] = b + V(-c.hanche, -c.femur, -.02) + V(0, -c.tibia * .35, -c.tibia * .92); pt[D] = unit(BAS * .8 - AVANT * .5) * c.pied; b = b + GA * .0
        if tenue == "mur": po = [b + dos * c.tronc + X * .20 + AVANT * .50 - HAUT * .02 for X in COTE]; return figure(c, b, dos, dev, ch, ge, po, [BAS, BAS], [AVANT, AVANT], pointes=pt, doigts=(HAUT, HAUT), cou=.5)
        po, co, pa, do = _bras_squat(c, b, dos, dev, tenue); return figure(c, b, dos, dev, ch, ge, po, co, pa, pointes=pt, doigts=do, cou=.5)
    return g
def g_mollets_assis(m=None, une=False):
    def g(c, q):
        f = rad(mel(2, 40, q)); y = .10; ch = [V(X[0] * .11, y + .02 + c.pied * math.sin(f), .50 - c.pied * math.cos(f)) for X in COTE]; pt = [V(X[0] * .12, y + .02, .50) - k for X, k in zip(COTE, ch)]; b = V(0, .52, 0); dos, dev = _buste(4)
        if une: ch[D] = V(-.16, c.cheville, .42); pt[D] = unit(AVANT) * c.pied - HAUT * c.cheville * .75
        po = [V(X[0] * .13, ch[i][1] + c.tibia + .13, ch[i][2] + .02) for i, X in enumerate(COTE)]; return figure(c, b, dos, dev, ch, [HAUT + AVANT, HAUT + AVANT], po, [X * .8 + BAS * .5 for X in COTE], [BAS, BAS], pointes=pt, doigts=(AVANT, AVANT), cou=.6)
    return g
@regle(r"tibialis|reverse calf raises", None)
def _(l, n):
    def g(c, q): h = c.cheville + c.tibia + c.femur; b = V(0, h - .012, -.02); dos, dev = _buste(-4); a = mel(-21, 14, q); return figure(c, b, dos, dev, [V(X[0] * .11, c.cheville, .10) for X in COTE], [AVANT, AVANT], *_bras_squat(c, b, dos, dev, "dos" if "smith" in n else "hanches")[:3], pointes=[(AVANT * cs(a) + HAUT * sn(a)) * c.pied] * 2, doigts=_bras_squat(c, b, dos, dev, "dos" if "smith" in n else "hanches")[3], cou=.6)
    return g, tout(M_smith(), M_barre_dos()) if "smith" in n else M_support("mur", z=-.22), -52, 5, dict(muscles={"tibialis": 1})
@regle(r"calf raise|calf|calves|mollet", "mollets")
def _(l, n):
    e = l[5]; u = bool(re.search("single|one-leg", n))
    if re.search("stretch|roll", n): return None
    if n == "weighted seated calf raise": return g_mollets_assis(une=False), tout(M_support("banc", y=.40, z=0, l=.28, p=.17), M_caisse((0, .05, .58), (.26, .044, .09)), TR.M_halteres_genoux), -122, 6, {}
    if n == "cable standing calf raise": return g_mollets("hanches", False, .16), tout(M_caisse((0, .080, .215), (.30, .074, .115)), TR.M_ceinture_poulie), 146, 4, {}
    if "seated" in n: s = M_support("banc", y=.40, z=0, l=.28, p=.17); bl = M_caisse((0, .05, .58), (.26, .044, .09)); return g_mollets_assis(une=u), tout(s, bl, M_smith_genoux() if "smith" in n else M_mollets_assis() if e == "machine" else (lambda f, d, m, p, q, E: [haltere((p.J[9 + 3 * i] + V(0, .125, -.05), GA, AVANT, HAUT), m, m, .066) for i in ((G,) if u else (D, G))])), -122, 6, {}
    if "donkey" in n: return g_mollets("hanches", penche=2) if False else g_ane(), tout(M_caisse((0, .08, .215), (.30, .080, .115)), M_support("banc", y=.80, z=1.02, l=.34) if e != "machine" else M_ane()), -112, 6, {}
    if "rotary" in n: return g_presse_jambes(16, 44, .47, .10, None, True), M_presse(16, 44, .47, None), -66, 8, {}      # assis, les jambes tendues, les pieds poussent le plateau
    h = "hands" in n; t = "dos" if (e == "barre" or "smith" in n) and not h else "cotes" if e == "haltere" or h else "poignees" if e == "machine" else "cotes" if e in ("poulie", "elastique") else "mur" if e == "poids_corps" and u else "hanches"; hack = "hack" in n; ma = 0. if "rocking" in n else .16
    mat = [M_caisse((0, .080, .215), (.30, .074, .115)) if ma and n != "calf raise on a dumbbell" else None, M_smith() if "smith" in n else None, M_barre_dos() if t == "dos" else M_barre(.205, .53, .68, "ffd") if h else M_halteres(True) if e == "haltere" else M_epaulieres() if e == "machine" else M_poulie([(-.3, .15, .8), (.3, .15, .8)], "etrier") if e == "poulie" else M_bande(sous=True) if e == "elastique" else M_support("mur", z=.72) if t == "mur" else None]
    return g_mollets(t, u, ma), tout(*mat), 146 if e != "machine" or "smith" in n else -128, 4, {}
def M_smith_genoux(): return lambda f, d, m, p, q, E: (lambda y, z: (guides(f, y, z, z + .14), barre_guidee(m, f, E, y, z), m.tube(V(-.22, y, z), V(.22, y, z), .045, m.t["coussin"])))((p.J[9] + p.J[12])[1] / 2 + .12, (p.J[9] + p.J[12])[2] / 2 - .05)
def M_mollets_assis(): return lambda f, d, m, p, q, E: (lambda k: (m.coussin(k + V(0, .105, -.05), GA, AVANT, HAUT, (.21, .065, .040)), f.tube(k + V(0, .13, -.05), k + V(0, .13, .30), .024, f.t["cadre"]), f.tube(V(0, .05, 1.27), V(0, .82, 1.25), .030, f.t["cadre"]), f.tube(V(0, .05, .70), V(0, .05, 1.30), .030, f.t["cadre2"]), f.tube(k + V(0, .13, .28), V(0, .82, 1.25), .024, f.t["cadre"]), f.disque(k + V(.12, .15, .22), GA, .15, .05, f.t["poids"]), f.disque(k + V(-.12, .15, .22), GA, .15, .05, f.t["poids"])))((p.J[9] + p.J[12]) / 2)
def M_epaulieres(): return lambda f, d, m, p, q, E: ([(m if (s == 1) == (E["pres"] == G) else f).coussin(p.J[1] + GA * s * .15 + HAUT * .095, GA, AVANT, HAUT, (.055, .10, .034)) for s in (-1, 1)], f.tube(p.J[1] + V(-.15, .11, .16), p.J[1] + V(.15, .11, .16), .022, f.t["cadre"]), f.tube(p.J[1] + V(0, .11, .16), V(0, p.J[1][1] + .06, .55), .024, f.t["cadre"]), colonne(f, 0, .66, .12 * q, haut=2.0))
def g_ane():
    def g(c, q):
        f = rad(mel(4, 50, q)); ch = [V(X[0] * .10, .18 + c.pied * math.sin(f), .11 - c.pied * math.cos(f)) for X in COTE]; b = V(0, ch[0][1] + c.tibia + c.femur - .003, ch[0][2] + .02); dos, dev = _buste(82); po = [V(X[0] * .20, .88, b[2] + .70) for X in COTE]; return figure(c, b, dos, dev, ch, [AVANT, AVANT], po, [X * .3 + BAS for X in COTE], [BAS, BAS], pointes=[V(0, .18, .11) + X * .11 - k for X, k in zip(COTE, ch)], doigts=(AVANT, AVANT), tete=rad(-14), cou=.1)
    return g
def M_ane(): return lambda f, d, m, p, q, E: (f.tube(V(0, .04, .30), V(0, .04, 1.2), .032, f.t["cadre2"]), f.tube(V(0, .04, 1.10), V(0, .82, 1.0), .034, f.t["cadre"]), f.coussin(V(0, .84, .84), GA, AVANT, HAUT, (.24, .14, .036)), m.coussin((p.J[8] + p.J[11]) / 2 + V(0, .15, .02), GA, AVANT, HAUT, (.20, .09, .040)), (lambda a: f.tube(a, a + unit(V(0, 1.45, 1.05) - a) * 1.22, .024, f.t["cadre"]))((p.J[8] + p.J[11]) / 2 + V(0, .18, .02)), f.tube(V(0, .8, 1.02), V(0, 1.5, 1.05), .030, f.t["cadre"]))

# ---------------------------------------------------------------- lombaires
@regle(r"hyperextension|back extension", None)
def _(l, n):
    e = l[5]
    if "reverse" in n: k45 = "45" in n; g = g_poses(S((0, .93, 0), 90, (-6, 3, 4, 40), aD=("m", -.20, .74, .60, (-1, 0, .2), (0, 0, -1)), tt=-12), S((0, .93, 0), 90, (84, 3, 8, 30), aD=("m", -.20, .74, .60, (-1, 0, .2), (0, 0, -1)), tt=-12)); return g, tout(M_table_haute(.785), M_bande_cuisses("chevilles") if e == "elastique" else None, M_bras_hanches if e == "machine" else None), -108, 6, dict(vignette=0)      # la vidéo part des jambes tendues : couché bien droit, le modèle le reconnaît
    if e == "machine": f0 = lambda t: S((0, .55, 0), t, ("p", -.16, .20, .52, (0, 1, .4)), aD=(44, 12, 122, -58, 0), cou=.2); return g_poses(f0(42), f0(-24)), M_lombaires_machine(), -112, 5, {}
    ch = "croises"; w = M_coupe("disque") if "weighted" in n and "ball" not in n else M_coupe("haltere") if e == "haltere" else M_coupe("ballon") if "ball" in n else None
    if "no hyperextension bench" in n: k = lambda t: S((0, .56, 0), t, (t - 91, 3, 3, 40), aD=(44, 12, 122, -58, 0), tt=-6); return g_poses(k(126), k(84)), M_support("banc", y=.42, z=-.14, l=.34, p=.22), -108, 6, {}
    def k(t): return S((0, .93, .07), t, ("p", -.10, .315, -.545, (0, .7, .7), (0, -.55, .8)), aD=(44, 12, 122, -58, 0), tt=-6)
    return g_poses(k(138), k(44)), tout(M_45(), w), -108, 4, {}
def M_bras_hanches(f, d, m, p, q, E):
    """Un boudin derrière les chevilles, porté par deux bras qui tournent autour des hanches ; les disques du côté caché."""
    t = (p.J[10] + p.J[13]) / 2 + V(0, .0, -.07); o = (p.J[8] + p.J[11]) / 2; t = o + unit(t - o) * .90; s0 = 1 if E["pres"] == G else -1; f.tube(V(-s0 * .28, .05, .02), o - GA * s0 * .28, .030, f.t["cadre"])
    for s in (-s0, s0): T = m if s == s0 else f; a = o + GA * s * .27; T.disque(a, GA, .050, .04, T.t["cadre2"], trou=False); T.tube(a, t + GA * s * .27, .022, T.t["cadre"])
    f.disque(o + (t - o) * .42 - GA * s0 * .33, GA, .16, .05, f.t["poids"]); m.tube(t - GA * .27, t + GA * .27, .018, m.t["cadre"]); m.tube(t - GA * .20, t + GA * .20, .044, m.t["coussin"])
def M_45(): return lambda f, d, m, p, q, E: (f.tube(V(0, .04, -.72), V(0, .04, .48), .032, f.t["cadre2"]), [f.tube(V(-.28, .04, z), V(.28, .04, z), .028, f.t["cadre2"]) for z in (-.70, .46)], f.tube(V(0, .05, .38), V(0, .74, .10), .032, f.t["cadre"]), f.tube(V(0, .05, -.30), V(0, .74, .10), .028, f.t["cadre"]), f.coussin(V(0, .775, .075), GA, unit(V(0, .7, .7)), unit(V(0, -.7, .7)), (.17, .13, .040)), f.boite(V(0, .215, -.60), GA, unit(V(0, .7, -.7)), unit(V(0, .7, .7)), (.24, .15, .014), f.t["cadre"]), m.tube(V(-.22, .43, -.56), V(.22, .43, -.56), .042, m.t["coussin"]))
def M_table_haute(y): return lambda f, d, m, p, q, E: (f.coussin(V(0, y, .30), GA, AVANT, HAUT, (.20, .42, .042)), f.tube(V(0, .04, -.05), V(0, .04, .72), .032, f.t["cadre2"]), [(f.tube(V(0, .04, z), V(0, y - .05, z), .032, f.t["cadre"]), f.tube(V(-.28, .04, z), V(.28, .04, z), .028, f.t["cadre2"])) for z in (.02, .64)], [m.tube(V(s * .20, y - .05, .52), V(s * .20, y - .05, .68), .0165, m.t["poids"]) for s in (-1, 1)])
def M_lombaires_machine(): return lambda f, d, m, p, q, E: (siege(f, .445), f.tube(V(0, .05, -.45), V(0, .05, .70), .030, f.t["cadre2"]), f.boite(V(0, .13, .60), GA, unit(V(0, .8, .6)), unit(V(0, .6, -.8)), (.26, .13, .012), f.t["cadre"]), f.tube(V(0, .05, .66), V(0, .20, .62), .026, f.t["cadre"]), colonne(f, 0, -.80, .26 * q, haut=1.5, pile=(.20, .92)), (lambda c, o: (f.tube(c - GA * .20, c + GA * .20, .055, f.t["coussin"]), f.tube(c - GA * .27, c + GA * .27, .022, f.t["cadre"]), [(f.disque(o + GA * s * .29, GA, .055, .04, f.t["cadre2"], trou=False), f.tube(o + GA * s * .27, c + GA * s * .27, .022, f.t["cadre"]), f.tube(V(s * .27, .05, -.02), o + GA * s * .27, .026, f.t["cadre2"])) for s in (-1, 1)]))(p.J[1] - p.dos * .06 - p.dev * .17, (p.J[8] + p.J[11]) / 2))
@regle(r"^superman$|locust", None)
def _(l, n):
    if "locust" in n: b = lambda t, e, y, a: S((0, y, 0), t, (e, 5, 3, 45), aD=(a, 14, 5, 0, -90), tt=-8); return g_poses(b(90, 0, .115, 2), b(72, -14, .125, -16)), M_support("tapis", z0=-1.05, z1=1.25), -106, 9, {}
    b = lambda t, e, y, a: S((0, y, 0), t, (e, 6, 3, 45), aD=(a, 10, 6, 0, 0), tt=-10); return g_poses(b(90, 0, .115, 172), b(76, -12, .125, 178)), M_support("tapis", z0=-1.05, z1=1.25), -106, 9, {}
