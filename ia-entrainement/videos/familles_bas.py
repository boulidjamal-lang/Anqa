# Poses libres (le corps entier par ses angles) et familles du bas du corps : squats, fentes, soulevés, machines à jambes, hanches, mollets, lombaires.
from familles_haut import *
from familles_haut import _angle, _buste, _poignet, _hanche_debout, _suspendu, _au_sol, _corps, _course, _vers_oeil, _post, _pique
from exos import Pose, main_plate
from mouvement import poing
def tourner(p, axe, degres, o):
    """Toute la pose tournée autour d'un axe passant par o."""
    k = unit(np.array(axe, float)); a = rad(degres); K = np.array([[0, -k[2], k[1]], [k[2], 0, -k[0]], [-k[1], k[0], 0]]); R_ = np.eye(3) + math.sin(a) * K + (1 - math.cos(a)) * K @ K; o = np.array(o, float); t = lambda P: (np.asarray(P) - o) @ R_.T + o
    q = Pose(t(p.J), [t(m) for m in p.M], [(t(x[0]), R_ @ x[1], R_ @ x[2], R_ @ x[3]) for x in p.prise]); q.tete, q.regard, q.lat, q.dos, q.dev = t(p.tete), R_ @ p.regard, R_ @ p.lat, R_ @ p.dos, R_ @ p.dev; q.plates = getattr(p, "plates", (False, False)); return q
def corps(c, b, t, jD, jG, aD, aG, tl=0., vr=0., tt=0., cou=0., mains="poing", ep=(0, 0), roule=0., lacet=0., vh=0.):
    """b : le bassin ; t : le buste (0 droit, 90 à plat ventre, −90 sur le dos) ; tl : penché sur le côté ; vr : les épaules tournées ; vh : les hanches tournées ; roule : tout le corps
    tourné autour de lui-même ; lacet : autour de la verticale. Une jambe : ("p", x, y, z[, vers où plie le genou]) cheville posée, ou (levée, écartée, genou, pointe). Un bras :
    ("m", x, y, z, coude[, paume, doigts]) poignet placé, ("b", haut, devant, dehors, coude[, paume, doigts]) placé par rapport à la nuque dans le repère du buste, ou (levé, écarté, coude, tourné, paume)."""
    B = np.array(b, float); dos = HAUT * cs(t) + AVANT * sn(t); dev = AVANT * cs(t) - HAUT * sn(t); lat = GA.copy(); dh, lh = dev * cs(vh) + lat * sn(vh), lat * cs(vh) - dev * sn(vh)
    ds, ls = dos * cs(tl) + lat * sn(tl), lat * cs(tl) - dos * sn(tl); dv = dev; dv, ls = dv * cs(vr) + ls * sn(vr), ls * cs(vr) - dv * sn(vr); nu = B + ds * c.tronc; J = np.zeros((20, 3)); M, P = [None] * 2, [None] * 2; J[1] = nu
    for i, s, j, a in ((D, -1, jD, aD), (G, 1, jG, aG)):
        X, Xh = ls * s, lh * s; ha = B + Xh * c.hanche; epa = nu + X * c.epaule + ds * ep[0] + dv * ep[1]
        if j[0] == "s": ge = ha + np.array(j[1], float) * c.femur; ch = ge + np.array(j[2], float) * c.tibia; to = np.array(j[3], float) * c.pied
        elif j[0] == "p":
            ch = np.array(j[1:4], float); pole = np.array(j[4], float) if len(j) > 4 else dh; ge = deux_os(ha, ch, c.femur, c.tibia, pole); v = ch - ha; l = np.linalg.norm(v)
            if l > (c.femur + c.tibia) * .9995: ch = ha + v / l * (c.femur + c.tibia) * .999; ge = ha + v / l * c.femur
            to = np.array(j[5], float) * c.pied if len(j) > 5 else unit(np.array([X[0] * .2, 0, 1.])) * c.pied - HAUT * c.cheville * .75
        else:
            e, ec, f, po = (tuple(j) + (0, 0, 0, 0))[:4]; u = cs(ec) * (-dos * cs(e) + dh * sn(e)) + sn(ec) * Xh; w = dos * sn(e) + dh * cs(e); w = unit(w - (w @ u) * u); ge = ha + u * c.femur; r = u * cs(f) - w * sn(f); ch = ge + r * c.tibia; k = u * sn(f) + w * cs(f); to = (k * cs(po) + r * sn(po)) * c.pied
        J[8 + 3 * i:11 + 3 * i] = ha, ge, ch; J[19 if i == D else 18] = ch + to
        if a[0] == "b": r_ = lambda v: tuple(ds * v[0] + dv * v[1] + X * v[2]); a = ("m", *(nu + np.array(r_(a[1:4]))), r_(a[4]), r_(a[5]) if len(a) > 5 and a[5] is not None else None, r_(a[6]) if len(a) > 6 and a[6] is not None else None)
        if a[0] == "s": co = epa + np.array(a[1], float) * c.bras; w = co + np.array(a[2], float) * c.avantbras; n, do = np.array(a[3], float), np.array(a[4], float)
        elif a[0] == "m":
            w = np.array(a[1:4], float); v = w - epa; l = np.linalg.norm(v); m = (c.bras + c.avantbras) * .9985; w = epa + v / l * m if l > m else w; co = deux_os(epa, w, c.bras, c.avantbras, np.array(a[4], float)); n = np.array(a[5], float) if len(a) > 5 and a[5] is not None else -X; fa = unit(w - co); do = unit(np.array(a[6], float)) if len(a) > 6 and a[6] is not None else fa
        else:
            e, ec, f, r, m = (tuple(a) + (0, 0, 0, 0, 0))[:5]; u = cs(ec) * (-ds * cs(e) + dv * sn(e)) + sn(ec) * X; w0 = ds * sn(e) + dv * cs(e); w0 = unit(w0 - (w0 @ u) * u); v0 = np.cross(w0, u) * s; q = w0 * cs(r) + v0 * sn(r); co = epa + u * c.bras; do = fa = u * cs(f) + q * sn(f); w = co + fa * c.avantbras; k = -u * sn(f) + q * cs(f); n = k * sn(m) - (-w0 * sn(r) + v0 * cs(r)) * cs(m)
        n = unit(n - (n @ do) * do) if np.linalg.norm(n - (n @ do) * do) > 1e-3 else unit(np.cross(do, X))
        if a[0] == "m" and mains != "ouvertes" and not X_.BRUT:
            libre = len(a) < 7 or a[6] is None; co, do, n = X_.bras_naturel(epa, co, w, do, n, libre, X, ds, dv, s, nu); n = unit(n - (n @ do) * do)
            if not libre: do, n = X_.poignet_naturel(unit(w - co), do, np.cross(do, n) * -s, s)
        pouce = np.cross(do, n) * (1 if i == D else -1); J[2 + 3 * i:5 + 3 * i] = epa, co, w; M[i] = (main_plate if mains == "ouvertes" else poing)(w, do, n, pouce, c.k); P[i] = (w + c.k * (do * .076 + n * .030), pouce, do, n)
    hh = unit(ds * (1 - cou) + HAUT * cou) if cou else ds; ff = unit(dv - (dv @ hh) * hh); hh, ff = hh * cs(tt) + ff * sn(tt), ff * cs(tt) - hh * sn(tt); base = nu + ds * c.cou * .45 + hh * c.cou * .55; J[0] = base + ff * .105 * c.k; lt = np.cross(hh, ff)
    for s, oe, oo in ((-1, 14, 16), (1, 15, 17)): J[oe] = base + hh * c.tete + ff * .085 * c.k + lt * s * .032 * c.k; J[oo] = base + hh * c.tete * .5 - ff * .005 * c.k + lt * s * .077 * c.k
    p = Pose(J, M, P); p.tete, p.regard, p.lat, p.dos, p.dev = base, ff, ls, ds, dv
    if mains == "ouvertes": p.plates = (True, True)
    if roule: p = tourner(p, ds, roule, B)
    if lacet: p = tourner(p, HAUT, lacet, [B[0], 0, B[2]])
    return p
