"""Corps définitif : chaque muscle est gonflé (membrane tendue sur son contour) d'après les cartes fines. Une seule fois. -> corps3d.blend + cartes PNG"""
import sys,os,time; sys.path.insert(0,os.getcwd())
import bpy,numpy as np,cv2
from scipy.sparse import coo_matrix,diags
from scipy.sparse.linalg import cg
t0=time.time(); dit=lambda *a:print(round(time.time()-t0,1),*a,flush=True)
FO=os.environ.get("FORME","forme/"); bpy.ops.wm.open_mainfile(filepath=FO+"ecorche.blend"); c=bpy.data.objects["Corps"]; me=c.data; n=len(me.vertices); z=np.load("textures.npz",allow_pickle=True); bord=z["bord"]; T=bord.shape[0]; lab=z["lab"]; noms=list(z["noms"]); mis=z["mis"]; co=np.load(FO+"ecorche.npz",allow_pickle=True)["co"]; base=np.load("ecorche.npz",allow_pickle=True)["co"]
import muscles3d as MU
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree
bvh=BVHTree.FromPolygons([V(p) for p in co],[tuple(p.vertices) for p in me.polygons]); mus=MU.carte(BVHTree.FromPolygons([V(p) for p in base],[tuple(p.vertices) for p in me.polygons])); H=np.array([mus[k][0][1] for k in noms]+[0.]); dit("muscles")
nl=len(me.loops); uv=np.empty(nl*2,np.float32); me.uv_layers[0].data.foreach_get("uv",uv); uv=uv.reshape(-1,2); lv=np.empty(nl,np.int32); me.loops.foreach_get("vertex_index",lv)
bt=z["bout"]; ct_=z["couture"]
px=np.clip((uv*T).astype(int),0,T-1); Bv=np.zeros(n); Lv=np.full(n,-1); Bv[lv]=bord[px[:,1],px[:,0]]; Lv[lv]=lab[px[:,1],px[:,0]]; Ev=np.zeros(n); Cv=np.zeros(n); Ev[lv]=bt[px[:,1],px[:,0]]; Cv[lv]=ct_[px[:,1],px[:,0]]; Ev=np.clip(np.minimum(Ev,1-Ev)/.14,0,1); Ev=Ev*Ev*(3-2*Ev)
me.vertices.foreach_set("co",co.astype(np.float32).ravel()); me.update(); no=np.empty(n*3,np.float32); me.vertices.foreach_get("normal",no); no=no.reshape(-1,3).astype(float)
ed=np.empty(len(me.edges)*2,np.int32); me.edges.foreach_get("vertices",ed); ed=ed.reshape(-1,2); A=coo_matrix((np.ones(len(ed)*2),(np.r_[ed[:,0],ed[:,1]],np.r_[ed[:,1],ed[:,0]])),shape=(n,n)).tocsr(); deg=np.asarray(A.sum(1)).ravel()
def lisse(v,k,a=.5):
    for _ in range(k): v=(1-a)*v+a*((A@v)/(deg if v.ndim==1 else deg[:,None]))
    return v
# le mamelon s'efface : la surface lisse qui l'entoure (un paraboloïde) prend sa place
for g_ in (1,-1):
    d_=np.linalg.norm((base*[g_,0,1]-[.0984,0,1.3231]),axis=1); dv_=base[:,1]<-.05; i_=np.nonzero(dv_&(d_<.017))[0]; a_=np.nonzero(dv_&(d_>.015)&(d_<.034))[0]; m_=co[i_].mean(0); f_=lambda P:(lambda x,z:np.stack([x*0+1,x,z,x*x,x*z,z*z],1))(P[:,0]-m_[0],P[:,2]-m_[2]); k_=np.linalg.lstsq(f_(co[a_]),co[a_,1],rcond=None)[0]; w_=np.clip((.017-d_[i_])/.006,0,1); co[i_,1]+=(f_(co[i_])@k_-co[i_,1])*w_*w_*(3-2*w_)
