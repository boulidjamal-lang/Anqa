"""La peau, après les os : là où l'os seul la déforme mal (sous le bras quand il se lève), elle se retend entre le flanc et le bras, puis reprend son relief.
Le corps posé par Blender (os et lissage) est relu, corrigé, et rangé dans l'objet « Peau », le seul que l'on rend."""
import math, os, numpy as np, bpy
from scipy.sparse import coo_matrix, diags
from scipy.sparse.linalg import splu
R_AIS = float(os.environ.get("R_AIS", ".125"))
def pas(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
class Peau:
    def __init__(s, corps, rig):
        s.o, s.rig = corps, rig; me = corps.data; s.n = n = len(me.vertices); X = np.empty(n * 3, np.float32); me.vertices.foreach_get("co", X); X = X.reshape(-1, 3).astype(float); s.h = np.empty(n, np.float32); me.attributes["relief_mm"].data.foreach_get("value", s.h); s.h = s.h.astype(float) * .001
        me.calc_loop_triangles(); nt = len(me.loop_triangles); tr = np.empty(nt * 3, np.int32); me.loop_triangles.foreach_get("vertices", tr); s.tr = tr.reshape(-1, 3)
        ed = np.empty(len(me.edges) * 2, np.int32); me.edges.foreach_get("vertices", ed); ed = ed.reshape(-1, 2); A = coo_matrix((np.ones(len(ed) * 2), (np.r_[ed[:, 0], ed[:, 1]], np.r_[ed[:, 1], ed[:, 0]])), shape=(n, n)).tocsr(); s.moy = diags(1 / np.asarray(A.sum(1)).ravel()) @ A
        s.zone = {}
        for c, g in (("L", 1), ("R", -1)):
            d = np.linalg.norm((X - [g * .222, .004, 1.345]) / [1, 1.05, 1.12], axis=1); m = 1 - pas(d, .30 * R_AIS, R_AIS); m *= pas(1.452 - X[:, 2], 0, .055); s.zone[c] = s._zone(X, m)
        p = bpy.data.objects.get("Peau")
        if p is None:
            p = corps.copy(); p.data = corps.data.copy(); p.name = "Peau"; bpy.context.scene.collection.objects.link(p); [p.modifiers.remove(m) for m in list(p.modifiers)]; p.parent = None
        s.p = p; p.hide_render = False; corps.hide_render = True
    def _zone(s, X, m):
        """plaque mince : la zone libre (m proche de 1) prend la forme la plus régulière entre ses bords"""
        k = np.nonzero(m > .003)[0]; vois = np.zeros(s.n, bool); vois[k] = True; b = np.nonzero(((s.moy != 0) @ vois.astype(float) > 0) | vois)[0]; vois2 = np.zeros(s.n, bool); vois2[b] = True; b2 = np.nonzero(((s.moy != 0) @ vois2.astype(float) > 0) | vois2)[0]
        inv = np.full(s.n, -1); inv[b2] = np.arange(len(b2)); L = (diags(np.ones(s.n)) - s.moy).tocsr()[b][:, b2]; lam = 10 ** (-1.0 - 6.5 * m[b2]); lam[m[b2] <= .003] = 1e3; M = (L.T @ L + diags(lam)).tocsc(); return b2, lam, splu(M), m[b2]
    def normales(s, P):
        a, b, c = (P[s.tr[:, k]] for k in range(3)); f = np.cross(b - a, c - a); N = np.zeros_like(P)
        for k in range(3):
            for j in range(3): N[:, j] += np.bincount(s.tr[:, k], f[:, j], s.n)
        return N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)
    def leve(s, c):
        """angle entre le bras et le bas du tronc : 0 le long du corps, 90 à l'horizontale, 180 en l'air"""
        M = s.rig.M; u = (M["lowerarm01." + c].translation - M["upperarm01." + c].translation).normalized(); b = (M["spine02"].translation - M["neck01"].translation).normalized(); return math.degrees(u.angle(b))
    def poser(s):
        dg = bpy.context.evaluated_depsgraph_get(); e = s.o.evaluated_get(dg).data; P = np.empty(s.n * 3, np.float32); e.vertices.foreach_get("co", P); P = P.reshape(-1, 3).astype(float); amp = {c: float(pas(s.leve(c), 55, 125)) for c in "LR"}
        if max(amp.values()) > .001 and not os.environ.get("BRUT"):
            N = s.normales(P)
            for _ in range(12): N = s.moy @ N
            N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12); B = P - N * s.h[:, None]; Q = B.copy()
            for c, a in amp.items():
                k, lam, lu, m = s.zone[c]; x = lu.solve(lam[:, None] * B[k]); Q[k] += a * (x - B[k])
            N2 = s.normales(Q)
            for _ in range(12): N2 = s.moy @ N2
            N2 /= np.maximum(np.linalg.norm(N2, axis=1, keepdims=True), 1e-12); t = np.zeros(s.n); [t.__setitem__(s.zone[c][0], np.maximum(t[s.zone[c][0]], s.zone[c][3] > .003)) for c in "LR"]; t = t > 0; P[t] = (Q + N2 * s.h[:, None])[t]
        s.p.data.vertices.foreach_set("co", P.astype(np.float32).ravel()); s.p.data.update(); s.p.matrix_world = s.o.matrix_world