def mix(a, b, q):
    if (a is None) != (b is None): return a if q < .5 else b
    if isinstance(a, dict): return {k: mix(a[k], b.get(k, a[k]), q) for k in a}
    if isinstance(a, (tuple, list)): return tuple(mix(x, y, q) for x, y in zip(a, b))
    if a is None or isinstance(a, (str, bool)): return a
    return a + (b - a) * q
def S(b, t, jD, jG=None, aD=(3, 6, 8), aG=None, **k): return dict(b=b, t=t, jD=jD, jG=jG or miroir(jD), aD=aD, aG=aG or miroir(aD), **k)
def miroir(x):
    """Le même membre de l'autre côté : les x changent de signe quand il est placé dans l'espace."""
    if x[0] not in ("p", "m"): return x
    f = lambda v: (-v[0],) + tuple(v[1:]) if v is not None else None; return (x[0], -x[1]) + tuple(x[2:4]) + tuple(f(v) for v in x[4:])
def absolu(c, k, n):
    """Le même membre, placé dans l'espace au lieu d'être donné par ses angles : deux poses clés écrites différemment se mélangent alors."""
    p = corps(c, **k); i = 0 if n in ("jD", "aD") else 1; a, b, e = (8, 9, 10) if n[0] == "j" else (2, 3, 4); a, b, e = [p.J[x + 3 * i] for x in (a, b, e)]; v = b - (a + e) / 2; pole = tuple(v / np.linalg.norm(v)) if np.linalg.norm(v) > .03 else tuple(p.dev if n[0] == "j" else -p.dev)
    if n[0] == "j": return ("p", *e, pole, tuple((p.J[18 + (i == 0)] - e) / c.pied))
    return ("m", *e, pole, tuple(p.prise[i][3]), tuple(p.prise[i][2]))
