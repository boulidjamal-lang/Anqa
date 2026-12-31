# Du nom anglais d'un exercice du haut du corps à son geste, son matériel et sa vue.
from familles_haut import *
from familles_haut import _angle, _buste, _poignet, _hanche_debout, _suspendu, _au_sol, _corps, _course, _vers_oeil, _post, _pique
import tirages as TR
def M_presse_assise(bas=False, disques=False, neutre=False, haut=1.66, zp=None):
    """La machine à pousser devant soi : siège, dossier, deux bras de levier jusqu'aux poignées. Le pivot : en bas près du siège, ou en haut du cadre (haut, zp) ; la main suit son arc."""
    PV_ = (.10, .25) if bas or not disques else (haut, -.05 if zp is None else zp)
    def x(f, d, m, p, q, E):
        b = V(0, .50, 0); dos, dev = _buste(-9); f.tube(V(0, .05, -.60), V(0, .05, .34), .030, f.t["cadre2"]); siege(f, .395); f.tube(V(0, .30, -.20), V(0, 1.10, -.36), .030, f.t["cadre"]); f.coussin(b + dos * .36 - dev * .150, GA, dos, dev, (.155, .33, .036))
        if not disques: colonne(f, .0, -.62, .30 * q, haut=1.62, pile=(.22, .98))
        elif not bas:      # le cadre des machines à disques : deux montants derrière, une traverse en haut, les leviers y pivotent
            f.tube(V(-.40, .05, -.62), V(.40, .05, -.62), .030, f.t["cadre2"]); f.tube(V(-.40, haut, -.44), V(.40, haut, -.44), .028, f.t["cadre"]); [(f.tube(V(s * .40, .05, -.62), V(s * .40, haut, -.44), .030, f.t["cadre"]), f.tube(V(s * .40, haut, -.44), V(s * .40, haut, max(PV_[1], -.38) + .04), .026, f.t["cadre"])) for s in (-1, 1)]
        for i, s in ((D, -1), (G, 1)):
            g, l, a, n = p.prise[i]; t = m if i == E["pres"] else f; x_ = g[0] + s * .085; piv = V(s * .40, *PV_); c = V(x_, g[1] + (-.02 if bas else .14), g[2] - .14); t.tube(piv, c, .025, t.t["cadre"]); t.disque(piv, GA, .040, .05, t.t["cadre2"], trou=False); (bas or not disques) and f.tube(V(0, .06, PV_[1]), piv, .024, f.t["cadre2"]); k = V(x_, g[1], g[2]); t.tube(c, k, .022, t.t["cadre"])
            if disques: t.disque(piv + (c - piv) * (.5 if bas else .30) + GA * s * .07, GA, .16, .045, t.t["poids"])
            if neutre: t.tube(k, g + GA * s * .02, .016, t.t["cadre"])
            else: t.tube(k, g - l * .058, .0165, t.t["poids"])
            t.tube(g - l * .058, g + l * .060, .0165, t.t["poids"])
    x.levier = dict(P=(None, *PV_), off=(0, -.02 if bas else .14, -.14), large=None if bas or not disques else .315); return x
def M_papillon(arriere=False):
    """La machine à écartés : les bras de la machine tournent autour d'un axe vertical au-dessus des épaules."""
    def x(f, d, m, p, q, E):
        b = V(0, .50, 0); f.tube(V(0, .05, -.56), V(0, .05, .44), .030, f.t["cadre2"]); siege(f, .395); dos, dev = _buste(-8); colonne(f, 0, -.66 if not arriere else .72, .28 * q, haut=1.95, pile=(.22, .98))
        if not arriere: f.tube(V(0, .30, -.22), V(0, 1.86, -.34), .032, f.t["cadre"]); f.coussin(b + dos * .36 - dev * .150, GA, dos, dev, (.155, .33, .036)); f.tube(V(0, 1.86, -.34), V(0, 1.86, .0), .030, f.t["cadre"])
        else: f.tube(V(0, .06, .42), V(0, 1.86, .42), .032, f.t["cadre"]); f.coussin(V(0, .92, .235), GA, HAUT, AVANT, (.13, .24, .034)); f.tube(V(0, .92, .27), V(0, .92, .42), .024, f.t["cadre2"]); f.tube(V(0, 1.86, .42), V(0, 1.86, .02), .030, f.t["cadre"])
        for i, s in ((D, -1), (G, 1)): g, l, a, n = p.prise[i]; t = m if i == E["pres"] else f; h = V(s * .22, 1.80, .04 if arriere else -.07); e = V(g[0] + s * .035, 1.80, g[2]); f.tube(V(0, 1.84, h[2]), h + HAUT * .03, .026, f.t["cadre2"]); f.disque(h, HAUT, .045, .06, f.t["cadre2"], trou=False); t.tube(h, e, .022, t.t["cadre"]); t.tube(e, V(e[0], g[1] + .08, e[2]), .020, t.t["cadre"]); t.tube(V(e[0], g[1] + .09, e[2]), V(e[0], g[1] - .09, e[2]), .017, t.t["poids"])
    x.levier = dict(P=(.22, None, .04 if arriere else -.07), off=(.035, 0, 0), plat=True); return x
def M_epaules_machine(disques=False, neutre=False):
    yp, zp = (1.19, -.59) if neutre else (1.345, -.61)
    def x(f, d, m, p, q, E):
        b = V(0, .50, 0); dos, dev = _buste(-8); f.tube(V(0, .05, -.60), V(0, .05, .34), .030, f.t["cadre2"]); siege(f, .395); f.tube(V(0, .30, -.20), V(0, 1.10, -.38), .030, f.t["cadre"]); f.coussin(b + dos * .36 - dev * .150, GA, dos, dev, (.155, .36, .036)); disques or colonne(f, .0, -.70, .30 * q, haut=1.62, pile=(.22, .98))
        for i, s in ((D, -1), (G, 1)):
            g, l, a, n = p.prise[i]; t = m if i == E["pres"] else f; piv = V(s * .40, yp, zp); x_ = g[0] + s * .075; c = V(x_, g[1] - .01, g[2] - .10); s > 0 and f.tube(V(0, .05, zp + .01), V(0, yp + .03, zp), .032, f.t["cadre"]); f.tube(V(0, yp, zp), piv, .026, f.t["cadre2"]); f.disque(piv, GA, .042, .05, f.t["cadre2"], trou=False); f.tube(piv, c, .024, f.t["cadre"]); t.tube(c, V(x_, g[1], g[2]), .020, t.t["cadre"]); t.tube(V(x_, g[1], g[2]), g, .0165, t.t["poids"]); t.tube(g - l * .058, g + l * .058, .0165, t.t["poids"])
            if disques: f.disque(piv + (c - piv) * .35 + GA * s * .06, GA, .15, .045, f.t["poids"])
    x.levier = dict(P=(None, yp, zp), off=(0, -.01, -.10)); return x
def M_support(forme, **k):
    """Un appui simple. boite : (centre, demi-tailles) ; mur : z du mur ; barre : hauteur de la barre fixe."""
    def x(f, d, m, p, q, E):
        if forme == "boite": f.boite(V(*k["c"]), GA, HAUT, AVANT, k["t"], f.t["cadre2"]); f.boite(V(*k["c"]) + HAUT * (k["t"][1] + .006), GA, HAUT, AVANT, (k["t"][0], .006, k["t"][2]), f.t["coussin"])
        if forme == "banc": f.coussin(V(0, k["y"] - .035, k["z"]), GA, AVANT, HAUT, (k.get("l", .46), k.get("p", .145), .036)); [(f.tube(V(s * k.get("l", .46) * .76, k["y"] - .06, k["z"]), V(s * k.get("l", .46) * .76, .04, k["z"]), .026, f.t["cadre"]), f.tube(V(s * k.get("l", .46) * .76, .03, k["z"] - .16), V(s * k.get("l", .46) * .76, .03, k["z"] + .16), .026, f.t["cadre2"])) for s in (-1, 1)]
        if forme == "mur": f.boite(V(0, 1.05, k["z"]), GA, HAUT, AVANT, (.62, 1.05, .03), f.t["cadre"])
        if forme == "fixe":
            y = k.get("y", 2.25); f.tube(V(-.62, y, .0), V(.62, y, .0), .0165, f.t["poids"]); [(f.tube(V(s * .64, .0, .10), V(s * .64, y + .02, .10), .032, f.t["cadre"], bouts=False), f.tube(V(s * .64, y, .12), V(s * .62, y, -.01), .026, f.t["cadre2"])) for s in (-1, 1)]
        if forme == "neutre": y = 2.25; f.tube(V(-.62, y + .05, .0), V(.62, y + .05, .0), .020, f.t["cadre"]); [f.tube(V(s * k["m"], y, -.13), V(s * k["m"], y, .13), .0165, f.t["poids"]) for s in (-1, 1)]; [f.tube(V(s * k["m"], y, z), V(s * k["m"], y + .05, z), .012, f.t["cadre"]) for s in (-1, 1) for z in (-.12, .12)]; [f.tube(V(s * .64, .0, .0), V(s * .64, y + .07, .0), .032, f.t["cadre"], bouts=False) for s in (-1, 1)]
        if forme == "parallettes": [(f.tube(V(s * k["m"], k["y"], z0 := k["z"] - .15), V(s * k["m"], k["y"], k["z"] + .15), .0165, f.t["poids"]), [f.tube(V(s * k["m"], k["y"], z), V(s * k["m"], .015, z), .013, f.t["cadre"]) for z in (k["z"] - .12, k["z"] + .12)], [f.tube(V(s * k["m"] - .07, .015, z), V(s * k["m"] + .07, .015, z), .013, f.t["cadre2"]) for z in (k["z"] - .12, k["z"] + .12)]) for s in (-1, 1)]
        if forme == "ballon": f.disque(V(*k["c"]), _vers(f), k["r"], .004, k.get("col", (150, 168, 158)), trou=False)
        if forme == "tapis": tapis(f, k["z0"], k["z1"], k.get("l", .33))
        if forme == "dips": mt.dips(f, d, m, p, q, E)
    return x
def _vers(t):
    from familles import _vers_oeil; return _vers_oeil(t)
def M_sangles(y=2.35, z=0., x=.10, anneaux=False):
    """Sangles (TRX) ou anneaux : du point haut jusqu'aux mains."""
    def w(f, d, m, p, q, E):
        for i, s in ((D, -1), (G, 1)):
            g, l, a, n = p.prise[i]; h = V(s * x, y, z); t = m if i == E["pres"] else f
            if anneaux: t.tube(h, g + HAUT * .14, .0065, t.t["coussin"], reflet=False); t.c.drawPath(t.chemin([tuple(map(float, k)) for k in t.cercle(g + HAUT * .068, np.cross(l, HAUT) if abs(l @ HAUT) < .8 else GA, .078)]), t.trait(5.2)); t.c.drawPath(t.chemin([tuple(map(float, k)) for k in t.cercle(g + HAUT * .068, np.cross(l, HAUT) if abs(l @ HAUT) < .8 else GA, .078)]), t.trait(3.0, t.t["corde"]))
            else: u = unit(h - g); K = g + u * .15; [t.tube(g + l * e * .055, K, .0060, t.t["coussin"], reflet=False) for e in (-1, 1)]; t.tube(K, h, .0065, (196, 156, 60), reflet=False); t.tube(g - l * .058, g + l * .058, .0150, t.t["poids"])
        f.disque(V(0, y, z), AVANT, .02, .02, f.t["acier"], trou=False)
    return w
def M_plaque(entre=False, r=.17):
    """Un disque tenu à deux mains (par les bords, ou serré entre les paumes)."""
    def x(f, d, m, p, q, E): a, b = p.prise[D][0], p.prise[G][0]; c = (a + b) / 2; u = unit(b - a) if np.linalg.norm(b - a) > .03 else GA; n = np.cross(u, p.prise[G][2]); m.disque(c, u if entre else unit(n), r, .035, m.t["poids"])
    return x
def M_charge(quoi="disque"):
    """Le lest d'une traction ou d'un dips : un disque pendu à la ceinture."""
    def x(f, d, m, p, q, E):
        h = (p.J[8] + p.J[11]) / 2; c = h + V(0, -.36, .175); T = m if m.prof(h + p.dev * .2) > m.prof(h) else f; o = 1 if T is m else -1      # vu de dos, il pend derrière les jambes ; la ceinture se voit toujours
        for s in (-1, 1): T.tube(h + p.lat * s * .13 + p.dos * .05 + p.dev * .10, c + HAUT * .10, .0055, m.t["acier"], reflet=False)
        T.disque(c, unit(_vers_oeil(m) * np.array([1, .2, 1])), .135, .036, m.t["poids"]); m.tube(h - p.lat * .14 + p.dos * .06 + p.dev * .105 * o, h + p.lat * .14 + p.dos * .06 + p.dev * .105 * o, .021, m.t["coussin"])
    return x
