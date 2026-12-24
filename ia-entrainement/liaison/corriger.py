# Corriger le total annoncé : facteur, facteur + constante (aliments oubliés, gras invisible), facteur selon le nombre
# d'aliments. Réglages choisis sur 4/5 des repas, mesurés sur le 1/5 restant (5 plis, 20 tirages).
import random, sys
import os
from statistics import median
S = os.environ.get("BANC", "travail")  # le dossier de travail : banc/, gemma3e/, essai/run3/ (voir LISEZMOI)
sys.path.insert(0, f"{S}/banc")
import evaluer as ev
repas, _ = ev.charger()
X = [(ev.total(x, valeurs="melange", tau=0.7, w=0.75), len(x["al"]), x["vrai"]["kcal"], x["source"]) for x in repas]

def pred(m, p, x, n):
    if m == "aucune": return x
    if m == "marge": return None
    if m == "k": return p[0] * x
    if m == "affine": return p[0] * x + p[1]
    if m == "k_n": return (p[0] if n == 1 else p[1]) * x
GRILLE = {"aucune": [()], "k": [(0.8 + 0.05 * i,) for i in range(21)],
          "affine": [(0.8 + 0.05 * i, b) for i in range(13) for b in range(0, 301, 25)],
          "k_n": [(a, b) for a in [0.9 + 0.1 * i for i in range(12)] for b in [0.8 + 0.05 * i for i in range(13)]]}

def cv(m, tirages=20, plis=5):
    erreurs = [[] for _ in X]
    choix = []
    for t in range(tirages):
        idx = list(range(len(X))); random.Random(t).shuffle(idx)
        for p in range(plis):
            te = set(idx[p::plis]); ap = [X[i] for i in idx if i not in te]
            best = min(GRILLE[m], key=lambda q: sum(abs(pred(m, q, x, n) - v) for x, n, v, _ in ap))
            choix.append(best)
            for i in te:
                x, n, v, _ = X[i]; erreurs[i].append(pred(m, best, x, n) - v)
    e = [sum(l) / len(l) for l in erreurs]   # erreur moyenne du repas sur les tirages
    return e, choix

base = [x - v for x, n, v, _ in X]
print(f"{len(X)} repas")
for m in ("aucune", "k", "affine", "k_n"):
    e, choix = cv(m)
    ae = [abs(v) for v in e]; pc = [abs(v) / max(X[i][2], 1) * 100 for i, v in enumerate(e)]
    d = [abs(a) - abs(b) for a, b in zip(e, base)]
    rnd = random.Random(3); bs = sorted(sum(d[rnd.randrange(len(d))] for _ in d) / len(d) for _ in range(3000))
    c = max(set(choix), key=choix.count)
    print(f"{m:7} moy {sum(ae)/len(ae):5.0f}  méd {median(ae):5.0f}  % {sum(pc)/len(pc):6.1f}  biais {sum(e)/len(e):+5.0f}  ≤20% {sum(p<=20 for p in pc)/len(pc)*100:5.1f}"
          f"   écart {sum(d)/len(d):+5.1f} [{bs[75]:+5.1f}, {bs[2924]:+5.1f}]   réglage le plus choisi {tuple(round(v, 2) for v in c)}")
