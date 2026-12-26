"""Les têtes du corps, dessinées à la main : lui, une frange courte et une barbe ; elle, un chignon haut. De face et de dos.

Celles de la planche étaient des masques sans regard, avec un casque de cheveux : `encre.py` garde le corps et pose celles-ci.
`tete(sexe, vue)` donne les formes d'une tête (elles complètent la silhouette), ce qu'elle gomme des lignes du cou, et son dessin.
Repère : x depuis l'axe du corps, y de la planche. Un point marqué « c » est un coin, les autres font une courbe douce.

Les cheveux ont leur couleur, que l'app pose sous l'encre comme celle des muscles (`Main.teinte`) : noirs, ils disparaissaient sur le
fond sombre. Chaque mèche est un creux d'encre, plus fort à droite, et un reflet où le papier revient.
"""
import random
from collections import namedtuple

import numpy as np
from PIL import Image, ImageDraw

Tete = namedtuple('Tete', 'axe coupe cou formes gommes dessiner')      # `coupe` : la hauteur où la planche est coupée ; `cou` : sa demi-largeur


# ---------------------------------------------------------------- La main

def courbe(pts, n=14):
    """Le tour d'une forme : une courbe douce par ses points, cassée à ses coins."""
    P, coin, N = np.array([p[:2] for p in pts], float), [len(p) > 2 for p in pts], len(pts)
    t, out = (np.arange(n) / n)[:, None], []
    for i in range(N):
        a, b = P[i], P[(i + 1) % N]
        m1 = (b - a) if coin[i] else (b - P[i - 1]) / 2
        m2 = (b - a) if coin[(i + 1) % N] else (P[(i + 2) % N] - a) / 2
        d = np.hypot(*(b - a))      # une tangente pas plus longue que son segment : pas de boucle
        m1, m2 = (m * min(1, 1.4 * d / max(np.hypot(*m), 1e-6)) for m in (m1, m2))
        out.append((2 * t**3 - 3 * t**2 + 1) * a + (t**3 - 2 * t**2 + t) * m1 + (3 * t**2 - 2 * t**3) * b + (t**3 - t**2) * m2)
    return np.vstack(out)


def miroir(pts):
    return [(-p[0],) + tuple(p[1:]) for p in reversed(pts)]


def autour(droite):
    """La moitié droite d'une forme, puis son reflet."""
    return droite + miroir(droite)


def fort(nx, ny):
    """La force d'un trait selon le côté où il regarde : 1 à droite et en bas, dans l'ombre."""
    return np.clip((nx * .84 + ny * .54 + .3) / 1.15, 0, 1)