def M_bande_aide(y=2.25):
    def x(f, d, m, p, q, E): k = (p.J[9] + p.J[12]) / 2; [m.tube(V(s * .05, y, .01), k + V(s * .06, -.03, .085), .0085, (196, 92, 74), reflet=False) for s in (-1, 1)]; m.tube(k + V(-.12, -.03, .085), k + V(.12, -.03, .085), .0085, (196, 92, 74), reflet=False)
    return x
def M_chaines(x=.80):
    def w(f, d, m, p, q, E):
        a, b = p.prise[D][0], p.prise[G][0]; c = (a + b) / 2
        for s in (-1, 1): h = c + GA * s * (x + .04); [m.disque(h - HAUT * k, GA if j % 2 else AVANT, .022, .010, m.t["acier"], trou=False) for j, k in enumerate(np.arange(.03, max(h[1] - .02, .05), .036))]
    return w
def M_bandes_barre(x=.62, sol=True):
    def w(f, d, m, p, q, E):
        c = (p.prise[D][0] + p.prise[G][0]) / 2
        for s in (-1, 1): m.tube(c + GA * s * x, V(s * x, .03 if sol else 2.2, c[2]), .0075, (196, 92, 74), reflet=False)
    return w

R = []      # (expression, muscles visés ou None, fonction(ligne, n, une) -> (geste, matériel, tour, plongée, options))
def regle(motif, mus=None, equip=None):
    def deco(f): R.append((re.compile(motif), mus and set(mus.split()), equip and set(equip.split()), f)); return f
    return deco
def une_(n): return bool(re.search(r"one[- ]arm|single[- ]arm|unilateral|single dumbbell curl|one arm", n))
def incline_(n): return 20 if "low incline" in n else 36 if "incline" in n else -16 if "decline" in n else 0
COUCHE = (-62, 18)

# ---------------------------------------------------------------- pectoraux
@regle(r"landmine press|landmine.*(shoulder )?press|two-arm landmine|viking press", "pectoraux epaules")
def _(l, n):
    u = une_(n); post = "demi" if "kneeling" in n else "droit"; piv = (.10 if u else 0, .04, 2.05 if post == "droit" else 1.75)
    g = g_pousse_devant(post, 52 if post == "demi" else 36, G if u else None, "neutre", .20 if u else .07, .12); return leve(g, piv, ref="depart", cotes=(G,) if u else (D, G)), (lambda f, d, m, p, q, E: M_landmine(piv, .12)(f, d, m, p, q, E, [G] if u else [D, G])), -52, 4, dict(loin=1.8)
@regle(r"svend press", "pectoraux")
def _(l, n): return g_pousse_devant("debout", 0, None, "neutre", .035, .10), (M_plaque(True, .12) if "kettle" not in n else M_plaque(True, .10)), 44, 4, dict(buste=True)
@regle(r"standing cable chest press|standing chest press|cable press around|seated cable chest press|standing cable low chest press", "pectoraux")
def _(l, n):
    s = "seated" in n; b = "band" in n; bas_ = "low" in n; P0 = [(-.36, 1.95 if bas_ else 1.30, -.80), (.36, 1.95 if bas_ else 1.30, -.80)] if not s else [(-.40, 1.0, -.80), (.40, 1.0, -.80)]; g = g_pousse_devant("assis" if s else "debout", -34 if bas_ else 0)
    return g, tout(M_banc(80) if s else None, M_bande(P0) if b else M_poulie(P0, "etrier")), -48, 5, {} if s else dict(buste=True)
@regle(r"chest press|strength press", "pectoraux", "machine")
def _(l, n):
    if "smith" in n: return _presse(l, n)
    if "lying" in n: return g_presse(0, .30, "pro"), tout(M_banc(0), M_leviers_haut()), -60, 16, {}
    d = 24 if "incline" in n else -26 if "decline" in n else 0; h = "hammer" in n; dq = bool(re.search("plate|hammer chest|strength press|decline|incline", n)); return g_pousse_devant("assis", d, G if "one-arm" in n else None, "neutre" if h else "pro", .22), M_presse_assise(bas=not dq, disques=dq, neutre=h, haut=1.80 if d < 0 else 2.0, zp=-.47 if d > 0 else .47 if d < 0 else -.05), -24 if dq else -48, 6, {}      # de plus face : le levier ne passe pas devant le visage
def M_leviers_haut():
    """Le banc de développé à leviers : un cadre derrière la tête, deux leviers chargés qui pivotent dessus."""
    def x(f, d, m, p, q, E):
        f.tube(V(-.46, .035, -1.15), V(.46, .035, -1.15), .030, f.t["cadre2"]); f.tube(V(0, .06, -.60), V(0, .04, -1.15), .028, f.t["cadre2"]); f.tube(V(-.46, .785, -1.15), V(.46, .785, -1.15), .026, f.t["cadre"])
        for i, s in ((D, -1), (G, 1)): g, l, a, n = p.prise[i]; t = m if i == E["pres"] else f; piv = V(s * .46, .785, -1.15); c = V(g[0] + s * .075, g[1], g[2] - .05); f.tube(V(s * .46, .03, -1.15), piv, .028, f.t["cadre"]); t.tube(piv, c, .023, t.t["cadre"]); t.tube(c, g, .0165, t.t["poids"]); f.disque(piv + (c - piv) * .35 + GA * s * .06, GA, .15, .045, f.t["poids"])
    x.levier = dict(P=(None, .785, -1.15), off=(0, 0, -.05)); return x
@regle(r"push[- ]?ups?|pompe", None)
def _(l, n):
    if re.search(r"push[- ]up plus|scapula", n): g = g_pompe(assez=.12); return g, M_support("tapis", z0=-.16, z1=1.52), -58, 12, {}
    k = dict(); mat = [M_support("tapis", z0=-.16, z1=1.52)]
    if "wrist" in n: return g_pompe(assez=.10), mat[0], -58, 12, dict(mains="ouvertes")
    if "handstand" in n: return None
    if "pike" in n: hp = .42 if re.search("bench|chair|box", n) else 0.; return g_pompe(pique=.3, hp=hp), tout(mat[0], M_support("banc", y=hp + .02, z=-.02, l=.34) if hp else None), -62, 8, dict(mains="ouvertes")
    if "planche" in n: k.update(avance=.20 if "pseudo" in n else .26, x=.24, tourne=-140)
    if re.search("close|diamond|triceps push", n): k.update(x=.085 if "diamond" in n else .165, coudes=.9 if "diamond" in n else .28, tourne=22 if "diamond" in n else 0)
    if "wide" in n: k.update(x=.42, coudes=.95)
    if re.search("knee", n) and "to" not in n.split(): k.update(genoux=True)
    if "archer" in n: k.update(x=.44, coudes=.9, archer=.20)
    if "one-arm" in n: k.update(une=G, x=.2, tourne=-15)
    if "decline" in n: k.update(hp=.42); mat.append(M_support("banc", y=.42, z=-.02, l=.40))
    if "wall" in n:       # debout, les mains au mur
        from familles_bas import S, g_poses
        def mur(a): a_ = rad(a); return S((0, .10 + .873 * math.cos(a_), .873 * math.sin(a_)), a, ("p", -.09, .10, 0, (0, 0, 1), (0, -.5, .86)), aD=("m", -.23, 1.34, .80, (-.8, -.6, -.35), (0, 0, 1), (0, 1, 0)), tt=-4)
        return g_poses(mur(12), mur(28)), M_support("mur", z=.875), -60, 4, dict(mains="ouvertes")
    if "incline" in n or "wall" in n: k.update(hm=.42 if "wall" not in n else 1.1); mat = [mat[0], M_support("banc", y=.44, z=1.20, l=.44)] if "wall" not in n else [M_support("mur", z=1.36)]
    if re.search("parallel|deep push|deficit", n) and "dumbbell" not in n: k.update(hm=.20, ouvertes=False, bas=.13); mat.append(M_support("parallettes", m=.265, y=.255, z=1.30))
    if "dumbbell" in n: k.update(hm=.05, ouvertes=False, x=.085 if "close" in n else .265, bas=.15 if "deep" in n else .19); mat.append(M_halteres())
    if "ball" in n: k.update(hm=.46, x=.20); mat.append(M_support("ballon", c=(0, .25, 1.30), r=.25))
    if "ring" in n or "suspension" in n: k.update(hm=.24, ouvertes=False, bas=.12); mat.append(M_sangles(2.1, 1.35 if "knee" not in n else .88, .26, "ring" in n))
    if "band" in n and "hand" not in n: mat.append(lambda f, d, m, p, q, E: (m.tube(p.prise[D][0], (p.J[2] + p.J[5]) / 2 + HAUT * .07, .009, (196, 92, 74), reflet=False), m.tube((p.J[2] + p.J[5]) / 2 + HAUT * .07, p.prise[G][0], .009, (196, 92, 74), reflet=False)))
    if "weighted" in n: mat.append(lambda f, d, m, p, q, E: m.disque(p.J[1] * .66 + (p.J[8] + p.J[11]) * .17 - p.dev * .122, -p.dev, .19, .04, m.t["poids"]))
    if "finger" in n or "knuckle" in n: k.update(ouvertes="finger" in n)
    if "reverse hand" in n: k.update(tourne=175, avance=.18)
    g = g_pompe(**k); return g, tout(*mat), -58, 12 if "wall" not in n else 4, dict(mains="ouvertes") if k.get("ouvertes", True) else {}
@regle(r"dips?\b", "pectoraux triceps trapezes")
def _(l, n):
    if re.search("bench|chair|crab|feet-elevated", n): e = "elevated" in n; return g_dips_banc(pieds_=(.46, .8) if e else None), tout(M_support("banc", y=.44, z=-.10, l=.40), M_support("banc", y=.42, z=.98, l=.34) if e else None, (lambda f, d, m, p, q, E: (lambda h, k: (lambda u: (lambda n_: m.disque(h + (k - h) * .52 + n_ * .092, n_, .165, .038, m.t["poids"]))(unit(HAUT - (HAUT @ u) * u)))(unit(k - h)))((p.J[8] + p.J[11]) / 2, (p.J[9] + p.J[12]) / 2)) if "weighted" in n else None), -56, 6, dict(mains="ouvertes")
    if "machine" in n and "assisted" not in n: return X_.presse_triceps, mt.presse_triceps, -60, 4, {}
    if "shrug" in n: return (lambda c, q: g_dips(droit=True)(c, 0) if q < .01 else _hausse_dips(c, q)), mt.dips, 150, 2, {}
    if "straight bar" in n or "korean" in n: return g_dips_barre("korean" in n), (lambda f, d, m, p, q, E: (m.tube(V(-.52, 1.10, 0), V(.52, 1.10, 0), .0175, m.t["poids"]), [f.tube(V(s * .52, 0, 0), V(s * .52, 1.12, 0), .03, f.t["cadre"]) for s in (-1, 1)])), -50, 2, {}
    if "assisted" in n and l[5] == "machine": return TR.g_dips_assistes, TR.M_assistee(True), 146, 4, {}
    ring = "ring" in n; g = g_dips(penche=(12, 40) if "chest" in n else (6, 24)); return g, tout(M_sangles(2.45, 0, .26, True) if ring else mt.dips, M_charge() if "weighted" in n else None, M_bande_dips() if "band" in n or "assisted" in n else None), -52, 2, {}
def _hausse_dips(c, q):
    p = g_dips(droit=True)(c, 0); return figure_dips_shrug(c, q)
def figure_dips_shrug(c, q):
    y, m = 1.12, .275; yw = y + .078; L = L_(c) * .996; h = mel(.075, -.035, q); dos, dev = _buste(3); nu = V(0, yw + math.sqrt(L * L - (m - c.epaule) ** 2) - h, .01); b = nu - dos * c.tronc; ch = [b + V(X[0] * .08, -(c.femur + c.tibia) * .99, .02) for X in COTE]
    return figure(c, b, dos, dev, ch, [AVANT, AVANT], [V(X[0] * m, yw, 0) for X in COTE], [-AVANT] * 2, [-X for X in COTE], pointes=[unit(BAS * .9 + AVANT * .3) * c.pied] * 2, doigts=(BAS, BAS), epaules=((h, 0), (h, 0)), cou=.65)
def M_bande_dips():
    def x(f, d, m, p, q, E): k = (p.J[9] + p.J[12]) / 2; [m.tube(V(s * .26, 1.12, .05), k + V(s * .04, .03, 0), .0085, (196, 92, 74), reflet=False) for s in (-1, 1)]
    return x
