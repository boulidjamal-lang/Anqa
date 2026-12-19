# Relier un nom d'aliment (tel que l'IA le donne) à la table CIQUAL : prototype de ce qui ira dans l'app.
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

def sans_accents(t):
    return "".join(c for c in unicodedata.normalize("NFD", t) if unicodedata.category(c) != "Mn")

def racine(m):
    if m in ("frites",): return "frites"
    if m in ("crue", "crus", "crues"): return "cru"
    if len(m) > 3 and m[-1] in "sx": m = m[:-1]
    if len(m) > 4 and m.endswith("ee"): m = m[:-1]
    if len(m) > 4 and m.endswith("e"): m = m[:-1]
    return m

def mots(t, synonymes=False):
    t = t.lower().replace("œ", "oe").replace("æ", "ae").replace("pâté", "patee_viande")
    t = sans_accents(t)
    if synonymes:
        t = " ".join(SYNONYMES.get(m, m) for m in re.sub(r"[^a-z0-9_]+", " ", t).split())
    t = re.sub(r"[^a-z0-9_]+", " ", t)
    return [racine(m) for m in t.split() if m not in VIDES and not m.isdigit() and len(m) > 1]

MOT_CUISSON = {racine(m): f for f, ms in CUISSONS.items() for m in ms}
MORCEAUX = {racine(m): v for m, v in MORCEAUX_BRUTS.items()}

LIENS = {"a", "au", "aux", "avec", "sauce"}
# Formes transformées : à éviter quand le nom ne les demande pas (« pomme » n'est pas « pomme sèche »).
TRANSFORMES_BRUTS = ["seche", "seches", "sec", "deshydrate", "poudre", "confit", "appertise", "sirop", "lyophilise", "concentre",
                     "instantane", "reconstitue", "deshydratee"]
TRANSFORMES = {racine(m) for m in TRANSFORMES_BRUTS}

def mots_requete(t):
    """Les mots d'un nom donné par l'IA, et ceux qui ne sont que secondaires (après « à », « au », « avec »…)."""
    t = t.lower().replace("œ", "oe").replace("æ", "ae").replace("pâté", "patee_viande")
    t = sans_accents(t)
    t = " ".join(SYNONYMES.get(m, m) for m in re.sub(r"[^a-z0-9_]+", " ", t).split())
    principaux, secondaires, apres = [], set(), False
    for m in re.sub(r"[^a-z0-9_]+", " ", t).split():
        if m in LIENS: apres = True
        if m in VIDES or m.isdigit() or len(m) <= 1: continue
        r = racine(m)
        if apres: secondaires.add(r)
        else: principaux.append(r)
    return principaux, secondaires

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

class Table:
    def __init__(self, entrees):
        self.entrees = []
        doc = {}
        for e in entrees:
            ms = mots(e["nom"])
            tete = mots(e["nom"].split(",")[0].split("(")[0])
            # Les deux premiers mots du nom (« Pomme de terre », « Poulet basquaise ») : le second en dit la nature.
            self.entrees.append((e, set(ms), tete[0] if tete else None, cuissons(ms), morceaux(ms), set(tete[:2])))
            for m in set(ms): doc[m] = doc.get(m, 0) + 1
        n = len(entrees)
        self.idf = {m: math.log(1 + n / c) for m, c in doc.items()}
        self.index = {}
        for i, (_, ms, *_r) in enumerate(self.entrees):
            for m in ms: self.index.setdefault(m, []).append(i)

    def poids(self, m):
        return self.idf.get(m, math.log(1 + len(self.entrees)))

    def chercher(self, nom, k=5):
        principaux, secondaires = mots_requete(nom)
        ms = set(principaux) | secondaires
        if not principaux: return []
        principal = principaux[0]
        c_nom, m_nom = cuissons(ms), morceaux(ms)
        vus = {i for m in ms for i in self.index.get(m, [])}
        res = []
        for i in vus:
            e, es, tete, ce, me, tete_mots = self.entrees[i]
            if not tete or tete not in principaux: continue    # le mot principal de l'entrée : un mot principal du nom
            if not compatibles(c_nom, ce): continue
            if m_nom and me and not (m_nom & me): continue
            pm = lambda m: self.poids(m) * (0.3 if m in secondaires and m not in principaux else 1)
            commun = sum(pm(m) for m in ms & es)
            union = sum(pm(m) for m in ms | es)
            score = commun / union + (0.3 if tete == principal else 0)  # même mot principal des deux côtés
            score -= 0.25 * len(tete_mots - ms)                          # « Pomme de terre » n'est pas « pomme »
            score -= 0.3 * len((es & TRANSFORMES) - ms)                  # ni « pomme sèche »
            res.append((score, e, i))
        res.sort(key=lambda x: (-round(x[0], 9), len(x[1]["nom"]), x[2]))
        res = [(sc, e) for sc, e, _ in res]
        return res[:k]

def charger():
    return Table(json.load(open(f"{S}/banc/ciqual/ciqual.json")))

if __name__ == "__main__":
    t = charger()
    for n in ["cuisse de poulet grillée sans peau", "aile de poulet frite", "blanc de poulet cuit", "riz basmati cuit", "pâtes cuites",
              "frites", "brocoli cuit", "œuf frit", "pain blanc", "saumon cuit à l'huile", "steak", "huile d'olive", "pomme", "yaourt nature"]:
        r = t.chercher(n, 3)
        print(n, "→", [(round(s, 2), e["nom"], e["kcal"]) for s, e in r])
