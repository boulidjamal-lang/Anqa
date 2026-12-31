# Les gestes, exercice par exercice : un squelette 3D (proportions du bonhomme à l'encre) pour une avancée q de 0 (départ) à 1 (fin du geste).
# x : vers la gauche du personnage ; y : en haut ; z : devant lui. Le sol est à y = 0. D : son côté droit, G : son côté gauche.
import math, numpy as np
from mouvement import Corps, Camera, deux_os, poing, unit, HAUT, BAS, AVANT, D, G
GA = np.array([1., 0, 0]); COTE = (-GA, GA)
rad = math.radians
V = lambda *a: np.array(a, float)
mel = lambda a, b, q: a + (b - a) * q
def arc(a, b, q):
    """Entre deux directions, sur l'arc le plus court."""
    a, b = unit(a), unit(b); w = math.acos(np.clip(a @ b, -1, 1))
    return a if w < 1e-4 else (math.sin((1 - q) * w) * a + math.sin(q * w) * b) / math.sin(w)

BRUT = False      # vrai : les bras tels que la formule les donne, même impossibles (pour comparer)
class Pose:
    """J : 20 articulations ; M : les deux mains ; prise[i] : (centre du poing, axe vers le pouce, doigts, paume)."""
    def __init__(s, J, M, prise): s.J, s.M, s.prise = J, M, prise

def main_plate(poignet, a, n, l, k):
    """21 points d'une main ouverte (à plat par terre) : a vers les doigts, n où regarde la paume, l vers le pouce."""
    P = [(0, 0), (.020, .028), (.045, .048), (.066, .062), (.082, .072)] + [(x, y) for y, X in ((.030, (.088, .122, .145, .163)), (.010, (.092, .132, .157, .176)), (-.010, (.088, .125, .148, .165)), (-.029, (.080, .106, .122, .136))) for x in X]
    return np.array([poignet + k * (a * x + l * y + n * .008) for x, y in P])
def croix(a, b): return np.array([a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]])      # vingt fois plus vite que np.cross sur trois nombres
def _tourner(a, b, v):
    """La plus petite rotation qui mène a sur b, appliquée à v."""
    x = croix(a, b); k = float(a @ b); return -v if k < -.9999 else v + croix(x, v) + croix(x, croix(x, v)) / (1 + k)
def _angles_bras(ep, co, po, t, out, dos, dev, s):
    """Combien l'avant-bras est tourné (+ paume vers le haut), et le bras autour de son os (+ vers le dehors), en degrés ; None quand le bras est presque tendu : ça ne se voit pas."""
    hu, av = unit(co - ep), unit(po - co); fl = math.degrees(math.acos(max(-1, min(1, float(hu @ av)))))
    if not 38 < fl < 170: return None
    f = unit(-hu + (hu @ av) * av); e = croix(av, f) * -s; main = math.degrees(math.atan2(t @ e, t @ f)); w = unit(av - (av @ hu) * hu)
    rot = math.degrees(math.atan2(w @ _tourner(-dos, hu, out), w @ _tourner(-dos, hu, dev))) if -hu @ dos > -.62 else None; return main, rot, fl
PRISE_LIBRE = True      # la main peut se retourner quand la formule l'a mise à l'envers (jamais au milieu d'un geste : prise_tenue)
def prise_tenue(g):
    """Une main ne change pas de prise en route : si elle se retournait au milieu du geste, elle garde du début à la fin celle qui était demandée."""
    vu = []
    def h(c, q):
        global PRISE_LIBRE
        if not vu:
            P = [g(c, x / 12) for x in range(13)]; vu.append(any((a.prise[i][3] @ b.prise[i][3]) < -.5 and (a.prise[i][2] @ b.prise[i][2]) > .5 for a, b in zip(P, P[1:]) for i in (D, G)))
        if not vu[0]: return g(c, q)
        avant, PRISE_LIBRE = PRISE_LIBRE, False
        try: return g(c, q)
        finally: PRISE_LIBRE = avant
    return h
def bras_naturel(ep, co, po, a, n, libre, out, dos, dev, s, nuque):
    """Un bras possible : si la main ou l'épaule tournent plus que le corps ne le permet, le coude pivote autour de la ligne épaule-poignet, juste ce qu'il faut ; si le pouce est à l'envers, la main se retourne.
    libre : la main suit l'avant-bras (ses doigts n'ont pas de direction imposée)."""
    k = po - ep; L = np.linalg.norm(k)
    if L < 1e-6: return co, a, n
    k = k / L; o = ep + k * ((co - ep) @ k); r = co - o; r2 = croix(k, r)
    def main_de(c_, n_):
        ab = unit(po - c_); a_ = ab if libre else a; n1 = unit(n_ - (n_ @ a_) * a_); return a_, n1, croix(a_, n1) * -s
    def exces(d, n_):
        c_ = o + r * math.cos(d) + r2 * math.sin(d); a_, n1, t = main_de(c_, n_); g = _angles_bras(ep, c_, po, t, out, dos, dev, s)
        if g is None: return 0., c_, a_, n1
        poids = min(1., (g[2] - 38) / 25); x = max(0., abs(g[0]) - 96) + (max(0., g[1] - 108, -96 - g[1]) if g[1] is not None else 0.)
        b = c_ - nuque; prof_ = np.linalg.norm(b - dos * (b @ dos)); x += max(0., .12 - prof_) * 400 if -.52 < b @ dos < 0 else 0.; return x * poids, c_, a_, n1
    e0 = exces(0., n)
    if e0[0] <= .5: return e0[1:] if libre else (co, a, n)
    g = _angles_bras(ep, co, po, main_de(co, n)[2], out, dos, dev, s)
    if PRISE_LIBRE and g and abs(g[0]) > 138 and exces(0., -n)[0] < e0[0]: n = -n; e0 = exces(0., n)
    if e0[0] <= .5: return e0[1:]
    cout = lambda d: exces(math.radians(d), n)[0] * 6 + abs(d); m = min(range(-80, 81, 8), key=cout); m = min((m + d for d in (-6, -4, -2, 0, 2, 4, 6)), key=cout); m = min((m + d / 2 for d in (-3, -2, -1, 0, 1, 2, 3)), key=cout)
    return exces(math.radians(m), n)[1:]
def poignet_naturel(ab, a, t, s):
    """La main ne se plie pas à plus de 62 degrés sur l'avant-bras ; l'axe de ce qu'elle tient ne bouge pas. -> doigts, paume"""
    p = ab - (ab @ t) * t
    if np.linalg.norm(p) < .25: return a, croix(t * -s, a)
    p = unit(p); w = math.degrees(math.atan2(croix(p, a) @ t, p @ a)); w2 = max(-62., min(62., w))
    if abs(w - w2) > .5: x = math.radians(w2); a = p * math.cos(x) + croix(t, p) * math.sin(x)
    return a, croix(t * -s, a)
def bras_imposes(g):
    """Un geste dont les coudes ne bougent pas (calés contre la cuisse, sur un pupitre) : ses bras restent ceux de la formule."""
    def h(c, q):
        global BRUT
        avant, BRUT = BRUT, True
        try: return g(c, q)
        finally: BRUT = avant
    return h
def figure(c, bassin, dos, dev, chev, genoux, poignets, coudes, paumes, pointes=None, doigts=(None, None), epaules=((0, 0), (0, 0)), tete=0., cou=0., ouvertes=False):
    """dos : du bassin vers le cou ; dev : devant le buste ; genoux, coudes : de quel côté ils se plient ; paumes : où elles regardent ;
    epaules : par côté, montée et avancée (m) ; tete : la tête penchée vers l'avant par rapport à la verticale (rad)."""
    dos, dev = unit(dos), unit(dev); lat = np.cross(dos, dev); nuque = bassin + dos * c.tronc
    J = np.zeros((20, 3)); M, prise = [None, None], [None, None]; J[1] = nuque
    for i, s in ((D, -1), (G, 1)):
        X = lat * s
        ep = nuque + X * c.epaule + dos * epaules[i][0] + dev * epaules[i][1]; ha = bassin + X * c.hanche
        po = np.array(poignets[i], float); u = po - ep; l = np.linalg.norm(u); m = (c.bras + c.avantbras) * .9985
        if l > m: po = ep + u / l * m
        co = deux_os(ep, po, c.bras, c.avantbras, np.array(coudes[i], float)); ge = deux_os(ha, chev[i], c.femur, c.tibia, np.array(genoux[i], float))
        ab = unit(po - co); a = ab if doigts[i] is None else unit(doigts[i]); n = np.array(paumes[i], float); n = unit(n - (n @ a) * a)
        plate = ouvertes[i] if isinstance(ouvertes, tuple) else ouvertes
        if not plate and not BRUT:
            co, a, n = bras_naturel(ep, co, po, a, n, doigts[i] is None, X, dos, dev, s, nuque); n = unit(n - (n @ a) * a)
            if doigts[i] is not None: a, n = poignet_naturel(unit(po - co), a, np.cross(a, n) * -s, s)
        pouce = np.cross(a, n) * (1 if i == D else -1)
        J[2 + 3 * i:5 + 3 * i] = ep, co, po; J[8 + 3 * i:11 + 3 * i] = ha, ge, chev[i]
        J[19 if i == D else 18] = chev[i] + (pointes[i] if pointes else unit(AVANT * .97 + COTE[i] * .25) * c.pied - HAUT * c.cheville * .75)
        M[i] = (main_plate if plate else poing)(po, a, n, pouce, c.k); prise[i] = (po + c.k * (a * .076 + n * .030), pouce, a, n)
    # la tête : entre la ligne du dos et la verticale
    hh = unit(dos * (1 - cou) + HAUT * cou) if cou else dos
    ff = unit(dev - (dev @ hh) * hh); hh, ff = hh * math.cos(tete) + ff * math.sin(tete), ff * math.cos(tete) - hh * math.sin(tete)
    base = nuque + dos * c.cou * .45 + hh * c.cou * .55; J[0] = base + ff * .105 * c.k
    for i, s, oe, oo in ((D, -1, 14, 16), (G, 1, 15, 17)):
        J[oe] = base + hh * c.tete + ff * .085 * c.k + lat * s * .032 * c.k; J[oo] = base + hh * c.tete * .5 - ff * .005 * c.k + lat * s * .077 * c.k
    p = Pose(J, M, prise); p.tete, p.regard, p.lat, p.dos, p.dev = base, ff, lat, dos, dev
    p.plates = ouvertes if isinstance(ouvertes, tuple) else (ouvertes, ouvertes)
    return p

