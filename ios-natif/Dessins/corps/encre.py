#!/usr/bin/env python3
"""Le corps de la musculation, à l'encre comme Hector et la chaussure : les images `corps-encre-homme-face`, `-homme-dos`,
`-femme-face` et `-femme-dos` de l'app, et `corps-aplats.json` : la silhouette (« papier »), les cheveux (« cheveux »), et la forme que
remplit la couleur de chaque muscle.

L'app pose le papier, la couleur des cheveux et celles des muscles (un peu décalées, comme une couleur imprimée), puis cette encre.
Le corps vient des tracés du mannequin (Mannequin.swift, Ressources/mannequin.json) ; sont faits à la main les têtes (`tetes.py`), les
plis des mains et les attaches des fibres (`regle`).

Le contour est épais et inégal, plus fort à droite et en bas : la lumière vient d'en haut à gauche. Entre deux muscles, un seul trait,
au milieu de leur écart. Dans l'ombre, des hachures suivent les fibres d'une attache à l'autre et s'effilent vers la lumière.

À relancer quand la planche, les trapèzes ou les têtes changent (une minute ; on peut nommer les images à refaire, « homme-face »…) :
    python3 -m venv /tmp/py && /tmp/py/bin/pip install numpy scipy pillow contourpy
    /tmp/py/bin/python ios-natif/Dessins/corps/encre.py
"""
import json
import math
import os
import re
import sys
from multiprocessing import Pool

import contourpy
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
from scipy.sparse import coo_matrix
from scipy.sparse.linalg import spsolve
from scipy.spatial import cKDTree

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, ICI)
import tetes  # noqa: E402

COEUR = os.path.join(ICI, '..', '..', 'Coeur', 'Sources', 'AskesisCoeur')
RESSOURCES = os.path.join(ICI, '..', '..', 'App', 'Ressources')
K = 3.0          # points par unité de la planche pendant le calcul
Q = 1.25         # … et dans l'image livrée (l'app en montre au plus 0,9)
NOIR = (0x17, 0x12, 0x1F)
SEUL = 6.0       # le bord d'un muscle sans voisin passe à cette distance de lui ; deux muscles plus proches partagent leur trait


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
    """La planche telle que l'app la dessine : les trapèzes de l'app, en dernier ; ni rhomboïdes, ni tête (`tetes.py` a les siennes)."""
    brute = json.load(open(os.path.join(COEUR, 'Ressources', 'mannequin.json')))[sexe]
    code = open(os.path.join(COEUR, 'Mannequin.swift'), encoding='utf-8').read()
    traces = re.findall(r'"(M1[01][^"]+Z)"', code[code.index('static let trapezes'):])[:4]
    trapezes = traces[:2] if sexe == 'homme' else traces[2:]
    muscles = [(g, trapezes if g == 'trapezius' and vue == 'dos' else t) for g, t in brute[vue] if g not in ('rhomboids', 'head', 'hair')]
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


# ---------------------------------------------------------------- L'anatomie

def regle(sexe, vue, slug, rang, dedans):
    """Comment un muscle se dessine. `rang` : 0 pour son plus grand morceau de ce côté du corps ; `dedans` : le plus près de l'axe.

    A, B : ses deux attaches, vues du centre du muscle — (vers l'extérieur, vers le bas, demi-longueur en part du tour) ; sans elles,
    les deux bouts du muscle. pas : l'écart entre deux hachures. fibre : leur force (0 : sans fibres). bombe : l'épaisseur du muscle."""
    R = dict(A=None, B=None, pas=8.0, fibre=1.0, bombe=1.0, absolu=False)

    def f(**k):
        return {**R, **k}

    if slug == 'chest':
        return f(A=(-1, .15, .20), B=(1, -.55, .05), pas=10, bombe=.9)
    if slug == 'trapezius':
        return f(A=(-1, 0, .205, .02), B=(1, -.12, .035), bombe=.6) if vue == 'dos' else f(bombe=.8)
    if slug == 'deltoids':
        return f(A=(-.1, -1, .20), B=(0, 1, .03), pas=9, bombe=.95) if vue == 'face' \
            else f(A=(-.7, -1, .16), B=(.1, 1, .04), pas=9, bombe=.95)
    if slug == 'upper-back':      # le grand dorsal, l'infra-épineux, le grand rond
        return f(A=(-1, .5, .20), B=(1, -.9, .06), pas=10, bombe=.75) if rang == 0 else f(A=(-1, .3, .16), B=(1, -.2, .05), bombe=.8) if rang == 1 else f(pas=7, bombe=.9)
    if slug == 'lower-back':
        return f(pas=9, bombe=.8) if dedans else f(bombe=.7)
    if slug == 'gluteal':
        return f(A=(-1, -.7, .15), B=(1, .8, .08), pas=11, fibre=.8) if rang == 0 else f(A=(-.2, -1, .18), B=(.9, 1, .05), pas=9, bombe=.8)
    if slug == 'abs':
        return f(fibre=0)
    if slug == 'quadriceps' and rang == 0:
        return f(pas=10, bombe=.9)
    if slug == 'biceps':
        return f(bombe=1.05)
    if slug in ('knees', 'ankles', 'feet', 'hands'):
        return f(fibre=0, bombe=.7)
    if slug == 'neck':
        return f(bombe=.8)
    return f()


