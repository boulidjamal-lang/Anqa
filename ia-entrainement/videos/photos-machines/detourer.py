"""photo de machine -> .geste d'une seule image, sans fond"""
import sys,os,cv2,numpy as np; os.environ["CRF"]="34,44,34"; sys.path.insert(0,"/home/user/muscu/ia-entrainement/videos"); import compresser as C
from multiprocessing import Pool
M="""m-rowing-guide im/1SC004
m-presse-cuisses-guidee im/1SC085 fin
m-abduction-debout-guidee im/1FE096
m-hip-thrust-guide im/1FE097
m-developpe-incline-guide im/1SC037A
m-developpe-decline-guide im4/lf-decline-0
m-developpe-couche-guide im3/leg-lying-3
m-ecarte-debout-guide im/1FE028
m-tirage-circulaire-guide im/1FE002
m-tirage-haut-guide im/1FE006
m-rowing-circulaire-guide im/1FE004A
m-pull-over-guide im/1FE039
m-cou-guide-avant im4/px-neck-0 fin
m-cou-guide-arriere im4/px-neck-0 fin
m-cou-guide-cote im4/px-neck-0 fin
m-elevation-laterale-debout-guidee im3/leg-lat-3 fin
m-curl-un-bras-guide im/1FE052 fin
m-triceps-tete-guide im/1FE153
m-presse-45-guidee im2/press45-0 gros
m-hack-squat-guide im/1MTH092
m-power-runner-guide im/1FE098
m-leg-curl-genoux-guide im2/mts-curl-0
m-hip-thrust-debout-guide im4/sk-back-0 gris
m-ecarte-assis-disques im/1FW117
m-ecarte-allonge-disques im/1FW043
m-rowing-circulaire-disques im/1FW204
m-elevation-laterale-assise-disques im/1FW027
m-arriere-epaules-disques im/1FW026
m-curl-disques im/1FW151
m-triceps-disques im/1FW152
m-triceps-tete-disques im/1FW053
m-presse-triceps-disques im/1FW140
m-leg-curl-assis-disques im/1FW183
m-leg-curl-allonge-disques im/1FW182
m-leg-curl-debout-disques im4/bs-curl-0
m-kickback-disques im5/kb-2 photo
m-abduction-assise-disques im/1FW199
m-adduction-assise-disques im2/titan-add-0 fin
m-glute-press im4/gpl04-1 noir
m-fessiers-a-genoux im5/kg-1
m-mollets-debout-disques im5/pl76-0 fin
m-mollets-penche-disques im/1FW089
m-power-runner im/1FW098
m-tractions-assistees-disques im3/ti-ass-0
m-dips-assistes-disques im3/ti-ass-0
m-flexion-poignets-disques im2/wrist-0 fin
m-rotation-buste-disques im/1HP506
m-extension-hanche-45 im/dual45"""
L=[l.split() for l in M.split("\n")]
def lis(f):
    a=cv2.imdecode(np.fromfile(f+".img",np.uint8),cv2.IMREAD_UNCHANGED)
    if a is None:
        from PIL import Image; a=np.array(Image.open(f+".img").convert("RGBA"))[...,[2,1,0,3]]
    if a.ndim==2: a=cv2.cvtColor(a,cv2.COLOR_GRAY2BGRA)
    return a
