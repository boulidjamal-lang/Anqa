# Les photos suisses du 5e entraînement : celles que le 4e n'a pas montrées, tri un peu moins sévère, mêmes garde-fous (doublons, netteté, variété).
import os,json,sys,collections,random,time,io,glob,numpy as np,torch
import pyarrow.parquet as pq
from PIL import Image
from concurrent.futures import ProcessPoolExecutor
R=os.environ['CANTINES']+'/'; S=os.environ['SUISSE']+'/'; ICI=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','suisse','')
sys.path.insert(0,ICI); from familles import famille,pareil
FIC=sorted(glob.glob(R+'parquet/train-*.parquet')); Image.MAX_IMAGE_PIXELS=80_000_000
def nettete(args):
    k,rangs=args; p=pq.ParquetFile(FIC[k]); r={}; d=0; voulus=set(rangs)
    for g in range(p.metadata.num_row_groups):
        n=p.metadata.row_group(g).num_rows; ici=[i for i in range(d,d+n) if i in voulus]
        if ici:
            c=p.read_row_group(g,columns=['image'])['image']
            for i in ici:
                try:
                    im0=Image.open(io.BytesIO(c[i-d].as_py()['bytes'])); t=im0.size; im=im0.convert('L').resize((256,256)); a=np.asarray(im,np.float32)
                    l=-4*a[1:-1,1:-1]+a[:-2,1:-1]+a[2:,1:-1]+a[1:-1,:-2]+a[1:-1,2:]; r[(k,i)]=(float(l.var()),float(a.mean()),t)
                except Exception: r[(k,i)]=(0.,0.,(0,0))
        d+=n
    return r
if __name__=='__main__':
    # Ce que le classifieur (suisse/bruit.py) croit voir sans étiquette, et l'étiquette qu'il voit le moins
    P=np.load(S+'proba.npy').astype(np.float32); noms=json.load(open(S+'familles.json')); L=json.load(open(S+'lignes.json')); info={}
    fr={l.split('|')[0]:l.rstrip('\n').split('|')[1] for l in open(ICI+'noms_fr.txt',encoding='utf8') if l.strip()}
    for i,l in enumerate(L):
        e=[x.strip() for x in l[6].split(';')]
        if any(fr[x]=='EXCLURE' for x in e): continue
        n=list(dict.fromkeys(fr[x] for x in e if fr[x]))
        if not n: continue
        f={famille(x) for x in n}; o=np.argsort(-P[i])[:15]
        m=next(((float(P[i,j]),noms[j]) for j in o if noms[j]!='eau' and not any(pareil(noms[j],b) for b in f)),(0.,''))
        info[i]=dict(noms=n,fam=sorted(f),manque=m[0],quoi=m[1],propre=min((float(P[i,noms.index(b)]) for b in f if b in noms),default=0.))
    X=np.concatenate([np.load(S+f'emp{k}.npy') for k in range(4)]).astype(np.float32)
    C=json.load(open(S+'choix_idx.json')); pris=set(C['multi'])|set(C['seuls']); test=C['test']; hors=set(test)|set(json.load(open(S+'test_rejets.json')))
    seuil={2:.22,3:.30,4:.38}
    cand=[i for i,v in info.items() if i not in pris and i not in hors and len(v['noms'])>1 and v['manque']<seuil[len(v['noms'])] and v['propre']>.004]; print('candidates',len(cand))
    # ni presque pareilles qu'une photo déjà montrée, ni proches d'une photo gardée pour comparer
    def proche(l,ref,s):
        E=torch.tensor(X[sorted(ref)]).T; return [i for a in range(0,len(l),1024) for i,m in zip(l[a:a+1024],(torch.tensor(X[l[a:a+1024]])@E).max(1).values.tolist()) if m<=s]
    a=len(cand); cand=proche(cand,pris,.965); b=len(cand); cand=proche(cand,test,.93); print('sans les déjà montrées',a,'→',b,'→',len(cand))
    l=sorted(cand,key=lambda i:info[i]['manque']); E=torch.tensor(X[l]); G=E@E.T; mort=set(); garde=[]
    for u in range(len(l)):
        if u in mort: continue
        garde.append(l[u]); mort|={int(v) for v in torch.nonzero(G[u]>.965).flatten() if v>u}
    print('sans doublons entre elles',len(garde)); cand=garde
    t=time.time(); par=collections.defaultdict(list)
    for i in cand: par[L[i][0]].append(L[i][1])
    net={}
    with ProcessPoolExecutor(4) as pool:
        for d in pool.map(nettete,par.items()): net.update(d)
    n=lambda i:net[(L[i][0],L[i][1])]
    print('netteté',np.percentile([n(i)[0] for i in cand],[1,3,5,10,50]).round(1),round(time.time()-t),'s ; petite taille',sum(min(n(i)[2])<300 for i in cand))
    cand=[i for i in cand if n(i)[0]>=45 and 25<n(i)[1]<245 and min(n(i)[2])>=300]
    # variété : en comptant celles déjà montrées, au plus 150 photos d'une même combinaison
    r=random.Random(5); r.shuffle(cand); c=collections.Counter(tuple(info[i]['fam']) for i in C['multi']); g2=[]
    for i in cand:
        k=tuple(info[i]['fam'])
        if c[k]<150: c[k]+=1; g2.append(i)
    print('variées',len(g2),collections.Counter(len(info[i]['noms']) for i in g2))
    strict={2:.15,3:.22,4:.28}; print('dont tri sévère',sum(info[i]['manque']<strict[len(info[i]['noms'])] for i in g2))
    json.dump(g2,open(R+'suisse2.json','w')); print(collections.Counter(f for i in g2 for f in info[i]['fam']).most_common(40))
