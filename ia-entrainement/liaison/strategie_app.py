# La liaison de l'app (LiaisonIA.swift) face à l'IA brute et aux anciennes façons de faire, pour une ou plusieurs versions
# de Gemma : `strategie_app.py reponses_3e.jsonl reponses_4e.jsonl`. À repasser quand un nouvel entraînement est adopté.
import json, os, random, sys
from statistics import median
S = os.environ.get("BANC", "travail")  # le dossier de travail (voir LISEZMOI)
import ciqual_lien
import evaluer as ev

ECART = 2.0        # RepasDetecte.ecartMaxBase

def cru_douteux(a):
    """Sans cuisson dans le nom, une entrée crue à plus d'un facteur 2 de l'estimation n'est pas prise."""
    nom = ciqual_lien.cuissons(ciqual_lien.mots(a["ref"][1]["nom"]))
    return "cru" in nom and not ciqual_lien.cuissons(ciqual_lien.mots(a["nom"])) and a["kcal"] > 0 and a["ref"][1]["kcal"] > 0 \
        and not 1 / ECART <= a["ref"][1]["kcal"] / a["kcal"] <= ECART

def total(x, champ, ciqual, marge, garde):
    t = 0.0
    for a in x["al"]:
        g = a["g"] * (1 + ev.marge_app(a["marge"]) / 100) if marge else a["g"]
        ref = ciqual and a["ref"] and a["ref"][0] >= ciqual_lien.SEUIL and not (garde and cru_douteux(a))
        t += g * (a["ref"][1][champ] if ref else a[champ]) / 100
    return t

FACONS = [("IA brute", (False, False, False)), ("grammes + marge, valeurs IA", (False, True, False)),
          ("grammes + marge, CIQUAL", (True, True, False)), ("app : grammes IA, CIQUAL si le même", (True, False, True))]
for fichier in sys.argv[1:]:
    os.environ["REPONSES"] = fichier
    repas, illisibles = ev.charger()
    print(f"\n### {os.path.basename(fichier)} : {len(repas)} repas lisibles, {len(illisibles)} illisibles")
    for champ, unite in (("kcal", "kcal"), ("p", "g de protéines")):
        ref = None
        for nom, f in FACONS:
            e = [total(x, champ, *f) - x["vrai"][champ] for x in repas]
            ae = [abs(v) for v in e]; pc = [100 * a / max(x["vrai"][champ], 1) for a, x in zip(ae, repas)]
            ref = ref or ae
            d, lo, hi = ev.bootstrap(ref, ae)
            print(f"  {unite:15} {nom:40} moy {sum(ae)/len(ae):6.1f}  méd {median(ae):6.1f}  {sum(pc)/len(pc):6.1f} %  biais {sum(e)/len(e):+7.1f}"
                  f"  ≤20 % {100*sum(p <= 20 for p in pc)/len(pc):5.1f}  écart {d:+6.1f} [{lo:+6.1f}, {hi:+6.1f}]")
