# L'ordre de travail de la ferme : tout est dessiné en entier par l'IA (e=1). Le programme de l'utilisateur, les grands classiques, les gestes qui étaient faux, ceux que l'app montre déjà
# (leur machine était posée par une formule), puis tout le reste de la bibliothèque, les plus courants d'abord ; un seul calcul pour deux exercices identiques.
# usage : faire_ordre.py -> ferme/ordre.txt et memes_gestes.tsv (l'exercice, celui dont il prend le geste)
import os, re, sys
ICI = os.path.dirname(os.path.abspath(__file__)); VIDEOS = os.path.dirname(ICI); sys.path.insert(0, VIDEOS); import regles, exos
APP = VIDEOS + "/../../ios-natif/App/GestesEncre"; faits = {f[:-6] for f in os.listdir(APP) if f.endswith(".geste")}
B = regles.ligne(None); nommes = {e["id"]: n for n, e in exos.EXOS.items()}; R = regles.R
net = lambda n: re.sub(r"[^a-z0-9]+", " ", n.lower().replace("’", "'")).strip().rstrip("s")
def rang(l):
    """0 : charges et machines ; 1 : poids du corps, kettlebell, élastique ; 2 : sauts, cardio, haltérophilie, gymnastique ; 3 : étirements et yoga."""
    r = regles.regle_de(l); etire = re.search(r"stretch|pose$|pose |yoga|fold|dog|warrior|salutation|\bcars\b|hold$|roll |switch|swing", l[2].lower())
    return 3 if etire and l[5] in ("poids_corps", "autre", "elastique") else 2 if r >= regles.BORNES["regles_poses"] else 0 if l[5] in ("barre", "haltere", "poulie", "machine") else 1
_s = open(VIDEOS + "/../../ios-natif/Coeur/Sources/AskesisCoeur/BibliothequeBase.swift", encoding="utf-8").read(); _i = _s.index('"""', _s.index("static let retires")); CACHES = {l.split("\t")[0].strip() for l in _s[_i + 3:_s.index('"""', _i + 3)].split("\n") if "\t" in l}      # l'app ne les affiche plus : après tous les autres
TOUR = 1      # le tour en cours : un geste refait plus tard s'écrit « e=2 » sur sa ligne
vus, memes, suite = {}, [], []; classiques = [e["id"] for n, e in exos.EXOS.items() if e["id"] in B]; redessiner = open(VIDEOS + "/a-redessiner.txt", encoding="utf-8").read().split()
for i in sorted(B, key=lambda i: (i not in classiques, i in CACHES, i not in redessiner, i not in faits)): vus.setdefault((net(B[i][2]), B[i][5]), []).append(i)
for g in vus.values(): memes += [(x, g[0]) for x in g[1:]]
doubles = {x for x, _ in memes}; pris = set()
def ajouter(L): [(suite.append(i), pris.add(i)) for i in L if i in B and i not in pris and i not in doubles]
ajouter(classiques); ajouter(i for i in redessiner if i not in CACHES)
restent = [i for i in B if i not in pris and i not in doubles]; pos = {i: k for k, i in enumerate(restent)}; par = {}
for i in sorted(restent, key=lambda i: (rang(B[i]), pos[i])): par.setdefault((rang(B[i]) + 4 * (i in CACHES), B[i][3]), []).append(i)
fin = len(suite)
for r in range(8):       # les muscles à tour de rôle : chaque heure de calcul sert tout le corps
    if r == 4: visibles = len(suite)
    files = [v for (k, _), v in sorted(par.items()) if k == r]
    while any(files): ajouter([f.pop(0) for f in files if f])
L = [f"{nommes.get(i, i)} e={TOUR}" for i in suite]; L.insert(visibles, "# les exercices que l'app n'affiche plus")
open(ICI + "/ordre.txt", "w", encoding="utf-8").write("# un exercice par ligne, dessiné en entier par l'IA ; « graine=5 » : un autre tirage ; « e=2 » : refait d'après un croquis corrigé\n" + "\n".join(L) + "\n"); open(VIDEOS + "/memes_gestes.tsv", "w", encoding="utf-8").write("".join(f"{a}\t{b}\n" for a, b in sorted(memes)))
print(len(classiques), "classiques,", fin - len(classiques), "à redessiner,", visibles - fin, "autres affichés,", len(suite) - visibles, "cachés,", len(memes), "identiques")