def segments(c, k, n):
    """Le même membre par la direction de ses deux os, et celle de la main (ou du pied) : pour passer d'une pose à l'autre sans que le coude ou le poignet se retourne d'un coup."""
    p = corps(c, **k); i = 0 if n in ("jD", "aD") else 1; a, b, e = [p.J[x + 3 * i] for x in ((8, 9, 10) if n[0] == "j" else (2, 3, 4))]; u, v = unit(b - a), unit(e - b)
    return ("s", u, v, (p.J[18 + (i == 0)] - e) / c.pied) if n[0] == "j" else ("s", u, v, p.prise[i][3], p.prise[i][2])
def tour_(u, v, q, par):
    """De la direction u à la direction v, en tournant ; « par » : le côté choisi quand elles sont opposées."""
    d = float(np.clip(u @ v, -1, 1))
    if d < -.94: m = unit(par - (par @ u) * u * .9); return tour_(u, m, q * 2, par) if q < .5 else tour_(m, v, q * 2 - 1, par)
    a = math.acos(d); return u if a < 1e-4 else (math.sin((1 - q) * a) * u + math.sin(q * a) * v) / math.sin(a)
def tour_main(n0, d0, n1, d1, q):
    """La main tourne d'un bloc : paume et doigts restent perpendiculaires."""
    A, B = [np.stack([d, n, np.cross(d, n)], 1) for d, n in ((d0, n0), (d1, n1))]; R_ = B @ A.T; a = math.acos(float(np.clip((np.trace(R_) - 1) / 2, -1, 1)))
    if a < 1e-4: return n0, d0
    if a > math.pi - .02: w, V_ = np.linalg.eigh((R_ + R_.T) / 2); k = V_[:, -1]
    else: k = np.array([R_[2, 1] - R_[1, 2], R_[0, 2] - R_[2, 0], R_[1, 0] - R_[0, 1]]) / (2 * math.sin(a))
    K = np.array([[0, -k[2], k[1]], [k[2], 0, -k[0]], [-k[1], k[0], 0]]); M = np.eye(3) + math.sin(q * a) * K + (1 - math.cos(q * a)) * K @ K; return M @ n0, M @ d0
def g_poses(*K, leve=None, temps=None):
    """Passe d'une pose clé à la suivante, sans s'arrêter en chemin ; leve : (côté, hauteur) du pied qui fait un pas."""
    n_ = len(K); T_ = temps or [i / max(n_ - 1, 1) for i in range(n_)]; k0 = {k: v for d_ in K for k, v in d_.items()}; Z = [{**{k: 0. if not isinstance(k0[k], (tuple, str)) else k0[k] for k in k0}, **d_} for d_ in K]
    genre = lambda x: x[0] if isinstance(x[0], str) else "angles"; vu, par_os = [], {}
    def entre(A, B, u):
        """D'une pose à une autre ; un membre donné par ses os tourne, il ne coupe pas."""
        s = mix(A, B, u)
        for n in par_os:
            a, b = A[n], B[n]; av = AVANT * cs(s["t"]) - HAUT * sn(s["t"])
            s[n] = ("s", tour_(a[1], b[1], u, av), tour_(a[2], b[2], u, av), unit(np.array(mix(tuple(a[3]), tuple(b[3]), u)))) if n[0] == "j" else ("s", tour_(a[1], b[1], u, av), tour_(a[2], b[2], u, av), *tour_main(a[3], a[4], b[3], b[4], u))
        return s
    # où l'on en est dans la suite des poses (0, 1, 2…), à l'avancée q : la vitesse ne tombe jamais à zéro à une pose de passage
    p_ = [1 / (b - a) for a, b in zip(T_, T_[1:])]; v_cle = [p_[0]] + [2 * a * b / (a + b) for a, b in zip(p_, p_[1:])] + [p_[-1]] if n_ > 1 else []
    def place(q):
        i = max(j for j in range(n_ - 1) if q >= T_[j] - 1e-9); h = T_[i + 1] - T_[i]; u = min(1., (q - T_[i]) / h); u2, u3 = u * u, u * u * u
        return i + (3 * u2 - 2 * u3) + h * (v_cle[i] * (u3 - 2 * u2 + u) + v_cle[i + 1] * (u3 - u2))
    def droit(x): i = min(int(x + 1e-9), n_ - 2); return entre(Y[i], Y[i + 1], min(1., max(0., x - i)))
    Y = list(Z); W_ = .24      # W_ : à cette distance d'une pose de passage, le chemin s'arrondit au lieu de tourner d'un coup
    def g(c, q):
        if n_ == 1: return corps(c, **Z[0])
        for n in ("jD", "jG", "aD", "aG"):
            if len({genre(z[n]) for z in Z}) > 1: V_ = [absolu(c, z, n) for z in Z]; [z.__setitem__(n, v) for z, v in zip(Z, V_)]
        if not vu:       # un coude, un genou ou une main qui sauterait d'une image à l'autre : ce membre passe d'une pose à la suivante par les angles de ses os
            vu.append(1); jambes_libres = {n for n in ("jD", "jG") if len({round(float(z["b"][1]), 1) for z in Z}) > 1 and Z[0][n][0] == "p" and np.linalg.norm(np.array(Z[0][n][1:4], float) - np.array(Z[-1][n][1:4], float)) > .35}; P = [g(c, x / 60) for x in range(61)]; J_ = np.stack([p.J for p in P])
            for n, k_, m_ in (("aD", 3, 0), ("aG", 6, 1), ("jD", 9, None), ("jG", 12, None)):
                v_ = np.linalg.norm(np.diff(J_[:, k_] - J_[:, k_ - 1], axis=0), axis=1).max(); a_ = 0. if m_ is None else max(math.degrees(math.acos(float(np.clip((x[1:] * x[:-1]).sum(1), -1, 1).min()))) for x in (np.stack([p.prise[m_][3] for p in P]), np.stack([p.prise[m_][2] for p in P])))
                if v_ > (.10 if m_ is not None else .16 if n in jambes_libres else .24) or a_ > 34: par_os[n] = [segments(c, z, n) for z in Z]
            for a, b in (("aD", "aG"), ("jD", "jG")):      # les deux côtés d'un geste symétrique passent par le même chemin
                if (a in par_os) != (b in par_os) and np.abs(J_[[0, -1], 2 if a == "aD" else 8:5 if a == "aD" else 11] * [-1, 1, 1] - J_[[0, -1], 5 if a == "aD" else 11:8 if a == "aD" else 14]).max() < .012: n = a if b in par_os else b; par_os[n] = [segments(c, z, n) for z in Z]
            for n, O in par_os.items():
                for k, o in enumerate(O): Y[k] = {**Y[k], n: o}
        x = place(q) if n_ > 2 else q; j = int(round(x))
        if n_ > 2 and 0 < j < n_ - 1 and abs(x - j) < W_: A, B = droit(j - W_), droit(j + W_); u = (x - j + W_) / (2 * W_); s = entre(entre(A, Y[j], u), entre(Y[j], B, u), u)
        else: s = droit(x)
        if leve: n = "jD" if leve[0] == D else "jG"; k = list(s[n]); k[2] += leve[1] * math.sin(math.pi * q); s[n] = tuple(k)
        return corps(c, **s)
    return g