# --- membrane : pour chaque muscle, la hauteur d'une toile tendue sur son contour et gonflée ; racine : section en demi-cercle
me.calc_loop_triangles(); nt=len(me.loop_triangles); tr=np.empty(nt*3,np.int32); me.loop_triangles.foreach_get("vertices",tr); tr=tr.reshape(-1,3); P=co[tr]
I=[];J=[];W=[]; aire=np.zeros(n); S=np.linalg.norm(np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0]),axis=1); [np.add.at(aire,tr[:,k],S/6) for k in range(3)]
for k in range(3):
    a,b,d=k,(k+1)%3,(k+2)%3; u,w=P[:,a]-P[:,d],P[:,b]-P[:,d]; ct=np.clip((u*w).sum(1)/np.maximum(S,1e-12),.02,20)/2; I+=[tr[:,a],tr[:,b]]; J+=[tr[:,b],tr[:,a]]; W+=[ct,ct]
C=coo_matrix((np.concatenate(W),(np.concatenate(I),np.concatenate(J))),shape=(n,n)).tocsr(); cote=co[:,0]>0; dans=(Lv>=0)&(Bv>.0004)
dg=np.asarray(C.sum(1)).ravel(); r_,c_=C.nonzero(); cv=np.asarray(C[r_,c_]).ravel()
def membrane(L_):
    """hauteur de la toile, et sa hauteur rapportée au plus épais"""
    cl=np.where(L_>=0,L_*2+cote,-1); garde=(cl[r_]==cl[c_])&(cl[r_]>=0); D=coo_matrix((cv[garde],(r_[garde],c_[garde])),shape=(n,n)).tocsr(); k=np.nonzero(L_>=0)[0]; M=(diags(dg)-D)[k][:,k]; x,info=cg(M,aire[k],rtol=1e-5,maxiter=4000,M=diags(1/M.diagonal())); h=np.zeros(n); h[k]=np.sqrt(np.clip(2*x,0,None)); g=np.zeros(L_.max()+2); np.maximum.at(g,L_[k],h[k]); return h,np.where(L_>=0,h/np.maximum(g[L_],1e-6),0.)
IM=[MU.masse(k) for k in noms]; IM=np.array([IM.index(k) for k in IM]+[-1]); np.save("vlab.npy",Lv.astype(np.int16)); h,rel=membrane(np.where((Lv>=0)&(dans|(Cv<.03)),IM[Lv],-1)); fam=[MU.famille(k) for k in noms]; nf=sorted(set(fam)); IF=np.array([nf.index(k) for k in fam]+[-1]); hf,relf=membrane(np.where((Lv>=0)&(dans|(Cv<.95)),IF[Lv],-1)); dit("membranes","hauteur max",(h.max()*1000).round(1),"mm")
G=float(os.environ.get("GONFLE","1.45")); ep=H[Lv]*.001*(Lv>=0); pente=1-np.exp(-h/.0085); pentef=1-np.exp(-hf/.0095)
dep=G*ep*(.40*pente*(.30+.70*Ev)+.26*pentef*(.45+.55*Ev)+.42*rel**1.2+.50*relf**1.2)
sill=-.0020*np.exp(-(Bv/.0032)**2)*(np.abs(Bv)<.012)*np.clip(H[Lv]/4,.10,1)*np.clip(Cv*1.15,0,1); dep=lisse(dep+sill,1); new=co+no*dep[:,None]
# la bouche est fermée : le fond de la cavité est ramené juste derrière les lèvres
b_=np.nonzero((np.abs(new[:,0])<.032)&(new[:,2]>1.598)&(new[:,2]<1.642)&(new[:,1]>-.172)&(new[:,1]<-.01))[0]; av_=np.full(len(b_),9.)
for q,i in enumerate(b_):
    r=[bvh.ray_cast(V((co[i,0],-1.,z_)),V((0,1,0)))[0] for z_ in (1.6275,1.6110)]; l_=bvh.ray_cast(V((co[i,0],-1.,co[i,2])),V((0,1,0)))[0]; av_[q]=max([k[1] for k in r]+([l_[1]] if l_ and l_[1]<-.10 else [])) if all(r) else 9.
