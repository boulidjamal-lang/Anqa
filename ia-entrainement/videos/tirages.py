# Les tirages et leurs machines, copiés sur SmartWorkout et sur les machines des salles (machines-salles.md) : rowings, tirages verticaux, tirages au visage.
# Chaque geste est à côté de sa machine : une poignée au bout d'un levier suit l'arc de ce levier.
from familles_haut import *
from familles_haut import _angle, _buste, _poignet, _hanche_debout, _corps, _course, _post
from familles import _col

def _ch(c, e=.15, zd=0., zg=0., y=0.): return [V(-e, c.cheville + y, zd), V(e, c.cheville + y, zg)]
def _gx(k=.2): return [unit(AVANT + X * k) for X in COTE]
def _genou(c, b, i): return X_.deux_os(b["bassin"] + np.cross(unit(b["dos"]), unit(b["dev"])) * (-1 if i == D else 1) * c.hanche, b["chev"][i], c.femur, c.tibia, np.array(b["genoux"][i], float))
def main_genou(c, b, i):
    """La main libre posée à plat juste au-dessus du genou. -> poignet, coude, paume, doigts"""
    X = COTE[i]; k = _genou(c, b, i); ha = b["bassin"] + X * c.hanche; u = unit(ha - k); n = unit(np.cross(u, X)); n = n if n @ AVANT > 0 else -n; return k + u * .115 + n * .078, X * .8 - AVANT * .3 + HAUT * .1, -n, unit(-u + n * .10)

# ---------------------------------------------------------------- buste penché
def P_pendlay(c, r=.225, angle=80.):
    """Le buste à l'horizontale, assez bas pour que les disques touchent le sol bras tendus."""
    dos, dev = _buste(angle); return dict(bassin=V(0, r + .076 + .985 * L_(c) - dos[1] * c.tronc - dev[1] * .04, -.30), dos=dos, dev=dev, chev=_ch(c), genoux=_gx())
def g_pendlay(m=.31, r=.225):
    def g(c, q):
        a, b = P_pendlay(c, r), P_pendlay(c, r, 72.); b["bassin"] = a["bassin"] + V(0, .015, 0); p = {k: (mel(a[k], b[k], q) if k in ("bassin", "dos", "dev") else a[k]) for k in a}; p["dos"], p["dev"] = _buste(mel(80., 72., q)); av = (.04, -.02)
        def f(i, X, ep): ep = a["bassin"] + a["dos"] * c.tronc + X * c.epaule + a["dev"] * av[0]; w0 = V(X[0] * m, r + .076, ep[2] + .02); w1 = p["bassin"] + p["dos"] * .22 + p["dev"] * .165 + X * m; return mel(w0, w1, q), -p["dev"] * .8 - p["dos"] * .35 + X * .55, -AVANT - p["dos"], None
        return mains(c, p, f, ep=((0, mel(*av, q)),) * 2, tete=rad(-8), cou=.35)
    return g
def g_kroc(c, q):
    """Rowing à un bras debout, en fente : la main libre appuyée sur le haut d'un banc, l'haltère vient à la hanche."""
    dos, dev = _buste(64); b = V(0, .81, -.34); av = mel(.055, -.03, q); ep = b + dos * c.tronc + GA * c.epaule + dev * av; epd = b + dos * c.tronc - GA * c.epaule; w0 = ep + BAS * L_(c) * .985; w1 = b + dos * .13 + dev * .10 + GA * .27; md = V(-.13, .665, epd[2] + .40)
    return figure(c, b, dos, dev, [V(-.11, c.cheville, -.04), V(.15, c.cheville + .01, -.80)], [unit(AVANT - GA * .15), unit(AVANT + GA * .2)], [md, mel(w0, w1, q)], [BAS - GA * .5, -dev * .8 - dos * .35 + GA * .3], [BAS, -GA], pointes=[unit(AVANT * .97 - GA * .2) * c.pied - HAUT * c.cheville * .75, unit(AVANT * .9 + GA * .45) * c.pied - HAUT * c.cheville * .8], doigts=(unit(AVANT + BAS * .06), None), epaules=((.0, .03), (0, av)), tete=rad(-10), cou=.3, ouvertes=(True, False))