@regle(r"crossover|cable.*fl(y|ye|yes)\b|cable iron cross|cable flye|fly.*cable", "pectoraux")
def _(l, n):
    u = G if une_(n) else None
    if re.search("lying|flat bench|incline", n): i = incline_(n); return g_ecarte(i, une=u), tout(M_banc(i), M_poulie([(-.92, .42, -.40), (.92, .42, -.40)], "etrier", une=u, col=True, haut=1.5)), -40, 20, {}
    h, f_ = (2.0, -.62) if re.search("high|cross", n) and not re.search("low-to-high|^low cable", n) else (.42, .10) if re.search("low", n) else (1.28, -.10)
    if re.search("low-to-high|^low cable", n): h, f_ = .42, .10
    if "seated" in n: return g_ecarte_poulie(1.05, -.06, u, "assis"), tout(M_banc(82), M_poulie([(-.95, 1.05, -.32), (.95, 1.05, -.32)], "etrier", une=u)), -40, 6, {}
    return g_ecarte_poulie(h, f_, u, "genoux" if "kneeling" in n else "debout"), M_poulie([(-.95, h, -.32), (.95, h, -.32)], "etrier", une=u), -42, 4, dict(buste="kneeling" not in n)
@regle(r"butterfly$|pec deck|machine chest fly", "pectoraux")
def _(l, n): return g_ecarte_poulie(1.02, -.06, None, "assis"), M_papillon(), -44, 7, {}
@regle(r"band.*fl(y|ye)|suspension chest fly|trx y-fly", "pectoraux epaules")
def _(l, n):
    if "band" in n: h = .30 if "incline" in n else 1.28; return g_ecarte_poulie(h, .10 if h < 1 else -.08), M_bande([(-.95, h, -.32), (.95, h, -.32)]), -42, 4, dict(buste=True)
    return None
def jambes_au_sol(g):
    """Couché par terre, les jambes allongées, un peu écartées, les orteils en l'air."""
    def h(c, q):
        p = g(c, q)
        for i, s in ((D, -1), (G, 1)): ha = p.J[8 + 3 * i]; ch = V(s * .20, c.cheville * .85, ha[2] + (c.femur + c.tibia) * .975); p.J[9 + 3 * i] = X_.deux_os(ha, ch, c.femur, c.tibia, HAUT); p.J[10 + 3 * i] = ch; p.J[19 if i == D else 18] = ch + unit(V(s * .30, .90, .30)) * c.pied
        return p
    return h
@regle(r"around the world", "pectoraux")
def _(l, n): return g_leve("allonge", (1, -.55, .05), (.55, 1, .05), (0, 0, 1), (0, 0, 1), monde=False, coude0=(.3, 0, -.9), coude1=(.3, 0, -.9)), tout(M_banc(0), M_halteres()), -44, 22, {}
@regle(r"fl(y|ye|yes)\b", "pectoraux")
def _(l, n):
    if "low" in n and "incline" not in n: return g_leve("debout", (.25, -1, .1), (-.25, .10, .95), (0, 0, 1), (0, 1, 0), une=G if une_(n) else None, coude0=(.2, 0, -.9), coude1=(.8, -.4, 0)), M_halteres(True, seul=G if une_(n) else None), -40, 4, dict(buste=True)
    i = incline_(n); s = "floor" in n or "bodyweight" in n; return jambes_au_sol(g_ecarte(i, s)) if s else g_ecarte(i, s), tout(M_support("tapis", z0=-1.0, z1=1.05) if s else M_banc(i), M_halteres() if "bodyweight" not in n else M_barre(.11, .16, .24)), -44, 20, {}
@regle(r"pullover|pull-over", "pectoraux dos triceps")
def _(l, n):
    s = "floor" in n; bar = l[5] == "barre"; pl = .80 if "bent-arm" in n else .93
    if l[5] == "machine": return None
    if "triceps" in n: pl = .74
    t = M_barre(.11, .44, .56) if bar else M_plaque(False) if "plate" in n else (M_kettle_deux() if l[5] == "kettlebell" else M_haltere_deux()); return g_pullover(0, pl, s, .20 if bar else .055, bar), tout(M_support("tapis", z0=-1.2, z1=.62) if s else M_banc(0), t), -64, 12, {}
def M_haltere_deux(vert=False):
    """Un haltère tenu à deux mains par un bout."""
    def x(f, d, m, p, q, E): a, b = p.prise[D], p.prise[G]; c = (a[0] + b[0]) / 2; u = unit(a[2] + b[2]); g = c + u * .115; u_ = u; haltere((g, u_, HAUT, GA), m, m, .072)
    return x
def M_kettle_deux():
    def x(f, d, m, p, q, E): a, b = p.prise[D], p.prise[G]; kettle(((a[0] + b[0]) / 2, GA, a[2], a[3]), m, m, .085, unit(a[2] + b[2]))
    return x
def _presse(l, n):
    e = l[5]; i = incline_(n); s = "floor" in n; u = G if une_(n) else None; close = "close" in n; m = .165 if close else .48 if "wide" in n else .385; inv = "reverse" in n; acc = []
    if "chain" in n: acc.append(M_chaines())
    if "band" in n and e != "elastique": acc.append(M_bandes_barre())
    if "board" in n: acc.append("planche")
    if "pin" in n: acc.append("cage")
    sol = M_support("tapis", z0=-1.0, z1=.62) if s else M_banc(i); d = .02 if "guillotine" in n else .10 if i > 5 else .20 if i < 0 else .165
    if e in ("haltere", "kettlebell") : t = "neutre" if re.search("neutral|hammer|poliquin|close|kettle", n) or e == "kettlebell" else "pro"; return g_presse(i, .1 if close else .385, t, sol=s, une=u, larsen="larsen" in n), tout(sol, (M_halteres(seul=u) if e == "haltere" else M_kettles(u, lambda p, q, k: -p.prise[k][3] * .5 + BAS * .8))), *COUCHE, {}
    if e in ("poulie", "elastique"): P0 = [(-.62, .30, -.46), (.62, .30, -.46)]; return g_presse(i, tenue="pro", une=u), tout(sol, M_poulie(P0, "etrier", haut=1.4) if e == "poulie" else M_bande(P0)), -56, 18, {}
    smith = "smith" in n or e == "machine"; g = g_presse(i, m, "barre", inv, s, None, d, "larsen" in n, bas=.165 if re.search("spoto|board|pin", n) else .135)
    def planche(f, d, m_, p, q, E):      # à plat sur la poitrine : la barre s'y arrête
        b = (g(_corps(), 0).prise[D][0] + g(_corps(), 0).prise[G][0]) / 2; m_.boite(V(0, b[1] - .014 - .034, b[2]), GA, HAUT, AVANT, (.065, .034, .17), (206, 178, 134))
    dessous = [M_cage_sous(g) if a == "cage" else planche for a in acc if isinstance(a, str)]; return g, tout((lambda f, d_, m_, p, q, E: mt.chandelles(f, i)) if not (s or smith or "pin" in n) else None, sol, M_smith() if smith else None, *dessous, M_barre(), *[a for a in acc if not isinstance(a, str)]), *COUCHE, {}
@regle(r"bench press|floor press|board press|spoto|larsen press|bench \(|california press|jm press|dumbbell press|poliquin press|dumbbell.*press|chest press|ez-bar press|glute bridge press|incline press|decline bench", "pectoraux triceps")
def _(l, n):
    if "french press" in n and re.search("seated|standing", n): return _tete(l, n)      # derrière la tête, pas couché
    if re.search("california|jm press", n): return g_extension("allonge", (74, 4), (118, 12), "pro", .19, bras1=(92, 4)), tout(M_banc(0), M_smith() if "smith" in n else None, M_barre(.11, .44, .56)), -62, 14, {}
    return _presse(l, n)

# ---------------------------------------------------------------- triceps
@regle(r"push-?down|pressdown|single arm tricep|one arm tricep extension|single-arm cable extension|one-arm cable pushdown", "triceps")
def _(l, n):
    u = D if une_(n) else None; P0 = (-.18 if u is not None else 0, 2.03, .50); inv = "reverse" in n; corde = re.search("rope", n); v = "v-bar" in n
    if l[5] == "elastique": return g_extension("debout:8", (5, 3), (104, 10), "marteau", .11), M_bande((0, 2.05, .46)), 56, 3, dict(buste=True)
    if u is not None: return g_extension("debout:6", (5, 3), (108, 9), "sup" if inv else "marteau", une=u), M_poulie(P0, "etrier", une=u), 54, 3, dict(buste=True)
    if corde: return X_.pousse_corde, mt.pousse_corde, 56, 3, dict(buste=True)
    return g_extension("debout:8", (5, 3), (106, 9), "sup" if inv else "marteau" if v else "pro", .085 if v else .17), M_poulie(P0, "v" if v else "barre", demi=.24), 54, 3, dict(buste=True)
@regle(r"kickback", "triceps")
def _(l, n):
    if n == "one-arm dumbbell seated kickback": return TR.g_kickback_banc, tout(M_banc_plat(.46, -.62, .62, .14), M_halteres(seul=G)), -116, 8, {}
    u = G if re.search("one-arm|triceps cable|seated", n) and "double" not in n else None; e = l[5]; p = "penche-assis:58" if "seated" in n else "penche:58"; g = g_extension(p, (-6, 4), (92, 6), "marteau", une=u, ou="corps")
    return g, tout(M_banc_plat(.46, -.30, .26, .16) if "seated" in n else None, M_poulie((.24 if u is not None else 0, .32, .95), "etrier", une=u) if e == "poulie" else M_kettles(u) if e == "kettlebell" else M_halteres(seul=u)), -112, 6, {}
@regle(r"skull crusher|lying.*extension|incline.*(triceps|skull)|tate press|french press|lying cable skull|triceps extension.*lying|barbell triceps pullover|decline.*(french|skull)", "triceps")
def _(l, n):
    e = l[5]; i = 36 if "incline" in n else -16 if "decline" in n else 0
    if re.search("seated|standing|horizontal", n): return _tete(l, n)
    if "tate" in n: return g_extension("allonge", (88, 38), (112, 10), "pro"), tout(M_banc(0), M_halteres()), -52, 18, {}
    bar = e in ("barre", "poulie"); g = g_extension(f"allonge:{i}" if i <= 0 else f"incline:{i}", (100, 0) if i < 20 else (128, 0), (112, 8), "pro" if bar else "marteau", .15 if bar else .16)
    return g, tout(M_banc(i), M_poulie((0, .35 if i < 20 else .4, -1.45), "barre", demi=.24) if e == "poulie" else M_barre(.11, .36, .47) if bar else M_halteres()), -64, 14, {}
def _tete(l, n):
    e = l[5]; assis_ = "seated" in n or "incline" in n; u = G if une_(n) else None; p = "assis:-4" if assis_ else "debout:4"; b = M_banc(80) if assis_ else None
    if "horizontal" in n: return g_extension("assis:-6", (92, 0), (112, 8), "pro", .15), tout(M_banc(80), M_poulie((0, 1.05, -.95), "barre", demi=.24)), -62, 6, {}
    if e == "poulie" and u is None and not assis_ and ("high pulley" in n or re.search(r"bar\b", n)): bar = re.search(r"bar\b", n); return g_extension("penche:40", (150, 4), (118, 8), "pro" if bar else "marteau", .13 if bar else .09), M_poulie((0, 2.02, -1.05), "barre" if bar else "corde", demi=.24), -112, 5, {}      # penché en avant, dos à la poulie haute
    if e == "poulie": bar = re.search(r"bar|ez", n); high = "high pulley" in n; return (X_.nuque_corde, mt.nuque_corde, -130, 4, dict(buste=True)) if not bar and u is None and not assis_ else (g_extension(p, (168, 2), (118, 10), "pro" if bar else "marteau", .13 if u is None else None, une=u), tout(b, M_poulie((.2 if u is not None else 0, .42, -.66), "barre" if bar else "etrier" if u is not None else "corde", une=u, demi=.24)), -128, 5, dict(buste=not assis_))
    if e == "elastique": return g_extension(p, (168, 2), (118, 10), "marteau", .09), tout(b, M_bande(sous=True, devant=False)), -128, 5, {}
    if u is not None: return g_extension(p, (170, 4), (122, 8), "marteau", une=u), tout(b, M_halteres(seul=u) if e == "haltere" else M_kettles(u)), -126, 5, dict(buste=not assis_)
    if e in ("haltere", "kettlebell"): return g_extension(p, (170, 0), (120, 8), "marteau", .055), tout(b, M_haltere_deux() if e == "haltere" else M_kettle_deux()), -150, 5, dict(buste=not assis_)      # les deux mains serrées : de plus loin derrière, sinon la tête cache un bras
    return g_extension(p, (170, 2), (118, 8), "pro", .15), tout(M_banc_plat(.42, -.28, .26, .17) if "seated" in n else b, M_barre(.11, .36, .47)), 36, 5, dict(buste=not assis_)      # de face : la barre passe derrière la tête, les deux mains se voient
