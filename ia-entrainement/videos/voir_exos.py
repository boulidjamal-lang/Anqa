# Aperçu des squelettes de tous les exercices (départ, milieu, fin) et vérification : longueurs des os, sol, mains.
import sys, json, os, numpy as np
ICI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, ICI)
W = os.environ.get("WAN", os.path.expanduser("~/wan"))      # les modèles (telecharger.sh) et, dans prog/, ce qui est calculé
from PIL import Image, ImageDraw
import mouvement as mv, exos
from corps_encre import corps_mesure
c=corps_mesure(); noms=sys.argv[1:] or list(exos.EXOS); B=300; lignes=[]
for n in noms:
    e=exos.EXOS[n]; v=exos.Vue(e,c); im=[]
    for q in (0,.5,1):
        p=e["geste"](c,q); J=p.J
        for i in (0,1):
            for a,b,l,t in ((2+3*i,3+3*i,c.bras,"bras"),(3+3*i,4+3*i,c.avantbras,"avant-bras"),(8+3*i,9+3*i,c.femur,"cuisse"),(9+3*i,10+3*i,c.tibia,"tibia")):
                d=np.linalg.norm(J[a]-J[b]); 
                if abs(d-l)>.012: print(n,q,"DG"[i],t,"long",round(d,3),"attendu",round(l,3))
        s=mv.dessiner(v.L,v.H,v.corps(p),v.mains(p)); hors=[k for k,x in enumerate(v.corps(p)) if x[2] and not(0<=x[0]<v.L and 0<=x[1]<v.H)]
        if hors: print(n,q,"points hors du cadre",hors)
        i_=Image.fromarray(np.maximum(s,18)); i_.thumbnail((B,B)); im.append(i_)
    o=Image.new("RGB",(3*B+12,B+4),(60,60,60)); [o.paste(x,(k*(B+4),0)) for k,x in enumerate(im)]; ImageDraw.Draw(o).text((6,4),f"{n} {v.L}x{v.H} {v.e:.0f}px/m",fill=(255,255,0)); lignes.append(o)
col=2 if len(lignes)>3 else 1; r=-(-len(lignes)//col); O=Image.new("RGB",(col*(3*B+20),r*(B+8)))
for k,o in enumerate(lignes): O.paste(o,((k//r)*(3*B+20),(k%r)*(B+8)))
O.save(W+"/prog/squelettes.png"); print(O.size)