f_=(new[b_,1]-av_>.0035)&(av_<0); new[b_[f_],1]=av_[f_]+.0035; dit("bouche",int(f_.sum()))
at_=me.attributes.get("relief_mm") or me.attributes.new("relief_mm","FLOAT","POINT"); at_.data.foreach_set("value",(dep*1000).astype(np.float32))
np.save("base.npy",(new-no*dep[:,None]).astype(np.float32)); me.vertices.foreach_set("co",(new-no*dep[:,None]).astype(np.float32).ravel()); me.update(); dit("relief","moyen",(dep[dans].mean()*1000).round(1),"max",(dep.max()*1000).round(1),"mm")
# --- volume et étiquette dessinés dans le dépliage
tl=np.empty(nt*3,np.int32); me.loop_triangles.foreach_get("loops",tl); tl=tl.reshape(-1,3); T2=2048; vol=np.zeros((T2,T2),np.float32); pl=np.clip(np.clip(h/.018,0,1)**.8*.38+rel*.30+relf*.32,0,1)
Q=uv[tl]*T2-.5; lo=np.floor(Q.min(1)).astype(int); w=(np.ceil(Q.max(1)).astype(int)-lo+1).max(1); X=pl[lv[tl]]; ar=(Q[:,1,0]-Q[:,0,0])*(Q[:,2,1]-Q[:,0,1])-(Q[:,1,1]-Q[:,0,1])*(Q[:,2,0]-Q[:,0,0]); ok=np.abs(ar)>1e-9
for a,b in ((0,4),(4,7),(7,12),(12,30),(30,100)):
    s=np.nonzero(ok&(w>a)&(w<=b))[0]
    if not len(s): continue
    g=np.stack(np.meshgrid(np.arange(b),np.arange(b)),-1).reshape(-1,2)
    for q0 in range(0,len(s),200000*16//(b*b)+1):
        j=s[q0:q0+200000*16//(b*b)+1]; q=lo[j][:,None]+g[None]; dd=q-Q[j,0][:,None]; e1,e2=(Q[j,1]-Q[j,0])[:,None],(Q[j,2]-Q[j,0])[:,None]; a_=ar[j][:,None]; v=(dd[...,0]*e2[...,1]-dd[...,1]*e2[...,0])/a_; u=(e1[...,0]*dd[...,1]-e1[...,1]*dd[...,0])/a_
        m=(u>=-.03)&(v>=-.03)&(u+v<=1.03)&(q>=0).all(-1)&(q<T2).all(-1); i,l=np.nonzero(m); y=q[i,l]; vol[y[:,1],y[:,0]]=X[j[i],0]*(1-u[i,l]-v[i,l])+X[j[i],1]*v[i,l]+X[j[i],2]*u[i,l]
from scipy import ndimage as ndi
ms2=cv2.resize(mis.astype(np.uint8),(T2,T2),interpolation=cv2.INTER_AREA)>0; _,(iy,ix)=ndi.distance_transform_edt(~ms2,return_indices=True); vol=cv2.GaussianBlur(vol[iy,ix],(0,0),1.0); vol=cv2.resize(vol,(T,T),interpolation=cv2.INTER_CUBIC); dit("volume")
for x in list(bpy.data.objects):
    if x.name in ("Short","Cheveux"): bpy.data.objects.remove(x,do_unlink=True)
# position de repos, pour dessiner l'iris
y=bpy.data.objects["Yeux"].data; r=np.empty(len(y.vertices)*3,np.float32); y.vertices.foreach_get("co",r); at=y.attributes.get("repos") or y.attributes.new("repos","FLOAT_VECTOR","POINT"); at.data.foreach_set("vector",r)
enc=np.clip(bord/.008*127+128,0,255).astype(np.uint8); st=np.clip(z["stries"]*255,0,255).astype(np.uint8); cv2.imwrite("carte.png",np.dstack([np.clip(vol*255,0,255).astype(np.uint8),st,enc])[::-1]); cv2.imwrite("lab.png",(lab+1).astype(np.uint8)[::-1]); o8=lambda v:np.clip(v.astype(np.float32)*255,0,255).astype(np.uint8); cv2.imwrite("bout.png",np.dstack([np.zeros_like(st),o8(ct_),o8(bt)])[::-1])
def peint(d,s=1.6): return cv2.GaussianBlur(np.isin(lab,[i for i,k in enumerate(noms) if k.startswith(d)]).astype(np.uint8)*255,(0,0),s)
cv2.imwrite("peint.png",np.dstack([peint("tendon",1.2),o8(z["peint_levres"]),o8(z["peint_sourcil"])])[::-1]); open("noms.txt","w").write("\n".join(noms))
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath("corps3d.blend"),compress=True); dit("ok"); os._exit(0)
