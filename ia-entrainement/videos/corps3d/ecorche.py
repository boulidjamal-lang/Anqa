"""Fabrique le corps écorché : peau fine (3 mm), carte des muscles, relief. Une seule fois."""
import sys,os,math,time
sys.path.insert(0,os.getcwd()); import bpy,bmesh,numpy as np
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree
from scipy.spatial import cKDTree
import muscles3d as MU
t0=time.time(); dit=lambda *a:print(round(time.time()-t0,1),*a,flush=True)
bpy.ops.wm.open_mainfile(filepath="corps.blend"); b=bpy.data.objects["Human"]; arm=bpy.data.objects["Human.rig"]
bpy.context.view_layer.objects.active=b; b.select_set(True)
bpy.ops.object.shape_key_remove(all=True,apply_mix=True)
for m in list(b.modifiers):
    if m.type=="MASK": b.modifiers.remove(m)
gi={g.name:g.index for g in b.vertex_groups}
def garde(noms):
    k=set(gi[n] for n in noms); return [any(g.group in k and g.weight>.5 for g in v.groups) for v in b.data.vertices]
corps=garde(["body"]); yeux=garde([n for n in ("helper-l-eye","helper-r-eye") if n in gi])
def copie(nom,ok):
    o=b.copy(); o.data=b.data.copy(); o.name=nom; bpy.context.scene.collection.objects.link(o); bm=bmesh.new(); bm.from_mesh(o.data); bm.verts.ensure_lookup_table(); bmesh.ops.delete(bm,geom=[v for v in bm.verts if not ok[v.index]],context="VERTS"); bm.to_mesh(o.data); bm.free(); return o
c=copie("Corps",corps); y=copie("Yeux",yeux); dit("corps",len(c.data.vertices),"yeux",len(y.data.vertices))
def subdivise(o,n):
    bpy.ops.object.select_all(action="DESELECT"); bpy.context.view_layer.objects.active=o; o.select_set(True)
    for m in list(o.modifiers): o.modifiers.remove(m)
    s=o.modifiers.new("s","SUBSURF"); s.levels=s.render_levels=n; s.subdivision_type="CATMULL_CLARK"; bpy.ops.object.modifier_apply(modifier="s")
    m=o.modifiers.new("Armature","ARMATURE"); m.object=arm; m.use_deform_preserve_volume=True
NIV=int(os.environ.get("NIV","2")); subdivise(c,NIV); subdivise(y,1); me=c.data; n=len(me.vertices); dit("fin",n)
co=np.empty(n*3,np.float32); me.vertices.foreach_get("co",co); co=co.reshape(-1,3).astype(float); no=np.empty(n*3,np.float32); me.vertices.foreach_get("normal",no); no=no.reshape(-1,3).astype(float)
bvh=BVHTree.FromPolygons([V(p) for p in co],[tuple(p.vertices) for p in me.polygons]); dit("arbre")
mus=MU.carte(bvh); noms=list(mus); dit(len(noms),"muscles")
P=[];L=[];U=[];W=[];E=[]
for i,nom in enumerate(noms):
    dec=0
    for f,h,ep in mus[nom]:
        g=MU.nappe(f,17,61,bvh); nv,nu=g.shape[:2]; larg=np.linalg.norm(np.diff(g,axis=1),axis=2).sum(1)
        P.append(g.reshape(-1,3)); L.append(np.full(nv*nu,i)); u=np.linspace(-1,1,nu)[None]*larg[:,None]/2; U.append((u+dec).ravel()); W.append(np.repeat(np.linspace(0,1,nv),nu)); E.append(np.full(nv*nu,ep)); dec+=.5
P=np.concatenate(P);L=np.concatenate(L);U=np.concatenate(U);W=np.concatenate(W);E=np.concatenate(E); H=np.array([mus[k][0][1] for k in noms])
g=np.abs(co)*[1,0,0]+co*[0,1,1]   # tout ramené à gauche
# étiquette : nappe la plus proche (avec priorité), limite de portée
best=np.full(n,9.); lab=np.full(n,-1); fib=np.zeros(n); lon=np.zeros(n)
for i in range(len(noms)):
    k=L==i; d,j=cKDTree(P[k]).query(g,distance_upper_bound=.05); ok=np.isfinite(d); j=np.where(ok,j,0); s=d-E[k][0]; m=ok&(s<best); best[m]=s[m]; lab[m]=i; fib[m]=U[k][j[m]]; lon[m]=W[k][j[m]]
PORT=.0125; lab[best>PORT]=-1; dit("etiquettes",(lab>=0).mean().round(2))
# lissage des étiquettes par vote des voisins
ed=np.empty(len(me.edges)*2,np.int32); me.edges.foreach_get("vertices",ed); ed=ed.reshape(-1,2)
from scipy.sparse import coo_matrix
A=coo_matrix((np.ones(len(ed)*2),(np.r_[ed[:,0],ed[:,1]],np.r_[ed[:,1],ed[:,0]])),shape=(n,n)).tocsr(); deg=np.asarray(A.sum(1)).ravel()
Z=np.zeros((n,len(noms)+1),np.float32); Z[np.arange(n),lab]=1
for _ in range(6): Z=.4*Z+.6*(A@Z)/deg[:,None]
lab=Z.argmax(1); lab[lab==len(noms)]=-1; S1=np.sort(Z,axis=1); dit("lisse")
# distance signée au bord
cote=np.sign(co[:,0]); cote[cote==0]=1; cle=np.where(lab>=0,lab*2+(cote>0),-1)
a_,b_=ed[:,0],ed[:,1]; dif=cle[a_]!=cle[b_]; mil=(co[a_[dif]]+co[b_[dif]])/2; bord=cKDTree(mil).query(co)[0]; dit("bord",round(bord.max(),3))
bord=np.where(lab>=0,bord,-bord)
def lisse(v,k=2):
    for _ in range(k): v=.5*v+.5*(A@v)/deg
    return v
fibl=fib.copy()
# relief : ventre bombé, sillon au bord
hm=np.where(lab>=0,H[lab],0.); w=.020; x=np.clip(bord/w,0,1); bosse=np.sqrt(np.clip(1-(1-x)**2,0,1))*hm*.001*.75
sill=-.0022*np.exp(-(np.abs(bord)/.0032)**2); dep=lisse(bosse+sill,2); tete=co[:,2]>1.60; mains=(np.abs(co[:,0])>.52); pieds=co[:,2]<.07; dep[tete|mains|pieds]*=0; dep=lisse(dep,2)
new=co+no*dep[:,None]; me.vertices.foreach_set("co",new.astype(np.float32).ravel()); me.update()
for nom_,v in (("bord",bord),("fibre",fibl),("long",lon),("lab",lab.astype(float)),("cote",cote)):
    at=me.attributes.new(nom_,"FLOAT","POINT"); at.data.foreach_set("value",v.astype(np.float32))
for p in me.polygons: p.use_smooth=True
for p in y.data.polygons: p.use_smooth=True
c["muscles"]=",".join(noms); bpy.data.objects.remove(b,do_unlink=True); np.savez_compressed("ecorche.npz",lab=lab,bord=bord,co=co,noms=np.array(noms),cote=cote)
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath("ecorche.blend"),compress=True); dit("enregistré",os.path.getsize("ecorche.blend")//1024,"Ko"); os._exit(0)
