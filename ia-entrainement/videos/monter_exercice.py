# Le bonhomme (images du modèle) et le matériel (dessiné) réunis, une fois pour toutes : agrandi, détouré, posé avec sa machine, sans fond, dans un seul fichier.
# usage : monter_exercice.py <nom>…  -> prog/fini/<id>.geste (et prog/<nom>-monte.png : ce que l'iPhone montrera, sur les deux fonds)
import os, re, sys, time, json, subprocess, numpy as np, cv2, torch, torch.nn as nn, torch.nn.functional as F
ICI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, ICI)
W = os.environ.get("WAN", os.path.expanduser("~/wan"))      # les modèles (telecharger.sh) et, dans prog/, ce qui est calculé
from PIL import Image
import mouvement as mv, exos, materiel as mt, pose, compresser, poses_fichier, poings, familles      # familles : le cadre des classiques à la barre se mesure, jusqu'au bout de la barre
from types import SimpleNamespace
from corps_encre import corps_mesure
torch.set_num_threads(int(os.environ.get("FILS","2"))); LARGE=1080; ENCRE=np.array(mt.ENCRE,np.float32)

class Agrandir(nn.Module):
    """realesr-animevideov3 (BSD-3) : 16 convolutions, x4, fait pour le dessin animé : les traits restent nets."""
    def __init__(s):
        super().__init__(); b=[nn.Conv2d(3,64,3,1,1),nn.PReLU(64)]
        for _ in range(16): b+=[nn.Conv2d(64,64,3,1,1),nn.PReLU(64)]
        s.body=nn.ModuleList(b+[nn.Conv2d(64,48,3,1,1)])
    def forward(s,x):
        y=x
        for c in s.body: y=c(y)
        return F.pixel_shuffle(y,4)+F.interpolate(x,scale_factor=4,mode="nearest")
def agrandir(images):
    d=torch.load(W+"/agrandir/realesr-animevideov3.pth",map_location="cpu",weights_only=True); m=Agrandir(); m.load_state_dict(d.get("params",d)); m.eval(); out=[]
    with torch.inference_mode(), torch.autocast("cpu",torch.bfloat16):
        for i in images: out.append((m(torch.from_numpy(i).permute(2,0,1)[None].float()/255)[0].float().clamp(0,1)*255).round().byte().permute(1,2,0).numpy())
    return out

def detourer(im, fond):
    """La couleur et l'opacité du bonhomme. Le fond : ce qui lui ressemble et tient d'un seul morceau assez grand ; au bord, l'encre se mélange au fond."""
    a=im.astype(np.float32); d=np.abs(a-fond).max(2); lum=a.mean(2); proche=((d<15)&(lum>fond.mean()-22)).astype(np.uint8); proche=cv2.morphologyEx(proche,cv2.MORPH_OPEN,np.ones((3,3),np.uint8))
    n,et,st,_=cv2.connectedComponentsWithStats(proche,connectivity=4); H,L=lum.shape; mini=H*L*.00035; sur=np.zeros(n,bool)
    for k in range(1,n):
        x,y,l,h,s=st[k]; bord=x<=1 or y<=1 or x+l>=L-1 or y+h>=H-1
        # un trou au milieu du bonhomme : du fond si sa couleur est bien celle du fond, pas celle du papier
        if s>mini and (bord or np.abs(np.median(a[et==k],0)-fond).max()<8): sur[k]=True
    fondsur=sur[et]
    # une ombre que le modèle a posée par terre : un gris à peine plus foncé que le fond, d'un seul tenant avec lui, loin de l'encre
    encre=cv2.dilate((lum<130).astype(np.uint8),cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(9,9)))>0; gris=(d<70)&(lum<fond.mean()+5)&(np.abs(a-lum[...,None]-(fond-fond.mean())).max(2)<16)&~encre
    n,et=cv2.connectedComponents((fondsur|gris).astype(np.uint8),connectivity=4); touche=np.zeros(n,bool); touche[np.unique(et[fondsur])]=True; touche[0]=False; fondsur=touche[et]
    dist=cv2.distanceTransform((~fondsur).astype(np.uint8),cv2.DIST_L2,3); bande=(dist>0)&(dist<6)
    sombre=np.clip((fond.mean()-lum)/(fond.mean()-ENCRE.mean()-14),0,1); clair=np.clip((d-9)/16,0,1)
    # le papier va jusqu'au bord ; le liseré blanc que l'agrandissement laisse le long de l'encre, non (un ou deux pixels d'épaisseur)
    k5=np.ones((5,5),np.uint8); papier=cv2.dilate(cv2.morphologyEx(((lum>fond.mean()+4)&~fondsur).astype(np.uint8),cv2.MORPH_OPEN,k5),k5)>0; clair=np.where(papier,clair,0); al=np.where(fondsur,0,1).astype(np.float32); al=np.where(bande,np.maximum(sombre,np.where(lum>fond.mean()+4,clair,0)),al)
    # l'intérieur du trait est plein ; dehors, ce qui reste du mélange
    dedans=cv2.dilate(((al>.92)&~fondsur).astype(np.uint8),np.ones((3,3),np.uint8)); al=np.where((dist>=3)&(dedans>0),1,al); al=cv2.GaussianBlur(al,(0,0),.55)*(~fondsur|(cv2.dilate((al>.2).astype(np.uint8),np.ones((3,3),np.uint8))>0))
    c=np.where((al>.03)[...,None],(a-(1-al[...,None])*fond)/np.maximum(al[...,None],.03),a); return np.clip(c,0,255), al