def M_kroc(f, d, m, p, q, E):
    a, b = V(0, .585, .40), V(0, .470, 1.16); u = unit(b - a); n = unit(np.cross(u, GA)); n = n if n[1] > 0 else -n
    f.tube(V(0, .06, .62), (a + b) / 2 - n * .06, .026, f.t["cadre"]); f.tube(V(0, .06, 1.62), V(0, .40, 1.22), .026, f.t["cadre"]); f.tube(V(0, .06, .62), V(0, .06, 1.62), .026, f.t["cadre2"]); [f.tube(V(-.22, .03, z), V(.22, .03, z), .026, f.t["cadre2"]) for z in (.62, 1.62)]
    f.coussin((a + b) / 2 - n * .005, GA, u, n, (.135, .39, .034)); f.coussin(V(0, .435, 1.39), GA, AVANT, HAUT, (.135, .20, .034)); M_halteres(seul=G)(f, d, m, p, q, E)

# ---------------------------------------------------------------- barre en T : la machine à plateforme, et celle à appui de poitrine
PIV_T = V(0, .12, -1.72); HAUT_T = .17      # l'axe du levier, derrière ; la hauteur des repose-pieds
def _arc_t(a): return PIV_T + 2.06 * (HAUT * math.sin(a) + AVANT * math.cos(a))
def g_barre_t(c, q, m=.27):
    """Rowing à la barre en T : debout sur la plateforme, buste penché, la poignée large suit l'arc du levier jusqu'au ventre."""
    p = P_penche(c, 58 - 6 * q, .85, .16); p["bassin"] = p["bassin"] + V(0, HAUT_T + .03, .0); p["chev"] = _ch(c, .17, y=HAUT_T); dos, dev = p["dos"], p["dev"]; a0, a1 = math.asin((.66 - PIV_T[1]) / 2.06), math.asin((1.03 - PIV_T[1]) / 2.06); g = _arc_t(mel(a0, a1, q)); av = mel(.045, -.02, q)
    def f(i, X, ep): a = unit(mel(BAS * .95 + AVANT * .25, BAS * .55 + AVANT * .75 - X * .05, q)); n = unit(-AVANT * .9 - HAUT * .25); return _poignet(c, g + X * m, a, n - (n @ a) * a), -dev * .75 - dos * .35 + X * .55, n, a
    return mains(c, p, f, ep=((0, av), (0, av)), tete=rad(-10), cou=.45)
def M_barre_t(f, d, m, p, q, E):
    g = (p.prise[D][0] + p.prise[G][0]) / 2; u = unit(g - PIV_T); w = unit(np.cross(GA, u)); w = w if w[1] > 0 else -w; B = g - w * .30 - u * .02; i = E["pres"]; ha, ge, ch = p.J[8 + 3 * i], p.J[9 + 3 * i], p.J[10 + 3 * i]
    f.tube(V(0, .05, -1.72), V(0, .05, .48), .032, f.t["cadre2"]); f.tube(V(-.32, .05, -1.72), V(.32, .05, -1.72), .032, f.t["cadre2"]); f.tube(V(-.30, .05, .46), V(.30, .05, .46), .030, f.t["cadre2"]); f.boite(PIV_T, GA, HAUT, AVANT, (.07, .06, .07), f.t["cadre"])
    for s in (-1, 1): f.tube(V(0, .05, .02), V(s * .17, .10, .02), .024, f.t["cadre2"]); f.boite(V(s * .17, HAUT_T - .015, .05), GA, HAUT, AVANT, (.075, .014, .15), f.t["coussin"]); f.tube(V(s * .17, .05, .05), V(s * .17, HAUT_T - .03, .05), .022, f.t["cadre"])
    f.tube(PIV_T, B, .026, f.t["cadre"]); l = np.linalg.norm(B - PIV_T); r = unit(B - PIV_T); pts = np.array([m.pt(PIV_T + r * l * k) for k in np.linspace(0, 1, 121)]); jambe = np.array([m.pt(a + (b - a) * k) for a, b in ((ha, ge), (ge, ch)) for k in np.linspace(0, 1, 61)]); t_ = np.linalg.norm(pts[:, None] - jambe[None], axis=2).min(1).argmin() / 120 * l
    m.tube(PIV_T, PIV_T + r * t_, .026, m.t["cadre"], bouts=False); m.gommer(ha, ge, .092); m.gommer(ge, ch, .066); m.gommer(ha + V(0, -.02, -.035), ha + V(0, -.06, -.045), .125)
    f.tube(B, g + w * .02, .024, f.t["cadre"]); [f.disque(B + w * .03 + u * k, u, r_, .038, f.t["poids"]) for k, r_ in ((.06, .19), (.105, .19), (.150, .15))]; f.tube(B + w * .03, B + w * .03 + u * .20, .018, f.t["acier"])
    m.tube(g - GA * .36, g + GA * .36, .0150, m.t["poids"])
