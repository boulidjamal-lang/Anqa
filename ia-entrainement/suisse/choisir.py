# Choisit les photos suisses : étiquettes complètes d'après le classifieur, sans presque-doublons ni photos floues, variées.
# Sortie : candidats.json (rangs, familles, note) puis choix.b85 quand le lot de comparaison a été vérifié à l'œil (test_ok.json).
import json,glob,sys,io,random,collections,os,time,numpy as np,torch
import pyarrow.parquet as pq
from PIL import Image
from concurrent.futures import ProcessPoolExecutor
S=os.path.join(os.environ.get('SUISSE','travail/suisse'),''); ICI=os.path.join(os.path.dirname(os.path.abspath(__file__)),'')
from familles import famille,pareil
Image.MAX_IMAGE_PIXELS=80_000_000
FIC=sorted(glob.glob(S+'parquet/train-*.parquet'))
def nettete(args):
    """Netteté de quelques photos d'un même fichier (variance du laplacien, à 256 points de large)."""
    k,rangs=args; p=pq.ParquetFile(FIC[k]); r={}; d=0; voulus=set(rangs)
    for g in range(p.metadata.num_row_groups):
        n=p.metadata.row_group(g).num_rows; ici=[i for i in range(d,d+n) if i in voulus]
        if ici:
            c=p.read_row_group(g,columns=['image'])['image']
            for i in ici:
                try:
                    im=Image.open(io.BytesIO(c[i-d].as_py()['bytes'])).convert('L').resize((256,256)); a=np.asarray(im,np.float32)
                    l=-4*a[1:-1,1:-1]+a[:-2,1:-1]+a[2:,1:-1]+a[1:-1,:-2]+a[1:-1,2:]; r[(k,i)]=(float(l.var()),float(a.mean()))
                except Exception: r[(k,i)]=(0.,0.)
        d+=n
    return r
if __name__=='__main__':
    P=np.load(S+'proba.npy').astype(np.float32); noms=json.load(open(S+'familles.json')); L=json.load(open(S+'lignes.json')); X=np.concatenate([np.load(S+f'emp{k}.npy') for k in range(4)]).astype(np.float32)
    fr={l.split('|')[0]:l.rstrip('\n').split('|')[1] for l in open(ICI+'noms_fr.txt',encoding='utf8') if l.strip()}
    idx=collections.defaultdict(list); info={}
    for i,l in enumerate(L):
        e=[x.strip() for x in l[6].split(';')]
        if any(fr[x]=='EXCLURE' for x in e): continue
        n=list(dict.fromkeys(fr[x] for x in e if fr[x]))
        if not n: continue
        f={famille(x) for x in n}; o=np.argsort(-P[i])[:15]
        m=next(((float(P[i,j]),noms[j]) for j in o if noms[j]!='eau' and not any(pareil(noms[j],b) for b in f)),(0.,''))
        propre=min((float(P[i,noms.index(b)]) for b in f if b in noms),default=0.)  # l'étiquette la moins visible
        info[i]=dict(noms=n,fam=sorted(f),manque=m[0],quoi=m[1],propre=propre); idx['multi' if len(n)>1 else 'seul'].append(i)
    print({k:len(v) for k,v in idx.items()})
    for k in idx: print(k,{s:sum(info[i]['manque']<s for i in idx[k]) for s in (.05,.1,.15,.2,.25,.3)})
    for n in (2,3,4): print(n,'aliments :',{s:sum(info[i]['manque']<s for i in idx['multi'] if len(info[i]['noms'])==n) for s in (.1,.15,.2,.25,.3)})
    r=random.Random(7)
    # 1. candidats : note de manque sous le seuil (plus tolérant pour les listes longues, plus rares)
    seuil={2:.15,3:.22,4:.28}
    cand=[i for i in idx['multi'] if info[i]['manque']<seuil[len(info[i]['noms'])] and info[i]['propre']>.004]
    seuls=[i for i in idx['seul'] if info[i]['manque']<.06 and info[i]['propre']>.3]
    # 2. sans presque-doublons (la même table photographiée deux fois)
    def uniques(l,seuil):
        l=sorted(l,key=lambda i:info[i]['manque']); E=torch.tensor(X[l]); garde=[]; pris=torch.zeros(len(l),dtype=torch.bool); morts=torch.zeros(len(l),dtype=torch.bool)
        for a in range(0,len(l),1024):
            c=E[a:a+1024]@E.T
            for u in range(c.shape[0]):
                if morts[a+u]: continue
                pris[a+u]=True; v=c[u]>seuil; v[:a+u+1]=False; morts|=v
        return [l[j] for j in range(len(l)) if pris[j]]
    a=len(cand),len(seuls); cand=uniques(cand,.965); seuls=uniques(seuls,.95); print('sans doublons :',a,'→',(len(cand),len(seuls)))
    # 3. variété : au plus tant de photos par même combinaison de familles
    r.shuffle(cand); r.shuffle(seuls)
    def varies(l,maxi):
        c=collections.Counter(); s=[]
        for i in l:
            k=tuple(info[i]['fam'])
            if c[k]<maxi: c[k]+=1; s.append(i)
        return s
    cand=varies(cand,110); seuls=varies(seuls,14); print('variées :',len(cand),len(seuls))
    # 4. nettes
    t=time.time(); par=collections.defaultdict(list)
    for i in cand+seuls: par[L[i][0]].append(L[i][1])
    net={}
    with ProcessPoolExecutor(4) as pool:
        for d in pool.map(nettete,par.items()): net.update(d)
    v=np.array([net[(L[i][0],L[i][1])][0] for i in cand]); print('netteté',np.percentile(v,[1,3,5,10,50]).round(1),round(time.time()-t),'s')
    ok=lambda i:net[(L[i][0],L[i][1])][0]>=45 and 25<net[(L[i][0],L[i][1])][1]<245
    cand=[i for i in cand if ok(i)]; seuls=[i for i in seuls if ok(i)]
    print('gardées :',len(cand),len(seuls),collections.Counter(len(info[i]['noms']) for i in cand))
    json.dump({'multi':cand,'seuls':seuls,'info':{str(i):info[i] for i in cand+seuls}},open(S+'candidats.json','w'),ensure_ascii=False)
    print(collections.Counter(f for i in cand for f in info[i]['fam']).most_common(40))