def sans_taches(al):
    """Le bonhomme est d'un seul tenant : une tache ou un trait isolé, laissé par le modèle à côté de lui, s'en va."""
    n,et,st,_=cv2.connectedComponentsWithStats((al>.12).astype(np.uint8),connectivity=8)
    if n<3: return al
    k=1+int(np.argmax(st[1:,4])); petit=np.zeros(n,bool); petit[1:]=st[1:,4]<.03*st[k,4]; return np.where(cv2.dilate(petit[et].astype(np.uint8),np.ones((5,5),np.uint8))*(et!=k)>0,0,al)
# la chair autour de chaque os, en mètres : au large (rien du bonhomme n'en sort), et au plus juste
CHAIR=[((1,8),.20,.13),((1,11),.20,.13),((8,11),.135,.095),((8,9),.105,.07),((11,12),.105,.07),((9,10),.085,.055),((12,13),.085,.055),((10,19),.08,.05),((13,18),.08,.05),((2,3),.09,.05),((5,6),.09,.05),((3,4),.075,.045),((6,7),.075,.045)]
def autour(p,pt,m,H,L,large):
    """Vrai où le bonhomme peut être, d'après ses os (au quart de la taille, puis agrandi)."""
    r=4; yy,xx=np.mgrid[0:H//r+1,0:L//r+1].astype(np.float32)*r; ok=np.zeros(yy.shape,bool); J=[pt(j) for j in p.J]; t=(p.J[16]+p.J[17])/2
    S=[(J[a],J[b],(R if large else juste)*m) for (a,b),R,juste in CHAIR]+[(pt(t),pt(t),(.21 if large else .27)*m)]+[(pt(M.mean(0)),pt(M.mean(0)),(.12 if large else .09)*m) for M in p.M]
    for a,b,R in S: u=b-a; k=np.clip(((xx-a[0])*u[0]+(yy-a[1])*u[1])/max(float(u@u),1e-6),0,1); ok|=(xx-a[0]-k*u[0])**2+(yy-a[1]-k*u[1])**2<R*R
    return cv2.resize(ok.astype(np.float32),(yy.shape[1]*r,yy.shape[0]*r),interpolation=cv2.INTER_LINEAR)[:H,:L]
def sans_fils(al,g,m):
    """Des filets ou des gouttes que le modèle laisse sous lui (les pieds d'un tabouret) : ce qui est fin, et hors de sa chair (g), s'en va."""
    r=max(2,int(.015*m)); k=lambda n: cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(2*n+1,2*n+1)); plein=cv2.dilate(cv2.morphologyEx((al>.5).astype(np.uint8),cv2.MORPH_OPEN,k(r)),k(r//2+3))
    fil=(al>.02)&(plein==0)&(g<.5); return np.where(fil,0,al)
def couleurs_a_lui(c,al):
    """Une tache d'une couleur qu'il n'a pas (mauve, bleu, vert, rouge vif : un reste des os colorés que le modèle suit) prend la couleur d'autour."""
    x=np.clip(c,0,255); h=cv2.cvtColor((x/255).astype(np.float32),cv2.COLOR_RGB2HSV)[...,0]; d=x.max(2)-x.min(2); f=((al>.5)&(((d>80)&(h>58)&(h<352))|((d>120)&(h>27)&(h<=58)&(x.max(2)>170)))).astype(np.uint8); f=cv2.morphologyEx(f,cv2.MORPH_OPEN,np.ones((3,3),np.uint8))
    if not f.any(): return c
    f=cv2.dilate(f,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(9,9)))*(al>.02).astype(np.uint8); return np.where(f[...,None]>0,cv2.inpaint(x.round().astype(np.uint8),f,5,cv2.INPAINT_TELEA).astype(np.float32),c).astype(np.float32)
def sans_objet(lui,poses,pt,m,H,L):
    """Un tabouret, une caisse que le modèle a glissés sous lui : si, sur la moitié des images, son dessin s'étend loin de ses os, on coupe tout ce qui en est loin, et ce qui touche sa peau sans être de ses couleurs."""
    loin=[]
    for (c,al),p in zip(lui,poses): g=autour(p,pt,m*1.0,H,L,True); loin.append(float(((al>.5)&(cv2.erode((g<.5).astype(np.uint8),np.ones((3,3),np.uint8),iterations=max(1,int(.07*m/2)))>0)).sum())/m**2*1e4)
    if np.median(loin)<25: return lui
    print("  un objet en trop, coupé :",round(float(np.median(loin))),"cm²",flush=True); r=[]
    for (c,al),p in zip(lui,poses):
        g=autour(p,pt,m,H,L,True); j=autour(p,pt,m,H,L,False); h=cv2.cvtColor(np.clip(c,0,255).astype(np.uint8),cv2.COLOR_RGB2HSV).astype(np.float32); autre=((h[...,1]>46)&(h[...,2]>70)&(h[...,0]*2>24)&(h[...,0]*2<330)).astype(np.uint8)      # ni blanc, ni encre, ni corail
        autre=cv2.dilate(cv2.morphologyEx(autre,cv2.MORPH_OPEN,np.ones((3,3),np.uint8)),np.ones((9,9),np.uint8)); tete=pt((p.J[16]+p.J[17])/2); yy,xx=np.mgrid[0:H,0:L]; peau=(autre>0)&(j>=.5)&((xx-tete[0])**2+(yy-tete[1])**2>(.27*m)**2); c=np.where(peau[...,None],c.mean(2,keepdims=True),c); al=al*np.clip(g*2-.5,0,1)*(1-cv2.GaussianBlur(((autre>0)&(j<.5)).astype(np.float32),(0,0),1.)); r.append((c,sans_taches(al)))
    return r
def eclaircir_fonte(rgb, al, centres, rayon, yy, xx):
    """La fonte des haltères (dessinés par le modèle, dans les mains) s'éclaircit comme le reste du matériel, pour se voir aussi sur le fond sombre ; ni l'encre, ni les cheveux."""
    pas=lambda x,a,b: (lambda t: t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1)); pres=np.zeros(al.shape,np.float32)
    for x,y in centres: pres=np.maximum(pres,np.clip((rayon-np.hypot(xx-x,yy-y))/(rayon*.12),0,1))
    z=cv2.medianBlur(rgb.astype(np.uint8),9).astype(np.float32); L=z.mean(2); gris=pas(L,36,48)*(1-pas(L,96,124))*pas(z[...,2]-z[...,0],-10,-2)*(1-pas(z.max(2)-z.min(2),30,46))
    return rgb+(pres*gris*pas(rgb.mean(2),26,46))[...,None]*np.array([20,19,23],np.float32)

