# D'où vient l'erreur : poids total, densité (kcal par gramme), aliments ; et ce que la liaison change à la densité.
import json, sys
import os
from statistics import median
S = os.environ.get("BANC", "travail")  # le dossier de travail : banc/, gemma3e/, essai/run3/ (voir LISEZMOI)
sys.path.insert(0, f"{S}/banc")
import evaluer as ev
repas, _ = ev.charger()
test = {e["plat"]: e for e in json.load(open(f"{S}/banc/test.json"))}
def q(v): return f"{median(v):6.2f}"
lignes = {}
for x in repas:
    e = test[x["plat"]]
    vg, vk = e["vrai_grammes"], e["vrai_kcal"]
    pg = sum(a["g"] for a in x["al"])
    pk = ev.total(x)
    dens_v = vk / max(vg, 1)
    dens = {v: ev.total(x, valeurs=v, tau=0.6) / max(pg, 1) for v in ("ia", "ref")}
    s = x["source"]
    l = lignes.setdefault(s, {"rg": [], "rd_ia": [], "rd_ref": [], "n_vrai": [], "n_ia": [], "rk": []})
    l["rg"].append(pg / max(vg, 1)); l["rk"].append(pk / max(vk, 1))
    l["rd_ia"].append(dens["ia"] / dens_v if dens_v > 0 else 1); l["rd_ref"].append(dens["ref"] / dens_v if dens_v > 0 else 1)
    l["n_vrai"].append(len(e["vrais_aliments"])); l["n_ia"].append(len(x["al"]))
print(f"{'source':22} {'n':>4}  poids IA/vrai  densité IA/vrai  densité CIQUAL/vrai  kcal IA/vrai  aliments vrais / IA (médianes)")
tous = {k: [] for k in ("rg", "rd_ia", "rd_ref", "rk", "n_vrai", "n_ia")}
for s, l in sorted(lignes.items()):
    for k in tous: tous[k] += l[k]
    print(f"{s:22} {len(l['rg']):4}  {q(l['rg'])}         {q(l['rd_ia'])}           {q(l['rd_ref'])}          {q(l['rk'])}      {median(l['n_vrai']):.0f} / {median(l['n_ia']):.0f}")
l = tous
print(f"{'Toutes':22} {len(l['rg']):4}  {q(l['rg'])}         {q(l['rd_ia'])}           {q(l['rd_ref'])}          {q(l['rk'])}      {median(l['n_vrai']):.0f} / {median(l['n_ia']):.0f}")
# Écart absolu de densité (|log ratio|) : l'IA contre CIQUAL quand l'aliment est trouvé.
import math
d_ia = [abs(math.log(max(r, 1e-3))) for r in tous["rd_ia"]]; d_ref = [abs(math.log(max(r, 1e-3))) for r in tous["rd_ref"]]
print("écart de densité médian (|log|) — IA :", round(median(d_ia), 3), "· CIQUAL :", round(median(d_ref), 3))
