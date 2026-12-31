# Un petit geste connu d'avance, pour les tests du cœur : un disque corail bordé d'encre qui va de gauche à droite, sans fond ; vignette : un carré brun.
# usage : essai_geste.py <sortie>
import sys, numpy as np, cv2, compresser
L,H,N=64,48,6; im=[]
for t in range(N):
    g=np.zeros((H*8,L*8,4),np.float32); c=(int((14+7*t)*8),24*8); cv2.circle(g,c,11*8,(23,18,31,255),-1); cv2.circle(g,c,9*8,(236,103,66,255),-1); a=g[...,3:]/255; p=cv2.resize(g[...,:3]*a,(L,H),interpolation=cv2.INTER_AREA); al=cv2.resize(a,(L,H),interpolation=cv2.INTER_AREA)[...,None]; im.append(np.dstack([p/np.maximum(al,1e-3),al*255]).round().clip(0,255).astype(np.uint8))
v=np.zeros((32,32,4),np.uint8); v[4:28,4:28]=(92,58,40,255); compresser.CRF=compresser.CRF_FOND=30; print(compresser.ecrire(sys.argv[1],np.stack(im),v))
r=compresser.relire(sys.argv[1]); w=compresser.relire(sys.argv[1],True); print(r.shape,w.shape)
for i,x in enumerate(r): t=N-1-i; print(t,x[24,14+7*t],x[2,2],x[24,14+7*t-10])
print(w[0][16,16],w[0][1,1])