def debout(c, penche=3., ecart=.13, plie=.012, avance=(0., 0.)):
    """Bassin, dos, devant, chevilles, genoux d'une station debout ; avance : un pied devant l'autre (m)."""
    p = rad(penche); chev = [V(-ecart, c.cheville, avance[0]), V(ecart, c.cheville, avance[1])]; z = (avance[0] + avance[1]) / 2
    d = max(math.hypot(ecart - c.hanche, avance[i] - z) for i in (0, 1)); y = c.cheville + math.sqrt((c.tibia + c.femur - plie) ** 2 - d ** 2)
    return dict(bassin=V(0, y, z - .03 * math.sin(p)), dos=HAUT * math.cos(p) + AVANT * math.sin(p), dev=AVANT * math.cos(p) - HAUT * math.sin(p), chev=chev, genoux=[unit(AVANT + X * .15) for X in COTE])

def bras_de(c, b, i, epaules=(0, 0)):
    """L'épaule et le coude, le bras partant dans la direction b."""
    dos, dev = unit(b["dos"]), unit(b["dev"]); X = np.cross(dos, dev) * (-1 if i == D else 1)
    return b["bassin"] + dos * c.tronc + X * c.epaule + dos * epaules[0] + dev * epaules[1]
def vers(ep, co, po): return co - (ep + po) / 2          # le pôle du coude quand on connaît sa place

# ---------------------------------------------------------------- debout, à la poulie
def curl_corde(c, q):
    """Curl marteau à la corde, poulie basse devant : coudes fixes près du corps, pouces en haut."""
    b = debout(c, 2 - 2 * q); po, co, pa = [], [], []
    for i in (D, G):
        X = COTE[i]; ep = bras_de(c, b, i); u = unit(BAS * math.cos(rad(6)) + AVANT * math.sin(rad(6)) + X * .09); e = ep + u * c.bras; th = rad(mel(20, 128, q))
        s = BAS * math.cos(th) + AVANT * math.sin(th); lx = (mel(.085, .125, q) - abs(e[0])) / c.avantbras; w = e + (s * math.sqrt(1 - lx * lx) + X * lx) * c.avantbras
        po.append(w); co.append(vers(ep, e, w)); pa.append(-X)
    return figure(c, poignets=po, coudes=co, paumes=pa, **b)

def pousse_corde(c, q):
    """Extension des triceps à la poulie haute, corde : coudes au corps, les avant-bras descendent, les mains s'écartent en bas."""
    b = debout(c, 8); po, co, pa = [], [], []
    for i in (D, G):
        X = COTE[i]; ep = bras_de(c, b, i); u = unit(BAS * math.cos(rad(5)) + AVANT * math.sin(rad(5)) + X * .05); e = ep + u * c.bras; th = rad(mel(108, 9, q))
        s = BAS * math.cos(th) + AVANT * math.sin(th); lx = (mel(.075, .185, q) - abs(e[0])) / c.avantbras; w = e + (s * math.sqrt(1 - lx * lx) + X * lx) * c.avantbras
        po.append(w); co.append(vers(ep, e, w)); pa.append(-X * (1 - .35 * q) - AVANT * .45 * q)
    return figure(c, poignets=po, coudes=co, paumes=pa, tete=rad(4), cou=.5, **b)

def nuque_corde(c, q):
    """Extension des triceps au-dessus de la tête, dos à la poulie basse : les coudes ne bougent pas, les avant-bras montent."""
    b = debout(c, 11, .12, .02, (-.17, .17)); po, co, pa = [], [], []
    for i in (D, G):
        X = COTE[i]; ep = bras_de(c, b, i, (.035, .02)); u = unit(HAUT * math.cos(rad(24)) + AVANT * math.sin(rad(24)) - X * .10); e = ep + u * c.bras
        ar = unit(np.cross(GA, u)) ; ar = ar if ar[2] < 0 else -ar; th = rad(mel(126, 10, q)); s = u * math.cos(th) + ar * math.sin(th)
        w = e + s * c.avantbras; w[0] = X[0] * mel(.075, .105, q); po.append(w); co.append(vers(ep, e, w)); pa.append(-X)
    return figure(c, poignets=po, coudes=co, paumes=pa, epaules=((.035, .02), (.035, .02)), tete=rad(6), cou=.6, **b)

def ecarte_bas(c, q):
    """Écarté à la poulie basse : bras presque tendus, les mains partent des hanches et se rejoignent devant le haut de la poitrine."""
    b = debout(c, 6, .10, .03, (-.20, .16)); po, co, pa = [], [], []; L = (c.bras + c.avantbras)
    for i in (D, G):
        X = COTE[i]; ep = bras_de(c, b, i, (0, .02 * q)); u = arc(X * .66 + BAS * .72 - AVANT * .06, -X * .27 + HAUT * .16 + AVANT * .95, q)
        w = ep + u * L * mel(.965, .955, q); po.append(w); co.append(X * mel(.35, .9, q) - AVANT * mel(.8, .15, q) + BAS * mel(0, .45, q)); pa.append(AVANT * (1 - q) + HAUT * mel(.25, .75, q) - X * .7 * q)
    return figure(c, poignets=po, coudes=co, paumes=pa, epaules=((0, .02 * q), (0, .02 * q)), cou=.5, **b)

def rotation_basse(c, q):
    """Rotation externe, coude au corps à 90° : l'avant-bras droit passe du ventre vers l'extérieur ; l'autre main sur la hanche."""
    b = debout(c, 2); X = COTE[D]; ep = bras_de(c, b, D); e = ep + unit(BAS + X * .13 + AVANT * .02) * c.bras; ph = rad(mel(-52, 50, q))
    s = AVANT * math.cos(ph) + X * math.sin(ph) + BAS * .02; w = e + unit(s) * c.avantbras; ep2 = bras_de(c, b, G)
    w2 = b["bassin"] + V(c.hanche + .075, .10, .035); return figure(c, poignets=[w, w2], coudes=[vers(ep, e, w), GA * .9 - AVANT * .5], paumes=[np.cross(HAUT, s), -GA + BAS * .3 - AVANT * .2], doigts=(None, unit(BAS * .5 + AVANT * .75 - GA * .3)), cou=.5, **b)

def rotation_haute(c, q):
    """Rotation externe à 90° : le bras droit à l'horizontale sur le côté, l'avant-bras monte de l'avant vers le haut."""
    b = debout(c, 2); X = COTE[D]; ep = bras_de(c, b, D, (.012, 0)); e = ep + unit(X * .97 + AVANT * .22 + BAS * .03) * c.bras; ps = rad(mel(-8, 86, q))
    s = AVANT * math.cos(ps) + HAUT * math.sin(ps); w = e + s * c.avantbras; w2 = b["bassin"] + V(c.hanche + .075, .10, .035)
    return figure(c, poignets=[w, w2], coudes=[vers(ep, e, w), GA * .9 - AVANT * .5], paumes=[BAS * math.cos(ps) + AVANT * math.sin(ps), -GA + BAS * .3 - AVANT * .2], doigts=(None, unit(BAS * .5 + AVANT * .75 - GA * .3)), epaules=((.012, 0), (0, 0)), cou=.5, **b)

