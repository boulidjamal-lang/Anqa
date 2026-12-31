import sys,os,math,time
sys.path.insert(0,os.getcwd())
import bpy,numpy as np,cv2
from mathutils import Vector as V
import rig3d, mat3d
def lin(h): h=h.lstrip("#"); return tuple(((int(h[i:i+2],16)/255+.055)/1.055)**2.4 if int(h[i:i+2],16)>10 else int(h[i:i+2],16)/255/12.92 for i in (0,2,4))
SHORT=False
CORAIL,PALE=lin("CF5438"),lin("E3A48F")
def cote_de():
    """de quel côté du corps est chaque point du dépliage (255 : gauche)"""
    if not os.path.exists("cote.png"):
        me=bpy.data.objects["Corps"].data; T=2048; nl=len(me.loops); uv=np.empty(nl*2,np.float32); me.uv_layers[0].data.foreach_get("uv",uv); uv=uv.reshape(-1,2); im=np.zeros((T,T),np.uint8); X=np.empty(len(me.vertices)*3,np.float32); me.vertices.foreach_get("co",X); X=X.reshape(-1,3)[:,0]
        for p in me.polygons:
            q=np.round(uv[p.loop_start:p.loop_start+p.loop_total]*T).astype(np.int32); q[:,1]=T-1-q[:,1]; cv2.fillConvexPoly(im,q,255 if X[list(p.vertices)].mean()>=0 else 90)
        cv2.imwrite("cote.png",im)
    return cv2.resize(cv2.imread("cote.png",0),(4096,4096),interpolation=cv2.INTER_NEAREST)
def carte_muscles(fort,aide,f="actif.png",cote=None):
    """carte des muscles qui travaillent : R fort, G aidant"""
    noms=open("noms.txt").read().split("\n"); lab=cv2.imread("lab.png",0); L1=np.zeros(256,np.uint8); L2=L1.copy()
    for i,n in enumerate(noms):
        if any(n.startswith(k) for k in fort): L1[i+1]=255
        elif any(n.startswith(k) for k in aide): L2[i+1]=255
    C=[]
    for l in (L1,L2):
        x=cv2.LUT(lab,l); k,z,st,_=cv2.connectedComponentsWithStats(x,connectivity=8); x[(st[:,4]<1500)[z]]=0      # pas de petite tache isolée
        if cote: x[cote_de()!=(255 if cote=="L" else 90)]=0
        C.append(cv2.GaussianBlur(cv2.erode(x,np.ones((3,3),np.uint8)),(0,0),1.6))
    a,b=C; cv2.imwrite(f,np.dstack([np.zeros_like(a),b,a])); return os.path.abspath(f)
def peau(actif):
    m=bpy.data.materials.new("ecorche"); m.use_nodes=True; nt=m.node_tree; N=nt.nodes; K=nt.links; p=N["Principled BSDF"]
    def img(f): i=N.new("ShaderNodeTexImage"); i.image=bpy.data.images.load(f); i.image.colorspace_settings.name="Non-Color"; s=N.new("ShaderNodeSeparateColor"); K.new(i.outputs[0],s.inputs[0]); return s
    def ma(op,a,b=None,c=None,cl=False):
        n=N.new("ShaderNodeMath"); n.operation=op; n.use_clamp=cl
        for k,x in enumerate((a,b,c)):
            if x is None: continue
            if isinstance(x,(int,float)): n.inputs[k].default_value=x
            else: K.new(x,n.inputs[k])
        return n.outputs[0]
    def mel(f,a,b):
        n=N.new("ShaderNodeMix"); n.data_type="RGBA"; n.clamp_factor=True
        (K.new(f,n.inputs[0]) if not isinstance(f,(int,float)) else setattr(n.inputs[0],"default_value",f))
        for k,x in ((6,a),(7,b)):
            if isinstance(x,tuple): n.inputs[k].default_value=(*x,1)
            else: K.new(x,n.inputs[k])
        return n.outputs[2]
    c=img(os.path.abspath("carte.png")); a=img(actif); bord=ma("MULTIPLY",ma("SUBTRACT",c.outputs[0],.502),16.06)  # en mm
    st=c.outputs[1]; dans=ma("SMOOTH_MIN",ma("MAXIMUM",ma("MULTIPLY",bord,.8),0.),1.,.2); g=ma("EXPONENT",ma("MULTIPLY",ma("POWER",ma("DIVIDE",bord,1.15),2.),-1.)); g2=ma("EXPONENT",ma("MULTIPLY",ma("POWER",ma("DIVIDE",bord,3.6),2.),-1.))
    mus=mel(ma("MULTIPLY",ma("SUBTRACT",st,.34),2.6,cl=True),lin("B9A999"),lin("E9DFD2")); ten=lin("F3ECE1"); base=mel(dans,ten,mus)
    rou=mel(ma("MULTIPLY",ma("SUBTRACT",st,.34),2.6,cl=True),lin("A93A25"),lin("DD6A4E")); pal=mel(ma("MULTIPLY",ma("SUBTRACT",st,.34),2.6,cl=True),lin("CF8C78"),lin("EDBBA9"))
    base=mel(ma("MULTIPLY",a.outputs[1],ma("MULTIPLY",dans,.85)),base,pal); base=mel(ma("MULTIPLY",a.outputs[0],dans),base,rou)
    base=mel(ma("MULTIPLY",g2,.34),base,lin("8E7564")); base=mel(ma("MULTIPLY",g,.80),base,lin("4A3429")); K.new(base,p.inputs["Base Color"]); p.inputs["Roughness"].default_value=.47; p.inputs["Specular IOR Level"].default_value=.35
    h=ma("ADD",ma("MULTIPLY",ma("MULTIPLY",st,dans),.0011),ma("MULTIPLY",g,-.0012)); b=N.new("ShaderNodeBump"); b.inputs["Strength"].default_value=.85; b.inputs["Distance"].default_value=1.; K.new(h,b.inputs["Height"]); K.new(b.outputs[0],p.inputs["Normal"]); return m
