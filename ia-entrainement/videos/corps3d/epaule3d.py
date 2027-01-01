"""L'épaule élastique. Chaque muscle reste accroché à ses attaches : le tronc (sternum, côtes, colonne), l'omoplate qui pivote avec le bras, et l'humérus.
Entre les attaches, la chair garde localement sa forme (solide élastique, « as rigid as possible ») au lieu de suivre deux os à moitié."""
import math, numpy as np
from mathutils import Vector as V, Matrix
from mathutils.bvhtree import BVHTree
from scipy.sparse import coo_matrix, csr_matrix, diags
from scipy.sparse.linalg import splu
from scipy.spatial import cKDTree
def pas(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def rigide(M1, M0): return M1 @ M0.inverted()
def bouge(M, P): M = np.array(M); return P @ M[:3, :3].T + M[:3, 3]
class Epaules:
    """X : la peau au repos sans relief (points fins ; les n0 premiers sont ceux du maillage grossier)"""
    ITER = 9
    def __init__(s, X, lab, noms, rig, moy, corps):
        z = np.load("grossier.npz"); s.n0 = n0 = int(z["n0"]); T = z["tri"]; s.rig = rig; C = X[:n0]; s.C = C; s.moy = moy; C0 = z["c0"].astype(float); ar0 = cKDTree(C0)
        def place(p): d, j = ar0.query(p, k=24); w = np.exp(-(d / max(d[0] * 1.5, .02)) ** 2); return np.asarray(p, float) + (w[:, None] * (C - C0)[j]).sum(0) / w.sum()      # un point du corps de la carte, sur ce corps-ci
        s.place = place
        # région : le haut du tronc et les bras jusqu'au coude
        a = {c: np.array(rig.t["upperarm01." + c]) for c in "LR"}; e = {c: np.array(rig.t["lowerarm01." + c]) for c in "LR"}; tb = np.full(n0, -9.); cb = np.zeros(n0, int); dist = np.full(n0, 9.)
        for c, g in (("L", 1), ("R", -1)):
            u = e[c] - a[c]; t = (C - a[c]) @ u / (u @ u); d = np.linalg.norm(C - a[c] - np.clip(t, 0, 1.6)[:, None] * u, axis=1); m = (C0[:, 0] * g > .12) & (d < dist); tb[m] = t[m]; cb[m] = g; dist[m] = d[m]
        x, y, h = C0.T; bras = (dist < .082) & (tb > .30) & (np.abs(x) > .19) & ~((np.abs(x) < .225) & (h < 1.36) & (tb < .55)); s.bras = bras
        # le bras se reconnaît à ses os, pas à sa distance (le flanc est tout près au repos)
        reg = (h > 1.10) & (h < 1.60) | bras; reg &= ~(bras & (tb > .80)); reg &= ~((np.abs(x) > .19) & ~bras & (h < 1.25)); s.reg = r = np.nonzero(reg)[0]; inv = np.full(n0, -1); inv[r] = np.arange(len(r)); t = T[(inv[T] >= 0).all(1)]; s.t = inv[t]; n = len(r); s.n = n; P = C[r]; s.P0 = P
        # la cage thoracique : ce que feraient les points s'ils ne suivaient que la colonne (le dentelé, les côtes, le bas des pectoraux)
        G = {g.index: g.name for g in corps.vertex_groups}; s.cage = [b for b in rig.t if b.startswith(("spine", "neck", "breast", "root", "pelvis"))]; w = np.zeros((n, len(s.cage))); ic = {b: k for k, b in enumerate(s.cage)}; vs = corps.data.vertices
        for q, i in enumerate(r):
            for g in vs[int(i)].groups:
                if G[g.group] in ic: w[q, ic[G[g.group]]] = g.weight
        vide = w.sum(1) < .05
        if vide.any(): w[vide] = w[~vide][cKDTree(P[~vide]).query(P[vide])[1]]
        s.wc = w / w.sum(1, keepdims=True)
        # poids cotangente, bornés
        I, J, W = [], [], []
        for k in range(3):
            i, j, o = s.t[:, k], s.t[:, (k + 1) % 3], s.t[:, (k + 2) % 3]; u, w = P[i] - P[o], P[j] - P[o]; ct = np.clip((u * w).sum(1) / np.maximum(np.linalg.norm(np.cross(u, w), axis=1), 1e-9), .05, 3.) / 2; I += [i, j]; J += [j, i]; W += [ct, ct]
        A = coo_matrix((np.concatenate(W), (np.concatenate(I), np.concatenate(J))), shape=(n, n)).tocsr(); A.sum_duplicates(); s.A = A.tocoo(); s.i, s.j, s.w = s.A.row, s.A.col, s.A.data; s.e0 = P[s.i] - P[s.j]; L = diags(np.asarray(A.sum(1)).ravel()) - A
        # --- attaches
        px, py, pz = C0[r].T; ax = np.abs(px); lf = lab[:n0][r]; nom = np.array(noms + ["-"], object)[lf]; est = lambda *k: np.array([str(q).startswith(k) for q in nom]); tr = tb[r]; br = bras[r]; s.cote = np.where(px >= 0, 1, -1)
        tronc = ((ax < .028) & (pz < 1.50)) | ((ax < .050) & (py > 0)) | (pz < 1.205) | ((pz > 1.535) & (ax < .085)); clav = (pz > 1.470) & (pz < 1.515) & (py < -.02) & (ax < .115) & ~tronc
        hum = br & (tr > .62); s.lien = {}
        # tendons sur l'humérus : le bout extérieur des pectoraux, du dorsal, des ronds et du sous-épineux
        b = np.zeros(n, bool)
        for k, x0, z0 in (("pectoral", .212, 1.30), ("dorsal", .205, 1.335), ("grand_rond", .196, 1.33), ("infra", .176, 1.36)): b |= est(k) & (ax > x0) & (pz > z0)
        s.tendon = b & ~hum
        de = np.linalg.norm((np.stack([ax, py, pz], 1) - [.112, .088, 1.402]) / [.050, .055, .056], axis=1); s.po = (1 - pas(de, .45, 1.45)) * (py > .015); omo = s.po > .01; acr = np.zeros(n, bool)
        for g in (1, -1): acr |= np.linalg.norm(C0[r] - [g * .195, -.015, 1.512], axis=1) < .024
        s.piv = {c: V(place([g * .100, .070, 1.446])) for c, g in (('L', 1), ('R', -1))}
        s.g = {"tronc": tronc & ~hum & ~s.tendon, "hum": hum, "tendon": s.tendon, "omo": omo, "acr": acr}; f = np.full(n, .012); s.g["omo"] = omo = omo & ~s.g["tronc"] & ~s.tendon & ~hum; f[omo] += 1.3 * s.po[omo]; f[s.g["tronc"]] = 60; f[hum] = 60; f[s.tendon] = 3.; f[acr] = .20; f[clav] = np.maximum(f[clav], .30 * (1 - pas(ax[clav], .03, .115))); k = br & (tr > .22) & (tr <= .62) & ~s.tendon; f[k] = np.maximum(f[k], .012 + 1.6 * pas(tr[k], .22, .62)); cot = (pz < 1.300) & ~hum & ~s.tendon & ~br; f[cot] = np.maximum(f[cot], .012 + 1.1 * (1 - pas(pz[cot], 1.205, 1.300))); den = est("dentele", "oblique") & ~hum & ~br; f[den] = np.maximum(f[den], 3.); pec = est("pectoral") & (py < -.05) & ~s.tendon; f[pec] = np.maximum(f[pec], .30 * (1 - pas(pz[pec], 1.310, 1.390)) * (1 - pas(ax[pec], .125, .165))); s.g["cage"] = cot | den | pec | (tronc & ~hum & ~s.tendon); f *= np.median(np.asarray(A.sum(1)).ravel()) / 3
        # le bord de la région ne bouge pas
        tt = T[(inv[T] >= 0).any(1) & ~(inv[T] >= 0).all(1)]; bd = np.unique(inv[tt][inv[tt] >= 0]); s.bord = np.zeros(n, bool); s.bord[bd] = True; f[s.bord] = 1e3 * f.max() / 60; s.f = f; s.lu = splu((L * 2 + diags(2 * f)).tocsc()); s.nb = csr_matrix((np.ones(len(s.i)), (s.i, np.arange(len(s.i)))), shape=(n, len(s.i))); s.voisR = diags(1 / np.asarray(A.sum(1)).ravel()) @ A
        # du grossier au fin : place dans le triangle le plus proche
        zf = (X[:, 2] > 1.06) & (X[:, 2] < 1.64); s.fin = F = np.nonzero(zf)[0]; bvh = BVHTree.FromPolygons([V(p) for p in C], [tuple(int(k) for k in q) for q in T]); ii, jj, ww = [], [], []
        for q, k in enumerate(F):
            loc, _, f_, _ = bvh.find_nearest(V(X[k])); A_, B_, C_ = C[T[f_]]; v0, v1, v2 = B_ - A_, C_ - A_, np.array(loc) - A_; d00, d01, d11, d20, d21 = v0 @ v0, v0 @ v1, v1 @ v1, v2 @ v0, v2 @ v1; dn = max(d00 * d11 - d01 * d01, 1e-14); v = (d11 * d20 - d01 * d21) / dn; w = (d00 * d21 - d01 * d20) / dn; ii += [q] * 3; jj += list(T[f_]); ww += [1 - v - w, v, w]
        s.W = csr_matrix((ww, (ii, jj)), shape=(len(F), n0)); s.mf = moy[F][:, F]; som = np.asarray(s.mf.sum(1)).ravel(); s.mf = diags(1 / np.maximum(som, 1e-9)) @ s.mf
        # le deltoïde, adouci à ses bords : ce qui se tasse quand le bras est en l'air
        w = np.array([str(k).startswith("deltoide") for k in noms + ["-"]])[lab].astype(float)
        for _ in range(60): w = .3 * w + .7 * (moy @ w)
        s.delt = {c: (lambda i: (i, np.clip(w[i] * 1.5, 0, 1)))(np.nonzero((w > .02) & (X[:, 0] * g > 0))[0]) for c, g in (("L", 1), ("R", -1))}
    def omoplate(s, c, leve):
        """l'omoplate suit la clavicule, et pivote : un tiers de la montée du bras au-delà de 30°"""
        g = 1 if c == "L" else -1; M = s.rig.M["shoulder01." + c]; R0 = s.rig.rest["shoulder01." + c]; G = rigide(M, R0); fi = math.radians(max(0., leve - 30) / 3.) * 1.05; piv = s.piv[c]; ax = V((g * .42, .90, .10)).normalized()
        return G @ Matrix.Translation(piv) @ Matrix.Rotation(-g * fi, 4, ax) @ Matrix.Translation(-piv)
    def tendons(s, c, P, leve):
        """les tendons finissent sur l'os, pas au bord de la peau : bras levé, le pli de l'aisselle se resserre contre l'humérus"""
        M = s.rig.M; a = np.array(M["upperarm01." + c].translation); u = np.array(M["lowerarm01." + c].translation) - a; u /= np.linalg.norm(u); r = P - a; al = (r @ u)[:, None] * u; k = 1 - .58 * float(pas(leve, 45, 150)); return a + al + (r - al) * k
    def cotes(s):
        o = np.zeros((s.n, 3))
        for k, b in enumerate(s.cage): o += s.wc[:, k:k + 1] * bouge(rigide(s.rig.M[b], s.rig.rest[b]), s.P0)
        return o
    def poser(s, B, leve):
        """B : la peau fine posée par les os (sans relief) -> la même, épaules corrigées"""
        amp = {c: float(pas(leve[c], 22, 62)) for c in "LR"}
        if max(amp.values()) < .002: return B
        r = s.reg; P = B[r].copy(); cible = P.copy()
        for c, g in (("L", 1), ("R", -1)):
            m = s.cote == g; H = rigide(s.rig.M["upperarm01." + c], s.rig.rest["upperarm01." + c]); k = m & s.g["tendon"]; cible[k] = s.tendons(c, bouge(H, s.P0[k]), leve[c]); k = m & s.g["omo"]; cible[k] = bouge(s.omoplate(c, leve[c]), s.P0[k]); k = m & s.g["acr"]; cible[k] = bouge(rigide(s.rig.M["shoulder01." + c], s.rig.rest["shoulder01." + c]), s.P0[k])
        k = s.g["cage"]; cible[k] = s.cotes()[k]; cible[s.bord] = P[s.bord]; p = P.copy()
        for _ in range(s.ITER):
            e = p[s.i] - p[s.j]; S = (s.w[:, None, None] * e[:, :, None]) * s.e0[:, None, :]; S = np.stack([s.nb @ S[:, a, b] for a in range(3) for b in range(3)], 1).reshape(-1, 3, 3)      # somme sur les voisins
            U, _, Vt = np.linalg.svd(S); d = np.sign(np.linalg.det(U @ Vt)); U[:, :, 2] *= d[:, None]; R = U @ Vt
            Rm = (s.voisR @ R.reshape(-1, 9)).reshape(-1, 3, 3); U, _, Vt = np.linalg.svd(.55 * R + .45 * Rm); d = np.sign(np.linalg.det(U @ Vt)); U[:, :, 2] *= d[:, None]; R = U @ Vt      # voisins d'accord : pas de pli
            q = s.w[:, None] * np.einsum("nij,nj->ni", R[s.i] + R[s.j], s.e0); p = s.lu.solve((s.nb @ q) + 2 * s.f[:, None] * cible)
        D = np.zeros((s.n0, 3)); a = np.where(s.cote > 0, amp["L"], amp["R"])[:, None]; D[r] = (p - P) * a; d = s.W @ D
        for _ in range(45): d = .30 * d + .70 * (s.mf @ d)
        o = B.copy(); o[s.fin] += d
        # bras en l'air, le deltoïde se tasse contre l'os : pas de boule au ras du cou
        for c, g in (("L", 1), ("R", -1)):
            t = float(pas(leve[c], 95, 165))
            if t < .01: continue
            i, w = s.delt[c]; M = s.rig.M; a = np.array(M["upperarm01." + c].translation); u = np.array(M["lowerarm01." + c].translation) - a; u /= np.linalg.norm(u); q = o[i] - a; al = q @ u; q = q - al[:, None] * u; n = np.linalg.norm(q, axis=1); lim = .046; n1 = np.where(n > lim, lim + (n - lim) * .45, n); o[i] += q * ((n1 / np.maximum(n, 1e-6) - 1) * w * t)[:, None]
        return o
