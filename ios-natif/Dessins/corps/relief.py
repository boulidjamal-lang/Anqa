#!/usr/bin/env python3
"""Le relief du corps de la musculation : les images `corps-homme-face`, `corps-homme-dos`, `corps-femme-face` et `corps-femme-dos` de l'app.

L'app peint chaque muscle en aplat, dans la couleur de son groupe, puis pose ce relief par-dessus en « lumière dure » : un gris
moyen ne change rien, plus sombre assombrit, plus clair éclaircit. Tout vient des tracés du mannequin (Mannequin.swift,
Ressources/mannequin.json) ; rien n'est dessiné à la main, sauf le visage (VISAGE) et les attaches des fibres (`regle`).

Pour chaque muscle : un dôme posé sur son contour (équation de Poisson), des fibres qui vont d'une attache à l'autre (une
coordonnée harmonique « en travers »), des sillons entre ses chefs ; puis le volume du corps entier et une lumière venue d'en
haut à gauche, avec un creux là où deux muscles se serrent.

À relancer quand la planche ou les trapèzes changent (une quinzaine de secondes) :
    python3 -m venv /tmp/py && /tmp/py/bin/pip install numpy scipy pillow
    /tmp/py/bin/python ios-natif/Dessins/corps/relief.py
"""
import json
import math
import os
import re
import sys
from multiprocessing import Pool

import numpy as np
from PIL import Image, ImageCms, ImageDraw
from scipy import ndimage as ndi
from scipy.sparse import coo_matrix
from scipy.sparse.linalg import spsolve
from scipy.spatial import cKDTree

ICI = os.path.dirname(os.path.abspath(__file__))
COEUR = os.path.join(ICI, '..', '..', 'Coeur', 'Sources', 'AskesisCoeur')
SORTIE = os.path.join(ICI, '..', '..', 'App', 'Ressources', 'Assets.xcassets')
K = 2.0      # points par unité de la planche pendant le calcul
Q = 1.25     # … et dans l'image livrée (l'app en montre au plus 0,9)


# ---------------------------------------------------------------- Lire les tracés SVG

NOMBRE = re.compile(r'[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?')


