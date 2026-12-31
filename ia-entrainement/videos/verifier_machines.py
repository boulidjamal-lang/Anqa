# Contrôle de toutes les machines : aucun levier, manche ou barre ne change de longueur pendant le mouvement, aucun bâti ne glisse sur le sol. usage : verifier_machines.py [motif sur le nom anglais]
import sys, os, re, numpy as np; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import regles, exos as X, materiel as mt; from familles import _corps; from multiprocessing import Pool
regles.charger(); B = regles.ligne(None); M = re.compile(sys.argv[1] if len(sys.argv) > 1 else "."); CABLE = .0125      # plus fin : un câble, une corde, un élastique
def un(k):
    e = X.EXOS[k]
    if e["id"] not in B or not M.search(B[e["id"]][2].lower()): return None
    n = B[e["id"]][2].strip(); c = _corps(); L = []
    try:
        for q in (0, .25, .5, .75, 1): r = mt.Releve(); mt.MATERIEL[k](r, r, r, e["geste"](c, q), q, {"pres": 0}); L.append([(np.array(a, float), np.array(b, float), float(t)) for a, b, t in r.tubes])
    except Exception as x: return 9., n, "PLANTE " + repr(x)[:90]
    if len({len(l) for l in L}) != 1 or not L[0]: return None
    d = []
    for j, (_, _, ray) in enumerate(L[0]):
        l = [float(np.linalg.norm(x[j][0] - x[j][1])) for x in L]
        if ray > CABLE and max(l) - min(l) > .035: d.append((max(l) - min(l), f"une barre passe de {min(l):.2f} à {max(l):.2f} m"))
        for b in (0, 1):
            P = np.array([x[j][b] for x in L]); g = float(np.ptp(P, 0).max())
            if ray >= .017 and P[:, 1].max() < .10 and g > .03: d.append((g, f"un pied du bâti glisse de {g:.2f} m"))
    return (max(d)[0], n, max(d)[1]) if d else None
if __name__ == "__main__":
    with Pool(4) as p: R = sorted((x for x in p.map(un, [k for k in X.EXOS if not k.startswith("essai")], 8) if x), reverse=True)
    for x in R: print(f"{x[1][:46]:<46} {x[2]}")
    print(len(R), "à revoir (attendus : cordes, rouleaux et barres qui roulent au sol)")
