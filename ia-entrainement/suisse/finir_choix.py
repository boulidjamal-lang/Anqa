# Écrit choix.b85 : pour chacun des 4 fichiers, [rangs pour apprendre, rangs pour comparer]. Usage : finir_choix.py <nb plusieurs> <nb seuls>
# test_ok.json : les photos de comparaison vérifiées à l'œil ; test_rejets.json : celles aux étiquettes fausses, retirées partout.
import os,json,sys,zlib,base64,random,collections,numpy as np
S=os.path.join(os.environ.get('SUISSE','travail/suisse'),''); ICI=os.path.join(os.path.dirname(os.path.abspath(__file__)),'')
C=json.load(open(S+'candidats.json')); L=json.load(open(S+'lignes.json')); info=C['info']
ok=json.load(open(ICI+'test_ok.json')); rejets=set(json.load(open(ICI+'test_rejets.json')))
X=np.concatenate([np.load(S+f'emp{k}.npy') for k in range(4)]).astype(np.float32)
# Rien dans l'apprentissage ne ressemble de trop près à une photo de comparaison (même table, même jour).
T=X[ok]; proches=lambda l:[i for i,m in zip(l,(X[l]@T.T).max(1)) if m<=.93]
r=random.Random(3407); nm,ns=int(sys.argv[1]),int(sys.argv[2])
def prendre(l,n):
    l=[i for i in l if i not in set(ok) and i not in rejets]; a=len(l); l=proches(l); print('écartées car proches de la comparaison :',a-len(l)); r.shuffle(l); return l[:n]
m,s=prendre(C['multi'],nm),prendre(C['seuls'],ns)
choix=[[[],[]] for _ in range(4)]
for i in m+s: choix[L[i][0]][0].append(L[i][1])
for i in ok: choix[L[i][0]][1].append(L[i][1])
choix=[[sorted(a),sorted(b)] for a,b in choix]; b=base64.b85encode(zlib.compress(json.dumps(choix,separators=(',',':')).encode(),9)).decode()
assert json.loads(zlib.decompress(base64.b85decode(b)))==choix and "'''" not in b
open(S+'choix.b85','w').write(b); json.dump({'multi':m,'seuls':s,'test':ok},open(S+'choix_idx.json','w'))
print('apprendre',len(m),'+',len(s),'; comparer',len(ok),'; par fichier',[(len(a),len(b)) for a,b in choix],'; texte',len(b),'caractères')
print('nombre d’aliments',sorted(collections.Counter(len(info[str(i)]['noms']) for i in m+s).items()))
n=collections.Counter(x for i in m+s for x in info[str(i)]['noms']); print(len(n),'noms ;',n.most_common(45)); print('rares',sum(v<3 for v in n.values()))
