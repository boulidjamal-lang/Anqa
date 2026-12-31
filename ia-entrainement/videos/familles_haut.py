# Les familles du haut du corps : développés, écartés, pompes, dips, élévations, curls, triceps, tirages, rowings, tractions, haussements.
from familles import *
from familles import _angle, _buste, _poignet, _hanche_debout, _suspendu, _au_sol, _corps, _course, _vers_oeil
L_ = lambda c: c.bras + c.avantbras
def fin(b, c, po, co, pa, do=(None, None), ep=((0, 0), (0, 0)), tete=0., cou=.5, **k):
    b = dict(b); pt = b.pop("pointes", None); k.setdefault("pointes", pt); return figure(c, poignets=po, coudes=co, paumes=pa, doigts=do, epaules=ep, tete=tete, cou=cou, **b, **k)
def loc(b, X, v):
    """(dehors, vers la tête, devant) dans le repère du buste -> le monde."""
    return X * v[0] + unit(b["dos"]) * v[1] + unit(b["dev"]) * v[2]
def repos(c, b, i, ou="hanche"):
    """Le bras qui ne travaille pas : main sur la hanche, sur le ventre, ou le long du corps. -> poignet, coude, paume, doigts"""
    X = COTE[i]; dos, dev = unit(b["dos"]), unit(b["dev"])
    if ou == "ventre": return b["bassin"] + dos * .17 + dev * .145 + X * .07, X * .9 - dev * .3, -dev, unit(-X * .8 - dos * .4)
    if ou == "genou": from tirages import main_genou; return main_genou(c, b, i)
    if ou == "corps": ep = epaule(c, b, i); return ep + unit(-dos + X * .16 + dev * .05) * L_(c) * .985, -dev + X * .2, -X, None
    return b["bassin"] + X * (c.hanche + .073) + dos * .09 + dev * .035, X * .9 - dev * .5, -X - dos * .3 - dev * .2, unit(-dos * .5 + dev * .75 - X * .3)
def mains(c, b, fais, une=None, ou="hanche", **k):
    """fais(i, X, épaule) -> (poignet, coude, paume, doigts) pour chaque côté qui travaille ; une : un seul côté."""
    R = [fais(i, COTE[i], epaule(c, b, i, k.get("ep", ((0, 0), (0, 0)))[i])) if une is None or une == i else repos(c, b, i, ou) for i in (D, G)]
    if une is not None and ou in ("ventre", "genou"): k.setdefault("ouvertes", tuple(i != une for i in (D, G)))
    return fin(b, c, *[[r[j] for r in R] for j in range(3)], do=tuple(r[3] for r in R), **k)

# ---------------------------------------------------------------- développés allongés
def g_presse(incl=0, m=.385, tenue="barre", inv=False, sol=False, une=None, d=.165, larsen=False, bas=.135, jm=False):
    """tenue : barre (prise fixe de largeur m), pro (haltères, paumes vers les pieds), neutre (paumes face à face)."""
    def g(c, q):
        b = P_allonge(c, incl, sol=sol); dos, dev = b["dos"], b["dev"]; nuque = b["bassin"] + dos * c.tronc; L = L_(c) * .994
        if larsen: b["chev"] = [V(X[0] * .12, .50, (c.femur + c.tibia) * .995) for X in COTE]; b["genoux"] = [HAUT, HAUT]; b["pointes"] = [unit(HAUT * .9 + AVANT * .4) * c.pied] * 2
        def f(i, X, ep):
            if tenue == "barre":
                ctr = nuque - dos * d + dev * bas + X * m; w0 = ctr - HAUT * .076
                if sol: w0 = V(X[0] * m, .055 + c.avantbras + .01, w0[2])
                w1 = ep + X * (m - c.epaule) + HAUT * math.sqrt(L * L - (m - c.epaule) ** 2) + dos * .01; w = mel(w0, w1, q); return w, BAS + X * (.35 if m > .25 else .12) - dos * (.0 if m > .25 else .5), (-AVANT if inv else AVANT), None
            if tenue == "pro": e0 = ep + unit(X * .80 - dev * (.34 if not sol else .20) - dos * .36) * c.bras; fx = .172
            else: e0 = ep + unit(X * .42 - dev * (.50 if not sol else .22) - dos * .62) * c.bras; fx = .105 if m > .2 else .085
            w0 = e0 + unit(HAUT - X * .04) * c.avantbras; w1 = V(X[0] * fx, 0, 0) + ep * np.array([0, 1, 1]) + HAUT * math.sqrt(L * L - (fx - c.epaule) ** 2)
            if m < .2 and tenue == "neutre": w0 = ep * np.array([0, 1, 1]) + X * .085 - dos * .16 + dev * .10
            return mel(w0, w1, q) + X * .03 * math.sin(math.pi * q) * (m > .2), (X * .80 - dev * .34 - dos * .36) if tenue == "pro" else (X * .42 - dev * .5 - dos * .62), AVANT if tenue == "pro" else -X, None
        return mains(c, b, f, une, "ventre", tete=rad(4), cou=.08 if incl < 15 else .15)
    return g
