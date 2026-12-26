# Associe les photos aux pesées et écarte ce qui est douteux. Après flavoria_index.py → photos_ok.pkl
import os, re, pandas as pd, numpy as np
from flavoria_lire import lire
ICI = os.path.dirname(os.path.abspath(__file__)); os.chdir(os.path.join(os.environ['CANTINES'], 'flavoria'))
def propre(n):
    try: n = n.encode('cp1252').decode('utf8')          # « goatâ€™s » : l'accent lu deux fois de travers
    except Exception: pass
    return re.sub(r'\s+', ' ', n).strip()
FR = dict(l.rstrip('\n').split('|') for l in open(f'{ICI}/flavoria_noms_fr.txt', encoding='utf8') if '|' in l)
d = lire('csv'); d['nom'] = d.nom.map(propre)
manque = sorted(set(d.nom) - set(FR)); print('sans traduction :', manque)
d['fr'] = d.nom.map(FR)
med = d.groupby('fr').g.median()
s = d.groupby(['jour', 'session', 'plateau'])
P = pd.read_pickle('photos.pkl'); P = P[P.sorte.isin(['identification', 'enter'])].copy()
res, rejets = [], {}
def rejet(r): rejets[r] = rejets.get(r, 0) + 1
cle = {}
for (j, se, pl), g in s: cle.setdefault(pl, []).append((g.identifie.iloc[0], g))
for sorte in ('identification', 'enter'):
    for _, p in P[P.sorte == sorte].iterrows():
        cand = [(abs((t - p.heure).total_seconds()), g) for t, g in cle.get(p.plateau, [])]
        cand = [c for c in cand if c[0] <= (3 if sorte == 'identification' else 25)]
        if not cand: rejet(sorte + ' : pas de pesée'); continue
        g = min(cand, key=lambda c: c[0])[1]
        if (g.fr == '-').any(): rejet('soupe ou dessert à part'); continue
        t = g.groupby('fr').g.sum()
        if t.isna().any(): rejet('poids illisible'); continue
        haut = np.minimum(600, np.maximum(3 * med[t.index], 120)); bas = np.where(med[t.index] >= 90, .2 * med[t.index], 2)
        if (t > haut).any() or (t < bas).any(): rejet('un aliment au poids invraisemblable'); continue
        if not 90 <= t.sum() <= 1000: rejet('un plateau trop léger ou trop lourd'); continue
        if len(t) > 12: rejet('plus de 12'); continue
        res.append(dict(fichier=p.fichier, debut=p.debut, taille=p.taille, sorte=sorte, jour=g.jour.iloc[0], repas=f"{g.jour.iloc[0]}-{g.session.iloc[0]}-{p.plateau}", total=t.sum(), n=len(t), aliments=[(a, float(x)) for a, x in t.sort_values(ascending=False).items()]))
r = pd.DataFrame(res); print('photos gardées', len(r), 'repas', r.repas.nunique(), r.sorte.value_counts().to_dict()); print(rejets)
r.to_pickle('photos_ok.pkl'); print(r.groupby('n').size().to_dict(), 'total médian', r.total.median(), 'g')