@regle(r"overhead.*(extension|triceps)|triceps.*overhead|french press|seated triceps extension|standing.*(triceps|ez-bar) extension|ez-bar (seated|standing)|katana|triceps extension|cross.*triceps|horizontal french", "triceps")
def _(l, n):
    e = l[5]
    if "stretch" in n: return None
    if "cross" in n: u = G if une_(n) else None; return g_leve("debout", (.0, -.25, .55), (.95, -.62, .12), (-1, 0, 0), (0, 0, 1), une=u, coude0=(1, 0, 0), coude1=(0, 0, -1), l=.80) if False else g_extension("debout:3", (20, 28), (118, 6), "pro", une=u), M_poulie([(.75, 1.95, .30), (-.75, 1.95, .30)], "etrier", une=u), 30, 3, dict(buste=True)
    if e == "machine": return X_.presse_triceps if "smith" not in n else g_extension("allonge", (100, 0), (112, 8), "pro", .16), mt.presse_triceps if "smith" not in n else tout(M_banc(0), M_smith(), M_barre(.11, .44, .56)), -60, 5, {}
    if e == "autre": return g_ext_corps(), tout(M_sangles(2.2, .55, .12, "ring" in n)), -58, 4, {}
    return _tete(l, n)
def g_ext_corps():
    """Extension des triceps aux sangles : le corps gainé, penché en avant, les coudes se plient."""
    def g(c, q):
        l = c.tronc + c.femur + c.tibia; a = rad(mel(52, 40, 1 - q)); dos = AVANT * math.cos(a) + HAUT * math.sin(a); dev = unit(np.cross(GA, dos)); dev = dev if dev[1] < 0 else -dev; P = V(0, .10, -.72); b = P + dos * (c.femur + c.tibia - .001)
        S = dict(bassin=b, dos=dos, dev=dev, chev=[P + X * .08 for X in COTE], genoux=[AVANT, AVANT]); po, co, pa = [], [], []
        for i in (D, G): ep, k_, w, k, v = _angle(c, S, i, 100, 0, mel(8, 105, 1 - q)); po.append(w); co.append(vers(ep, k_, w)); pa.append(-k)
        return figure(c, poignets=po, coudes=co, paumes=pa, pointes=[unit(AVANT * .8 - HAUT * .5) * c.pied] * 2, tete=rad(-6), cou=.1, **S)
    return g

# ---------------------------------------------------------------- biceps et avant-bras
def M_pupitre(une=None):
    """Le pupitre à curl : un siège, un coussin incliné sous les bras."""
    def x(f, d, m, p, q, E):
        f.tube(V(0, .05, -.18), V(0, .05, .62), .032, f.t["cadre2"]); siege(f, .395); co, ep = ((p.J[3] + p.J[6]) / 2, (p.J[2] + p.J[5]) / 2) if une is None else (p.J[3 + 3 * une], p.J[2 + 3 * une]); u = unit(co - ep); u = unit(u * np.array([0, 1, 1])); n = unit(np.cross(u, GA)); n = n if n[1] > 0 else -n; ce = V(0, 0, 0) + ep * np.array([0, 1, 1]) + u * .245 - n * .098; pied = ce - n * .05 + u * .02
        f.tube(V(0, .07, .54), pied, .030, f.t["cadre"]); f.tube(V(-.24, .04, .56), V(.24, .04, .56), .026, f.t["cadre2"]); m.tube(V(0, .52, .54 + (pied[2] - .54) * (.52 - .07) / (pied[1] - .07)), pied, .030, m.t["cadre"], bouts=False); m.coussin(ce, GA, u, n, (.25, .135, .036))
    return x
def M_ecarte_araignee(incl): return M_banc_ventre(incl)
def _outil_curl(l, n, u, mx=.235):
    """Ce qui est dans les mains pour un curl, selon l'exercice. -> (matériel, prise, écart des mains)"""
    e = l[5]; ez = "ez" in n; serre = "close" in n; large = "wide" in n; mx = .10 if serre else .33 if large else (.16 if ez else mx); inv = "reverse" in n and "reverse curl" in n or "reverse grip" in n or ("ez-bar reverse" in n)
    if e == "barre": return M_barre(.110, max(mx + .20, .40), max(mx + .32, .52)), "pro" if inv else "sup", mx
    if e in ("haltere",): return M_halteres(True, seul=u), "marteau" if "hammer" in n else "pro" if "reverse" in n else "sup", None
    if e == "kettlebell": return M_kettles(u, cache=True), "sup", None
    if e == "elastique": return M_bande(sous=True, une=u), "marteau" if "hammer" in n else "sup", None
    return None, "sup", mx
@regle(r"wrist (curl|roll|roller)|wrist dumbbell curl|finger curl|forearm curl|wrist twist|reverse wrist", "avant_bras")
def _(l, n):
    if re.search("twist|push", n): return None
    e = l[5]; u = G if une_(n) else None; pr = "pro" if re.search("reverse|palms-down|back wrist", n) else "marteau" if "neutral" in n else "sup"; st = "standing" in n
    if "back wrist" in n: pr = "sup"
    if "roll" in n: return _rouleau(), M_rouleau_cable() if e == "poulie" else (lambda f, d, m, p, q, E: (m.tube(p.prise[D][0] + GA * -.08, p.prise[G][0] + GA * .08, .021, (206, 178, 134)), m.tube((p.prise[D][0] + p.prise[G][0]) / 2, (p.prise[D][0] + p.prise[G][0]) / 2 + BAS * mel(.75, .22, q), .006, m.t["corde"]), m.disque((p.prise[D][0] + p.prise[G][0]) / 2 + BAS * (mel(.75, .22, q) + .10), AVANT * .6 + GA, .10, .036, m.t["poids"]))), 46, 4, dict(buste=True)
    g = g_poignets(pr, une=u, debout_=st); t = M_barre(.135) if e == "barre" else M_halteres(seul=u) if e == "haltere" else M_poulie((0, .25, .95), "barre", demi=.22) if e == "poulie" else M_machine_poignets() if e == "machine" else M_barre(.110, .38, .50); assis_ = M_banc_plat(.40, -.30, .26, .17)
    return g, tout(None if st else assis_, t), (-52 if not st else 44), 8 if not st else 3, dict(buste=st)
def M_rouleau_cable(P=(0, .15, 1.02)):
    """Le rouleau tenu à bout de bras enroule le câble d'une poulie basse, devant."""
    def x(f, d, m, p, q, E): P_ = V(*P); c = (p.prise[D][0] + p.prise[G][0]) / 2; m.tube(p.prise[D][0] - GA * .08, p.prise[G][0] + GA * .08, .021, (206, 178, 134)); m.tube(c - GA * mel(.012, .030, q), c + GA * mel(.012, .030, q), mel(.024, .032, q), m.t["acier"]); m.cable([c, P_]); colonne(f, 0, P_[2] + .28, mel(0, .42, q)); f.tube(V(0, P_[1], P_[2] + .26), P_, .020, f.t["cadre2"]); poulie(f, P_)
    return x
def M_machine_poignets():
    """Les poignets tournent dans l'axe d'un levier chargé de disques, de chaque côté."""
    def x(f, d, m, p, q, E):
        w = (p.J[4] + p.J[7]) / 2; g = (p.prise[D][0] + p.prise[G][0]) / 2; u = unit(V(0, g[1] - w[1], g[2] - w[2])); m.tube(V(-.31, g[1], g[2]), V(.31, g[1], g[2]), .0165, m.t["poids"])
        for s in (-1, 1): t = m if (s == 1) == (E["pres"] == G) else f; a = V(s * .31, w[1], w[2]); t.tube(V(s * .31, .05, w[2] - .02), a, .030, t.t["cadre"]); t.tube(a, a + u * .21, .022, t.t["cadre"]); (d if t is m else t).disque(a + u * .20 + GA * s * .05, GA, .125, .042, t.t["poids"]); t.disque(a, GA, .036, .05, t.t["cadre2"], trou=False); f.tube(V(s * .31, .04, w[2] - .42), V(s * .31, .04, w[2] + .24), .028, f.t["cadre2"])
        f.tube(V(-.31, .04, w[2] + .22), V(.31, .04, w[2] + .22), .028, f.t["cadre2"])
    return x
def _rouleau():
    def g(c, q):
        b = P_debout(c, penche=2)
        def f(i, X, ep): w = ep + unit(AVANT + X * -.18) * L_(c) * .97; return w, X * .5 + BAS, BAS, unit(AVANT + BAS * .3 * math.sin(q * math.pi * 6 + (0 if i == D else math.pi)))
        return mains(c, b, f)
    return g
@regle(r"pronation|supination$", "avant_bras")
def _(l, n):
    a, z = (-70, 70) if "sup" in n else (70, -70)
    def g(c, q):
        b = P_assis(c, 30, .48, .36, .16)
        def f(i, X, ep): ge = b["bassin"] + X * .13 + AVANT * (c.femur * .985); w = ge + V(0, .075, .075); t = mel(a, z, q); return w, BAS + X * .4 - AVANT * .4, unit(-X * cs(t) + HAUT * sn(t)), AVANT
        return mains(c, b, f, G, "corps", cou=.4, tete=rad(6))
    return g, tout(M_banc_plat(.40, -.30, .26, .17), M_halteres(seul=G)), -50, 8, {}
@regle(r"carry|farmer|suitcase", None)
def _(l, n): return None
@regle(r"curl", "biceps avant_bras")
def _(l, n):
    e = l[5]; u = None; mach = e == "machine"; alt = "altern" in n
    if une_(n) or re.search("concentration|cross body", n): u = G
    if n == "single dumbbell curl": return g_flexion("debout:2", (4, 4), (22, 8), th=(16, 124), prise="marteau", mx=.055), M_haltere_deux(), 30, 3, dict(buste=True)
    t, pr, mx = _outil_curl(l, n, u); t = tout(t, M_bande(sous=True)) if "with band" in n else t; th = (14, 132); b = None; opt = dict(buste=True); tour, pl = 44, 3; k = dict(une=u, alterne=alt, prise=pr, mx=mx if u is None else None)
    if "21s" in n or "strict" in n or "cheat" in n or "arm blaster" in n: pass
    if "bottom-half" in n: th = (14, 88)
    if "zottman" in n: k["prise"] = "sup"
    if "supinated" in n and "preacher" not in n: k["vrille"] = True
    if e == "poulie":
        P0 = (0, .16, .66); rope = "rope" in n or "hammer" in n; pr = "marteau" if rope else ("pro" if "reverse" in n else "sup"); k.update(prise=pr, mx=None if u is not None else (.10 if rope else .20))
        if "hercules" in n: return g_flexion("debout:0", (90, 82), th=(10, 118), prise="sup"), M_poulie([(-1.0, 1.55, .05), (1.0, 1.55, .05)], "etrier"), 14, 3, dict(buste=True)
        if "bayesian" in n: s = "seated" in n; uu = None if "seated" in n else G; return g_flexion("incline:62" if s else "debout:4", (-28, 6), bras1=(-18, 6), th=(10, 128), prise="sup", une=uu), tout(M_banc(62) if s else None, M_poulie([(-.26, .30, -.80), (.26, .30, -.80)], "etrier", une=uu)), -58, 4, dict(buste=not s)
        if "lying" in n: return g_flexion("allonge:0", (10, 5), th=(8, 128), prise="sup", mx=.18), tout(M_banc(0), M_poulie((0, .30, 1.35), "barre", demi=.24)), -60, 12, {}
        if "squatting" in n: return g_curl_accroupi(), M_poulie((0, .12, .92), "barre", demi=.24), -62, 5, {}
        t = M_poulie(P0, "corde" if rope and u is None else "etrier" if u is not None else "barre", une=u, demi=.26)
    if e == "autre": return g_curl_sangles(), M_sangles(2.25, 1.15, .12), -60, 4, {}
    if "drag" in n: k["drag"] = True; k.pop("alterne"); k["mx"] = mx or .24
    if "reverse" in n and e == "barre" and "preacher" not in n and "spider" not in n: k["prise"] = "pro"
    post = "debout:2"; br = (3, 6)
    if re.search("preacher|curl machine|machine biceps|scott", n):
        post, br, th = "assis:17", (50 + 17, 3), (16, 112); b = M_pupitre(u); opt, tour, pl = {}, -40, 8
        if mach: return (X_.curl_pupitre, mt.curl_pupitre, -74, 4, {}) if u is None else (g_flexion(post, br, th=th, prise="sup", une=u, ou="corps"), tout(b, M_levier_curl()), -70, 5, {})
        if e == "poulie": t = M_poulie((0, .20, 1.15), "barre", demi=.24)
        if u is None and k["mx"] is None: k["mx"] = .17      # les deux bras parallèles sur le pupitre
    elif re.search("spider|prone incline|lying against", n): post, br, b = "ventre:45", (47, 2), M_banc_ventre(45); opt, tour, pl = {}, -58, 6; t = M_poulie((0, .20, 1.1), "barre", demi=.24) if e == "poulie" else t; th = (8, 122); k["mx"] = k["mx"] and .15
    elif "incline" in n or "seated incline" in n: post, br, b = "incline:52", (-36, 5), M_banc(52); opt, tour, pl = {}, -56, 6; k["ou"] = "corps"; t = M_poulie((0, .20, 1.10), "barre", demi=.26) if e == "poulie" else t; br = (-10, 4) if e == "poulie" else br; th = (8, 126)
    elif "concentration" in n:
        return X_.bras_imposes(g_concentration("marteau" if "hammer" in n else "sup")), tout(M_banc_plat(.42, -.30, .26, .17), M_halteres(seul=G)), -46, 6, {}
    elif "seated" in n: post, b = ("assis:-4", M_banc(82)) if alt else ("assis:-2", M_banc_plat(.44, -.30, .22, .17)); opt, tour, pl = {}, -26, 5
    elif "wall" in n: b = M_support("mur", z=-.19); opt, tour = {}, -50
    if "cross body" in n: return g_leve("debout:2", (.12, -1, .06), (-.42, -.05, .40), (-1, 0, 0), (-.4, 0, -.9), une=G, l=.60) if False else g_flexion("debout:2", (6, 6), th=(12, 124), prise="marteau", alterne=True, bras1=(16, -16)), M_halteres(True), -24, 4, dict(buste=True)
    g = g_flexion(post, br, th=th, **k); return g, tout(b, t), tour, pl, opt