class Main:
    """Une feuille où l'on dessine : l'encre, et la couleur des cheveux. Les épaisseurs sont en unités de la planche."""

    def __init__(self, T, K, axe=0, graine=5):
        self.T, self.axe, self.ech, self.g = T, axe, K * 2, np.random.default_rng(graine)
        self.feuilles = [Image.new('L', (T.W * 2, T.H * 2), 0) for _ in range(2)]
        self.encre, self.cheveux = (ImageDraw.Draw(f) for f in self.feuilles)

    def place(self, pts):
        return [((x + self.axe - self.T.x) * self.ech, (y - self.T.y) * self.ech) for x, y in pts]

    def rendus(self):
        return [np.asarray(f.resize((self.T.W, self.T.H), Image.BOX), np.float32) / 255 for f in self.feuilles]

    def plein(self, forme):
        self.encre.polygon(self.place(courbe(forme)), fill=255)

    def papier(self, forme):
        """La peau : elle cache l'encre et la couleur de ce qui est derrière."""
        for d in (self.encre, self.cheveux):
            d.polygon(self.place(courbe(forme)), fill=0)

    def rond(self, x, y, r, clair=False):
        (X, Y), = self.place([(x, y)])
        r *= self.ech
        self.encre.ellipse([X - r, Y - r, X + r, Y + r], fill=0 if clair else 255)

    def trait(self, p, w, jeu=.16, ou=None, clair=False):
        """Un trait à main levée : la ligne, ses épaisseurs du début à la fin."""
        p, w = np.asarray(p, float), np.asarray(w, float)
        q, c = np.vstack([2 * p[:1] - p[1:2], p, 2 * p[-1:] - p[-2:-1]]), []
        for a, b, d, e in zip(q, q[1:], q[2:], q[3:]):
            m = max(3, int(np.hypot(*(d - b)) / .6))
            t = (np.arange(m) / m)[:, None]
            c.append(.5 * (2 * b + (d - a) * t + (2 * a - 5 * b + 4 * d - e) * t**2 + (3 * b - a - 3 * d + e) * t**3))
        c = np.vstack(c + [p[-1:]])
        t = np.linspace(0, len(w) - 1, len(c))
        i = np.minimum(t.astype(int), len(w) - 2)
        demi = (w[i] + (w[i + 1] - w[i]) * (1 - np.cos((t - i) * np.pi)) / 2) / 2
        pente = np.gradient(c, axis=0)
        n = np.c_[-pente[:, 1], pente[:, 0]] / np.maximum(np.hypot(*pente.T), 1e-6)[:, None]
        s, o, u = np.arange(len(c)) * .6, self.g.uniform(0, 6.28, 4), np.minimum(1, demi)
        b1 = jeu * (np.sin(s / 4.3 + o[0]) + .6 * np.sin(s / 1.9 + o[1]))
        b2 = jeu * (np.sin(s / 4.9 + o[2]) + .6 * np.sin(s / 2.1 + o[3]))
        bord = np.vstack([c + n * (demi + u * b1)[:, None], (c - n * (demi + u * b2)[:, None])[::-1]])
        (ou or self.encre).polygon(self.place(bord), fill=0 if clair else 255)

    def teinte(self, forme):
        """Une chevelure : sa couleur, bordée d'un trait plus fort à droite et en bas."""
        c = np.array(self.place(courbe(forme)))
        x, y = c.T
        sens = np.sign(np.dot(x, np.roll(y, -1)) - np.dot(y, np.roll(x, -1)))
        self.cheveux.polygon([tuple(v) for v in c], fill=255)
        self.encre.polygon([tuple(v) for v in c], fill=0)
        for a, b in zip(c, np.roll(c, -1, axis=0)):
            t, n = b - a, np.hypot(*(b - a))
            if n < 1e-6:
                continue
            r = (.85 + .95 * fort(sens * t[1] / n, -sens * t[0] / n)) * self.ech
            for k in range(max(1, int(n / 3))):
                X, Y = a + t * k * 3 / max(n, 3)
                self.encre.ellipse([X - r, Y - r, X + r, Y + r], fill=255)

    def meches(self, liste):
        """Des mèches : un creux d'encre, d'autant plus large qu'il est à droite, et à sa gauche un reflet."""
        for p, w in liste:
            p, w = np.asarray(p, float), np.asarray(w, float)
            x = p[:, 0].mean()
            self.trait(p, w * np.clip(.75 + (x + 10) / 48, .6, 2))
            if x < 26:
                self.trait(p + [-2.9, -1.6], w * np.clip(.95 - (x + 20) / 70, .35, 1), ou=self.cheveux, clair=True)

    def raser(self, p, w):
        """Un coup de tondeuse : la peau revient entre les cheveux."""
        for d in (self.cheveux, self.encre):
            self.trait(p, w, ou=d, clair=True)


# ---------------------------------------------------------------- Lui : une frange courte, une barbe

LUI_PEAU = autour([(0, 102), (30, 106), (48, 121), (54.5, 145), (55, 168), (53.6, 192), (51.6, 212), (47.5, 228.5), (37.5, 243.5), (22, 254), (8, 258)])
LUI_OREILLE = [(53, 169, 'c'), (59.5, 166), (65.5, 170.5), (66.5, 183), (63, 197), (58, 208.5), (52.5, 210, 'c')]
FRANGE = [(-51, 176, 'c'), (-56, 162), (-57.6, 144), (-55.4, 126), (-48, 111), (-34, 101), (-16, 97), (4, 96), (24, 98), (40, 104), (51.6, 116), (57.4, 134),
          (57.4, 152), (55.6, 164), (51, 176, 'c'), (48.8, 162), (46.8, 150, 'c'), (43.6, 141), (39.5, 138.6, 'c'), (38, 148.6, 'c'), (32, 144),
          (25.5, 137.6, 'c'), (23, 146.4, 'c'), (17, 142.4), (11.4, 137, 'c'), (9, 149.6, 'c'), (2, 144.4), (-4.6, 137, 'c'), (-7, 146, 'c'), (-13, 142.4),
          (-18.6, 137.4, 'c'), (-21, 148.4, 'c'), (-27.6, 144), (-33.4, 138.6, 'c'), (-36, 146.6, 'c'), (-41, 143.6), (-45, 144.4), (-46.8, 152, 'c'), (-48.8, 163)]
