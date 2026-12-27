# Relier un nom d'aliment (tel que l'IA le donne) à la table CIQUAL : prototype de ReferenceAliments.swift.
import json, math, os, re, unicodedata
from statistics import median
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

# Noms courants que la table range sous un autre mot principal, au pluriel aussi (« spaghettis »).
SYNONYMES = {"steak": "boeuf steak", "bifteck": "boeuf steak", "entrecote": "boeuf entrecote", "hamburger": "hamburger",
             "pates": "pates seches standard", "frites": "frites pomme de terre", "patate": "pomme de terre", "ketchup": "ketchup",
             "nuggets": "poulet nuggets", "zero": "non sucre edulcorants", "light": "non sucre edulcorants",
             **dict.fromkeys(("spaghetti", "tagliatelle", "penne", "coquillette", "macaroni", "farfalle", "fusilli", "fettuccine", "linguine",
                              "rigatoni", "conchiglie"), "pates seches standard")}
# De même, mais seulement au début du nom (« crème de marrons » n'est pas « châtaigne ») : la table écrit « Bette ou blette »,
# « Boeuf, bavette », « Pain, baguette ».
EN_TETE = {"baguette": "pain baguette", "pita": "pain pita", "blette": "bette blette", "clementine": "clementine mandarine",
           "mandarine": "clementine mandarine", "marron": "chataigne marron", "colin": "lieu colin",
           "calamar": "calmar calamar encornet", "calmar": "calmar calamar encornet", "encornet": "calmar calamar encornet",
           "gambas": "crevette", "maki": "sushi maki", "sushi": "sushi maki", "kebab": "sandwich grec kebab", "pak": "chou chinois pak",
           "coleslaw": "salade chou coleslaw", "cappuccino": "cafe cappuccino", "infusion": "tisane", "coca": "cola",
           "soda": "boisson gazeuse sucre", "bleuet": "myrtille", "boulgour": "boulgour ble", "bulgur": "boulgour ble", "chevre": "fromage chevre",
           "bavette": "boeuf bavette", "onglet": "boeuf onglet", "rumsteck": "boeuf rumsteck", "rumsteak": "boeuf rumsteck",
           "faux": "boeuf faux", "rosbif": "boeuf rosbif", "vinaigrette": "sauce vinaigrette", "pesto": "sauce pesto",
           "bechamel": "sauce bechamel", "aioli": "sauce aioli", "margarine": "matiere grasse vegetale margarine",
           "nutella": "pate tartiner chocolat noisette"}
# Et quand le nom ne dit rien de plus que « cuit » : l'ordinaire (« riz » est du riz blanc, « purée » de la purée de pommes de terre).
SEULS = {"riz": "riz blanc", "puree": "pomme de terre puree", "noix": "noix cerneaux seches", "semoule": "semoule ble dur",
         "huile": "huile vegetale", "sucre": "sucre blanc", "chips": "chips pomme de terre", "creme": "creme lait",
         "cafe": "cafe non instantane non sucre pret boire", "the": "the infuse non sucre"}
# La « Crème de lait » de la table : ni un dessert, ni une crème de marrons.
CREMES = {"fraiche", "liquide", "epaisse", "legere", "entiere", "fleurette"}

# Ce que ces synonymes ajoutent d'office n'a pas à être dit par le nom (« spaghetti » : des pâtes sèches ordinaires).
D_OFFICE = {"seches", "standard"}
FACULTATIFS = {"nature"}  # « pâtes nature » : l'entrée n'a pas à le dire
VAGUES = {"sauce"}  # de 38 à 518 kcal : « Sauce (aliment moyen) » n'en dit rien, elle est seulement proposée
SEUIL = 0.7      # le score à partir duquel une entrée est prise d'office
POIDS_CALORIES = 0.3  # ce qu'enlève à une entrée proposée un facteur 2 entre ses calories et celles que l'IA a vues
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
                     "instantane", "reconstitue", "deshydratee", "boulettes", "mousseux", "sel", "vegetal", "vegetale"]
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
        elif bruts[i:i + 2] == ["a", "tartiner"]: pass  # « pâte à tartiner » : ce qu'elle est, pas une garniture
        else: ms.append(bruts[i])
        i += 1
    return ms