# ---------------------------------------------------------------- À main levée

def plis(P, vue, axe, morceaux):
    """Les lignes de la paume, ou les tendons du dos de la main."""
    for m in morceaux:
        (x0, y0), (x1, y1) = m['p'].min(0), m['p'].max(0)
        if m['slug'] != 'hands' or x1 - x0 < 50:
            continue
        gauche = m['cote'] < 0

        def q(a, b):            # a : du pouce (0) au petit doigt (1) ; b : du poignet (0) aux doigts (1)
            return (x0 + a * (x1 - x0)) if gauche else (x1 - a * (x1 - x0)), y0 + b * (y1 - y0)
        if vue == 'face':
            P.trait([q(.16, .62), q(.40, .66), q(.60, .44), q(.60, .12)], [.5, 2, 1.8, .4])
            P.trait([q(.24, .74), q(.52, .62), q(.86, .66)], [.4, 1.7, .4])
            P.trait([q(.40, .88), q(.64, .78), q(.90, .84)], [.3, 1.4, .3])
        else:
            for a, b in ((.32, .30), (.50, .46), (.68, .64), (.84, .80)):
                P.trait([q(b * .55 + .28, .30), q((a + b) / 2 + .02, .58), q(a, .86)], [.3, 1.5, .4])


# ---------------------------------------------------------------- Mesurer

