"""Corps définitif : relief des muscles d'après les cartes fines, short, cheveux, yeux. Une seule fois. -> corps3d.blend + cartes PNG"""
import sys,os,time; sys.path.insert(0,os.getcwd())
import bpy,bmesh,numpy as np,cv2
from scipy.sparse import coo_matrix
from scipy.spatial import cKDTree
t0=time.time(); dit=lambda *a:print(round(time.time()-t0,1),*a,flush=True)
bpy.ops.wm.open_mainfile(filepath="ecorche.blend"); c=bpy.data.objects["Corps"]; me=c.data; n=len(me.vertices); z=np.load("textures.npz",allow_pickle=True); T=z["bord"].shape[0]; bord=z["bord"]; lab=z["lab"]; noms=list(z["noms"]); co=np.load("ecorche.npz",allow_pickle=True)["co"]
import muscles3d as MU
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree
bvh=BVHTree.FromPolygons([V(p) for p in co],[tuple(p.vertices) for p in me.polygons]); mus=MU.carte(bvh); H=np.array([mus[k][0][1] for k in noms]+[0.])
nl=len(me.loops); uv=np.empty(nl*2,np.float32); me.uv_layers[0].data.foreach_get("uv",uv); uv=uv.reshape(-1,2); lv=np.empty(nl,np.int32); me.loops.foreach_get("vertex_index",lv)
px=np.clip((uv*T).astype(int),0,T-1); Bv=np.zeros(n); Lv=np.zeros(n,int); Bv[lv]=bord[px[:,1],px[:,0]]; Lv[lv]=lab[px[:,1],px[:,0]]
me.vertices.foreach_set("co",co.astype(np.float32).ravel()); me.update(); no=np.empty(n*3,np.float32); me.vertices.foreach_get("normal",no); no=no.reshape(-1,3).astype(float)
ed=np.empty(len(me.edges)*2,np.int32); me.edges.foreach_get("vertices",ed); ed=ed.reshape(-1,2); A=coo_matrix((np.ones(len(ed)*2),(np.r_[ed[:,0],ed[:,1]],np.r_[ed[:,1],ed[:,0]])),shape=(n,n)).tocsr(); deg=np.asarray(A.sum(1)).ravel()
def lisse(v,k,a=.5):
    for _ in range(k): v=(1-a)*v+a*((A@v)/(deg if v.ndim==1 else deg[:,None]))
    return v
w=.022; x=np.clip(Bv/w,0,1); bosse=np.sqrt(np.clip(1-(1-x)**2,0,1))*H[Lv]*.001*.95; sill=-.0030*np.exp(-(Bv/.0034)**2)*(np.abs(Bv)<.012); dep=bosse+sill
libre=(co[:,2]>1.585)|(np.abs(co[:,0])>.50)|(co[:,2]<.075); f=lisse(1.-libre.astype(float),10); dep=lisse(dep*f,2); new=co+no*dep[:,None]
me.vertices.foreach_set("co",new.astype(np.float32).ravel()); me.update(); dit("relief")
# --- short : la peau du bassin et du haut des cuisses, décollée et lissée
zc=co[:,2]; xb=np.abs(co[:,0]); taille=1.052-.018*np.cos(np.arctan2(co[:,0],-co[:,1])); dans=(zc<taille)&(zc>.795-.02*np.clip(co[:,1]*8,-1,1))&(xb<.30)
bm=bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table(); idx=bm.verts.layers.int.new("orig")
for v in bm.verts: v[idx]=v.index
bmesh.ops.delete(bm,geom=[f for f in bm.faces if not all(dans[v.index] for v in f.verts)],context="FACES"); bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context="VERTS")
ms=bpy.data.meshes.new("Short"); bm.to_mesh(ms); bm.free(); o=c.copy(); GV=[g.name for g in c.vertex_groups]; o.data=ms; o.name="Short"; bpy.context.scene.collection.objects.link(o)
if not len(o.vertex_groups): [o.vertex_groups.new(name=k) for k in GV]
m=len(ms.vertices); orig=np.empty(m,np.int32); ms.attributes["orig"].data.foreach_get("value",orig); p=new[orig].copy(); nn=no[orig]
e2=np.empty(len(ms.edges)*2,np.int32); ms.edges.foreach_get("vertices",e2); e2=e2.reshape(-1,2); A2=coo_matrix((np.ones(len(e2)*2),(np.r_[e2[:,0],e2[:,1]],np.r_[e2[:,1],e2[:,0]])),shape=(m,m)).tocsr(); d2=np.asarray(A2.sum(1)).ravel()
q=p+nn*.006
for k in range(60):
    q=.5*q+.5*(A2@q)/d2[:,None]; h=((q-p)*nn).sum(1); q+=nn*np.clip(.0045-h,0,None)[:,None]
