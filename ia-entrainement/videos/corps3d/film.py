import cv2,numpy as np,subprocess,sys,glob
pre,out,rep=sys.argv[1],sys.argv[2],int(sys.argv[3]); fs=sorted(glob.glob(pre+"[0-9][0-9].png")); N=len(fs); fond=np.array([231,241,246],np.float32); F=[]
for f in fs: x=cv2.imread(f,cv2.IMREAD_UNCHANGED).astype(np.float32); a=x[...,3:]/255; F.append((x[...,:3]*a+fond*(1-a)).clip(0,255).astype(np.uint8))
fps=30; e=lambda x:x*x*(3-2*x); T=[e((k+1)/36) for k in range(36)]+[1.]*11+[1-e((k+1)/57) for k in range(57)]+[0.]*10; h,w=F[0].shape[:2]
p=subprocess.Popen(["ffmpeg","-y","-loglevel","error","-f","rawvideo","-pix_fmt","bgr24","-s",f"{w}x{h}","-r",str(fps),"-i","-","-c:v","libx264","-crf","17","-pix_fmt","yuv420p","-movflags","+faststart",out],stdin=subprocess.PIPE)
for _ in range(rep):
    for t in T: p.stdin.write(F[int(round(t*(N-1)))].tobytes())
p.stdin.close(); p.wait(); print(out,N,(w,h))
