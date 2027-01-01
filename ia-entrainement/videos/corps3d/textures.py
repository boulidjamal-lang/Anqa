"""Cartes fines du corps (une seule fois) : pour chaque point de la peau, le muscle, la distance à son bord et le sens de ses fibres."""
import sys, os, time, math
sys.path.insert(0, os.getcwd())
import bpy, cv2, numpy as np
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
mus = MU.carte(bvh); noms = list(mus); PL, PG = .0045, .0150; s1 = np.full(N, 9., np.float32); s2 = np.full(N, 9., np.float32); lab = np.full(N, -1, np.int16); fib = np.zeros(N, np.float32); lon = np.zeros(N, np.float32); bout = np.zeros(N, np.float32); lab2 = np.full(N, -1, np.int16)
o = np.argsort(p[:, 2]); pz = p[o]
def une(j):
    """la distance signée à une nappe, et les coordonnées le long et en travers des fibres (un muscle par cœur de calcul)"""
    i, f, ep = j; g = MU.nappe(f, 45, 161, bvh).astype(float); nv, nu = g.shape[:2]; G = g.reshape(-1, 3); b0, b1 = G.min(0) - .040, G.max(0) + .040
    a, b = np.searchsorted(pz[:, 2], (b0[2], b1[2])); sel = o[a:b]; sel = sel[((p[sel] >= b0) & (p[sel] <= b1)).all(1)]
    if not len(sel): return None
    q = p[sel]; d, j = cKDTree(G).query(q, distance_upper_bound=.040); v = np.isfinite(d); sel, q, d, j = sel[v], q[v], d[v], j[v]
    cont = np.concatenate([g[0], g[1:, -1], g[-1, ::-1], g[::-1, 0]]); dc, _ = cKDTree(MU.spline(cont[::3], 2400)).query(q)
    jv, ju = j // nu, j % nu; bordure = (jv == 0) | (jv == nv - 1) | (ju == 0) | (ju == nu - 1)
    # une nappe qui se replie à son bord n'enferme que ce qui la touche vraiment
    ec = np.zeros((nv, nu)); eu_ = np.linalg.norm(np.diff(g, axis=1), axis=2); ev_ = np.linalg.norm(np.diff(g, axis=0), axis=2); ec[:, :-1] = np.maximum(ec[:, :-1], eu_); ec[:, 1:] = np.maximum(ec[:, 1:], eu_); ec[:-1] = np.maximum(ec[:-1], ev_); ec[1:] = np.maximum(ec[1:], ev_)
    s = np.where(bordure | (d > .75 * ec.ravel()[j] + .0005), dc, -dc) - ep
    # coordonnée en travers des fibres : la largeur moyenne du muscle, les fibres se resserrent vers le tendon
    larg = np.linalg.norm(np.diff(g, axis=1), axis=2).sum(1); lm = np.sort(larg)[len(larg) // 3:].mean(); eu = np.gradient(g, axis=1); du = np.linalg.norm(eu, axis=2, keepdims=True); eu = eu / np.maximum(du, 1e-9)
    r = q - G[j]; su = (r * eu.reshape(-1, 3)[j]).sum(1); la = np.maximum(larg[jv], 1e-4); U = (ju / (nu - 1) - .5) * lm + np.clip(su, -.004, .004) * lm / la
    ln = np.linalg.norm(np.diff(g, axis=0), axis=2).sum(0).mean(); ev = np.gradient(g, axis=0); dv = np.linalg.norm(ev, axis=2, keepdims=True); ev = ev / np.maximum(dv, 1e-9); Wn = jv / (nv - 1.); W = Wn * ln + np.clip((r * ev.reshape(-1, 3)[j]).sum(1), -.004, .004)
    return sel.astype(np.int32), s.astype(np.float32), (U + i * .37).astype(np.float32), W.astype(np.float32), Wn.astype(np.float32)
import multiprocessing as mp
T_ = [(i, [[tuple(x) for x in l] for l in f], ep) for i, nom in enumerate(noms) for f, h, ep in mus[nom]]; peint = {}; couvre = {}
with mp.get_context("fork").Pool(4) as bassin:
    for (i, f, ep), R in zip(T_, bassin.imap(une, T_, chunksize=1)):
        if R is None: continue
        sel, s, U, W, Wn = R
        if noms[i].startswith("peint"):      # sourcils, lèvres : une couleur, pas un muscle
            q = peint.setdefault(noms[i], np.full(N, 9., np.float32)); q[sel] = np.minimum(q[sel], s); continue
        if noms[i] in MU.DESSUS: q = couvre.setdefault(noms[i], np.full(N, 9., np.float32)); q[sel] = np.minimum(q[sel], s)      # un muscle de surface
        d_ = MU.dessous(noms[i])
        if d_ in couvre: s = np.maximum(s, -couvre[d_][sel])      # celui qui passe dessous s'arrête à son bord
        meme = lab[sel] == i; mieux = s < s1[sel]; k = sel[mieux & ~meme]; s2[k] = s1[k]; lab2[k] = lab[k]; k = sel[mieux]; s1[k] = s[mieux]; lab[k] = i; fib[k] = U[mieux]; lon[k] = W[mieux]; bout[k] = np.interp(Wn[mieux], [0, .93, 1], [.5, .87, 1]) if MU.charnu(noms[i]) else Wn[mieux]
        k = ~mieux & ~meme & (s < s2[sel]); s2[sel[k]] = s[k]; lab2[sel[k]] = i
dit("muscles", len(noms))
# un bord libre déborde de PL ; entre deux muscles voisins le vide se comble, jusqu'à PG de chaque côté
lim = PL + (PG - PL) * np.clip((2 * PG - (s1 + s2)) / .010, 0, 1)
# les petits trous entre trois muscles se comblent aussi
vide = np.zeros((T, T), np.uint8); vide[yx] = s1 > lim; nc, zc, sc, _ = cv2.connectedComponentsWithStats(vide, connectivity=4); petit = (sc[:, 4] < 5200) & (np.arange(nc) > 0); tr_ = petit[zc[yx]] & (s1 > lim); tr_ &= s1 < .030
if tr_.any():
    d, _ = cKDTree(p[tr_][::7]).query(p, distance_upper_bound=.030, workers=4); pres = np.isfinite(d) & (s1 < .030); lim[pres] = np.maximum(lim[pres], .034 - .029 * np.clip((d[pres] - .012) / .018, 0, 1))
    dit("petits trous comblés", int(petit.sum()), int(tr_.sum()), "texels")
bord = np.minimum((s2 - s1) / 2, lim - s1); dehors = s1 > lim; bord[dehors] = np.maximum(lim[dehors] - s1[dehors], -.02); labn = lab.copy(); lab[dehors] = -1
# force du sillon : franc entre deux muscles, léger entre deux chefs, presque rien là où le muscle finit en tendon
nm = len(noms); TC = np.array([[MU.couture(a, b) for b in noms] + [MU.couture(a, None)] for a in noms] + [[.42] * (nm + 1)], np.float32); voisin = (s2 - s1) / 2 <= lim - s1
cout = np.where(voisin, TC[labn, lab2], TC[labn, nm]); fin = np.clip(np.minimum(bout, 1 - bout) / .11, 0, 1); cout = np.where(voisin, cout * (.55 + .45 * fin), cout * (.12 + .88 * fin)).astype(np.float32)
cout[labn < 0] = .3
def image(v, vide): a = np.full((T, T), vide, np.float32); a[yx] = v; return a
Bd = image(bord, 0.); Lb = image(lab, -1); Fi = image(fib, 0.); Lo = image(lon, 0.); Bo = image(bout, 0.); Co = image(cout, .4)
# marge : on étale les valeurs hors des îlots (sinon des coutures apparaissent)
_, (iy, ix) = ndi.distance_transform_edt(~mis, return_indices=True); Bd, Lb, Fi, Lo, Bo, Co = [a[iy, ix] for a in (Bd, Lb, Fi, Lo, Bo, Co)]; Co = ndi.gaussian_filter(Co, T / 4096 * 5.)
Bd = ndi.gaussian_filter(Bd, T / 4096 * 1.2)
# --- stries : bruit très étiré le long des fibres
rng = np.random.default_rng(2)
def bruit(x, y, g):
    xi, yi = np.floor(x).astype(np.int64), np.floor(y).astype(np.int64); fx, fy = x - xi, y - yi; fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy); h = lambda a, b: g[(a * 73 + b * 179) % len(g)]
    return (h(xi, yi) * (1 - fx) + h(xi + 1, yi) * fx) * (1 - fy) + (h(xi, yi + 1) * (1 - fx) + h(xi + 1, yi + 1) * fx) * fy
gr = rng.random(4099).astype(np.float32); St = .55 * bruit(Fi / .0021, Lo / .060, gr) + .45 * bruit(Fi / .0046 + 31, Lo / .090 + 7, gr); St = ndi.gaussian_filter(St, .7).astype(np.float32); dit("stries")
PE = {k: image(np.clip(.5 - v / .0012, 0, 1), 0.)[iy, ix].astype(np.float16) for k, v in peint.items()}
np.savez("textures.npz", **PE, bord=Bd.astype(np.float32), lab=Lb.astype(np.int16), stries=St, bout=Bo.astype(np.float16), couture=Co.astype(np.float16), noms=np.array(noms), mis=mis); dit("fini", os.path.getsize("textures.npz") // 2**20, "Mo"); os._exit(0)