def garde(m):
    return m not in VIDES and not m.isdigit() and len(m) > 1

PAR_RACINE = {racine(m): v for m, v in SYNONYMES.items() if m not in ("pates", "frites")}  # « pâte » n'est pas « pâtes »
EN_TETE_RACINE = {racine(m): v for m, v in EN_TETE.items()}
SEULS_RACINE = {racine(m): v for m, v in SEULS.items()}
VAGUES_RACINE = {racine(m) for m in VAGUES}
CREMES_RACINE = {racine(m) for m in CREMES}

def premier(ms):
    """La place du premier mot qui compte."""
    return next((i for i, m in enumerate(ms) if garde(m)), len(ms))

def elargir(ms):
    """Les mots du nom et leurs synonymes : [(mot, vient d'un synonyme, peut être le mot principal d'une entrée)]. Dans un synonyme,
    seuls son premier mot et celui du nom le peuvent : « thé », lu « thé infusé non sucré », n'est pas « Sucre blanc »."""
    tete = premier(ms)
    dits = [i for i, m in enumerate(ms) if garde(m) and MOT_CUISSON.get(racine(m)) not in ("cuit", "eau") and m not in FACULTATIFS]
    res = []
    for i, m in enumerate(ms):
        r, suivant = racine(m), ms[i + 1] if i + 1 < len(ms) else ""
        if dits == [i] and r in SEULS_RACINE: s = SEULS_RACINE[r]  # seul, ou cuit sans plus (« riz frit » n'est pas du riz blanc)
        elif r == "patat" and racine(suivant) == "douc": s = None  # la patate douce n'est pas une pomme de terre
        elif i == tete and r == "crem" and racine(suivant) in CREMES_RACINE: s = SEULS_RACINE[r]
        else: s = (EN_TETE_RACINE.get(r) if i == tete else None) or SYNONYMES.get(m) or PAR_RACINE.get(r)
        res += [(x, True, j == 0 or racine(x) == r) for j, x in enumerate(s.split())] if s else [(m, False, True)]
    return res

def mots_requete(t):
    """Les mots d'un nom donné par l'IA, ceux qui ne sont que secondaires (après « à », « au », « avec »…), ceux que l'entrée
    doit avoir pour être sûrement cet aliment (tous, sauf la cuisson, comparée à part) et ceux qui peuvent en être le mot principal.
    « Sauce » en tête est l'aliment (« sauce tomate ») ; plus loin, une garniture (« poulet sauce curry »)."""
    principaux, secondaires, dus, tetes, apres = [], set(), set(), set(), False
    mots_nom = elargir(decouper(t))
    tete = premier([m for m, _, _ in mots_nom])
    for i, (m, synonyme, principal) in enumerate(mots_nom):
        if m in LIENS and not (m == "sauce" and i == tete): apres = True
        if not garde(m): continue
        r = racine(m)
        if apres: secondaires.add(r)
        else:
            principaux.append(r)
            if principal: tetes.add(r)
        if r not in MOT_CUISSON and not (synonyme and m in D_OFFICE) and m not in FACULTATIFS: dus.add(r)
    return principaux, secondaires, dus, tetes

def garniture(t):
    """Ce qu'une entrée a de particulier et que le nom doit dire : ses mots après « au », « avec »… (sauf la cuisson) et son
    pourcentage. « Omelette au fromage » n'est pas « omelette », ni « Faisselle, 0 % MG » « faisselle »."""
    ms = decouper(t); tete = premier(ms)
    i = next((i for i, m in enumerate(ms) if m in LIENS and not (m == "sauce" and i == tete)), len(ms))
    return {racine(m) for j, m in enumerate(ms) if garde(m) and (j >= i or re.fullmatch(r"\d+pc", m))} - set(MOT_CUISSON)

