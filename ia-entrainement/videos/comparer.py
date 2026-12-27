# Le geste obtenu suit-il le geste demandé ? usage : comparer.py <nom> [vidéo]   (sorties/<nom>-voulu.npy contre la vidéo)
import os, sys
ICI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, ICI)
W = os.environ.get("WAN", os.path.expanduser("~/wan"))      # les modèles (telecharger.sh) et, dans sorties/, ce qui est calculé
import sys, numpy as np
import pose
from PIL import Image
W += "/sorties/"
nom = sys.argv[1]; f = sys.argv[2] if len(sys.argv) > 2 else W + nom + ".mp4"
V = np.load(W + nom + "-voulu.npy"); v = pose.lire(f); n = min(len(V), len(v)); V = V[:n]
O = np.stack([pose.corps20(pose.points(i)) for i in v[:n]]); np.save(W + nom + "-obtenu.npy", O)
taille = np.linalg.norm(V[0, 0, :2] - (V[0, 10, :2] + V[0, 13, :2]) / 2) / .93
noms = ["nez", "cou", "épaule D", "coude D", "poignet D", "épaule G", "coude G", "poignet G", "hanche D", "genou D", "cheville D", "hanche G", "genou G", "cheville G"]
E = np.linalg.norm(O[:, :14, :2] - V[:, :14, :2], axis=2) / taille * 180          # en cm, pour quelqu'un de 1,80 m
print(f"{nom} : {n} images, écart moyen {E.mean():.1f} cm (médian {np.median(E):.1f}, pire articulation-image {E.max():.0f} cm)")
print("  par articulation (cm) :", ", ".join(f"{a} {e:.0f}" for a, e in zip(noms, E.mean(0))))
for a, (i, j, k) in (("coude D", (2, 3, 4)), ("coude G", (5, 6, 7)), ("genou D", (8, 9, 10)), ("genou G", (11, 12, 13)), ("hanche D", (2, 8, 9))):
    x = np.array([pose.angle(q[i], q[j], q[k]) for q in V]); y = np.array([pose.angle(q[i], q[j], q[k]) for q in O])
    print(f"  {a:9s} demandé {x.min():3.0f}–{x.max():3.0f}°  obtenu {y.min():3.0f}–{y.max():3.0f}°  écart moyen {np.abs(x - y).mean():4.1f}°")
L = {}
for nm, (i, j) in {"bras D": (2, 3), "bras G": (5, 6), "cuisse D": (8, 9), "cuisse G": (11, 12), "tibia D": (9, 10), "tibia G": (12, 13)}.items():
    l = np.linalg.norm(O[:, i, :2] - O[:, j, :2], axis=1) / np.maximum(np.linalg.norm(V[:, i, :2] - V[:, j, :2], axis=1), 1); L[nm] = (l.min(), l.max())
print("  longueur obtenue / demandée :", ", ".join(f"{k} {a:.2f}–{b:.2f}" for k, (a, b) in L.items()))
