# Mêmes repas avec et sans la liste des aliments habituels : noms recopiés de la liste, aliments présents, erreur.
import json, os, random, re, unicodedata
import evaluer as ev
# La même liste que habitudes.py (l'importer lancerait le modèle).
HABITUDES = re.search(r"HABITUDES = (.*?)\[:300\]", open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "habitudes.py")).read(), re.S).group(1)
HABITUDES = eval(HABITUDES, {})[:300]

S = os.environ.get("BANC", "travail")
norme = lambda t: re.sub(r"[^a-z0-9 ]+", " ", unicodedata.normalize("NFKD", t.lower()).encode("ascii", "ignore").decode()).split()
liste = [" ".join(norme(h)) for h in HABITUDES.split(" ; ")]
test = {e["plat"]: e for e in json.load(open(f"{S}/banc/test.json"))}
sans = {r["plat"]: r for r in map(json.loads, open(f"{S}/banc/reponses.jsonl"))}
avec = [json.loads(l) for l in open(f"{S}/banc/reponses_habitudes.jsonl")]


def present(nom, vrais):
    """L'aliment est-il dans l'assiette ? Un mot de plus de 3 lettres en commun avec un vrai aliment (racine à 5 lettres)."""
    m = {w[:5] for w in norme(nom) if len(w) > 3}
    return any(m & {w[:5] for w in norme(v["name"]) if len(w) > 3} for v in vrais)


lignes, copies, copies_fausses, presents = [], 0, 0, [0, 0]
for r in avec:
    e = test[r["plat"]]
    a, b = ev.aliments_ia(sans[r["plat"]]["reponse"]), ev.aliments_ia(r["reponse"])
    if not a or not b:
        continue
    ka, kb = sum(x["g"] * x["kcal"] / 100 for x in a), sum(x["g"] * x["kcal"] / 100 for x in b)
    for x in b:
        if " ".join(norme(x["nom"])) in liste:
            copies += 1
            if not present(x["nom"], e["vrais_aliments"]):
                copies_fausses += 1
                print("recopié, absent de l'assiette :", x["nom"], "| vrais :", [v["name"] for v in e["vrais_aliments"]][:4])
    presents[0] += sum(present(x["nom"], e["vrais_aliments"]) for x in a) / len(a)
    presents[1] += sum(present(x["nom"], e["vrais_aliments"]) for x in b) / len(b)
    lignes.append((abs(ka - e["vrai_kcal"]), abs(kb - e["vrai_kcal"]), [x["nom"] for x in a], [x["nom"] for x in b], r["source"]))
n = len(lignes)
d = [y - x for x, y, *_ in lignes]
rng = random.Random(5)
m = sorted(sum(d[rng.randrange(n)] for _ in d) / n for _ in range(4000))
print(f"{n} repas lisibles des deux côtés")
print(f"erreur kcal : sans liste {sum(x for x, *_ in lignes) / n:.1f}, avec liste {sum(y for _, y, *_ in lignes) / n:.1f}, écart {sum(d) / n:+.1f} [{m[100]:+.1f}, {m[3899]:+.1f}]")
print(f"noms recopiés de la liste : {copies}, dont absents de l'assiette : {copies_fausses}")
print(f"part des aliments donnés qui sont dans l'assiette : sans {presents[0] / n:.0%}, avec {presents[1] / n:.0%}")
print(f"réponses changées : {sum(1 for *_, a, b, _ in lignes if a != b)} sur {n}")
for x, y, a, b, s in lignes:
    if a != b:
        print(f"  {s:20} {a} → {b}  ({x:.0f} → {y:.0f} kcal d'erreur)")
