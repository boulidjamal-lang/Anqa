# Vidéos à montrer : le résultat seul en boucle, et « geste calculé | résultat ». usage : montage.py <nom> <titre> <images/s> [boucles]
import os, sys
ICI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, ICI)
W = os.environ.get("WAN", os.path.expanduser("~/wan"))      # les modèles (telecharger.sh) et, dans sorties/, ce qui est calculé
import sys, imageio, numpy as np
from PIL import Image
import mouvement as mv, cv2
W += "/sorties/"
nom,titre,ips=sys.argv[1],sys.argv[2],int(sys.argv[3]); B=int(sys.argv[4]) if len(sys.argv)>4 else 3
v=[np.asarray(i) for i in imageio.get_reader(W+nom+".mp4")]; H,L=v[0].shape[:2]; V=np.load(W+nom+"-voulu.npy")
g=lambda a: np.asarray(Image.fromarray(a).resize((L*2,H*2),Image.LANCZOS))
def os_(c):
    im=np.full((H*2,L*2,3),(24,20,30),np.uint8); c=c.copy(); c[:,:2]*=2
    for (a,b),col in zip(mv.SEQ,mv.COUL): cv2.line(im,tuple(int(x) for x in c[a-1][:2]),tuple(int(x) for x in c[b-1][:2]),(235,225,205),6,cv2.LINE_AA)
    for p in c[:14]: cv2.circle(im,(int(p[0]),int(p[1])),9,(235,122,95),-1,cv2.LINE_AA)
    return im
R=[g(a) for a in v]; O=[os_(V[i]) for i in range(len(v))]
o=dict(fps=ips,codec="libx264",quality=None,macro_block_size=1,pixelformat="yuv420p",output_params=["-crf","21","-preset","slow","-movflags","+faststart"])
imageio.mimwrite(W+titre+".mp4",R*B,**o); imageio.mimwrite(W+titre+"-geste-et-resultat.mp4",[np.concatenate([a,b],1) for a,b in zip(O,R)]*B,**o)
print(len(v),"images",L,H)
