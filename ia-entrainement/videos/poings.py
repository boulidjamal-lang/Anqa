# Les poings, dessinés par formule à l'encre : quatre doigts refermés sur la barre, le pouce par-dessus. Ils remplacent la main du modèle, trop petite dans son
# image pour être juste : la même main partout, au bon endroit, qui tient vraiment ce que l'exercice lui fait tenir.
import math, numpy as np, skia
from exos import unit
BLANC = (253, 251, 247)
# le poing autour d'une barre, dans son repère : (vers les doigts, vers le pouce, vers la paume), en mètres depuis le poignet
RAYONS = (.0108, .0112, .0106, .0092)      # de l'index à l'auriculaire
DOIGT_Y = (.031, .0105, -.0098, -.0285)
def _doigt(i):
    y, r = DOIGT_Y[i], RAYONS[i]; k = (1., 1.03, 1., .92)[i]
    return [np.array(p) for p in ((.082 * k, y * .96, -.004), (.103 * k, y, .026), (.092 * k, y, .053), (.066 * k, y * .98, .056))], r
PAUME = [((.004, .006, -.002), (.070, .029, -.006), .0150), ((.004, .002, -.002), (.076, .010, -.007), .0150), ((.004, -.004, -.002), (.074, -.010, -.006), .0145), ((.004, -.008, -.001), (.066, -.027, -.003), .0140), ((.012, -.016, .004), (.052, -.029, .008), .0135)]
RACCORD = .046      # où nos mains commencent, avant le poignet : là, elles se fondent dans l'avant-bras dessiné
POUCE = [np.array(p) for p in ((.014, .016, .008), (.044, .037, .026), (.074, .032, .056), (.086, .010, .0665))]; R_POUCE = (.0150, .0118, .0105)