PIV_A = V(0, .20, -1.02)
def g_barre_t_appui(c, q, m=.30):
    """Rowing barre en T, la poitrine sur le coussin : debout sur les cale-pieds inclinés, les poignées larges montent de part et d'autre de la poitrine."""
    dos, dev = _buste(54); b = dict(bassin=V(0, .98, -.36), dos=dos, dev=dev, chev=[V(X[0] * .13, .335, -.80) for X in COTE], genoux=[AVANT * .8 + BAS * .2 + X * .12 for X in COTE], pointes=[unit(AVANT * .62 - HAUT * .78) * c.pied for X in COTE]); R = 1.235; a = mel(rad(23), rad(47), q); g = PIV_A + R * (HAUT * math.sin(a) + AVANT * math.cos(a)); av = mel(.055, -.02, q)
    def f(i, X, ep): k = unit(mel(BAS + AVANT * .12, BAS * .75 + AVANT * .45, q)); n = unit(-AVANT * .8 - HAUT * .3); return _poignet(c, g + X * m, k, n - (n @ k) * k), -dev * .8 - dos * .2 + X * .85, n, k
    return mains(c, b, f, ep=((0, av), (0, av)), tete=rad(-12), cou=.35)
def M_barre_t_appui(f, d, m, p, q, E):
    b = V(0, .98, -.36); dos, dev = _buste(54); g = (p.prise[D][0] + p.prise[G][0]) / 2; u = unit(g - PIV_A); w = unit(np.cross(GA, u)); w = w if w[1] > 0 else -w; B = g - w * .24 - u * .06; pad = b + dos * .30 + dev * .155
    f.tube(V(0, .05, -1.08), V(0, .05, .30), .034, f.t["cadre2"]); f.tube(V(-.28, .05, -1.08), V(.28, .05, -1.08), .032, f.t["cadre2"]); [f.tube(V(0, .05, .28), V(s * .34, .05, .62), .030, f.t["cadre2"]) for s in (-1, 1)]
    f.tube(V(0, .06, .16), pad + dev * .05, .034, f.t["cadre"]); f.coussin(pad, GA, dos, dev, (.125, .175, .036)); f.tube(V(0, .06, -1.04), V(0, .46, -.72), .032, f.t["cadre"])
    k = unit(AVANT * .62 - HAUT * .78); n = unit(np.cross(k, GA)); n = n if n[1] > 0 else -n
    for s in (-1, 1): c_ = V(s * .13, .335, -.80) + k * .055 - n * .085; f.boite(c_, GA, k, n, (.062, .16, .010), f.t["coussin"]); f.tube(V(0, .30, -.86), c_, .020, f.t["cadre2"])
    f.tube(PIV_A, B, .026, f.t["cadre"]); f.disque(PIV_A, GA, .045, .10, f.t["cadre2"]); f.tube(B, g, .022, f.t["cadre"]); [f.disque(B + u * k_, u, r_, .038, f.t["poids"]) for k_, r_ in ((.05, .17), (.095, .17))]; f.tube(B, B + u * .15, .018, f.t["acier"]); m.tube(g - GA * .40, g + GA * .40, .0150, m.t["poids"])