def M_levier_curl():
    """Le bras de la machine, à l'intérieur du bras (derrière lui, vu de ce côté) : on voit l'avant-bras et la main sur sa poignée."""
    def x(f, d, m, p, q, E): co, g = p.J[6], p.prise[G][0]; x_ = g[0] - .12; a = V(x_, co[1], co[2]); k = V(x_, g[1], g[2]); f.disque(a, GA, .05, .05, f.t["acier"], trou=False); f.tube(a, k, .020, f.t["cadre"]); f.disque(a + (k - a) * .52 - GA * .05, GA, .13, .045, f.t["poids"]); f.tube(k, g + GA * .07, .0165, f.t["poids"]); m.tube(g + GA * .045, g + GA * .075, .0165, m.t["poids"])
    return x
def g_concentration(prise="sup"):
    """Curl concentré : assis, penché, le coude gauche contre l'intérieur de la cuisse."""
    def g(c, q):
        b = P_assis(c, 48, .48, .40, .24); ge = b["bassin"] + GA * .24 + AVANT * .40 + HAUT * .0; e = ge + V(-.085, .02, -.03); ep = epaule(c, b, G); e = ep + unit(e - ep) * c.bras; s0, s1 = unit(BAS + AVANT * .10 - GA * .05), unit(HAUT * .84 - GA * .46 + AVANT * .14); u = arc(s0, unit(AVANT * .75 - GA * .45 + HAUT * .1), min(1, q * 2)) if q < .5 else arc(unit(AVANT * .75 - GA * .45 + HAUT * .1), s1, q * 2 - 1); w = e + u * c.avantbras; k = unit(np.cross(GA + AVANT * .4, u)); k = k if k @ (HAUT - GA * .3 - AVANT * .3 + AVANT * (1 - q)) > 0 else -k
        kd = b["bassin"] - GA * .22 + AVANT * .30 + HAUT * .09
        return fin(b, c, [kd, w], [-GA + HAUT * .3, vers(ep, e, w)], [BAS, k if prise == "sup" else GA * -1], do=(unit(AVANT + GA * .3), None), tete=rad(10), cou=.3)
    return g
def g_curl_accroupi():
    def g(c, q):
        dos, dev = _buste(24); b = dict(bassin=V(0, .34, -.16), dos=dos, dev=dev, chev=[V(X[0] * .17, c.cheville, 0) for X in COTE], genoux=[unit(AVANT + X * .4) for X in COTE])
        def f(i, X, ep): ep, co, w, k, v = _angle(c, b, i, 74, -4, mel(14, 122, q)); w = w + X * (.10 - w @ X); return w, vers(ep, co, w), k, None
        return mains(c, b, f, cou=.5)
    return g
def g_curl_sangles():
    """Curl aux sangles : le corps droit penché en arrière, les avant-bras le ramènent."""
    def g(c, q):
        l = c.tronc + c.femur + c.tibia; a = rad(mel(118, 104, q)); dos = AVANT * math.cos(a) + HAUT * math.sin(a); dev = unit(np.cross(dos, GA)); dev = dev if dev[2] > 0 else -dev; P = V(0, .085, .35); b = P + dos * (c.femur + c.tibia - .001); S = dict(bassin=b, dos=dos, dev=dev, chev=[P + X * .09 for X in COTE], genoux=[HAUT + AVANT, HAUT + AVANT])
        def f(i, X, ep): ep, co, w, k, v = _angle(c, S, i, 88, 2, mel(6, 112, q)); return w, vers(ep, co, w), k, None
        return mains(c, S, f, cou=.3)
    return g

# ---------------------------------------------------------------- épaules et trapèzes
@regle(r"face pull|^cable (rope )?rear[- ]delt rows?$", None)
def _(l, n):
    e = l[5]; P = {"seated": "sol-assis", "bent over": "penche:75", "lying": "allonge"}; post = next((v for k, v in P.items() if k in n), "debout:-3"); lie = post == "allonge"; h = 1.62
    def g(c, q):
        b = _post(c, post)
        def f(i, X, ep):
            av = AVANT if post != "penche:75" else BAS
            if lie: av = HAUT
            w0 = ep + X * (.07 - c.epaule) + unit(av + HAUT * (.16 if not lie else 0)) * L_(c) * .975; tet = b["bassin"] + unit(b["dos"]) * (c.tronc + .19) + unit(b["dev"]) * .16; w1 = tet + X * .21; return mel(w0, w1, q), X * .95 + unit(b["dos"]) * .15 - unit(b["dev"]) * .25, (-X * (1 - q) - unit(b["dev"]) * 0 + unit(b["dos"]) * -.2 + (AVANT if not lie else HAUT) * q * .6), None
        return mains(c, b, f, cou=.6 if not lie else .1)
    if e in ("autre", "poids_corps"): return g_face_sangles(), M_sangles(2.25, 1.25, .12, "ring" in n), -118, 4, {}
    if e == "haltere": return g_rowing("penche:78", .34, "pro", (.50, .16), coude=1.4), M_halteres(), -122, 10, {}
    P0 = (0, h if "assis" not in post else .98, 1.15 if "assis" not in post else 1.42) if not lie else (0, 2.05, -.35); return g, tout(M_support("tapis", z0=-.30, z1=1.0) if "assis" in post else M_banc(0) if lie else None, M_bande(P0) if e == "elastique" else M_poulie(P0, "corde")), 132 if not lie else -60, 5 if not lie else 14, dict(buste=post.startswith("debout"), vue="dos" if not lie else "face")
def g_face_sangles():
    def g(c, q):
        l = c.tronc + c.femur + c.tibia; a = rad(mel(124, 108, q)); dos = AVANT * math.cos(a) + HAUT * math.sin(a); dev = unit(np.cross(dos, GA)); dev = dev if dev[2] > 0 else -dev; P = V(0, .085, .35); b = P + dos * (c.femur + c.tibia - .001); S = dict(bassin=b, dos=dos, dev=dev, chev=[P + X * .09 for X in COTE], genoux=[HAUT + AVANT, HAUT + AVANT])
        def f(i, X, ep): w0 = ep + X * (.07 - c.epaule) + unit(dev + dos * .1) * L_(c) * .98; w1 = b + dos * (c.tronc + .17) + dev * .15 + X * .22; return mel(w0, w1, q), X * .95 - dev * .2, -X * (1 - q) + BAS * .4 + dev * q * .5, None
        return mains(c, S, f, cou=.3)
    return g
@regle(r"pull[- ]apart|warm-up dynamic", None)
def _(l, n): return g_leve("debout:0", (-.18, .02, 1), (1, .02, .10), (0, -1, 0), (0, -1, 0), coude0=(.6, -.5, 0), coude1=(0, -.5, -.8)), (lambda f, d, m, p, q, E: (m.tube(p.prise[D][0], p.prise[G][0], .0075, (196, 92, 74), reflet=False))), 28, 6, dict(buste=True)
@regle(r"pass through", None)
def _(l, n): return g_leve("debout:0", (.55, -.75, .45), (.55, .80, -.40), (0, 0, -1), (0, 0, 1), coude0=(0, 0, -1), coude1=(0, 0, 1)), (lambda f, d, m, p, q, E: m.tube(p.prise[D][0], p.prise[G][0], .0075, (196, 92, 74), reflet=False)), 34, 4, dict(buste=True)
@regle(r"(external|internal) rotation|external rot|cuban rotation", "epaules dos pectoraux")
def _(l, n):
    e = l[5]; ext = "external" in n or "cuban" in n
    if "hip" in n: return None
    if "side lying" in n: return None
    if "cuban" in n: return g_cuban(False), M_halteres(), 24, 4, dict(buste=True)
    if "90" in n: return g_rotation(ecarte=True, dehors=ext), M_poulie((-.42, 1.12 if ext else 1.62, .84 if ext else -.84), "etrier", une=D), 48, 4, dict(buste=True)
    if e == "haltere": return g_rotation("assis:0", True, True), tout(M_banc_plat(.42, -.28, .26, .17), M_halteres(seul=D)), 48, 5, {}
    P0 = (.80, 1.12, .16) if ext else (-.95, 1.12, .16); return (X_.rotation_basse if ext else g_rotation(dehors=False)), (M_bande([P0, P0]) if e == "elastique" else M_poulie(P0, "etrier", une=D)) if not (e == "elastique") else (lambda f, d, m, p, q, E: f.tube(V(*P0), p.prise[D][0], .0075, (196, 92, 74), reflet=False)), 148 if ext else 28, 4, dict(buste=True, **(dict(cache=True) if ext else {}))
def g_cuban(presse=True):
    """Développé cubain : tirage menton, les avant-bras basculent vers le haut, puis les bras se tendent."""
    def g(c, q):
        b = P_debout(c, penche=2); t = q * (3 if presse else 2)
        def f(i, X, ep):
            e0, e1 = ep + unit(BAS + X * .12) * c.bras, ep + unit(X * .97 + AVANT * .18) * c.bras
            if t <= 1: e = ep + arc(unit(e0 - ep), unit(e1 - ep), t) * c.bras; w = e + unit(BAS + X * .04) * c.avantbras; return w, vers(ep, e, w + X * .001), -AVANT, None
            if t <= 2: ps = rad(mel(-90, 88, t - 1)); s = AVANT * math.cos(ps) + HAUT * math.sin(ps); w = e1 + s * c.avantbras; return w, vers(ep, e1, w), BAS * math.cos(ps) + AVANT * math.sin(ps), None
            w0 = e1 + HAUT * c.avantbras; w1 = ep + V(X[0] * .03, L_(c) * .99, .03); w = mel(w0, w1, t - 2); return w, X * .9 + BAS * .3, AVANT, None
        return mains(c, b, f)
    return g
@regle(r"upright row|high pull|sumo high pull", "epaules trapezes dos quadriceps")
def _(l, n):
    e = l[5]; u = None; k = e == "kettlebell"
    if "sumo" in n: return None
    if "high pull" in n: return None
    m = .10 if "narrow" in n or k else .30 if "wide" in n else .21; t = M_barre(.135, .53, .66) if e == "barre" else M_halteres() if e == "haltere" else M_kettle_deux() if k else M_poulie((0, .14, .45), "barre", demi=.24) if e == "poulie" else M_bande(sous=True) if e == "elastique" else tout(M_smith(), M_barre(.135, .53, .66))
    return g_menton(.055 if k else m if e != "haltere" else .17), t, 32, 4, dict(buste="smith" not in n)
@regle(r"shrug", None)
def _(l, n):
    e = l[5]
    if re.search("dip|inverted|kelso", n): return (g_rowing("ventre:35", .22, "neutre", (.17, .165)) if False else _kelso(), tout(M_banc_ventre(35), M_halteres()), -122, 7, {}) if "kelso" in n else None
    if "landmine" in n: return g_hausse("debout:10", .05, "barre"), M_landmine((0, .04, 1.45), .06), -140, 6, {}
    s = "seated" in n; der = "behind" in n; bar = e in ("barre", "machine") and not re.search("trap bar", n) or n == "low-cable shrug" or n == "cable shrug"; g = g_hausse("assis:0" if s else "debout:3", .27, "barre" if bar else "halt", der)
    t = M_barre(.205, .53, .68, "ffd") if e == "barre" and "trap" not in n and "landmine" not in n else M_trap() if "trap" in n else M_halteres() if e == "haltere" else M_kettles() if e == "kettlebell" else tout(M_smith(), M_barre(.205, .53, .68, "ffd")) if "smith" in n else _devant_lui(M_poulie((0, .12, .55), "barre", demi=.34)) if e == "poulie" else M_epaules_mollets() if "calf-machine" in n else M_leviers_bas() if e == "machine" else M_barre(.205, .53, .68)
    if der: t = _derriere(t)
    return g, tout(M_banc_plat(.42, -.28, .26, .17) if s else None, t), 150 if not s else -128, 5, dict(buste=not s and "smith" not in n)
