# Le geste calculé : un squelette 3D aux proportions du personnage, animé par des angles d'articulation, vu par une caméra, puis dessiné comme
# Wan-Animate l'attend (mêmes couleurs, mêmes traits). Aucune vidéo de personne : le mouvement vient d'une formule.
import math, colorsys, numpy as np, cv2
D, G = 0, 1      # côté droit du personnage (à gauche de l'image quand il est de face), côté gauche
BAS, HAUT, AVANT = np.array([0, -1, 0.]), np.array([0, 1, 0.]), np.array([0, 0, 1.])
def unit(v): return v / np.linalg.norm(v)

class Corps:
    """Longueurs en mètres ; origine au sol, entre les chevilles. x vers la droite de l'image, y en haut, z vers la caméra."""
    def __init__(s, taille=1.80):
        k = taille / 1.80
        s.cheville, s.tibia, s.femur, s.tronc = .085 * k, .42 * k, .44 * k, .52 * k
        s.hanche, s.epaule, s.bras, s.avantbras = .105 * k, .195 * k, .30 * k, .265 * k
        s.pied, s.main, s.cou, s.tete, s.ecart = .17 * k, .085 * k, .20 * k, .035 * k, .12 * k
        s.k = k

def deux_os(a, c, l1, l2, pole):
    """Le milieu (genou, coude) entre a et c, plié du côté du pôle."""
    v = c - a; d = min(np.linalg.norm(v), (l1 + l2) * .9995); u = unit(v)
    x = (l1 * l1 - l2 * l2 + d * d) / (2 * d); h = math.sqrt(max(l1 * l1 - x * x, 0))
    p = pole - (pole @ u) * u
    return a + u * x + unit(p) * h

def poing(poignet, a, n, l, k):
    """21 points d'une main fermée sur une barre. a : vers les doigts, n : où regarde la paume, l : vers le pouce (l'axe de la barre)."""
    P = [poignet]
    for x, y, z in ((.022, .024, .012), (.050, .034, .030), (.072, .016, .048), (.080, -.004, .054)): P.append(poignet + k * (a * x + l * y + n * z))
    for d in (.030, .011, -.009, -.028):
        for x, z in ((.088, .004), (.098, .040), (.074, .056), (.058, .040)): P.append(poignet + k * (a * x + l * d + n * z))
    return np.array(P)

def pose(c, bassin, penche, chevilles, poleg, poignets=None, bras=None, tete=0.):
    """bassin : milieu des hanches. penche : le tronc vers l'avant (rad). bras : par côté (direction du bras, direction de l'avant-bras)."""
    s = np.array([-1, 1])
    dos = HAUT * math.cos(penche) + AVANT * math.sin(penche)
    dev = AVANT * math.cos(penche) - HAUT * math.sin(penche)
    cou = bassin + dos * c.tronc
    J = np.zeros((20, 3)); M = [None, None]
    J[1] = cou
    for i in (D, G):
        X = np.array([s[i], 0, 0.])
        ep, ha = cou + X * c.epaule, bassin + X * c.hanche
        ge = deux_os(ha, chevilles[i], c.femur, c.tibia, poleg[i])
        b, ab, paume = bras[i]
        co = ep + b * c.bras; po = co + ab * c.avantbras
        a0 = 2 + 3 * i; J[a0:a0 + 3] = ep, co, po
        h0 = 8 + 3 * i; J[h0:h0 + 3] = ha, ge, chevilles[i]
        n = unit(paume - (paume @ ab) * ab); l = np.cross(ab, n) * (1 if i == G else -1)      # vers le pouce
        M[i] = poing(po, ab, n, l, c.k)
        J[18 if i == G else 19] = chevilles[i] + unit(AVANT * math.cos(.25) + X * math.sin(.25)) * c.pied - HAUT * (c.cheville * .75)
    # la tête reste droite quand le tronc se penche (le regard devant)
    ph = penche * .35 + tete
    hh = HAUT * math.cos(ph) + AVANT * math.sin(ph); ff = AVANT * math.cos(ph) - HAUT * math.sin(ph)
    base = cou + dos * c.cou * .45 + hh * c.cou * .55
    X = np.array([1., 0, 0])
    J[0] = base + ff * .105 * c.k
    for i, (j_oeil, j_oreille) in enumerate(((14, 16), (15, 17))):
        J[j_oeil] = base + hh * c.tete + ff * .085 * c.k + X * s[i] * .032 * c.k
        J[j_oreille] = base + hh * c.tete * .5 - ff * .005 * c.k + X * s[i] * .077 * c.k
    return J, M

def doux(t): return .5 - .5 * math.cos(math.pi * min(max(t, 0), 1))
def cycle(t, montee, tenue, descente):
    """0 -> 1 -> 0 sur une répétition ; t en secondes."""
    if t < montee: return doux(t / montee)
    if t < montee + tenue: return 1.
    return 1 - doux((t - montee - tenue) / descente)