# ---------------------------------------------------------------- allongé, assis
def _developpe(c, q, incl, bassin, chev):
    a = rad(incl); dos, dev = HAUT * math.sin(a) - AVANT * math.cos(a), HAUT * math.cos(a) + AVANT * math.sin(a); nuque = bassin + dos * c.tronc; po, co, pa = [], [], []
    for i in (D, G):
        X = COTE[i]; ep = nuque + X * c.epaule; e0 = ep + unit(X * .80 - dev * .34 - dos * .36) * c.bras; w0 = e0 + unit(HAUT - X * .06) * c.avantbras
        w1 = ep + HAUT * (c.bras + c.avantbras) * .992 - X * .045; w = mel(w0, w1, q) + X * .035 * math.sin(math.pi * q)
        po.append(w); co.append(X * .80 - dev * .34 - dos * .36); pa.append(AVANT)
    return figure(c, bassin, dos, dev, chev, [unit(HAUT + AVANT * .6 + X * .25) for X in COTE], po, co, pa, tete=rad(4), cou=.08 if incl < 10 else .15)
def developpe_couche(c, q): return _developpe(c, q, 0, V(0, .555, 0), [V(-.25, c.cheville, .40), V(.25, c.cheville, .40)])
def developpe_incline(c, q): return _developpe(c, q, 38, V(0, .52, 0), [V(-.25, c.cheville, .44), V(.25, c.cheville, .44)])

def assis(c, penche, y=.52, chev=None, genoux=None):
    p = rad(penche); return dict(bassin=V(0, y, 0), dos=HAUT * math.cos(p) + AVANT * math.sin(p), dev=AVANT * math.cos(p) - HAUT * math.sin(p),
                                 chev=chev or [V(-.20, c.cheville, .43), V(.20, c.cheville, .43)], genoux=genoux or [unit(HAUT + AVANT * .6 + X * .2) for X in COTE])

def presse_pecs(c, q):
    """Presse à pectoraux, assis : le dos plaqué, les poignées partent de la poitrine et avancent à l'horizontale."""
    b = assis(c, -9); po, co, pa = [], [], []
    for i in (D, G):
        X = COTE[i]; ep = bras_de(c, b, i, (0, .015 * q)); w0 = ep + V(X[0] * .125, -.115, .065); w1 = ep + V(X[0] * .035, -.075, (c.bras + c.avantbras) * .982)
        po.append(mel(w0, w1, q) + X * .02 * math.sin(math.pi * q)); co.append(X * .85 + BAS * .45 - AVANT * .35); pa.append(BAS * .8 + AVANT * .55)
    return figure(c, poignets=po, coudes=co, paumes=pa, epaules=((0, .015 * q), (0, .015 * q)), cou=.6, **b)

def presse_triceps(c, q):
    """Machine à dips, assis : les coudes en arrière, les mains poussent les poignées vers le bas, le long des hanches."""
    b = assis(c, 7, .56); po, co, pa = [], [], []
    for i in (D, G):
        X = COTE[i]; e = (mel(.025, -.025, q), 0); ep = bras_de(c, b, i, e); w1 = ep + unit(BAS * .985 + X * .10 + AVANT * .02) * (c.bras + c.avantbras) * .985; w0 = w1 + V(0, .275, .035)
        po.append(mel(w0, w1, q)); co.append(-AVANT + X * .22); pa.append(-X)
    return figure(c, poignets=po, coudes=co, paumes=pa, doigts=(unit(BAS + AVANT * .15), unit(BAS + AVANT * .15)), epaules=((mel(.025, -.025, q), 0),) * 2, cou=.5, **b)

def curl_pupitre(c, q):
    """Curl au pupitre, à la machine : les bras posés sur le coussin incliné, seuls les avant-bras montent, paumes vers le haut."""
    b = assis(c, 17, .50, [V(-.24, c.cheville, .33), V(.24, c.cheville, .33)]); po, co, pa = [], [], []
    for i in (D, G):
        X = COTE[i]; ep = bras_de(c, b, i, (0, .03)); u = unit(BAS * math.cos(rad(50)) + AVANT * math.sin(rad(50)) - X * .05); e = ep + u * c.bras; p = unit(AVANT - (AVANT @ u) * u); th = rad(mel(16, 110, q))
        s = u * math.cos(th) + p * math.sin(th); w = e + s * c.avantbras; po.append(w); co.append(vers(ep, e, w)); pa.append(p * math.cos(th) - u * math.sin(th))
    return figure(c, poignets=po, coudes=co, paumes=pa, epaules=((0, .03), (0, .03)), tete=rad(8), cou=.5, **b)

# ---------------------------------------------------------------- le dos
def _suspendu(c, y_epaule, monte, mains, y_barre, penche, plie, coudes):
    p = rad(penche); dos, dev = HAUT * math.cos(p) + AVANT * math.sin(p), AVANT * math.cos(p) - HAUT * math.sin(p); z = .02 + .10 * plie
    nuque = V(0, y_epaule - monte, -z); bassin = nuque - dos * c.tronc; chev = [bassin + V(X[0] * .075, -(c.femur * .97 + c.tibia * math.cos(rad(38))), -c.tibia * math.sin(rad(38)) + .05) for X in COTE]
    po = [V(X[0] * mains, y_barre - .076, .018 - .03) for X in COTE]
    return figure(c, bassin, dos, dev, chev, [AVANT, AVANT], po, coudes, [AVANT, AVANT], pointes=[unit(BAS * .75 - AVANT * .45) * c.pied] * 2, doigts=(HAUT, HAUT), epaules=((monte, 0), (monte, 0)), tete=rad(-6), cou=.3)
def retractions(c, q):
    """Rétractions scapulaires suspendues : les bras restent tendus, seules les épaules s'abaissent, le corps monte de dix centimètres."""
    y = 2.25; m = .245; ep = y - .076 - math.sqrt(((c.bras + c.avantbras) * .997) ** 2 - (m - c.epaule) ** 2)
    return _suspendu(c, ep, mel(.075, -.030, q), m, y, mel(0, -9, q), 0, [X * .7 - AVANT * .3 for X in COTE])
def tractions(c, q):
    """Tractions prise large : de bras tendus jusqu'au menton au-dessus de la barre, coudes vers le bas."""
    y = 2.25; m = .42; ep0 = y - .076 - math.sqrt(((c.bras + c.avantbras) * .996) ** 2 - (m - c.epaule) ** 2)
    return _suspendu(c, mel(ep0, y - .165, q), mel(.055, -.015, q), m, y, mel(0, -10, q), q, [X * .9 + BAS * .8 - AVANT * .25 for X in COTE])

def rowing_t(c, q):
    """Rowing à la barre en T : buste penché et immobile, la poignée monte des tibias au nombril, les coudes passent derrière le dos."""
    p = rad(51 - 4 * q); dos, dev = HAUT * math.cos(p) + AVANT * math.sin(p), AVANT * math.cos(p) - HAUT * math.sin(p); b = V(0, .855, -.30); po, co, pa = [], [], []
    for i in (D, G):
        X = COTE[i]; ep = b + dos * c.tronc + X * c.epaule + dev * mel(.045, -.02, q); w0 = V(X[0] * .075, ep[1] - (c.bras + c.avantbras) * .955, ep[2] + .14); w1 = b + dos * .20 + dev * .175 + X * .075
        po.append(mel(w0, w1, q)); co.append(-AVANT * .6 + HAUT * .8 + X * .35); pa.append(-X)
    return figure(c, b, dos, dev, [V(-.20, c.cheville, 0), V(.20, c.cheville, 0)], [unit(AVANT + X * .2) for X in COTE], po, co, pa, epaules=((0, mel(.045, -.02, q)),) * 2, tete=rad(-6), cou=.35)

def tirage_vertical(c, q):
    """Tirage vertical, assis : la barre descend devant le visage jusqu'en haut de la poitrine, le buste s'incline un peu, coudes vers le bas."""
    b = assis(c, mel(-2, -14, q), .52); po, co, pa = [], [], []; m = .41; h = mel(.045, -.02, q); nuque = b["bassin"] + unit(b["dos"]) * c.tronc
    y0 = (b["bassin"] + (HAUT * math.cos(rad(2)) - AVANT * math.sin(rad(2))) * c.tronc)[1] + .045 + math.sqrt(((c.bras + c.avantbras) * .994) ** 2 - (m - c.epaule) ** 2 - .16 ** 2)
    for i in (D, G):
        X = COTE[i]; po.append(V(X[0] * m, mel(y0, 1.005, q), mel(.14, .075, q))); co.append(X * .75 + BAS * .85 - AVANT * mel(.1, .4, q)); pa.append(AVANT)
    return figure(c, poignets=po, coudes=co, paumes=pa, doigts=(HAUT, HAUT), epaules=((h, 0), (h, 0)), cou=.6, tete=rad(-3), **b)