def M_epaules_mollets():
    """La machine à mollets, pour hausser les épaules : ses coussins posés dessus montent avec elles."""
    def x(f, d, m, p, q, E):
        e = [p.J[2 + 3 * i] for i in (D, G)]; h = (e[0] + e[1]) / 2
        for i, s in ((D, -1), (G, 1)): m.coussin(e[i] + V(-s * .020, .092, .01), GA, AVANT, HAUT, (.062, .115, .032)); f.tube(e[i] + V(-s * .035, .125, .10), V(s * .10, h[1] + .16, .42), .022, f.t["cadre"])
        f.tube(V(-.12, h[1] + .16, .42), V(.12, h[1] + .16, .42), .024, f.t["cadre"]); colonne(f, 0, .62, h[1] - 1.36, haut=2.0)
    return x
def _devant_lui(t):
    """Vu de dos, ce qu'il tient devant lui passe derrière son corps."""
    return lambda f, d, m, p, q, E: t(f, f, f, p, q, E)
def _derriere(t):
    return lambda f, d, m, p, q, E: t(m, d, m, p, q, E)
def _kelso():
    def g(c, q):
        b = P_ventre(c, 35); r = mel(.07, -.04, q)
        def f(i, X, ep): ep = ep + unit(b["dev"]) * r; return ep + BAS * L_(c) * .99, X * .3 - AVANT, -X, None
        return mains(c, b, f, ep=((0, r), (0, r)), cou=.35)
    return g
def M_trap():
    """La barre hexagonale : lui au milieu."""
    def x(f, d, m, p, q, E):
        a, b = p.prise[D][0], p.prise[G][0]; y = (a[1] + b[1]) / 2 - .03; z = (a[2] + b[2]) / 2; P = [V(-.33, y, z - .26), V(.33, y, z - .26), V(.50, y, z), V(.33, y, z + .26), V(-.33, y, z + .26), V(-.50, y, z)]
        for i in range(6): (f if i in (0, 1, 5) and E["pres"] == G or i == 0 else m).tube(P[i], P[(i + 1) % 6], .0155, m.t["acier"])
        for s in (-1, 1): t = m if (s == 1) == (E["pres"] == G) else f; t.tube(V(s * .33, y + .03, z - .1), V(s * .33, y + .03, z + .1), .0155, t.t["poids"]); t.tube(V(s * .50, y, z), V(s * .70, y, z), .020, t.t["acier"]); [t.disque(V(s * k, y, z), GA, .205, .038, t.t["poids"], trou=False) for k in ((.585, .630) if t.prof(V(s, 1, 0)) > t.prof(V(0, 1, 0)) else (.630, .585))]
    return x
def M_leviers_bas():
    def x(f, d, m, p, q, E):
        for i, s in ((D, -1), (G, 1)): g, l, a, n = p.prise[i]; t = m if i == E["pres"] else f; piv = V(s * .46, .87, -1.0); c = V(s * .44, g[1], g[2] - .10); f.tube(V(s * .46, .03, -1.0), piv, .028, f.t["cadre"]); t.tube(piv, c, .023, t.t["cadre"]); t.tube(c, V(s * .44, g[1], g[2] + .08), .018, t.t["cadre"]); t.tube(g - l * .07, g + l * .07, .0165, t.t["poids"]); t.disque(piv + (c - piv) * .6 + GA * s * .06, GA, .17, .045, t.t["poids"])
    return x
@regle(r"rear delt (row|rows)|high row$", "epaules")
def _(l, n):
    e = l[5]; t = M_barre(.135, .56, .70, "ffd") if e == "barre" else M_halteres() if e == "haltere" else M_poulie((0, .30, .95), "corde")
    return g_rowing("penche:68" if "seated" not in n else "penche-assis:64", .34, "pro", (.36, .16), coude=1.3), tout(M_banc_plat(.42, -.28, .26, .17) if "seated" in n else None, t), -122, 9, {}
@regle(r"reverse fl(y|ye|yes)|rear (delt|lateral)|bent[- ]over.*(lateral|raise|side)|rear-delt|low-pulley side|\bt raise|rear delt fly", "epaules dos")
def _(l, n):
    e = l[5]; u = G if une_(n) or "low-pulley side" in n else None; alt = "altern" in n
    if e == "machine": return g_leve("assis:4", (.10, 0, 1), (1, 0, -.12), (-1, 0, 0), (0, 0, 1) if False else (-1, 0, 0), l=.95, une=u, coude0=(.5, -.6, 0), coude1=(0, -.4, -.8)), M_papillon(True), 142, 6, {}
    inc = re.search("incline|chest supported|head on bench", n); post = "ventre:35" if inc else "penche-assis:66" if "seated" in n else "penche:74"
    b = M_banc_ventre(35) if inc else M_banc_plat(.42, -.28, .26, .17) if "seated" in n else None
    if e == "poids_corps" and "prone" in n: return None
    if e == "barre" and "raise" in n:      # une barre ne plie pas : tenue derrière le dos, bras tendus, elle s'éloigne vers l'arrière
        def g_(c, q):
            b0 = _post(c, "debout:14")
            def h(i, X, ep): a = rad(mel(16, 52, q)); u_ = BAS * math.cos(a) - AVANT * math.sin(a); return ep + u_ * L_(c) * .984 + X * .05, X * .9 - AVANT * .2, HAUT * math.sin(a) - AVANT * math.cos(a), None
            return mains(c, b0, h, cou=.6)
        return g_, M_barre(.135, .53, .66, "mmd"), -124, 6, {}
    g = g_leve(post, (.10, -.28, .95) if post != "penche:74" else (.06, -.22, .97), (1, .06, .04), (-1, 0, 0), (0, 0, 1), une=u, ou="hanche", alterne=alt, l=.96, coude0=(.3, .2, -.9), coude1=(0, 0, -1))
    if e == "poulie": P0 = [(.85, .22, .28), (-.85, .22, .28)] if post != "debout" else None; t = M_poulie(P0, "etrier", une=u)
    else: t = M_halteres(seul=u) if e == "haltere" else M_barre(.11, .44, .56, "ffd") if e == "barre" else None
    if e == "poulie" and re.search("cable rear delt fly|cable reverse flye|one-arm cable rear", n): g = g_leve("debout:0", (-.45, .02, .90), (1, 0, .05), (-1, 0, 0), (-1, 0, 0), une=u, l=.95, coude0=(.8, -.4, 0), coude1=(0, -.4, -.8)); return g, M_poulie([(.95, 1.55, .35), (-.95, 1.55, .35)], "etrier", une=u), 150, 4, dict(buste=True)
    return g, tout(b, t), -124, 12, {}
@regle(r"y[- ]?raise|y raise|y press|trap y", "epaules trapezes dos")
def _(l, n):
    e = l[5]
    if e == "elastique": return g_leve("debout:0", (.30, -.1, .95), (.42, .9, .15), (-1, 0, 0), (-1, 0, 0), l=.97), M_bande(sous=True), 34, 4, {}
    if e == "poulie": b = "incline" in n; return g_leve("debout:-2" if not b else "incline:52", (.15, -.80, .55) if not b else (.25, -.55, .80), (.45, .90, .10), (-1, 0, 0), (-1, 0, 0), l=.97), tout(M_banc(52) if b else None, M_poulie([(.30, .20, .85 if not b else 1.15), (-.30, .20, .85 if not b else 1.15)], "etrier")), 142 if not b else -40, 5 if not b else 9, {} if not b else dict(vue="face")
    return g_leve("ventre:35", (.06, -.25, .97), (.42, .90, .06), (-1, 0, 0), (-1, 0, 0), l=.97), tout(M_banc_ventre(35), M_halteres()), -124, 9, {}
@regle(r"front raise|bus driver|driver|shoulder raise|front hold|rice deltoid|deltoid raise|front lateral", "epaules")
def _(l, n):
    e = l[5]; u = G if une_(n) else None; alt = "altern" in n; ham = "hammer" in n
    if "driver" in n: return g_volant(), M_plaque(False, .17) if e == "autre" else (lambda f, d, m, p, q, E: haltere(((p.prise[D][0] + p.prise[G][0]) / 2, unit(p.prise[G][0] - p.prise[D][0]), HAUT, AVANT), m, m, .072)), 34, 4, dict(buste=True)
    if "hold" in n: u1 = (.02, 0, 1)
    if "incline" in n: return g_leve("ventre:45", (.05, -.60, .78), (.05, .55, .83), (0, 0, -1), (0, -1, 0), m=.25), tout(M_banc_ventre(45), M_barre(.11, .44, .56)), -60, 6, {}
    m = .22 if e == "barre" else .165 if "plate" in n else .055 if e == "kettlebell" else None; g = g_leve("debout:2", (.05, -1, .14 if e != "autre" else .34), (.02, .06, 1), (0, 0, -1) if not ham and "plate" not in n else (-1, 0, 0), (0, -1, 0) if not ham and "plate" not in n else (-1, 0, 0), l=.97, une=u, alterne=alt, m=m if u is None else None, coude0=(.6, 0, -.8), coude1=(.8, -.6, 0))
    t = M_barre(.11, .44, .56) if e == "barre" else M_plaque(False, .17) if e == "autre" else M_kettle_deux() if e == "kettlebell" else M_halteres(True, seul=u) if e == "haltere" else M_poulie((.34 if u is not None else 0, .20, -.75), "etrier" if u is not None else "corde" if "rope" in n else "barre", une=u, demi=.24)
    if "hold" in n: g0 = g; g = lambda c, q: g0(c, .965 + .035 * q)      # une position tenue : elle ne fait que trembler un peu
    return g, t, 50 if u is None else -50, 4, dict(buste=True)
def g_volant():
    """Le volant : les bras tendus devant, le disque tourne d'un quart de tour de chaque côté."""
    def g(c, q):
        b = P_debout(c, penche=0); a = rad(mel(-55, 55, q)); ce = b["bassin"] + HAUT * (c.tronc - .03) + AVANT * .53
        def f(i, X, ep): r = X * math.cos(a) * .165 + HAUT * math.sin(a) * .165 * (1 if i == G else -1); return ce + r - AVANT * .076, X * .6 + BAS * .8, -unit(r), AVANT
        return mains(c, b, f)
    return g
@regle(r"arnold|cuban press", "epaules")
def _(l, n):
    if "cuban" in n: s = "seated" in n; return g_cuban(True), M_halteres(), 24, 4, dict(buste=True)
    return g_epaules("assis", "pro", tourne=True), tout(M_banc(80), M_halteres()), -40, 5, {}
@regle(r"lateral raise|side lateral|lateral to front|lu raises|powell raise|lying cross lateral|lateral cable", "epaules")
def _(l, n):
    e = l[5]; u = None
    if une_(n) or re.search("lean|landmine|powell|side-lying", n): u = D
    if "powell" in n or "side-lying" in n: return None
    s = "seated" in n; pen = "lean" in n
    if e == "machine": return g_leve("assis:-3", (.42, -.92, .10), (1, .02, .20), (-1, 0, 0), (0, -1, 0), l=.72, une=u), M_lateral_machine(), 30, 5, {}
    if "landmine" in n: return g_leve("debout:4", (-.30, -.80, .45), (.85, .25, .45), (0, 0, -1), (0, -1, 0), une=D), (lambda f, d, m, p, q, E: M_landmine((-.62, .04, 1.30), .06, .13)(f, d, m, p, q, E, [D])), 26, 5, {}
    if "incline" in n: return g_leve("ventre:62", (.12, -.75, .55), (1, .10, .22), (-1, 0, 0), (0, 0, 1) if False else (0, -1, 0), une=u), tout(M_banc_ventre(62), M_halteres(seul=u)), -122, 6, {}
    if "lying cross" in n: return g_leve("allonge", (.0, -.45, .85), (1, -.12, .25), (-1, 0, 0), (0, -1, 0)), tout(M_banc(0), M_poulie([(.9, .42, .25), (-.9, .42, .25)], "etrier")), -44, 20, {}
    if "to front" in n: return g_lat_devant(), M_halteres(True), 28, 5, dict(buste=True)
    post = "assis:0" if s else "debout:4"; g = g_leve(post, (.16, -1, .05) if e != "poulie" else (.02, -1, .27), (1, .02 if "lu " not in n else .9, .30), (-1, 0, 0), (0, -1, 0), une=u); g = tient_montant(_incline_corps(g, -14), G, (.46, 1.30, .09 if e == "poulie" else .02)) if pen else g      # penché : son autre main le retient
    P0 = [(.62, .18, .26), (-.62, .18, .26)] if u is None else [(.38 if pen else .55, .18, .26)] * 2; t = M_halteres(True, seul=u) if e == "haltere" else M_poulie(P0, "etrier", une=u) if e == "poulie" else M_bande(sous=True) if e == "elastique" else M_kettles(u, cache=True)
    if e == "poulie" and u == D and not pen and not s: g = tient_montant(g, G, (.63, 1.30, .09))      # l'autre main tient la colonne, comme SmartWorkout
    return g, tout(M_banc_plat(.42, -.28, .26, .17) if s else None, t, _poteau(.46) if pen and e != "poulie" else None), 24, 4, dict(buste=not s and not pen and e != "elastique")
