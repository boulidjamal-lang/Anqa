# Le bonhomme (images du modèle) et le matériel (dessiné) réunis : agrandi, détouré, posé sur le fond exact de l'app, aller puis retour en boucle.
# usage : monter_exercice.py <nom>…  -> prog/fini/<id>-clair.mp4, <id>-sombre.mp4, <id>.png
import os, sys, time, json, subprocess, numpy as np, cv2, torch, torch.nn as nn, torch.nn.functional as F
ICI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, ICI)
W = os.environ.get("WAN", os.path.expanduser("~/wan"))      # les modèles (telecharger.sh) et, dans prog/, ce qui est calculé
from PIL import Image
import imageio_ffmpeg, mouvement as mv, exos, materiel as mt, pose
from corps_encre import corps_mesure
torch.set_num_threads(int(os.environ.get("FILS","2"))); FONDS={"clair":((242,234,219),mt.CLAIR),"sombre":((19,16,14),mt.SOMBRE)}; LARGE=1080; IPS=20; ENCRE=np.array(mt.ENCRE,np.float32)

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

def eclaircir_fonte(rgb, al, centres, rayon, yy, xx):
    """Sur le fond sombre, la fonte des haltères (dessinés par le modèle, dans les mains) s'éclaircit comme le reste du matériel ; ni l'encre, ni les cheveux."""
    pas=lambda x,a,b: (lambda t: t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1)); pres=np.zeros(al.shape,np.float32)
    for x,y in centres: pres=np.maximum(pres,np.clip((rayon-np.hypot(xx-x,yy-y))/(rayon*.12),0,1))
    z=cv2.medianBlur(rgb.astype(np.uint8),9).astype(np.float32); L=z.mean(2); gris=pas(L,36,48)*(1-pas(L,96,124))*pas(z[...,2]-z[...,0],-10,-2)*(1-pas(z.max(2)-z.min(2),30,46))
    return rgb+(pres*gris*pas(rgb.mean(2),26,46))[...,None]*np.array([36,34,40],np.float32)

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

def geste_demande(nom):
    """La formule du geste telle qu'elle était au moment du calcul (preparer) : la vidéo et le matériel vont ensemble."""
    f=f"{W}/prog/{nom}-exos.py"
    if not os.path.exists(f): return exos
    import importlib.util; m=importlib.util.spec_from_file_location("exos_"+nom.replace("-","_"),f); x=importlib.util.module_from_spec(m); m.loader.exec_module(x); return x