def g_ecarte(incl=0, sol=False, une=None, haut=0.):
    """Écarté allongé : les bras presque tendus s'ouvrent, puis se referment au-dessus de la poitrine."""
    def g(c, q):
        b = P_allonge(c, incl, sol=sol); dev = b["dev"]
        def f(i, X, ep): u = arc(X * .95 - HAUT * (.24 if not sol else .10), HAUT * .96 - X * .15 + b["dos"] * haut, q); return ep + u * L_(c) * mel(.945, .965, q), X * .3 - HAUT * .9 * (1 - q) + X * .8 * q, HAUT * (1 - q) - X * (.25 + q), None
        return mains(c, b, f, une, "ventre", tete=rad(4), cou=.10)
    return g
def g_pullover(incl=0, plie=.93, sol=False, m=.05, barre=False):
    """Pull-over : allongé, les bras partent derrière la tête et reviennent au-dessus de la poitrine."""
    def g(c, q):
        b = P_allonge(c, incl, sol=sol); dos = b["dos"]
        def f(i, X, ep): u = arc(dos * .97 + HAUT * .10, HAUT * .97 + dos * .06, q); w = ep + u * L_(c) * plie; w[0] = X[0] * m; return w, X * .6 + dos * (1 - q) * .2 + HAUT * (1 - q) * .8 - dos * q * .4, (HAUT * (1 - q) - dos * q) if not barre else (HAUT * (1 - q) + AVANT * q), None
        return mains(c, b, f, tete=rad(2), cou=.05)
    return g

# ---------------------------------------------------------------- debout ou assis, à la poulie : écartés et poussées devant
def g_ecarte_poulie(h, fin_, une=None, posture="debout", ouvre=.93):
    """h : la hauteur des poulies ; fin_ : la hauteur des mains à la fin, par rapport aux épaules (m)."""
    def g(c, q):
        b = P_debout(c, penche=6 if h < 1.6 else 12, ecart=.10, avance=(-.20, .16), plie=.03) if posture == "debout" else P_genoux(c, 6) if posture == "genoux" else P_assis(c, -8)
        def f(i, X, ep):
            t = V(X[0] * .95, h, -.32) - ep; u0 = unit(X * ouvre + HAUT * np.clip(t[1] / 1.0, -.62, .55) - AVANT * .10); u1 = unit(-X * .30 + HAUT * fin_ / .55 + AVANT * .92); u = arc(u0, u1, q)
            return ep + u * L_(c) * mel(.955, .955, q), X * mel(.3, .9, q) - AVANT * mel(.8, .1, q) + (BAS if h < 1.6 else HAUT * .3) * mel(.2, .45, q), AVANT * (1 - q) + (HAUT * .4 if h < 1. else BAS * .1) - X * .8 * q, None
        return mains(c, b, f, une)
    return g
def g_pousse_devant(posture="debout", direction=0., une=None, tenue="pro", m=.20, z0=.07, plus=0.):
    """Pousser devant soi : direction, l'angle vers le haut (degrés)."""
    def g(c, q):
        b = P_debout(c, penche=mel(3, 12, q), ecart=.16, avance=(.03, -.05), plie=.02) if posture == "droit" else P_debout(c, penche=8, ecart=.10, avance=(-.22, .16), plie=.03) if posture == "debout" else P_assis(c, -9) if posture == "assis" else P_genoux(c, 5, posture == "demi")
        def f(i, X, ep):
            u = unit(AVANT * cs(direction) + HAUT * sn(direction)); w0 = ep + X * (m - c.epaule + .10) - HAUT * .10 + AVANT * z0; w1 = ep + X * (m - c.epaule) + u * math.sqrt((L_(c) * .985) ** 2 - (m - c.epaule) ** 2)
            return mel(w0, w1, q), X * .85 + BAS * .45 - AVANT * .35 if tenue == "pro" else X * .25 + BAS * .8 - AVANT * .5, (BAS * .8 + AVANT * .55) if tenue == "pro" else -X, None
        return mains(c, b, f, une, cou=.6)
    return g

