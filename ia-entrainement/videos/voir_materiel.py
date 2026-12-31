# Aperçu : le matériel de chaque exercice autour d'un bonhomme en fils (départ et fin), sans attendre les vidéos.
import sys, numpy as np
import os
ICI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, ICI)
W = os.environ.get("WAN", os.path.expanduser("~/wan"))      # les modèles (telecharger.sh) et, dans prog/, ce qui est calculé
from PIL import Image, ImageDraw
import mouvement as mv, exos, materiel as mt
from corps_encre import corps_mesure
c=corps_mesure(); B=430; noms=sys.argv[1:] or list(mt.MATERIEL); O=[]
def scene(nom,q,E,larg=B,teintes=mt.TEINTES,fond=(242,234,219)):
    e=exos.EXOS[nom]; v=exos.Vue(e,c); x0,x1,y0,y1=mt.SCENES[nom]; m=larg/(x1-x0); L,H=larg,round((y1-y0)*m); k=m/v.e
    # la vue du bonhomme donne ses pixels ; la scène garde la même échelle en mètres
    pt=lambda P: (lambda a: np.array([(a[0]-v.ox)/v.e*m-x0*m, y1*m-((v.oy-a[1])/v.e)*m]))(v.voir(P)[0]); prof=lambda P: float(v.profondeur(P)[0])
    p=e["geste"](c,q); E.setdefault("pres",0 if prof(V_(-.3))>prof(V_(.3)) else 1)
    T=[mt.Toile(L,H,pt,prof,m,teintes) for _ in range(3)]; mt.MATERIEL[nom](*T,p,q,E)
    im=Image.new("RGBA",(L,H),fond+(255,)); im.alpha_composite(Image.fromarray(T[0].image()))
    fil=Image.new("RGBA",(L*2,H*2)); dr=ImageDraw.Draw(fil); J=[pt(P)*2 for P in p.J]
    for a,b in ((2,3),(3,4),(5,6),(6,7),(8,9),(9,10),(11,12),(12,13),(2,5),(8,11),(2,8),(5,11),(1,0),(10,19),(13,18)): dr.line([tuple(J[a]),tuple(J[b])],fill=(235,122,95,255),width=int(.05*m*2))
    r=.10*m*2; h=J[0]*.3+(J[16]+J[17])/2*.7; dr.ellipse((h[0]-r,h[1]-r*1.2,h[0]+r,h[1]+r*1.2),fill=(107,74,58,255)); im.alpha_composite(fil.resize((L,H),Image.LANCZOS))
    im.alpha_composite(Image.fromarray(T[2].image())); im.alpha_composite(Image.fromarray(T[1].image())); return im.convert("RGB")
V_=lambda x: np.array([x,1.,0.])
if __name__=="__main__":
    for n in noms:
        E={}; a=[scene(n,q,E) for q in (0,1)]; H=a[0].height; o=Image.new("RGB",(2*B+6,H),(90,90,90)); o.paste(a[0],(0,0)); o.paste(a[1],(B+6,0)); ImageDraw.Draw(o).text((6,4),n,fill=(190,60,30)); O.append(o)
    col=3; h=[0]*col; pos=[]
    for o in O: k=int(np.argmin(h)); pos.append((k,h[k])); h[k]+=o.height+8
    g=Image.new("RGB",(col*(2*B+16),max(h)),(60,60,60)); [g.paste(o,(k*(2*B+16),y)) for o,(k,y) in zip(O,pos)]; g.save(W+"/prog/materiel.png"); print(g.size)
