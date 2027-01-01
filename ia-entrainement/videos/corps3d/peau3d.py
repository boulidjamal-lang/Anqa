"""La peau, après les os. Le corps posé par Blender (os et lissage) est relu, corrigé, et rangé dans l'objet « Peau », le seul que l'on rend :
1. la rotation d'un os sur lui-même se répartit le long du segment : le deltoïde reste à l'épaule, les fessiers à la hanche ;
2. l'épaule est élastique entre ses attaches (epaule3d) : ni aile, ni plaque, ni rond trop étiré ;
3. un muscle garde son volume : il s'épaissit quand il se raccourcit, il s'amincit quand il s'étire."""
import math, os, numpy as np, bpy
from scipy.sparse import coo_matrix, csr_matrix, diags
from scipy.sparse.linalg import splu
from scipy.spatial import cKDTree
import rig3d, epaule3d
VOLUME = float(os.environ.get("VOLUME", "1")); TORSION = float(os.environ.get("TORSION", "1"))
# épaisseur de chair (mm) qui répond au raccourcissement
CHAIR = dict(biceps=17, brachial=9, triceps=14, pectoral=20, dorsal=9, deltoide=7, fessier=16, grand_fessier=24, droit_femoral=17, vaste=17, ischios=17, jumeau=17, soleaire=8, trapeze=9, long_supinateur=9, flechisseurs=8, extenseurs=8, adducteurs=13, abdos=6, infra_epineux=7, grand_rond=9, lombaires=8, oblique=4, tibial=6, peronier=5, couturier=5, tfl=7)
def pas(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
class Peau:
    def __init__(s, corps, rig):
        s.o, s.rig = corps, rig; me = corps.data; s.n = n = len(me.vertices); X = np.empty(n * 3, np.float32); me.vertices.foreach_get("co", X); X = X.reshape(-1, 3).astype(float); s.X = X; s.h = np.empty(n, np.float32); me.attributes["relief_mm"].data.foreach_get("value", s.h); s.h = s.h.astype(float) * .001
        me.calc_loop_triangles(); nt = len(me.loop_triangles); tr = np.empty(nt * 3, np.int32); me.loop_triangles.foreach_get("vertices", tr); s.tr = tr.reshape(-1, 3)
        ed = np.empty(len(me.edges) * 2, np.int32); me.edges.foreach_get("vertices", ed); ed = ed.reshape(-1, 2); A = coo_matrix((np.ones(len(ed) * 2), (np.r_[ed[:, 0], ed[:, 1]], np.r_[ed[:, 1], ed[:, 0]])), shape=(n, n)).tocsr(); s.moy = diags(1 / np.asarray(A.sum(1)).ravel()) @ A
        s._segments(me); s._volume(); s.epaules = epaule3d.Epaules(X, np.load("vlab.npy"), open("noms.txt").read().split("\n"), rig, s.moy, corps)
        p = bpy.data.objects.get("Peau")
        if p is None:
            p = corps.copy(); p.data = corps.data.copy(); p.name = "Peau"; bpy.context.scene.collection.objects.link(p); [p.modifiers.remove(m) for m in list(p.modifiers)]; p.parent = None
        s.p = p; p.hide_render = False; corps.hide_render = True
    def _segments(s, me):
        """bras et cuisses : la part de chaque os, et la place le long du segment"""
        G = {g.index: g.name for g in s.o.vertex_groups}; noms = [f"{k}{i}.{c}" for k in ("upperarm", "upperleg", "lowerarm", "lowerleg") for i in ("01", "02") for c in "LR"]; W = {k: np.zeros(s.n) for k in noms}; os_ = {b.name for b in s.rig.a.data.bones}; tot = np.zeros(s.n)
        for v in me.vertices:
            for g in v.groups:
                k = G[g.group]
                if k in os_: tot[v.index] += g.weight
                if k in W: W[k][v.index] = g.weight
        s.seg = {}
        for k, bas in (("upperarm", "lowerarm"), ("upperleg", "lowerleg")):
            for c in "LR":
                w1, w2 = W[f"{k}01.{c}"] / np.maximum(tot, 1e-6), W[f"{k}02.{c}"] / np.maximum(tot, 1e-6); a, b = np.array(s.rig.t[f"{k}01.{c}"]), np.array(s.rig.t[f"{bas}01.{c}"]); u = b - a; t = ((s.X - a) @ u) / (u @ u); w = w1 + w2; i = np.nonzero(w > .004)[0]
                K1, K2 = rig3d.KS[k]; S = pas(t[i], .02, .52) if k == "upperarm" else pas(t[i], .0, .95); B = (w1[i] * K1 + w2[i] * K2) / w[i]; s.seg[f"{k}.{c}"] = (i, (S - B) * np.clip(w[i] * 1.0, 0, 1), bas)
    def _volume(s):
        """la peau en 2 000 carrés : leur aire, posée puis au repos, dit combien le muscle s'est raccourci"""
        X = s.X; cle = np.round(X / .021).astype(int); _, pre = np.unique(cle, axis=0, return_index=True); g = X[pre]; s.car = cKDTree(g).query(X)[1]; s.nc = len(g); d, j = cKDTree(g).query(X, k=8); w = np.exp(-(d / .019) ** 2) + 1e-9; w /= w.sum(1, keepdims=True); s.lis = csr_matrix((w.ravel(), (np.repeat(np.arange(s.n), 8), j.ravel())), shape=(s.n, s.nc)); s.a0 = s._aires(X)
        noms = open("noms.txt").read().split("\n"); lab = np.load("vlab.npy"); T = np.zeros(len(noms) + 1)
        for i, k in enumerate(noms):
            c = [v for p, v in CHAIR.items() if k.startswith(p)]
            if c: T[i] = max(c) if not k.startswith("fessier_moyen") else 11
        T = T[lab] * .001; hm = np.zeros(len(noms) + 1); np.maximum.at(hm, lab, s.h); prof = np.clip(s.h / np.maximum(hm[lab], 1e-5), 0, 1) ** .8; T = T * prof
        for _ in range(6): T = .5 * T + .5 * (s.moy @ T)
        s.T = T
    def _aires(s, P):
        a, b, c = (P[s.tr[:, k]] for k in range(3)); f = np.linalg.norm(np.cross(b - a, c - a), axis=1); return np.bincount(s.car[s.tr[:, 0]], f, s.nc)
    def normales(s, P):
        a, b, c = (P[s.tr[:, k]] for k in range(3)); f = np.cross(b - a, c - a); N = np.stack([sum(np.bincount(s.tr[:, k], f[:, j], s.n) for k in range(3)) for j in range(3)], 1); return N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)
    def lisses(s, P, k=12):
        N = s.normales(P)
        for _ in range(k): N = s.moy @ N
        return N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)
    def leve(s, c):
        """angle entre le bras et le bas du tronc : 0 le long du corps, 90 à l'horizontale, 180 en l'air"""
        M = s.rig.M; u = (M["lowerarm01." + c].translation - M["upperarm01." + c].translation).normalized(); b = (M["spine02"].translation - M["neck01"].translation).normalized(); return math.degrees(u.angle(b))
    def poser(s):
        dg = bpy.context.evaluated_depsgraph_get(); e = s.o.evaluated_get(dg).data; P = np.empty(s.n * 3, np.float32); e.vertices.foreach_get("co", P); P = P.reshape(-1, 3).astype(float); k = 0.
        if not os.environ.get("BRUT"):
            M = s.rig.M; tw = getattr(s.rig, "tw", {})
            for k, (i, d, bas) in s.seg.items():      # 1. torsion répartie
                t = tw.get(k, 0.) * TORSION; seg, c = k.split(".")
                if abs(t) < .01: continue
                a = np.array(M[f"{seg}01.{c}"].translation); u = np.array(M[f"{bas}01.{c}"].translation) - a; u /= np.linalg.norm(u); r = P[i] - a; al = (r @ u)[:, None] * u; q = r - al; f = (t * d)[:, None]; P[i] = a + al + q * np.cos(f) + np.cross(u, q) * np.sin(f)
            P = s.epaules.poser(P, {c: s.leve(c) for c in "LR"})      # 2. l'épaule élastique
            if VOLUME:      # 3. volume gardé
                r = s.lis @ np.clip(s._aires(P) / np.maximum(s.a0, 1e-12), .4, 2.5); k = VOLUME * (np.clip(1 / r, .62, 1.30) - 1)
        P = P + s.lisses(P, 4) * (s.h + k * (np.maximum(s.h, 0) * .8 + s.T))[:, None]      # le relief, en dernier
        s.p.data.vertices.foreach_set("co", P.astype(np.float32).ravel()); s.p.data.update(); s.p.matrix_world = s.o.matrix_world