def lire(d, pas=14):
    """Un attribut « d » en polylignes fermées (tableaux n × 2)."""
    i, n, cmd = 0, len(d), ''
    x = y = sx = sy = cx = cy = 0.0
    sorte = 0      # le dernier point de contrôle : 1 cubique, 2 quadratique
    lignes, cour = [], []

    def sauter():
        nonlocal i
        while i < n and d[i] in ' ,\t\r\n':
            i += 1

    def nombre():
        nonlocal i
        sauter()
        m = NOMBRE.match(d, i)
        if not m:
            raise StopIteration
        i = m.end()
        return float(m.group())

    def drapeau():
        nonlocal i
        sauter()
        i += 1
        return d[i - 1] == '1'

    def cubique(x1, y1, x2, y2, nx, ny):
        nonlocal x, y, cx, cy, sorte
        t = np.arange(1, pas + 1) / pas
        u = 1 - t
        px = u**3 * x + 3 * u * u * t * x1 + 3 * u * t * t * x2 + t**3 * nx
        py = u**3 * y + 3 * u * u * t * y1 + 3 * u * t * t * y2 + t**3 * ny
        cour.extend(zip(px, py))
        cx, cy, sorte = x2, y2, 1
        x, y = nx, ny

    def quadratique(qx, qy, nx, ny):
        nonlocal cx, cy, sorte
        cubique(x + 2 / 3 * (qx - x), y + 2 / 3 * (qy - y), nx + 2 / 3 * (qx - nx), ny + 2 / 3 * (qy - ny), nx, ny)
        cx, cy, sorte = qx, qy, 2

    def arc(rx, ry, angle, grand, balayage, nx, ny):
        nonlocal x, y, sorte
        rx, ry = abs(rx), abs(ry)
        if rx == 0 or ry == 0 or (x == nx and y == ny):
            cour.append((nx, ny))
            x, y = nx, ny
            return
        c, s = math.cos(math.radians(angle)), math.sin(math.radians(angle))
        dx, dy = (x - nx) / 2, (y - ny) / 2
        xp, yp = c * dx + s * dy, -s * dx + c * dy
        trop = xp * xp / rx / rx + yp * yp / ry / ry
        if trop > 1:
            rx *= math.sqrt(trop)
            ry *= math.sqrt(trop)
        num = rx * rx * ry * ry - rx * rx * yp * yp - ry * ry * xp * xp
        den = rx * rx * yp * yp + ry * ry * xp * xp
        co = (0 if den == 0 else math.sqrt(max(0, num / den))) * (-1 if grand == balayage else 1)
        cxp, cyp = co * rx * yp / ry, -co * ry * xp / rx
        ox, oy = c * cxp - s * cyp + (x + nx) / 2, s * cxp + c * cyp + (y + ny) / 2
        t1 = math.atan2((yp - cyp) / ry, (xp - cxp) / rx)
        dt = math.atan2((-yp - cyp) / ry, (-xp - cxp) / rx) - t1
        if not balayage and dt > 0:
            dt -= 2 * math.pi
        if balayage and dt < 0:
            dt += 2 * math.pi
        t = t1 + dt * np.arange(1, pas + 1) / pas
        cour.extend(zip(ox + rx * np.cos(t) * c - ry * np.sin(t) * s, oy + rx * np.cos(t) * s + ry * np.sin(t) * c))
        x, y, sorte = nx, ny, 0

    def fermer():
        nonlocal cour
        if len(cour) > 2:
            lignes.append(np.array(cour))
        cour = []

    try:
        while True:
            sauter()
            if i >= n:
                break
            if d[i].isalpha():
                cmd = d[i]
                i += 1
                if cmd in 'zZ':
                    fermer()
                    x, y, sorte = sx, sy, 0
                    continue
            relatif, C = cmd.islower(), cmd.upper()
            bx, by = (x, y) if relatif else (0, 0)
            if not cour and C != 'M':
                cour.append((x, y))
            if C == 'M':
                fermer()
                a, b = nombre(), nombre()
                x, y = bx + a, by + b
                sx, sy, sorte = x, y, 0
                cour, cmd = [(x, y)], 'l' if relatif else 'L'
            elif C in 'LHV':
                a = nombre() if C != 'V' else x - bx
                b = nombre() if C != 'H' else y - by
                x, y, sorte = bx + a, by + b, 0
                cour.append((x, y))
            elif C == 'C':
                v = [nombre() for _ in range(6)]
                cubique(bx + v[0], by + v[1], bx + v[2], by + v[3], bx + v[4], by + v[5])
            elif C == 'S':
                v = [nombre() for _ in range(4)]
                r = (2 * x - cx, 2 * y - cy) if sorte == 1 else (x, y)
                cubique(*r, bx + v[0], by + v[1], bx + v[2], by + v[3])
            elif C == 'Q':
                v = [nombre() for _ in range(4)]
                quadratique(bx + v[0], by + v[1], bx + v[2], by + v[3])
            elif C == 'T':
                v = [nombre() for _ in range(2)]
                q = (2 * x - cx, 2 * y - cy) if sorte == 2 else (x, y)
                quadratique(*q, bx + v[0], by + v[1])
            elif C == 'A':
                a, b, c = nombre(), nombre(), nombre()
                g, h = drapeau(), drapeau()
                e, f = nombre(), nombre()
                arc(a, b, c, g, h, bx + e, by + f)
            else:
                break
    except StopIteration:
        pass
    fermer()
    return lignes