def g_tenue(s, souffle=.006):
    """Une position tenue : elle ne fait que respirer."""
    def g(c, q): z = dict(s); b = list(z["b"]); b[1] += souffle * (q - .5); z["b"] = tuple(b); return corps(c, **z)
    return g

# ---------------------------------------------------------------- squats
def _bras_squat(c, b, dos, dev, tenue, q=0.):
    """Où sont les bras pendant un squat ou une fente. -> poignets, coudes, paumes, doigts"""
    nu = b + dos * c.tronc; po, co, pa, do = [], [], [], []
    for i in (D, G):
        X = COTE[i]; ep = nu + X * c.epaule
        if tenue == "dos": a = HAUT * .95 + X * .10 + AVANT * .05; po.append(_poignet(c, nu + dos * .040 - dev * .085 + X * .40, a, dev)); co.append(BAS * .9 - AVANT * .35 + X * .25); pa.append(dev); do.append(a)
        elif tenue == "devant-barre": a = unit(HAUT * .75 - dev * .55 + X * .1); po.append(_poignet(c, nu + dos * .035 + dev * .115 + X * .27, a, HAUT * .5 + dev * .6)); co.append(dev + X * .10 - dos * .25); pa.append(HAUT * .5 + dev * .6); do.append(a)
        elif tenue == "coupe": po.append(nu - dos * .150 + dev * .200 + X * .062); co.append(BAS + X * .30); pa.append(-X); do.append(unit(HAUT + dev * .30 - X * .30))
        elif tenue == "au-dessus": po.append(nu + X * .50 + HAUT * math.sqrt(((c.bras + c.avantbras) * .993) ** 2 - (.50 - c.epaule) ** 2) - AVANT * (.02)); co.append(X * .5 - AVANT); pa.append(AVANT); do.append(None)
        elif tenue == "zercher": e = nu - dos * .21 + dev * .20 + X * .20; po.append(e + unit(HAUT * .9 + dev * .25 - X * .45) * c.avantbras); co.append(e - ep); pa.append(-dev); do.append(None)
        elif tenue == "cotes": po.append(ep + unit(BAS + X * .16 + AVANT * .03) * (c.bras + c.avantbras) * .985); co.append(-AVANT * .9 + X * .3); pa.append(-X); do.append(None)
        elif tenue == "entre": po.append(ep + unit(BAS + X * (-.25)) * (c.bras + c.avantbras) * .985); co.append(-AVANT * .4 + X * .8); pa.append(-X); do.append(None)
        elif tenue == "tendus": th = mel(18, 84, q); po.append(ep + unit(BAS * cs(th) + AVANT * sn(th)) * (c.bras + c.avantbras) * .98); co.append(X * .6 - AVANT * .3 + BAS * .5); pa.append(BAS * sn(th) - X * cs(th)); do.append(None)
        elif tenue == "epaules": po.append(ep + X * .04 - HAUT * .02 + AVANT * .13); co.append(BAS * .9 + X * .4 + AVANT * .4); pa.append(-X); do.append(None)
        elif tenue == "croises": po.append(nu - dos * .06 + dev * .17 - X * .10); co.append(dev * .8 + BAS * .5 + X * .4); pa.append(-dev); do.append(unit(-X + dos * .4))
        elif tenue == "sangles": po.append(ep + unit(AVANT + HAUT * .25 * (1 + q)) * (c.bras + c.avantbras) * mel(.62, .98, q) - X * .08); co.append(BAS + X * .3); pa.append(-X); do.append(None)
        elif tenue == "montants": po.append(V(X[0] * .37, .99, .33)); co.append(BAS * .8 + X * .6); pa.append(-X); do.append(None)
        elif tenue == "poignees": po.append(ep + X * .06 - HAUT * .02 + dev * .16); co.append(BAS + X * .2); pa.append(-X); do.append(unit(HAUT * .4 + dev))
        else: r = repos(c, dict(bassin=b, dos=dos, dev=dev), i); po.append(r[0]); co.append(r[1]); pa.append(r[2]); do.append(r[3])
    return po, co, pa, tuple(do)
