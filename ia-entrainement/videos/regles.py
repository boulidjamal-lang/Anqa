# Toutes les règles : du nom d'un exercice de la bibliothèque à sa vidéo. `charger()` inscrit dans EXOS, MATERIEL et SCENES ceux qu'elles savent décrire.
import importlib.util
from regles_haut import *
from regles_haut import R
BORNES = {}      # où commencent, dans la liste, les règles de chaque fichier
for _m in ("regles_bas", "regles_sol", "regles_poses", "regles_fin", "regles_sw"):
    BORNES[_m] = len(R)
    if importlib.util.find_spec(_m): __import__(_m)

def ligne(id_, B=[]):
    if not B:
        d = os.path.dirname(os.path.abspath(__file__)); f = next((x for x in (d + "/bibliotheque.tsv", d + "/../../ios-natif/Coeur/Sources/AskesisCoeur/BibliothequeBase.swift") if os.path.exists(x))); B.append({k[0]: k for k in (l.split("\t") for l in open(f, encoding="utf-8").read().split("\n") if re.match(r"^(e\d+|sw-)\S*\t", l) and l.count("\t") >= 7)})
    return B[0] if id_ is None else B[0][id_]
def decrire(l):
    """La première règle qui convient à cette ligne de la bibliothèque. -> (geste, matériel, tour, plongée, options) ou None"""
    n = l[2].lower()
    for motif, mus, eq, f in R:
        if motif.search(n) and (mus is None or l[3] in mus) and (eq is None or l[5] in eq):
            r = f(l, n)
            if r is not None and r[0] is not None: return r
    return None
def regle_de(l):
    """Le rang de la règle qui décrit cette ligne."""
    n = l[2].lower(); return next((k for k, (motif, mus, eq, f) in enumerate(R) if motif.search(n) and (mus is None or l[3] in mus) and (eq is None or l[5] in eq) and (lambda r: r is not None and r[0] is not None)(f(l, n))), len(R))
# les angles (tour, plongee) corrigés après avoir vu la vidéo : le muscle qui travaille ne se voyait pas (« face » en troisième : ne pas passer derrière, le dossier cacherait tout)
ANGLES = {**{i: (-60, 8, "face") for i in ("e108", "e313")}, **{i: (60, 8, "face") for i in ("e103", "sw-abduction-de-la-hanche-assis", "e238", "sw-adduction-des-hanches-assis", "e397", "e398")}, "sw-roulement-des-fessiers": (-118, 11), **{i: (118, 24) for i in ("sw-coquilles-avec-bande-elastique-en-position-allongee", "sw-coquille-en-decubitus-lateral", "e1009", "e1032", "e1033")},
          "sw-rowing-unilateral-avec-haltere-en-appui-sur-scapula-en-flexion-du-tronc": (-142, 20),
          "e255": (-68, 7, "face"), "sw-extension-des-mollets-a-la-machine-a-squat-hack": (-84, 6, "face"), "sw-curl-des-biceps-a-la-poulie-en-position-allongee": (-118, 14, "face"), "sw-pression-debout-circulaire": (20, 5, "face"),
          "sw-curl-biceps-unilateral-a-la-cable": (-34, 4, "face"), "sw-extension-des-triceps-a-la-poulie-croisee": (150, 4), **{i: (72, 4, "face") for i in ("sw-extension-des-triceps-a-un-bras-a-la-poulie", "sw-extension-triceps-unilaterale-en-prise-inversee-a-la-poulie")},
          "e1085": (-104, 6), "sw-extension-du-dos-avec-haltere": (-126, 8), "sw-rotation-du-tronc-a-la-machine-assise": (-34, 6, "face")}
def charger(ids=None, sauf=()):
    """Inscrit les exercices de la bibliothèque qu'une règle sait décrire. -> ceux qui restent"""
    reste = []; deja = {e["id"] for e in EXOS.values()}
    for i, l in ligne(None).items():
        if (ids and i not in ids) or i in deja or i in sauf: continue
        r = decrire(l)
        if r is None: reste.append(l); continue
        g, m, tour, pl, k = r; k = dict(k); 
        if i in ANGLES: tour, pl, *vue = ANGLES[i]; k = {**k, "vue": vue[0] if vue else None}
        inscrire(l, g, m, tour, pl, **k)
    return reste