# ourlet : le bas s'évase un peu
bas=(co[orig][:,2]<.86); q+=nn*(np.clip(.86-co[orig][:,2],0,.07)/.07*.006)[:,None]*bas[:,None]
ms.vertices.foreach_set("co",q.astype(np.float32).ravel()); ms.update(); s=o.modifiers.new("ep","SOLIDIFY"); s.thickness=.0035; s.offset=1; s.use_rim=True
for f_ in ms.polygons: f_.use_smooth=True
# la peau cachée par le short disparaît (elle ne peut plus passer au travers)
zi=co[:,2]; cach=(zi<taille-.014)&(zi>.822)&(xb<.28); g=c.vertex_groups.new(name="visible"); g.add(np.nonzero(~cach)[0].tolist(),1.,"REPLACE"); mk=c.modifiers.new("cache","MASK"); mk.vertex_group="visible"; c.modifiers.move(len(c.modifiers)-1,0); dit("short",m)
# --- cheveux : le cuir chevelu, épaissi
hy=co[:,1]; hz=co[:,2]; ligne=1.752+np.clip((-.085-hy)*.6,-.02,.02); arr=np.clip((hy+.055)/.05,0,1); ligne=ligne*(1-arr)+1.668*arr; ligne=np.where((hy>-.085)&(hy<-.02)&(xb>.055),np.maximum(ligne,1.700),ligne); hair=(hz>ligne)&(xb<.12)&(hz>1.63)
bm=bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table(); idx=bm.verts.layers.int.new("orig")
for v in bm.verts: v[idx]=v.index
bmesh.ops.delete(bm,geom=[f for f in bm.faces if not all(hair[v.index] for v in f.verts)],context="FACES"); bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context="VERTS"); mh=bpy.data.meshes.new("Cheveux"); bm.to_mesh(mh); bm.free()
oh=c.copy(); GV=[g.name for g in c.vertex_groups]; oh.data=mh; oh.name="Cheveux"; bpy.context.scene.collection.objects.link(oh)
if not len(oh.vertex_groups): [oh.vertex_groups.new(name=k) for k in GV]
for md in list(oh.modifiers):
    if md.type=="MASK": oh.modifiers.remove(md)
m=len(mh.vertices); orig=np.empty(m,np.int32); mh.attributes["orig"].data.foreach_get("value",orig); p=new[orig]; nn=no[orig]; bd=np.zeros(m,bool)
import collections
cnt=collections.Counter(k for f_ in mh.polygons for k in f_.edge_keys); [bd.__setitem__(list(k),True) for k,v in cnt.items() if v==1]
d=cKDTree(p[bd]).query(p)[0]; ang=np.arctan2(p[:,0],-(p[:,1]+.02)); ep=.0125*np.clip(d/.022,0,1)**.6; ep*=1+.10*np.sin(ang*17+p[:,2]*90)+.08*np.sin(ang*31-p[:,2]*140); mh.vertices.foreach_set("co",(p+nn*(ep+.0006)[:,None]).astype(np.float32).ravel()); mh.update()
for f_ in mh.polygons: f_.use_smooth=True
dit("cheveux",m)
# --- cartes en PNG : bord (R), stries (G) ; et l'étiquette à part
enc=np.clip(bord/.008*127+128,0,255).astype(np.uint8); st=np.clip(z["stries"]*255,0,255).astype(np.uint8); cv2.imwrite("carte.png",np.dstack([np.zeros_like(st),st,enc])[::-1]); cv2.imwrite("lab.png",(lab+1).astype(np.uint8)[::-1]); open("noms.txt","w").write("\n".join(noms))
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath("corps3d.blend"),compress=True); dit("ok"); os._exit(0)