# ---------------------------------------------------------------- pompes
def g_pompe(x=.265, hm=0., hp=0., genoux=False, coudes=.62, bas=.215, tourne=0., une=None, pique=0., avance=0., ouvertes=True, assez=1., archer=0.):
    """archer : de combien le corps glisse vers une main (l'autre bras se tend). x : l'écart des mains ; hm, hp : la hauteur des mains, des pieds ; genoux : en appui sur les genoux ; pique : les hanches en l'air (m)."""
    def g(c, q):
        q = q * assez; lj = 0. if genoux else c.tibia; l = c.tronc + c.femur + lj - .0008; y0 = (.06 if genoux else .125) + hp; ye = mel(hm + .040 + L_(c) * .992 * (1 if x < .3 else .95), hm + bas, q)
        if pique: return _pique(c, q, x, hm, hp, pique)
        s_ = (ye - y0) / l; dos = AVANT * math.sqrt(max(1 - s_ * s_, .01)) + HAUT * s_; dev = unit(np.cross(GA, dos)); dev = dev if dev[1] < 0 else -dev; piv = V(0, y0, 0); b = piv + dos * (c.femur + lj - .0008); z = l * math.sqrt(1 - ((hm + .04 + L_(c) - y0) / l) ** 2)
        ch = [piv + X * .085 for X in COTE] if not genoux else [V(X[0] * .085, hp + .10, -c.tibia * .985) for X in COTE]; po, co = [], []
        for X in COTE: po.append(V(X[0] * x, hm + .040, z - .015 - avance)); co.append(X * coudes - AVANT * .75 + HAUT * .35)
        do = [unit(AVANT * cs(tourne) - X * sn(tourne)) for X in COTE]; pa = [BAS, BAS]
        if une is not None: j = 1 - une; po[une][0] = COTE[une][0] * .10; po[j] = b + dos * .10 - dev * .13 + COTE[j] * .06; co[j] = COTE[j] + HAUT * .5; do[j] = unit(-dos * .3 - COTE[j]); pa[j] = dev; ch = [piv + X * .24 for X in COTE]
        if archer: b = b + GA * archer * q; piv = piv + GA * archer * q * .10; ch = [piv + X * .16 for X in COTE]; co = [COTE[0] * .8 - AVANT * (.75 - .5 * q) + HAUT * .3, co[1]]
        if not ouvertes: do = [None if abs(tourne) < 1 else d for d in do]; do = [BAS, BAS]; pa = [-X for X in COTE]; po = [w + HAUT * .055 for w in po]
        return figure(c, b, dos, dev, ch, [BAS, BAS] if not genoux else [BAS + AVANT * .3] * 2, po, co, pa, pointes=[V(0, -.105, .055)] * 2 if not genoux else [unit(-AVANT + HAUT * .3) * c.pied] * 2, doigts=do, tete=rad(-28), ouvertes=ouvertes)
    return g
def _pique(c, q, x, hm, hp, pique):
    """Pompe « V renversé » : les hanches en l'air, la tête descend entre les mains."""
    a = rad(128); dos = HAUT * math.cos(a) + AVANT * math.sin(a); dev = unit(np.cross(GA, dos)); dev = -dev if dev[2] > 0 else dev; L = L_(c) * .992; ep0 = V(0, hm + .04 + L * .93, .80); ep1 = V(0, hm + .04 + .30, .86); nu = mel(ep0, ep1, q); b = nu - dos * c.tronc
    l = (c.femur + c.tibia) * .99; y0 = .125 + hp; z = b[2] - math.sqrt(max(l * l - (b[1] - y0) ** 2, .0)); po = [V(X[0] * x, hm + .04, 1.02) for X in COTE]
    return figure(c, b, dos, dev, [V(X[0] * .09, y0, z) for X in COTE], [AVANT + BAS, AVANT + BAS], po, [X * .8 - AVANT * .5 + HAUT * .3 for X in COTE], [BAS, BAS], pointes=[V(0, -.105, .055)] * 2, doigts=(AVANT, AVANT), tete=rad(6), ouvertes=True)
def g_dips_banc(leste=False, pieds_=None, y=.44):
    """Dips au banc : les mains sur le banc derrière soi, le bassin descend devant."""
    def g(c, q):
        yw = y + .04; nu = V(0, mel(yw + L_(c) * .985, yw + .285, q), mel(.09, .13, q)); dos, dev = _buste(mel(-3, 4, q)); b = nu - dos * c.tronc; f = pieds_ or (.085, .80); r = math.hypot(f[0] - b[1], f[1] - b[2]); ch = [V(X[0] * .10, f[0], b[2] + math.sqrt(max(min(((c.femur + c.tibia) * .985) ** 2, r * r) - (f[0] - b[1]) ** 2, .02))) for X in COTE] if pieds_ else [V(X[0] * .11, .085, .66) for X in COTE]
        return figure(c, b, dos, dev, ch, [HAUT + AVANT * .5] * 2, [V(X[0] * .235, yw, .0) for X in COTE], [-AVANT + X * .2 for X in COTE], [BAS, BAS], pointes=[unit(HAUT * .8 + AVANT * .5) * c.pied] * 2 if pieds_ else None, doigts=[unit(AVANT * .85 + X * .2 + BAS * .50) for X in COTE], cou=.7, ouvertes=True)
    return g