def g_squat(tenue="dos", e=.19, fond=.96, penche=37, recul=.25, pointes=.40, saut=0., talons=0., mur=None, pause=False, amplitude=1.):
    """fond : la hauteur des hanches en bas, en longueurs de tibia ; saut : la fin du geste est en l'air ; talons : surélevés."""
    if tenue == "devant-barre": return X_.bras_imposes(_g_squat(tenue, e, fond, penche, recul, pointes, saut, talons, mur, amplitude))      # la barre sur les épaules : les coudes devant, à leur largeur
    return _g_squat(tenue, e, fond, penche, recul, pointes, saut, talons, mur, amplitude)
def _g_squat(tenue, e, fond, penche, recul, pointes, saut, talons, mur, amplitude):
    def g(c, q):
        r = q if not saut else max(0., 1 - q / .62); air = 0. if not saut else saut * max(0., (q - .62) / .38) ** .7; ty = c.cheville + talons
        dos, dev = _buste(mel(4 if mur is None else 0, penche if mur is None else 0, r)); y = mel(ty + math.sqrt((c.tibia + c.femur - .004) ** 2 - (e - c.hanche) ** 2), ty + c.tibia * fond, r * amplitude); b = V(0, y + air, -.02 - recul * r); ch = [V(X[0] * e, ty + air, 0 if mur is None else mur) for X in COTE]
        if mur is not None: b[2] = 0.; y1 = ty + math.sqrt(max((c.tibia + c.femur - .004) ** 2 - mur ** 2 - (e - c.hanche) ** 2, .1)); b[1] = mel(y1, ty + c.tibia * 1.0, r)
        po, co, pa, do = _bras_squat(c, b, dos, dev, tenue, r); bas = air > .01
        return figure(c, b, dos, dev, ch, [unit(AVANT * .9 + X * (.48 + max(0, e - .2) * 1.6)) for X in COTE], po, co, pa, pointes=[unit(AVANT * .92 + X * pointes) * c.pied - HAUT * (c.cheville * .75 + talons * .8) if not bas else unit(BAS * .8 + AVANT * .5) * c.pied for X in COTE], doigts=do, cou=.75)
    return g
def g_mur_jambe(): return None
def pointe(c, s, tendu=20.):
    """Le pied au bout d'un tibia qui va vers s : à angle droit devant, plus ou moins tendu (degrés)."""
    s = unit(np.array(s, float)); f = unit(np.array([0, s[2], -s[1]])); f = unit(f - (f @ s) * s); return unit(f * cs(tendu) + s * sn(tendu)) * c.pied
def g_une_jambe(type_="pistolet", tenue="tendus", fond=.42, y0=0.):
    """Squat sur la jambe gauche : l'autre tendue devant (pistolet), pliée derrière (shrimp, patineur), ou le long d'une boîte (step-down)."""
    def g(c, q):
        dos, dev = _buste(mel(3, 34 if type_ != "crevette" else 18, q)); h = y0 + c.cheville + c.femur + c.tibia - .004; b = V(.05, mel(h, y0 + c.cheville + c.tibia * fond, q), mel(-.01, -.20 if type_ == "pistolet" else -.16, q)); ha = b - GA * c.hanche
        if type_ == "pistolet": u = unit(AVANT * mel(.35, 1, q) + HAUT * mel(-.95, .10, q)); chD = ha + u * (c.femur + c.tibia) * .985; ge = AVANT + HAUT; pt = pointe(c, u, 12)
        elif type_ == "boite": chD = ha + V(-.02, -(c.femur + c.tibia) * mel(.97, .93, q), mel(.10, .22, q)); ge = AVANT; pt = unit(AVANT * .95 - HAUT * .3) * c.pied
        elif type_ == "crevette": k = ha + unit(BAS - AVANT * mel(-.05, .20, q)) * c.femur; s_ = unit(HAUT - AVANT * mel(.62, .75, q)); chD = k + s_ * c.tibia; ge = BAS + AVANT * .3; pt = pointe(c, s_, 38)      # le pied tenu contre la fesse
        else: k = V(ha[0], 0, 0) + ha * np.array([0, 1, 1]) + unit(BAS * mel(1, .80, q) - AVANT * mel(.0, .75, q)) * c.femur; s_ = unit(-AVANT * mel(1, .75, q) + HAUT * mel(.25, .60, q)); chD = k + s_ * c.tibia; ge = BAS + AVANT * .3; pt = pointe(c, s_, 35)
        po, co, pa, do = _bras_squat(c, b, dos, dev, tenue, max(q, .0))
        if type_ == "crevette": po = list(po); po[D] = chD + HAUT * .02; co = list(co); co[D] = -AVANT - GA * .3; do = (None, do[1])
        return figure(c, b, dos, dev, [chD, V(.07, y0 + c.cheville, 0)], [ge, AVANT + GA * .12], po, co, pa, pointes=[pt, unit(AVANT * .97 + GA * .1) * c.pied - HAUT * c.cheville * .75], doigts=do, cou=.7)
    return g