BARBE = [(-54.6, 178, 'c'), (-53.4, 196), (-51.6, 212), (-47.5, 229), (-37.5, 244.4), (-22, 255), (-7, 259.4), (7, 259.4), (22, 255), (37.5, 244.4), (47.5, 229),
         (51.6, 212), (53.4, 196), (54.6, 178, 'c'), (50, 192), (46.6, 205), (39, 214.6), (29, 217.4), (20, 215.6), (10, 212.4), (0, 214.4, 'c'), (-10, 212.4),
         (-20, 215.6), (-29, 217.4), (-39, 214.6), (-46.6, 205), (-50, 192)]
LEVRES = [(-19, 224.6, 'c'), (-11, 222.8), (-4, 221.8), (0, 222.8), (4, 221.8), (11, 222.6), (20.4, 222.4, 'c'), (15, 230), (7, 234.6), (0, 235.4), (-8, 234.4), (-14.6, 230.4)]


def lui_face(m):
    # L'ombre du menton sur le cou, puis la peau par-dessus.
    m.plein([(-37, 240, 'c'), (-22, 250), (0, 256), (22, 250), (38.5, 236, 'c'), (38.5, 262, 'c'), (29, 258), (18, 264), (2, 268), (-14, 264), (-27, 254)])
    for forme in (LUI_OREILLE, miroir(LUI_OREILLE), LUI_PEAU):
        m.papier(forme)
    m.teinte(FRANGE)
    m.plein([(47, 109), (56, 124), (58, 142), (56.6, 158), (51, 176, 'c'), (50.4, 160), (52, 144), (50.4, 126)])
    m.meches([([(-39, 139), (-42, 126), (-34, 112), (-18, 103)], [.3, 1.7, 2, .3]), ([(-27, 136), (-28, 123), (-18, 111), (0, 103)], [.3, 1.8, 2.2, .3]),
              ([(-12, 134.6), (-11, 121), (2, 110), (20, 104.6)], [.3, 1.8, 2.3, .3]), ([(4, 134.4), (7, 122), (20, 113), (36, 111)], [.3, 1.7, 2.1, .3]),
              ([(18, 134.6), (22, 124.6), (34, 119.6), (46, 122)], [.3, 1.5, 1.9, .3]), ([(32, 137), (37, 129), (46, 128.6), (52, 135)], [.3, 1.2, 1.4, .3])])
    for s in (-1, 1):      # les tempes rasées
        for x, h in ((55.2, 146), (52.6, 150), (50.4, 155)):
            m.raser([(s * x, 178), (s * (x + .6), 164), (s * (x + .4), h)], [1.7, 1.4, .2])
            m.trait([(s * (x - 1.3), 176), (s * (x - .7), 164), (s * (x - .9), h + 4)], [.9, .8, .2])
    m.trait([(61.5, 172.5), (62.4, 184), (58.6, 197)], [.6, 2.2, .5])
    m.trait([(-60.5, 172.5), (-61.8, 184), (-58.4, 196)], [.4, 1.6, .4])
    m.trait([(-53.6, 190), (-51.8, 212), (-47.5, 228.5), (-37.5, 243.5), (-22, 254), (-7, 258), (7, 258), (22, 254), (37.5, 243.5), (47.5, 228.5), (51.8, 212), (53.6, 190)],
            [.8, 4.4, 4.8, 5, 5.2, 5.6, 6, 6.6, 7, 7.2, 6.4, .8])
    # La barbe, et le sourire dedans.
    m.teinte(BARBE)
    m.plein([(54.6, 180, 'c'), (53.4, 196), (51.6, 212), (47.5, 229), (37.5, 244.4), (22, 255), (7, 259.4), (0, 259.6, 'c'), (12, 252), (26, 243), (37, 230), (44, 214), (49.6, 197)])
    m.papier(LEVRES)
    m.trait([(-19, 224.6), (-14.6, 230.4), (-8, 234.4), (0, 235.4), (7, 234.6), (15, 230), (20.4, 222.4)], [.6, 1.7, 2.4, 2.8, 2.8, 2.2, .6])
    m.trait([(-19, 224.4), (-11, 222.6), (-4, 221.6), (0, 222.6), (4, 221.6), (11, 222.4), (20.4, 222.2)], [.5, 1.4, 1.6, 1.4, 1.7, 1.5, .5])
    m.trait([(-19, 224.8), (-11, 227.6), (-4, 228.4), (1, 228.8), (8, 228.2), (14, 226.6), (20.6, 222.4)], [1.2, 2.4, 2.6, 2.3, 2.7, 2.6, 1.4])
    m.meches([([(-47, 212), (-43, 226), (-35, 238)], [.3, 1.5, .3]), ([(-39.6, 219), (-35, 231), (-27, 242)], [.3, 1.6, .3]),
              ([(-30, 222), (-26, 234), (-18, 246)], [.3, 1.6, .3]), ([(-14, 240), (-11, 248), (-6, 254)], [.3, 1.5, .3]), ([(-2, 241), (-1, 248), (1, 254)], [.3, 1.5, .3]),
              ([(10, 240), (10.4, 247), (9.6, 253)], [.3, 1.3, .3]), ([(24, 226), (24, 236), (20, 247)], [.3, 1.2, .3]), ([(-17, 218.4), (-9, 215.6), (-3, 217.4)], [.3, 1, .3])])
    # Le regard posé : la paupière couvre le haut de l'iris, les sourcils restent bas.
    for s, g in ((-1, 1.0), (1, 1.1)):
        m.trait([(s * 10, 168.6), (s * 20, 164.2), (s * 32, 163), (s * 43.5, 168.8)], [3.4 * g, 6.6 * g, 5.8 * g, .8])
        m.rond(s * 24.6, 179.2, 5.2)
        m.papier([(s * 11, 169.5, 'c'), (s * 38, 169.5, 'c'), (s * 38, 179.4, 'c'), (s * 31, 176.2), (s * 24, 175.4), (s * 17, 177), (s * 11, 181, 'c')])
        m.trait([(s * 12.2, 181.4), (s * 17.4, 177.2), (s * 24.6, 175.4), (s * 32.6, 177), (s * 38.4, 181)], [1.4, 3.4 * g, 4.4 * g, 4 * g, 1.2])
        m.rond(s * 24.6 - 1.6, 178.6, 1.3, clair=True)
        m.trait([(s * 17, 185), (s * 25, 186.6), (s * 33.4, 184.2)], [.3, 1.7, .4])
    m.trait([(6.4, 177), (6, 188), (9.2, 199), (10.4, 203.6)], [.4, 1.5, 2.3, 1])
    m.trait([(-10.6, 201), (-11.8, 205.2), (-8.4, 207.8), (-3, 208.4), (0, 210.2), (3.4, 208.6), (8.8, 208), (12.6, 205), (11.4, 200)],
            [.5, 1.9, 1.9, 2.2, 2.6, 2.4, 2.4, 2.3, .7])


