# Les assiettes de test du 3e entraînement (mêmes tirages que sur Kaggle), avec leurs vraies valeurs.
import json, sys, time
import os
S = os.environ.get("BANC", "travail")  # le dossier de travail : banc/, gemma3e/, essai/run3/ (voir LISEZMOI)
nb = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Gemma_repas_Askesis.ipynb")))
cel = {''.join(c['source']).split('\n')[0]: ''.join(c['source']) for c in nb['cells'] if c['cell_type'] == 'code'}
cellule = lambda d: next(v for k, v in cel.items() if k.startswith(d))
import torch
TRAVAIL = f"{S}/essai/run3"
g = {"TRAVAIL": TRAVAIL, "GRAINE": 3407, "NB_ENTRAINEMENT": 1, "NB_ASSIETTES_TEST": 120, "torch": torch, "display": lambda x: None,
     "liberer": lambda *_: None,
     "AJOUT_SNAPME": True, "AJOUT_NUTRITIONVERSE": True, "AJOUT_JFB": True, "AJOUT_FPB": False, "AJOUT_SF45": True, "AJOUT_COTES": True,
     "NB_COTES": (1, 40), "REPETER_SNAPME": 1,
     "NB_AUTRES": {"SNAPMe": (1, 40), "NutritionVerse-Real": (1, 30), "JFB": (1, 60), "FPB": (0, 0), "SimpleFood45": (1, 10)}}
for titre in ("#@title 4.", "#@title 4 bis."):
    t = time.time(); exec(cellule(titre), g); print(titre, round(time.time() - t), "s", flush=True)
src = cellule("#@title 4 ter.").replace("TRADUCTEUR = traduire_lot", "TRADUCTEUR = lambda noms: [n for n in noms]")
exec(src, g)
t = time.time(); exec(cellule("#@title 4 quater."), g); print("4 quater", round(time.time() - t), "s", flush=True)
exec(cellule("#@title 5."), g)
T = g["TEST"]
sortie = []
for e in T:
    p = g["PLATS"][e["plat"]]
    sortie.append({"plat": e["plat"], "source": e["source"], "photo": e["photo"], "consigne": e["consigne"],
                   "vrai_kcal": p["kcal"], "vrai_grammes": p["grammes"], "vrais_aliments": p.get("liste") or json.loads(e["reponse"])["aliments"]})
json.dump(sortie, open(f"{S}/banc/test.json", "w"), ensure_ascii=False)
from collections import Counter
print(len(sortie), Counter(e["source"] for e in sortie))
