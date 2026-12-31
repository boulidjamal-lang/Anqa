# Repère les étiquettes incomplètes : un classifieur (empreintes → familles d'aliments) appris en 5 plis ; pour chaque photo, les familles
# qu'il voit nettement alors qu'aucune étiquette ne les donne.
import os,json,glob,sys,time,numpy as np,torch
S=os.path.join(os.environ.get('SUISSE','travail/suisse'),''); ICI=os.path.join(os.path.dirname(os.path.abspath(__file__)),'')
from familles import famille,pareil
torch.set_num_threads(4); torch.manual_seed(0)
fr={}
for l in open(ICI+'noms_fr.txt',encoding='utf8'):
    a,b,c=l.rstrip('\n').split('|'); fr[a]=(b,c)
L=json.load(open(S+'lignes.json')); X=np.concatenate([np.load(S+f'emp{k}.npy') for k in range(4)]).astype(np.float32); assert len(L)==len(X)
etiq=[[x.strip() for x in l[6].split(';')] for l in L]
fam=[sorted({famille(fr[x][0]) for x in e if fr[x][0] not in ('','EXCLURE')}|({'eau'} if any(x.startswith('water') or x=='ice-cubes' for x in e) else set())) for e in etiq]
noms=sorted({f for e in fam for f in e}); idx={f:i for i,f in enumerate(noms)}
Y=np.zeros((len(L),len(noms)),np.float32)
for i,e in enumerate(fam):
    for f in e: Y[i,idx[f]]=1
print(len(L),'photos',len(noms),'familles',X.shape)
Xt=torch.tensor(X); Xt=(Xt-Xt.mean(0))/Xt.std(0).clamp(min=1e-3); Yt=torch.tensor(Y)
plis=np.random.default_rng(1).integers(0,5,len(L)); P=np.zeros_like(Y); t=time.time()
for k in range(5):
    tr=torch.tensor(np.where(plis!=k)[0]); te=np.where(plis==k)[0]
    m=torch.nn.Linear(X.shape[1],len(noms)); torch.nn.init.zeros_(m.weight); torch.nn.init.constant_(m.bias,-4.)
    o=torch.optim.AdamW(m.parameters(),lr=2e-3,weight_decay=0.05); E=12; lot=512; tot=E*(len(tr)//lot); sch=torch.optim.lr_scheduler.OneCycleLR(o,2e-3,total_steps=tot)
    for e in range(E):
        q=tr[torch.randperm(len(tr))]
        for b in range(len(tr)//lot):
            j=q[b*lot:(b+1)*lot]; perte=torch.nn.functional.binary_cross_entropy_with_logits(m(Xt[j]),Yt[j]); o.zero_grad(); perte.backward(); o.step(); sch.step()
    with torch.no_grad(): P[te]=torch.sigmoid(m(Xt[te])).numpy()
    print('pli',k,round(float(perte),4),round(time.time()-t),'s',flush=True)
np.save(S+'proba.npy',P.astype(np.float16)); json.dump(noms,open(S+'familles.json','w'))
ap=[]
from sklearn.metrics import average_precision_score
for j,f in enumerate(noms):
    if Y[:,j].sum()>=60: ap.append((average_precision_score(Y[:,j],P[:,j]),f,int(Y[:,j].sum())))
ap.sort(); print('précision moyenne',round(np.mean([a for a,_,_ in ap]),3)); print('plus faibles',[(f,round(a,2)) for a,f,_ in ap[:12]]); print('meilleures',[(f,round(a,2)) for a,f,_ in ap[-8:]])
