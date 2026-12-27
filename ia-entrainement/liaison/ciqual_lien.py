# Relier un nom d'aliment (tel que l'IA le donne) à la table CIQUAL : prototype de ReferenceAliments.swift.
import json, math, re, unicodedata
import os
S = os.environ.get("BANC", "travail")  # le dossier de travail : banc/, gemma3e/, essai/run3/ (voir LISEZMOI)

VIDES = set("de du des la le les l d au aux a en et ou avec un une pour sur type aliment moyen nd ns sauf preemballe preemballee "
            "maison fait facon style a base partie".split())
# Cuisson : familles. « cuit » seul va avec toute cuisson sauf « cru ».
CUISSONS = {
    "frit": {"frit", "friture", "pane", "panure", "beignet", "croustillant", "tempura"},
    "four": {"roti", "four", "gratine", "rotie"},
    "grill": {"grille", "grillade", "plancha", "barbecue"},
    "eau": {"bouilli", "poche", "vapeur", "eau", "blanchi"},
    "poele": {"poele", "saute", "revenu"},
    "cru": {"cru"},
    "cuit": {"cuit"},
}
MOT_CUISSON = {}
# Morceaux de viande : deux morceaux différents ne se remplacent pas.
MORCEAUX_BRUTS = {"blanc": "blanc", "filet": "blanc", "escalope": "blanc", "poitrine": "blanc", "cuisse": "cuisse", "pilon": "cuisse",
            "haut": "cuisse", "aile": "aile", "manchon": "aile", "aileron": "aile"}

# Noms courants que la table range sous un autre mot principal.
SYNONYMES = {"steak": "boeuf steak", "bifteck": "boeuf steak", "entrecote": "boeuf entrecote", "hamburger": "hamburger",
             "pates": "pates seches standard", "spaghetti": "pates seches standard", "tagliatelle": "pates seches standard",
             "penne": "pates seches standard", "coquillettes": "pates seches standard", "macaroni": "pates seches standard",
             "frites": "frites pomme de terre", "patate": "pomme de terre", "ketchup": "ketchup", "nuggets": "poulet nuggets"}

# Ce que ces synonymes ajoutent d'office n'a pas à être dit par le nom (« spaghetti » : des pâtes sèches ordinaires).
D_OFFICE = {"seches", "standard"}
FACULTATIFS = {"nature"}  # « pâtes nature » : l'entrée n'a pas à le dire
SEUIL = 0.7      # le score à partir duquel une entrée est prise d'office
# Mentions de la table qui ne changent pas l'aliment.
MENTIONS = [m.split() for m in ("non sale", "non salee", "non sales", "non salees", "rayon frais", "sans precision", "tablette",
                                "a rechauffer", "a cuire", "avec peau", "avec matiere grasse")]

def sans_accents(t):
    return "".join(c for c in unicodedata.normalize("NFD", t) if unicodedata.category(c) != "Mn")

def racine(m):
    if m in ("frites",): return "frites"
    if m in ("crue", "crus", "crues"): return "cru"
    if len(m) > 3 and m[-1] in "sx": m = m[:-1]
    if len(m) > 4 and m.endswith("ee"): m = m[:-1]
    if len(m) > 4 and m.endswith("e"): m = m[:-1]
    return m

def mots(t):
    return [racine(m) for m in decouper(t) if garde(m)]

MOT_CUISSON = {racine(m): f for f, ms in CUISSONS.items() for m in ms}
MORCEAUX = {racine(m): v for m, v in MORCEAUX_BRUTS.items()}

LIENS = {"a", "au", "aux", "avec", "sauce"}
# Formes transformées : à éviter quand le nom ne les demande pas (« pomme » n'est pas « pomme sèche »).
# De même « Thé, feuille » (232 kcal) n'est pas une tasse de thé, ni « Noix, fraîche » (378) des noix (709).
# Ni « Boeuf, boulettes cuites » du bœuf cuit, « Vin blanc mousseux » du vin blanc, « Poitrine de porc demi-sel » de la poitrine de porc.
TRANSFORMES_BRUTS = ["frais", "fraiche", "feuille", "graine", "germe", "germee", "fume", "fumee", "puree", "fourre", "fourree",
                     "cone", "moulu", "seche", "seches", "sec", "deshydrate", "poudre", "confit", "appertise", "sirop", "lyophilise", "concentre",
                     "instantane", "reconstitue", "deshydratee", "boulettes", "mousseux", "sel"]