def tirage_une_main(c, q):
    """Tirage horizontal à une main, assis, jambes devant : la main gauche vient aux côtes, le coude rase le corps et passe derrière le dos."""
    b = assis(c, mel(9, -3, q), .53, [V(-.15, .40, .76), V(.15, .40, .76)], [unit(HAUT + AVANT * .1 + X * .25) for X in COTE]); X = GA; av = mel(.05, -.03, q); ep = bras_de(c, b, G, (0, av))
    w0 = V(.10, ep[1] - .17, ep[2] + math.sqrt(((c.bras + c.avantbras) * .994) ** 2 - .17 ** 2 - .1 ** 2)); w1 = V(.205, .795, .115); ge = V(-c.hanche - .05, .665, .33)
    return figure(c, poignets=[ge, mel(w0, w1, q)], coudes=[-GA * .8 - AVANT * .3 + HAUT * .2, -AVANT * .8 + X * .22 + BAS * .5], paumes=[BAS, -X], doigts=(unit(AVANT + BAS * .35), None), epaules=((0, 0), (0, av)), pointes=[unit(HAUT * .93 + AVANT * .25 + X_ * .12) * c.pied for X_ in COTE], cou=.7, **b)

# ================================================================ les 24 grands classiques
def _buste(penche):
    p = rad(penche); return HAUT * math.cos(p) + AVANT * math.sin(p), AVANT * math.cos(p) - HAUT * math.sin(p)
def _poignet(c, centre, a, n): return centre - c.k * (unit(a) * .076 + unit(n) * .030)      # où est le poignet quand le poing est centré là
def _hanche_debout(c, e, plie=.004): return c.cheville + math.sqrt((c.tibia + c.femur - plie) ** 2 - (e - c.hanche) ** 2)

def squat_barre(c, q):
    """Squat, barre posée en haut du dos : hanches en arrière et en bas jusqu'aux cuisses à l'horizontale, dos droit, genoux dans l'axe des pieds."""
    dos, dev = _buste(mel(4, 37, q)); e = .19; b = V(0, mel(_hanche_debout(c, e), c.cheville + c.tibia * .96, q), -.02 - .25 * q); barre = b + dos * (c.tronc + .040) - dev * .085; po, co = [], []
    for i in (D, G): X = COTE[i]; po.append(_poignet(c, barre + X * .40, HAUT * .95 + X * .10 + AVANT * .05, dev)); co.append(BAS * .9 - AVANT * .35 + X * .25)
    return figure(c, b, dos, dev, [V(-e, c.cheville, 0), V(e, c.cheville, 0)], [unit(AVANT * .9 + X * .48) for X in COTE], po, co, [dev, dev], pointes=[unit(AVANT * .92 + X * .40) * c.pied - HAUT * c.cheville * .75 for X in COTE], doigts=[HAUT * .95 + X * .10 + AVANT * .05 for X in COTE], cou=.75)

def developpe_barre(c, q):
    """Développé couché à la barre : elle descend au milieu de la poitrine, puis remonte au-dessus des épaules ; prise large et fixe."""
    b = V(0, .555, 0); dos, dev = -AVANT, HAUT; nuque = b + dos * c.tronc; L = (c.bras + c.avantbras) * .994; m = .385; po, co = [], []
    for i in (D, G):
        X = COTE[i]; ep = nuque + X * c.epaule; w0 = V(X[0] * m, .555 + .135 - .076, nuque[2] + .165); w1 = ep + X * (m - c.epaule) + HAUT * math.sqrt(L * L - (m - c.epaule) ** 2)
        w = mel(w0, w1, q); w[2] = mel(w0[2], w1[2], q ** 1.3); po.append(w); co.append(BAS + X * .35)
    return figure(c, b, dos, dev, [V(-.25, c.cheville, .40), V(.25, c.cheville, .40)], [unit(HAUT + AVANT * .6 + X * .25) for X in COTE], po, co, [AVANT, AVANT], tete=rad(4), cou=.08)

def _doux(a, b, x): x = min(1., max(0., (x - a) / (b - a))); return x * x * (3 - 2 * x)
def tirer_du_sol(c, q, e=.13, m=.27, yb=.21, zb=(.128, .108), kz=(.150, .038, .012), kx=1.06, ep=.055, sol=0., prise="pro", pointes=.25, cou=.45):
    """Une charge tenue bras tendus, tirée du sol contre les jambes. Les tibias se redressent d'abord : la barre passe les genoux déjà reculés ; puis les hanches avancent jusqu'à elle. q = 1 : debout.
    e, m : écart des pieds, des mains ; yb : hauteur du poing au départ ; zb : la barre devant les chevilles, en bas et en haut ; kz : les genoux, au départ, quand la barre les passe, debout ; ep : les épaules devant la barre au départ."""
    L = (c.bras + c.avantbras) * .994; haut = sol + c.cheville + math.sqrt((c.tibia + c.femur - .004) ** 2 - (e - c.hanche) ** 2) + c.tronc * .9998; creux = .076 * c.k; r = .030 * c.k if prise == "pro" else 0.
    bras = lambda zw, zs: math.sqrt(max(.01, L * L - (zw - zs) ** 2 - (m - c.epaule - (.030 * c.k if prise != "pro" else 0)) ** 2)); y1 = haut - bras(zb[1] + r, -.004) - creux; g = sol + c.cheville + c.tibia
    y = mel(yb, y1, q); passe = (g - .02 - yb) / (y1 - yb); x = mel(kz[0], kz[1], _doux(0, max(.25, passe - .06), q)); z_k = mel(x, kz[2], _doux(passe + .05, 1, q)); z_b = mel(*zb, _doux(passe, 1, q)); z_s = mel(z_b + ep, -.004, _doux(max(.12, passe - .12), 1, q))
    x_k = mel(e * kx if e > .2 else e + .02, c.hanche + (e - c.hanche) * c.femur / (c.femur + c.tibia), q); y_k = sol + c.cheville + math.sqrt(c.tibia ** 2 - z_k ** 2 - (x_k - e) ** 2); fe = math.sqrt(c.femur ** 2 - (x_k - c.hanche) ** 2); y_s = y + creux + bras(z_b + r, z_s)
    K, S = np.array([z_k, y_k]), np.array([z_s, y_s]); d = np.linalg.norm(S - K); d_ = min(d, (fe + c.tronc) * .9999); u = (S - K) / d; a = (fe * fe - c.tronc ** 2 + d_ * d_) / (2 * d_); H = K + u * a + np.array([-u[1], u[0]]) * math.sqrt(max(0., fe * fe - a * a)); b = V(0, H[1], H[0])
    dos = unit(V(0, S[1] - H[1], S[0] - H[0])); dev = V(0, -dos[2], dos[1]); nu = b + dos * c.tronc; w = [V(X[0] * m, y + creux, z_b + r) if prise == "pro" else V(X[0] * (m + .030 * c.k), y + creux, z_b) for X in COTE]
    ch = [V(X[0] * e, c.cheville + sol, 0) for X in COTE]; ge = [V(X[0] * x_k, y_k, z_k) - (b + X * c.hanche + h) / 2 for X, h in zip(COTE, ch)]
    return figure(c, b, dos, dev, ch, ge, w, [X * .5 - AVANT * .5 for X in COTE], [-AVANT, -AVANT] if prise == "pro" else [-X for X in COTE], pointes=[unit(AVANT + X * pointes) * c.pied - HAUT * c.cheville * .75 for X in COTE], cou=cou)
def _souleve(c, q, y0, z0, p0, e, m, zb, genoux=.15, cou=.45):
    """Une barre tenue bras tendus qui longe les jambes ; q = 1 : debout. y0, z0, p0 : la hanche et l'inclinaison du buste en bas."""
    h = _hanche_debout(c, e); g = q ** .80; dos, dev = _buste(mel(p0, 1, q ** 1.12)); b = V(0, mel(y0, h, g), z0 * (1 - q) ** 1.05 - .01); nuque = b + dos * c.tronc; L = (c.bras + c.avantbras) * .994; po = []
    for X in COTE:
        ep = nuque + X * c.epaule + dev * .02 * (1 - q); dz = zb(q) - .030 - ep[2]; po.append(V(X[0] * m, ep[1] - math.sqrt(max(L * L - dz * dz - (m - c.epaule) ** 2, .01)), ep[2] + dz))
    return figure(c, b, dos, dev, [V(-e, c.cheville, 0), V(e, c.cheville, 0)], [unit(AVANT + X * genoux) for X in COTE], po, [X * .7 - AVANT * .3 for X in COTE], [-AVANT, -AVANT], epaules=((0, .02 * (1 - q)),) * 2, cou=cou)
def souleve_terre(c, q):
    """Soulevé de terre : la barre part du sol, contre les tibias, monte le long des jambes ; hanches et genoux se déplient ensemble."""
    return tirer_du_sol(c, q)
def souleve_roumain(c, q):
    """Soulevé de terre roumain : debout, les hanches reculent, genoux à peine pliés, dos droit, la barre descend jusqu'à mi-tibia. (q = 1 : en bas)"""
    r = 1 - q; h = _hanche_debout(c, .12); dos, dev = _buste(mel(2, 70, q)); b = V(0, h - .085 * q, -.29 * q - .01); nuque = b + dos * c.tronc; L = (c.bras + c.avantbras) * .994; po = []
    for X in COTE: ep = nuque + X * c.epaule; dz = mel(.115, .105, q) - .030 - ep[2]; po.append(V(X[0] * .27, ep[1] - math.sqrt(L * L - dz * dz - (.27 - c.epaule) ** 2), ep[2] + dz))
    return figure(c, b, dos, dev, [V(-.12, c.cheville, 0), V(.12, c.cheville, 0)], [unit(AVANT + X * .15) for X in COTE], po, [X * .7 - AVANT * .3 for X in COTE], [-AVANT, -AVANT], cou=.35)