def decalages(petites, voulus, c, e, v, poses):
    """Où sont vraiment ses poings (mètres, à droite et en haut), par rapport au geste demandé : le matériel tenu les suit."""
    R=np.full((len(petites),2,2),np.nan); base=[5,9,13,17]
    for k,im in enumerate(petites):
        P=pose.points(im)
        for i in (0,1):
            m=v.mains(poses[k])[i][base]; q=P[(112 if i==0 else 91)+np.array(base)]; po=P[10 if i==0 else 9]; vp=v.corps(poses[k])[4+3*i]
            if q[:,2].mean()>.45: o=(q[:,:2]-m[:,:2]).mean(0)
            elif po[2]>.5: o=po[:2]-vp[:2]
            else: continue
            o=np.array([o[0],-o[1]])/v.e
            if np.linalg.norm(o)<.075: R[k,i]=o
    for i in (0,1):
        for j in (0,1):
            y=R[:,i,j]; ok=~np.isnan(y)
            if ok.sum()<5: R[:,i,j]=0; continue
            y=np.interp(np.arange(len(y)),np.where(ok)[0],y[ok]); y=np.array([np.median(y[max(0,t-3):t+4]) for t in range(len(y))]); g=np.exp(-.5*(np.arange(-6,7)/2.4)**2); R[:,i,j]=np.convolve(np.pad(y,6,mode="edge"),g/g.sum(),"valid")
    return R