# ---------------------------------------------------------------- poulies : un bras, sur un banc, en fente
P_BANC = V(.16, .14, 1.42)
def g_rowing_banc_poulie(c, q):
    """Rowing à un bras à la poulie basse : un genou sur l'assise, la main libre en haut du dossier incliné, le buste penché ; la main tire du sol jusqu'à la hanche."""
    dos, dev = _buste(50); b = V(0, .81, -.30); av = mel(.06, -.03, q); ep = b + dos * c.tronc + GA * c.epaule + dev * av; w0 = ep + unit(P_BANC - ep) * L_(c) * .985; w1 = b + dos * .11 + dev * .03 + GA * .275; ge = V(-.11, .515, b[2] + .335)
    return figure(c, b, dos, dev, [ge + V(0, .02, -c.tibia * .995), V(.16, c.cheville, -.16)], [AVANT + BAS * .4, unit(AVANT + GA * .15)], [V(-.10, 1.165, .385), mel(w0, w1, q)], [BAS * .8 - GA * .5, -AVANT * .6 - dev * .4 + HAUT * .3 + GA * .3], [BAS - AVANT * .35, -GA], pointes=[unit(-AVANT * .75 + BAS * .5) * c.pied, unit(AVANT * .97 + GA * .2) * c.pied - HAUT * c.cheville * .75], doigts=(unit(AVANT * .92 - HAUT * .32 + GA * .15), None), epaules=((0, .02), (0, av)), tete=rad(-14), cou=.45, ouvertes=(True, False))
def M_rowing_banc_poulie(f, d, m, p, q, E):
    a, b = V(0, .52, .13), V(0, 1.10, .50); u = unit(b - a); n = unit(np.cross(GA, u)); n = n if n[1] > 0 else -n
    f.tube(V(0, .05, -.42), V(0, .05, .74), .028, f.t["cadre2"]); [f.tube(V(-.22, .03, z), V(.22, .03, z), .026, f.t["cadre2"]) for z in (-.42, .74)]; f.tube(V(0, .06, -.30), V(0, .41, -.10), .026, f.t["cadre"]); f.tube(V(0, .06, .70), (a + b) / 2 - n * .06, .024, f.t["cadre"])
    f.coussin(V(0, .435, -.10), GA, AVANT, HAUT, (.135, .22, .036)); f.coussin((a + b) / 2 - n * .036, GA, u, n, (.135, .35, .036)); M_poulie(P_BANC, "etrier", une=G)(f, d, m, p, q, E)
def g_tirage_haut_un(c, q):
    """Tirage haut à un bras : assis face au dossier incliné, la main libre posée dessus ; la poignée descend de devant le front jusqu'à la poitrine."""
    b = P_assis(c, mel(8, -3, q), .52, .40, .25); dos, dev = b["dos"], b["dev"]; P0 = V(.18, 1.92, 1.12); av = mel(.06, -.03, q); ep = b["bassin"] + dos * c.tronc + GA * c.epaule + dev * av + dos * mel(.03, -.015, q); w0 = ep + unit(P0 - ep) * L_(c) * .985; w1 = b["bassin"] + dos * .37 + dev * .175 + GA * .20
    return mains(c, b, lambda i, X, e_: (mel(w0, w1, q), BAS * .8 - AVANT * .3 + GA * .35, -GA, None) if i == G else (V(-.10, 1.075, .40), BAS * .7 - GA * .7, BAS - AVANT * .5, unit(AVANT * .7 + HAUT * .6 + GA * .1)), ep=((0, .03), (mel(.03, -.015, q), av)), cou=.7, ouvertes=(True, False))