def developpe_militaire(c, q):
    """Développé militaire debout : la barre part du haut de la poitrine et monte au-dessus de la tête, coudes sous la barre."""
    b = debout(c, -3 + 3 * q, .14, .006); po, co = [], []; m = .275; h = .035 * q
    for i in (D, G):
        X = COTE[i]; ep = bras_de(c, b, i, (h, 0)); w0 = V(X[0] * m, ep[1] - .035, ep[2] + .125); w1 = V(X[0] * m, ep[1] + math.sqrt(((c.bras + c.avantbras) * .993) ** 2 - (m - c.epaule) ** 2 - .02 ** 2), ep[2] - .01)
        w = mel(w0, w1, q); w[2] += .045 * math.sin(math.pi * q) ** 2 * (1 - q * .5); po.append(w); co.append(BAS * .8 + AVANT * .55 + X * .35)
    return figure(c, poignets=po, coudes=co, paumes=[AVANT, AVANT], doigts=(HAUT * .97 - AVANT * .15, HAUT * .97 - AVANT * .15), epaules=((h, 0), (h, 0)), tete=rad(-5 + 6 * q), cou=.6, **b)

def traction(c, q):
    """Traction, prise en pronation un peu plus large que les épaules : de bras tendus jusqu'au menton au-dessus de la barre."""
    y = 2.25; m = .30; ep0 = y - .076 - math.sqrt(((c.bras + c.avantbras) * .996) ** 2 - (m - c.epaule) ** 2)
    return _suspendu(c, mel(ep0, y - .165, q), mel(.050, -.015, q), m, y, mel(0, -9, q), q, [X * .75 + BAS * .9 - AVANT * .05 for X in COTE])

def rowing_barre(c, q):
    """Rowing barre, buste penché et immobile : la barre monte des genoux au nombril, les coudes passent derrière le dos."""
    dos, dev = _buste(52 - 3 * q); b = V(0, .845, -.30); po, co = [], []; m = .29
    for i in (D, G):
        X = COTE[i]; ep = b + dos * c.tronc + X * c.epaule + dev * mel(.04, -.02, q); w0 = V(X[0] * m, ep[1] - math.sqrt(((c.bras + c.avantbras) * .985) ** 2 - .04 ** 2 - (m - c.epaule) ** 2), ep[2] + .04); w1 = b + dos * .17 + dev * .165 + X * m
        po.append(mel(w0, w1, q)); co.append(-AVANT * .5 + HAUT * .8 + X * .45)
    return figure(c, b, dos, dev, [V(-.17, c.cheville, 0), V(.17, c.cheville, 0)], [unit(AVANT + X * .2) for X in COTE], po, co, [-AVANT, -AVANT], epaules=((0, mel(.04, -.02, q)),) * 2, tete=rad(-6), cou=.35)

def dips(c, q):
    """Dips aux barres parallèles : bras tendus, puis le corps descend entre les barres, buste un peu penché, coudes vers l'arrière. (q = 1 : en bas)"""
    y = 1.12; m = .275; yw = y + .078; L = (c.bras + c.avantbras) * .992; dos, dev = _buste(mel(6, 24, q)); nuque = V(0, mel(yw + math.sqrt(L * L - (m - c.epaule) ** 2 - .02 ** 2) - .012, yw + .275, q), mel(.02, .125, q)); b = nuque - dos * c.tronc
    pli = rad(mel(62, 78, q)); chev = []
    for X in COTE: ge = b + X * (c.hanche * .9) + unit(BAS + AVANT * mel(.10, .16, q)) * c.femur; chev.append(ge + unit(BAS * math.cos(pli) - AVANT * math.sin(pli)) * c.tibia)
    po = [V(X[0] * m, yw, 0) for X in COTE]
    return figure(c, b, dos, dev, chev, [AVANT, AVANT], po, [-AVANT + X * .30 for X in COTE], [-X for X in COTE], pointes=[unit(-AVANT * .85 + BAS * .5) * c.pied] * 2, doigts=(BAS, BAS), epaules=((mel(-.012, .03, q), 0),) * 2, cou=.65)

def presse_cuisses(c, q):
    """Presse à cuisses inclinée : le dos et le bassin plaqués, les genoux viennent vers la poitrine puis les jambes poussent le plateau."""
    a = rad(38); dos, dev = HAUT * math.sin(a) - AVANT * math.cos(a), HAUT * math.cos(a) + AVANT * math.sin(a); b = V(0, .44, 0); u = unit(HAUT * math.sin(rad(47)) + AVANT * math.cos(rad(47))); t = unit(HAUT * math.cos(rad(47)) - AVANT * math.sin(rad(47)))
    e = .17; chev = [b + u * mel(.47, .845, q) + t * mel(.030, .0, q) + X * e for X in COTE]; po = [V(X[0] * .285, .43, .045) for X in COTE]
    return figure(c, b, dos, dev, chev, [unit(-AVANT * .75 + HAUT * .8 + X * .28) for X in COTE], po, [X * .55 - AVANT * .8 for X in COTE], [-X * .9 + BAS * .3 for X in COTE], pointes=[unit(t * .97 + X * .2) * c.pied + u * c.cheville * .75 for X in COTE], doigts=(unit(AVANT + BAS * .5),) * 2, tete=rad(10), cou=.35)

def hip_thrust(c, q):
    """Hip thrust : le haut du dos sur le banc, la barre au pli des hanches ; le bassin monte jusqu'à l'alignement genoux-hanches-épaules."""
    a = rad(mel(37, 0, q)); dos, dev = -AVANT * math.cos(a) + HAUT * math.sin(a), HAUT * math.cos(a) + AVANT * math.sin(a); appui = V(0, .415, -.36); nuque = appui + dos * .13 + dev * .115; b = nuque - dos * c.tronc; e = .16
    barre = b + dev * .150 + dos * .015; po = [_poignet(c, barre + X * .30, unit(dev * -.25 - dos * .97), -dev) for X in COTE]
    return figure(c, b, dos, dev, [V(-e, c.cheville, .455), V(e, c.cheville, .455)], [unit(HAUT + AVANT * .5 + X * .15) for X in COTE], po, [X * .85 - dev * .35 for X in COTE], [-dev, -dev], doigts=[unit(dev * -.25 - dos * .97)] * 2, tete=rad(mel(18, 38, q)))

def rowing_assis(c, q):
    """Rowing assis à la poulie basse : la poignée serrée vient au nombril, les coudes rasent le corps, les omoplates se serrent."""
    b = assis(c, mel(10, -4, q), .53, [V(-.15, .40, .76), V(.15, .40, .76)], [unit(HAUT + AVANT * .1 + X * .25) for X in COTE]); av = mel(.05, -.03, q); po, co = [], []
    for i in (D, G):
        X = COTE[i]; ep = bras_de(c, b, i, (0, av)); po.append(mel(V(X[0] * .055, ep[1] - .17, ep[2] + math.sqrt(((c.bras + c.avantbras) * .994) ** 2 - .17 ** 2 - (c.epaule - .055) ** 2)), V(X[0] * .060, .80, .175), q)); co.append(-AVANT * .8 + X * .30 + BAS * .5)
    return figure(c, poignets=po, coudes=co, paumes=[-X for X in COTE], epaules=((0, av), (0, av)), pointes=[unit(HAUT * .93 + AVANT * .25 + X_ * .12) * c.pied for X_ in COTE], cou=.7, **b)

def developpe_epaules(c, q):
    """Développé épaules assis, haltères : des oreilles jusqu'au-dessus de la tête, avant-bras à la verticale."""
    b = assis(c, -8, .50, [V(-.23, c.cheville, .42), V(.23, c.cheville, .42)]); po, co = [], []; h = .035 * q
    for i in (D, G):
        X = COTE[i]; ep = bras_de(c, b, i, (h, 0)); e0 = ep + unit(X * .86 + BAS * .30 + AVANT * .36) * c.bras; w0 = e0 + unit(HAUT - X * .05 + AVANT * .02) * c.avantbras; w1 = ep + V(X[0] * .030, (c.bras + c.avantbras) * .990, .045)
        po.append(mel(w0, w1, q) + X * .045 * math.sin(math.pi * q)); co.append(X * .86 + BAS * .30 + AVANT * .36)
    return figure(c, poignets=po, coudes=co, paumes=[AVANT, AVANT], epaules=((h, 0), (h, 0)), cou=.6, **b)

