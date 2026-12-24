# Les vecteurs qui vérifient que ReferenceAliments.swift trouve exactement comme ciqual_lien.py
# (ios-natif/Coeur/Tests/AskesisCoeurTests/Vecteurs/reference-ciqual.json) : les noms donnés par Gemma
# sur les repas de test, les vrais noms de ces repas, et quelques cas choisis.
import json, os, sys
import ciqual_lien, evaluer as ev

S = os.environ.get("BANC", "travail")  # le dossier de travail : banc/, gemma3e/, essai/run3/ (voir LISEZMOI)
table = ciqual_lien.charger()
noms = set()
for l in open(f"{S}/banc/reponses.jsonl"):
    al = ev.aliments_ia(json.loads(l)["reponse"]) or []
    noms |= {a["nom"] for a in al if a["nom"]}
for e in json.load(open(f"{S}/banc/test.json")):
    noms |= {a["name"] for a in e["vrais_aliments"]}
noms |= {"cuisse de poulet grillée sans peau", "aile de poulet frite", "blanc de poulet cuit", "pâtes cuites", "Pâté de campagne",
         "saumon cuit à l'huile", "steak", "huile d'olive", "pomme", "œuf frit", "Crème brûlée", "12 nuggets", "riz au lait", "", "de la"}
vecteurs = []
for n in sorted(noms):
    r = table.chercher(n, 3)
    vecteurs.append({"nom": n, "top": [[e["code"], round(s, 6)] for s, e in r]})
sortie = sys.argv[1] if len(sys.argv) > 1 else f"{S}/banc/vecteurs_ciqual.json"
json.dump(vecteurs, open(sortie, "w"), ensure_ascii=False)
print(len(vecteurs), "noms ;", sum(1 for v in vecteurs if v["top"]), "trouvés")
