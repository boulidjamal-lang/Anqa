# Le bonhomme à l'encre : ses proportions (mesurées une fois sur le dessin de face) et l'image de départ d'un exercice.
import os, sys, json, numpy as np
ICI=os.path.dirname(os.path.abspath(__file__))
ICI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, ICI)
W = os.environ.get("WAN", os.path.expanduser("~/wan"))      # les modèles (telecharger.sh) et, dans prog/, ce qui est calculé
import pose, mouvement as mv
from PIL import Image
FORT, DOUX = (0xEB, 0x7A, 0x5F), (0xF4, 0xBB, 0xA4)
def corps_mesure():
    f=W+"/prog/corps.json"; c=mv.Corps(1.80)
    for g in (ICI+"/corps.json",f):      # mesuré une fois pour toutes, gardé avec le code
        if os.path.exists(g): vars(c).update(json.load(open(g))); return c
    import personnage, pose
    L,H=768,1344; a=np.asarray(personnage.dessiner(L,H,"rien","squat",K=2)); ref=pose.corps20(pose.points(a))
    sol=(ref[10][1]+ref[13][1])/2; ech=(sol-ref[0][1])/(1.80*.93-.085); s=sol+c.cheville*ech
    mv.ajuster(c,mv.Camera(ech,(ref[8][0]+ref[11][0])/2,s),ref); json.dump({k:float(v) for k,v in vars(c).items()},open(f,"w")); print({k:round(float(v),3) for k,v in vars(c).items()}); return c
def couleurs(vue,muscles):
    """Les muscles en couleur ; de face, le triceps prend aussi le dehors du bras (si le biceps ne travaille pas)."""
    c={m:(FORT if f else DOUX) for m,f in muscles.items()}
    if vue=="face" and "triceps" in c and "biceps" not in c: c["triceps-dehors"]=c["triceps"]
    return c
def bras(vue):
    """Où sont ses coudes et ses poignets sur le dessin (parts de la largeur et de la hauteur), et combien de largeurs fait un mètre. Mesuré une fois."""
    f=f"{W}/prog/bras-{vue}.json"
    for g in (f"{ICI}/bras-{vue}.json",f):
        if os.path.exists(g): return json.load(open(g))
    import personnage; im=personnage.corps("homme-"+vue,1.2,{}); H=1200; l=round(im.width*H/im.height); g=Image.new("RGB",(l+200,H+120),(242,234,219)); im=im.resize((l,H),Image.LANCZOS); g.paste(im,(100,60),im)
    c=pose.corps20(pose.points(np.asarray(g))); r=lambda q: [(float(q[0])-100)/l,(float(q[1])-60)/H]
    d=dict(m=float(np.linalg.norm(c[2][:2]-c[5][:2]))/.372/l,bras=[[r(c[k]),r(c[k+1])] for k in (3,6)]); json.dump(d,open(f,"w")); return d