def etendue(petites, v, poses):
    """Jusqu'où va vraiment son dessin (mètres : gauche, droite, bas, haut) : pieds, fesses ou cheveux dépassent parfois. Près de ses os seulement : pas les meubles que le modèle invente."""
    fond=np.median(petites[:,:6].reshape(-1,3),0).astype(np.float32); H,L=petites.shape[1:3]; pt=lambda P: v.voir(P)[0][:2]; B=[]
    for t in range(0,len(petites),2):
        ys,xs=np.where(detourer(petites[t],fond)[1]*autour(poses[t],pt,v.e,H,L,True)>.5)
        if len(ys): B.append((xs.min(),xs.max()+1,ys.max()+1,ys.min()))
    if not B: return None
    B=np.array(B,float); return (B[:,0].min()-v.ox)/v.e,(B[:,1].max()-v.ox)/v.e,(v.oy-B[:,2].max())/v.e,(v.oy-B[:,3].min())/v.e

def reunir(calques, bord, bas):
    """Les calques, du fond vers l'œil -> une image RVBA. `bord` : la machine s'efface vers les bords de l'image ; `bas` : tout s'efface vers le bas."""
    H,L=calques[0][1].shape; va=np.zeros((H,L),np.float32); vc=np.zeros((H,L,3),np.float32)
    for c,a,mat in calques: a=a*bord if mat else a; vc=c*a[...,None]+vc*(1-a[...,None]); va=a+va*(1-a)
    return np.dstack([vc/np.maximum(va[...,None],1e-3),va*bas*255]).round().clip(0,255).astype(np.uint8)
def famille(nom):
    """Un exercice décrit par une règle (regles.py) : son geste, son matériel et son cadrage."""
    import regles; assert not regles.charger({nom}), nom; return exos.EXOS[nom]
def geste_demande(nom):
    """La formule du geste telle qu'elle était au moment du calcul (preparer) : la vidéo et le matériel vont ensemble."""
    f=f"{W}/prog/{nom}-exos.py"
    if not os.path.exists(f): return exos
    import importlib.util; m=importlib.util.spec_from_file_location("exos_"+nom.replace("-","_"),f); x=importlib.util.module_from_spec(m); m.loader.exec_module(x); return x
