# Un geste fini : ses images sans fond (bonhomme et matériel ensemble) -> un seul fichier `.geste`, que l'app lit tel quel, sur fond clair comme sur fond sombre.
# AV1 10 bits (libaom), l'aller du mouvement de sa fin à son début ; l'app le rejoue dans un sens puis dans l'autre. La vignette des listes est dedans.
import ctypes, os, struct, subprocess, tempfile, numpy as np, cv2, imageio_ffmpeg
from concurrent.futures import ThreadPoolExecutor
FF=imageio_ffmpeg.get_ffmpeg_exe(); IPS=20; COTE=176; FONDS=((242,234,219),(19,16,14)); CRF,CRF_FOND,CRF_VIGNETTE=(int(x) for x in os.environ.get("CRF","59,61,39").split(","))

# Les couleurs : la luminance, puis deux axes choisis pour nos dessins (celui du corail et son perpendiculaire), amplifiés : ce que la compression y
# abîme se voit deux à quatre fois moins. Le lecteur C fait le chemin inverse (couleurs.h, écrit par ce fichier).
K1,K2,C1,C2=1.9,3.8,.30,.5; Y=np.array([.299,.587,.114]); _c=np.array([236.,103,66])/255; _1=_c-Y@_c; _1/=np.linalg.norm(_1); _2=np.cross(np.ones(3)/3**.5,_1); _2/=np.linalg.norm(_2)
AXES=np.stack([Y,_1*.62*K1,_2*.62*K2]); AXES[1]-=AXES[1].mean(); AXES[2]-=AXES[2].mean(); RETOUR=np.linalg.inv(AXES)
def couleurs_h():
    e=255/1023*(1<<14); l=["/* Écrit par ia-entrainement/videos/compresser.py (couleurs_h) : ne pas modifier à la main. */",f"#define VERS_RVB_Y {round(RETOUR[0,0]*e)}"]
    for i,n in enumerate("RVB"): l+=[f"#define VERS_{n}_1 {round(RETOUR[i,1]*e)}",f"#define VERS_{n}_2 {round(RETOUR[i,2]*e)}"]
    return "\n".join(l+[f"#define CENTRE_1 {round(C1*1023)}",f"#define CENTRE_2 {round(C2*1023)}"])+"\n"

def stabiliser(a, force=14.):
    """Les hachures, que le modèle redessine un peu à chaque image, moyennées le long du mouvement (deux images avant, deux après) : elles ne tremblent plus, et pèsent moins."""
    N,H,L=a.shape[:3]; fond=np.array(FONDS[0],np.float32); al=a[...,3:].astype(np.float32)/255; c=a[...,:3].astype(np.float32)*al+fond*(1-al); g=[cv2.cvtColor(x.round().astype(np.uint8),cv2.COLOR_RGB2GRAY) for x in c]
    yy,xx=np.mgrid[0:H,0:L].astype(np.float32); mul=lambda i: np.concatenate([c[i],al[i]*255],2)
    def une(t):
        dis=cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_FAST); ici=mul(t); s=ici.copy(); p=np.ones((H,L),np.float32)
        for k in (-2,-1,1,2):
            u=t+k
            if not 0<=u<N: continue
            f=dis.calc(g[t],g[u],None); w=cv2.remap(mul(u),xx+f[...,0],yy+f[...,1],cv2.INTER_CUBIC,borderMode=cv2.BORDER_REPLICATE); d=cv2.blur(np.abs(w-ici).mean(2),(13,13)); q=np.exp(-(d/force)**2)*(1. if abs(k)==1 else .7); s+=w*q[...,None]; p+=q
        s/=p[...,None]; A=np.clip(s[...,3:],0,255); A[al[t]==0]=0; col=np.where(A>2,(s[...,:3]-fond*(1-A/255))/np.maximum(A/255,.01),0); return np.dstack([col,A]).round().clip(0,255).astype(np.uint8)
    with ThreadPoolExecutor(int(os.environ.get("FILS","2"))) as e: return np.stack(list(e.map(une,range(N))))

