# Un geste, prêt pour les cartes : l'image de départ et les dessins de pose. usage : preparer_ferme.py <nom d'exos.py, ou identifiant de la bibliothèque> <clé>
# -> $WAN/prog/<clé>-entrees.npz, et $SORTIE/poses/<clé>.npz pour l'assemblage
import os, sys, shutil, numpy as np
VIDEOS = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, VIDEOS); W = os.environ["WAN"]
import mouvement as mv, exos, regles, poses_fichier
from corps_encre import corps_mesure, reference
nom, cle = sys.argv[1:3]; entier = "entier" in sys.argv[3:]      # l'IA dessine tout, machine comprise, d'après le croquis (croquis_scene.py)
nom in exos.EXOS or regles.charger({nom}); e = exos.EXOS[nom]; c = corps_mesure()
if entier: import croquis_scene; croquis_scene.regler(nom)
F = e.get("images", 29); v = exos.Vue(e, c, *([30000] if os.environ.get("FERME_ESSAI") else [])); L, H = v.L, v.H; F = 5 if os.environ.get("FERME_ESSAI") else F
AM = 3 if entier and F > 12 else 0      # les trois premières images de l'IA ont un halo et des couleurs qui se cherchent : le geste y attend, et l'assemblage les enlève
q = [mv.doux(max(0, i - AM) / (F - 1 - AM)) for i in range(F)]
if entier: libre = []; cr, im, cam = croquis_scene.scene(nom, q, 30000 if os.environ.get("FERME_ESSAI") else int(os.environ.get("FERME_PIXELS", 344000)), c, libre); H, L = cr.shape[1:3]
m = [e["geste"](c, x) for x in (0, .5, 1)]; t = np.mean([(lambda J: J[1] - (J[8] + J[11]) / 2)(v.voir(p.J)[:, :2]) for p in m], 0)      # où va le buste, du bassin à la nuque
haut = np.mean([(p.J[10] + p.J[13] - p.J[8] - p.J[11])[1] / 2 for p in m]) > .15      # les pieds plus hauts que le bassin (la presse) : debout, le modèle y voit une deuxième personne
couche = 0 if e.get("buste") or not e.get("allonge") and L < (1.2 if haut else 1.45) * H or abs(t[0]) < .8 * abs(t[1]) else 90 if t[0] < 0 else -90      # allongé dans une image large : le personnage se montre couché, du même côté
miroir = bool(couche and e.get("profil") and (np.mean([p.regard[1] for p in m]) > 0) == (couche > 0))
a = np.asarray(reference(L, H, e["vue"], e["muscles"], (242, 234, 219), .60 if e.get("buste") else 1, e.get("profil", False), e.get("mains") == "ouvertes", couche, miroir))
poses = [e["geste"](c, x) for x in q]; im = im if entier else np.stack([mv.dessiner(L, H, v.corps(p), v.mains(p)) for p in poses])
S = os.environ.get("SORTIE", W + "/prog") + "/poses"; os.makedirs(S, exist_ok=True); poses_fichier.garder(f"{S}/{cle}.npz", v, poses, q)
if entier: z = dict(np.load(f"{S}/{cle}.npz")); np.savez_compressed(f"{S}/{cle}.npz", **z, cadre=np.array(cam[6]), amorce=AM)      # le cadre de toute la scène, pour l'assemblage
np.savez(f"{W}/prog/{cle}-entrees.npz", a=a, im=im, **(dict(cr=cr, libre=np.stack(libre), cadre=np.array(cam[6])) if entier else {}), cle="|".join(map(str, (e["vue"], sorted(e["muscles"].items()), e.get("buste"), e.get("profil"), e.get("mains"), round(6 * L / H), couche, miroir))))
shutil.copy(exos.__file__, f"{W}/prog/{cle}-exos.py"); print("prêt", nom, L, "x", H, "x", F, couche)