LUI_DOS = autour([(0, 110), (40, 120), (53, 150), (53.6, 190), (50.6, 212), (46, 226), (38.4, 234, 'c'), (37.4, 238, 'c')])
LUI_OREILLE_DOS = [(53, 169, 'c'), (60, 166), (65.8, 170.5), (66.6, 184), (62.6, 198), (57.6, 208), (52, 210, 'c')]
LUI_CHEVEUX_DOS = [(4, 96), (24, 98), (40, 104), (51.6, 115), (57.6, 130), (57.4, 150), (55.4, 168), (51.4, 186), (46.6, 201), (37, 211), (20, 217.6), (0, 219.4),
                   (-20, 217.6), (-37, 211), (-46.6, 201), (-51.4, 186), (-55.4, 168), (-57.4, 150), (-57.6, 130), (-49.6, 113), (-35, 102), (-15, 97)]


def lui_dos(m):
    for forme in (LUI_OREILLE_DOS, miroir(LUI_OREILLE_DOS), LUI_DOS):
        m.papier(forme)
    m.teinte(LUI_CHEVEUX_DOS)
    m.plein([(49, 108), (59, 127), (57.4, 150), (55.4, 168), (51.4, 186), (46.6, 201), (48, 184), (51, 164), (52.4, 144), (51.6, 124)])
    # Le dégradé : les cheveux se fondent en traits vers la nuque.
    g = random.Random(7)
    for i in range(33):
        x = -49.6 + i * 3.1 + g.uniform(-.5, .5)
        bas, h = 222 - 10 * (abs(x) / 50)**2.2, g.uniform(13, 31)
        m.raser([(x * .965, bas + 3), (x * .985, bas - h * .5), (x, bas - h)], [g.uniform(1.7, 2.5), g.uniform(1.1, 1.7), .2])
        m.trait([(x * .965 + 1.6, bas - 1 - g.uniform(0, 4)), (x * .98 + 1.5, bas - h * .6), (x + 1.4, bas - h - g.uniform(4, 16))], [.9, 1.3, .2])
        if g.random() < .6:
            m.raser([(x * .965 + 1.5, bas + 3), (x * .97 + 1.5, bas - g.uniform(1.5, 7))], [1.9, .6])
    m.trait([(59.6, 172), (61, 184), (57.4, 197)], [.5, 2.4, .5])
    m.trait([(-59.4, 172), (-60.8, 184), (-57.4, 196)], [.4, 1.6, .4])
    m.trait([(52.6, 205), (50.4, 214), (46, 226), (38, 236)], [2, 4.6, 5, 3])
    m.trait([(-52.4, 205), (-50.4, 214), (-46, 226), (-38, 236)], [1.6, 3.4, 3.6, 2])
    # L'épi du sommet : les mèches en partent.
    m.meches([([(-3, 117), (-20, 112), (-37, 120), (-47, 137)], [.3, 1.9, 2.1, .3]), ([(-5, 121), (-21, 121), (-35, 132), (-43, 152)], [.3, 1.9, 2.2, .3]),
              ([(-6, 126), (-19, 130), (-29, 143), (-35, 164)], [.3, 1.9, 2.2, .3]), ([(-5, 131), (-13, 139), (-19, 154), (-23, 174)], [.3, 1.8, 2.1, .3]),
              ([(-1, 133), (-4, 146), (-6, 162), (-7, 180)], [.3, 1.7, 2, .3]), ([(3, 130), (7, 143), (9, 160), (10, 176)], [.3, 1.5, 1.7, .3]),
              ([(5, 125), (15, 133), (22, 148), (26, 166)], [.3, 1.5, 1.7, .3]), ([(5, 119), (19, 121), (31, 133), (38, 151)], [.3, 1.5, 1.7, .3]),
              ([(2, 114), (18, 109), (34, 114), (46, 129)], [.3, 1.4, 1.6, .3]), ([(-6, 113), (2, 104.6), (18, 101), (34, 104)], [.3, 1.4, 1.6, .3])])
    nuque(m, 238, [(26, 14), (37.6, 23)], [.5, 2.4, 3.2, .8], [(13, -12), (15.6, -3), (14, 5)])


