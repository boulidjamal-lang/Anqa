"""usage : exo3d.py voir nom[,nom…] "(0,.5,1)" préfixe   |   exo3d.py film nom dossier [de] [a]     (env ECH, ECHELLE, VUE)"""
import sys,os; sys.path.insert(0,os.getcwd())
from rendu3d import *
import exos3d, machines3d, pousser3d, tirer3d, jambes3d, magnum3d, autres3d, cou3d, oblique3d, velo3d, sol3d, circ3d, variantes3d, variantes2_3d, variantes3_3d, variantes4_3d, variantes5_3d
def ouvrir(n,ech,k=1.):
    X=exos3d.EXOS[n](); W,H=X.taille; sc,co,r=scene(X.fort,X.aide,ech,(int(W*k)//2*2,int(H*k)//2*2),X.cote,f"actif-{n}.png"); X.r=r; X.mat(); v=eval(os.environ["VUE"]) if "VUE" in os.environ else cadrer(X,co); lampes(sc,v[0],v[3]); camera(co,*v); return X,sc,co,r
def cadrer(X,co,marge=.035,qs=(0.,.5,1.)):
    """la caméra se rapproche jusqu'à ce que le corps et la machine remplissent l'image, pendant tout le mouvement"""
    P=[]
    for q in qs:
        X.poser(q); bpy.context.view_layer.update()
        for n in X.r.ordre:
            b=X.r.a.data.bones[n]; m=X.r.M[n]; e=.10 if n.startswith(("upper","spine","pelvis","head","neck")) else .045
            for p in (m.translation,m@V((0,b.length,0))): P+=[p+V((a*e,0,c*e*(.35 if n.startswith("toe") else 1))) for a in (-1,1) for c in (-1,1)]+[p+V((0,a*e,0)) for a in (-1,1)]
        for o in bpy.data.objects:
            if o.type=="MESH" and o.name not in ("Corps","Peau","Yeux") and not o.hide_render: P+=[o.matrix_world@V(k) for k in o.bound_box]
    P=np.array([p[:] for p in P]); P=P[P[:,2]>-.02]; az,el=X.vue[0],X.vue[1]; f=X.vue[4]; W,H=X.taille; v=np.array(X.vue[3],float); d=float(X.vue[2]); sx=36./f; k=max(W,H); tx,ty=sx/2*W/k,sx/2*H/k; tx*=1-2*marge; ty*=1-2*marge
    for _ in range(30):
        camera(co,az,el,d,tuple(v),f); bpy.context.view_layer.update(); R=np.array(co.matrix_world.to_3x3()); c=np.array(co.location); q=(P-c)@R; u,w=q[:,0]/-q[:,2],q[:,1]/-q[:,2]; v=v+R[:,0]*(u.max()+u.min())/2*d*.9+R[:,1]*(w.max()+w.min())/2*d*.9; d*=max((u.max()-u.min())/2/tx,(w.max()-w.min())/2/ty)**.9
    print("cadre",X.nom,(az,el,round(d,2),tuple(round(float(x),3) for x in v),f),flush=True); return (az,el,d,tuple(v),f)
def cadre_corps(X,sc,co,dos,N):
    """où est le corps dans l'image, à la fin du geste : le cadrage de la vignette des listes"""
    import json; from bpy_extras.object_utils import world_to_camera_view as w2c
    q=getattr(X,"vignette",1.); X.poser(q); bpy.context.view_layer.update(); W,H=sc.render.resolution_x,sc.render.resolution_y; P=[]
    for n in ("head","neck01","upperarm01.L","upperarm01.R","lowerarm01.L","lowerarm01.R","wrist.L","wrist.R","finger3-1.L","finger3-1.R","spine03","upperleg01.L","upperleg01.R","lowerleg01.L","lowerleg01.R"):
        m=X.r.M[n]; b=X.r.a.data.bones[n]; P+=[m.translation]+([m@V((0,b.length*1.02,0))] if n=="head" else [])
    c=[w2c(sc,co,p) for p in P]; x=[p.x*W for p in c]; y=[(1-p.y)*H for p in c]; e=.095*W/(2*co.data.sensor_width/2/co.data.lens*c[0].z*(W/max(W,H)))
    json.dump({"cadre":[min(x)-e,min(y)-e,max(x)+e,max(y)+e],"pose":round(q*(N-1)),"taille":[W,H],"tour":getattr(X,"TOUR",False)},open(f"{dos}/corps.json","w"))
def bilan(X,q,d):
    r=X.r; an=lambda a,b,c:round(180-math.degrees((a-b).angle(c-b))); o=[f"q {q:.2f}"]
    for c in "LR":
        if "g"+c in d: K,C,e=d["g"+c]; o.append(f"genou{c} {an(r.ou('upperleg01.'+c),K,C)} ({e:+.3f})")
        if "b"+c in d: E,W,e=d["b"+c]; o.append(f"coude{c} {an(r.ou('upperarm01.'+c),E,W)} ({e:+.3f}) torsion {r.tors[c]:.0f} poignet {r.plie[c]:.0f}")
    if "bL" in d and "bR" in d: o.append(f"mains {(d['bL'][1]-d['bR'][1]).length:.2f}")
    print(X.nom," ".join(o),flush=True)
ech=int(os.environ.get("ECH","10")); k=float(os.environ.get("ECHELLE",".6"))
if sys.argv[1]=="voir":
    for n in sys.argv[2].split(","):
        X,sc,co,r=ouvrir(n,ech,k)
        for i,q in enumerate(eval(sys.argv[3])): d=X.poser(q); bilan(X,q,d); bpy.context.view_layer.update(); rend(f"{sys.argv[4]}{n}-{i}.png")
elif sys.argv[1]=="mesure":      # les 32 poses sans image : pour controle.py
    import contextlib
    for n in sys.argv[2].split(","):
        os.makedirs("films",exist_ok=True); X,sc,co,r=ouvrir(n,ech,k)
        with open(f"films/{n}.log","w") as f,contextlib.redirect_stdout(f):
            for i in range(32): bilan(X,i/31,X.poser(i/31))
elif sys.argv[1]=="corps":
    for n in sys.argv[2].split(","): os.makedirs(f"{sys.argv[3]}/{n}",exist_ok=True); X,sc,co,r=ouvrir(n,ech,k); cadre_corps(X,sc,co,f"{sys.argv[3]}/{n}",32); print("corps",n,flush=True)
elif sys.argv[1]=="zoom":
    # gros plan sur chaque main (et l'autre côté), pour vérifier la prise
    for n in sys.argv[2].split(","):
        X,sc,co,r=ouvrir(n,ech,k); sc.render.resolution_x=sc.render.resolution_y=int(os.environ.get("PX","360")); I=[]
        for i,q in enumerate(eval(sys.argv[3])):
            d=X.poser(q); bilan(X,q,d); bpy.context.view_layer.update()
            for c in d.get("G",{}):
                for j,az in enumerate((X.vue[0],X.vue[0]+(110 if c=="L" else -110))): camera(co,az,12,1.25,tuple(d["G"][c]),70); f=f"{sys.argv[4]}{n}-z{i}{c}{j}.png"; rend(f); I.append(f)
        x=[cv2.imread(f,cv2.IMREAD_UNCHANGED).astype(np.float32) for f in I]; x=[(a[...,:3]*(a[...,3:]/255)+np.array([231,241,246],np.float32)*(1-a[...,3:]/255)).astype(np.uint8) for a in x]; cv2.imwrite(f"{sys.argv[4]}{n}-zoom.jpg",np.hstack(x),[1,92])
else:
    n,dos=sys.argv[2],sys.argv[3]; N=32; a,b=(int(x) for x in (sys.argv[4:6] or (0,N))); os.makedirs(dos,exist_ok=True); X,sc,co,r=ouvrir(n,ech,k)
    cadre_corps(X,sc,co,dos,N)
    M=N if getattr(X,"TOUR",False) else N-1      # un tour complet recommence : sa dernière pose touche la première
    for i in range(a,b): d=X.poser(i/M); bilan(X,i/M,d); bpy.context.view_layer.update(); rend(f"{dos}/a{i:02d}.png")
os._exit(0)
