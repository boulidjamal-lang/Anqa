"""relit les mesures de chaque exercice sur ses 32 poses : mains et pieds sur leur prise, angles possibles, aucun saut"""
import re,sys,os; import exos3d_noms as E
def lire(n):
    L=[l for l in open(f"films/{n}.log",errors="ignore").read().split("\n") if l.startswith(n+" q ")]; R=[]
    for l in L:
        d={"q":float(re.search(r"q ([\d.]+)",l)[1])}
        for c in "LR":
            m=re.search(rf"genou{c} (-?\d+) \(([+-][\d.]+)\)",l); 
            if m: d["genou"+c],d["ecart jambe"+c]=int(m[1]),float(m[2])
            m=re.search(rf"coude{c} (-?\d+) \(([+-][\d.]+)\) torsion (-?\d+) poignet (-?\d+)",l)
            if m: d["coude"+c],d["ecart bras"+c],d["torsion"+c],d["poignet"+c]=int(m[1]),float(m[2]),int(m[3]),int(m[4])
        R.append(d)
    return R
for n in E.noms(sys.argv[1:]):
    if not os.path.exists(f"films/{n}.log"): continue
    R=lire(n); dit=[]
    if len(R)!=32: dit.append(f"{len(R)} poses sur 32")
    for k in (R[0] if R else {}):
        v=[d[k] for d in R if k in d]; saut=max([abs(b-a) for a,b in zip(v,v[1:])] or [0])
        if k.startswith("ecart") and max(map(abs,v))>.002: dit.append(f"{k} {max(map(abs,v))*100:.1f} cm")
        if k.startswith("poignet") and max(v)>45: dit.append(f"{k} plié de {max(v)}")
        if k.startswith("torsion") and max(map(abs,v))>125: dit.append(f"{k} {max(v,key=abs)}")
        if k!="q" and not k.startswith("ecart") and saut>9: dit.append(f"{k} saute de {saut}")
    a=lambda k:(f"{min(d[k] for d in R)}→{max(d[k] for d in R)}" if R and k in R[0] else "–"); print(f"{n:18s} coude {a('coudeR'):9s} genou {a('genouR'):8s} poignet {a('poignetR'):7s} avant-bras {a('torsionR'):9s} | "+("; ".join(dit) or "rien à signaler"))
