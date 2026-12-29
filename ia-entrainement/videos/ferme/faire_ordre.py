# L'ordre de travail de la ferme : les grands classiques, puis tout le reste de la bibliothèque, les plus courants d'abord ; un seul calcul pour deux exercices identiques.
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
vus, memes, suite = {}, [], []
for i in sorted(B, key=lambda i: i not in faits and i not in nommes): vus.setdefault((net(B[i][2]), B[i][5]), []).append(i)
for g in vus.values(): memes += [(x, g[0]) for x in g[1:]]
doubles = {x for x, _ in memes}; classiques = [n for n, e in exos.EXOS.items() if e["id"] not in faits and "tour" in e]
restent = [i for i in B if i not in faits and i not in nommes and i not in doubles]; pos = {i: k for k, i in enumerate(restent)}
par = {}
for i in sorted(restent, key=lambda i: (rang(B[i]), pos[i])): par.setdefault((rang(B[i]) + 4 * (i in CACHES), B[i][3]), []).append(i)
for r in range(8):       # les muscles à tour de rôle : chaque heure de calcul sert tout le corps
    files = [v for (k, _), v in sorted(par.items()) if k == r]
    while any(files): suite += [f.pop(0) for f in files if f]
tete = open(ICI + "/ordre.txt", encoding="utf-8").read().split("\n"); entete = [l for l in tete if l.startswith("#")]; deja = [l for l in tete if l and not l.startswith("#") and l.split()[0] in exos.EXOS]
open(ICI + "/ordre.txt", "w", encoding="utf-8").write("\n".join(entete + deja + suite) + "\n"); open(VIDEOS + "/memes_gestes.tsv", "w", encoding="utf-8").write("".join(f"{a}\t{b}\n" for a, b in sorted(memes)))
print(len(deja), "classiques,", len(suite), "autres,", len(memes), "identiques")