def M_tirage_haut_un(f, d, m, p, q, E):
    a, b = V(0, .50, .20), V(0, 1.05, .47); u = unit(b - a); n = unit(np.cross(GA, u)); n = n if n[1] > 0 else -n
    f.tube(V(0, .05, -.40), V(0, .05, .74), .028, f.t["cadre2"]); [f.tube(V(-.22, .03, z), V(.22, .03, z), .026, f.t["cadre2"]) for z in (-.40, .74)]; f.tube(V(0, .06, -.20), V(0, .36, -.05), .026, f.t["cadre"]); f.tube(V(0, .06, .68), (a + b) / 2 - n * .06, .024, f.t["cadre"])
    f.coussin(V(0, .382, -.02), GA, AVANT, HAUT, (.135, .20, .036)); f.coussin((a + b) / 2 - n * .036, GA, u, n, (.135, .31, .036)); M_poulie((.18, 1.62, 1.16), "etrier", une=G)(f, d, m, p, q, E)
def P_fente_penche(c, angle=50.):
    dos, dev = _buste(angle); return dict(bassin=V(0, .80, -.24), dos=dos, dev=dev, chev=[V(-.11, c.cheville, .14), V(.15, c.cheville + .01, -.70)], genoux=[unit(AVANT - GA * .15), unit(AVANT + GA * .2)], pointes=[unit(AVANT * .97 - GA * .15) * c.pied - HAUT * c.cheville * .75, unit(AVANT * .9 + GA * .4) * c.pied - HAUT * c.cheville * .8])
def g_rowing_fente(c, q):
    """Rowing bas à un bras : en fente, buste penché, l'autre main sur le genou de devant ; la poignée monte du sol jusqu'aux côtes."""
    b = P_fente_penche(c, mel(54, 48, q)); P0 = V(.18, .14, 1.32); av = mel(.055, -.03, q); ep = b["bassin"] + b["dos"] * c.tronc + GA * c.epaule + b["dev"] * av; w0 = ep + unit(P0 - ep) * L_(c) * .985; w1 = b["bassin"] + b["dos"] * .16 + b["dev"] * .07 + GA * .26
    return mains(c, b, lambda i, X, e_: (mel(w0, w1, q), -AVANT * .7 + HAUT * .5 + GA * .35, -GA, None) if i == G else main_genou(c, b, D), ep=((0, .02), (0, av)), tete=rad(-14), cou=.45, ouvertes=(True, False))
def M_rowing_neutre_large(f, d, m, p, q, E):
    """Le rowing assis avec une barre à poignées parallèles, à la largeur des épaules."""
    P0 = V(0, .62, 1.18); K = []; c0 = (p.prise[D][0] + p.prise[G][0]) / 2; v = unit(P0 - c0)
    for i in (D, G): h, l, a, n = p.prise[i]; t = m if i == E["pres"] else f; k = h + v * .085; K.append(k); [t.tube(h + l * s * .058, k + l * s * .020, .0085, t.t["acier"], reflet=False) for s in (-1, 1)]; t.tube(h - l * .062, h + l * .062, .0155, t.t["poids"])
    m.tube(K[0], K[1], .0125, m.t["acier"]); A = (K[0] + K[1]) / 2 + v * .10; [m.tube(k + (A - k) * .15, A, .0070, m.t["acier"], reflet=False) for k in K]; c = _course(P0, A, E, "c"); f.cable([A, P0]); m.disque(A, GA, .014, .014, m.t["acier"], trou=False)
    colonne(f, 0, 1.36, c, haut=1.60, pile=(.26, .92)); f.tube(V(0, .62, 1.34), P0, .020, f.t["cadre2"]); poulie(f, P0); f.tube(V(0, .07, 1.36), V(0, .07, -.20), .032, f.t["cadre2"]); pieds(f, (-.12,), .34); f.boite(V(0, .39, .93), GA, unit(V(0, .92, .38)), unit(V(0, .38, -.92)), (.27, .17, .012), f.t["cadre"]); f.tube(V(0, .09, .98), V(0, .34, .95), .026, f.t["cadre"]); f.coussin(V(0, .385, .10), GA, AVANT, HAUT, (.155, .34, .038))

