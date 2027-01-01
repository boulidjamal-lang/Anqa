"""planche_revue.py sortie poses nom… : les poses demandées (ex. 0,1,2), sous les deux angles ; deux mouvements par ligne"""
import sys,cv2,numpy as np
P=[int(i) for i in sys.argv[2].split(",")]; R=[]; F=np.array([231,241,246],np.float32); h=None
for n in sys.argv[3:]:
    I=[]
    for v in (0,1):
        for i in P:
            a=cv2.imread(f"revue/{n}/{v}-{i:02d}.png",cv2.IMREAD_UNCHANGED); a=(np.zeros((320,270,4),np.uint8) if a is None else a).astype(np.float32); I.append((a[...,:3]*(a[...,3:]/255)+F*(1-a[...,3:]/255)).astype(np.uint8))
    x=np.hstack(I); cv2.putText(x,n,(6,18),0,.55,(40,40,200),1,cv2.LINE_AA); R.append(cv2.copyMakeBorder(x,0,2,0,4,cv2.BORDER_CONSTANT,value=(120,120,120)))
if len(R)%2: R.append(np.zeros_like(R[0]))
cv2.imwrite(sys.argv[1],np.vstack([np.hstack(R[k:k+2]) for k in range(0,len(R),2)]),[1,90])