def _plans(x):
    """Une image RVBA -> ses plans 10 bits : luminance, les deux axes à la demi-taille ; puis la transparence."""
    a=x[...,3]; H,L=a.shape; c=x[...,:3].astype(np.float32)/255; c[a==0]=0; p=c@AXES.T.astype(np.float32); dix=lambda z: (np.clip(z,0,1)*1023+.5).astype(np.uint16)
    return [dix(p[...,0])]+[dix(cv2.resize(p[...,i],(L//2,H//2),interpolation=cv2.INTER_AREA)+(C1 if i==1 else C2)) for i in (1,2)], [dix(a.astype(np.float32)/255)]+[np.full((H//2,L//2),512,np.uint16)]*2
def _coder(plans, crf, une_seule=False):
    """libaom -> les paquets AV1, un par image du flux."""
    H,L=plans[0][0].shape
    with tempfile.TemporaryDirectory() as d:
        f=d+"/x.ivf"; r=subprocess.run([FF,"-y","-v","error","-f","rawvideo","-color_range","pc","-pix_fmt","yuv420p10le","-s",f"{L}x{H}","-r",str(IPS),"-i","-","-pix_fmt","yuv420p10le","-c:v","libaom-av1","-cpu-used","1" if une_seule else "2","-row-mt","0","-threads","1","-g","300","-lag-in-frames","35","-crf",str(crf),"-b:v","0"]+(["-still-picture","1"] if une_seule else [])+["-f","ivf",f],input=b"".join(z.tobytes() for p in plans for z in p),capture_output=True)
        assert not r.returncode,r.stderr.decode()[-600:]; b=open(f,"rb").read()
    i=32; t=[]
    while i<len(b):
        n=struct.unpack_from("<I",b,i)[0]; o=b[i+12:i+12+n]; i+=12+n; o=o[2:] if o[:2]==b"\x12\x00" else o; t.append(struct.pack("<I",len(o))[:3]+o)
    return b"".join(t)
def ecrire(sortie, images, vignette=None, ips=IPS, tour=False):
    """images : N × H × L × 4 (RVBA, dans l'ordre du geste) ; vignette : un carré RVBA ; ips : la vitesse de lecture, en images par seconde ; tour : un tour complet, qui recommence sans revenir en arrière (gardé dans l'ordre)."""
    N,H,L=images.shape[:3]; assert H%2==0 and L%2==0; P=[_plans(x) for x in (images if tour else images[::-1])]; travaux=[([p[0] for p in P],CRF,False),([p[1] for p in P],CRF_FOND,False)]
    if vignette is not None: v=_plans(vignette); travaux+=[([v[0]],CRF_VIGNETTE,True),([v[1]],CRF_VIGNETTE+4,True)]
    with ThreadPoolExecutor(2) as e: pistes=list(e.map(lambda x: _coder(*x),travaux))
    pistes+=[b""]*(4-len(pistes)); open(sortie,"wb").write(b"GST1"+struct.pack("<HHHBBH",L,H,N,ips,int(tour),0 if vignette is None else vignette.shape[0])+struct.pack("<4I",*map(len,pistes))+b"".join(pistes)); return [len(p) for p in pistes]

def reduire(x, cote=COTE):
    """Une image RVBA ramenée à un carré de `cote` (la moyenne se fait sur les couleurs prémultipliées)."""
    x=x.astype(np.float32); a=x[...,3:]/255; p=cv2.resize(x[...,:3]*a,(cote,cote),interpolation=cv2.INTER_AREA); al=cv2.resize(a,(cote,cote),interpolation=cv2.INTER_AREA)[...,None]; return np.dstack([np.where(al>.004,p/np.maximum(al,.004),0),al*255]).round().clip(0,255).astype(np.uint8)

_lib=None
def relire(fichier, vignette=False):
    """Les images telles que l'iPhone les lira (le même code C) : N × H × L × 4, RVBA prémultiplié, de la fin du geste à son début (un tour complet : dans l'ordre)."""
    global _lib
    if _lib is None: _lib=ctypes.CDLL(os.environ.get("LIBGESTE",os.path.join(os.path.dirname(os.path.abspath(__file__)),"libgeste.so"))); _lib.geste_ouvrir.restype=ctypes.c_void_p; _lib.geste_ouvrir.argtypes=[ctypes.c_char_p,ctypes.c_size_t,ctypes.c_int]; _lib.geste_suivante.argtypes=[ctypes.c_void_p,ctypes.c_void_p,ctypes.c_size_t]; _lib.geste_fermer.argtypes=[ctypes.c_void_p]
    b=open(fichier,"rb").read(); L,H,N,_,_,v=struct.unpack_from("<HHHBBH",b,4); (L,H)=(v,v) if vignette else (L,H); g=_lib.geste_ouvrir(b,len(b),int(vignette)); assert g; out=[]; x=np.empty((H,L,4),np.uint8)
    while _lib.geste_suivante(g,x.ctypes.data,L*4)==1: out.append(x[...,[2,1,0,3]].copy())
    _lib.geste_fermer(g); return np.stack(out)
def poser(x, fond): x=x.astype(np.float32); return x[...,:3]+np.array(fond,np.float32)*(1-x[...,3:]/255)
if __name__=="__main__": print(couleurs_h(),end="")
