# Le bonhomme à l'encre : ses proportions (mesurées une fois sur le dessin de face) et l'image de départ d'un exercice.
import os, sys, json, numpy as np
ICI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, ICI)
W = os.environ.get("WAN", os.path.expanduser("~/wan"))      # les modèles (telecharger.sh) et, dans prog/, ce qui est calculé
import pose, mouvement as mv
from PIL import Image
FORT, DOUX = (0xEB, 0x7A, 0x5F), (0xF4, 0xBB, 0xA4)
def corps_mesure():
    f=W+"/prog/corps.json"; c=mv.Corps(1.80)
    if os.path.exists(f): vars(c).update(json.load(open(f))); return c
    import personnage, pose
    L,H=768,1344; a=np.asarray(personnage.dessiner(L,H,"rien","squat",K=2)); ref=pose.corps20(pose.points(a))
    sol=(ref[10][1]+ref[13][1])/2; ech=(sol-ref[0][1])/(1.80*.93-.085); s=sol+c.cheville*ech
    mv.ajuster(c,mv.Camera(ech,(ref[8][0]+ref[11][0])/2,s),ref); json.dump({k:float(v) for k,v in vars(c).items()},open(f,"w")); print({k:round(float(v),3) for k,v in vars(c).items()}); return c
def couleurs(vue,muscles):
    """Les muscles en couleur ; de face, le triceps prend aussi le dehors du bras (si le biceps ne travaille pas)."""
    c={m:(FORT if f else DOUX) for m,f in muscles.items()}
    if vue=="face" and "triceps" in c and "biceps" not in c: c["triceps-dehors"]=c["triceps"]
    return c
def reference(L,H,vue,muscles,fond,part):
    """part : jusqu'où le corps se voit (1 : en entier, .62 : jusqu'à mi-cuisse)."""
    import personnage
    im=personnage.corps("homme-"+vue,3.2,couleurs(vue,muscles)); im=im.crop((0,0,im.width,round(im.height*part)))
    e=min(H*(.90 if part==1 else .955)/im.height,L*.96/im.width); im=im.resize((round(im.width*e),round(im.height*e)),Image.LANCZOS)
    g=Image.new("RGB",(L,H),fond); g.paste(im,((L-im.width)//2,H-im.height if part<1 else round(H*.955)-im.height),im); return g