def scene(fort,aide,ech=24,taille=(520,900),cote=None,actif="actif.png"):
    bpy.ops.wm.open_mainfile(filepath="corps3d.blend"); sc=bpy.context.scene; mat3d.MATS.clear()
    for o in list(bpy.data.objects):
        if o.type in("LIGHT","CAMERA"): bpy.data.objects.remove(o)
    a=bpy.data.objects["Human.rig"]; a.hide_render=True; O=bpy.data.objects
    for n,m in (("Corps",peau(carte_muscles(fort,aide,actif,cote))),("Short",mat3d.mat("short",lin("35312E"),.85)),("Cheveux",mat3d.mat("cheveux",lin("3A2E27"),.62)),("Yeux",mat3d.mat("yeux",lin("EDE6DC"),.3))): O[n].data.materials.clear(); O[n].data.materials.append(m)
    if not SHORT:
        O["Short"].hide_render=O["Cheveux"].hide_render=True
        for md in list(O["Corps"].modifiers):
            if md.type=="MASK": O["Corps"].modifiers.remove(md)
    LISSE=os.environ.get("LISSE","25,.6")
    if LISSE:      # la peau garde ses formes de repos quand elle se plie : ni creux ni accroc aux coudes, aux aisselles, à la poitrine
        k,f=LISSE.split(","); md=O["Corps"].modifiers.new("lisse","CORRECTIVE_SMOOTH"); md.iterations=int(k); md.factor=float(f); md.smooth_type="LENGTH_WEIGHTED"; md.rest_source="ORCO"; md.use_pin_boundary=False
    w=sc.world or bpy.data.worlds.new("m"); sc.world=w; w.use_nodes=True; bg=w.node_tree.nodes["Background"]; bg.inputs[0].default_value=(*lin("FFF6EA"),1); bg.inputs[1].default_value=.55
    c=bpy.data.cameras.new("c"); co=bpy.data.objects.new("c",c); sc.collection.objects.link(co); sc.camera=co
    R=sc.render; R.engine="CYCLES"; sc.cycles.samples=ech; sc.cycles.use_denoising=True; R.resolution_x,R.resolution_y=taille; R.film_transparent=True; R.image_settings.file_format="PNG"; R.image_settings.color_mode="RGBA"; sc.view_settings.view_transform="Standard"; R.use_persistent_data=True; sc.cycles.max_bounces=4
    return sc,co,rig3d.Rig(a)
def lampes(sc,az,vise):
    """éclairage attaché à la caméra : clé haute de côté, contre-jour, léger débouchage"""
    a=math.radians(az)
    def l(da,el,d,en,t,c="FFFFFF"):
        x=a+math.radians(da); e=math.radians(el); P=V(vise)+V((math.sin(x)*math.cos(e),-math.cos(x)*math.cos(e),math.sin(e)))*d; L=bpy.data.lights.new("l","AREA"); L.energy=en; L.size=t; L.color=lin(c); o=bpy.data.objects.new("l",L); sc.collection.objects.link(o); o.location=P; o.rotation_euler=(V(vise)-P).to_track_quat("-Z","Y").to_euler()
    l(-48,52,3.6,98,1.1,"FFF1DE"); l(150,38,3.6,70,.9,"FFFFFF"); l(58,18,4.,24,1.6,"F4F2FF")
def camera(co,az,el,d,vise,focale=62):
    az,el=math.radians(az),math.radians(el); P=V(vise)+V((math.sin(az)*math.cos(el),-math.cos(az)*math.cos(el),math.sin(el)))*d; co.location=P; co.rotation_euler=(V(vise)-P).to_track_quat("-Z","Y").to_euler(); co.data.lens=focale
def rend(f):
    t=time.time(); bpy.context.scene.render.filepath=os.path.abspath(f); bpy.ops.render.render(write_still=True); return round(time.time()-t,1)