# ---------------------------------------------------------------- Elle : un chignon haut

ELLE_PEAU = autour([(0, 78), (26, 83), (44, 99), (52, 124), (53.6, 150), (52.4, 176), (47.4, 199), (37.6, 219.4), (24, 234.6), (12, 242), (4, 244)])
ELLE_OREILLE = [(52, 153, 'c'), (57, 150.6), (61.6, 154.6), (62, 166), (59, 177.6), (54.6, 186), (50.4, 186.6, 'c')]
CALOTTE = [(-51, 160, 'c'), (-55.6, 143), (-56.4, 122), (-51.6, 100), (-41, 82), (-25, 70.6), (0, 66), (25, 70.6), (41, 82), (51.6, 100), (56.4, 122), (55.6, 143),
           (51, 160, 'c'), (48.6, 142), (44.6, 124), (36, 109), (23, 99.4), (9, 96, 'c'), (-8, 98), (-24, 103.4), (-37, 113), (-45.4, 127), (-48.8, 143)]
CHIGNON = [(-20, 72), (-31, 60), (-34.4, 46), (-31, 31.6), (-21.6, 20.4), (-8, 14), (6, 13), (20, 17.6), (30.6, 28), (35, 42), (32.6, 57), (22, 71), (0, 78)]


def chignon(m):
    m.teinte(CHIGNON)
    m.plein([(27, 24), (35, 41), (32.6, 57), (21, 71), (6, 77.4), (17, 68), (26, 56), (29.6, 42)])
    m.meches([([(-25, 62), (-29, 47), (-23, 31), (-8, 21.6), (10, 20.4), (23, 28)], [.3, 1.9, 2.3, 2.1, 1.8, .3]),
              ([(-16, 64), (-20.6, 49), (-14, 35), (1, 28.4), (16, 32), (23.6, 44)], [.3, 1.8, 2.3, 2.1, 1.8, .3]),
              ([(-6, 63), (-10.6, 51), (-3, 41), (8, 38.6), (16, 46), (13, 57)], [.3, 1.6, 2.1, 1.8, 1.6, .3]),
              ([(5, 62), (1, 55), (4, 48.6), (9, 50)], [.3, 1.3, 1.5, .3]), ([(18, 64), (27, 54), (28.6, 42)], [.3, 1.5, .3])])


