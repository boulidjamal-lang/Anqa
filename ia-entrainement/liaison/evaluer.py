# Comparer les façons de passer de la réponse de l'IA aux calories comptées, sur des repas aux valeurs connues.
import json, math, random
import os
from statistics import median
S = os.environ.get("BANC", "travail")  # le dossier de travail : banc/, gemma3e/, essai/run3/ (voir LISEZMOI)
import ciqual_lien

def lire_json(texte):
    debut = texte.find("{")
    if debut < 0: return None
    prof, chaine, echap = 0, False, False
    for i in range(debut, len(texte)):
        ch = texte[i]
        if chaine:
            if echap: echap = False
            elif ch == "\\": echap = True
            elif ch == '"': chaine = False
        elif ch == '"': chaine = True
        elif ch == "{": prof += 1
        elif ch == "}":
            prof -= 1
            if prof == 0:
                try:
                    o = json.loads(texte[debut:i + 1]); return o if isinstance(o, dict) else None
                except ValueError: return None
    return refermer(texte[debut:])

def refermer(texte):
    """Une réponse coupée par la limite de jetons : ses aliments entiers sont gardés, comme dans l'app (JSONCoupe.swift)."""
    ouverts, chaine, echap, fin, fermer = [], False, False, None, ""
    for i, ch in enumerate(texte):
        if chaine:
            if echap: echap = False
            elif ch == "\\": echap = True
            elif ch == '"': chaine = False
        elif ch == '"': chaine = True
        elif ch in "{[": ouverts.append("}" if ch == "{" else "]")
        elif ch in "}]":
            if not ouverts or ouverts.pop() != ch: return None
            if ouverts and ouverts[-1] == "]": fin, fermer = i + 1, "".join(reversed(ouverts))
    if fin is None: return None
    try:
        o = json.loads(texte[:fin] + fermer); return o if isinstance(o, dict) else None
    except ValueError: return None

def nombre(v, d=None):
    try:
        x = float(v); return x if math.isfinite(x) else d
    except (TypeError, ValueError): return d

def aliments_ia(r):
    """Comme l'app (format imposé) : name, grams, marge, kcal100, p100, c100, f100 — clés voisines acceptées."""
    o = lire_json(r)
    if not o or not isinstance(o.get("aliments"), list): return None
    res = []
    for a in o["aliments"]:
        if not isinstance(a, dict): continue
        g = nombre(a.get("grams"))
        if not g or g <= 0: continue
        res.append({"nom": str(a.get("name") or a.get("nom") or ""), "g": g, "marge": nombre(a.get("marge")),
                    "kcal": nombre(a.get("kcal100", a.get("kcal")), 0), "p": nombre(a.get("p100", a.get("p")), 0),
                    "c": nombre(a.get("c100", a.get("c")), 0), "f": nombre(a.get("f100", a.get("f")), 0)})
    return res or None

# Deux aliments de NutritionVerse-Real ont les valeurs d'un autre : le poulet entier celles d'une barre de céréales (480 kcal, 64 g de
# glucides), l'œuf dur celles du blanc (48 kcal). Leurs vraies valeurs, de CIQUAL : kcal, protéines, glucides, lipides.
VERITES = {("poulet rôti", 480): (213, 28.9, 2.1, 9.9), ("œuf dur", 48): (134, 13.5, 0.5, 8.6)}

def charger():
    test = {e["plat"]: e for e in json.load(open(f"{S}/banc/test.json"))}
    for e in test.values():
        for a in e["vrais_aliments"]:
            juste = e["source"] == "NutritionVerse-Real" and VERITES.get((a["name"], round(a["kcal100"])))
            if juste:
                e["vrai_kcal"] += a["grams"] * (juste[0] - a["kcal100"]) / 100
                a["kcal100"], a["p100"], a["c100"], a["f100"] = juste
    rep = [json.loads(l) for l in open(os.environ.get("REPONSES", f"{S}/banc/reponses.jsonl"))]
    table = ciqual_lien.charger()
    repas, illisibles = [], []
    for r in rep:
        e = test[r["plat"]]
        al = aliments_ia(r["reponse"])
        if al is None: illisibles.append(r["source"]); continue
        for a in al:
            # L'entrée de CIQUAL qui est sûrement le même aliment, et son score.
            a["ref"] = next(((s, x) for s, x, meme in table.chercher(a["nom"]) if meme), None)
        v = e["vrais_aliments"]
        vrai = {"kcal": e["vrai_kcal"], "p": sum(x["grams"] * x["p100"] / 100 for x in v)}
        repas.append({"plat": r["plat"], "source": r["source"], "al": al, "vrai": vrai})
    return repas, illisibles

def marge_app(m):
    m = 20.0 if m is None or m <= 0 else m
    return min(60.0, max(5.0, round(m)))