def planche(sexe, vue):
    """La planche telle que l'app la dessine : les trapèzes de l'app, en dernier ; ni rhomboïdes, ni trous dans la tête."""
    brute = json.load(open(os.path.join(COEUR, 'Ressources', 'mannequin.json')))[sexe]
    code = open(os.path.join(COEUR, 'Mannequin.swift'), encoding='utf-8').read()
    traces = re.findall(r'"(M1[01][^"]+Z)"', code[code.index('static let trapezes'):])[:4]
    trapezes = traces[:2] if sexe == 'homme' else traces[2:]
    muscles = [(g, trapezes if g == 'trapezius' and vue == 'dos' else t) for g, t in brute[vue] if g != 'rhomboids']
    muscles = [m for m in muscles if m[0] != 'trapezius'] + [m for m in muscles if m[0] == 'trapezius']
    morceaux = [dict(slug=g, p=max(lire(d), key=lambda p: np.ptp(p, axis=0).prod())) for g, t in muscles for d in t]
    return [float(q) for q in brute['vb'][vue].split()], lire(brute['contour'][vue]), morceaux


# ---------------------------------------------------------------- Les outils

class Toile:
    def __init__(self, cadre):
        self.x, self.y, self.l, self.h = cadre
        self.W, self.H = int(round(self.l * K)), int(round(self.h * K))

    def masque(self, polys):
        """Le masque lisse (0 à 1) d'un ensemble de polylignes."""
        im = Image.new('L', (self.W * 2, self.H * 2), 0)
        d = ImageDraw.Draw(im)
        for p in polys:
            d.polygon([((a - self.x) * K * 2, (b - self.y) * K * 2) for a, b in p], fill=255)
        return np.asarray(im.resize((self.W, self.H), Image.BOX), np.float32) / 255


def voisins(b):
    """Les points d'un masque, numérotés, et leurs quatre voisins (-1 : hors du masque)."""
    n = int(b.sum())
    idx = -np.ones(b.shape, np.int64)
    idx[b] = np.arange(n)
    ys, xs = np.nonzero(b)
    return n, ys, xs, [(dy, dx, idx[ys + dy, xs + dx]) for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0))]


def dome(b):
    """Le dôme posé sur un masque : -Δu = 1, u = 0 au bord ; √(2u) est un demi-cercle sur une bande."""
    n, _, _, cotes = voisins(b)
    r = np.arange(n)
    li = np.concatenate([r[q >= 0] for _, _, q in cotes])
    co = np.concatenate([q[q >= 0] for _, _, q in cotes])
    A = coo_matrix((np.concatenate([np.full(n, 4.0), np.full(len(li), -1.0)]), (np.concatenate([r, li]), np.concatenate([r, co]))), shape=(n, n)).tocsc()
    out = np.zeros(b.shape)
    out[b] = np.sqrt(np.maximum(0, 2 * spsolve(A, np.ones(n))))
    return out


def travers(b, poly, A, B):
    """La coordonnée en travers des fibres : -1 d'un côté du muscle, +1 de l'autre, libre aux attaches A et B (centre, demi-longueur
    en part du tour). Une fibre est une ligne où elle ne change pas : elles se resserrent d'elles-mêmes vers les attaches étroites."""
    P = np.vstack([poly, poly[:1]])
    s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(P, axis=0).T))])
    L = s[-1]
    t = np.linspace(0, L, int(max(200, L * 2)), endpoint=False)
    X, Y = np.interp(t, s, P[:, 0]), np.interp(t, s, P[:, 1])

    def place(e):
        return t[np.argmin((X - e[0])**2 + (Y - e[1])**2)]

    def ecart(c):
        d = (t - c) % L
        return np.minimum(d, L - d)

    a, z = place(A[0]), place(B[0])
    libre = (ecart(a) <= A[1] * L) | (ecart(z) <= B[1] * L)
    valeur = np.where(((t - a) % L) < ((z - a) % L), 1.0, -1.0)
    arbre = cKDTree(np.c_[X, Y])
    n, ys, xs, cotes = voisins(b)
    r = np.arange(n)
    li, co, diag, rhs = [], [], np.full(n, 1e-9), np.zeros(n)
    for dy, dx, q in cotes:
        k = q >= 0
        li.append(r[k])
        co.append(q[k])
        diag[k] += 1
        j = arbre.query(np.c_[(xs + dx)[~k] + .5, (ys + dy)[~k] + .5])[1]
        tenu = ~libre[j]
        w = np.nonzero(~k)[0][tenu]
        diag[w] += 1
        rhs[w] += valeur[j][tenu]
    li, co = np.concatenate(li), np.concatenate(co)
    M = coo_matrix((np.concatenate([np.full(len(li), -1.0), diag]), (np.concatenate([li, r]), np.concatenate([co, r]))), shape=(n, n)).tocsc()
    out = np.zeros(b.shape)
    out[b] = spsolve(M, rhs)
    return out


