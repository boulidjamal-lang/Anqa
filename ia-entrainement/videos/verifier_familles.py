# Contrôle de tous les gestes décrits par les règles : rien sous le sol, pas de saut d'une image à la suivante, pas de main qui se retourne. usage : verifier_familles.py [id…]
import sys, os; ICI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, ICI)
W = os.environ.get("WAN", os.path.expanduser("~/wan"))      # les modèles (telecharger.sh) et, dans prog/, ce qui est calculé
import numpy as np, regles, exos, mouvement as mv; from familles import _corps
c = _corps(); reste = regles.charger(set(sys.argv[1:]) or None);  B = regles.ligne(None); mauvais = []
NOMS = "nez nuque épauleD coudeD poignetD épauleG coudeG poignetG hancheD genouD chevilleD hancheG genouG chevilleG oeilD oeilG oreilleD oreilleG orteilsG orteilsD".split()
for nom, e in exos.EXOS.items():
    if e["id"] not in B: continue
    N = e.get('images', 29)
    try: P = [e["geste"](c, mv.doux(i / (N - 1))) for i in range(N)]
    except Exception as x: mauvais.append((99, nom, B[e["id"]][2], "PLANTE " + repr(x)[:90])); continue
    J = np.stack([p.J for p in P]); d = []
    if not np.isfinite(J).all(): d.append((9, "valeurs folles"))
    bas = J[:, :, 1].min(0); k = int(bas.argmin())
    if bas[k] < -.035: d.append((-bas[k] * 10, f"{NOMS[k]} à {bas[k]:.2f} m sous le sol"))
    v = np.linalg.norm(np.diff(J, axis=0), axis=2); i, k = np.unravel_index(v.argmax(), v.shape)
    if v[i, k] > .17: d.append((v[i, k] * 3, f"{NOMS[k]} saute de {v[i, k]:.2f} m à l'image {i}"))
    for m, cote in ((0, "D"), (1, "G")):
        n = np.stack([p.prise[m][3] for p in P]); t = np.stack([p.prise[m][2] for p in P]); a = max(np.degrees(np.arccos(np.clip((x[1:] * x[:-1]).sum(1), -1, 1))).max() for x in (n, t))
        if a > 62: d.append((a / 60, f"main {cote} tourne de {a:.0f}° d'un coup"))
        g = J[:, 9 + 3 * m]; vg = np.linalg.norm(np.diff(g, axis=0), axis=1).max()
    if d: mauvais.append((max(x[0] for x in d), nom, B[e["id"]][2], " ; ".join(x[1] for x in d)))
for x in sorted(mauvais, reverse=True)[:int(os.environ.get("N", 70))]: print(f"{x[1]:<14.14} {x[2][:44]:<44} {x[3]}")
print(len(exos.EXOS), "décrits ;", len(reste), "sans règle ;", len(mauvais), "à revoir")