class Mesures:
    """Pour chaque point de la planche : le muscle le plus proche (`lab`, 0 : aucun), les distances aux deux muscles les plus proches
    (`d1`, `d2`), au bord du corps (`bord` dedans, `dehors`), sa fibre (`fibre`, `ecart` entre deux fibres, `force`) et l'ombre."""

    def __init__(self, sexe, vue):
        cadre, contour, self.morceaux = planche(sexe, vue)
        self.T = T = Toile(cadre)
        H, W = T.H, T.W
        corps = T.masque(contour) > .5
        # La tête de la planche s'en va : au-dessus de la coupe ne reste que le cou, jusque derrière la mâchoire ; puis la nôtre.
        self.tete = t = tetes.tete(sexe, vue)
        self.axe = t.axe
        haut = int((t.coupe - T.y) * K)
        corps[:haut] = False
        corps[int((t.coupe - 29 - T.y) * K):haut] = np.abs(np.arange(W) / K + T.x - t.axe) <= t.cou
        self.zone = np.zeros((H, W), bool)
        for f in t.formes:
            self.zone |= T.masque([tetes.courbe(f) + [t.axe, 0]]) > .5
        self.corps = corps = corps | self.zone
        for m in self.morceaux:
            m['centre'] = m['p'].mean(0)
            m['cote'] = -1 if m['centre'][0] < self.axe else 1
            m['aire'] = abs(np.dot(m['p'][:, 0], np.roll(m['p'][:, 1], 1)) - np.dot(m['p'][:, 1], np.roll(m['p'][:, 0], 1))) / 2
        # Chaque muscle ne garde que ce qu'on en voit (les trapèzes passent devant la nuque), sans les miettes qui dépassent.
        vu = np.zeros((H, W), np.int16)
        for n, m in enumerate(self.morceaux):
            vu[T.masque([m['p']]) > .5] = n + 1
        for n in range(len(self.morceaux)):
            iles, combien = ndi.label(vu == n + 1)
            if combien > 1:
                tailles = np.bincount(iles.ravel())[1:]
                vu[np.isin(iles, 1 + np.nonzero(tailles < max(tailles.max() * .12, 60 * K * K))[0])] = 0
        self.lab = np.zeros((H, W), np.int16)
        self.d1, self.d2 = np.full((H, W), 1e6, np.float32), np.full((H, W), 1e6, np.float32)
        marge = int(26 * K)
        for n in range(len(self.morceaux)):
            ys, xs = np.nonzero(vu == n + 1)
            if not len(ys):
                continue
            z = slice(max(0, ys.min() - marge), ys.max() + marge), slice(max(0, xs.min() - marge), xs.max() + marge)
            d = ndi.distance_transform_edt(vu[z] != n + 1).astype(np.float32) / K
            d1, d2, lab = self.d1[z], self.d2[z], self.lab[z]
            mieux = d < d1
            d2[mieux] = d1[mieux]
            d1[mieux] = d[mieux]
            lab[mieux] = n + 1
            second = ~mieux & (d < d2)
            d2[second] = d[second]
        self.bord = ndi.distance_transform_edt(corps).astype(np.float32) / K
        self.dehors = ndi.distance_transform_edt(~corps).astype(np.float32) / K
        self.fibre, self.ecart, self.force, haut = (np.zeros((H, W), np.float32) for _ in range(4))
        for n, m in enumerate(self.morceaux):
            self.fibres(sexe, vue, n, m, vu, haut)
        self.ombre = self.eclairer(haut)

    def fibres(self, sexe, vue, n, m, vu, haut):
        """Le dôme d'un muscle, et la fibre de chacun de ses points."""
        T = self.T
        semblables = sorted([q for q in self.morceaux if q['slug'] == m['slug'] and q['cote'] == m['cote']], key=lambda q: -q['aire'])
        rang = next(i for i, q in enumerate(semblables) if q is m)
        R = regle(sexe, vue, m['slug'], rang, min(semblables, key=lambda q: abs(q['centre'][0] - self.axe)) is m)
        M = T.masque([m['p']])
        ys, xs = np.nonzero(M > .02)
        z = slice(max(0, ys.min() - 3), ys.max() + 4), slice(max(0, xs.min() - 3), xs.max() + 4)
        plein = M[z] > .5
        plein[[0, -1]] = False
        plein[:, [0, -1]] = False
        visible = plein & (vu[z] == n + 1)
        h = ndi.gaussian_filter(dome(plein) / K, .6 * K)
        haut[z] = np.where(visible, 26 * np.tanh(h / 26) * R['bombe'], haut[z])      # un muscle large ne monte pas plus qu'un moyen
        if R['fibre'] <= 0:
            return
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
        v = travers(plein, poly, A, B)
        # Toujours comptée vers le bas (fibres couchées) ou vers l'extérieur (fibres debout) : les deux côtés du corps se répondent.
        yy, xx = np.nonzero(plein)
        if np.corrcoef(v[plein], (xx * m['cote'] if abs(e[1]) > abs(e[0]) else yy).astype(float))[0, 1] < 0:
            v = -v
        gy, gx = np.gradient(np.where(plein, v, 0))
        serre = ndi.gaussian_filter(np.hypot(gx, gy), K)
        nombre = max(3, 2 / np.maximum(np.percentile(serre[plein], 18), 1e-4) / K / R['pas'])      # de fibres, à son plus large
        self.fibre[z] = np.where(visible, (v + 1) / 2 * nombre + 40 * n, self.fibre[z])
        self.ecart[z] = np.where(visible, 1 / np.maximum(serre / 2 * nombre, 1e-5) / K, self.ecart[z])
        self.force[z] = np.where(visible, R['fibre'], self.force[z])

    def eclairer(self, haut):
        """L'ombre (0 : face à la lumière, 1 : dos à elle) : elle vient d'en haut à gauche, sur le volume du corps et de chaque muscle."""
        H, W = self.corps.shape
        petit = np.asarray(Image.fromarray((self.corps * 255).astype(np.uint8)).resize((W // 4, H // 4), Image.BOX), np.float32) / 255 > .5
        volume = dome(np.pad(petit, 2))[2:-2, 2:-2] * 4 / K
        volume = np.asarray(Image.fromarray(volume.astype(np.float32)).resize((W, H), Image.BICUBIC))
        volume = 60 * np.tanh(ndi.gaussian_filter(volume, 3 * K) / 60)
        gy, gx = np.gradient(ndi.gaussian_filter(.72 * volume * K + haut * K, .7 * K))
        L = np.array([-.54, -.46, .70])
        L /= np.linalg.norm(L)
        return 1 - np.clip((-gx * L[0] - gy * L[1] + L[2]) / np.sqrt(1 + gx * gx + gy * gy), 0, 1)

    def est(self, *noms):
        return np.isin(self.lab, [i + 1 for i, m in enumerate(self.morceaux) if m['slug'] in noms])


# ---------------------------------------------------------------- Encrer

def lisse(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def bruit(forme, onde, graine):
    """Un bruit lent entre -1 et 1 ; `onde` : sa longueur en unités."""
    (H, W), p = forme, onde * K
    h, w = int(H / p) + 4, int(W / p) + 4
    im = Image.fromarray(np.random.default_rng(graine).uniform(-1, 1, (h, w)).astype(np.float32)).resize((int(w * p), int(h * p)), Image.BICUBIC)
    return np.asarray(im)[:H, :W]


def direction(champ, flou):
    """Vers où monte un champ : (x, y), de longueur 1."""
    gy, gx = np.gradient(ndi.gaussian_filter(champ, flou))
    n = np.maximum(np.hypot(gx, gy), 1e-4)
    return gx / n, gy / n


def encrer(sexe, vue):
    """L'encre et la couleur des cheveux (0 à 1), et le muscle dont la couleur remplit chaque point (0 : le papier)."""
    M = Mesures(sexe, vue)
    T, corps, d1, d2, bord, ombre = M.T, M.corps, M.d1, M.d2, M.bord, M.ombre
    H, W = corps.shape
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    X, Y = xx / K + T.x, yy / K + T.y
    bouts = M.est('hands', 'feet')
    lent, moyen, vif = bruit((H, W), 46, 3), bruit((H, W), 17, 4), bruit((H, W), 7, 5)
    encre = np.zeros((H, W), np.float32)

    def poser(a):
        np.maximum(encre, a, out=encre)

    def bande(ecart, demi):
        return np.clip((demi - ecart) * K + .5, 0, 1)

    # 1. Le contour : épais à droite et en bas, plus fin à gauche.
    vers_bord = np.where(corps, -bord, M.dehors)
    bx, by = direction(vers_bord, 1.6 * K)
    demi = 2.35 + 2.3 * lisse((bx * .84 + by * .54 + .30) / 1.15) + .55 * lent + .3 * moyen
    contour = bande(np.abs(vers_bord - .5), np.maximum(1.4, np.where(bouts, demi * .74, demi)))
    poser(contour)

    # 2. Un seul trait entre deux muscles ; là où un muscle est seul, son bord : franc dans l'ombre, perdu dans la lumière.
    limite = np.minimum(d2, SEUL) - d1
    gy, gx = np.gradient(ndi.gaussian_filter(np.clip(limite, -12, 12), .8))
    pente = np.hypot(gx, gy)
    seul = d2 > SEUL
    mx, my = direction(np.minimum(d1, 12), 1.2 * K)
    w_seul = .6 + 1.75 * lisse((mx * .84 + my * .54 + .50) / 1.3) + .5 * lent + .3 * moyen
    couche = np.abs(gy) / np.maximum(pente, 1e-4)            # 1 : un pli couché, sous un muscle : l'ombre y tombe
    w_deux = 1.05 + .13 * np.clip(d1, 0, 7) + .75 * couche + .6 * lent + .3 * moyen
    w = np.where(seul, w_seul, w_deux)
    # Le long du contour, le bord d'un muscle se confond avec lui ; à ses bouts, il le rejoint.
    longe = mx * bx + my * by
    confondu = lisse((26 - d1 - bord) / 5) * lisse((longe - .30) / .35)
    poser(bande(np.abs(limite) / np.maximum(pente * K, .35), np.maximum(w, 0)) * (w > .42) * np.where(seul, 1 - confondu, 1) * corps)
    coin = corps & (d1 > 2.6 + .5 * moyen) & (d2 < SEUL) & (d2 - d1 < 1.9)      # entre trois muscles, l'encre remplit le coin
    poser(ndi.gaussian_filter(coin.astype(np.float32), .8))

    # 3. Les hachures : des fibres qui partent de l'ombre et s'effilent vers la lumière.
    hasard = np.random.default_rng(9).uniform(-1, 1, 8000).astype(np.float32)
    rang = np.round(M.fibre).astype(int)
    fort = np.clip((ombre - .29 - .075 * hasard[(rang * 7 + 13) % 8000] - .04 * moyen) / .36, 0, 1)
    ep = np.minimum((.42 + 1.65 * fort) * (fort > .02) * M.force, .31 * M.ecart)
    fines = (rang % 2 == 1) & (M.ecart < 4.2) | (M.ecart < 2.4)      # serrées vers les attaches : une sur deux, puis plus rien
    poser(bande(np.abs(M.fibre - rang - hasard[rang % 8000] * .16) * M.ecart, ep) * (ep > .38) * ~fines * (d1 <= 0))
    # Sans fibres (abdominaux, genoux, mains, tendons) : des hachures en biais, contre le bord sombre.
    PAS = 5.6
    u = (X * .50 + Y * .87) / PAS + .25 * moyen
    rang2 = np.round(u).astype(int)
    fort = np.clip((ombre - .37 - .08 * hasard[(rang2 * 11 + 5) % 8000] - .04 * vif) / .30, 0, 1)
    ep = (.40 + 1.25 * fort) * (fort > .03)
    ep = np.where(M.est('abs'), ep * .80 * (ombre > .43 + .05 * vif), ep)
    peau = (d1 > SEUL + 1.5) & (d1 + bord > 26)
    ep = np.where(peau, ep * .62, ep)
    sans = ((M.force <= 0) & (d1 <= 0) | peau) & corps & (bord > 1.5)
    poser(bande(np.abs(u - rang2 - hasard[rang2 % 8000] * .12) * PAS, ep) * (ep > .38) * sans)

    # Les poussières s'en vont : une hachure commence franche, ou n'est pas là.
    iles, _ = ndi.label(encre > .35)
    encre[np.bincount(iles.ravel())[iles] < 3.6 * K * K] = 0

    # 4. À main levée : les plis des mains, et la tête, qui cache ce qu'elle couvre.
    mains = tetes.Main(T, K)
    plis(mains, vue, M.axe, M.morceaux)
    poser(mains.rendus()[0])
    feuille = tetes.Main(T, K, M.axe)
    M.tete.dessiner(feuille)
    tete, cheveux = feuille.rendus()
    for g in M.tete.gommes:
        encre *= 1 - T.masque([tetes.courbe(g) + [M.axe, 0]])
    encre = np.maximum(np.where(M.zone, tete, np.maximum(encre, tete * corps)), contour)

    # La main tremble un peu : les bords ne sont pas ceux d'un tracé parfait.
    jx, jy = (bruit((H, W), 13, g) * .55 + bruit((H, W), 4, g + 1) * .22 for g in (21, 23))
    encre, cheveux = (ndi.map_coordinates(c, [yy + jy * K, xx + jx * K], order=1, mode='nearest') for c in (encre, cheveux))
    # La couleur d'un muscle va jusqu'à son trait, et jusqu'au contour s'il est tout près.
    plat = np.where(((d1 < SEUL) | (d1 + bord < 25) & (longe > .40)) & (corps | (M.dehors < 1.5)) & ~M.zone, M.lab, 0)
    return M, encre, cheveux, plat


# ---------------------------------------------------------------- Livrer

def tracer(champ, T, seuil=.5, tol=.30, miette=40):
    """Le tour d'un champ (0 à 1) en tracé SVG : un trou y tourne à l'envers, l'app le laisse vide."""
    morceaux = []
    for ligne in contourpy.contour_generator(z=np.pad(champ, 1)).lines(seuil):
        p = simplifier(ligne, tol * K)
        if len(p) > 4 and abs(np.dot(p[:, 0], np.roll(p[:, 1], 1)) - np.dot(p[:, 1], np.roll(p[:, 0], 1))) / 2 > miette * K * K:
            morceaux.append('M' + 'L'.join(f'{(x - .5) / K + T.x:.1f} {(y - .5) / K + T.y:.1f}' for x, y in p[:-1]) + 'Z')
    return ''.join(morceaux)


def aplats(M, cheveux, plat):
    """Ce que l'app peint sous l'encre : { « papier » : la silhouette, « cheveux », puis chaque muscle, tous ses morceaux ensemble }."""
    out = {'papier': tracer(ndi.gaussian_filter(M.corps.astype(np.float32), .5 * K), M.T), 'cheveux': tracer(cheveux, M.T, tol=.16, miette=1.5)}
    for slug in sorted({m['slug'] for m in M.morceaux} - {'neck', 'hands', 'feet', 'ankles', 'knees'}):
        ids = [i + 1 for i, m in enumerate(M.morceaux) if m['slug'] == slug]
        # Un peu plus large que juste : deux couleurs voisines se recouvrent sous le trait, sans laisser de jour.
        out[slug] = tracer(ndi.gaussian_filter(np.isin(plat, ids).astype(np.float32), .5 * K), M.T, .36)
    return out


def simplifier(p, tol):
    """Moins de points, à `tol` près (Douglas-Peucker)."""
    garde = np.zeros(len(p), bool)
    garde[[0, -1]] = True
    pile = [(0, len(p) - 1)]
    while pile:
        a, b = pile.pop()
        if b - a < 2:
            continue
        d = p[b] - p[a]
        n = np.hypot(*d)
        q = p[a + 1:b] - p[a]
        e = np.abs(q[:, 0] * d[1] - q[:, 1] * d[0]) / n if n > 1e-6 else np.hypot(*q.T)
        i = int(e.argmax())
        if e[i] > tol:
            garde[a + 1 + i] = True
            pile += [(a, a + 1 + i), (a + 1 + i, b)]
    return p[garde]


def fabriquer(quoi):
    sexe, vue = quoi
    M, encre, cheveux, plat = encrer(sexe, vue)
    nom = f'corps-encre-{sexe}-{vue}'
    dossier = os.path.join(RESSOURCES, 'Assets.xcassets', nom + '.imageset')
    os.makedirs(dossier, exist_ok=True)
    a = Image.fromarray((encre * 255 + .5).astype(np.uint8)).resize((round(M.T.l * Q), round(M.T.h * Q)), Image.LANCZOS)
    im = Image.new('RGBA', a.size, NOIR)
    im.putalpha(a)
    im.save(os.path.join(dossier, nom + '.png'), optimize=True)
    with open(os.path.join(dossier, 'Contents.json'), 'w') as f:
        json.dump({'images': [{'filename': nom + '.png', 'idiom': 'universal'}], 'info': {'author': 'xcode', 'version': 1}}, f, indent=2)
        f.write('\n')
    return f'{sexe}-{vue}', aplats(M, cheveux, plat), f'{nom} : {im.width} x {im.height}, {os.path.getsize(os.path.join(dossier, nom + ".png")) // 1024} Ko'


if __name__ == '__main__':
    for v in ('OMP_NUM_THREADS', 'OPENBLAS_NUM_THREADS'):
        os.environ.setdefault(v, '1')
    fichier = os.path.join(RESSOURCES, 'corps-aplats.json')
    demandees = [(s, v) for s in ('homme', 'femme') for v in ('face', 'dos') if not sys.argv[1:] or f'{s}-{v}' in sys.argv[1:]]
    formes = json.load(open(fichier)) if sys.argv[1:] else {}
    with Pool(len(demandees)) as p:
        for cle, traces, ligne in p.imap(fabriquer, demandees):
            formes[cle] = traces
            print(ligne, flush=True)
    with open(fichier, 'w') as f:
        json.dump(formes, f, separators=(',', ':'), sort_keys=True)
    print(f'corps-aplats.json : {os.path.getsize(fichier) // 1024} Ko')
