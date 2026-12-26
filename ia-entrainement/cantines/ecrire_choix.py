# Écrit les choix du 5e entraînement collés dans le notebook : cantines.b85 (Flavoria et FLIC) et suisse2.b85 (rangs des photos suisses jamais montrées).
import os,json,zlib,base64,collections
R,S=os.environ['CANTINES']+'/',os.environ['SUISSE']+'/'; ICI=os.path.dirname(os.path.abspath(__file__))+'/'
def b85(o):
    t=base64.b85encode(zlib.compress(json.dumps(o,ensure_ascii=False,separators=(',',':')).encode(),9)).decode(); assert json.loads(zlib.decompress(base64.b85decode(t)))==o and "'''" not in t and '\\' not in t and '"' not in t; return t
F=sorted(json.load(open(R+'flavoria/choix.json')),key=lambda e:e['debut']); L=json.load(open(R+'flic/choix.json'))
m=dict(l.rstrip('\n').split('=') for l in open(ICI+'sortes.txt',encoding='utf8') if l.strip())
noms=[n for n,_ in collections.Counter(n for e in F+L for n,_ in e['aliments']).most_common()]; rang={n:i for i,n in enumerate(noms)}
al=lambda e:[[rang[n],g] for n,g in e['aliments']]
o={'noms':[[n,m[n]] for n in noms],'flavoria':[[e['debut'],e['taille'],int(e['test']),al(e)] for e in F],'flic':[[e['id'],int(e['test']),al(e)] for e in L]}
t=b85(o); open(R+'cantines.b85','w').write(t); print('cantines',len(t),'caractères ;',len(F),'+',len(L),'repas')
idx=json.load(open(R+'suisse2.json')); lig=json.load(open(S+'lignes.json')); test=json.load(open(S+'choix_idx.json'))['test']; c=[[[],[]] for _ in range(4)]
for i in idx: c[lig[i][0]][0].append(lig[i][1])
for i in test: c[lig[i][0]][1].append(lig[i][1])
c=[[sorted(a),sorted(b)] for a,b in c]; t=b85(c); open(R+'suisse2.b85','w').write(t); print('suisse',len(t),'caractères ;',[(len(a),len(b)) for a,b in c])
ancien=json.loads(zlib.decompress(base64.b85decode(open(S+'choix.b85').read()))); print('mêmes photos pour comparer',[a[1]==b[1] for a,b in zip(c,ancien)],'; communes à l’apprentissage du 4e',sum(len(set(a[0])&set(b[0])) for a,b in zip(c,ancien)))