def curl(c, n, ips=30, debut=.10, **o):
    """Curl haltères debout, prise en supination : coudes fixes, 12° -> 138°."""
    out = []; T = n / ips
    for f in range(n):
        q = cycle(f / ips - debut, T * .38, T * .06, T * .46)
        th = math.radians(12 + (138 - 12) * q); br = math.radians(2 + 7 * q); ab = math.radians(o.get('ecart', 9))
        bras = []
        for i in (D, G):
            X = np.array([-1. if i == D else 1., 0, 0])
            b = unit(BAS * math.cos(br) * math.cos(ab) + AVANT * math.sin(br) + X * math.sin(ab))
            port = math.radians(o.get('port', 7)) * (1 - .6 * q)
            av = unit(b * math.cos(th) + AVANT * math.sin(th) + X * math.sin(port))
            paume = unit(AVANT * math.cos(th) - b * math.sin(th))
            bras.append((b, av, paume))
        y = c.cheville + math.sqrt((c.tibia + c.femur - .003) ** 2 - (c.ecart - c.hanche) ** 2)
        respire = .003 * math.sin(2 * math.pi * f / n)
        out.append(pose(c, np.array([0, y, 0.]), .01 + respire, chevilles(c), [unit(AVANT + X * .2) for X in (np.array([-1., 0, 0]), np.array([1., 0, 0]))], bras=bras))
    return out

def chevilles(c, large=None):
    e = large or c.ecart
    return [np.array([-e, c.cheville, 0.]), np.array([e, c.cheville, 0.])]

def squat(c, n, ips=30, debut=.10, barre=False, **o):
    """Squat : hanches en arrière et en bas, genoux dans l'axe des pieds, dos droit, cuisses à l'horizontale."""
    out = []; T = n / ips; large = o.get('large', .20) * c.k
    ha = c.cheville + math.sqrt((c.tibia + c.femur - .004) ** 2 - (large - c.hanche) ** 2)
    for f in range(n):
        q = cycle(f / ips - debut, T * .44, T * .05, T * .40)
        y = ha + (c.cheville + c.tibia * .93 - ha) * q                 # en bas : hanche au niveau du genou
        z = -.27 * c.k * q; lean = math.radians(4 + 34 * q)
        bras = []
        for i in (D, G):
            X = np.array([-1. if i == D else 1., 0, 0])
            if barre:      # mains sur la barre, posée en haut du dos
                b = unit(BAS * .80 + X * .45 - AVANT * .25); av = unit(HAUT * .92 + X * .22 + AVANT * .12); paume = AVANT
            else:          # bras tendus devant, qui montent pendant la descente
                m = math.radians(20 + 68 * q); b = unit(BAS * math.cos(m) + AVANT * math.sin(m) + X * .10); av = unit(b + X * -.05); paume = BAS
            bras.append((b, av, paume))
        out.append(pose(c, np.array([0, y, z]), lean, chevilles(c, large), [unit(AVANT * .9 + X * .42) for X in (np.array([-1., 0, 0]), np.array([1., 0, 0]))], bras=bras))
    return out

def souleve(c, n, ips=30, debut=.10, **o):
    """Soulevé de terre roumain : hanches loin en arrière, genoux à peine pliés, dos droit, la barre descend le long des jambes jusqu'à mi-tibia."""
    out = []; T = n / ips; k = c.k; large = .13 * k; mains = o.get('mains', .30) * k
    ha = c.cheville + math.sqrt((c.tibia + c.femur - .004) ** 2 - (large - c.hanche) ** 2)
    haut = None
    for f in range(n):
        q = cycle(f / ips - debut, T * .46, T * .06, T * .38)
        lean = math.radians(3 + 65 * q); y = ha - .075 * k * q; z = -.30 * k * q
        dos = HAUT * math.cos(lean) + AVANT * math.sin(lean); cou = np.array([0, y, z]) + dos * c.tronc
        portee = math.sqrt((c.bras + c.avantbras) ** 2 * .985 - (mains - c.epaule) ** 2)
        zb = .10 * k + .02 * k * q                                        # la barre reste au-dessus du milieu du pied
        dz = zb - cou[2]; yb = cou[1] - math.sqrt(max(portee ** 2 - dz ** 2, .01))
        bras = []
        for i in (D, G):
            X = np.array([-1. if i == D else 1., 0, 0]); ep = cou + X * c.epaule; po = np.array([X[0] * mains, yb, zb])
            co = deux_os(ep, po, c.bras, c.avantbras, X * .6 - AVANT); b = unit(co - ep); av = unit(po - co)
            bras.append((b, av, -AVANT))                                 # prise en pronation : la paume vers les cuisses
        out.append(pose(c, np.array([0, y, z]), lean, chevilles(c, large), [unit(AVANT + X * .15) for X in (np.array([-1., 0, 0]), np.array([1., 0, 0]))], bras=bras))
    return out