def dessiner(t, po, prise, bras, taille=1., bords=None, tenu=None, poignet=None):
    """t : le calque (materiel.Toile) ; po : le poignet ; prise : (centre, vers le pouce, vers les doigts, vers la paume) ; bras : la direction de l'avant-bras, du coude au poignet, en pixels ;
    bords : les deux bords de l'avant-bras déjà dessiné, en pixels, et l'épaisseur de leur trait, là où la main se raccorde ; tenu : (rayon, couleur) de la barre qu'il serre.
    La barre passe DANS la main : par-dessus la paume, sous les doigts ; chaque doigt est un anneau autour d'elle, dessiné du plus loin au plus proche le long de la barre."""
    g, l, a, n = prise; k = taille; W = lambda p: po + k * (a * p[0] + l * p[1] + n * p[2]); px = lambda p: np.asarray(t.pt(W(p)), float); prof = lambda p: t.prof(W(p)); m = t.m * k; e = t.e * 1.02; c = t.c
    lum = np.array([-.34, -.30]) * e      # l'ombre : le trait plus gras en bas à droite, comme sur le corps
    def trace(P, dec=(0, 0)):
        q = skia.Path(); q.moveTo(*(P[0] + dec)); [q.lineTo(*(x + dec)) for x in P[1:]]; return q
    def capsules(L, w, col, dec=(0, 0)):
        for P, r in L: x = t.trait(1, col); x.setStrokeWidth(2 * (r * m + w)); c.drawPath(trace(P, dec), x)
    def plume(P, w):
        """Un trait d'encre qui s'affine aux deux bouts, comme à la plume. P : trois points d'une courbe ; w : sa largeur au milieu, en traits."""
        q = np.linspace(0, 1, 13)[:, None]; X = (1 - q) ** 2 * P[0] + 2 * q * (1 - q) * P[1] + q * q * P[2]; d = np.gradient(X, axis=0); d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-6); N = np.stack([-d[:, 1], d[:, 0]], 1) * (np.sin(np.pi * np.clip(q, .02, .98)) ** .8 * w * e * .5)
        c.drawPath(t.chemin([tuple(map(float, z)) for z in np.concatenate([X + N, (X - N)[::-1]])]), t.plein((23, 18, 31)))
    # --- la paume et le poignet, d'un seul tenant : le poignet part des bords de l'avant-bras et s'ouvre vers la paume
    P0 = np.asarray(t.pt(po), float); D0 = P0 if poignet is None else np.asarray(poignet, float); u = bras / max(np.linalg.norm(bras), 1e-6); v = np.array([-u[1], u[0]]); w0 = .0255 * m; o = D0 - u * RACCORD * m
    (b0, g0), (b1, g1) = bords if bords is not None else ((o - v * (w0 + e), e), (o + v * (w0 + e), e))      # le bord du dehors, et l'épaisseur du trait
    pal = [([px(p), px(q)], r) for p, q, r in PAUME]; mc = [([px(POUCE[0]), px(POUCE[1])], R_POUCE[0])]
    h = px((.034, 0, 0)) - P0; lh = float(np.linalg.norm(h)); h = h / max(lh, 1e-6) if lh > .012 * m else u; w = np.array([-h[1], h[0]]); C = np.array([px((.034, y, z)) for y in (.020, -.019) for z in (.010, -.012)]); s = (C - P0) @ w; k0 = P0 + h * max(lh, .012 * m); e0, e1 = k0 + w * (s.min() - .0055 * m), k0 + w * (s.max() + .0055 * m)
    def bord(x, y, p, r):      # de l'avant-bras à la paume, par le creux du poignet
        q = np.linspace(0, 1, 15)[:, None]; return (1 - q) ** 3 * x + 3 * q * (1 - q) ** 2 * (x + u * .022 * m) + 3 * q * q * (1 - q) * (p + v * r) + q ** 3 * y
    lp = .0215 * m; pw = P0 - u * .004 * m; dehors = np.concatenate([bord(b0, e0 - w * e, pw, -lp - e), bord(b1, e1 + w * e, pw, lp + e)[::-1]]); dedans = np.concatenate([bord(b0 + v * g0, e0, pw, -lp), bord(b1 - v * g1, e1, pw, lp)[::-1]]); noir, blanc = (t.chemin([tuple(map(float, z)) for z in x]) for x in (dehors, dedans))
    def paume():
        c.save(); demi = skia.Path(); far = .8 * m; Q = [o - v * far, o + v * far, o + v * far + u * far, o - v * far + u * far]; demi.moveTo(*Q[0]); [demi.lineTo(*x) for x in Q[1:]]; demi.close(); c.clipPath(demi, skia.ClipOp.kIntersect, True)      # pas de trait en travers du poignet
        c.drawPath(noir, t.plein((23, 18, 31))); capsules(pal + mc, e, (23, 18, 31)); c.drawPath(blanc, t.plein(BLANC)); capsules(pal + mc, 0, BLANC, lum * .5); c.drawPath(blanc, t.plein(BLANC)); c.restore()
        dl = np.linalg.norm(b1 - b0) / 2; [plume([o + v * y * dl + u * .002 * m, P0 - u * .024 * m + v * y * dl * .9, P0 - u * (.004 + .006 * abs(y)) * m + v * y * .017 * m], .8) for y in (-.45, -.05, .36)]      # les tendons de l'avant-bras s'arrêtent au poignet
    dos = t.prof(po + n * .1) < t.prof(po)      # vue du dos de la main
    def tendons():
        for i in range(4):
            y = DOIGT_Y[i]; plume([px((.022 + .004 * i, y * .50, -.018)), px((.046, y * .78, -.020)), px((.068, y * .93, -.019))], .85)
    def plis():
        plume([px((.004, .010, .014)), px((.030, .004, .020)), px((.054, .020, .020))], 1.05); plume([px((.010, .020, .016)), px((.022, .026, .020)), px((.036, .036, .022))], .7)
        [plume([px((.016 + .010 * k, -.024, .012)), px((.024 + .010 * k, -.019, .014)), px((.033 + .010 * k, -.017, .014))], .55) for k in (0, 1, 2)]
    ce = np.array([.076, 0, .030]); fente = 1 if prof(ce + (0, .05, 0)) > prof(ce - (0, .05, 0)) else -1      # de quel côté la barre vient vers l'œil
    axial = abs(prof(ce + (0, .05, 0)) - prof(ce - (0, .05, 0))) / (.1 * k) > .80
    def barre(y0, y1):
        if tenu is None: return
        r, col = tenu[:2]; A, B = px(ce + (0, min(y0, y1), 0)), px(ce + (0, max(y0, y1), 0)); d = B - A; L = np.linalg.norm(d)
        if L < .5: return
        d /= L; N = np.array([-d[1], d[0]]); N = N if N[1] < 0 or (N[1] == 0 and N[0] < 0) else -N; w = max(r * t.m, 1.2); A, B = A - d * .6, B + d * .6; q = skia.Path(); q.moveTo(*A); q.lineTo(*B)
        for ep, c_, dec in ((2 * w + 2 * t.e, (23, 18, 31), 0), (2 * w, col, 0)) + (((max(w * .34, 1.), tuple(min(255, z + (255 - z) * .62) for z in col), .38), (max(w * .24, .9), tuple(z * .72 for z in col), -.62)) if w > 3.2 else ()):
            x = t.trait(1, c_); x.setStrokeWidth(ep); x.setStrokeCap(skia.Paint.kButt_Cap); q = skia.Path(); q.moveTo(*(A + N * w * dec)); q.lineTo(*(B + N * w * dec)); c.drawPath(q, x)
    # --- un doigt : la première phalange, puis le bout replié par-dessus la barre
    def phal(A, r):
        P = [px(x) for x in A]; capsules([(P, r)], e, (23, 18, 31)); capsules([(P, r)], 0, BLANC, lum)
    def bout(A, r):
        phal(A, r); q = px(A[1]); d = q - px(A[0]); L = np.linalg.norm(d)
        if L > r * m * .5: d /= L; N = np.array([-d[1], d[0]]); plume([q - N * r * m * .62, q + d * r * m * .30, q + N * r * m * .62], .62)      # le pli de l'articulation
    def pouce():
        P = [px(x) for x in POUCE[1:]]; capsules([(P[:2], R_POUCE[1]), (P[1:], R_POUCE[2])], e, (23, 18, 31)); capsules([(P[:2], R_POUCE[1]), (P[1:], R_POUCE[2])], 0, BLANC, lum); d = P[2] - P[1]; L = max(np.linalg.norm(d), 1e-6)
        if L > .008 * m: d /= L; N = np.array([-d[1], d[0]]); plume([P[1] - N * .0075 * m, P[1] + d * .004 * m, P[1] + N * .0075 * m], .62)
    loin, pres = (-.066 * fente, .066 * fente)
    if not dos: paume(); plis()
    else: pouce()
    barre(loin, -.040 * fente)
    for i in sorted(range(4), key=lambda i: DOIGT_Y[i] * fente):
        D, r = _doigt(i); r *= (1., 1., .98, .94)[i]; y = DOIGT_Y[i]; M_ = [(prof((D[0] + D[1]) / 2), lambda: phal((D[0], D[1]), r)), (prof((D[1] + D[2] + D[3]) / 3), lambda: bout((D[1], D[2], D[3]), r))]; M_.sort(key=lambda z: z[0]); M_[0][1](); barre(y - .0108, y + .0108); M_[1][1]()
    if dos and not axial: barre(.040 * fente, pres); paume(); tendons()
    else:
        if dos: paume(); tendons()
        elif fente < 0 or not axial: pouce()
        barre(.0405 * fente if dos or fente < 0 else .050, pres)
        if not dos and fente > 0 and axial: pouce(); barre(.050, pres)
    return noir, blanc