def g_sissy(tenue="hanches"):
    """Squat sissy : sur la pointe des pieds, les genoux partent loin devant, le corps droit des genoux aux épaules."""
    def g(c, q):
        a = rad(mel(2, 50, q)); ge = V(0, c.cheville + .07 * min(1, q * 3) + c.tibia * math.cos(rad(mel(1, 62, q))), c.tibia * math.sin(rad(mel(1, 62, q)))); u = unit(HAUT * math.cos(a) - AVANT * math.sin(a)); b = ge + u * c.femur; dos = u; dev = unit(AVANT * math.cos(a) + HAUT * math.sin(a)); ch = [V(X[0] * .10, c.cheville + .07 * min(1, q * 3), 0) for X in COTE]; po, co, pa, do = _bras_squat(c, b, dos, dev, tenue, q)
        return figure(c, b, dos, dev, ch, [AVANT, AVANT], po, co, pa, pointes=[unit(AVANT * .8 - HAUT * (.35 + .5 * min(1, q * 3))) * c.pied] * 2, doigts=do, cou=.3)
    return g

# ---------------------------------------------------------------- fentes et montées
def g_fente(type_="statique", tenue="cotes", y_av=0., y_ar=0., saut=0., tourne=0., devant=None, fin=None):
    """statique, avant (le pied avant part), arriere (le pied arrière part), croisee, bulgare. La jambe gauche est devant."""
    def g(c, q):
        av1, ar1 = V(.105, c.cheville + y_av, .36), V(-.105, .185, -.515); hau = c.cheville + math.sqrt((c.tibia + c.femur - .004) ** 2 - .0004); tenu = tenue
        if type_ == "bulgare": return X_.fente_bulgare(c, q) if tenue == "hanches" else _bulgare(c, q, tenue)
        if type_ == "statique": av, ar = av1, V(-.105, mel(.155, .185, q), mel(-.50, -.515, q)); hy, hz = mel(.785 + y_av * .6, .485 + y_av * .5, q), mel(-.05, -.065, q); pa_ = V(-.01, -.145, .030)
        else:
            if type_ == "avant": av0, ar0 = V(.105, c.cheville, -.44), V(-.105, c.cheville, -.44)
            else: av0, ar0 = V(.105, c.cheville + y_av, .36), V(-.105, c.cheville + y_av, .36)
            if type_ == "croisee": ar1 = V(.26, .185, -.30); av1 = V(.105, c.cheville + y_av, .30); av0, ar0 = V(.105, c.cheville + y_av, .30), V(-.105, c.cheville + y_av, .30)
            l = .10 * math.sin(math.pi * q); av = mel(av0, av1, q) + HAUT * (l if type_ == "avant" else 0); ar = mel(ar0, ar1, q) + HAUT * (l if type_ != "avant" else 0); z0 = av0[2]; hy = mel(hau + y_av - .002, .485 + y_av * .5, q ** .9); hz = mel(z0 - .01, -.065 if type_ != "croisee" else .02, q); pa_ = mel(unit(AVANT * .97 - GA * .12) * c.pied - HAUT * c.cheville * .75, V(-.01, -.145, .030), q)
        if saut: k = 1 - q; hy = mel(.50, 1.02, q); av = V(.105, mel(c.cheville, .30, q), mel(.36, .14, q)); ar = V(-.105, mel(.185, .34, q), mel(-.515, -.20, q)); hz = -.05; pa_ = V(-.01, -.145, .03)
        if fin: hz = mel(z0 - .01, fin[1], q)      # à la Smith : la barre descend droit, le buste se penche et le bassin reste près du pied avant
        dos, dev = _buste(mel(3, fin[0] if fin else 8 if type_ != "croisee" else 14, q)); b = V(0, hy, hz); po, co, pa, do = _bras_squat(c, b, dos, dev, tenu, q)
        if tourne: return _tourne_buste(c, b, dos, dev, [ar, av], [unit(AVANT * .8 + BAS * .5), AVANT + GA * .1], tourne * q, pa_)
        return figure(c, b, dos, dev, [ar, av], [unit(AVANT * .8 + BAS * .5), unit(AVANT + GA * .10)], po, co, pa, pointes=[pa_, unit(AVANT * .97 + GA * .12) * c.pied - HAUT * c.cheville * .75], doigts=do, cou=.6)
    return g