class Camera:
    """Perspective simple. ech : pixels par mètre dans le plan du corps ; (cx, sol) : où tombe l'origine ; tour : l'angle de vue (0 = de face)."""
    def __init__(s, ech, cx, sol, distance=4.2, hauteur=1.05, tour=0.): s.e, s.cx, s.sol, s.d, s.h, s.t = ech, cx, sol, distance, hauteur, math.radians(tour)
    def voir(s, P):
        P = np.asarray(P, float); c, n = math.cos(s.t), math.sin(s.t)
        x, y, z = P[:, 0] * c + P[:, 2] * n, P[:, 1], -P[:, 0] * n + P[:, 2] * c
        g = s.d / (s.d - z)
        return np.stack([s.cx + s.e * x * g, s.sol - s.e * (s.h + (y - s.h) * g), np.ones(len(P))], 1)

SEQ = [(2, 3), (2, 6), (3, 4), (4, 5), (6, 7), (7, 8), (2, 9), (9, 10), (10, 11), (2, 12), (12, 13), (13, 14), (2, 1), (1, 15), (15, 17), (1, 16), (16, 18), (14, 19), (11, 20)]
COUL = [(255, 0, 0), (255, 85, 0), (255, 170, 0), (255, 255, 0), (170, 255, 0), (85, 255, 0), (0, 255, 0), (0, 255, 85), (0, 255, 170), (0, 255, 255), (0, 170, 255),
        (0, 85, 255), (0, 0, 255), (85, 0, 255), (170, 0, 255), (255, 0, 255), (255, 0, 170), (255, 0, 85), (200, 200, 0), (100, 100, 0)]
DOIGTS = [(0, 1), (1, 2), (2, 3), (3, 4), (0, 5), (5, 6), (6, 7), (7, 8), (0, 9), (9, 10), (10, 11), (11, 12), (0, 13), (13, 14), (14, 15), (15, 16), (0, 17), (17, 18), (18, 19), (19, 20)]
def dessiner(L, H, corps, mains, seuil=.5):
    """Le squelette tel que `draw_aapose_by_meta_new` de Wan le trace (traits « v2 »)."""
    im = np.zeros((H, L, 3), np.uint8); e = max(int(min(H, L) / 200) - 1, 1)
    for (a, b), col in zip(SEQ, COUL):
        p, q = corps[a - 1], corps[b - 1]
        if p[2] < seuil or q[2] < seuil: continue
        X, Y = np.array([p[1], q[1]]), np.array([p[0], q[0]])
        poly = cv2.ellipse2Poly((int(Y.mean()), int(X.mean())), (int(math.hypot(X[0] - X[1], Y[0] - Y[1]) / 2), e), int(math.degrees(math.atan2(X[0] - X[1], Y[0] - Y[1]))), 0, 360, 1)
        cv2.fillConvexPoly(im, poly, [int(v * .6) for v in col])
    for p, col in zip(corps, COUL):
        if p[2] >= seuil: cv2.circle(im, (int(p[0]), int(p[1])), e, col, thickness=-1)
    em = max(e // 2, 1)
    for m in mains:
        if m is None: continue
        for k, (a, b) in enumerate(DOIGTS):
            if m[a][2] < seuil or m[b][2] < seuil: continue
            cv2.line(im, (int(m[a][0]), int(m[a][1])), (int(m[b][0]), int(m[b][1])), [v * 255 for v in colorsys.hsv_to_rgb(k / len(DOIGTS), 1, 1)], thickness=em)
        for p in m:
            if p[2] >= seuil: cv2.circle(im, (int(p[0]), int(p[1])), em, (0, 0, 255), thickness=-1)
    return im

def ajuster(c, cam, ref):
    """Met les os aux longueurs mesurées sur l'image du personnage (debout, de face). ref : 20 points de `corps20`."""
    m = lambda a, b: np.linalg.norm(ref[a][:2] - ref[b][:2]) / cam.e
    moy = lambda *p: float(np.mean([m(a, b) for a, b in p]))
    c.epaule, c.hanche = m(2, 5) / 2, m(8, 11) / 2
    c.bras, c.avantbras = moy((2, 3), (5, 6)), moy((3, 4), (6, 7))
    c.femur, c.tibia = moy((8, 9), (11, 12)), moy((9, 10), (12, 13))
    ep, ha = (ref[2] + ref[5]) / 2, (ref[8] + ref[11]) / 2
    c.tronc = abs(ep[1] - ha[1]) / cam.e; c.ecart = m(10, 13) / 2
    c.cou = abs(ep[1] - ref[0][1]) / cam.e
    return c