def preparer(nom, seules=None):
    """Tout ce qu'il faut pour composer les images : le bonhomme agrandi et détouré, la caméra, le cadre, et de combien ses mains s'écartent du geste demandé. seules : quelques images, pour un essai."""
    cle=nom; ex=geste_demande(cle); nom=re.sub(r"(-[gv]\d+)+$","",cle); e=ex.EXOS[nom] if nom in ex.EXOS else famille(nom); t0=time.time()      # « -g5 » : un autre tirage du même geste
    c=corps_mesure(); v=ex.Vue(e,c); petites=np.load(f"{W}/prog/{cle}-images.npy"); N=len(petites); q=[mv.doux(i/(N-1)) for i in range(N)]; f=f"{W}/prog/poses/{cle}.npz"; v,poses,q=poses_fichier.lire(f,ex) if os.path.exists(f) else (v,[e["geste"](c,x) for x in q],q); assert len(poses)==N
    x0,x1,y0,y1=mt.SCENES[e.get("comme",nom)]; buste=e.get("buste")
    coupe=buste or nom in mt.BAS_SCENE      # le bas de l'image s'efface dans le fond : ses jambes n'y sont pas, ou ne disent rien du geste
    if coupe: y0=max(v.cadre[2]+.006,mt.BAS_SCENE.get(nom,0))
    if (B:=etendue(petites,v,poses)): x0,x1,y1=min(x0,B[0]-.025),max(x1,B[1]+.025),max(y1,B[3]+.025); y0=y0 if coupe else min(y0,B[2]-.03)
    m=LARGE/(x1-x0); L=LARGE; H=round((y1-y0)*m/2)*2; k=m/v.e
    dec=decalages(petites,None,c,e,v,poses); print(nom,"poings : écart moyen",round(float(np.abs(dec).mean()*100),1),"cm, au plus",round(float(np.abs(dec).max()*100),1),"cm",flush=True)
    ct,st,cp,sp=np.cos(v.t),np.sin(v.t),np.cos(v.p),np.sin(v.p); droite=np.array([ct,0,st]); haut=np.array([st*sp,cp,-ct*sp])      # les axes de l'image, dans le monde
    pt=lambda P: (lambda a: np.array([(a[0]-v.ox)/v.e*m-x0*m,y1*m-((v.oy-a[1])/v.e)*m]))(v.voir(P)[0]); prof=lambda P: float(v.profondeur(P)[0])
    cache=f"{W}/prog/grandes/{cle}"; os.makedirs(cache,exist_ok=True); noms=[f"{cache}/{i:02d}.png" for i in range(N)]
    if not all(os.path.exists(f) and os.path.getmtime(f)>os.path.getmtime(f"{W}/prog/{cle}-images.npy") for f in noms): [cv2.imwrite(f,g[...,::-1],[cv2.IMWRITE_PNG_COMPRESSION,1]) for f,g in zip(noms,agrandir(petites))]
    grandes=[cv2.imread(f)[...,::-1].copy() for f in noms]; fond=np.median(np.concatenate([g[:40].reshape(-1,3)[::7] for g in grandes]),0).astype(np.float32); print("  agrandi",round(time.time()-t0),"s, fond",fond,flush=True)
    A=np.array([[k/4,0,(-v.ox)/v.e*m-x0*m],[0,k/4,y1*m-v.oy/v.e*m]],np.float32); lui=[]
    garder=list(range(N)) if seules is None else list(seules)
    for g in (grandes[t] for t in garder):
        z=cv2.warpAffine(g,A,(L,H),flags=cv2.INTER_AREA if k<4 else cv2.INTER_CUBIC,borderMode=cv2.BORDER_CONSTANT,borderValue=tuple(float(x) for x in fond)); c_,al_=detourer(z,fond); lui.append((c_,sans_taches(al_)))
    lui=[(c_,sans_taches(sans_fils(al_,autour(p,pt,m,H,L,True),m))) for (c_,al_),p in zip(sans_objet(lui,[poses[t] for t in garder],pt,m,H,L),[poses[t] for t in garder])]
    lui=dict(zip(garder,[(couleurs_a_lui(c_,al_),al_) for c_,al_ in lui]))
    yy,xx=np.mgrid[0:H,0:L].astype(np.float32); bas=np.clip((H-1-yy)/(mt.FONDU.get(nom,.15)*m),0,1) if coupe else 1.; bord=np.clip(np.minimum(xx,L-1-xx)/(.05*m),0,1)*np.clip(yy/(.05*m),0,1); bas=bas*bas*(3-2*bas) if coupe else 1.
    E0={"pres":0 if prof(np.array([-.3,1,0]))>prof(np.array([.3,1,0])) else 1}; tv=e.get("vignette",N-1)
    droit=lambda x: np.where(x[...,3:]>0,x[...,:3]/np.maximum(x[...,3:]/255,1e-3),0) if PREMUL else x[...,:3]
    return SimpleNamespace(**locals())
