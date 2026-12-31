# Les fautes de pose de toute la bibliothèque : genoux qui plient du mauvais côté, membres sous le sol. usage : verifier_membres.py
import sys; import os; sys.path.insert(0, os.environ.get("WAN") or os.path.dirname(os.path.abspath(__file__)))
import regles, exos, numpy as np
from corps_encre import corps_mesure
T=regles.ligne(None); regles.charger(); c=corps_mesure(); n=0
A=np.array([0,0,1.]); H=np.array([0,1.,0])
for k,e in exos.EXOS.items():
    P=[e['geste'](c,q) for q in np.linspace(0,1,13)]; F=set()
    for q,p in enumerate(P):
        for i in (8,11):
            h,g,a=p.J[i],p.J[i+1],p.J[i+2]; u=(a-h)/max(np.linalg.norm(a-h),1e-6); v=(g-h)-((g-h)@u)*u; r=np.linalg.norm(v)
            if g[1]<-.005 or a[1]<.0: F.add(('sous le sol',round(float(min(g[1],a[1])),2)))
            # assis, un pied devant : le genou doit être au-dessus de la ligne hanche-cheville
            if .30<h[1]<.70 and a[1]<.25 and a[2]-h[2]>.22 and r>.05 and v[1]<0: F.add(('genou assis trop bas',q))
            # debout ou accroupi, le tronc au-dessus des hanches : le genou va devant
            if p.J[1][1]>h[1]+.2 and a[1]<h[1]-.3 and r>.06 and v@A<-.04 and v[1]<.02: F.add(('genou en arrière',q))
        for i in (3,6):
            if p.J[i][1]<-.01 or p.J[i+1][1]<-.005: F.add(('bras sous le sol',round(float(min(p.J[i][1],p.J[i+1][1])),2)))
        if p.J[0][1]<.02: F.add(('tête sous le sol',round(float(p.J[0][1]),2)))
    if F:
        n+=1; G={}
        for a,b in F: G.setdefault(a,[]).append(float(b))
        print(k[:46],'|',T.get(e['id'],['','','?'])[2][:40],'|',{a:(min(b),max(b),len(b)) for a,b in G.items()})
print(n)
