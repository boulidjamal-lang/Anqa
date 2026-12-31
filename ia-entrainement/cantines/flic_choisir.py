# FLIC : les plateaux gardés, leurs aliments en français et leurs grammes. Menu du jour vérifié à l'œil sur les 313 plateaux pleins.
import json, os, pandas as pd
from drive import lire
os.chdir(os.environ['CANTINES'])
MENU = {  # jour : premier, second, accompagnement
 "06-27": ("pâtes à la bolognaise", "omelette aux courgettes", "haricots verts"),
 "06-28": ("pâtes complètes à la sauce tomate", "galette de pois chiches et de pommes de terre", "salade verte et tomates"),
 "07-01": ("pâtes complètes aux courgettes", "rôti de porc", "salade verte"),
 "07-02": ("pâtes aux aubergines et à la tomate", "seiches gratinées", "légumes mélangés"),
 "07-03": ("riz à la tomate", "tourte aux blettes et aux épinards", "carottes et petits pois"),
 "07-04": ("pizza margherita", "jambon blanc", "salade verte"),
 "07-05": ("pâtes au parmesan", "galette de lentilles", "haricots verts et carottes"),
 "07-08": ("pâtes complètes aux aubergines", "dinde au citron", "carottes râpées et salade verte"),
 "07-09": ("pizza margherita", "jambon blanc", "haricots verts"),
 "07-10": ("pâtes à la tomate et au thon", "omelette aux légumes", "salade verte et tomates"),
 "07-11": ("tortellini ricotta et épinards", "parmesan", "brocoli et haricots verts"),
 "07-12": ("pâtes aux courgettes", "cabillaud et pommes de terre", "salade verte et tomates"),
 "07-15": ("pâtes à la sauce tomate", "galette de légumes secs", "salade verte et tomates"),
 "07-16": ("riz au parmesan", "poisson pané", "haricots verts"),
 "07-17": ("pâtes aux légumes", "cuisse de poulet", "carottes râpées et salade verte"),
 "07-18": ("pâtes à la tomate et aux petits pois", "omelette aux épinards", "haricots verts et carottes"),
 "07-19": ("pizza margherita", "jambon blanc", "carottes râpées et tomates"),
 "07-22": ("pâtes au pesto", "cabillaud à la tomate et aux olives", "haricots verts"),
 "07-23": ("salade de pâtes aux tomates et à la mozzarella", "bouchées de poulet", "haricots verts et carottes"),
 "07-24": ("pizza margherita", "jambon blanc", "salade verte et carottes râpées"),
 "07-25": ("pâtes à la bolognaise", "omelette aux courgettes", "tomates et carottes râpées"),
 "07-26": ("pâtes complètes à la sauce tomate", "galette de pois chiches et de pommes de terre", "salade verte")}
# Ce que l'enfant avait à la place (vu sur la photo) ; 220 : un plat qu'on ne reconnaît pas.
SECOND = {45: "mozzarella", 260: "mozzarella"}; PREMIER = {i: "pâtes nature" for i in (179, 180, 183, 243, 244, 245, 246, 249, 250)}; ECARTE = {220}
TEST = {"07-02", "07-12", "07-16"}
g = pd.read_csv('flic/FLIC_grams.csv'); g.columns = ['pleine', 'reste', 'jour', 'qr'] + [f'{c}_{e}_{u}' for u in ('g', 'px') for e in ('p', 'r') for c in ('premier', 'second', 'accomp', 'pain')]
g = g.sort_values(['jour', 'qr']).reset_index(drop=True)
ids = {}
for d, i in (("pleins", "1sJE5VRF5vGtUQLDchSwhZBt3GghsEYKd"), ("restes", "1SWRvqZSsOF5TzD86HyOasMQmb5ob9bbw")): ids[d] = {n: x for x, k, n in lire(i)[1]}
sortie = []
for i, r in g.iterrows():
    if i in ECARTE: continue
    j = r.jour[5:]; noms = [PREMIER.get(i, MENU[j][0]), SECOND.get(i, MENU[j][1]), MENU[j][2], "pain"]
    for etat, d, f in (("p", "pleins", r.pleine), ("r", "restes", r.reste)):
        c = [(n, int(r[f"{s}_{etat}_g"]), int(r[f"{s}_{etat}_px"])) for n, s in zip(noms, ("premier", "second", "accomp", "pain"))]
        if any(px > 300 and gr == 0 for _, gr, px in c) or any(gr > 0 and px == 0 for _, gr, px in c): continue   # deux plats pesés ensemble, ou l'un caché
        if etat == "p" and r.accomp_p_g == 0 and r.accomp_p_px > 0: continue
        if etat == "r" and r.accomp_p_g == 0 and r.accomp_p_px > 0: continue
        el = [(n, gr) for n, gr, _ in c if gr >= 8]
        if etat == "r" and (sum(x for _, x in el) < 40 or max((x for _, x in el), default=0) < 25): continue      # un reste qui se voit
        if etat == "p" and sum(x for _, x in el) < 60: continue
        sortie.append(dict(id=ids[d][f], etat=etat, jour=j, rang=i, test=j in TEST and etat == "p", aliments=el, fichier=f"{d}/{f}"))
json.dump(sortie, open('flic/choix.json', 'w'), ensure_ascii=False)
s = pd.DataFrame(sortie); print(len(s), s.etat.value_counts().to_dict(), 'pour comparer', s.test.sum(), '; aliments', s.aliments.map(len).value_counts().to_dict()); print(s[s.etat == 'r'].aliments.head(8).tolist())