def rainures(x, graine):
    """Des fibres : de fines rainures irrégulières ; `x` est compté en fibres."""
    g = np.random.default_rng(graine)
    n = 400
    prof, dec = g.uniform(.35, 1, 2 * n), g.uniform(-.28, .28, 2 * n)
    out, i0 = np.zeros_like(x), np.floor(x).astype(int)
    for k in (-1, 0, 1, 2):
        i = i0 + k
        out = np.maximum(out, prof[(i + n) % (2 * n)] * np.exp(-((x - i - dec[(i + n) % (2 * n)]) / .21)**2))
    return out


# ---------------------------------------------------------------- L'anatomie

def regle(sexe, vue, slug, rang, dedans):
    """Comment un muscle se dessine. `rang` : 0 pour son plus grand morceau de ce côté du corps ; `dedans` : le plus près de l'axe.

    A, B : ses deux attaches, vues du centre du muscle — (vers l'extérieur, vers le bas, demi-longueur en part du tour) ; sans elles,
    les deux bouts du muscle. pas : la largeur d'une fibre. sillons : (place en travers, profondeur, largeur). bombe : son épaisseur."""
    R = dict(A=None, B=None, sillons=[], pas=8.0, fibre=1.0, bombe=1.0, absolu=False)

    def f(**k):
        return {**R, **k}

    if slug == 'chest':
        return f(A=(-1, .15, .20), B=(1, -.55, .05), sillons=[(-.42, .9, .07)], pas=10, bombe=.9)
    if slug == 'trapezius':
        return f(A=(-1, 0, .205, .02), B=(1, -.12, .035), sillons=[(-.18, .7, .05), (.38, .7, .05)], bombe=.6) if vue == 'dos' else f(bombe=.8)
    if slug == 'deltoids':
        return f(A=(-.1, -1, .20), B=(0, 1, .03), sillons=[(-.38, .8, .06), (.42, .5, .06)], pas=9, bombe=.95) if vue == 'face' \
            else f(A=(-.7, -1, .16), B=(.1, 1, .04), sillons=[(.15, .7, .06)], pas=9, bombe=.95)
    if slug == 'upper-back':      # le grand dorsal, l'infra-épineux, le grand rond
        return f(A=(-1, .5, .20), B=(1, -.9, .06), pas=10, bombe=.75) if rang == 0 else f(A=(-1, .3, .16), B=(1, -.2, .05), bombe=.8) if rang == 1 else f(pas=7, bombe=.9)
    if slug == 'lower-back':
        return f(pas=9, bombe=.8, sillons=[(0, .5, .06)]) if dedans else f(bombe=.7)
    if slug == 'gluteal':
        return f(A=(-1, -.7, .15), B=(1, .8, .08), pas=11, fibre=.8) if rang == 0 else f(A=(-.2, -1, .18), B=(.9, 1, .05), pas=9, bombe=.8)
    if slug == 'abs':
        return f(fibre=0)
    if slug == 'quadriceps' and rang == 0:
        return f(pas=10, bombe=.9, sillons=[(-.12, .75, .05), (.45, .45, .05)])
    if slug == 'biceps':
        return f(sillons=[(.1, .4, .06)], bombe=1.05)
    if slug in ('knees', 'ankles', 'feet', 'hands'):
        return f(fibre=0, bombe=.7)
    if slug == 'head':
        return f(fibre=0, bombe=.8)
    if slug == 'neck':
        return f(bombe=.8)
    if slug == 'hair':            # des mèches : peignées sur le côté, tirées vers la queue de cheval
        if sexe == 'homme':
            return f(A=(-1, .7, .03), B=(1, .7, .03), pas=7, bombe=.8, fibre=.9) if vue == 'face' else f(A=(0, -1, .05), B=(0, 1, .12), bombe=.9, fibre=.8)
        if rang:
            return f(fibre=0)     # le nœud
        return f(A=(-.35, 1, .05), B=(1, .55, .02), pas=9, bombe=.8, fibre=.9, absolu=True) if vue == 'face' \
            else f(A=(-1, 1, .08), B=(.9, -.5, .06), pas=9, bombe=.8, fibre=.9, absolu=True)
    return f()