def elle_face(m):
    m.plein([(-33, 226, 'c'), (-20, 236), (0, 243), (20, 236), (34, 222, 'c'), (34, 250, 'c'), (25, 245), (15, 251), (2, 254.6), (-12, 251), (-24, 241)])
    chignon(m)
    for forme in (ELLE_OREILLE, miroir(ELLE_OREILLE), ELLE_PEAU):
        m.papier(forme)
    m.teinte(CALOTTE)
    m.plein([(38, 80), (51, 98), (57, 121), (56, 143), (51, 160, 'c'), (50.6, 143), (51, 124), (46.4, 104)])
    m.meches([([(-47, 128), (-46, 106), (-34, 86), (-15, 73)], [.3, 1.6, 1.9, .3]), ([(-39, 113.6), (-34, 97), (-22, 83), (-7, 72.6)], [.3, 1.7, 2, .3]),
              ([(-25, 103), (-19, 91), (-10, 81), (-1, 72)], [.3, 1.6, 1.9, .3]), ([(-10, 98), (-6, 88), (0, 79), (4, 72)], [.3, 1.4, 1.6, .3]),
              ([(9, 95.4), (10, 86), (9, 78), (8, 72)], [.3, 1.3, 1.5, .3]), ([(22, 99), (20, 88), (15, 79), (11, 72)], [.3, 1.4, 1.6, .3]),
              ([(35, 108.4), (31, 94), (23, 82), (14, 73)], [.3, 1.4, 1.6, .3]), ([(44.6, 124), (42, 105), (33, 88), (20, 75)], [.3, 1.2, 1.4, .3])])
    # Une mèche s'échappe à chaque tempe.
    m.trait([(-46.6, 126), (-52, 146), (-50.4, 166), (-54.6, 184)], [1.6, 2, 1.5, .3])
    m.trait([(46, 124), (52.4, 142), (50, 160), (53.4, 176)], [1.4, 2, 1.4, .3])
    m.trait([(57.6, 156), (58.2, 166), (55, 177)], [.5, 1.8, .4])
    m.trait([(-56.8, 156), (-57.6, 166), (-54.8, 176.4)], [.4, 1.4, .4])
    for n, (b, l) in enumerate(((50.4, 9), (48.6, 12), (46, 13.5), (42.6, 13.5), (38.4, 12.5), (33.2, 11), (27, 8))):      # l'ombre de la joue
        y = 188 + n * 5.6
        m.trait([(b, y), (b - l * .5, y + 2.2), (b - l, y + 5.4)], [2.4, 1.7, .3])
    m.trait([(-52.6, 172), (-47.4, 199), (-37.6, 219.4), (-24, 234.6), (-12, 242), (-4, 244.2), (4, 244.2), (12, 242), (24, 234.6), (37.6, 219.4), (47.4, 199), (52.6, 172)],
            [.8, 4, 4.4, 4.6, 5, 5.2, 5.4, 5.8, 6.4, 6.6, 5.8, .8])
    for s, g in ((-1, 1.0), (1, 1.08)):
        m.trait([(s * 10, 151.4), (s * 21, 145.6), (s * 33, 144.2), (s * 46, 150.6)], [2.4 * g, 4.3 * g, 3.4 * g, .5])
        m.rond(s * 25, 164.6, 5.8)
        m.papier([(s * 10, 154, 'c'), (s * 41, 154, 'c'), (s * 41, 160, 'c'), (s * 33, 159.4), (s * 25, 159.2), (s * 17, 161.4), (s * 10, 167, 'c')])
        m.trait([(s * 11, 167.4), (s * 17, 161.8), (s * 25.4, 159), (s * 34, 160.2), (s * 40, 162.6), (s * 46.4, 157)], [1.2, 3.4 * g, 4.6 * g, 4.4 * g, 3 * g, .3])
        m.trait([(s * 36.6, 159.6), (s * 42, 154)], [1.8, .3])
        m.rond(s * 25 - 1.8, 163.4, 1.5, clair=True)
        m.trait([(s * 16.6, 171.2), (s * 25, 173.2), (s * 34, 170)], [.3, 1.5, .5])
    m.trait([(5, 172), (5.4, 183), (8, 191)], [.2, 1.1, .5])
    m.trait([(-7.6, 194.4), (-4, 197), (0, 198.4), (4.2, 197), (8.4, 193.8)], [.7, 1.7, 2.3, 1.9, .8])
    # Un léger sourire.
    m.plein([(-19.6, 210.4, 'c'), (-11, 208.6), (-4.4, 206), (0, 208), (4.4, 206), (11, 208.4), (20.6, 208.8, 'c'), (11, 213.4), (0, 214.8), (-10, 213.8)])
    m.trait([(-14.6, 215), (-8, 221), (0, 222.8), (8.4, 221), (15.4, 214.4)], [.5, 2.4, 3.4, 2.8, .6])
    m.trait([(-21.6, 206.8), (-23, 209.8), (-22, 212.6)], [.3, 1.4, .3])
    m.trait([(22.6, 205), (24.4, 208.2), (23.4, 211.4)], [.3, 1.7, .3])