TRANSFORMES = {racine(m) for m in TRANSFORMES_BRUTS}

def decouper(t):
    """Les mots d'un nom, table ou IA : minuscules, sans accents, sans les mentions. « sans sucre » n'en fait qu'un (« cola sans
    sucre » n'est pas « Cola, sucré, sans caféine »), « 5 % » aussi (« steak haché 5 % » : 155 kcal, 231 pour le moyen)."""
    t = t.lower().replace("œ", "oe").replace("æ", "ae").replace("pâté", "patee_viande")
    bruts, ms, i = re.findall(r"[a-z0-9_]+|%", sans_accents(t)), [], 0
    while i < len(bruts):
        mention = next((x for x in MENTIONS if bruts[i:i + len(x)] == x), None)
        if mention: i += len(mention); continue
        if bruts[i] == "%":
            if ms and ms[-1].isdigit(): ms[-1] += "pc"
        elif bruts[i] == "sans":
            if bruts[i + 1:i + 2] and bruts[i + 1] in ("la", "le", "les", "l"): i += 1
            suivant = bruts[i + 1] if i + 1 < len(bruts) else ""
            if suivant and suivant != "%": ms.append("sans_" + racine(suivant)); i += 1
        else: ms.append(bruts[i])
        i += 1
    return ms

def garde(m):
    return m not in VIDES and not m.isdigit() and len(m) > 1

def synonyme(ms, i):
    """« patate » est la pomme de terre, sauf dans « patate douce »."""
    return ms[i] if ms[i] == "patate" and ms[i + 1:i + 2] in (["douce"], ["douces"]) else SYNONYMES.get(ms[i], ms[i])

def mots_requete(t):
    """Les mots d'un nom donné par l'IA, ceux qui ne sont que secondaires (après « à », « au », « avec »…), et ceux que
    l'entrée doit avoir pour être sûrement cet aliment (tous, sauf la cuisson, comparée à part)."""
    ms = decouper(t)
    principaux, secondaires, dus, apres = [], set(), set(), False
    for d_office, m in [(m in SYNONYMES, x) for i, m in enumerate(ms) for x in synonyme(ms, i).split()]:
        if m in LIENS: apres = True
        if not garde(m): continue
        r = racine(m)
        if apres: secondaires.add(r)
        else: principaux.append(r)
        if r not in MOT_CUISSON and not (d_office and m in D_OFFICE) and m not in FACULTATIFS: dus.add(r)
    return principaux, secondaires, dus

def garniture(t):
    """Ce qu'une entrée a de particulier et que le nom doit dire : ses mots après « au », « avec »… (sauf la cuisson) et son
    pourcentage. « Omelette au fromage » n'est pas « omelette », ni « Faisselle, 0 % MG » « faisselle »."""
    ms = decouper(t); i = next((i for i, m in enumerate(ms) if m in LIENS), len(ms))
    return {racine(m) for j, m in enumerate(ms) if garde(m) and (j >= i or re.fullmatch(r"\d+pc", m))} - set(MOT_CUISSON)

def cuissons(ms):
    return {MOT_CUISSON[m] for m in ms if m in MOT_CUISSON}

def morceaux(ms):
    return {MORCEAUX[m] for m in ms if m in MORCEAUX}

# Cuissons proches en calories : à sec (four, gril, poêle), à l'eau, en friture, cru.
GROUPES = {"four": "sec", "grill": "sec", "poele": "sec", "eau": "eau", "frit": "frit", "cru": "cru"}

def compatibles(a, b):
    """Deux cuissons compatibles : l'une non précisée (ou seulement « cuit » face à une cuisson), ou le même groupe ;
    jamais cru face à cuit."""
    ga, gb = {GROUPES[x] for x in a if x in GROUPES}, {GROUPES[x] for x in b if x in GROUPES}
    cuit_a, cuit_b = bool(ga - {"cru"}) or "cuit" in a, bool(gb - {"cru"}) or "cuit" in b
    if ("cru" in ga and cuit_b) or ("cru" in gb and cuit_a): return False
    if ga and gb: return bool(ga & gb)
    return True