def _corps_sans(t, i):
    """Les morceaux du corps autres que le bras de cette main : (a, b, za, zb, rayon) en pixels et mètres."""
    return [x[:5] for k, x in enumerate(t.corps) if not (len(t.corps) == 14 and k in (5 + 5 * i, 6 + 5 * i))]
def tenus(p, mat, q, E, pres):
    """Ce que chaque poing serre : (rayon, couleur, centre, axe) de la barre ou de la poignée qui passe dedans, ou None."""
    import materiel as mt
    r = mt.Releve(); mat(r, r, r, p, q, dict(E)); R = [None, None]
    for i in (0, 1):
        g, l, a, n = p.prise[i]; B = []
        for (P, Q, ray), col in zip(r.tubes, r.couleurs):
            L = float(np.linalg.norm(Q - P))
            if ray > .031 or L < .04: continue
            w = (Q - P) / L; z = min(L, max(0., float((g - P) @ w))); d = float(np.linalg.norm(g - P - w * z))
            if d < .030 and abs(float(w @ l)) > .80: B.append((d, ray, col, P + w * z, w if w @ l > 0 else -w))
        if B: R[i] = min(B, key=lambda z: z[0])[1:]
    return R
def remplacer(rgb, al, p, dec, droite, haut, tm, tenu=(None, None)):
    """Efface les mains du modèle et dessine les nôtres. tm : le calque de devant, qui connaît le corps. -> couleur, opacité, les mains derrière le corps, celles devant."""
    import materiel as mt
    H, L = al.shape; m = tm.m; TF, TM = (mt.Toile(L, H, tm.pt, tm.prof, m, tm.t) for _ in range(2)); al = al.copy()
    for i in sorted((0, 1), key=lambda i: tm.prof(p.prise[i][0])):
        if getattr(p, "plates", (False, False))[i]: continue
        o = droite * dec[i, 0] + haut * dec[i, 1]; po, co = p.J[4 + 3 * i] + o, p.J[3 + 3 * i] + o * .4; g, l, a, n = p.prise[i]; prise = (g + o, l, a, n); P0, C0, G0 = (np.asarray(tm.pt(x), float) for x in (po, co, g + o)); u = P0 - C0; lu = float(np.linalg.norm(u)); u = u / max(lu, 1e-6); v = np.array([-u[1], u[0]])
        if not (-.1 * m < P0[0] < L + .1 * m and -.1 * m < P0[1] < H + .1 * m): continue
        cache = tm.cache(g + o); bords = None
        if lu > .08 * m:      # l'avant-bras se voit de côté : où sont ses deux bords, juste avant le poignet
            c = P0 - u * RACCORD * m; k = np.arange(-int(.07 * m), int(.07 * m) + 1); X = c[None] + v[None] * k[:, None]; xi, yi = X[:, 0].round().astype(int), X[:, 1].round().astype(int); ok = (xi >= 0) & (yi >= 0) & (xi < L) & (yi < H); val = np.zeros(len(k)); val[ok] = al[yi[ok], xi[ok]]; pl = val > .5; j = int(len(k) // 2)
            if not pl[j]: w = np.where(pl)[0]; j = int(w[np.abs(w - j).argmin()]) if len(w) and np.abs(w - j).min() < .03 * m else -1
            if j >= 0:
                j0 = j1 = j
                while j0 > 0 and pl[j0 - 1]: j0 -= 1
                while j1 < len(k) - 1 and pl[j1 + 1]: j1 += 1
                if .034 * m < j1 - j0 < .090 * m and j0 > 0 and j1 < len(k) - 1:
                    nuit = np.full(len(k), 255.); nuit[ok] = rgb[yi[ok], xi[ok]].mean(-1); n0 = n1 = 0      # l'épaisseur du trait de chaque bord : plus gras du côté de l'ombre
                    while n0 < .016 * m and nuit[j0 + n0] < 120: n0 += 1
                    while n1 < .016 * m and nuit[j1 - n1] < 120: n1 += 1
                    bords = ((c + v * (k[j0] - .5), max(n0, 1.)), (c + v * (k[j1] + .5), max(n1, 1.)))
        if not cache:      # sa main à lui s'en va : tout ce qui dépasse du poignet et tient à la main, sans toucher au reste du corps
            R = int(.125 * m); x0, y0, x1, y1 = max(0, int(G0[0]) - R), max(0, int(G0[1]) - R), min(L, int(G0[0]) + R), min(H, int(G0[1]) + R)
            if x1 - x0 > 4 and y1 - y0 > 4:
                import cv2; yy, xx = np.mgrid[y0:y1, x0:x1].astype(np.float32); s = (xx - P0[0]) * u[0] + (yy - P0[1]) * u[1]; dehors = (s > -(RACCORD - .010) * m) if lu > .08 * m else np.hypot(xx - P0[0], yy - P0[1]) > .02 * m
                z = al[y0:y1, x0:x1]; main = np.zeros(z.shape, np.uint8); Q = np.array([np.asarray(tm.pt(w + o), float) for w in p.M[i]]) - (x0, y0); [cv2.line(main, tuple(int(w) for w in Q[a_]), tuple(int(w) for w in Q[b_]), 255, max(2, int(.050 * m))) for a_, b_ in ((0, 1), (1, 2), (2, 3), (3, 4), (0, 5), (5, 6), (6, 7), (7, 8), (0, 9), (9, 10), (10, 11), (11, 12), (0, 13), (13, 14), (14, 15), (15, 16), (0, 17), (17, 18), (18, 19), (19, 20))]
                corps = np.zeros(z.shape, bool); dur = np.zeros(z.shape, bool)
                for a_, b_, za, zb, r in _corps_sans(tm, i): d = b_ - a_; k_ = np.clip(((xx - a_[0]) * d[0] + (yy - a_[1]) * d[1]) / max(float(d @ d), 1e-6), 0, 1); h_ = np.hypot(xx - a_[0] - k_ * d[0], yy - a_[1] - k_ * d[1]); corps |= h_ < (r + .030) * m; dur |= h_ < (r + .004) * m
                garde = np.zeros(z.shape, bool); loin = np.hypot(xx - G0[0], yy - G0[1]) > .112 * m
                for libre in ((z > .04) & dehors, (z > .04) & dehors & ~corps):      # la main seule sur le fond : elle part en entier ; collée au corps : seulement elle
                    nb, et = cv2.connectedComponents(libre.astype(np.uint8)); reste = False
                    for k_ in np.unique(et[(main > 0) & (et > 0) & ~garde]):
                        c_ = et == k_
                        if not (c_ & loin).any(): garde |= c_
                        else: reste = True
                    if not reste: break
                garde |= (main > 0) & dehors & ~dur
                garde = cv2.dilate(garde.astype(np.uint8), np.ones((9, 9), np.uint8)) > 0; garde &= dehors & ~dur
                al[y0:y1, x0:x1] = np.where(garde, 0, z)
        if tenu[i] is not None:      # la main se cale sur ce qu'elle tient : le même axe, le même centre
            _, _, g1, l1 = tenu[i]; a1 = unit(a - (a @ l1) * l1); n1 = np.cross(l1, a1); n1 = n1 if n1 @ n > 0 else -n1; po = g1 - (a1 * .076 + n1 * .030); prise = (g1, l1, a1, n1)
        T = mt.Toile(L, H, tm.pt, tm.prof, m, tm.t); noir, blanc = dessiner(T, po, prise, u if lu > 1e-3 else np.array([0., -1.]), bords=bords, tenu=tenu[i], poignet=P0)
        if lu > .08 * m:      # l'intérieur se fond dans l'avant-bras ; le contour, lui, repart net de ses deux bords
            q0, q1 = P0 - u * RACCORD * m, P0 - u * (RACCORD - .016) * m; ombre = skia.GradientShader.MakeLinear([skia.Point(*q0), skia.Point(*q1)], [skia.Color(0, 0, 0, 0), skia.Color(0, 0, 0, 255)]); T.c.drawPaint(skia.Paint(Shader=ombre, BlendMode=skia.BlendMode.kDstIn))
            far = .8 * m; Q = [q0 - v * far, q0 + v * far, q1 + v * far, q1 - v * far]; T.c.save(); T.c.clipPath(T.chemin([tuple(map(float, z)) for z in Q]), skia.ClipOp.kIntersect, True); T.c.clipPath(blanc, skia.ClipOp.kDifference, True); T.c.drawPath(noir, T.plein((23, 18, 31))); T.c.restore()
            if not cache:      # hors de ce contour, plus rien de son poignet à lui
                import cv2; Z = mt.Toile(L, H, tm.pt, tm.prof, m, tm.t); Z.c.drawPath(noir, Z.plein((0, 0, 0))); Z = Z.image()[..., 3]; yy, xx = np.mgrid[y0:y1, x0:x1].astype(np.float32); s = (xx - P0[0]) * u[0] + (yy - P0[1]) * u[1]; t_ = np.abs((xx - P0[0]) * v[0] + (yy - P0[1]) * v[1]); al[y0:y1, x0:x1] = np.where((s > -(RACCORD - .002) * m) & (s < .01 * m) & (t_ < .045 * m) & (Z[y0:y1, x0:x1] < 40) & ~dur, 0, al[y0:y1, x0:x1])
        (TF if cache else TM).c.drawImage(T.s.makeImageSnapshot(), 0, 0)
    return rgb, al, TF.image().astype(np.float32), TM.image().astype(np.float32)