def monter(nom):
    t0=time.time(); ex=geste_demande(nom); e=ex.EXOS[nom]; c=corps_mesure(); v=ex.Vue(e,c); petites=np.load(f"{W}/prog/{nom}-images.npy"); N=len(petites); q=[mv.doux(i/(N-1)) for i in range(N)]; poses=[e["geste"](c,x) for x in q]
    x0,x1,y0,y1=mt.SCENES[nom]; buste=e.get("buste")
    coupe=buste or nom in mt.BAS_SCENE      # le bas de l'image s'efface dans le fond : ses jambes n'y sont pas, ou ne disent rien du geste
    if coupe: y0=max(v.cadre[2]+.006,mt.BAS_SCENE.get(nom,0))
    m=LARGE/(x1-x0); L=LARGE; H=round((y1-y0)*m/2)*2; k=m/v.e
    dec=decalages(petites,None,c,e,v,poses); print(nom,"poings : écart moyen",round(float(np.abs(dec).mean()*100),1),"cm, au plus",round(float(np.abs(dec).max()*100),1),"cm",flush=True)
    ct,st,cp,sp=np.cos(v.t),np.sin(v.t),np.cos(v.p),np.sin(v.p); droite=np.array([ct,0,st]); haut=np.array([st*sp,cp,-ct*sp])      # les axes de l'image, dans le monde
    pt=lambda P: (lambda a: np.array([(a[0]-v.ox)/v.e*m-x0*m,y1*m-((v.oy-a[1])/v.e)*m]))(v.voir(P)[0]); prof=lambda P: float(v.profondeur(P)[0])
    cache=f"{W}/prog/grandes/{nom}"; os.makedirs(cache,exist_ok=True); noms=[f"{cache}/{i:02d}.png" for i in range(N)]
    if not all(os.path.exists(f) and os.path.getmtime(f)>os.path.getmtime(f"{W}/prog/{nom}-images.npy") for f in noms): [cv2.imwrite(f,g[...,::-1],[cv2.IMWRITE_PNG_COMPRESSION,1]) for f,g in zip(noms,agrandir(petites))]
    grandes=[cv2.imread(f)[...,::-1].copy() for f in noms]; fond=np.median(np.concatenate([g[:40].reshape(-1,3)[::7] for g in grandes]),0).astype(np.float32); print("  agrandi",round(time.time()-t0),"s, fond",fond,flush=True)
    A=np.array([[k/4,0,(-v.ox)/v.e*m-x0*m],[0,k/4,y1*m-v.oy/v.e*m]],np.float32); lui=[]
    for g in grandes:
        z=cv2.warpAffine(g,A,(L,H),flags=cv2.INTER_AREA if k<4 else cv2.INTER_CUBIC,borderMode=cv2.BORDER_CONSTANT,borderValue=tuple(float(x) for x in fond)); lui.append(detourer(z,fond))
    yy,xx=np.mgrid[0:H,0:L].astype(np.float32); bas=np.clip((H-1-yy)/(mt.FONDU.get(nom,.15)*m),0,1) if coupe else 1.; bord=np.clip(np.minimum(xx,L-1-xx)/(.05*m),0,1)*np.clip(yy/(.05*m),0,1); bas=bas*bas*(3-2*bas) if coupe else 1.
    E0={"pres":0 if prof(np.array([-.3,1,0]))>prof(np.array([.3,1,0])) else 1}; sortie={}; tv=e.get("vignette",N-1)
    droit=lambda x: np.where(x[...,3:]>0,x[...,:3]/np.maximum(x[...,3:]/255,1e-3),0) if PREMUL else x[...,:3]
    for theme,(coul,teintes) in FONDS.items():
        E=dict(E0); im=[]
        for t in range(N):
            p=poses[t]; p2=ex.Pose(p.J,p.M,[(g+droite*dec[t,i,0]+haut*dec[t,i,1],l,a,n) for i,(g,l,a,n) in enumerate(p.prise)]); T=[mt.Toile(L,H,pt,prof,m,teintes) for _ in range(3)]; mt.MATERIEL[nom](*T,p2,q[t],E)
            K=[x.image().astype(np.float32) for x in T]; rgb,al=lui[t]; poings=np.zeros((H,L),np.float32)
            for i in ((E0["pres"],) if nom in mt.POING_PROCHE else (0,1)): z=pt(p2.prise[i][0]); poings=np.maximum(poings,np.clip((e.get("poing",.056)*m-np.hypot(xx-z[0],yy-z[1]))/1.5+.5,0,1))
            if theme=="sombre" and e.get("materiel")=="halteres": rgb=eclaircir_fonte(rgb,al,[pt(x[0]) for x in p2.prise],.20*m,yy,xx)
            calques=[(droit(K[0]),K[0][...,3]/255,True),(rgb,al,False),(droit(K[2]),K[2][...,3]/255,True),(rgb,al*poings,False),(droit(K[1]),K[1][...,3]/255,True)]
            o=np.empty((H,L,3),np.float32); o[:]=coul
            for c_,a_,mat in calques: a_=(a_*bord if mat else a_)[...,None]; o=o*(1-a_)+c_*a_
            im.append((o*np.atleast_3d(bas)+np.array(coul,np.float32)*(1-np.atleast_3d(bas))).round().clip(0,255).astype(np.uint8))
            if theme=="clair" and t==tv:
                va=np.zeros((H,L),np.float32); vc=np.zeros((H,L,3),np.float32)
                for c_,a_,_ in calques: vc=c_*a_[...,None]+vc*(1-a_[...,None]); va=a_+va*(1-a_)
        sortie[theme]=im
    os.makedirs(W+"/prog/fini",exist_ok=True); ident=e["id"]; ordre=[0]*2+list(range(N))+[N-1]*2+list(range(N-2,0,-1))
    for theme,im in sortie.items():
        f=f"{W}/prog/fini/{ident}-{theme}.mp4"; cmd=[imageio_ffmpeg.get_ffmpeg_exe(),"-y","-v","error","-f","rawvideo","-pix_fmt","rgb24","-s",f"{L}x{H}","-r",str(IPS),"-i","-","-vf","scale=out_color_matrix=bt709:out_range=tv,setparams=range=tv:color_primaries=bt709:color_trc=iec61966-2-1:colorspace=bt709","-c:v","libx264","-preset","slow","-tune","film","-crf","24","-pix_fmt","yuv420p","-x264-params","colorprim=bt709:transfer=iec61966-2-1:colormatrix=bt709","-color_primaries","bt709","-color_trc","iec61966-2-1","-colorspace","bt709","-movflags","+faststart","-an",f]
        s=subprocess.Popen(cmd,stdin=subprocess.PIPE); [s.stdin.write(im[i].tobytes()) for i in ordre]; s.stdin.close(); assert s.wait()==0
    # la vignette : la fin du geste, lui et son matériel, sans fond, dans un carré (la tête jusqu'aux hanches, ou tout le corps)
    ys,xs=np.where(lui[tv][1]>.5); x0v,x1v,y0v,y1v=xs.min(),xs.max(),ys.min(),ys.max(); cote=(max(x1v-x0v,min(.96*m,y1v-y0v)) if buste else max(x1v-x0v,y1v-y0v))*1.06; cote=min(cote,H,L)
    cx=(x0v+x1v)/2; cx=min(max(cx,cote/2),L-cote/2); hy=max(0,y0v-.04*cote) if buste else (y0v+y1v)/2-cote/2; hy=min(max(hy,0),H-cote)
    x=np.dstack([vc/np.maximum(va[...,None],1e-3),va*255]).clip(0,255).astype(np.uint8); Image.fromarray(x,"RGBA").crop((round(cx-cote/2),round(hy),round(cx+cote/2),round(hy+cote))).resize((264,264),Image.LANCZOS).save(f"{W}/prog/fini/{ident}.png",optimize=True)
    n=[0,N//3,2*N//3,N-1]; b=np.concatenate([np.concatenate([sortie[th][i] for i in n],1) for th in ("clair","sombre")],0); b=Image.fromarray(b); b.thumbnail((2000,2000)); b.save(f"{W}/prog/{nom}-monte.png")
    print("  fini",nom,L,"x",H,[os.path.getsize(f"{W}/prog/fini/{ident}-{th}.mp4")//1024 for th in sortie],"Ko",round(time.time()-t0),"s",flush=True)

# skia rend des couleurs prémultipliées : on le vérifie une fois
_t=mt.Toile(8,8,None,None,100,mt.CLAIR); _t.c.clear(mt.skia.Color(200,100,50,128)); PREMUL=_t.image()[0,0,0]<150
if __name__=="__main__":
    for n in sys.argv[1:]: monter(n)