def _poteau(x): return lambda f, d, m, p, q, E: f.tube(V(x, 0, .02), V(x, 2.1, .02), .034, f.t["cadre"], bouts=False)
def _incline_corps(g, a):
    """Tout le corps penché sur le côté, accroché de la main gauche à un montant."""
    def h(c, q):
        p = g(c, q); r = rad(a); R_ = np.array([[math.cos(r), math.sin(r), 0], [-math.sin(r), math.cos(r), 0], [0, 0, 1]]); o = V(.10, .085, 0); t = lambda P: (np.asarray(P) - o) @ R_.T + o
        J = t(p.J); from exos import Pose; k = Pose(J, [t(m) for m in p.M], [(t(x[0]), R_ @ x[1], R_ @ x[2], R_ @ x[3]) for x in p.prise]); k.tete, k.regard, k.lat, k.dos, k.dev = t(p.tete), R_ @ p.regard, R_ @ p.lat, R_ @ p.dos, R_ @ p.dev; k.plates = getattr(p, "plates", (False, False)); return k
    return h
def M_lateral_machine():
    def x(f, d, m, p, q, E):
        b = V(0, .50, 0); f.tube(V(0, .05, -.60), V(0, .05, .34), .030, f.t["cadre2"]); siege(f, .395); dos, dev = _buste(-4); f.coussin(b + dos * .36 - dev * .150, GA, dos, dev, (.155, .33, .036)); f.tube(V(0, .30, -.20), V(0, 1.10, -.36), .030, f.t["cadre"]); colonne(f, .0, -.66, .28 * q, haut=1.62, pile=(.22, .98))
        for i, s in ((D, -1), (G, 1)): co, ep = p.J[3 + 3 * i], p.J[2 + 3 * i]; t = m if i == E["pres"] else f; u = unit(co - ep); piv = ep - AVANT * .16; f.tube(piv, piv + u * .30, .020, f.t["cadre"]); f.tube(piv + u * .30, co + u * .02 - AVANT * .02, .016, f.t["cadre"]); n = unit(np.cross(u, AVANT)) * (1 if i == G else -1); n = n if n @ GA * s > 0 or n[1] < 0 else -n; f.coussin(co - u * .05 + GA * s * .075 * (1 - q) + HAUT * .085 * q, u, AVANT, np.cross(u, AVANT), (.085, .055, .030)); g_ = p.prise[i]; t.tube(g_[0] - g_[1] * .055, g_[0] + g_[1] * .055, .0160, t.t["poids"])
    return x
def g_lat_devant():
    def g(c, q):
        b = P_debout(c, penche=3); t = q * 2
        def f(i, X, ep): u0, u1, u2 = unit(X * .16 + BAS), unit(X + AVANT * .15), unit(AVANT + X * .05); u = arc(u0, u1, t) if t < 1 else arc(u1, u2, t - 1); return ep + u * L_(c) * .97, X * .3 - AVANT * .6 + BAS * .4 * (t > 1), (-X * max(0, 1 - t) + BAS * min(1, t)), None
        return mains(c, b, f)
    return g
@regle(r"overhead press|shoulder press|military|behind neck (shoulder )?press|bradford|push press|z press|overhead.*press|anti-gravity|tsunami|bottoms-up press|standing alternate press|seated dumbbell press|kettlebell.*press$|one arm.*press|dumbbell standing.*press", "epaules")
def _(l, n):
    e = l[5]; u = G if une_(n) else None; s = "seated" in n or "behind neck press" in n; z = re.search(r"\bz press", n); alt = "altern" in n; el = .11 if "push press" in n else 0.; nq = "behind" in n
    if e == "machine" and "smith" not in n: h = "hammer" in n; return g_epaules("assis", "neutre" if h else "pro"), M_epaules_machine("plate" in n, h), -42, 6, {}
    if "half kneeling" in n: post = "demi"
    else: post = "z" if z else "assis" if s or "smith" in n else "debout"
    if "anti-gravity" in n: return g_leve("ventre:35", (.40, .30, .25), (.30, .95, .10), (0, 0, 1), (0, 0, 1), l=.95), tout(M_banc_ventre(35), M_barre(.11, .44, .56)), -122, 8, {}
    b = M_banc(80) if post == "assis" else None
    if e == "barre" or "smith" in n: t = tout(M_smith() if "smith" in n else None, M_barre(.165, .545, .68, "ffd" if nq else "fmd")); g = g_epaules(post, "barre", .30 if nq else .275, nq, elan=el); g = X_.bras_imposes(g) if nq else g      # derrière la nuque : les coudes restent sous la barre
    elif e == "haltere": ne = "neutral" in n; g = g_epaules(post, "neutre" if ne else "pro", une=u, alterne=alt, elan=el); t = M_halteres(seul=u)
    elif e == "kettlebell": bu = "bottoms" in n; g = g_epaules(post, "kettle", une=u, elan=el, alterne=alt); t = M_kettles(u, (lambda p, q, k: HAUT) if bu else (lambda p, q, k: -p.prise[k][3] * .8 + BAS * .55 + COTE[k] * .25))
    elif e == "elastique": g = g_epaules(post, "pro"); t = M_bande(sous=True)
    elif e == "poulie": g = g_epaules("assis" if n == "cable shoulder press" else post, "pro", alterne=alt); b = M_banc(80) if n == "cable shoulder press" else None; t = M_poulie([(-.50, .30, -.45), (.50, .30, -.45)], "etrier"); post = "assis" if b else post
    else: return None
    full = post != "debout" or el or e in ("elastique",) or "smith" in n; return g, tout(b, t), -62 if z else -36 if u is None else -42, 4, dict(buste=not full)

# ---------------------------------------------------------------- dos
@regle(r"straight-arm|incline pushdown|bent over lat pulldown|thibaudeau", "dos")
def _(l, n):
    e = l[5]; u = G if une_(n) else None; inc = "incline" in n; g = (g_bras_tendus("penche:48", (0, .30, .95), (.10, -.99, .02), m=.16) if u is None else g_bras_tendus("debout:6", (0, .62, .78), (.12, -.99, .10), une=u, m=None)) if not inc else g_bras_tendus("incline:50", (0, .75, .65), (.10, -.80, .60)); rope = "rope" in n
    return g, tout(M_banc(50) if inc else None, M_bande((0, 2.0, 1.05)) if e == "elastique" else M_poulie((0, 2.03, 1.05), "etrier" if u is not None else "corde" if rope else "barre", une=u, demi=.30)), -116, 4, {}
@regle(r"pull[- ]?down|lat machine", "dos")
def _(l, n):
    e = l[5]; u = G if une_(n) else None; k = "kneeling" in n; demi = "half" in n; nq = "behind" in n; close = re.search("close|v-bar", n); neu = "neutral" in n or close or u is not None; sup = re.search("reverse|underhand|supin", n); m = .07 if (close or n == "cable neutral grip lat pulldown") and not sup else .30 if "wide neutral" in n else .20 if sup or neu else .41
    if "prone" in n: return None
    pr = "sup" if sup else "neutre" if neu else "pro"; post = "assis" if not k else "demi" if demi else "genoux"; g = g_tirage(post, m, pr, u, y1=None, nuque=nq, z=(.14, .075) if not nq else (.06, -.05))
    if not k and u is None and not neu and not nq and e != "elastique": 
        if e == "machine": return g, M_tirage_machine(), 150, 4, {}
        if not sup: return X_.tirage_vertical, mt.tirage_vertical, 152, 3, {}
    if k and e == "poulie" and u is None and not close and not sup: P0 = [(-.62, 2.08, .34), (.62, 2.08, .34)]; return g_tirage(post, .30, "neutre", None, y1=None, z=(.10, .06), penche=(2, -6)), _devant_lui(M_poulie(P0, "etrier")), 150, 4, {}      # deux câbles, une poignée dans chaque main
    if k or e == "elastique": P0 = (0, 2.16, .30); t = M_bande(P0, une=u) if e == "elastique" else M_poulie(P0 if u is None else (.2, 2.16, .30), "etrier" if u is not None else "v" if close else "barre", une=u, demi=.44 if m > .3 else .28); return g, t if u is not None or e == "elastique" else _devant_lui(t), 148 if u is None else -132, 4, {}      # à un bras : du côté du bras qui tire, sinon l'avant-bras passe sur le dos
    return g, M_tirage_assis("etrier" if u is not None else "v" if m < .1 else "barre", u, m, neu and u is None and m >= .1, nq), 148 if u is None else -132, 4, {}
def _poignees_neutres(M, h=.085):
    """La barre passe au-dessus des poings, une poignée parallèle pend sous chaque bout."""
    def x(f, d, m, p, q, E):
        P = __import__("exos").Pose(p.J, p.M, [(g + HAUT * h, l, a, n) for g, l, a, n in p.prise]); M(f, d, m, P, q, E)
        for g, l, a, n in p.prise: k = unit(l * np.array([1, 0, 1])); f.tube(g - k * .062, g + k * .062, .0135, f.t["poids"]); [f.tube(g + k * s * .062, g + k * s * .020 + HAUT * h, .008, f.t["acier"], reflet=False) for s in (-1, 1)]
    return x
def M_tirage_assis(prise, une, m, neutre=False, nuque=False):
    """La machine du tirage vertical : la poulie en haut, le siège, le coussin sur les cuisses."""
    def x(f, d, mm, p, q, E):
        P0 = (.2 if une is not None else 0, 2.10, .30); (_poignees_neutres if neutre else lambda z: z)(M_poulie(P0, prise, une=une, demi=m + .08))(f, d, mm if nuque else f, p, q, E); f.tube(V(0, .05, .72), V(0, .05, -.10), .030, f.t["cadre2"]); f.tube(V(0, .30, .56), V(0, .72, .56), .026, f.t["cadre"]); f.coussin(V(0, .70, .34), GA, AVANT, HAUT, (.24, .060, .055)); d.tube(V(0, .06, .0), V(0, .36, .0), .032, d.t["cadre"]); d.coussin(V(0, .378, .02), GA, AVANT, HAUT, (.18, .19, .038))
    return x
def M_tirage_machine():
    def x(f, d, m, p, q, E):
        f.tube(V(0, .05, 1.22), V(0, .05, -.10), .030, f.t["cadre2"]); f.tube(V(-.34, .05, 1.20), V(.34, .05, 1.20), .028, f.t["cadre2"]); [f.tube(V(s * .30, .05, 1.18), V(s * .24, 1.45, .92), .030, f.t["cadre"]) for s in (-1, 1)]; f.tube(V(-.27, 1.45, .92), V(.27, 1.45, .92), .028, f.t["cadre"]); f.tube(V(0, .05, .56), V(0, .72, .56), .026, f.t["cadre"]); f.coussin(V(0, .70, .34), GA, AVANT, HAUT, (.24, .060, .055)); d.tube(V(0, .06, .0), V(0, .36, .0), .032, d.t["cadre"]); d.coussin(V(0, .378, .02), GA, AVANT, HAUT, (.18, .19, .038))
        for i, s in ((D, -1), (G, 1)): g, l, a, n = p.prise[i]; piv = V(s * .24, 1.45, .92); c = V(s * .50, g[1] + .05, g[2] + .06); w = unit(piv - c); f.tube(piv, piv + w * .26, .023, f.t["cadre"]); f.tube(piv, c, .023, f.t["cadre"]); f.tube(c, g + GA * s * .06, .0165, f.t["poids"]); f.tube(g - GA * .05, g + GA * .06, .0165, f.t["poids"]); f.disque(piv + w * .26 + GA * s * .06, GA, .16, .045, f.t["poids"]); f.disque(piv, GA, .042, .05, f.t["cadre2"], trou=False)
    x.levier = dict(P=(None, 1.45, .92), off=(0, .05, .06)); return x
