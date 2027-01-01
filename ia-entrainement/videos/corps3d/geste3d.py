"""Un exercice rendu en 3D -> le fichier .geste de l'app (un aller, sans fond, avec la vignette des listes). usage : geste3d.py nom sortie.geste [CRF,CRF_FOND,CRF_VIGNETTE]"""
import sys,os,glob,json,time
os.environ["CRF"]=sys.argv[3] if len(sys.argv)>3 else "46,54,34"
VID=next(d for d in (os.path.dirname(os.path.dirname(os.path.abspath(__file__))),"/home/user/muscu/ia-entrainement/videos") if os.path.exists(d+"/compresser.py")); sys.path.insert(0,VID); sys.dont_write_bytecode=True      # LIBGESTE : le lecteur de l'app, compilé par lib_geste.sh
import cv2,numpy as np,compresser as C
nom,sortie=sys.argv[1:3]; t0=time.time(); fs=sorted(glob.glob(f"films/{nom}/a[0-9][0-9].png")); X=[cv2.cvtColor(cv2.imread(f,cv2.IMREAD_UNCHANGED),cv2.COLOR_BGRA2RGBA) for f in fs]; N=len(X)
tout=np.max([x[...,3] for x in X],0); ys,xs=np.where(tout>8); m=8; H0,L0=tout.shape; y0,y1,x0,x1=max(0,ys.min()-m),min(H0,ys.max()+m),max(0,xs.min()-m),min(L0,xs.max()+m); y1-=(y1-y0)%2; x1-=(x1-x0)%2; X=[x[y0:y1,x0:x1] for x in X]
for x in X: x[x[...,3]<4]=0
# le geste part doucement et arrive doucement : 42 images à 20 par seconde, prises parmi les poses
j=json.load(open(f"films/{nom}/corps.json")) if os.path.exists(f"films/{nom}/corps.json") else None; tour=bool(j and j.get("tour"))      # un tour complet (le pédalage) : toutes les poses, à vitesse égale
M=N if tour else 42; e=lambda t:t*t*(3-2*t); im=np.stack(X) if tour else np.stack([X[int(round(e(i/(M-1))*(N-1)))] for i in range(M)])
if j: bx0,by0,bx1,by1=j["cadre"]; bx0-=x0; bx1-=x0; by0-=y0; by1-=y0; t=j["pose"]
else: bx0,by0,bx1,by1=0,0,x1-x0,y1-y0; t=N-1
V=X[t]; H,L=V.shape[:2]; c=int(round(max(bx1-bx0,by1-by0))); cx,cy=(bx0+bx1)/2,(by0+by1)/2; g=np.zeros((c,c,4),np.uint8); ax,ay=int(round(cx-c/2)),int(round(cy-c/2)); sx0,sy0,sx1,sy1=max(0,ax),max(0,ay),min(L,ax+c),min(H,ay+c); g[sy0-ay:sy1-ay,sx0-ax:sx1-ax]=V[sy0:sy1,sx0:sx1]
p=C.ecrire(sortie,im,C.reduire(g),20,tour); print(nom,L,"x",H,M,"images",round(os.path.getsize(sortie)/1024),"Ko",[round(q/1024,1) for q in p],round(time.time()-t0),"s",flush=True)
if not os.path.exists(os.environ.get("LIBGESTE",VID+"/libgeste.so")): sys.exit()
R=C.relire(sortie)[::1 if tour else -1]; v=C.relire(sortie,True)[0]
def pl(i): return np.concatenate([C.poser(R[i],f) for f in C.FONDS],1)
o=np.concatenate([pl(0),pl(M//2),pl(M-1)],1).round().clip(0,255).astype(np.uint8); cv2.imwrite(sortie.replace(".geste","-app.jpg"),o[...,::-1],[1,92]); w=np.concatenate([C.poser(v,f) for f in C.FONDS],1).round().clip(0,255).astype(np.uint8); cv2.imwrite(sortie.replace(".geste","-vignette.png"),w[...,::-1])