def g_dips(y=1.12, m=.275, penche=(6, 24), droit=False):
    def g(c, q):
        yw = y + .078; L = L_(c) * .992; dos, dev = _buste(mel(*penche, q)); nu = V(0, mel(yw + math.sqrt(L * L - (m - c.epaule) ** 2) - .012, yw + .275, q), mel(.02, .125, q)); b = nu - dos * c.tronc; pli = rad(mel(62, 78, q)) if not droit else rad(6); ch = []
        for X in COTE: ge = b + X * (c.hanche * .9) + unit(BAS + AVANT * (mel(.10, .16, q) if not droit else .05)) * c.femur; ch.append(ge + unit(BAS * math.cos(pli) - AVANT * math.sin(pli)) * c.tibia)
        return figure(c, b, dos, dev, ch, [AVANT, AVANT], [V(X[0] * m, yw, 0) for X in COTE], [-AVANT + X * .30 for X in COTE], [-X for X in COTE], pointes=[unit(-AVANT * .85 + BAS * .5) * c.pied] * 2, doigts=(BAS, BAS), epaules=((mel(-.012, .03, q), 0),) * 2, cou=.65)
    return g

def g_dips_barre(coreen=False, y=1.10, m=.25):
    """Dips sur une seule barre : devant soi (la poitrine passe au-dessus) ou derrière soi (coréen)."""
    def g(c, q):
        a = unit(AVANT * .55 + BAS * .84); n = unit(BAS * .55 - AVANT * .84); po = [_poignet(c, V(X[0] * m, y, 0), a, n) for X in COTE]; L = L_(c) * .992; yw, zw = po[0][1], po[0][2]
        dos, dev = _buste(mel(9, 37, q) if not coreen else mel(-3, 4, q)); z = mel(-.005, .10, q) if not coreen else mel(.135, .205, q); h = math.sqrt(L * L - (m - c.epaule) ** 2 - (z - zw) ** 2) - .010; nu = V(0, yw + mel(h, .275 if not coreen else .285, q), z); b = nu - dos * c.tronc; pli = rad(mel(38, 58, q)); ch = []
        for X in COTE: ge = b + X * (c.hanche * .9) + unit(BAS + AVANT * (mel(.05, .30, q) if not coreen else mel(.16, .24, q))) * c.femur; ch.append(ge + unit(BAS * math.cos(pli) - AVANT * math.sin(pli)) * c.tibia)
        return figure(c, b, dos, dev, ch, [AVANT, AVANT], po, [-AVANT + X * .30 for X in COTE], [n, n], pointes=[unit(-AVANT * .85 + BAS * .5) * c.pied] * 2, doigts=(a, a), epaules=((mel(-.012, .03, q), 0),) * 2, cou=.65)
    return g

# ---------------------------------------------------------------- épaules : développés, élévations, tirage menton, haussements, rotations
def _post(c, p, q=0.):
    k = p.split(":"); a = float(k[1]) if len(k) > 1 else None
    return {"debout": lambda: P_debout(c, penche=2 if a is None else a, ecart=.14), "large": lambda: P_debout(c, penche=2 if a is None else a, ecart=.19), "assis": lambda: P_assis(c, -8 if a is None else a), "genoux": lambda: P_genoux(c, 2 if a is None else a), "demi": lambda: P_genoux(c, 2, True), "penche": lambda: P_penche(c, a or 72.), "penche-assis": lambda: P_penche_assis(c, a or 62.),
            "ventre": lambda: P_ventre(c, 35. if a is None else a), "incline": lambda: P_allonge(c, a or 50.), "allonge": lambda: P_allonge(c, a or 0.), "sol-assis": lambda: dict(P_assis(c, -8, .11), chev=[V(X[0] * .14, .075, .80) for X in COTE], genoux=[HAUT + X * .2 for X in COTE], pointes=[unit(HAUT * .90 + AVANT * .35 + X * .12) * c.pied for X in COTE]), "sol": lambda: P_allonge(c, 0., sol=True), "z": lambda: dict(P_assis(c, -2, .11), chev=[V(X[0] * .42, .085, .76) for X in COTE], genoux=[HAUT, HAUT], pointes=[unit(HAUT * .95 + X * .2) * c.pied for X in COTE])}[k[0]]()
