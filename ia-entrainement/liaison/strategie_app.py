# La liaison de l'app (LiaisonIA.swift) face à l'IA brute et aux anciennes façons de faire, pour une ou plusieurs versions
# de Gemma : `strategie_app.py reponses_3e.jsonl reponses_4e.jsonl`. À repasser quand un nouvel entraînement est adopté.
import json, os, random, sys
from statistics import median
S = os.environ.get("BANC", "travail")  # le dossier de travail (voir LISEZMOI)
import ciqual_lien
import evaluer as ev

table = ciqual_lien.charger()

def app(a, champ, entiers=True):
    """Les grammes et la valeur pour 100 g que l'app compte pour un aliment (RepasDetecte.lier, sans base personnelle)."""
    e = table.compter(a["nom"], a["kcal"], a["p"], a["c"], a["f"])
    return ciqual_lien.portion(a["nom"], a["g"]) if entiers else a["g"], (e or a)[champ]

def ciqual(a, champ):
    return a["ref"][1][champ] if a["ref"] and a["ref"][0] >= ciqual_lien.SEUIL else a[champ]

def avec_marge(a): return a["g"] * (1 + ev.marge_app(a["marge"]) / 100)

FACONS = [("IA brute", lambda a, c: (a["g"], a[c])), ("grammes + marge, valeurs IA", lambda a, c: (avec_marge(a), a[c])),
          ("grammes + marge, CIQUAL", lambda a, c: (avec_marge(a), ciqual(a, c))),
          ("app sans la règle des plats entiers", lambda a, c: app(a, c, entiers=False)), ("app", app)]

def total(x, champ, facon):
    return sum(g * v / 100 for g, v in (facon(a, champ) for a in x["al"]))

for fichier in sys.argv[1:]:
    os.environ["REPONSES"] = fichier
    repas, illisibles = ev.charger()
    print(f"\n### {os.path.basename(fichier)} : {len(repas)} repas lisibles, {len(illisibles)} illisibles")
    for champ, unite in (("kcal", "kcal"), ("p", "g de protéines")):
        ref = None
        for nom, f in FACONS:
            e = [total(x, champ, f) - x["vrai"][champ] for x in repas]
            ae = [abs(v) for v in e]; pc = [100 * a / max(x["vrai"][champ], 1) for a, x in zip(ae, repas)]
            ref = ref or ae
            d, lo, hi = ev.bootstrap(ref, ae)
            print(f"  {unite:15} {nom:40} moy {sum(ae)/len(ae):6.1f}  méd {median(ae):6.1f}  {sum(pc)/len(pc):6.1f} %  biais {sum(e)/len(e):+7.1f}"
                  f"  ≤20 % {100*sum(p <= 20 for p in pc)/len(pc):5.1f}  écart {d:+6.1f} [{lo:+6.1f}, {hi:+6.1f}]")