ELLE_DOS = autour([(0, 90), (40, 100), (52, 140), (51.6, 176), (47, 199), (40, 214), (34.8, 224, 'c'), (33.8, 232, 'c')])
ELLE_OREILLE_DOS = [(52, 153, 'c'), (57.4, 150.6), (62, 154.6), (62.4, 166), (59, 177.6), (54.6, 186), (50.4, 186.6, 'c')]
ELLE_CHEVEUX_DOS = [(0, 65), (25, 69.6), (42, 81.6), (52.4, 100), (57, 122), (56.2, 144), (52.6, 166), (46.6, 184), (38, 199.6), (25, 210), (11, 214.6), (0, 212.6, 'c'),
                    (-11, 214.6), (-25, 210), (-38, 199.6), (-46.6, 184), (-52.6, 166), (-56.2, 144), (-57, 122), (-52.4, 100), (-42, 81.6), (-25, 69.6)]


def elle_dos(m):
    for forme in (ELLE_OREILLE_DOS, miroir(ELLE_OREILLE_DOS), ELLE_DOS):
        m.papier(forme)
    m.teinte(ELLE_CHEVEUX_DOS)
    m.plein([(44, 84), (55, 108), (57, 130), (55.4, 150), (52.6, 166), (46.6, 184), (38, 199.6), (25, 210), (11, 214.6), (22, 206), (35, 192), (44, 174), (49.6, 154), (51.6, 130), (49.6, 106)])
    # Les cheveux montent de la nuque vers l'attache : le bas d'une mèche, et là où elle va.
    for x, y, a, b, g in ((-54, 142, -47, 104, 1.9), (-50, 166, -37, 116, 2.1), (-43.6, 184, -27.6, 124, 2.2), (-34, 199, -19, 132, 2.2), (-22, 208.6, -11, 138, 2.1),
                          (-10, 211.6, -3.6, 142, 2), (4, 211, 2.4, 142, 1.7), (15, 210, 8.6, 138, 1.7), (27, 204.6, 16, 132, 1.7), (37.6, 195, 24.6, 124, 1.6),
                          (46, 180, 34, 116, 1.5), (51.4, 160, 43, 106, 1.4)):
        m.meches([([(x, y), ((x * 2 + a) / 3 - (3 if x < 0 else -3), (y * 2 + b) / 3), ((x + a * 2) / 3, (y + b * 2) / 3 - 4), (a * .55, b - 26)], [.3, g, g, .3])])
    for p in ([(-9, 212), (-10.6, 220), (-7, 228)], [(8, 212), (11, 221), (9.6, 229)], [(24, 208), (27.6, 216), (26.4, 223)]):      # trois cheveux fins
        m.trait(p, [1.6, 1.3, .3])
    m.trait([(57.4, 156), (58.4, 166), (55, 177)], [.5, 1.9, .4])
    m.trait([(-56.8, 156), (-57.8, 166), (-54.8, 176.4)], [.4, 1.4, .4])
    m.trait([(50.6, 184), (47, 199), (40, 214), (34, 225)], [1.6, 4, 4.6, 2.6])
    m.trait([(-50.6, 184), (-47, 199), (-40, 214), (-34, 225)], [1.2, 3, 3.4, 1.8])
    nuque(m, 252, [(30, 14.6), (46, 23), (60, 28.6), (88, 39)], [.5, 2.2, 3, 2.8, 2, .4], [(12, -27), (15, -14), (21, 3)])
    m.trait([(-26, 70), (-13, 81), (1, 84), (15, 81), (28, 69)], [1, 3.6, 4.6, 4.4, 1])
    chignon(m)