def g_epaules(posture="debout", tenue="barre", m=.275, nuque=False, une=None, elan=0., alterne=False, tourne=False, haut0=0.):
    """tenue : barre, pro (haltères paumes devant), neutre, kettle ; elan : les genoux plient d'abord (m) ; tourne : développé Arnold."""
    def g(c, q):
        b = _post(c, posture); t = q
        if elan: k = elan * max(0., 1 - q / .45) * min(1., 1.) * math.sin(math.pi * min(1, max(0, .5 + q)) ) if q < .45 else 0.; b["bassin"] = b["bassin"] - HAUT * elan * max(0., math.cos(math.pi * q / .9)) if q < .45 else b["bassin"]; t = max(0., (q - .30) / .70)
        h = .035 * t; L = L_(c) * .993
        def f(i, X, ep):
            z = t if not alterne or i == G else 1 - t
            if tenue == "barre": w0 = V(X[0] * m, ep[1] - .035 + haut0 + (.03 if nuque else 0), ep[2] + (-.115 if nuque else .125)); w1 = V(X[0] * m, ep[1] + math.sqrt(L * L - (m - c.epaule) ** 2), ep[2] - .01); w = mel(w0, w1, z); w[2] += .045 * math.sin(math.pi * z) ** 2 * (1 - z * .5) * (0 if nuque else 1); return w, BAS * .8 + AVANT * (-.2 if nuque else .55) + X * .35, AVANT, HAUT * .97 - AVANT * .15
            if tenue == "kettle": w0 = ep + X * .02 - HAUT * .02 + AVANT * .13; w1 = ep + V(X[0] * .06, L, 0.); return mel(w0, w1, z) + X * .05 * math.sin(math.pi * z), BAS * .9 + X * .4 + AVANT * .3, -X * (1 - z) + AVANT * (z + .1), None
            if tourne: w0 = ep - X * .06 - HAUT * .02 + AVANT * .20; w1 = ep + V(X[0] * .03, L, .03); return mel(w0, w1, z) + X * .13 * math.sin(math.pi * z), BAS * .8 + AVANT * (.6 - .6 * z) + X * (.1 + 1.2 * z), -AVANT * (1 - 2 * z) - X * math.sin(math.pi * z), None
            e0 = ep + unit(X * (.86 if tenue == "pro" else .25) + BAS * (.30 if tenue == "pro" else .55) + AVANT * (.36 if tenue == "pro" else .78)) * c.bras; w0 = e0 + unit(HAUT - X * .05 + AVANT * .02) * c.avantbras; w1 = ep + V(X[0] * .030, L, .045); return mel(w0, w1, z) + X * .045 * math.sin(math.pi * z), (X * .86 + BAS * .30 + AVANT * .36) if tenue == "pro" else (X * .3 + BAS * .6 + AVANT * .7), AVANT if tenue == "pro" else -X, None
        return mains(c, b, f, une, ep=((h, 0), (h, 0)), cou=.6, tete=rad(-5 + 6 * t) if tenue == "barre" and not nuque else 0.)
    return g
def g_leve(posture="debout", u0=(.16, -1, .04), u1=(1, 0, .30), pa0=(-1, 0, 0), pa1=(0, -1, 0), l=.975, une=None, ou="hanche", monde=False, coude0=(.25, 0, -.9), coude1=(0, .25, -.9), alterne=False, m=None, mont=(0, 0), pivot=0.):
    """Un bras (presque) tendu qui passe de la direction u0 à u1 — (dehors, vers la tête, devant) dans le repère du buste, ou (dehors, haut, devant) dans le monde."""
    def g(c, q):
        b = _post(c, posture); b["bassin"] = b["bassin"] + 0.
        r = (lambda X, v: X * v[0] + HAUT * v[1] + AVANT * v[2]) if monde else (lambda X, v: loc(b, X, v)); h = mel(mont[0], mont[1], q)
        def f(i, X, ep):
            z = q if not alterne or i == G else 1 - q; u = arc(r(X, u0), r(X, u1), z); w = ep + u * L_(c) * l
            if m is not None: w = w + X * (m - w @ X)
            return w, r(X, coude0) * (1 - z) + r(X, coude1) * z, r(X, pa0) * math.cos(z * math.pi / 2) + r(X, pa1) * math.sin(z * math.pi / 2), None
        return mains(c, b, f, une, ou, ep=((h, 0), (h, 0)), cou=.35 if "penche" in posture or "ventre" in posture else .5, tete=rad(-6) if "penche" in posture else 0.)
    return g
def g_menton(m=.11, haut=-.015, tenue="barre", une=None, posture="debout"):
    """Tirage menton : les mains montent le long du corps, les coudes plus haut que les mains."""
    def g(c, q):
        b = _post(c, posture); up = 40 + (.20 - m) * 60; bas_ = max(0., .20 - m) * .85      # les coudes montent à hauteur d'épaules, bien ouverts ; plus la prise est serrée, plus les mains s'arrêtent bas (sinon le poignet casse)
        def f(i, X, ep): w0 = ep + unit(BAS + AVANT * .20 + X * ((m - c.epaule) / L_(c))) * L_(c) * .985; w1 = V(X[0] * m, ep[1] + haut - .04 - bas_, ep[2] + .155); return mel(w0, w1, q) + AVANT * .02 * math.sin(math.pi * q), X * mel(.9, cs(up), q) + HAUT * mel(.15, sn(up), q) - AVANT * .2 * (1 - q), -AVANT + BAS * .4 * q, unit(BAS + AVANT * .25 * q)
        return mains(c, b, f, une, cou=.6)
    return g
def g_hausse(posture="debout", m=.27, tenue="barre", derriere=False):
    """Haussement d'épaules : bras tendus, seules les épaules montent."""
    def g(c, q):
        b = _post(c, posture); h = mel(-.018, .070, q)
        def f(i, X, ep): u = unit(BAS + X * ((m - c.epaule) / L_(c)) + AVANT * (.18 if not derriere and tenue == "barre" else -.20 if derriere else .04)); return ep + u * L_(c) * .992, -AVANT * .6 + X * .7, (-AVANT if not derriere else -AVANT) if tenue == "barre" else -X, None
        return mains(c, b, f, ep=((h, 0), (h, 0)), cou=.6)
    return g