def elevation_laterale(c, q):
    """Élévation latérale : les bras presque tendus montent sur les côtés, un peu en avant, jusqu'à la hauteur des épaules."""
    b = debout(c, 5, .13); po, co, pa = [], [], []
    for i in (D, G):
        X = COTE[i]; ep = bras_de(c, b, i); th = rad(mel(9, 86, q)); u = unit(BAS * math.cos(th) + (X * .955 + AVANT * .30) * math.sin(th) + AVANT * .10 * (1 - q)); w = ep + u * (c.bras + c.avantbras) * .975
        po.append(w); co.append(-AVANT * .9 + X * .25 * (1 - q) - HAUT * .25 * q); pa.append(-X * math.cos(th) + BAS * math.sin(th))
    return figure(c, poignets=po, coudes=co, paumes=pa, cou=.5, **b)

def curl_barre(c, q):
    """Curl à la barre, debout : coudes fixes près du corps, paumes vers l'avant puis vers les épaules."""
    b = debout(c, 2 - 3 * q); po, co, pa = [], [], []
    for i in (D, G):
        X = COTE[i]; ep = bras_de(c, b, i); u = unit(BAS * math.cos(rad(3 + 8 * q)) + AVANT * math.sin(rad(3 + 8 * q)) + X * .11); e = ep + u * c.bras; th = rad(mel(16, 132, q))
        s = BAS * math.cos(th) + AVANT * math.sin(th); lx = (.235 - abs(e[0])) / c.avantbras; w = e + (s * math.sqrt(1 - lx * lx) + X * lx) * c.avantbras
        po.append(w); co.append(vers(ep, e, w)); pa.append(AVANT * math.cos(th) + HAUT * math.sin(th))
    return figure(c, poignets=po, coudes=co, paumes=pa, cou=.5, **b)

def curl_marteau(c, q):
    """Curl marteau aux haltères : coudes fixes, les pouces restent vers le haut."""
    b = debout(c, 2 - 2 * q); po, co, pa = [], [], []
    for i in (D, G):
        X = COTE[i]; ep = bras_de(c, b, i); u = unit(BAS * math.cos(rad(2 + 8 * q)) + AVANT * math.sin(rad(2 + 8 * q)) + X * .13); e = ep + u * c.bras; th = rad(mel(10, 130, q))
        s = BAS * math.cos(th) + AVANT * math.sin(th); w = e + unit(s + X * mel(.10, .02, q)) * c.avantbras; po.append(w); co.append(vers(ep, e, w)); pa.append(-X)
    return figure(c, poignets=po, coudes=co, paumes=pa, cou=.5, **b)

def kickback(c, q):
    """Kickback à la poulie basse : buste penché, le bras gauche fixe le long du corps, l'avant-bras se tend vers l'arrière ; l'autre main sur la cuisse."""
    dos, dev = _buste(52); b = V(0, .835, -.26); X = GA; ep = b + dos * c.tronc + X * c.epaule; e = ep + unit(-dos * .97 + HAUT * .20 + X * .10) * c.bras; th = rad(mel(-6, 82, q)); s = BAS * math.cos(th) - AVANT * math.sin(th); w = e + unit(s + X * .03) * c.avantbras
    ha = b - X * c.hanche; ge = deux_os(ha, V(-.16, c.cheville, 0), c.femur, c.tibia, unit(AVANT - X * .2)); w2 = ha + (ge - ha) * .80 + unit(AVANT * .55 + HAUT * .85) * .085
    return figure(c, b, dos, dev, [V(-.16, c.cheville, 0), V(.16, c.cheville, 0)], [unit(AVANT + X_ * .2) for X_ in COTE], [w2, w], [-X * .9 + HAUT * .2, vers(ep, e, w)], [BAS * .8 - AVANT * .5, -X], doigts=(unit(BAS * .6 + AVANT * .7), None), tete=rad(-6), cou=.35)

def _fente(c, q, av, ar, hauts, bas, penche, poignets, pointe_ar, **o):
    """av, ar : chevilles avant (gauche) et arrière (droite) ; hauts, bas : la hanche (y, z) en haut et en bas."""
    dos, dev = _buste(mel(*penche, q)); b = V(0, mel(hauts[0], bas[0], q), mel(hauts[1], bas[1], q)); po, co, pa, do = poignets(b, dos, dev)
    return figure(c, b, dos, dev, [ar(q), av], [unit(AVANT * .8 + BAS * .5), unit(AVANT + GA * .10)], po, co, pa, pointes=[pointe_ar, unit(AVANT * .97 + GA * .12) * c.pied - HAUT * c.cheville * .75], doigts=do, cou=.6, **o)
def fente_halteres(c, q):
    """Fente statique, haltères au bout des bras : le genou arrière descend près du sol, la cuisse avant à l'horizontale. (q = 1 : en bas)"""
    def bras(b, dos, dev):
        n = b + dos * c.tronc; return [n + X * (c.epaule + .085) + BAS * math.sqrt(((c.bras + c.avantbras) * .985) ** 2 - .085 ** 2) + AVANT * .01 for X in COTE], [-AVANT * .9 + X * .3 for X in COTE], [-X for X in COTE], (None, None)
    return _fente(c, q, V(.105, c.cheville, .36), lambda q: V(-.105, mel(.155, .185, q), mel(-.50, -.515, q)), (.785, -.05), (.485, -.065), (3, 6), bras, V(-.01, -.125, .085))
def fente_bulgare(c, q):
    """Fente bulgare : le pied arrière sur le banc, le corps descend droit, mains sur les hanches. (q = 1 : en bas)"""
    def bras(b, dos, dev): return [b + X * (c.hanche + .070) + dos * .085 + dev * .035 for X in COTE], [X * .9 - AVANT * .5 for X in COTE], [-X + BAS * .3 - AVANT * .2 for X in COTE], [unit(BAS * .5 + AVANT * .75 - X * .3) for X in COTE]
    return _fente(c, q, V(.105, c.cheville, .27), lambda q: V(-.105, .495, -.53), (.815, .02), (.500, -.105), (6, 17), bras, V(-.01, -.055, -.155))

def _assis_machine(c, th, penche=-14, y=.64, mains=.27, avance=.03):
    """Assis sur une machine à jambes, cuisses à l'horizontale ; th : l'angle des tibias (0 : vers le sol, 90 : devant)."""
    dos, dev = _buste(penche); b = V(0, y, 0); chev, pts = [], []
    for X in COTE:
        ge = b + X * c.hanche + unit(AVANT + HAUT * .03 + X * .05) * c.femur; s = BAS * math.cos(rad(th)) + AVANT * math.sin(rad(th)); chev.append(ge + s * c.tibia); v = HAUT * math.sin(rad(th)) + AVANT * math.cos(rad(th)); pts.append(unit(v * .93 + s * .32 + X * .12) * c.pied)
    po = [V(X[0] * mains, y - .015, avance) for X in COTE]
    return figure(c, b, dos, dev, chev, [HAUT * (1 if th < 175 else -1) + AVANT * .4] * 2 if th > 12 else [AVANT + HAUT * .5] * 2, po, [X * .5 - AVANT * .85 for X in COTE], [-X for X in COTE], pointes=pts, doigts=(unit(BAS + AVANT * .25),) * 2, cou=.55)
def extension_jambes(c, q):
    """Extension des jambes : assis, le dos plaqué, les tibias montent jusqu'à l'horizontale."""
    return _assis_machine(c, mel(-8, 86, q))
def curl_jambes_assis(c, q):
    """Curl des ischio-jambiers assis : jambes tendues devant, les talons descendent et passent sous le siège."""
    return _assis_machine(c, mel(84, -18, q), penche=-16)

def mollets_debout(c, q):
    """Élévation des mollets, l'avant du pied sur une marche : les talons descendent sous la marche, puis montent le plus haut possible."""
    f = rad(mel(4, 52, q)); m = .16; chev = [V(X[0] * .105, m + .020 + c.pied * math.sin(f), .11 - c.pied * math.cos(f)) for X in COTE]; y = chev[0][1] + c.tibia + c.femur - .0015; b = V(0, y, chev[0][2] + .045); dos, dev = _buste(2)
    po = [V(X[0] * (c.hanche + .070), y + .10, b[2] + .035) for X in COTE]
    return figure(c, b, dos, dev, chev, [AVANT, AVANT], po, [X * .9 - AVANT * .5 for X in COTE], [-X + BAS * .3 - AVANT * .2 for X in COTE], pointes=[V(0, m + .020, .11) + X * .115 - ch for X, ch in zip(COTE, chev)], doigts=[unit(BAS * .5 + AVANT * .75 - X * .3) for X in COTE], cou=.5)

def _au_sol(c, y_epaule, y_cheville=.125, creux=0.):
    """Le corps droit, face au sol, la tête vers l'avant (+z), les orteils posés : bassin, dos, devant, chevilles."""
    l = c.tronc + c.femur + c.tibia - .0008; s = (y_epaule - y_cheville) / l; dos = AVANT * math.sqrt(1 - s * s) + HAUT * s; dev = unit(np.cross(GA, dos)); dev = dev if dev[1] < 0 else -dev; ch = V(0, y_cheville, 0); b = ch + dos * (c.femur + c.tibia - .0008) - dev * creux
    return b, dos, dev, [ch + X * .085 for X in COTE]