@regle(r"pull[- ]?ups?\b|chin[- ]?ups?\b|dead hang|muscle[- ]?ups?|inverted row|australian|ring row|trx row|suspension (inverted )?row|table inverted", "dos avant_bras")
def _(l, n):
    if re.search("muscle", n): return None
    if re.search("inverted|australian|ring row|trx row|suspension", n): r = re.search("ring|trx|suspension", n); sup = "underhand" in n; return g_inverse(.30 if not r else .22, "sup" if sup else "neutre" if r else "pro"), tout(M_sangles(2.3, .10 - .55, .16, "ring" in n) if r else M_barre_basse() if "table" not in n else _table()), -104, 3, {}
    if "scapular" in n or "scapula" in n: return X_.retractions, mt.barre_fixe, 160, -3, dict(buste=True)
    k = {}; mat = []
    if re.search("chin|underhand", n): k.update(prise="sup", m=.20)
    elif "neutral" in n: k.update(prise="neutre", m=.22); mat.append(M_support("neutre", m=.22))
    elif "close" in n: k.update(m=.10)
    elif "wide" in n or "archer" in n or "rear" in n: k.update(m=.42)
    if "rear" in n: k.update(nuque=True, y1=-.10)
    if re.search(r"\bl pull|l-sit", n): k.update(jambes="L")
    if "one-arm" in n: k.update(une=G, prise="pro")
    if "archer" in n: k.update(archer=.22)
    if "dead hang" in n: k.update(amp=.03)
    if "ring" in n: mat = [M_sangles(2.75, 0, .22, True)]; k.update(prise="neutre", m=.22)
    if "front lever" in n: return None
    mat = mat or [M_support("fixe")]
    if "rear" in n: mat.append(lambda f, d, m, p, q, E: m.tube(p.prise[D][0], p.prise[G][0], .0175, m.t["poids"]))      # derrière la nuque : vue de dos, la barre passe devant lui
    if "weighted" in n: mat.append(M_charge())
    if "band" in n: mat.append(M_bande_aide())
    if l[5] == "machine" or n == "assisted chin-up": k.update(jambes="genoux"); return g_traction(**k), TR.M_assistee(), 150, 2, {}
    g = g_traction(**k); return g, tout(*mat), -112 if k.get("jambes") == "L" or "weighted" in n or "band" in n else 158 if "neutral" not in n else 145, -3, dict(buste="weighted" not in n and "band" not in n and l[5] != "machine" and "L" != k.get("jambes") and n != "assisted chin-up")
def _plateforme(): return lambda f, d, m, p, q, E: (lambda k: (f.coussin(k + V(0, -.10, -.02), GA, AVANT, HAUT, (.20, .16, .035)), f.tube(k + V(0, -.13, .06), k + V(0, -.13, .52), .024, f.t["cadre"]), f.tube(V(0, .05, .52), V(0, 2.2, .52), .034, f.t["cadre"])))((p.J[9] + p.J[12]) / 2)
def M_barre_basse(y=.98):
    def x(f, d, m, p, q, E): z = (p.prise[D][0][2] + p.prise[G][0][2]) / 2; m.tube(V(-.62, y, z), V(.62, y, z), .0165, m.t["poids"]); [(f if (s == 1) != (E["pres"] == G) else m).tube(V(s * .62, 0, z), V(s * .62, 1.35, z), .030, f.t["cadre"], bouts=False) for s in (-1, 1)]; [f.tube(V(s * .62, .03, z - .3), V(s * .62, .03, z + .3), .026, f.t["cadre2"]) for s in (-1, 1)]
    return x
def _table(): return lambda f, d, m, p, q, E: (lambda z: (m.boite(V(0, 1.0, z + .27), GA, HAUT, AVANT, (.52, .018, .28), (206, 178, 134)), [f.tube(V(s * .46, 0, z + k), V(s * .46, .98, z + k), .020, (186, 158, 114)) for s in (-1, 1) for k in (.05, .49)]))((p.prise[D][0][2] + p.prise[G][0][2]) / 2)
@regle(r"renegade|bird dog row|gorilla|sled", None)
def _(l, n):
    if "gorilla" in n: return g_rowing("penche:66", .16, "neutre", (.20, .12), alterne=True), M_kettles(), -118, 8, {}
    return None
@regle(r"\brows?\b|bench pull|kayak", "dos trapezes")
def _(l, n):
    e = l[5]; u = G if une_(n) or re.search("meadows|kroc", n) else None; sup = re.search("reverse|supine|underhand|yates", n); neu = re.search("neutral|palms in|v-grip|close grip|rope", n)
    if re.search("upright", n): return None
    if "kroc" in n: return TR.g_kroc, TR.M_kroc, -112, 6, {}
    if e == "haltere" and (u is not None) and not re.search("chest", n) or "one-arm dumbbell row" in n or n == "dumbbell bent over row": return g_appui_banc(), tout(M_banc_plat(.46, -.62, .62, .14), M_halteres(seul=G)), -116, 8, {}
    if re.search("t-bar|landmine|long bar|meadows", n):
        if "chest supported" in n: return TR.g_barre_t_appui, TR.M_barre_t_appui, -122, 7, {}
        if u is not None: return leve(g_rowing("penche:72", .295, "neutre", (.15, .13), une=G, autre="genou"), (.33, .04, -1.45), ref="depart", cotes=(G,)), (lambda f, d, m, p, q, E: M_landmine((.33, .04, -1.45), .12)(f, d, m, p, q, E, [G])), -114, 9, {}
        if "landmine" in n or "long bar" in n: return leve(X_.rowing_t, (None, .10, -1.30), (0, -.055, 0), ref="depart"), mt.rowing_t, -110, 9, {}
        return TR.g_barre_t, TR.M_barre_t, -118, 8, {}
    if re.search("chest[- ]supported|incline|seal|bench pull", n):
        flat = "seal" in n; i = 0 if flat else 35; m = .40 if "wide" in n else .22 if neu or e == "haltere" and "wide" not in n else .29; pr = "neutre" if neu or (e == "haltere" and "wide" not in n) else "pro"
        if e == "machine": w = "wide" in n; s_ = "haut" if u is not None else "bas"; return TR.g_leviers(s_, .34 if w else .24, u, w), TR.M_leviers(s_, u, w, w), -140, 6, {}
        return g_rowing(f"ventre:{i}", m, pr, (.16, .13), une=u, coude=.9 if m > .35 else .35), tout(M_banc_ventre(i), M_barre(.165, .54, .68, "ffd") if e == "barre" else M_halteres(seul=u)), -118, 8, {}
    if e == "machine" and "smith" not in n: s_ = "arriere" if "high" in n else "haut" if "low" in n else "bas"; return TR.g_leviers(s_, .24, u), TR.M_leviers(s_, u, "lever" not in n and s_ == "bas"), -126 if s_ == "arriere" else -140, 6, {}
    if e == "poulie":
        if re.search("high", n) and re.search("kneel|high row|pulley", n):
            if u is not None: return TR.g_tirage_haut_un, TR.M_tirage_haut_un, -136, 5, {}
            k = "kneeling" in n; return g_tirage("genoux" if k else "assis", .055, "neutre", None, y1=None, z=(.42, .12), penche=(4, -10)), tout(None if k else M_banc_plat(.42, -.28, .26, .17), M_poulie((0, 1.68, 1.15), "v")), -122, 5, {}
        if u is not None and re.search("low row", n) and "seated" not in n: return TR.g_rowing_fente, M_poulie((.18, .14, 1.32), "etrier", une=G), -120, 6, {}
        if re.search("standing|low row|rear delt row|one-arm cable row|elevated", n) and "seated" not in n: return g_rowing("debout:12", .20, "neutre" if u is not None else "pro", (.20, .15), une=u, dir0=(-.25, .95)), M_poulie((.2 if u is not None else 0, .75, 1.15), "etrier" if u is not None else "barre", une=u, demi=.28), -138 if u is not None else -122, 5, {}
        if u is not None and "low" in n: return TR.g_rowing_banc_poulie, TR.M_rowing_banc_poulie, -122, 6, {}
        if u is not None: return X_.tirage_une_main, mt.tirage_une_main, -124, 6, {}
        if "flexion" in n: return g_rowing_assis2(.058, "neutre", 40), mt.rowing_assis, -122, 7, {}
        if "neutral" in n and "close" not in n: return g_rowing_assis2(.24, "neutre", 10), TR.M_rowing_neutre_large, -128, 7, {}
        if neu or n in ("seated cable row",): return X_.rowing_assis, mt.rowing_assis, -124, 7, {}
        w = "wide" in n; return g_rowing_assis2(.40 if w else .22, "sup" if sup else "pro", 10), M_rowing_assis2(.48 if w else .30), -124, 7, {}
    if "sled" in n: return None
    if "pendlay" in n and e == "barre": return TR.g_pendlay(), M_barre(.225, .54, .68, "ffd"), -118, 8, {}
    if "face pull" in n: return g_rowing("penche:76", .33, "pro", (.60, .13), coude=1.5), M_halteres(), -128, 10, {}
    m = .40 if "wide" in n else .24 if sup else .29; deg = 34 if "yates" in n else 72 if e == "barre" else 64; pr = "sup" if sup else "pro"
    if e in ("haltere", "kettlebell", "elastique"): pr = "neutre" if e != "elastique" or True else pr; m = .22
    g = g_rowing(f"penche:{deg}", m, pr, (.15, .165), une=u, coude=.9 if m > .35 else .45 if pr != "neutre" else .25)
    t = tout(M_smith() if "smith" in n else M_cage_sous(g) if "pin" in n.split() else None, M_barre(.165, .54, .68, "ffd")) if e in ("barre", "machine") else M_halteres(seul=u) if e == "haltere" else M_kettles(u) if e == "kettlebell" else M_bande(sous=True)
    return g, t, -116, 8, {}
def g_rowing_assis2(m, prise, dep=10):
    def g(c, q):
        b = assis(c, mel(dep, -4, q), .53, [V(-.15, .40, .76), V(.15, .40, .76)], [unit(HAUT + AVANT * .1 + X * .25) for X in COTE]); av = mel(.05, -.03, q)
        def f(i, X, ep): w0 = V(X[0] * m, ep[1] - .17, ep[2] + math.sqrt((L_(c) * .994) ** 2 - .17 ** 2 - (c.epaule - m) ** 2)); return mel(w0, V(X[0] * m, .82 if prise in ("sup", "neutre") else .90, .17), q), -AVANT * .8 + X * (.30 if m < .3 else .95) + BAS * .4, HAUT if prise == "sup" else -X if prise == "neutre" else BAS, None
        return mains(c, b, f, ep=((0, av), (0, av)), pointes=[unit(HAUT * .93 + AVANT * .25 + X_1 * .12) * c.pied for X_1 in COTE], cou=.7)
    return g
def M_rowing_assis2(demi):
    def x(f, d, m, p, q, E):
        M_poulie((0, .62, 1.18), "barre", demi=demi, haut=1.6)(f, d, m, p, q, E); f.tube(V(0, .07, 1.36), V(0, .07, -.20), .032, f.t["cadre2"]); pieds(f, (-.12,), .34); f.boite(V(0, .39, .93), GA, unit(V(0, .92, .38)), unit(V(0, .38, -.92)), (.27, .17, .012), f.t["cadre"]); f.tube(V(0, .09, .98), V(0, .34, .95), .026, f.t["cadre"]); f.coussin(V(0, .385, .10), GA, AVANT, HAUT, (.155, .34, .038))
    return x
def g_rowing_machine(une=None, haut=False, bas=False):
    """Rowing à la machine : assis, la poitrine contre l'appui, les poignées viennent aux côtes."""
    def g(c, q):
        b = P_assis(c, 6, .52); av = mel(.05, -.03, q); dy = .30 if haut else -.12 if bas else -.02
        def f(i, X, ep): w0 = ep + X * .05 + unit(AVANT + HAUT * dy / .5) * L_(c) * .97; w1 = b["bassin"] + V(X[0] * .235, .33, .10); return mel(w0, w1, q), -AVANT * .8 + X * .35 + BAS * .4, -X, None
        return mains(c, b, f, une, "corps", ep=((0, av), (0, av)), cou=.7)
    return g
def M_rowing_machine(une=None, haut=False):
    def x(f, d, m, p, q, E):
        f.tube(V(0, .05, -.30), V(0, .05, .95), .032, f.t["cadre2"]); siege(f, .415); f.tube(V(0, .05, .60), V(0, 1.0, .46), .030, f.t["cadre"]); f.coussin(V(0, .93, .275), GA, HAUT, AVANT, (.12, .17, .034)); f.tube(V(0, .93, .31), V(0, .93, .46), .024, f.t["cadre2"]); f.tube(V(-.40, 1.60 if haut else .18, .95), V(.40, 1.60 if haut else .18, .95), .030, f.t["cadre"]); f.tube(V(0, .05, .95), V(0, 1.60 if haut else .20, .95), .032, f.t["cadre"])
        for i, s in ((D, -1), (G, 1)): g, l, a, n = p.prise[i]; t = m if i == E["pres"] else f; piv = V(s * .40, 1.58 if haut else .20, .95); c = V(s * .40, g[1], g[2] + .06); t.tube(piv, c, .023, t.t["cadre"]); t.tube(c, V(g[0], g[1], g[2] + .05), .018, t.t["cadre"]); t.tube(g - l * .058, g + l * .058, .0165, t.t["poids"]); t.disque(piv + (c - piv) * .42 + GA * s * .06, GA, .15, .045, t.t["poids"])
    return x
