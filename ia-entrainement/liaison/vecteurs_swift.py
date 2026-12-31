# Les vecteurs qui vérifient que ReferenceAliments.swift trouve exactement comme ciqual_lien.py
# (ios-natif/Coeur/Tests/AskesisCoeurTests/Vecteurs/reference-ciqual.json), sur les noms de noms.txt : ceux que Gemma a
# appris ou donnés sur les repas de test (avec, après des tabulations, ce qu'il en dit pour 100 g : calories, protéines, glucides,
# lipides, la réponse du milieu), une liste d'aliments courants, et des cas choisis.
# Usage : BANC=<dossier de travail> python vecteurs_swift.py <reference-ciqual.json>
import json, os, sys
import ciqual_lien

ici = os.path.dirname(os.path.abspath(__file__))
table = ciqual_lien.charger()
vecteurs = []
for ligne in open(f"{ici}/noms.txt", encoding="utf-8").read().split("\n")[:-1]:
    n, *ia = ligne.split("\t")
    ia, pris = [float(x) for x in ia] or [0.0] * 4, table.prendre(n)
    compte, corrige = table.compter(n, *ia), table.corriger(n, *ia)
    vecteurs.append({"nom": n, "top": [[e["code"], round(s, 6), int(meme)] for s, e, meme in table.chercher(n, 3)],
                     "pris": pris[1]["code"] if pris else None, "ia": ia, "propose": [e["code"] for _, e, _ in table.proposer(n, ia[0])],
                     "compte": compte and compte["code"], "corrige": corrige and corrige["code"]})
json.dump(vecteurs, open(sys.argv[1], "w"), ensure_ascii=False, separators=(",", ":"))
print(len(vecteurs), "noms ;", sum(1 for v in vecteurs if v["top"]), "trouvés ;", sum(1 for v in vecteurs if v["pris"]), "pris d'office ;",
      sum(1 for v in vecteurs if v["corrige"]), "aux valeurs impossibles")