def total(rep, grammes="brut", valeurs="ia", k=1.0, tau=0.6, r=2.0, w=0.5, champ="kcal"):
    t = 0.0
    for a in rep["al"]:
        g = a["g"] * (1 + marge_app(a["marge"]) / 100) if grammes == "marge" else a["g"] * (k if grammes == "k" else 1)
        v_ia = a[champ]
        v = v_ia
        ref = a["ref"]
        if valeurs != "ia" and ref and ref[0] >= tau:
            v_ref = ref[1][champ]
            if valeurs == "ref":
                v = v_ref
            elif valeurs == "garde":
                ok = v_ia > 0 and v_ref > 0 and 1 / r <= v_ref / v_ia <= r if champ == "kcal" else True
                v = v_ref if ok or v_ia <= 0 else v_ia
            elif valeurs == "melange":
                v = w * v_ref + (1 - w) * v_ia if v_ia > 0 else v_ref
        t += g * v / 100
    return t

def erreurs(repas, **kw):
    return [abs(total(x, **kw) - x["vrai"]["kcal"]) for x in repas]

def bilan(repas, **kw):
    e = [total(x, **kw) - x["vrai"]["kcal"] for x in repas]
    ae = [abs(v) for v in e]
    pc = [abs(v) / max(x["vrai"]["kcal"], 1) * 100 for v, x in zip(e, repas)]
    return {"moy": sum(ae) / len(ae), "med": median(ae), "pct": sum(pc) / len(pc), "biais": sum(e) / len(e),
            "dans20": sum(p <= 20 for p in pc) / len(pc) * 100}

GRILLES = {
    ("brut", "ia"): [{}],
    ("marge", "ia"): [{}],
    ("k", "ia"): [{"k": k} for k in [0.7 + 0.05 * i for i in range(15)]],
    ("brut", "ref"): [{"tau": t} for t in (0.4, 0.5, 0.6, 0.7, 0.8, 0.9)],
    ("brut", "garde"): [{"tau": t, "r": r} for t in (0.4, 0.5, 0.6, 0.7, 0.8) for r in (1.25, 1.5, 2.0, 3.0)],
    ("brut", "melange"): [{"tau": t, "w": w} for t in (0.4, 0.5, 0.6, 0.7, 0.8) for w in (0.25, 0.5, 0.75)],
    ("k", "garde"): [{"k": k, "tau": t, "r": r} for k in [0.8 + 0.05 * i for i in range(9)] for t in (0.5, 0.6, 0.7) for r in (1.5, 2.0)],
    ("k", "melange"): [{"k": k, "tau": t, "w": w} for k in [0.8 + 0.05 * i for i in range(9)] for t in (0.5, 0.6, 0.7) for w in (0.25, 0.5, 0.75)],
}

def validation_croisee(repas, cle, plis=5, graine=1):
    """Réglages choisis sur 4/5 des repas, erreur mesurée sur le 1/5 restant ; rend l'erreur de chaque repas."""
    idx = list(range(len(repas))); random.Random(graine).shuffle(idx)
    hors = [None] * len(repas)
    choisis = []
    for p in range(plis):
        teste = set(idx[p::plis]); appr = [repas[i] for i in idx if i not in teste]
        g, v = cle
        meilleur = min(GRILLES[cle], key=lambda kw: sum(erreurs(appr, grammes=g, valeurs=v, **kw)))
        choisis.append(meilleur)
        for i in teste:
            hors[i] = total(repas[i], grammes=g, valeurs=v, **meilleur) - repas[i]["vrai"]["kcal"]
    return hors, choisis

def bootstrap(a, b, n=4000, graine=2):
    """Écart moyen (b − a) des erreurs absolues, et son intervalle à 95 %."""
    d = [y - x for x, y in zip(a, b)]
    rnd = random.Random(graine); m = []
    for _ in range(n):
        s = [d[rnd.randrange(len(d))] for _ in d]; m.append(sum(s) / len(s))
    m.sort()
    return sum(d) / len(d), m[int(0.025 * n)], m[int(0.975 * n)]

if __name__ == "__main__":
    repas, illisibles = charger()
    print(f"{len(repas)} repas lisibles, {len(illisibles)} illisibles")
    base = [abs(total(x) - x["vrai"]["kcal"]) for x in repas]
    lignes = []
    for cle in GRILLES:
        hors, choisis = validation_croisee(repas, cle)
        ae = [abs(v) for v in hors]
        pc = [abs(v) / max(x["vrai"]["kcal"], 1) * 100 for v, x in zip(hors, repas)]
        d, lo, hi = bootstrap(base, ae)
        lignes.append((cle, sum(ae) / len(ae), median(ae), sum(pc) / len(pc), sum(hors) / len(hors),
                       sum(p <= 20 for p in pc) / len(pc) * 100, d, lo, hi, choisis))
    print(f"{'stratégie':24} {'moy':>6} {'méd':>6} {'%':>6} {'biais':>7} {'≤20%':>6}   écart vs IA brut [IC 95 %]   réglages")
    for cle, mo, me, pc, bi, d20, d, lo, hi, ch in sorted(lignes, key=lambda l: l[1]):
        print(f"{'+'.join(cle):24} {mo:6.0f} {me:6.0f} {pc:6.1f} {bi:+7.0f} {d20:6.1f}   {d:+6.1f} [{lo:+6.1f}, {hi:+6.1f}]   {ch[0]}")
    couv = [a["ref"] is not None and a["ref"][0] >= 0.6 for x in repas for a in x["al"]]
    print(f"aliments trouvés dans CIQUAL (score ≥ 0,6) : {sum(couv)}/{len(couv)}")