def a_cuire(e):
    """Un aliment qui ne se mange guère cru (viande, poisson, œuf, céréale, légume sec) : cru, il n'est proposé que si le
    nom le dit."""
    return e["p"] >= 10 or e["kcal"] >= 250

class Table:
    def __init__(self, entrees):
        self.entrees = []
        doc = {}
        for e in entrees:
            ms = mots(e["nom"])
            tete = mots(e["nom"].split(",")[0].split("(")[0])
            # Les deux premiers mots du nom (« Pomme de terre », « Poulet basquaise ») : le second en dit la nature.
            self.entrees.append((e, set(ms), tete[0] if tete else None, cuissons(ms), morceaux(ms), set(tete[:2]), garniture(e["nom"])))
            for m in set(ms): doc[m] = doc.get(m, 0) + 1
        n = len(entrees)
        self.idf = {m: math.log(1 + n / c) for m, c in doc.items()}
        self.index = {}
        for i, (_, ms, *_r) in enumerate(self.entrees):
            for m in ms: self.index.setdefault(m, []).append(i)

    def poids(self, m):
        return self.idf.get(m, math.log(1 + len(self.entrees)))

    def chercher(self, nom, k=5):
        """Les k entrées les plus proches : [(score, entrée, même aliment)]. Le même aliment : l'entrée a tous les mots du nom,
        et le nom toute sa garniture. « Pain (aliment moyen) » n'est pas « pain de viande », ni « riz et haricots » du riz."""
        principaux, secondaires, dus = mots_requete(nom)
        ms = set(principaux) | secondaires
        if not principaux: return []
        principal = principaux[0]
        c_nom, m_nom = cuissons(ms), morceaux(ms)
        vus = {i for m in ms for i in self.index.get(m, [])}
        res = []
        for i in vus:
            e, es, tete, ce, me, tete_mots, avec = self.entrees[i]
            if not tete or tete not in principaux: continue    # le mot principal de l'entrée : un mot principal du nom
            if not compatibles(c_nom, ce): continue
            if m_nom and me and not (m_nom & me): continue
            if "cru" in ce and "cru" not in c_nom and a_cuire(e): continue
            pm = lambda m: self.poids(m) * (0.3 if m in secondaires and m not in principaux else 1)
            commun = sum(pm(m) for m in ms & es)
            union = sum(pm(m) for m in ms | es)
            score = commun / union + (0.3 if tete == principal else 0)  # même mot principal des deux côtés
            score -= 0.25 * len(tete_mots - ms)                          # « Pomme de terre » n'est pas « pomme »
            score -= 0.3 * len((es & TRANSFORMES) - ms)                  # ni « pomme sèche »
            res.append((score, e, i, dus <= es and avec <= ms))
        res.sort(key=lambda x: (-round(x[0], 9), len(x[1]["nom"]), x[2]))
        return [(sc, e, meme) for sc, e, _, meme in res[:k]]

    def prendre(self, nom, k=5):
        """L'entrée que l'app prend d'office : la plus proche au score suffisant et qui soit le même aliment ; sinon rien, et les
        valeurs de l'IA restent."""
        return next(((s, e) for s, e, meme in self.chercher(nom, k) if s >= SEUIL and meme), None)

def charger():
    return Table(json.load(open(f"{S}/banc/ciqual/ciqual.json")))

if __name__ == "__main__":
    t = charger()
    for n in ["cuisse de poulet grillée sans peau", "aile de poulet frite", "blanc de poulet cuit", "riz basmati cuit", "pâtes cuites",
              "frites", "brocoli cuit", "œuf frit", "pain blanc", "saumon cuit à l'huile", "steak", "huile d'olive", "pomme", "yaourt nature"]:
        r = t.chercher(n, 3)
        print(n, "→", [(round(s, 2), e["nom"], e["kcal"], "le même" if c else "proche") for s, e, c in r])