def g_rotation(posture="debout", ecarte=False, dehors=True, une=D, a0=None, a1=None):
    """Rotation de l'épaule, coude au corps (ou écarté à l'horizontale), à 90°."""
    def g(c, q):
        b = _post(c, posture); q_ = q if dehors else 1 - q
        def f(i, X, ep):
            if not ecarte: e = ep + unit(BAS + X * .13 + AVANT * .02) * c.bras; ph = rad(mel(-52 if a0 is None else a0, 50 if a1 is None else a1, q_)); s = AVANT * math.cos(ph) + X * math.sin(ph) + BAS * .02; return e + unit(s) * c.avantbras, vers(ep, e, e + unit(s) * c.avantbras), np.cross(HAUT, s) * (1 if i == D else -1) * -1 if i == G else np.cross(HAUT, s), None
            e = ep + unit(X * .97 + AVANT * .22 + BAS * .03) * c.bras; ps = rad(mel(-8 if dehors else -50, 86, q_)); s = AVANT * math.cos(ps) + HAUT * math.sin(ps); w = e + s * c.avantbras; return w, vers(ep, e, w), BAS * math.cos(ps) + AVANT * math.sin(ps), None
        return mains(c, b, f, une)
    return g

# ---------------------------------------------------------------- bras : curls et extensions
def X_doux(a, b, x): x = min(1., max(0., (x - a) / (b - a))); return x * x * (3 - 2 * x)
def g_flexion(posture="debout", bras=(3, 5), bras1=None, th=(14, 132), prise="sup", mx=None, une=None, alterne=False, ou="hanche", drag=False, mont=(0, 0), vrille=False, buste1=None):
    """Curl : le bras fixe à (levé, écarté) ; th : le coude ; prise : sup, marteau, pro ; mx : l'écart des mains (barre) ; drag : les coudes reculent, la barre rase le corps."""
    def g(c, q):
        b = _post(c, posture)
        def f(i, X, ep):
            z = q if not alterne or i == G else 1 - q; e, a = melS(bras, bras1 or bras, z)
            if drag: e = mel(2, -64, z)
            ep, co, w, k, v = _angle(c, b, i, e, a, mel(*(th if not drag else (12, 146)), z), 0., mont)
            if mx is not None: w = w + X * (mx - w @ X)
            elif posture.split(":")[0] in ("assis", "incline") and w[2] > -.12: w = w + X * max(0., .315 - w @ X) * (1 - X_doux(.66, .86, w[1]))
            mm = {"sup": 90, "marteau": 0, "pro": -90}[prise] if not vrille else mel(0, 90, min(1, z * 1.4)); return w, vers(ep, co, w), k * sn(mm) - v * cs(mm), None
        return mains(c, b, f, une, ou, ep=(mont, mont), cou=.5 if "ventre" not in posture and "penche" not in posture else .3)
    return g
def g_extension(posture="debout", bras=(5, 3), th=(104, 8), prise="marteau", mx=None, une=None, ou="hanche", mont=(0, 0), bras1=None, ecart_fin=None):
    """Extension du coude, bras fixe : devant (poulie haute), au-dessus de la tête, ou à la verticale quand on est allongé."""
    def g(c, q):
        b = _post(c, posture)
        def f(i, X, ep):
            e, a = melS(bras, bras1 or bras, q); ep, co, w, k, v = _angle(c, b, i, e, a, mel(*th, q), 0., mont)
            if mx is not None: w = w + X * (mel(mx, ecart_fin or mx, q) - w @ X)
            mm = {"sup": 90, "marteau": 0, "pro": -90}[prise]; return w, vers(ep, co, w), k * sn(mm) - v * cs(mm), None
        return mains(c, b, f, une, ou, ep=(mont, mont), tete=rad(4), cou=.5 if posture.split(":")[0] not in ("allonge", "sol", "incline") else .1)
    return g
def g_poignets(prise="sup", posture="assis", une=None, debout_=False):
    """Flexion des poignets : l'avant-bras posé sur la cuisse, la main monte et descend."""
    def g(c, q):
        b = P_assis(c, 34, .48, .36, .16) if not debout_ else P_debout(c, penche=3)
        def f(i, X, ep):
            if debout_: w = ep + unit(BAS + X * .12 - AVANT * .20) * L_(c) * .985; a = unit(BAS * cs(mel(-8, 42, q)) - AVANT * sn(mel(-8, 42, q))); return w, -AVANT + X * .3, -AVANT if prise == "sup" else AVANT, a
            ge = b["bassin"] + X * .13 + AVANT * (c.femur * .985); w = ge + V(X[0] * .0, .075, .075); t = mel(-42, 40, q); a = unit(AVANT * cs(t) + HAUT * sn(t)); n = unit(HAUT * cs(t) - AVANT * sn(t)); return w, BAS + X * .4 - AVANT * .4, n if prise == "sup" else -n if prise == "pro" else -X, a
        return mains(c, b, f, une, "hanche" if debout_ else "corps", cou=.4, tete=rad(6))
    return g