# Le visage, comme une statue aux yeux fermés : des bosses et des creux doux (x depuis l'axe, y, étalement x et y, hauteur), des deux
# côtés quand x n'est pas nul. Arcades, orbites, paupières, nez, narines, lèvres, menton, pommettes, joues.
VISAGE = {
    'homme': [(20, 169, 11, 3.6, 2.0), (18, 178.5, 9, 4.6, -3.0), (18, 178.6, 6.6, 3.4, 1.25), (0, 176, 3.4, 9, 1.6), (0, 194, 4.2, 9, 2.6), (0, 204, 6.2, 4, 2.4),
              (6.5, 206, 3, 2.6, 1.0), (0, 211.5, 8, 1.8, -1.3), (0, 220.5, 10, 2.2, 1.3), (0, 224.4, 12.5, 1.1, -1.9), (0, 229, 8.5, 2.7, 1.6), (0, 234.5, 9, 2, -.9),
              (0, 245, 9, 5, 1.5), (31, 197, 9, 8, 1.4), (30, 216, 8, 11, -1.2)],
    'femme': [(19, 168, 11, 3.2, .9), (18, 178.5, 9, 4.8, -2.4), (18, 178.8, 6.8, 3.6, 1.35), (0, 178, 2.8, 9, 1.0), (0, 194, 3.4, 8, 1.8), (0, 203.5, 4.8, 3.6, 1.9),
              (0, 210.5, 6.5, 1.6, -.9), (0, 219.6, 8.5, 2.6, 1.6), (0, 223.6, 10.5, 1.0, -1.5), (0, 228, 7.8, 3.0, 2.0), (0, 233.5, 8, 2, -.7), (0, 243, 7, 4.5, 1.1),
              (30, 196, 9, 8, 1.2), (31, 215, 8, 11, -.9)],
}


def visage(T, sexe, axe):
    yy, xx = np.mgrid[0:T.H, 0:T.W]
    # Le même visage, à l'échelle et à la place de chaque tête : (échelle, axe, hauteur des yeux).
    k, cx, yeux = (1.0, axe, 178.5) if sexe == 'homme' else (1.17, 320.5, 160.5)
    X, Y = ((xx + .5) / K + T.x - cx) / k, ((yy + .5) / K + T.y - yeux) / k + 178.5
    out = np.zeros((T.H, T.W), np.float32)
    for x, y, sx, sy, a in VISAGE[sexe]:
        for s in ((-1, 1) if x else (1,)):
            out += a * k * np.exp(-((X - s * x) / sx)**2 - ((Y - y) / sy)**2)
    for s in (-1, 1):             # la ligne des cils
        u = (X - s * 18) / 7.4
        out -= 2.1 * k * np.exp(-((Y - 181.2 - 1.5 * (1 - u * u)) / .95)**2) * np.clip(1.25 - u * u, 0, 1)
    return out


# ---------------------------------------------------------------- Le relief

