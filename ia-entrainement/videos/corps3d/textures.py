"""Cartes fines du corps (une seule fois) : pour chaque point de la peau, le muscle, la distance à son bord et le sens de ses fibres."""
import sys, os, time, math
sys.path.insert(0, os.getcwd())
import bpy, numpy as np
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree
from scipy.spatial import cKDTree
from scipy import ndimage as ndi
import muscles3d as MU
T = int(os.environ.get("TAILLE", "4096")); t0 = time.time(); dit = lambda *a: print(round(time.time() - t0, 1), *a, flush=True)
bpy.ops.wm.open_mainfile(filepath="ecorche.blend"); c = bpy.data.objects["Corps"]; me = c.data; n = len(me.vertices); z = np.load("ecorche.npz", allow_pickle=True); co = z["co"]
bvh = BVHTree.FromPolygons([V(p) for p in co], [tuple(p.vertices) for p in me.polygons])
# --- position de repos de chaque texel : les triangles de la peau, dessinés dans le dépliage
nl = len(me.loops); uv = np.empty(nl * 2, np.float32); me.uv_layers[0].data.foreach_get("uv", uv); uv = uv.reshape(-1, 2).astype(float); lv = np.empty(nl, np.int32); me.loops.foreach_get("vertex_index", lv)
me.calc_loop_triangles(); nt = len(me.loop_triangles); tl = np.empty(nt * 3, np.int32); me.loop_triangles.foreach_get("loops", tl); tl = tl.reshape(-1, 3); dit("triangles", nt, "uv", uv.min(0).round(3), uv.max(0).round(3))
pos = np.zeros((T, T, 3), np.float32); mis = np.zeros((T, T), bool)
P = uv[tl] * T - .5; A, B, C = P[:, 0], P[:, 1], P[:, 2]; Q = co[lv[tl]]
lo = np.floor(P.min(1)).astype(int); hi = np.ceil(P.max(1)).astype(int); w = hi - lo + 1; aire = (B[:, 0] - A[:, 0]) * (C[:, 1] - A[:, 1]) - (B[:, 1] - A[:, 1]) * (C[:, 0] - A[:, 0]); ok = np.abs(aire) > 1e-9
lim = np.maximum(w[:, 0], w[:, 1])
for a, b in ((0, 6), (6, 10), (10, 16), (16, 28), (28, 60), (60, 200)):
    k = np.nonzero(ok & (lim > a) & (lim <= b))[0]
    if not len(k): continue
    g = np.stack(np.meshgrid(np.arange(b), np.arange(b)), -1).reshape(-1, 2)
    for s in range(0, len(k), 60000 * 36 // (b * b) + 1):
        j = k[s:s + 60000 * 36 // (b * b) + 1]; q = lo[j][:, None] + g[None]; d = q - A[j][:, None]; e1, e2 = (B - A)[j][:, None], (C - A)[j][:, None]; ar = aire[j][:, None]
        v = (d[..., 0] * e2[..., 1] - d[..., 1] * e2[..., 0]) / ar; u = (e1[..., 0] * d[..., 1] - e1[..., 1] * d[..., 0]) / ar; m = (u >= -.02) & (v >= -.02) & (u + v <= 1.02) & (q >= 0).all(-1) & (q < T).all(-1)
        i, h = np.nonzero(m); x = q[i, h]; r = Q[j[i], 0] * (1 - u[i, h] - v[i, h])[:, None] + Q[j[i], 1] * v[i, h][:, None] + Q[j[i], 2] * u[i, h][:, None]; pos[x[:, 1], x[:, 0]] = r; mis[x[:, 1], x[:, 0]] = True
dit("texels", int(mis.sum()), "maille moyenne", round(math.sqrt(2.0 / mis.sum()) * 1000, 2), "mm")
yx = np.nonzero(mis); p = pos[yx].astype(float); cote = np.where(p[:, 0] >= 0, 1, -1); p[:, 0] = np.abs(p[:, 0]); N = len(p)
# --- distance signée à chaque nappe (négative dedans)
mus = MU.carte(bvh); noms = list(mus); PORT = .0070; s1 = np.full(N, 9., np.float32); s2 = np.full(N, 9., np.float32); lab = np.full(N, -1, np.int16); fib = np.zeros(N, np.float32); lon = np.zeros(N, np.float32)
o = np.argsort(p[:, 2]); pz = p[o]
for i, nom in enumerate(noms):
    for f, h, ep in mus[nom]:
        g = MU.nappe(f, 45, 161, bvh).astype(float); nv, nu = g.shape[:2]; G = g.reshape(-1, 3); b0, b1 = G.min(0) - .022, G.max(0) + .022
        a, b = np.searchsorted(pz[:, 2], (b0[2], b1[2])); sel = o[a:b]; sel = sel[((p[sel] >= b0) & (p[sel] <= b1)).all(1)]
        if not len(sel): continue
        q = p[sel]; d, j = cKDTree(G).query(q, workers=4, distance_upper_bound=.022); v = np.isfinite(d); sel, q, d, j = sel[v], q[v], d[v], j[v]
        cont = np.concatenate([g[0], g[1:, -1], g[-1, ::-1], g[::-1, 0]]); dc, _ = cKDTree(MU.spline(cont[::3], 2400)).query(q, workers=4)
        jv, ju = j // nu, j % nu; bordure = (jv == 0) | (jv == nv - 1) | (ju == 0) | (ju == nu - 1); s = np.where(bordure, dc, -dc) - ep
        # coordonnée en travers des fibres : la largeur moyenne du muscle, les fibres se resserrent vers le tendon
        larg = np.linalg.norm(np.diff(g, axis=1), axis=2).sum(1); lm = np.sort(larg)[len(larg) // 3:].mean(); eu = np.gradient(g, axis=1); du = np.linalg.norm(eu, axis=2, keepdims=True); eu = eu / np.maximum(du, 1e-9)
        r = q - G[j]; su = (r * eu.reshape(-1, 3)[j]).sum(1); la = np.maximum(larg[jv], 1e-4); U = (ju / (nu - 1) - .5) * lm + np.clip(su, -.004, .004) * lm / la
        ln = np.linalg.norm(np.diff(g, axis=0), axis=2).sum(0).mean(); ev = np.gradient(g, axis=0); dv = np.linalg.norm(ev, axis=2, keepdims=True); ev = ev / np.maximum(dv, 1e-9); W = jv / (nv - 1) * ln + np.clip((r * ev.reshape(-1, 3)[j]).sum(1), -.004, .004)
        meme = lab[sel] == i; mieux = s < s1[sel]; k = sel[mieux & ~meme]; s2[k] = s1[k]; k = sel[mieux]; s1[k] = s[mieux]; lab[k] = i; fib[k] = U[mieux] + i * .37; lon[k] = W[mieux]
        k = ~mieux & ~meme & (s < s2[sel]); s2[sel[k]] = s[k]
dit("muscles", len(noms))
bord = np.minimum((s2 - s1) / 2, PORT - s1); dehors = s1 > PORT; bord[dehors] = np.maximum(-(s1[dehors] - PORT), -.02); lab[dehors] = -1
def image(v, vide): a = np.full((T, T), vide, np.float32); a[yx] = v; return a
Bd = image(bord, 0.); Lb = image(lab, -1); Fi = image(fib, 0.); Lo = image(lon, 0.)
# marge : on étale les valeurs hors des îlots (sinon des coutures apparaissent)
_, (iy, ix) = ndi.distance_transform_edt(~mis, return_indices=True); Bd, Lb, Fi, Lo = [a[iy, ix] for a in (Bd, Lb, Fi, Lo)]
Bd = ndi.gaussian_filter(Bd, T / 4096 * 1.2)
# --- stries : bruit très étiré le long des fibres
rng = np.random.default_rng(2)
def bruit(x, y, g):
    xi, yi = np.floor(x).astype(np.int64), np.floor(y).astype(np.int64); fx, fy = x - xi, y - yi; fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy); h = lambda a, b: g[(a * 73 + b * 179) % len(g)]
    return (h(xi, yi) * (1 - fx) + h(xi + 1, yi) * fx) * (1 - fy) + (h(xi, yi + 1) * (1 - fx) + h(xi + 1, yi + 1) * fx) * fy
gr = rng.random(4099).astype(np.float32); St = .55 * bruit(Fi / .0021, Lo / .060, gr) + .45 * bruit(Fi / .0046 + 31, Lo / .090 + 7, gr); St = ndi.gaussian_filter(St, .7).astype(np.float32); dit("stries")
np.savez("textures.npz", bord=Bd.astype(np.float32), lab=Lb.astype(np.int16), stries=St, noms=np.array(noms), mis=mis); dit("fini", os.path.getsize("textures.npz") // 2**20, "Mo"); os._exit(0)