def composer(s, t, E):
    """Une image : les calques, du fond vers l'œil."""
    p=s.poses[t]; dec=s.dec[t]; p2=s.ex.Pose(p.J,p.M,[(g+s.droite*dec[i,0]+s.haut*dec[i,1],l,a,n) for i,(g,l,a,n) in enumerate(p.prise)]); [setattr(p2,k,x) for k,x in vars(p).items() if k not in vars(p2)]; T=[mt.Toile(s.L,s.H,s.pt,s.prof,s.m,mt.TEINTES) for _ in range(3)]; mt.poser_corps(*T,p2); mt.MATERIEL[s.e.get("comme",s.nom)](*T,p2,s.q[t],E)
    K=[x.image().astype(np.float32) for x in T]; rgb,al=s.lui[t]; C=lambda k: (s.droit(k),k[...,3]/255,True)
    if s.e.get("materiel")=="halteres": rgb=eclaircir_fonte(rgb,al,[s.pt(x[0]) for x in p2.prise],.20*s.m,s.yy,s.xx)
    rgb,al,derriere,devant=poings.remplacer(rgb,al,p,dec,s.droite,s.haut,T[2],poings.tenus(p2,mt.MATERIEL[s.e.get("comme",s.nom)],s.q[t],E,E["pres"]))      # ses mains, trop petites chez le modèle, laissent la place aux nôtres, refermées sur ce qu'elles tiennent
    return [C(K[0]),(s.droit(derriere),derriere[...,3]/255,False),(rgb,al,False),C(K[2]),(s.droit(devant),devant[...,3]/255,False),C(K[1])]
