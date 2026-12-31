# Les poses demandées pour une vidéo et sa caméra, gardées à côté d'elle : l'assemblage retrouve exactement le même geste, même si les formules ont changé depuis.
import numpy as np
VUE = ("t", "p", "d", "cy", "e", "ox", "oy", "L", "H", "cadre"); CHAMPS = ("tete", "regard", "lat", "dos", "dev")
def garder(f, v, poses, q):
    np.savez_compressed(f, q=np.asarray(q), **{"vue_" + k: np.asarray(getattr(v, k), float) for k in VUE}, J=np.stack([p.J for p in poses]).astype(np.float32), M=np.stack([np.stack(p.M) for p in poses]).astype(np.float32), prise=np.stack([np.stack([np.stack(x) for x in p.prise]) for p in poses]).astype(np.float32),
                        **{k: np.stack([getattr(p, k, np.zeros(3)) for p in poses]).astype(np.float32) for k in CHAMPS})
def lire(f, ex):
    """-> la caméra, les poses et où en est le geste à chaque image (0 : au début, 1 : à la fin)."""
    z = np.load(f); v = object.__new__(ex.Vue); v.cache = v.c = None
    for k in VUE: x = z["vue_" + k]; setattr(v, k, tuple(map(float, x)) if x.ndim else int(x) if k in "LH" else float(x))
    P = []
    for t in range(len(z["q"])):
        p = ex.Pose(z["J"][t].astype(float), [m.astype(float) for m in z["M"][t]], [tuple(x.astype(float) for x in y) for y in z["prise"][t]])
        for k in CHAMPS: setattr(p, k, z[k][t].astype(float))
        P.append(p)
    return v, P, [float(x) for x in z["q"]]