def _tourne_buste(c, b, dos, dev, ch, ge, a, pa_):
    nu = b + dos * c.tronc; r = lambda v: v * math.cos(rad(a)) + np.cross(dos, v) * math.sin(rad(a)); d2 = r(dev); X2 = r(GA); ce = nu - dos * .16 + d2 * .42; po = [ce - X2 * .05, ce + X2 * .05]; p = figure(c, b, dos, d2, ch, ge, po, [BAS - X2 * .5, BAS + X2 * .5], [X2, -X2], pointes=[pa_, unit(AVANT * .97 + GA * .12) * c.pied - HAUT * c.cheville * .75], cou=.6)
    for i, s in ((D, -1), (G, 1)): p.J[8 + 3 * i] = b + GA * s * c.hanche; p.J[9 + 3 * i] = deux_os(p.J[8 + 3 * i], ch[i], c.femur, c.tibia, np.array(ge[i], float))
    return p
def _bulgare(c, q, tenue):
    dos, dev = _buste(mel(6, 17, q)); b = V(0, mel(.815, .500, q), mel(.02, -.105, q)); po, co, pa, do = _bras_squat(c, b, dos, dev, tenue, q); return figure(c, b, dos, dev, [V(-.105, .495, -.53), V(.105, c.cheville, .27)], [unit(AVANT * .8 + BAS * .5), unit(AVANT + GA * .10)], po, co, pa, pointes=[V(-.01, -.055, -.155), unit(AVANT * .97 + GA * .12) * c.pied - HAUT * c.cheville * .75], doigts=do, cou=.6)
def g_laterale(tenue="coupe", pas=True, e=.52, fond=1.02):
    """Fente latérale (un pas de côté) ou squat cosaque (pieds déjà écartés) : une jambe se plie, l'autre reste tendue."""
    def g(c, q):
        hau = c.cheville + c.tibia + c.femur - .006
        if pas: chG = V(mel(.10, e * 1.35, q), c.cheville + .08 * math.sin(math.pi * q), 0); chD = V(-.10, c.cheville, 0); b = V(mel(0, e * .95, q), mel(hau, c.cheville + c.tibia * fond, q), -.17 * q)
        else: chG, chD = V(e, c.cheville, 0), V(-e, c.cheville, 0); b = V(mel(0, e * .62, q), mel(c.cheville + math.sqrt((c.tibia + c.femur - .006) ** 2 - (e - c.hanche) ** 2), c.cheville + c.tibia * (fond - .40), q), -.14 * q)
        dos, dev = _buste(mel(3, 30, q)); po, co, pa, do = _bras_squat(c, b, dos, dev, tenue, q); return figure(c, b, dos, dev, [chD, chG], [AVANT - GA * .1, unit(AVANT + GA * .45)], po, co, pa, pointes=[unit(AVANT - GA * .2) * c.pied - HAUT * c.cheville * .75, unit(AVANT + GA * .35) * c.pied - HAUT * c.cheville * .75], doigts=do, cou=.7)
    return g
def g_monte(tenue="cotes", h=.42, genou=False, cote=False):
    """Montée sur banc : le pied gauche dessus pousse, le corps se redresse en haut (genou : l'autre genou monte devant)."""
    def g(c, q):
        zb = .34 if not cote else 0.; xb = .10 if not cote else .30; chG = V(xb, h + c.cheville, zb); hh = h + c.cheville + c.tibia + c.femur - .006; b = V(mel(0, xb - .09, q) if cote else 0, mel(c.cheville + c.tibia + c.femur - .035, hh, q), mel(-.03, zb - .02, q)); f0 = V(-.10, c.cheville, -.08 if not cote else 0)
        f1 = V(-.10, h + c.cheville, zb) if not genou else b + V(-c.hanche, -.02, c.femur) + V(0, -c.tibia, 0); chD = mel(f0, f1, q) + (HAUT * .10 * math.sin(math.pi * q) - AVANT * .08 * math.sin(math.pi * q)); dos, dev = _buste(mel(14, 3, q)); po, co, pa, do = _bras_squat(c, b, dos, dev, tenue, 1 - q); pt = unit(AVANT * .97) * c.pied - HAUT * c.cheville * .75
        return figure(c, b, dos, dev, [chD, chG], [AVANT, AVANT + GA * .08], po, co, pa, pointes=[pt, pt], doigts=do, cou=.7)
    return g