# ---------------------------------------------------------------- Le cou, de dos

def nuque(m, y, trapeze, epais, cou):
    """La colonne qui sort des cheveux, le haut des trapèzes et les deux tendons du cou ; `y` : la hauteur des trapèzes, d'où partent les points."""
    m.trait([(0, y - 15), (0, y - 2), (.2, y + 17)], [.3, 2.1, 3])
    for s, g in ((-1, .8), (1, 1.15)):
        m.trait([(s * 3, y + 4), (s * 14, y + 7.4)] + [(s * a, y + b) for a, b in trapeze], [e * g for e in epais])
        m.trait([(s * a, y + b) for a, b in cou], [.3, 1.9 * g, .4])


def gomme(l, y):
    """Ce que la planche dessinait sous la tête, au-dessus des trapèzes."""
    droite = [(0, y + 13, 'c'), (5, y + 13, 'c'), (5, y + 8.6, 'c'), (16, y + 13), (l - 7, y + 22), (l + .4, y + 24, 'c'), (l, y - 40, 'c')]
    return droite + miroir(droite)


ATTACHE = [(24, 260, 'c'), (44, 262), (63, 270, 'c'), (66, 282, 'c'), (52, 287), (36, 280), (24, 274, 'c')]      # le bas de son cou, sur l'épaule


def tete(sexe, vue):
    if sexe == 'homme' and vue == 'face':
        return Tete(364.5, 243, 37.5, [LUI_PEAU, LUI_OREILLE, miroir(LUI_OREILLE), FRANGE, BARBE], [], lui_face)
    if sexe == 'homme':
        return Tete(1083.5, 243, 37.5, [LUI_DOS, LUI_OREILLE_DOS, miroir(LUI_OREILLE_DOS), LUI_CHEVEUX_DOS], [gomme(36.6, 238)], lui_dos)
    if vue == 'face':
        return Tete(320.5, 241, 34, [ELLE_PEAU, ELLE_OREILLE, miroir(ELLE_OREILLE), CALOTTE, CHIGNON], [], elle_face)
    return Tete(1143, 241, 34, [ELLE_DOS, ELLE_OREILLE_DOS, miroir(ELLE_OREILLE_DOS), ELLE_CHEVEUX_DOS, CHIGNON], [gomme(32, 252), ATTACHE, miroir(ATTACHE)], elle_dos)