def monter(nom):
    s=preparer(nom); cle,nom,N,H,L,m,lui,buste,tv,W_,fond,t0,bord,bas,e=s.cle,s.nom,s.N,s.H,s.L,s.m,s.lui,s.buste,s.tv,W,s.fond,s.t0,s.bord,s.bas,s.e; E=dict(s.E0); im=[]
    for t in range(N):
        calques=composer(s,t,E); im.append(reunir(calques,bord,bas))
        if t==tv: vignette=reunir(calques,1.,1.)      # la vignette garde le bas entier, et les bords de la machine
    # la vignette : la fin du geste, lui et son matériel, dans un carré (la tête jusqu'aux hanches, ou tout le corps)
    ys,xs=np.where(lui[tv][1]>.5); x0v,x1v,y0v,y1v=xs.min(),xs.max(),ys.min(),ys.max(); cote=(max(x1v-x0v,min(.96*m,y1v-y0v)) if buste else max(x1v-x0v,y1v-y0v))*1.06; cote=min(cote,H,L)
    cx=(x0v+x1v)/2; cx=min(max(cx,cote/2),L-cote/2); hy=max(0,y0v-.04*cote) if buste else (y0v+y1v)/2-cote/2; hy=min(max(hy,0),H-cote); print("  posé",round(time.time()-t0),"s",flush=True)
    os.makedirs(W+"/prog/fini",exist_ok=True); f=f"{W}/prog/fini/{cle if os.environ.get('PAR_CLE') else e['id']}.geste"; poids=compresser.ecrire(f,compresser.stabiliser(np.stack(im)),compresser.reduire(vignette[round(hy):round(hy+cote),round(cx-cote/2):round(cx+cote/2)]))
    # la planche de contrôle : ce que l'iPhone lira vraiment, sur les deux fonds
    if not os.path.exists(os.environ.get("LIBGESTE",os.path.join(os.path.dirname(os.path.abspath(compresser.__file__)),"libgeste.so"))): print("  fini",cle,round(time.time()-t0),"s (sans planche)"); return
    r=compresser.relire(f)[::-1]; assert len(r)==N; v=compresser.relire(f,True)[0]; b=np.concatenate([np.concatenate([compresser.poser(r[i],fond) for i in (0,N//3,2*N//3,N-1)]+[cv2.resize(compresser.poser(np.pad(v,((0,max(0,v.shape[0]*H//L-v.shape[0])),(0,0),(0,0))),fond),(L,H))],1) for fond in compresser.FONDS],0)
    b=Image.fromarray(b.round().clip(0,255).astype(np.uint8)); b.thumbnail((2400,2400)); b.save(f"{W}/prog/{cle}-monte.png"); print("  fini",cle,L,"x",H,round(os.path.getsize(f)/1024),"Ko (dessin, transparence, vignette, la sienne :",[round(p/1024,1) for p in poids],")",round(time.time()-t0),"s",flush=True)

def monter_entier(cle):
    """Un exercice dessiné en entier par l'IA (bonhomme, mains, machine) : on détoure, on enlève ce qu'elle aurait inventé hors du croquis, on range."""
    t0=time.time(); petites=np.load(f"{W}/prog/{cle}-images.npy"); croquis=np.load(f"{W}/prog/{cle}-croquis.npy"); N,h,l=petites.shape[:3]; nom=re.sub(r"(-[egv]\d+)+$","",cle); nom in exos.EXOS or famille(nom); import croquis_scene; e=croquis_scene.regler(nom); v,poses,q=poses_fichier.lire(f"{W}/prog/poses/{cle}.npz",exos); z=np.load(f"{W}/prog/poses/{cle}.npz"); cadre=z["cadre"]; am=int(z["amorce"]) if "amorce" in z else 0; assert len(poses)==N      # am : les premières images, où le geste attend que le dessin se pose
    dossier=f"{W}/prog/grandes/{cle}"; os.makedirs(dossier,exist_ok=True); noms=[f"{dossier}/{i:02d}.png" for i in range(N)]
    if not all(os.path.exists(f) for f in noms): [cv2.imwrite(f,g[...,::-1],[cv2.IMWRITE_PNG_COMPRESSION,1]) for f,g in zip(noms,agrandir(petites))]
    petites,croquis,poses,noms=petites[am:],croquis[am:],poses[am:],noms[am:]; N-=am
    fc=np.array((242,234,219),np.float32); dessus=[cv2.dilate((np.abs(c.astype(np.float32)-fc).max(2)>14).astype(np.uint8),np.ones((3,3),np.uint8)) for c in croquis]; m=min(l/(cadre[1]-cadre[0]),h/(cadre[3]-cadre[2])); r=max(3,int(.035*m))      # la place du croquis, à trois centimètres près
    tout=np.max(dessus,0); ys,xs=np.where(tout>0); mg=int(.03*m); X0,X1,Y0,Y1=max(0,xs.min()-mg),min(l,xs.max()+mg),max(0,ys.min()-mg),min(h,ys.max()+mg); k=LARGE/(X1-X0); L=LARGE; H=round((Y1-Y0)*k/2)*2; fond=None; im=[]; buste=e.get("buste"); tv=min(e.get("vignette",N-1),N-1)
    yy,xx=np.mgrid[0:H,0:L].astype(np.float32); bas=np.clip((H-1-yy)/(.15*m*k),0,1) if buste else 1.; bas=bas*bas*(3-2*bas) if buste else 1.; A=np.array([[k/4,0,-X0*k],[0,k/4,-Y0*k]],np.float32)
    for t in range(N):
        g=cv2.imread(noms[t])[...,::-1]
        if fond is None: fond=np.median(np.concatenate([g[:40].reshape(-1,3)[::7],g[:,:24].reshape(-1,3)[::7]]),0).astype(np.float32)
        z=cv2.warpAffine(g,A,(L,H),flags=cv2.INTER_AREA if k<4 else cv2.INTER_CUBIC,borderMode=cv2.BORDER_CONSTANT,borderValue=tuple(float(x) for x in fond)); c,al=detourer(z,fond); place=cv2.dilate(dessus[t],cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(2*r+1,2*r+1))).astype(np.float32); place=cv2.GaussianBlur(cv2.resize(place[Y0:Y1,X0:X1],(L,H),interpolation=cv2.INTER_LINEAR),(0,0),2.)
        n,et,st,_=cv2.connectedComponentsWithStats((al>.12).astype(np.uint8),connectivity=8); petit=np.zeros(n,bool); petit[1:]=st[1:,4]<.0006*H*L; al=np.where(cv2.dilate(petit[et].astype(np.uint8),np.ones((3,3),np.uint8))>0,0,al)*np.clip(place*1.4-.2,0,1); c=couleurs_a_lui(c,al); im.append(reunir([(c,al,False)],1.,bas))
        if t==tv: vignette=reunir([(c,al,False)],1.,1.)
    J=np.array([v.voir(p_)[0][:2] for p_ in poses[tv].J]+[v.voir((poses[tv].J[16]+poses[tv].J[17])/2+HAUT_*.16)[0][:2]]); mx=(l-(cadre[1]-cadre[0])*m)/2; my=(h-(cadre[3]-cadre[2])*m)/2; P=np.stack([(((J[:,0]-v.ox)/v.e-cadre[0])*m+mx-X0)*k,((cadre[3]-(v.oy-J[:,1])/v.e)*m+my-Y0)*k],1)
    if buste: P=P[[j for j in range(len(P)) if j not in (9,10,12,13,18,19)]]
    (x0,y0),(x1,y1)=P.min(0)-.09*m*k,P.max(0)+.09*m*k; cote=min(max(x1-x0,y1-y0),H,L); cx=min(max((x0+x1)/2,cote/2),L-cote/2); hy=min(max((y0+y1)/2-cote/2,0),H-cote)
    os.makedirs(W+"/prog/fini",exist_ok=True); f=f"{W}/prog/fini/{cle if os.environ.get('PAR_CLE') else e['id']}.geste"; poids=compresser.ecrire(f,compresser.stabiliser(np.stack(im)),compresser.reduire(vignette[round(hy):round(hy+cote),round(cx-cote/2):round(cx+cote/2)]),round(compresser.IPS*N/(N+am))); print("  fini",cle,L,"x",H,round(os.path.getsize(f)/1024),"Ko",round(time.time()-t0),"s",flush=True)
    # la planche de contrôle : le croquis demandé au-dessus, ce que l'iPhone montrera dessous, sur les deux fonds
    if not os.path.exists(os.environ.get("LIBGESTE",os.path.join(os.path.dirname(os.path.abspath(compresser.__file__)),"libgeste.so"))): return
    R=compresser.relire(f)[::-1]; K=(0,N//3,2*N//3,N-1); haut=np.concatenate([cv2.resize(croquis[i][Y0:Y1,X0:X1],(L,H),interpolation=cv2.INTER_CUBIC) for i in K],1); b=np.concatenate([haut]+[np.concatenate([compresser.poser(R[i],fd) for i in K],1) for fd in (fond,compresser.FONDS[-1])],0); b=Image.fromarray(b.round().clip(0,255).astype(np.uint8)); b.thumbnail((2400,2800)); b.save(f"{W}/prog/{cle}-monte.png")
HAUT_=np.array([0,1.,0])
# skia rend des couleurs prémultipliées : on le vérifie une fois
_t=mt.Toile(8,8,None,None,100,mt.TEINTES); _t.c.clear(mt.skia.Color(200,100,50,128)); PREMUL=_t.image()[0,0,0]<150
if __name__=="__main__":
    for n in sys.argv[1:]: (monter_entier if re.search(r"-e\d+",n) else monter)(n)