def poings(im,vue):
    """Les mains ouvertes du dessin deviennent des poings fermés : le modèle les garde fermés autour des barres et des poignées."""
    import math; from PIL import ImageDraw; from personnage import ENCRE, PAPIER
    d=bras(vue); L,H=im.size; m=d["m"]*L; im=im.copy(); al=im.getchannel("A"); da=ImageDraw.Draw(al); t=max(round(m*.0085),2); P=[]
    for co,po in d["bras"]:
        co,po=np.array(co)*(L,H),np.array(po)*(L,H); a=(po-co)/np.linalg.norm(po-co); b=np.array([-a[1],a[0]]); b=b*np.sign(b[0])*np.sign(po[0]-L/2); P.append((a,b,po))      # b : vers le pouce, au dehors
        da.polygon([tuple(q) for q in (po-b*m*.13+a*m*.004,po+b*m*.17+a*m*.004,po+b*m*.17+a*m*.28,po-b*m*.13+a*m*.28)],fill=0)
    im.putalpha(al); dr=ImageDraw.Draw(im)
    def forme(pts): pts=[tuple(q) for q in pts]; dr.polygon(pts,fill=PAPIER+(255,)); dr.line(pts+pts[:2],fill=ENCRE+(255,),width=t,joint="curve")
    def rond(cx,a,b,ra,rb,r,n=10): return [cx+a*(sx*(ra-r)+r*math.cos(w))+b*(sy*(rb-r)+r*math.sin(w)) for sx,sy,deb in ((1,1,0),(-1,1,90),(-1,-1,180),(1,-1,270)) for w in (math.radians(deb+90*k/n) for k in range(n+1))]
    for a,b,po in P:
        if vue=="face":      # la paume vers nous : les quatre doigts repliés, le pouce par-dessus
            ce=po+a*m*.068; forme([po-b*m*.030,po+b*m*.030,po+a*m*.040+b*m*.043,po+a*m*.040-b*m*.040])
            for i,q in enumerate((-.031,-.010,.011,.031)): forme(rond(ce+b*m*q+a*m*.004,a,b,m*(.036 if i in (1,2) else .032),m*.0112,m*.011))
            forme(rond(ce+b*m*.014-a*m*.034,b+a*.25,a,m*.032,m*.0115,m*.011))
        else:                # le dos de la main : les jointures au bout
            forme(rond(po+a*m*.052+b*m*.047,a-b*.12,b,m*.030,m*.0115,m*.011))
            for i,q in enumerate((-.031,-.010,.011,.031)): forme(rond(po+a*m*(.084 if i in (1,2) else .080)+b*m*q,a,b,m*.018,m*.0118,m*.011))
            forme([po-b*m*.030,po+b*m*.030,po+a*m*.050+b*m*.044,po+a*m*.082+b*m*.041,po+a*m*.082-b*m*.041,po+a*m*.050-b*m*.043])
            for q in (-.021,0,.021): dr.line([tuple(po+a*m*.086+b*m*q),tuple(po+a*m*.058+b*m*q*.9)],fill=ENCRE+(255,),width=max(round(t*.8),1))
    return im
def tete_de_profil(im):
    """De dos, le dessin ne montre pas la barbe : le modèle lui invente un visage nu dès qu'on le voit de profil. Sa tête de profil (vers la gauche) remplace la nuque."""
    M=1515.27; t=Image.open(os.path.join(os.path.dirname(os.path.abspath(__file__)),"tete-profil.png")); k=bras("dos")["m"]*im.width/M; t=t.resize((round(t.width*k),round(t.height*k)),Image.LANCZOS)
    y=round(im.height*.1165); g=Image.new("RGBA",im.size,(0,0,0,0)); g.alpha_composite(t,(round(im.width/2-t.width*.60),max(y-round(t.height*.78),0))); b=im.copy(); b.paste((0,0,0,0),(0,0,im.width,y)); g.alpha_composite(b); return g
def reference(L,H,vue,muscles,fond,part,profil=False,ouvertes=False,couche=0,miroir=False):
    """part : jusqu'où le corps se voit (1 : en entier, .62 : jusqu'à mi-cuisse) ; profil : de dos, la tête tournée vers la gauche (la barbe se voit) ; couche : dans une image large, le corps se montre couché (90 : la tête à gauche, -90 : à droite), sinon il est minuscule et le modèle en invente un autre ; miroir : pour que sa tête de profil regarde du bon côté."""
    import personnage
    im=personnage.corps("homme-"+vue,1.3,couleurs(vue,muscles)); im=im if ouvertes else poings(im,vue); im=tete_de_profil(im) if profil else im; im=im.crop((0,0,im.width,round(im.height*part))); im=im.transpose(Image.FLIP_LEFT_RIGHT) if miroir else im; im=im.rotate(couche,expand=True) if couche else im
    e=min(H*(.90 if part==1 else .955)/im.height,L*(.92 if couche else .96)/im.width); im=im.resize((round(im.width*e),round(im.height*e)),Image.LANCZOS)
    g=Image.new("RGB",(L,H),fond); g.paste(im,((L-im.width)//2,H-im.height if part<1 else round(H*.955)-im.height),im); return g
