# Contradictions entre l'étiquette et la photo, jour par jour (après flavoria_finir.py ; à regarder à l'œil, puis flavoria_corrections.txt) : un classifieur par aliment servi ce jour-là, appris sur les autres assiettes du jour (10 parts).
import json,os,collections,numpy as np,pandas as pd
from sklearn.linear_model import LogisticRegression
from sklearn.model_selection import cross_val_predict,StratifiedKFold
from sklearn.metrics import roc_auc_score
S=os.path.join(os.environ['CANTINES'],'flavoria','')
F=json.load(open(S+'choix.json')); r=pd.read_pickle(S+'photos_ok2.pkl').reset_index(drop=True); E=np.load(S+'emp.npy').astype(np.float32); place={f:i for i,f in enumerate(r.fichier)}; X=E[[place[e['fichier']] for e in F]]
jours=collections.defaultdict(list); [jours[e['jour']].append(i) for i,e in enumerate(F)]; res=[]; aucs=[]
for j,l in sorted(jours.items()):
    if len(l)<20: continue
    A=X[l]-X[l].mean(0); A/=np.linalg.norm(A,axis=1,keepdims=True)
    for n,k in collections.Counter(n for i in l for n,_ in F[i]['aliments']).items():
        if n in ('mayonnaise','sauce blanche') or k<4: continue
        y=np.array([any(a==n and (g>=10 or g==0) for a,g in F[i]['aliments']) for i in l]); g=np.array([sum(g for a,g in F[i]['aliments'] if a==n) for i in l])
        if y.sum()<4 or (~y).sum()<4: continue
        p=cross_val_predict(LogisticRegression(C=30,max_iter=500,class_weight='balanced'),A,y,cv=StratifiedKFold(min(10,int(min(y.sum(),(~y).sum()))),shuffle=True,random_state=0),method='predict_proba')[:,1]
        aucs.append((j,n,int(y.sum()),round(roc_auc_score(y,p),2)))
        for q,i in enumerate(l): res.append((i,n,bool(y[q]),float(p[q]),float(g[q])))
a=pd.DataFrame(aucs,columns=['jour','nom','n','auc']); print(len(a),'aliments × jours ; AUC médiane',a.auc.median(),'; sous 0,8 :',(a.auc<.8).sum()); print(a.sort_values('auc').head(25).to_string(index=False))
d=pd.DataFrame(res,columns=['i','nom','la','p','g']); d.to_pickle(S+'contradictions.pkl')
m=d[(d.la)&(d.p<.06)&(d.g>=15)]; v=d[(~d.la)&(d.p>.9)]; print('nommé mais pas vu',len(m),'; vu mais pas nommé',len(v),'; assiettes',len(set(m.i)|set(v.i)))