# ---------------------------------------------------------------- machines à leviers : la poitrine contre l'appui
PIV_BAS, PIV_HAUT, PIV_ARR = V(.36, .20, .42), V(.38, 1.90, .52), V(.34, 1.98, -.32)
def g_leviers(sens="bas", m=.24, une=None, large=False):
    """Rowing à la machine. sens : bas (leviers devant les pieds), haut (un portique devant), arriere (tirage haut : l'axe est derrière la tête). Les mains suivent l'arc du levier."""
    def g(c, q):
        b = P_assis(c, 6, .52, .44, .23); av = mel(.055, -.03, q)
        def f(i, X, ep):
            ep0 = b["bassin"] + b["dos"] * c.tronc + X * c.epaule + b["dev"] * .055; P = {"bas": PIV_BAS, "haut": PIV_HAUT, "arriere": PIV_ARR}[sens]; dy = {"bas": -.10, "haut": -.26, "arriere": .34}[sens]; w0 = ep0 + unit(AVANT + HAUT * dy / .5) * L_(c) * .97; w0[0] = X[0] * m; g0 = w0 + unit(AVANT + HAUT * dy / .5) * .076; r = math.hypot(g0[1] - P[1], g0[2] - P[2]); z1 = {"bas": .13, "haut": .10, "arriere": .17}[sens]; y1 = P[1] + (1 if sens == "bas" else -1) * math.sqrt(max(r * r - (z1 - P[2]) ** 2, .01)); a0, a1 = math.atan2(g0[1] - P[1], g0[2] - P[2]), math.atan2(y1 - P[1], z1 - P[2])
            t = mel(a0, a1 if abs(a1 - a0) < math.pi else a1 - 2 * math.pi * np.sign(a1), q); h = V(X[0] * m, P[1] + r * math.sin(t), P[2] + r * math.cos(t)); co = b["bassin"] + b["dos"] * c.tronc * .72 + X * (.30 if large else .22) - AVANT * .20; av_ = unit(mel(w0 - ep0, h - co, q)); n = -X if not large else BAS - AVANT * .2; n = unit(n - (n @ av_) * av_); return _poignet(c, h, av_, n), -AVANT * .8 + X * (.75 if large else .30) + BAS * .35, n, av_
        return mains(c, b, f, une, "corps", ep=((0, av), (0, av)), cou=.7)
    return g
def M_leviers(sens="bas", une=None, pile=False, large=False):
    def x(f, d, m, p, q, E):
        f.tube(V(0, .05, -.34), V(0, .05, .92), .032, f.t["cadre2"]); [f.tube(V(-.30, .04, z), V(.30, .04, z), .028, f.t["cadre2"]) for z in (-.34, .92)]; siege(f, .415); f.tube(V(0, .06, .46), V(0, .98, .40), .030, f.t["cadre"]); f.coussin(V(0, .92, .262), GA, HAUT, AVANT, (.115, .165, .034)); f.tube(V(0, .92, .29), V(0, .92, .41), .024, f.t["cadre2"])
        if sens == "haut":
            for s in (-1, 1): f.tube(V(s * .44, .04, .98), V(s * .40, 1.92, .54), .030, f.t["cadre"])
            f.tube(V(-.40, 1.92, .54), V(.40, 1.92, .54), .028, f.t["cadre"]); f.tube(V(-.44, .05, .98), V(.44, .05, .98), .028, f.t["cadre2"])
        if sens == "arriere":
            for s in (-1, 1): f.tube(V(s * .42, .04, -.72), V(s * .36, 2.0, -.34), .030, f.t["cadre"]); f.tube(V(s * .42, .05, -.72), V(s * .30, .05, .90), .028, f.t["cadre2"])
            f.tube(V(-.36, 2.0, -.34), V(.36, 2.0, -.34), .028, f.t["cadre"])
        if pile: colonne(f, 0, .92, .30 * q, haut=1.55, pile=(.22, .90))
        for i, s in ((D, -1), (G, 1)):
            g, l, a, n = p.prise[i]; act = une is None or une == i; t = m if i == E["pres"] else f; P = {"bas": PIV_BAS, "haut": PIV_HAUT, "arriere": PIV_ARR}[sens] * np.array([s, 1, 1.]); u = unit(g - P) if act else unit(V(0, {"bas": 1, "haut": -1, "arriere": -.35}[sens], {"bas": -.25, "haut": -.1, "arriere": 1}[sens]))
            r = np.linalg.norm((g - P)[1:]) if act else .80; B = V(P[0], *(P + u * r)[1:]) if act else P + u * .72; T = f if sens != "bas" else t; av = unit(V(0, *(B - P)[1:])); C = B - av * .02 + AVANT * (.05 if sens != "arriere" else .03)
            T.tube(P, C, .024, T.t["cadre"])
            if sens == "bas": T.tube(P, P - av * .10, .024, T.t["cadre"]); T.disque(P + av * .22 + GA * s * .075, GA, .17, .045, T.t["poids"]); T.tube(P + av * .22, P + av * .22 + GA * s * .13, .016, T.t["acier"])
            else: k = P - av * .34 if sens == "arriere" else P + AVANT * .30 + HAUT * .10 - av * .05; T.tube(P, k, .024, T.t["cadre"]); T.disque(k + GA * s * .075, GA, .17, .045, T.t["poids"]); T.tube(k, k + GA * s * .13, .016, T.t["acier"])
            if act: t.tube(C, g + (GA * s * .055 if large else -a * .0 + AVANT * .05), .016, t.t["cadre"]); t.tube(g - l * .060, g + l * .060, .0165, t.t["poids"])
    return x

