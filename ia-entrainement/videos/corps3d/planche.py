import sys,cv2,glob,numpy as np
R=[]; out=sys.argv[1]
for n in sys.argv[2:]:
    J=[]
    for f in sorted(glob.glob(f"v/pl-{n}-[0-9].png")):
        a=cv2.imread(f,-1)
        if a.shape[2]==4: al=a[:,:,3:]/255.; a=(a[:,:,:3]*al+np.array([228,240,246])*(1-al)).astype(np.uint8)
        k=300/a.shape[0]; J.append(cv2.resize(a,(int(a.shape[1]*k),300),interpolation=cv2.INTER_AREA))
    if J: r=np.hstack(J); cv2.putText(r,n,(4,12),0,.42,(0,0,170),1,cv2.LINE_AA); R.append(r)
c=2; w=max(r.shape[1] for r in R); R=[cv2.copyMakeBorder(r,0,4,0,w-r.shape[1]+4,cv2.BORDER_CONSTANT,value=(200,200,200)) for r in R]
while len(R)%c: R.append(np.full_like(R[0],200))
cv2.imwrite(out,np.vstack([np.hstack(R[i:i+c]) for i in range(0,len(R),c)]),[1,86])
