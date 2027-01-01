"""la vidéo de vérification du corps : film_revue.py sortie.mp4 [nom…] ; chaque mouvement de revue/, ses deux angles côte à côte, aller et retour deux fois"""
import sys,os,glob,cv2,numpy as np; from PIL import Image,ImageDraw,ImageFont
sys.path.insert(0,os.getcwd())
ORDRE=[("bras-cote","Bras levés sur le côté"),("bras-devant","Bras levés devant"),("bras-arriere","Coudes tirés en arrière"),("bras-croises","Bras ouverts puis croisés devant"),("rotation","Rotation de l'épaule, coudes à l'horizontale"),("epaules","Épaules : hausser, abaisser, avancer, serrer"),("coude","Coudes pliés"),("avant-bras","Avant-bras qui tournent"),("dos","Dos cambré puis enroulé"),("torsion","Buste qui tourne et se penche"),("hanche","Buste penché, dos droit"),("squat","Accroupi jusqu'en bas"),("cuisse","Cuisse levée, genou plié"),("genou","Talon à la fesse"),("jambe-arriere","Jambe tendue en arrière puis devant"),("jambe-cote","Jambe levée sur le côté"),("cheville","Pointe des pieds et talons")]
FPS=24; FOND=np.array([231,241,246],np.float32); L,H=540,640; BANDE=76
def police(t):
    for f in glob.glob("/home/user/muscu/ios-natif/App/**/*ondensed*Semi*.ttf",recursive=True)+glob.glob("/home/user/muscu/ios-natif/App/**/*.ttf",recursive=True)+["/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"]:
        if os.path.exists(f): return ImageFont.truetype(f,t)
def titre(t,k,n):
    im=Image.new("RGB",(2*L,BANDE),(246,241,231)); d=ImageDraw.Draw(im); d.text((26,16),t,font=police(38),fill=(34,42,54)); e=f"{k} / {n}"; p=police(28); d.text((2*L-26-d.textlength(e,font=p),24),e,font=p,fill=(150,142,130)); return np.array(im)[...,::-1]
def lire(f):
    a=cv2.imread(f,cv2.IMREAD_UNCHANGED); n,l,st,_=cv2.connectedComponentsWithStats((a[...,3]<128).astype(np.uint8),connectivity=4); m=np.zeros(a.shape[:2],np.uint8)
    for k in range(1,n):
        x,y,w,h,s=st[k]
        if s<.00022*a.shape[0]*a.shape[1] and x>0 and y>0 and x+w<a.shape[1] and y+h<a.shape[0]: m[l==k]=1      # un jour minuscule : un point noir
    if m.any(): m=cv2.dilate(m,np.ones((9,9),np.uint8)); a[...,:3]=cv2.inpaint(a[...,:3].copy(),m,4,cv2.INPAINT_TELEA); a[...,3][m>0]=np.maximum(a[...,3][m>0],255*(cv2.erode((a[...,3]>127).astype(np.uint8)|m,np.ones((1,1),np.uint8))[m>0]))
    a=a.astype(np.float32); x=a[...,:3]*(a[...,3:]/255)+FOND*(1-a[...,3:]/255); return cv2.resize(x.astype(np.uint8),(L,H),interpolation=cv2.INTER_AREA)
if __name__=="__main__":
    noms=sys.argv[2:] or [n for n,_ in ORDRE]; T=dict(ORDRE); W=cv2.VideoWriter("film_revue.tmp.mp4",cv2.VideoWriter_fourcc(*"mp4v"),FPS,(2*L,H+BANDE)); N=len(noms)
    for k,n in enumerate(noms):
        b=titre(T[n],k+1,N); g=[sorted(glob.glob(f"revue/{n}/{v}-*.png")) for v in (0,1)]; I=[np.hstack([lire(p),lire(q)]) for p,q in zip(*g)]; M=len(I); cycle=n=="epaules"
        aller=list(range(M)) if not cycle else list(range(M-1)); tour=(aller+[M-1]*3+aller[::-1]+[0]*3) if not cycle else aller
        for _ in range(2 if not cycle else 3):
            for i in tour:
                x=np.vstack([b,I[i]]); [W.write(x) for _ in range(2)]
    W.release(); s=os.system(f"ffmpeg -y -loglevel error -i film_revue.tmp.mp4 -c:v libx264 -preset slow -crf 21 -pix_fmt yuv420p -movflags +faststart '{sys.argv[1]}'"); os.remove("film_revue.tmp.mp4") if s==0 else None; print(sys.argv[1],os.path.getsize(sys.argv[1])//1024,"Ko")