def pompe(c, q):
    """Pompe : le corps reste droit de la tête aux talons, la poitrine descend tout près du sol, coudes à 45°. (q = 1 : en bas)"""
    b, dos, dev, chev = _au_sol(c, mel(.575, .215, q)); po = [V(X[0] * .265, .040, 1.325) for X in COTE]
    return figure(c, b, dos, dev, chev, [BAS, BAS], po, [X * .62 - AVANT * .75 + HAUT * .35 for X in COTE], [BAS, BAS], pointes=[V(0, -.105, .055)] * 2, doigts=(unit(AVANT + GA * .08), unit(AVANT - GA * .08)), tete=rad(-30), ouvertes=True)
def planche(c, q):
    """Planche sur les avant-bras : le corps droit et gainé, il ne fait que respirer."""
    b, dos, dev, chev = _au_sol(c, .325, creux=mel(.004, .018, q)); nuque = b + dos * c.tronc; po = [V(X[0] * .150, .045, nuque[2] + .245) for X in COTE]
    return figure(c, b, dos, dev, chev, [BAS, BAS], po, [BAS - AVANT * .2 + X * .1 for X in COTE], [-X for X in COTE], pointes=[V(0, -.105, .055)] * 2, tete=rad(-26))

def crunch(c, q):
    """Crunch : allongé, genoux pliés ; les épaules se décollent, le bas du dos reste au sol, les mains près des tempes, coudes ouverts."""
    import copy; c2 = copy.copy(c); c2.tronc = c.tronc * mel(1, .955, q); a = rad(mel(3, 33, q)); dos, dev = -AVANT * math.cos(a) + HAUT * math.sin(a), HAUT * math.cos(a) + AVANT * math.sin(a); b = V(0, .105, 0); nuque = b + dos * c2.tronc; t = rad(mel(14, 34, q)); po = []
    hh = dos * math.cos(t) + dev * math.sin(t); ff = dev * math.cos(t) - dos * math.sin(t); base = nuque + dos * c.cou * .45 + hh * c.cou * .55
    for X in COTE: po.append(base + X * .118 + ff * .010 + hh * .005 - hh * .055)
    return figure(c2, b, dos, dev, [V(-.13, c.cheville, .42), V(.13, c.cheville, .42)], [unit(HAUT + AVANT * .4 + X * .1) for X in COTE], po, [X * .95 + dev * .25 + dos * .30 for X in COTE], [-X * .8 - ff * .3 for X in COTE], doigts=[unit(hh * .85 - ff * .30 - X * .25) for X in COTE], tete=t)

F, H, DO, DOU = 1, 1, 1, 0      # (repères de lecture)
# vue « face » ou « dos » du bonhomme de départ ; muscles : ceux qui travaillent (1) et ceux qui aident (0) ; tour, plongée : la caméra ; cadre : ce que
# l'image du bonhomme montre, en mètres (x gauche, x droite, y bas, y haut, dans la vue) ; taille : ses pixels.
EXOS = {
    "curl-corde":        dict(id="e295", geste=curl_corde, vue="face", muscles={"biceps": 1, "forearm": 0}, tour=48, plongee=3, buste=True),
    "pousse-corde":      dict(id="e69", geste=pousse_corde, vue="face", muscles={"triceps": 1, "forearm": 0}, tour=56, plongee=3, buste=True),
    "nuque-corde":       dict(id="e306", geste=nuque_corde, vue="face", muscles={"triceps": 1}, tour=-60, plongee=4, buste=True),
    "ecarte-poulie":     dict(id="sw-ecarte-couche-a-la-poulie-basse-haute", geste=ecarte_bas, vue="face", muscles={"chest": 1, "deltoids": 0}, tour=-42, plongee=4, buste=True),
    "rotation-basse":    dict(id="sw-rotation-externe-de-l-epaule-a-la-poulie", geste=rotation_basse, vue="dos", muscles={"omoplate": 1, "deltoids": 0}, tour=148, plongee=4, buste=True, cache=True),
    "rotation-haute":    dict(id="e1268", geste=rotation_haute, vue="face", muscles={"deltoids": 1, "forearm": 0}, tour=48, plongee=4, buste=True),
    "developpe-couche":  dict(id="e4", geste=developpe_couche, vue="face", muscles={"chest": 1, "deltoids": 0, "triceps": 0}, tour=-62, plongee=16),
    "developpe-incline": dict(id="e5", geste=developpe_incline, vue="face", muscles={"chest": 1, "deltoids": 0, "triceps": 0}, tour=-52, plongee=8),
    "presse-pecs":       dict(id="e10", geste=presse_pecs, vue="face", muscles={"chest": 1, "deltoids": 0, "triceps": 0}, tour=-48, plongee=6),
    "presse-triceps":    dict(id="sw-presse-a-triceps-a-la-machine", geste=presse_triceps, vue="face", muscles={"triceps": 1, "chest": 0, "deltoids": 0}, tour=-60, plongee=4),
    "curl-pupitre":      dict(id="e417", geste=curl_pupitre, vue="face", muscles={"biceps": 1, "forearm": 0}, tour=-74, plongee=4),
    "retractions":       dict(id="sw-retractions-scapulaires-suspendues", geste=retractions, vue="dos", muscles={"upper-back": 1, "trapezius": 1, "forearm": 0}, tour=162, plongee=-3, buste=True),
    "tractions":         dict(id="sw-tractions-prise-large", geste=tractions, vue="dos", muscles={"upper-back": 1, "trapezius": 0, "forearm": 0}, tour=165, plongee=-3, buste=True),
    "rowing-t":          dict(id="sw-rameur-a-la-barre-en-t-penche", geste=rowing_t, vue="dos", muscles={"upper-back": 1, "trapezius": 0, "deltoids": 0, "forearm": 0}, tour=-110, plongee=9, profil=True),
    "tirage-vertical":   dict(id="sw-tirage-vertical-a-la-poulie", geste=tirage_vertical, vue="dos", muscles={"upper-back": 1, "trapezius": 0, "forearm": 0}, tour=152, plongee=3),
    "tirage-une-main":   dict(id="sw-rowing-assis-a-un-bras-avec-poulie-basse", geste=tirage_une_main, vue="dos", muscles={"upper-back": 1, "trapezius": 0, "deltoids": 0}, tour=-124, plongee=6, profil=True),
    # les 24 grands classiques
    "squat":             dict(id="e265", geste=squat_barre, vue="face", muscles={"quadriceps": 1, "adductors": 0}, tour=38, plongee=5),
    "developpe-barre":   dict(id="e1", geste=developpe_barre, vue="face", muscles={"chest": 1, "deltoids": 0, "triceps": 0}, tour=-62, plongee=20),
    "souleve-terre":     dict(id="e29", geste=souleve_terre, vue="dos", muscles={"hamstring": 1, "gluteal": 0, "lower-back": 0, "trapezius": 0, "forearm": 0}, tour=-118, plongee=7, profil=True, vignette=11),
    "militaire":         dict(id="e39", geste=developpe_militaire, vue="face", muscles={"deltoids": 1, "triceps": 0, "chest": 0}, tour=-34, plongee=2, buste=True),
    "traction":          dict(id="e20", geste=traction, vue="dos", muscles={"upper-back": 1, "trapezius": 0, "forearm": 0, "deltoids": 0}, tour=150, plongee=-3, buste=True),
    "rowing-barre":      dict(id="e24", geste=rowing_barre, vue="dos", muscles={"upper-back": 1, "trapezius": 0, "deltoids": 0, "forearm": 0}, tour=-116, plongee=8, profil=True),
    "dips":              dict(id="sw-dips", geste=dips, vue="face", muscles={"triceps": 1, "chest": 0, "deltoids": 0}, tour=-52, plongee=2),
    "presse-cuisses":    dict(id="e82", geste=presse_cuisses, vue="face", muscles={"quadriceps": 1, "adductors": 0}, tour=-66, plongee=8),
    "hip-thrust":        dict(id="e99", geste=hip_thrust, vue="dos", muscles={"gluteal": 1, "hamstring": 0}, tour=-97, plongee=1, profil=True),
    "rowing-assis":      dict(id="e27", geste=rowing_assis, vue="dos", muscles={"upper-back": 1, "trapezius": 0, "deltoids": 0}, tour=-124, plongee=7, profil=True),
    "developpe-epaules": dict(id="e40", geste=developpe_epaules, vue="face", muscles={"deltoids": 1, "triceps": 0}, tour=-40, plongee=5),
    "elevation-laterale": dict(id="e42", geste=elevation_laterale, vue="face", muscles={"deltoids": 1}, tour=24, plongee=3, buste=True),
    "curl-barre":        dict(id="sw-curl-a-la-barre", geste=curl_barre, vue="face", muscles={"biceps": 1, "forearm": 0}, tour=42, plongee=3, buste=True),
    "curl-marteau":      dict(id="e58", geste=curl_marteau, vue="face", muscles={"biceps": 1, "forearm": 0}, tour=44, plongee=3, buste=True),
    "kickback":          dict(id="e177", geste=kickback, vue="dos", muscles={"triceps": 1}, tour=-112, plongee=5, profil=True),
    "souleve-roumain":   dict(id="e30", geste=souleve_roumain, vue="dos", muscles={"hamstring": 1, "gluteal": 0, "lower-back": 0, "forearm": 0}, tour=-118, plongee=7, profil=True),
    "fente-halteres":    dict(id="sw-fente-avec-halteres", geste=fente_halteres, vue="face", muscles={"quadriceps": 1}, tour=-58, plongee=5),
    "fente-bulgare":     dict(id="sw-fente-bulgare", geste=fente_bulgare, vue="face", muscles={"quadriceps": 1}, tour=-58, plongee=5),
    "extension-jambes":  dict(id="e87", geste=extension_jambes, vue="face", muscles={"quadriceps": 1}, tour=-58, plongee=6),
    "curl-jambes":       dict(id="e94", geste=curl_jambes_assis, vue="dos", muscles={"hamstring": 1, "calves": 0}, tour=-104, plongee=4, profil=True),
    "mollets":           dict(id="e393", geste=mollets_debout, vue="dos", muscles={"calves": 1}, tour=146, plongee=4),
    "pompe":             dict(id="e13", geste=pompe, vue="face", mains="ouvertes", muscles={"chest": 1, "deltoids": 0, "triceps": 0}, tour=-58, plongee=12),
    "planche":           dict(id="e115", geste=planche, vue="face", muscles={"abs": 1, "obliques": 1, "quadriceps": 0}, tour=-64, plongee=8),
    "crunch":            dict(id="sw-crunchs-abdominaux", geste=crunch, vue="face", muscles={"abs": 1}, tour=-60, plongee=16),
}