def une(l):
    i,f=l[:2]; m=l[2] if len(l)>2 else ""; a=lis(f); al=None
    if a.shape[2]==4:
        al=a[...,3].copy()
        if al.min()<10 and (al<10).mean()>.15: pass
        else: al=None
        a=a[...,:3]
    k=900/max(a.shape[:2]); 
    if k<1 or m=="noir": k=min(k,2.2); a=cv2.resize(a,None,fx=k,fy=k,interpolation=cv2.INTER_AREA if k<1 else cv2.INTER_CUBIC); al=None if al is None else cv2.resize(al,(a.shape[1],a.shape[0]))
    H,W=a.shape[:2]
    if m=="photo":
        a=a[:,int(W*.17):int(W*.80)]; H,W=a.shape[:2]; al=np.zeros((H,W),np.uint8); r=36; cv2.rectangle(al,(r,2),(W-r,H-3),255,-1); cv2.rectangle(al,(2,r),(W-3,H-r),255,-1); [cv2.circle(al,(x,y),r-2,255,-1,cv2.LINE_AA) for x in (r,W-r) for y in (r,H-r)]
    elif al is None:
        g=cv2.copyMakeBorder(a,1,1,1,1,cv2.BORDER_REPLICATE); g=cv2.GaussianBlur(g,(3,3),0); mk=np.zeros((g.shape[0]+2,g.shape[1]+2),np.uint8); d=dict(fin=1,gris=2,noir=4).get(m,3)
        for x,y in [(0,0),(g.shape[1]-1,0),(0,g.shape[0]-1),(g.shape[1]-1,g.shape[0]-1),(g.shape[1]//2,0),(0,g.shape[0]//2),(g.shape[1]-1,g.shape[0]//2)]: cv2.floodFill(g.copy(),mk,(x,y),0,(d,)*3,(d,)*3,8|cv2.FLOODFILL_MASK_ONLY|(255<<8)|(cv2.FLOODFILL_FIXED_RANGE if m in("noir",) else 0))
        fd=mk[2:-2,2:-2]>0
        if m=="fin":
            h=(a.min(2)>=252).astype(np.uint8); n,lb,st,_=cv2.connectedComponentsWithStats(h,8); fd|=np.isin(lb,[q for q in range(1,n) if st[q,4]>260])
        if m not in("noir","gris","fin"):      # les trous du bâti : blanc pur enfermé
            h=(a.min(2)>=249).astype(np.uint8); n,lb,st,_=cv2.connectedComponentsWithStats(h,8); b=np.isin(lb,[q for q in range(1,n) if st[q,4]>90]); fd|=b
            v=a.astype(int); cl=(v.min(2)>205)&((v.max(2)-v.min(2))<14); n,lb=cv2.connectedComponents(cl.astype(np.uint8)); t=np.unique(lb[cv2.dilate(fd.astype(np.uint8),np.ones((3,3)))>0]); fd|=np.isin(lb,t[t>0])&cl      # ombre claire au sol
        fd=cv2.morphologyEx(fd.astype(np.uint8),cv2.MORPH_OPEN,np.ones((2,2)))
        o=(1-fd).astype(np.uint8); n,lb,st,_=cv2.connectedComponentsWithStats(o,8); mx=max(range(1,n),key=lambda q:st[q,4]); gd=[mx] if m=="gros" else [q for q in range(1,n) if st[q,4]>max(150,.004*st[mx,4])]; o=np.isin(lb,gd).astype(np.uint8)*255
        al=cv2.GaussianBlur(cv2.erode(o,np.ones((2,2))),(3,3),0)
    b=a.astype(np.float32); b=34+b*(221/255) if m!="photo" else b; x=np.dstack([b.clip(0,255).astype(np.uint8)[...,::-1],al]); ys,xs=np.where(al>12); y0,y1,x0,x1=ys.min(),ys.max()+1,xs.min(),xs.max()+1; x=x[y0:y1,x0:x1]; k=min(1,760/max(x.shape[:2]))
    if k<1: p=x.astype(np.float32); p[...,:3]*=p[...,3:]/255; p=cv2.resize(p,None,fx=k,fy=k,interpolation=cv2.INTER_AREA); p[...,:3]/=np.maximum(p[...,3:]/255,1e-3); x=p.clip(0,255).astype(np.uint8)
    x=cv2.copyMakeBorder(x,10,10,10,10,cv2.BORDER_CONSTANT); x=x[:x.shape[0]//2*2,:x.shape[1]//2*2]; x[x[...,3]<4]=0; c=max(x.shape[:2]); q=np.zeros((c,c,4),np.uint8); oy,ox=(c-x.shape[0])//2,(c-x.shape[1])//2; q[oy:oy+x.shape[0],ox:ox+x.shape[1]]=x
    s=f"out/{i}.geste"; C.ecrire(s,x[None],C.reduire(q),20); r=C.relire(s)[0]; z=np.concatenate([C.poser(r,f_) for f_ in C.FONDS],1).clip(0,255).astype(np.uint8); kk=230/z.shape[0]; z=cv2.resize(z,(int(z.shape[1]*kk),230),interpolation=cv2.INTER_AREA)[...,::-1].copy(); cv2.putText(z,i[2:]+f" {os.path.getsize(s)//1024}",(3,11),0,.36,(0,0,220),1,cv2.LINE_AA); return z
if __name__=="__main__":
    S_=[l for l in L if len(sys.argv)<2 or any(w in l[0] for w in sys.argv[1:])]; R=Pool(4).map(une,S_); W=max(1,2300); rg=[];cur=[];w=0
    for z in R:
        if w+z.shape[1]>W: rg.append(cur);cur=[];w=0
        cur.append(z); w+=z.shape[1]
    rg.append(cur); mw=max(sum(z.shape[1] for z in r) for r in rg); cv2.imwrite("pl6.jpg",np.vstack([cv2.copyMakeBorder(np.hstack(r),0,3,0,mw-sum(z.shape[1] for z in r),cv2.BORDER_CONSTANT,value=(200,200,200)) for r in rg]),[1,85]); print(len(R),sum(os.path.getsize(f"out/{l[0]}.geste") for l in S_)//1024,"Ko")