# ---------------------------------------------------------------- la machine à dips et tractions assistés : à genoux sur le coussin qui monte et descend
def M_assistee(dips=False):
    def x(f, d, m, p, q, E):
        k = (p.J[9] + p.J[12]) / 2; f.coussin(k + V(0, -.095, -.04), GA, AVANT, HAUT, (.21, .17, .036)); f.tube(k + V(0, -.14, .02), V(0, k[1] - .14, .56), .026, f.t["cadre"]); [f.tube(V(-.34, .05, z), V(.34, .05, z), .030, f.t["cadre2"]) for z in (-.40, .98)]; [f.tube(V(s * .30, .05, -.40), V(s * .30, .05, .98), .028, f.t["cadre2"]) for s in (-1, 1)]
        colonne(f, 0, .92, max(0., .95 - k[1]) * .5, haut=1.75, pile=(.22, .98)); h = 1.50 if dips else 2.34
        for s in (-1, 1): f.tube(V(s * .30, .05, .60), V(s * .30, h, .60), .032, f.t["cadre"], bouts=False)
        f.tube(V(-.30, h, .60), V(.30, h, .60), .028, f.t["cadre"])
        for i, s in ((D, -1), (G, 1)):
            g, l, a, n = p.prise[i]; t = m if i == E["pres"] else f
            if dips: t.tube(V(s * .30, g[1], .60), V(g[0], g[1], .14), .022, t.t["cadre"]); t.tube(V(g[0], g[1], .14), V(g[0], g[1], -.12), .0185, t.t["poids"])
            else: f.tube(V(s * .30, 2.32, .60), V(s * .30, g[1] + .02, .04), .024, f.t["cadre"])
        if not dips: f.tube(V(-.60, p.prise[D][0][1] - .05, -.04), V(-.36, p.prise[D][0][1], 0), .0165, f.t["poids"]); f.tube(V(.36, p.prise[G][0][1], 0), V(.60, p.prise[G][0][1] - .05, -.04), .0165, f.t["poids"]); f.tube(V(-.37, p.prise[D][0][1], 0), V(.37, p.prise[G][0][1], 0), .0165, f.t["poids"])
    return x
