"""Corps musclé MPFB/MakeHuman (CC0) + squelette complet (doigts), pour l'essai 3D."""
import bpy, os, addon_utils, math, time
from mathutils import Vector, Matrix
addon_utils.enable("bl_ext.user_default.mpfb",default_set=True)
from bl_ext.user_default.mpfb.services.humanservice import HumanService
from bl_ext.user_default.mpfb.services.targetservice import TargetService
CIBLES={"torso-muscle-dorsi-incr":1.0,"torso-muscle-pectoral-incr":.8,"stomach-tone-incr":1.0,"torso-vshape-incr":.45,"buttocks-volume-incr":.35,
 "l-upperarm-shoulder-muscle-incr":.8,"r-upperarm-shoulder-muscle-incr":.8,"l-upperarm-muscle-incr":.75,"r-upperarm-muscle-incr":.75,
 "l-lowerarm-muscle-incr":.7,"r-lowerarm-muscle-incr":.7,"l-upperleg-muscle-incr":.8,"r-upperleg-muscle-incr":.8,"l-lowerleg-muscle-incr":.8,"r-lowerleg-muscle-incr":.8}
def humain(sexe=1.0,muscle=1.0,poids=.42,cibles=CIBLES,rig="default"):
    m=TargetService.get_default_macro_info_dict()
    m.update(gender=sexe,age=.5,muscle=muscle,weight=poids,proportions=.85,height=.55); m["race"]=dict(asian=.0,caucasian=1.0,african=.0)
    b=HumanService.create_human(macro_detail_dict=m)
    for n,v in cibles.items():
        p=TargetService.target_full_path(n)
        if not p: print("ABSENT",n); continue
        TargetService.load_target(b,p,weight=v,name=n)
    a=HumanService.add_builtin_rig(b,rig) if rig else None
    return b,a
# --- carrure : ce qui s'ajoute une fois la carte des muscles faite (mêmes points, même dépliage)
CARRURE={"torso-muscle-dorsi-incr":.45,"torso-vshape-incr":.0,"torso-vshape-decr":.50,"torso-muscle-pectoral-incr":.45,"torso-scale-depth-decr":.25,"measure-underbust-circ-incr":.35,"hip-scale-horiz-decr":.45,"measure-shoulder-dist-decr":1.0,"neck-scale-horiz-incr":.35,"neck-scale-depth-incr":.25,"buttocks-volume-incr":.15,"l-upperarm-shoulder-muscle-incr":1.0,"r-upperarm-shoulder-muscle-incr":1.0,"l-upperarm-muscle-incr":.95,"r-upperarm-muscle-incr":.95}
if __name__=="__main__":
    import sys
    for o in list(bpy.data.objects): bpy.data.objects.remove(o,do_unlink=True)
    car=len(sys.argv)>1 and sys.argv[1]=="carrure"; t=time.time(); b,a=humain(cibles={**CIBLES,**CARRURE} if car else CIBLES); print("humain",round(time.time()-t,1),"s",b.name,len(b.data.vertices),tuple(round(x,2) for x in b.dimensions),flush=True)
    print("modificateurs",[(m.name,m.type) for m in b.modifiers]); print("groupes",len(b.vertex_groups),[g.name for g in b.vertex_groups][:12])
    print("os",len(a.data.bones),[x.name for x in a.data.bones][:200])
    print("mat",[m.name for m in b.data.materials])
    if car: os.makedirs("forme",exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath("forme/corps.blend" if car else "corps.blend"))
    sys.stdout.flush(); os._exit(0)