def recette(t):
    """« Sauce à la crème », « Sauce au curry » : de mille façons, donc seulement proposées. « Sauce soja » ou « Sauce tartare » sont
    des produits, toujours les mêmes."""
    ms = decouper(t); i = premier(ms)
    return ms[i:i + 1] == ["sauce"] and any(m in LIENS for m in ms[i + 1:])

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
            self.entrees.append((e, set(ms), tete[0] if tete else None, cuissons(ms), morceaux(ms), set(tete[:2]), garniture(e["nom"]), recette(e["nom"])))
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
        et le nom toute sa garniture. « Pain (aliment moyen) » n'est pas « pain de viande », ni « riz et haricots » du riz. Jamais
        pour un nom trop vague (« sauce ») ni pour une sauce qui se fait de mille façons (« Sauce à la crème »)."""
        principaux, secondaires, dus, tetes = mots_requete(nom)
        ms = set(principaux) | secondaires
        if not principaux: return []
        principal, vague = principaux[0], ms <= VAGUES_RACINE
        c_nom, m_nom = cuissons(ms), morceaux(ms)
        vus = {i for m in ms for i in self.index.get(m, [])}
        res = []
        for i in vus:
            e, es, tete, ce, me, tete_mots, avec, variable = self.entrees[i]
            if not tete or tete not in tetes: continue         # le mot principal de l'entrée : un mot principal du nom
            if not compatibles(c_nom, ce): continue
            if m_nom and me and not (m_nom & me): continue
            if "cru" in ce and "cru" not in c_nom and a_cuire(e): continue
            pm = lambda m: self.poids(m) * (0.3 if m in secondaires and m not in principaux else 1)
            commun = sum(pm(m) for m in ms & es)
            union = sum(pm(m) for m in ms | es)
            score = commun / union + (0.3 if tete == principal else 0)  # même mot principal des deux côtés
            score -= 0.25 * len(tete_mots - ms)                          # « Pomme de terre » n'est pas « pomme »
            score -= 0.3 * len((es & TRANSFORMES) - ms)                  # ni « pomme sèche »
            res.append((score, e, i, not vague and not variable and dus <= es and avec <= ms))
        res.sort(key=lambda x: (-round(x[0], 9), len(x[1]["nom"]), x[2]))
        return [(sc, e, meme) for sc, e, _, meme in res[:k]]

    def prendre(self, nom, k=5):
        """L'entrée que l'app prend d'office : la plus proche au score suffisant et qui soit le même aliment ; sinon rien, et les
        valeurs de l'IA restent."""
        return next(((s, e) for s, e, meme in self.chercher(nom, k) if s >= SEUIL and meme), None)

    def proposer(self, nom, kcal=None, k=3):
        """Les k entrées proposées sous l'aliment, de la plus utile à la moins utile : le nom, et les calories que l'IA a vues
        (« poulet » à 165 kcal : une cuisse rôtie, pas une escalope panée à 339). Sans estimation : celles de l'entrée prise d'office,
        sinon la médiane des entrées proches. Ne change rien à ce qui est pris d'office."""
        res = self.chercher(nom, 20)
        if not res: return []
        sure = self.prendre(nom)
        vu = kcal if kcal else sure[1]["kcal"] if sure else median(e["kcal"] for _, e, _ in res)
        # Sous 5 kcal, les calories se valent. À égalité, l'ordre de `chercher`.
        note = lambda x: round(x[0] - POIDS_CALORIES * abs(math.log2(max(x[1]["kcal"], 5) / max(vu, 5))), 9)
        return sorted(res, key=lambda x: -note(x))[:k]

def charger():
    return Table(json.load(open(f"{S}/banc/ciqual/ciqual.json")))

if __name__ == "__main__":
    t = charger()
    for n in ["cuisse de poulet grillée sans peau", "aile de poulet frite", "blanc de poulet cuit", "riz basmati cuit", "pâtes cuites",
              "frites", "brocoli cuit", "œuf frit", "pain blanc", "saumon cuit à l'huile", "steak", "huile d'olive", "pomme", "yaourt nature"]:
        r = t.chercher(n, 3)
        print(n, "→", [(round(s, 2), e["nom"], e["kcal"], "le même" if c else "proche") for s, e, c in r])