def hauteurs(sexe, vue):
    cadre, contour, morceaux = planche(sexe, vue)
    T = Toile(cadre)
    corps = np.zeros((T.H, T.W), np.float32)
    for p in contour + [m['p'] for m in morceaux if m['slug'] in ('head', 'hair')]:
        corps = np.maximum(corps, T.masque([p]))
    xs = np.nonzero(corps[int(T.H * .45)] > .5)[0]
    axe = T.x + (xs.min() + xs.max() + 1) / 2 / K
    # Le volume du corps entier, à demi-résolution.
    petit = np.asarray(Image.fromarray((corps * 255).astype(np.uint8)).resize((T.W // 2, T.H // 2), Image.BOX), np.float32) / 255 > .5
    volume = dome(np.pad(petit, 2))[2:-2, 2:-2] * 2 / K
    volume = np.asarray(Image.fromarray(volume.astype(np.float32)).resize((T.W, T.H), Image.BICUBIC))
    haut, fibres, sillons, muscles, tete = (np.zeros((T.H, T.W), np.float32) for _ in range(5))
    for m in morceaux:
        m['centre'] = m['p'].mean(0)
        m['cote'] = -1 if m['centre'][0] < axe else 1
        m['aire'] = abs(np.dot(m['p'][:, 0], np.roll(m['p'][:, 1], 1)) - np.dot(m['p'][:, 1], np.roll(m['p'][:, 0], 1))) / 2
    for n, m in enumerate(morceaux):
        semblables = sorted([q for q in morceaux if q['slug'] == m['slug'] and q['cote'] == m['cote']], key=lambda q: -q['aire'])
        rang = next(i for i, q in enumerate(semblables) if q is m)
        R = regle(sexe, vue, m['slug'], rang, min(semblables, key=lambda q: abs(q['centre'][0] - axe)) is m)
        M = T.masque([m['p']])
        ys, xs = np.nonzero(M > .02)
        z = slice(max(0, ys.min() - 3), ys.max() + 4), slice(max(0, xs.min() - 3), xs.max() + 4)
        a = M[z]
        b = a > .5
        if b.sum() < 60:
            continue
        b[[0, -1]] = False
        b[:, [0, -1]] = False
        h = ndi.gaussian_filter(dome(b) / K, 1.2)
        sommet = h.max()
        h = 26 * np.tanh(h / 26) * R['bombe']      # un muscle large ne monte pas plus qu'un muscle moyen
        haut[z] = haut[z] * (1 - a) + h * a
        muscles[z] = np.maximum(muscles[z], a)
        tete[z] = np.where(b, m['slug'] == 'head', tete[z])
        fibres[z] *= 1 - a
        sillons[z] *= 1 - a
        if R['fibre'] <= 0 and not R['sillons']:
            continue
        poly = np.c_[(m['p'][:, 0] - T.x) * K - z[1].start, (m['p'][:, 1] - T.y) * K - z[0].start]
        q = poly - poly.mean(0)
        if R['A'] is None:
            _, V = np.linalg.eigh(np.cov(q.T))
            e = V[:, 1]
            pr = q @ e
            A, B = (poly[pr.argmax()], .03), (poly[pr.argmin()], .03)
        else:
            sens = 1 if R['absolu'] else m['cote']

            def bout(r):
                """Le milieu du bord qui regarde dans cette direction."""
                pr = (q / np.ptp(q, axis=0)) @ np.array([r[0] * sens, r[1]])
                pr = pr - pr.min()
                return poly[pr > pr.max() * (1 - r[3] if len(r) > 3 else .985)].mean(0), r[2]
            A, B = bout(R['A']), bout(R['B'])
            e = A[0] - B[0]
        v = travers(b, poly, A, B)
        # Toujours comptée vers le bas (fibres couchées) ou vers l'extérieur (fibres debout) : les sillons tombent des deux côtés pareil.
        yy, xx = np.nonzero(b)
        if np.corrcoef(v[b], (xx * m['cote'] if abs(e[1]) > abs(e[0]) else yy).astype(float))[0, 1] < 0:
            v = -v
        gy, gx = np.gradient(np.where(b, v, 0))
        serre = ndi.gaussian_filter(np.hypot(gx, gy), 2)
        nf = max(3, 2 / np.maximum(np.percentile(serre[b], 18), 1e-4) / K / R['pas'])      # le nombre de fibres, à son plus large
        ecart = 1 / np.maximum(serre / 2 * nf, 1e-5)                                         # points entre deux fibres
        pente = np.clip(h / np.maximum(sommet * .35, 1e-3), 0, 1)
        fb = rainures((v + 1) / 2 * nf, 17 + n) * np.clip((ecart - 5) / 7, 0, 1) * R['fibre'] * (.35 + .65 * pente)
        si = np.zeros_like(fb)
        for place, prof, larg in R['sillons']:
            si = np.maximum(si, prof * np.exp(-((v - place) / larg)**2) * np.clip((ecart * nf - 24) / 40, 0, 1))
        fibres[z] = np.where(b, fb, fibres[z])
        sillons[z] = np.where(b, si, sillons[z])
    if vue == 'face':
        haut += visage(T, sexe, axe) * ndi.gaussian_filter(tete, 3)
    return T, corps, volume, haut, fibres, sillons, muscles


def eclairer(corps, volume, haut, fibres, sillons, muscles):
    """La lumière, 0,5 : sans effet ; plus sombre dans les creux, plus claire sur les bosses."""
    volume = 60 * np.tanh(ndi.gaussian_filter(volume, 7) / 60)
    H = ndi.gaussian_filter(.42 * volume * K + haut * K - fibres * 1.5 - sillons * 4.2, .8)
    gy, gx = np.gradient(H)
    nz = 1 / np.sqrt(1 + gx * gx + gy * gy)
    nx, ny = -gx * nz, -gy * nz
    L = np.array([-.30, -.52, .80])
    L /= np.linalg.norm(L)
    d = np.clip(nx * L[0] + ny * L[1] + nz * L[2], 0, 1) / L[2]
    m = L + [0, 0, 1]
    m /= np.linalg.norm(m)
    reflet = np.clip(nx * m[0] + ny * m[1] + nz * m[2], 0, 1)**26
    s = .5 * np.clip(d, 0, 1.6)**1.25
    s = np.where(s > .5, .5 + (s - .5) * .75, s) + .17 * reflet * muscles
    # Le creux entre deux muscles : d'autant plus sombre qu'ils se serrent.
    serre = ndi.gaussian_filter(muscles, 7)
    s = s * (1 - .60 * (1 - muscles) * np.clip((serre - .34) / .40, 0, 1)) * (1 - .22 * (1 - muscles) * np.clip(serre / .3, 0, 1))
    # Hors du corps : le bord est prolongé, qu'aucun liseré ne se voie une fois l'image réduite ; plus loin, un gris neutre.
    dedans = corps > .5
    loin, i = ndi.distance_transform_edt(~dedans, return_indices=True)
    return np.where(loin > 14, .5, np.clip(s, 0, 1)[tuple(i)])


def fabriquer(quoi):
    sexe, vue = quoi
    T, *couches = hauteurs(sexe, vue)
    s = eclairer(*couches)
    nom = f'corps-{sexe}-{vue}'
    dossier = os.path.join(SORTIE, nom + '.imageset')
    os.makedirs(dossier, exist_ok=True)
    im = Image.fromarray((s * 255 + .5).astype(np.uint8)).resize((round(T.l * Q), round(T.h * Q)), Image.LANCZOS).convert('RGB')
    im.save(os.path.join(dossier, nom + '.jpg'), quality=88, subsampling=2, optimize=True, icc_profile=ImageCms.ImageCmsProfile(ImageCms.createProfile('sRGB')).tobytes())
    with open(os.path.join(dossier, 'Contents.json'), 'w') as f:
        json.dump({'images': [{'filename': nom + '.jpg', 'idiom': 'universal'}], 'info': {'author': 'xcode', 'version': 1}}, f, indent=2)
        f.write('\n')
    return f'{nom} : {im.width} x {im.height}, {os.path.getsize(os.path.join(dossier, nom + ".jpg")) // 1024} Ko'


if __name__ == '__main__':
    for v in ('OMP_NUM_THREADS', 'OPENBLAS_NUM_THREADS'):
        os.environ.setdefault(v, '1')
    toutes = [(s, v) for s in ('homme', 'femme') for v in ('face', 'dos')]
    demandees = [q for q in toutes if not sys.argv[1:] or '-'.join(q) in sys.argv[1:]]
    with Pool(min(4, len(demandees))) as p:
        for ligne in p.imap(fabriquer, demandees):
            print(ligne, flush=True)
