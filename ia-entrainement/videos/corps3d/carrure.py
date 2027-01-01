"""La carrure définitive : la même peau (mêmes points, même dépliage) que ecorche.py, sur le corps plus athlétique. -> forme/ecorche.blend"""
import sys,os,math,time
sys.path.insert(0,os.getcwd()); import bpy,bmesh,numpy as np
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree
from scipy.spatial import cKDTree
import muscles3d as MU
t0=time.time(); dit=lambda *a:print(round(time.time()-t0,1),*a,flush=True)
bpy.ops.wm.open_mainfile(filepath="forme/corps.blend"); b=bpy.data.objects["Human"]; arm=bpy.data.objects["Human.rig"]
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
c.data.calc_loop_triangles(); T0=np.array([t.vertices[:] for t in c.data.loop_triangles],np.int32); n0=len(c.data.vertices); C0=np.array([v.co[:] for v in c.data.vertices])
NIV=int(os.environ.get("NIV","2")); subdivise(c,NIV); subdivise(y,1); me=c.data; n=len(me.vertices); dit("fin",n)
co=np.empty(n*3,np.float32); me.vertices.foreach_get("co",co); co=co.reshape(-1,3).astype(float); no=np.empty(n*3,np.float32); me.vertices.foreach_get("normal",no); no=no.reshape(-1,3).astype(float)
dit("ordre des points gardé", float(np.linalg.norm(co[:n0]-C0,axis=1).max().round(4))); np.savez_compressed("grossier.npz",tri=T0,n0=n0,c0=np.load("ecorche.npz",allow_pickle=True)["co"][:n0].astype(np.float32))      # c0 : les mêmes points sur le corps qui porte la carte des muscles
for p in me.polygons: p.use_smooth=True
for p in y.data.polygons: p.use_smooth=True
bpy.data.objects.remove(b,do_unlink=True); np.savez_compressed("forme/ecorche.npz",co=co); bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath("forme/ecorche.blend"),compress=True); dit("enregistré"); os._exit(0)
