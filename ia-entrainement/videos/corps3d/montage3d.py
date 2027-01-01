"""les exercices finis l'un après l'autre, avec leur nom : montage3d.py sortie.mp4 répétitions nom…"""
import sys,cv2,json,numpy as np,subprocess,re
from PIL import Image,ImageDraw,ImageFont
import exos3d_noms as E
out,rep,L=sys.argv[1],int(sys.argv[2]),sys.argv[3:]; W,H,T=1080,1240,110; F=np.array([231,241,246],np.float32); po=lambda t:ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",t); S="/home/user/muscu/ios-natif/Coeur/Sources/AskesisCoeur/"; B=open(S+"BibliothequeBase.swift").read()+open(S+"BibliothequeMachines.swift").read()
noms={"tirage-une-main":"Tirage horizontal à une main","tirage-circulaire":"Tirage circulaire à la machine"}
e=lambda x:x*x*(3-2*x); temps=[e((k+1)/36) for k in range(36)]+[1.]*11+[1-e((k+1)/57) for k in range(57)]+[0.]*10
p=subprocess.Popen(["ffmpeg","-y","-loglevel","error","-f","rawvideo","-pix_fmt","bgr24","-s",f"{W}x{H}","-r","30","-i","-","-c:v","libx264","-preset","veryfast","-crf","19","-pix_fmt","yuv420p","-movflags","+faststart",out],stdin=subprocess.PIPE)
for k,n in enumerate(L):
    nom=noms.get(n) or re.search(rf"^{re.escape(E.ident(n))}\t([^\t]+)",B,re.M)[1]; X=[]
    im=Image.new("RGB",(W,T),(246,241,231)); d=ImageDraw.Draw(im); t=40
    while d.textlength(nom,font=po(t))>W-150: t-=1
    d.text((40,34),nom,font=po(t),fill=(43,38,32)); d.text((W-40,44),f"{k+1}/{len(L)}",font=po(26),fill=(150,138,122),anchor="ra"); tit=np.array(im)[:,:,::-1]
    A=[cv2.imread(f"films/{n}/a{i:02d}.png",cv2.IMREAD_UNCHANGED).astype(np.float32) for i in range(32)]; m=np.max([a[...,3] for a in A],0); ys,xs=np.where(m>8); y0,y1,x0,x1=ys.min(),ys.max()+1,xs.min(),xs.max()+1; s=min((W-80)/(x1-x0),(H-T-60)/(y1-y0)); w,h=int((x1-x0)*s),int((y1-y0)*s)
    for a in A:
        a=a[y0:y1,x0:x1]; al=a[...,3:]/255; c=(a[...,:3]*al+F*(1-al)); z=np.empty((H,W,3),np.float32); z[:]=F; X0,Y0=(W-w)//2,T+(H-T-h)//2; z[Y0:Y0+h,X0:X0+w]=cv2.resize(c,(w,h),interpolation=cv2.INTER_CUBIC); z=z.clip(0,255).astype(np.uint8); z[:T]=tit; X.append(z.tobytes())
    tour=json.load(open(f"films/{n}/corps.json")).get("tour")
    if tour: [p.stdin.write(X[int(k/1.5)%32]) for k in range(48*rep*2)]
    else:
        for _ in range(rep): [p.stdin.write(X[int(round(q*31))]) for q in temps]
    print(nom,(w,h),flush=True)
p.stdin.close(); p.wait()
