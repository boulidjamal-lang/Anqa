# Les vecteurs qui vérifient que ReferenceAliments.swift trouve exactement comme ciqual_lien.py
# (ios-natif/Coeur/Tests/AskesisCoeurTests/Vecteurs/reference-ciqual.json), sur les noms de noms.txt : ceux que Gemma a
# appris ou donnés sur les repas de test, une liste d'aliments courants, et des cas choisis.
# Usage : BANC=<dossier de travail> python vecteurs_swift.py <reference-ciqual.json>
import json, os, sys
import ciqual_lien

ici = os.path.dirname(os.path.abspath(__file__))
table = ciqual_lien.charger()
noms = open(f"{ici}/noms.txt", encoding="utf-8").read().split("\n")[:-1]
vecteurs = []
for n in noms:
    pris = table.prendre(n)
    vecteurs.append({"nom": n, "top": [[e["code"], round(s, 6), int(meme)] for s, e, meme in table.chercher(n, 3)],
                     "pris": pris[1]["code"] if pris else None})
json.dump(vecteurs, open(sys.argv[1], "w"), ensure_ascii=False, separators=(",", ":"))
print(len(vecteurs), "noms ;", sum(1 for v in vecteurs if v["top"]), "trouvés ;", sum(1 for v in vecteurs if v["pris"]), "pris d'office")