# ---------------------------------------------------------------- soulevés
def g_tire(**k): return lambda c, q: X_.tirer_du_sol(c, q, **k)
def g_souleve(e=.13, m=.27, y0=.575, z0=-.335, p0=61, zb=(.115, .125), pointes=.25, prise="pro", sol=0., halt=False):
    """Du sol à debout ; sumo : e grand, m petit ; hexagonale ou haltères sur les côtés : zb proche de 0."""
    def g(c, q):
        h = sol + c.cheville + math.sqrt((c.tibia + c.femur - .004) ** 2 - (e - c.hanche) ** 2); k = q ** .80; dos, dev = _buste(mel(p0, 1, q ** 1.12)); b = V(0, mel(y0, h, k), z0 * (1 - q) ** 1.05 - .01); nu = b + dos * c.tronc; L = L_(c) * .994; po = []
        for X in COTE: ep = nu + X * c.epaule + dev * .02 * (1 - q); dz = mel(*zb, q) - .030 - ep[2]; po.append(V(X[0] * m, ep[1] - math.sqrt(max(L * L - dz * dz - (m - c.epaule) ** 2, .01)), ep[2] + dz))
        return figure(c, b, dos, dev, [V(X[0] * e, c.cheville + sol, 0) for X in COTE], [unit(AVANT + X * (.15 + max(0, e - .2) * 3.2)) for X in COTE], po, [X * .7 - AVANT * .3 for X in COTE], [-AVANT, -AVANT] if prise == "pro" else [-X for X in COTE], pointes=[unit(AVANT + X * pointes) * c.pied - HAUT * c.cheville * .75 for X in COTE], epaules=((0, .02 * (1 - q)),) * 2, cou=.45)
    return g
def g_charniere(p1=70, plie=.085, recul=.29, e=.12, m=.27, tenue="barre", sol=0., une=False, appui=False, p0=2, zb=(.115, .105)):
    """La charnière de hanches (soulevé roumain, good morning) : q = 1, en bas. une : sur la jambe gauche, l'autre monte derrière ; appui : l'autre pied juste derrière."""
    def g(c, q):
        h = sol + _hanche_debout(c, e); dos, dev = _buste(mel(p0, p1, q)); b = V(0 if not (une or appui) else .05, h - plie * q, -recul * q - .01); nu = b + dos * c.tronc; L = L_(c) * .994
        if tenue == "dos": po, co, pa, do = _bras_squat(c, b, dos, dev, "dos")
        elif tenue in ("croises", "hanches"): po, co, pa, do = _bras_squat(c, b, dos, dev, tenue)
        else:
            po = []; do = (None, None); co = [X * .7 - AVANT * .3 for X in COTE]; pa = [-AVANT, -AVANT] if tenue == "barre" else [-X for X in COTE]
            for X in COTE: ep = nu + X * c.epaule; dz = mel(*zb, q) - .030 - ep[2]; po.append(V(X[0] * m, ep[1] - math.sqrt(max(L * L - dz * dz - (m - c.epaule) ** 2, .01)), ep[2] + dz))
        ch = [V(X[0] * e, c.cheville + sol, 0) for X in COTE]; ge = [unit(AVANT + X * .15)for X in COTE]; pt = [unit(AVANT * .97 + X * .2) * c.pied - HAUT * c.cheville * .75 for X in COTE]
        if une: ha = b - GA * c.hanche; u = unit(BAS * cs(mel(2, 78, q)) - AVANT * sn(mel(2, 78, q))); ch[D] = ha + u * (c.femur + c.tibia) * .985; ch[G] = V(.06, c.cheville + sol, 0); pt[D] = unit(BAS * .7 - AVANT * .5 * q + AVANT * (1 - q)) * c.pied; ge[D] = BAS + AVANT * .5
        if appui: ch[D] = V(-.12, c.cheville + .06, -.20); ch[G] = V(.10, c.cheville, 0); pt[D] = V(0, -.12, .10)
        return figure(c, b, dos, dev, ch, ge, po, co, pa, pointes=pt, doigts=do, cou=.35)
    return g
def g_balance(haut=.98, une=None, haltere_=False):
    """Swing : la charge passe entre les jambes, puis les hanches la projettent devant. haut : la direction des bras à la fin (0 horizontal, 1 au-dessus)."""
    def g(c, q):
        dos, dev = _buste(mel(58, -2, min(1, q * 1.6))); k = min(1, q * 1.6); e = .20; h = c.cheville + math.sqrt((c.tibia + c.femur - .006) ** 2 - (e - c.hanche) ** 2); b = V(0, mel(h - .13, h, k), mel(-.27, .0, k)); nu = b + dos * c.tronc; th = mel(-28, 90 + 85 * haut, q)
        def f(i, X, ep): u = unit(BAS * cs(th) + AVANT * sn(th)); w = ep + u * L_(c) * .985; w[0] = X[0] * .05; return w, X * .7 + BAS * .2, -X * .2 + (BAS * sn(th) - AVANT * cs(th)), None
        S_ = dict(bassin=b, dos=dos, dev=dev, chev=[V(X[0] * e, c.cheville, 0) for X in COTE], genoux=[unit(AVANT + X * .4) for X in COTE]); return mains(c, S_, f, une, "corps", cou=.5)
    return g
