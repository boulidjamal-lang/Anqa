# Un geste, prêt pour les cartes : l'image de départ et les dessins de pose. usage : preparer_ferme.py <nom d'exos.py> <clé>  -> $WAN/prog/<clé>-entrees.npz
import os, sys, shutil, numpy as np
VIDEOS = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, VIDEOS); W = os.environ["WAN"]
import mouvement as mv, exos, regles
from corps_encre import corps_mesure, reference
nom, cle = sys.argv[1:3]; nom in exos.EXOS or regles.charger({nom}); e = exos.EXOS[nom]; c = corps_mesure(); F = e.get("images", 29); v = exos.Vue(e, c, *([30000] if os.environ.get("FERME_ESSAI") else [])); L, H = v.L, v.H; F = 5 if os.environ.get("FERME_ESSAI") else F
a = np.asarray(reference(L, H, e["vue"], e["muscles"], (242, 234, 219), .60 if e.get("buste") else 1, e.get("profil", False), e.get("mains") == "ouvertes"))
poses = [e["geste"](c, mv.doux(i / (F - 1))) for i in range(F)]; im = np.stack([mv.dessiner(L, H, v.corps(p), v.mains(p)) for p in poses])
np.savez(f"{W}/prog/{cle}-entrees.npz", a=a, im=im, cle="|".join(map(str, (e["vue"], sorted(e["muscles"].items()), e.get("buste"), e.get("profil"), e.get("mains"), round(6 * L / H)))))
shutil.copy(exos.__file__, f"{W}/prog/{cle}-exos.py"); print("prêt", nom, L, "x", H, "x", F)