def g_dips_assistes(c, q):
    """Dips assistés : à genoux sur le coussin, buste un peu penché, les coudes vers l'arrière."""
    y, m = 1.12, .285; yw = y + .078; L = L_(c) * .992; dos, dev = _buste(mel(6, 20, q)); nu = V(0, mel(yw + math.sqrt(L * L - (m - c.epaule) ** 2) - .012, yw + .275, q), mel(.02, .10, q)); b = nu - dos * c.tronc; ch, ge = [], []
    for X in COTE: k = b + X * .10 + unit(BAS + AVANT * mel(.16, .30, q)) * c.femur; ch.append(k + unit(-AVANT + BAS * .10) * c.tibia)
    return figure(c, b, dos, dev, ch, [AVANT + BAS * .6] * 2, [V(X[0] * m, yw, 0) for X in COTE], [-AVANT + X * .30 for X in COTE], [-X for X in COTE], pointes=[unit(-AVANT * .9 + BAS * .35) * c.pied] * 2, doigts=(BAS, BAS), epaules=((mel(-.012, .03, q), 0),) * 2, cou=.65)

# ---------------------------------------------------------------- triceps et mollets : ceux qui ne ressemblaient pas à SmartWorkout
def g_kickback_banc(c, q):
    """Kickback à un bras : le genou et la main droits sur le banc, le bras gauche collé au buste, coude haut ; seul l'avant-bras se tend vers l'arrière."""
    dos, dev = _buste(76); b = V(0, .845, -.36); ep = b + dos * c.tronc + GA * c.epaule; co = ep + unit(-dos * .98 + GA * .10 - dev * .10) * c.bras; po = co + arc(unit(BAS * .95 + AVANT * .30), unit(-dos * .985 - dev * .05), q) * c.avantbras; ge = V(-.11, .515, b[2] + .05); epd = b + dos * c.tronc - GA * c.epaule
    return figure(c, b, dos, dev, [V(-.11, .50, ge[2] - c.tibia * .99), V(.20, c.cheville, -.30)], [AVANT * .4 + BAS, AVANT + GA * .2], [V(-.20, .50, epd[2] + .04), po], [-AVANT + V(-.4, 0, 0), vers(ep, co, po)], [BAS, -GA], pointes=[unit(-AVANT + BAS * .15) * c.pied, unit(AVANT * .97 + GA * .2) * c.pied - HAUT * c.cheville * .75], doigts=(AVANT, None), tete=rad(-8), cou=.25, ouvertes=(True, False))
def M_halteres_genoux(f, d, m, p, q, E):
    """Un haltère posé debout sur chaque genou, tenu par la main."""
    for i in (1 - E["pres"], E["pres"]): haltere((p.J[9 + 3 * i] + V(0, .175, -.045), HAUT, AVANT, GA), m, m, .062)
def M_ceinture_poulie(f, d, m, p, q, E):
    """Une ceinture à la taille, reliée à la poulie basse devant."""
    h = (p.J[8] + p.J[11]) / 2 + p.dos * .05; P = V(0, .14, 1.05); K = h + p.dev * .16 + BAS * .05; [m.tube(h + p.lat * s * .135 + p.dev * .02, K, .012, m.t["coussin"]) for s in (-1, 1)]; c = _course(P, K, E, "c"); m.cable([K, P]); _col(f, P, c, 2.05)

# ---------------------------------------------------------------- les classiques redessinés d'après SmartWorkout
def refaire(cle, geste, mat, tour, plongee, **k):
    """Un classique d'exos.py change de geste ou de machine ; son cadre se mesure à nouveau."""
    e = EXOS[cle]; e.update(geste=accorder(geste, mat), tour=tour, plongee=plongee, **k); mt.MATERIEL[cle] = mat; mt.SCENES.pop(cle, None)
refaire("rowing-t", g_barre_t, M_barre_t, -118, 8)
refaire("tirage-une-main", g_rowing_banc_poulie, M_rowing_banc_poulie, -122, 6)
refaire("rowing-barre", g_rowing("penche:72", .29, "pro", (.15, .165)), mt.rowing_barre, -116, 8)
# le soulevé de terre se voit de face, comme chez SmartWorkout : les deux mains sur la barre, devant les tibias
EXOS["souleve-terre"].update(tour=-38, plongee=8, vue="face", muscles={"quadriceps": 1, "adductors": 0, "forearm": 0}); EXOS["souleve-terre"].pop("profil", None); mt.SCENES.pop("souleve-terre", None)
