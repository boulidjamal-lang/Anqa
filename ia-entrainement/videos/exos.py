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

class Pose:
    """J : 20 articulations ; M : les deux mains ; prise[i] : (centre du poing, axe vers le pouce, doigts, paume)."""
    def __init__(s, J, M, prise): s.J, s.M, s.prise = J, M, prise

def figure(c, bassin, dos, dev, chev, genoux, poignets, coudes, paumes, pointes=None, doigts=(None, None), epaules=((0, 0), (0, 0)), tete=0., cou=0.):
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
        pouce = np.cross(a, n) * (1 if i == D else -1)
        J[2 + 3 * i:5 + 3 * i] = ep, co, po; J[8 + 3 * i:11 + 3 * i] = ha, ge, chev[i]
        J[19 if i == D else 18] = chev[i] + (pointes[i] if pointes else unit(AVANT * .97 + COTE[i] * .25) * c.pied - HAUT * c.cheville * .75)
        M[i] = poing(po, a, n, pouce, c.k); prise[i] = (po + c.k * (a * .076 + n * .030), pouce, a, n)
    # la tête : entre la ligne du dos et la verticale
    hh = unit(dos * (1 - cou) + HAUT * cou) if cou else dos
    ff = unit(dev - (dev @ hh) * hh); hh, ff = hh * math.cos(tete) + ff * math.sin(tete), ff * math.cos(tete) - hh * math.sin(tete)
    base = nuque + dos * c.cou * .45 + hh * c.cou * .55; J[0] = base + ff * .105 * c.k
    for i, s, oe, oo in ((D, -1, 14, 16), (G, 1, 15, 17)):
        J[oe] = base + hh * c.tete + ff * .085 * c.k + lat * s * .032 * c.k; J[oo] = base + hh * c.tete * .5 - ff * .005 * c.k + lat * s * .077 * c.k
    p = Pose(J, M, prise); p.tete, p.regard, p.lat, p.dos, p.dev = base, ff, lat, dos, dev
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

F, H, DO, DOU = 1, 1, 1, 0      # (repères de lecture)
# vue « face » ou « dos » du bonhomme de départ ; muscles : ceux qui travaillent (1) et ceux qui aident (0) ; tour, plongée : la caméra ; cadre : ce que
# l'image du bonhomme montre, en mètres (x gauche, x droite, y bas, y haut, dans la vue) ; taille : ses pixels.
EXOS = {
    "curl-corde":        dict(id="e295", geste=curl_corde, vue="face", muscles={"biceps": 1, "forearm": 0}, tour=48, plongee=3, buste=True),
    "pousse-corde":      dict(id="e69", geste=pousse_corde, vue="face", muscles={"triceps": 1, "forearm": 0}, tour=56, plongee=3, buste=True),
    "nuque-corde":       dict(id="e306", geste=nuque_corde, vue="dos", muscles={"triceps": 1}, tour=-130, plongee=4, buste=True),
    "ecarte-poulie":     dict(id="sw-ecarte-couche-a-la-poulie-basse-haute", geste=ecarte_bas, vue="face", muscles={"chest": 1, "deltoids": 0}, tour=-42, plongee=4, buste=True),
    "rotation-basse":    dict(id="sw-rotation-externe-de-l-epaule-a-la-poulie", geste=rotation_basse, vue="dos", muscles={"omoplate": 1, "deltoids": 0}, tour=148, plongee=4, buste=True, cache=True),
    "rotation-haute":    dict(id="e1268", geste=rotation_haute, vue="face", muscles={"deltoids": 1, "forearm": 0}, tour=48, plongee=4, buste=True),
    "developpe-couche":  dict(id="e4", geste=developpe_couche, vue="face", materiel="halteres", muscles={"chest": 1, "deltoids": 0, "triceps": 0}, tour=-62, plongee=16),
    "developpe-incline": dict(id="e5", geste=developpe_incline, vue="face", materiel="halteres", muscles={"chest": 1, "deltoids": 0, "triceps": 0}, tour=-52, plongee=8),
    "presse-pecs":       dict(id="e10", geste=presse_pecs, vue="face", muscles={"chest": 1, "deltoids": 0, "triceps": 0}, tour=-48, plongee=6),
    "presse-triceps":    dict(id="sw-presse-a-triceps-a-la-machine", geste=presse_triceps, vue="face", muscles={"triceps": 1, "chest": 0, "deltoids": 0}, tour=-60, plongee=4),
    "curl-pupitre":      dict(id="e417", geste=curl_pupitre, vue="face", muscles={"biceps": 1, "forearm": 0}, tour=-74, plongee=4),
    "retractions":       dict(id="sw-retractions-scapulaires-suspendues", geste=retractions, vue="dos", muscles={"upper-back": 1, "trapezius": 1, "forearm": 0}, tour=162, plongee=-3, buste=True),
    "tractions":         dict(id="sw-tractions-prise-large", geste=tractions, vue="dos", muscles={"upper-back": 1, "trapezius": 0, "forearm": 0}, tour=165, plongee=-3, buste=True),
    "rowing-t":          dict(id="sw-rameur-a-la-barre-en-t-penche", geste=rowing_t, vue="dos", muscles={"upper-back": 1, "trapezius": 0, "deltoids": 0, "forearm": 0}, tour=-110, plongee=9, profil=True),
    "tirage-vertical":   dict(id="sw-tirage-vertical-a-la-poulie", geste=tirage_vertical, vue="dos", muscles={"upper-back": 1, "trapezius": 0, "forearm": 0}, tour=152, plongee=3),
    "tirage-une-main":   dict(id="sw-rowing-assis-a-un-bras-avec-poulie-basse", geste=tirage_une_main, vue="dos", muscles={"upper-back": 1, "trapezius": 0, "deltoids": 0}, tour=-124, plongee=6, profil=True),
}