# ---------------------------------------------------------------- dos : tirages, rowings, tractions
def g_tirage(posture="assis", m=.41, prise="pro", une=None, y1=1.005, nuque=False, penche=(-2, -14), z=(.14, .075), h=(.045, -.02)):
    """Tirage vertical : des bras tendus en l'air jusqu'au haut de la poitrine."""
    def g(c, q):
        b = P_assis(c, mel(*penche, q), .52) if posture == "assis" else dict(_post(c, posture)); hh = mel(*h, q); nu = b["bassin"] + unit(b["dos"]) * c.tronc; b0 = P_assis(c, penche[0], .52) if posture == "assis" else b; y0 = (b0["bassin"] + unit(b0["dos"]) * c.tronc)[1] + h[0] + math.sqrt((L_(c) * .994) ** 2 - (m - c.epaule) ** 2 - z[0] ** 2)
        fin_y = nu[1] - (.02 if m > .3 else .06) if y1 is None else y1
        def f(i, X, ep): return V(X[0] * m, mel(y0, fin_y, q), nu[2] + (mel(z[0], z[1] + (.04 if m < .25 else 0), q) if not nuque else mel(z[0], -.128, X_doux(0, .55, q))) + (.02 if posture == "assis" else 0)), X * (.75 if m > .3 else .3) + BAS * .85 - AVANT * mel(.1, .4, q), {"pro": AVANT, "sup": -AVANT, "neutre": -X}[prise], HAUT
        return mains(c, b, f, une, ep=((hh, 0), (hh, 0)), cou=.6, tete=rad(-3 + (14 * q if nuque else 0)))
    return g
def g_bras_tendus(posture="debout:22", u0=(0, .55, .80), u1=(.12, -.99, .10), m=.16, une=None, prise="pro"):
    """Tirage bras tendus : des yeux jusqu'aux cuisses."""
    return g_leve(posture, u0, u1, pa0=(0, -.8, .3) if prise == "pro" else (-1, 0, 0), pa1=(0, 0, -1) if prise == "pro" else (-1, 0, 0), l=.965, une=une, monde=True, m=m, coude0=(.8, -.3, 0), coude1=(.6, 0, -.8), mont=(.03, -.02))
def g_rowing(posture="penche:50", m=.29, prise="pro", ou1=(.17, .165), une=None, autre="hanche", alterne=False, av=(.04, -.02), dir0=None, coude=.45):
    """Rowing : des bras tendus vers le sol (ou devant) jusqu'au buste. ou1 : où finit la main, le long du dos et devant le buste."""
    def g(c, q):
        b = _post(c, posture); dos, dev = unit(b["dos"]), unit(b["dev"])
        def f(i, X, ep):
            z = q if not alterne or i == G else 1 - q; ep_ = b["bassin"] + dos * c.tronc + X * c.epaule + dev * mel(*av, z); u0 = BAS if dir0 is None else unit(HAUT * dir0[0] + AVANT * dir0[1]); w0 = ep_ + X * (m - c.epaule) + u0 * math.sqrt((L_(c) * .985) ** 2 - (m - c.epaule) ** 2); w1 = b["bassin"] + dos * ou1[0] + dev * ou1[1] + X * m
            return mel(w0, w1, z), -dev * .8 - dos * .35 + X * coude, {"pro": -dos * (1 if dir0 is None else 0) + (-AVANT if dir0 is None else BAS), "sup": AVANT if dir0 is None else HAUT, "neutre": -X}[prise], None
        return mains(c, b, f, une, autre, ep=((0, mel(*av, q)),) * 2 if not alterne else ((0, 0), (0, 0)), tete=rad(-6), cou=.35 if "assis" not in posture else .6)
    return g
def g_appui_banc(prise="neutre", ou1=(.16, .13), coude_haut=False, bas=None):
    """Rowing à un bras, le genou et la main droits sur le banc, buste à l'horizontale ; le bras gauche tire."""
    def g(c, q):
        dos, dev = _buste(76); b = V(0, .845, -.36); X = GA; ep = b + dos * c.tronc + X * c.epaule + dev * mel(.05, -.03, q); w0 = ep + BAS * L_(c) * .985; w1 = b + dos * (ou1[0] + .035) + dev * ou1[1] + X * .285; ha = b - X * c.hanche; ge = V(-.11, .46 + .055, b[2] + .05); epd = b + dos * c.tronc - X * c.epaule
        return figure(c, b, dos, dev, [V(-.11, .50, ge[2] - c.tibia * .99), V(.20, c.cheville, -.30)], [AVANT * .4 + BAS, AVANT + GA * .2], [V(-.20, .50, epd[2] + .04), mel(w0, w1, q)], [-AVANT + V(-.4, 0, 0), -dev * .8 - dos * .35 + X * .34], [BAS, {"neutre": -X, "pro": -dos}[prise]], pointes=[unit(-AVANT + BAS * .15) * c.pied, unit(AVANT * .97 + GA * .2) * c.pied - HAUT * c.cheville * .75], doigts=(AVANT, None), epaules=((0, 0), (0, mel(.05, -.03, q))), tete=rad(-8), cou=.25, ouvertes=(True, False))
    return g