EXOS["essai-a"] = dict(EXOS["rowing-assis"], comme="rowing-assis")      # la vidéo du rowing assis porte ce nom : elle vient de l'essai qui a trouvé son angle

class Vue:
    """La caméra d'un exercice : tourne autour du personnage, un peu en plongée ; perspective douce. `voir` rend des pixels de l'image du bonhomme."""
    def cadrer(s, e, c):
        """Ce que l'image montre, en mètres : tout le geste, avec la place de la chair autour des os ; « buste » : coupé en haut des cuisses."""
        X, Y, bas, CX, CY = [], [], [], [], []
        for q in np.linspace(0, 1, 9):
            p = e["geste"](c, q); a = s.camera(p.J); g = s.d / (s.d - a[:, 2]); x, y = a[:, 0] * g, s.cy + a[:, 1] * g; bas.append(min(y[8], y[11]))
            k = [i for i in range(20) if not (e.get("buste") and i in (9, 10, 12, 13, 18, 19))]; X += list(x[k]); Y += list(y[k] + np.array([.24 if i == 0 else .03 for i in k]))
            if getattr(p, "tete", None) is not None:      # le haut du crâne : penché ou couché, il dépasse de côté
                h = (p.J[16] + p.J[17]) / 2 - p.tete + p.regard * .005; h = h / max(np.linalg.norm(h), 1e-6); a = s.camera(p.tete + h * .235); g = s.d / (s.d - a[:, 2]); X += list(a[:, 0] * g); Y += list(s.cy + a[:, 1] * g)
            for m in p.M: a = s.camera(m); g = s.d / (s.d - a[:, 2]); X += list(a[:, 0] * g); Y += list(s.cy + a[:, 1] * g + .04); bas.append(min(s.cy + a[:, 1] * g) + .02)
            a = s.camera(s.chair(p, e.get("buste"))); g = s.d / (s.d - a[:, 2]); CX += list(a[:, 0] * g); CY += list(s.cy + a[:, 1] * g)
        return min(min(X) - .15, min(CX) - .05), max(max(X) + .15, max(CX) + .05), (min(bas) - .11 if e.get("buste") else min(min(Y) - .14, min(CY) - .05)), max(max(Y) + .045, max(CY) + .05)
    @staticmethod
    def chair(p, buste=False):
        """Là où la chair dépasse le plus des os : fesses, dos, poitrine, ventre, cheveux, talons, semelles et bout des pieds."""
        b, n = (p.J[8] + p.J[11]) / 2, p.J[1]; k = [n - p.dos * .06 - p.dev * .14, n - p.dos * .15 + p.dev * .17, b + p.dos * .28 - p.dev * .125]
        if getattr(p, "tete", None) is not None: k.append((p.J[16] + p.J[17]) / 2 - p.regard * .13)      # l'arrière du crâne
        if not buste:
            k += [b - p.dev * .175 - p.dos * .02, b - p.dev * .16 + p.dos * .12, b + p.dev * .13]
            for i, t in ((10, 19), (13, 18)): u = p.J[t] - p.J[i]; u = u / max(np.linalg.norm(u), 1e-6); j = p.J[i] - p.J[i - 1]; k += [p.J[t] + u * .055, p.J[i] - u * .075, p.J[i] + j / max(np.linalg.norm(j), 1e-6) * .10]
        return np.array(k)
    def __init__(s, e, c, px=236000):
        s.t, s.p, s.d, s.cy = rad(e["tour"]), rad(e["plongee"]), 4.6, 1.; s.cache, s.c = e.get("cache", True if e.get("vue") == "dos" else "entieres"), c
        for _ in range(3): x0, x1, y0, y1 = s.cadrer(e, c); s.cy = (y0 + y1) / 2
        s.cadre = (x0, x1, y0, y1); l, h = x1 - x0, y1 - y0; k = math.sqrt(px / (l * h)); s.L, s.H = max(16, round(l * k / 16) * 16), max(16, round(h * k / 16) * 16)
        s.e = min(s.L / l, s.H / h); s.ox = s.L / 2 - s.e * (x0 + x1) / 2; s.oy = s.H / 2 + s.e * (y0 + y1) / 2; s.cy = (y0 + y1) / 2
    def camera(s, P):
        P = np.atleast_2d(np.asarray(P, float)); c, n = math.cos(s.t), math.sin(s.t)
        x, z = P[:, 0] * c + P[:, 2] * n, -P[:, 0] * n + P[:, 2] * c; y = P[:, 1] - s.cy; cp, sp = math.cos(s.p), math.sin(s.p)
        return np.stack([x, y * cp - z * sp, y * sp + z * cp], 1)               # à droite, en haut, vers l'œil
    def voir(s, P, conf=1.):
        q = s.camera(P); g = s.d / (s.d - q[:, 2])
        return np.stack([s.ox + s.e * q[:, 0] * g, s.oy - s.e * (s.cy + q[:, 1] * g), np.full(len(q), conf)], 1)
    def profondeur(s, P): return s.camera(P)[:, 2]
    def corps(s, p):
        """Les 20 points tels qu'un détecteur les verrait : pas de nez ni d'yeux de dos, pas l'œil caché de profil."""
        q = s.voir(p.J); f = s.camera(np.stack([p.tete, p.tete + p.regard])); face = f[1, 2] - f[0, 2]
        if face < -.10: q[0, 2] = 0
        for oe, oo in ((14, 16), (15, 17)):
            u = s.camera(np.stack([p.tete, p.J[oe]])); v = s.camera(np.stack([p.tete, p.J[oo]]))
            if face < .02 or u[1, 2] - u[0, 2] < -.012: q[oe, 2] = 0
            if v[1, 2] - v[0, 2] < -.048 * abs(face) ** .5 and face > .1: q[oo, 2] = 0
        if s.cache: k = s.caches(p, p.J[[3, 4, 6, 7]]); q[[3, 4, 6, 7], 2] *= ~(k & np.repeat([s.caches(p, P).mean() > .7 for P in p.M], 2) if s.cache == "entieres" else k)
        return q
    def mains(s, p):
        M = [s.voir(m) for m in p.M]
        if s.cache:
            for m, P in zip(M, p.M): k = s.caches(p, P); m[:, 2] *= ~(np.full(len(k), k.mean() > .7) if s.cache == "entieres" else k | (k.mean() > .6))
        return M
    def caches(s, p, P):
        """Les points que son buste ou sa tête cachent à la caméra : sans eux le modèle comprend que la main est de l'autre côté, et qu'il est de dos. De face, une main ne disparaît qu'entière (« cache » dans EXOS)."""
        ct, st, cp, sp = math.cos(s.t), math.sin(s.t), math.cos(s.p), math.sin(s.p); oeil = V(-st * cp, sp, ct * cp); nuque = p.J[1]; bas = (p.J[8] + p.J[11]) / 2; l = np.linalg.norm(nuque - bas)
        X = np.asarray(P)[:, None] + oeil * np.linspace(.02, .9, 60)[None, :, None]; r = X - bas; h = r @ p.dos / l
        buste = ((r @ p.lat) / (.135 + .035 * np.clip(h, 0, 1))) ** 2 + ((r @ p.dev - .01) / .105) ** 2 < 1; tete = np.linalg.norm(X - (p.tete + HAUT * .10), axis=2) < .095
        return ((buste & (h > -.12) & (h < 1.02)) | tete).any(1)