class Vue:
    """La caméra d'un exercice : tourne autour du personnage, un peu en plongée ; perspective douce. `voir` rend des pixels de l'image du bonhomme."""
    def cadrer(s, e, c):
        """Ce que l'image montre, en mètres : tout le geste, avec la place de la chair autour des os ; « buste » : coupé en haut des cuisses."""
        X, Y, bas = [], [], []
        for q in np.linspace(0, 1, 9):
            p = e["geste"](c, q); a = s.camera(p.J); g = s.d / (s.d - a[:, 2]); x, y = a[:, 0] * g, s.cy + a[:, 1] * g; bas.append(min(y[8], y[11]))
            k = [i for i in range(20) if not (e.get("buste") and i in (9, 10, 12, 13, 18, 19))]; X += list(x[k]); Y += list(y[k] + np.array([.24 if i == 0 else .03 for i in k]))
            for m in p.M: a = s.camera(m); g = s.d / (s.d - a[:, 2]); X += list(a[:, 0] * g); Y += list(s.cy + a[:, 1] * g + .04); bas.append(min(s.cy + a[:, 1] * g) + .02)
        return min(X) - .12, max(X) + .12, (min(bas) - .11 if e.get("buste") else min(Y) - .10), max(Y) + .02
    def __init__(s, e, c, px=236000):
        s.t, s.p, s.d, s.cy = rad(e["tour"]), rad(e["plongee"]), 4.6, 1.; s.cache, s.c = e.get("cache"), c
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
        if s.cache: q[[3, 4, 6, 7], 2] *= ~s.caches(p, p.J[[3, 4, 6, 7]])
        return q
    def mains(s, p):
        M = [s.voir(m) for m in p.M]
        if s.cache:
            for m, P in zip(M, p.M): m[:, 2] *= ~s.caches(p, P)
        return M
    def caches(s, p, P):
        """Les points que son buste ou sa tête cachent à la caméra : sans eux le modèle comprend que la main est de l'autre côté (« cache » dans EXOS)."""
        ct, st, cp, sp = math.cos(s.t), math.sin(s.t), math.cos(s.p), math.sin(s.p); oeil = V(-st * cp, sp, ct * cp); nuque = p.J[1]; bas = (p.J[8] + p.J[11]) / 2; l = np.linalg.norm(nuque - bas)
        X = np.asarray(P)[:, None] + oeil * np.linspace(.02, .9, 60)[None, :, None]; r = X - bas; h = r @ p.dos / l
        buste = ((r @ p.lat) / (.135 + .035 * np.clip(h, 0, 1))) ** 2 + ((r @ p.dev - .01) / .105) ** 2 < 1; tete = np.linalg.norm(X - (p.tete + HAUT * .10), axis=2) < .095
        return ((buste & (h > -.12) & (h < 1.02)) | tete).any(1)