def g_traction(m=.30, prise="pro", y1=-.165, jambes="plie", penche=(0, -9), nuque=False, y=2.25, amp=1., une=None, archer=0.):
    """Traction : prise (pro, sup, neutre), largeur ; jambes : plie, droites, L, groupe ; archer : le corps monte vers une main, l'autre bras se tend."""
    def g(c, q):
        q = q * amp; ep0 = y - .076 - math.sqrt((L_(c) * .996) ** 2 - (m - c.epaule) ** 2); ye = mel(ep0, y + y1, q); h = mel(.050, -.015, q); dos, dev = _buste(mel(*penche, q)); z = .02 + .10 * q * (0 if nuque else 1) - (.06 * q if nuque else 0); nu = V(archer * q, ye - h, -z if not nuque else .02 + .115 * q); b = nu - dos * c.tronc
        if jambes == "plie": ch = [b + V(X[0] * .075, -(c.femur * .97 + c.tibia * cs(38)), -c.tibia * sn(38) + .05) for X in COTE]; ge = [AVANT, AVANT]; pt = [unit(BAS * .75 - AVANT * .45) * c.pied] * 2
        elif jambes == "droites": ch = [b + V(X[0] * .07, -(c.femur + c.tibia) * .995, .03) for X in COTE]; ge = [AVANT, AVANT]; pt = [unit(BAS * .9 + AVANT * .3) * c.pied] * 2
        elif jambes == "genoux": ch = [b + V(X[0] * .085, -c.femur * .995 + .03, -c.tibia * .97) for X in COTE]; ge = [BAS + AVANT * .5] * 2; pt = [unit(-AVANT * .9 + BAS * .35) * c.pied] * 2
        elif jambes == "L": ch = [b + V(X[0] * .07, .02, (c.femur + c.tibia) * .99) for X in COTE]; ge = [HAUT, HAUT]; pt = [unit(AVANT * .7 + HAUT * .6) * c.pied] * 2
        else: ch = [b + V(X[0] * .07, -.02, .16) for X in COTE]; ge = [AVANT + HAUT * .6] * 2; pt = [unit(BAS * .5 + AVANT * .6) * c.pied] * 2
        pa = {"pro": [AVANT, AVANT], "sup": [-AVANT, -AVANT], "neutre": [-X for X in COTE]}[prise]; po = [V(X[0] * m, y - .076, -.012 if prise != "sup" else .012) for X in COTE]; co = [X * (.8 if m > .25 else .35) + BAS * .85 + AVANT * (.35 if prise == "sup" or m < .25 else -.1) for X in COTE]; do = [HAUT, HAUT]
        if une is not None: j = 1 - une; po[une][0] = COTE[une][0] * .06; po[j], co[j], pa[j], do[j] = repos(c, dict(bassin=b, dos=dos, dev=dev), j, "corps")
        return figure(c, b, dos, dev, ch, ge, po, co, pa, pointes=pt, doigts=tuple(do), epaules=((h, 0), (h, 0)), tete=rad(-6 + (12 * q if nuque else 0)), cou=.3)
    return g
def g_inverse(m=.30, prise="pro", yb=.98, pieds_=0., genoux=False):
    """Traction australienne : le corps droit, talons au sol, la poitrine monte jusqu'à la barre."""
    def g(c, q):
        l = c.tronc + c.femur + c.tibia - .002; P = V(0, .06 + pieds_, .98); yf = yb - .165; zh = P[2] - l * math.sqrt(1 - ((yf - P[1]) / l) ** 2) + .115; yh = yb - .076; D_ = math.sqrt((L_(c) * .99) ** 2 - (m - c.epaule) ** 2)      # les mains finissent contre le bas de la poitrine
        y0, y1_ = .02, yf
        for _ in range(26): y_ = (y0 + y1_) / 2; y0, y1_ = (y_, y1_) if math.hypot(yh - y_, zh - P[2] + l * math.sqrt(1 - ((y_ - P[1]) / l) ** 2)) > D_ else (y0, y_)
        ye = mel(y1_, yf, q); s_ = (ye - P[1]) / l; dos = -AVANT * math.sqrt(1 - s_ * s_) + HAUT * s_; dev = HAUT * math.sqrt(1 - s_ * s_) + AVANT * s_; b = P + dos * (c.femur + c.tibia - .002)
        return figure(c, b, dos, dev, [P + X * .08 for X in COTE], [HAUT, HAUT], [V(X[0] * m, yh, zh) for X in COTE], [X * .7 - dev * .7 - dos * .4 for X in COTE], {"pro": [-dos * .2 + AVANT] * 2, "sup": [-AVANT] * 2, "neutre": [-X for X in COTE]}[prise], pointes=[unit(HAUT * .95 + AVANT * .25) * c.pied] * 2, doigts=(HAUT, HAUT), tete=rad(6), cou=.1)
    return g
