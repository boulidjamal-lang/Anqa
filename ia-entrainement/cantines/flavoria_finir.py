# Les repas finlandais gardés : vus un par un. Écarte les assiettes cachées, nomme les sauces en libre-service (non pesées : leurs grammes ne s'apprennent pas),
# puis applique flavoria_corrections.txt : ce qu'on voit et que la balance n'a pas, ce qu'elle a et qu'on ne voit pas, les bacs mal nommés.
import json, os, pandas as pd
ICI = os.path.dirname(os.path.abspath(__file__)); os.chdir(os.path.join(os.environ['CANTINES'], 'flavoria'))
u = pd.read_pickle('u.pkl')
CACHE = {2,3,5,6,7,9,10,11,14,21,23,24,25,26,27,30,36,39,44,58,64,67,136,145,154}
BLANCHE = {32,43,49,50,53,68,77,81,86,94,95, 96,103,109,121,131,132,137,141,143,149,155,159,164,170,175,177,178,187, 194,197,201,202,220,223,227,229,231,235,242,247,257,261,279,287,
           289,308,311,319,329,343,364,371,382, 409,447,462,469, 526,529,544, 658, 682,706,746,751, 804}
MAYO = {28,70, 120,139,172, 195,213,237,258,270, 292,294,298,304,313,320,337,342,358,361,374, 400,402,407,416,417,424,429,431,451,453,476, 483,486,492,495,509,510,516,527,540,543,563,564,
        582,607,610,616,623,627,632,639,642,645,667, 672,681,684,692,698,699,720,737,752,758, 768,769,784,797,818,822,831}
TEST = {'2020-10-20', '2020-11-11'}
PLATEAU, BAC = {}, {}
for l in open(f'{ICI}/flavoria_corrections.txt', encoding='utf8'):
    if l.startswith('#') or not l.strip(): continue
    qui, quoi = l.strip().split(' ', 1)
    (BAC if '-' in qui else PLATEAU).setdefault(qui if '-' in qui else int(qui), []).extend(x.strip() for x in quoi.split(' ; '))
def corriger(al, regles, i):
    for r in regles:
        if r[0] == '−':
            assert any(n == r[2:] for n, _ in al), (i, r); al = [(n, g) for n, g in al if n != r[2:]]
        elif r[0] == '+':
            assert not any(n == r[2:] for n, _ in al), (i, r, al); al = al + [(r[2:], 0)]
        else:
            a, b = r.split(' → '); al = [(b if n == a else n, g) for n, g in al]
    t = {}
    for n, g in al: t[n] = 0 if n in t and 0 in (g, t[n]) else t.get(n, 0) + g    # deux fois le même nom après correction
    return list(t.items())
s, ecartees = [], []
for i, x in u.iterrows():
    if i in CACHE: continue
    al = [(n, round(g)) for n, g in x.aliments]
    if i in BLANCHE: al.append(('sauce blanche', 0))
    if i in MAYO: al.append(('mayonnaise', 0))
    if i == 106: al.append(('ketchup', 0))
    if i == 444: al.append(('pain complet', 0))
    if PLATEAU.get(i) == ['x']: ecartees.append(i); continue
    al = corriger(corriger(al, PLATEAU.get(i, []), i), BAC.get(x.jour, []), i)
    s.append(dict(rang=i, debut=int(x.debut), taille=int(x.taille), jour=x.jour, test=x.jour in TEST, aliments=al, fichier=x.fichier))
json.dump(s, open('choix.json', 'w'), ensure_ascii=False)
s = pd.DataFrame(s); print(len(s), 'repas,', s.test.sum(), 'pour comparer ; un aliment visible pas pesé :', s.aliments.map(lambda a: any(g == 0 for _, g in a)).sum(), '; aliments par repas', round(s.aliments.map(len).mean(), 1), '; octets', round(s.taille.sum() / 1e6), 'Mo ; écartées', ecartees)
print('noms différents', len({n for a in s.aliments for n, _ in a}), '; repas pour comparer sans rien de caché', sum(all(g for _, g in a) for a in s.aliments[s.test]))
