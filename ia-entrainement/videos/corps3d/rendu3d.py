import sys,os,math,time
os.environ["OPENCV_IO_ENABLE_OPENEXR"]="1"
sys.path.insert(0,os.getcwd())
import bpy,numpy as np,cv2
from mathutils import Vector as V
import rig3d, mat3d, peau3d
PEAU=None
def lin(h): h=h.lstrip("#"); return tuple(((int(h[i:i+2],16)/255+.055)/1.055)**2.4 if int(h[i:i+2],16)>10 else int(h[i:i+2],16)/255/12.92 for i in (0,2,4))
CORAIL,PALE=lin("CF5438"),lin("E3A48F")
def cote_de():
    """de quel côté du corps est chaque point du dépliage (255 : gauche)"""
    if not os.path.exists("cote.png"):
        me=bpy.data.objects["Corps"].data; T=2048; nl=len(me.loops); uv=np.empty(nl*2,np.float32); me.uv_layers[0].data.foreach_get("uv",uv); uv=uv.reshape(-1,2); im=np.zeros((T,T),np.uint8); X=np.empty(len(me.vertices)*3,np.float32); me.vertices.foreach_get("co",X); X=X.reshape(-1,3)[:,0]
        for p in me.polygons:
            q=np.round(uv[p.loop_start:p.loop_start+p.loop_total]*T).astype(np.int32); q[:,1]=T-1-q[:,1]; cv2.fillConvexPoly(im,q,255 if X[list(p.vertices)].mean()>=0 else 90)
        from scipy import ndimage as ndi
        _,(iy,ix)=ndi.distance_transform_edt(im==0,return_indices=True); cv2.imwrite("cote.png",im[iy,ix])      # débordé hors des îlots : pas de couture claire
    return cv2.resize(cv2.imread("cote.png",0),(4096,4096),interpolation=cv2.INTER_NEAREST)
def carte_muscles(fort,aide,f="actif.png",cote=None):
    """carte des muscles qui travaillent : R fort, G aidant"""
    noms=open("noms.txt").read().split("\n"); lab=cv2.imread("lab.png",0); L1=np.zeros(256,np.uint8); L2=L1.copy(); L3=L1.copy()
    for i,n in enumerate(noms):
        if n.startswith("tendon"): L3[i+1]=255
        elif any(n.startswith(k) for k in fort): L1[i+1]=255
        elif any(n.startswith(k) for k in aide): L2[i+1]=255
    C=[]; cote,*deux=(cote or "").split("+"); LD=np.zeros(256,np.uint8)      # « R+abdos » : le côté droit seul, sauf les abdos
    for i,n in enumerate(noms):
        if any(n.startswith(k) for k in deux): LD[i+1]=255
    for l in (L1,L2):
        x=cv2.LUT(lab,l); k,z,st,_=cv2.connectedComponentsWithStats(x,connectivity=8); x[(st[:,4]<1500)[z]]=0      # pas de petite tache isolée
        if cote: x[(cote_de()!=(255 if cote=="L" else 90))&(cv2.LUT(lab,LD)==0)]=0
        C.append(cv2.GaussianBlur(cv2.erode(x,np.ones((3,3),np.uint8)),(0,0),1.6))
    a,b=C; cv2.imwrite(f,np.dstack([cv2.GaussianBlur(cv2.LUT(lab,L3),(0,0),1.2),b,a])); return os.path.abspath(f)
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
    def fac(x,a,b): return ma("MULTIPLY",ma("SUBTRACT",x,a),1/(b-a),cl=True)      # rampe de 0 (a) à 1 (b)
    def cloche(x,l): return ma("EXPONENT",ma("MULTIPLY",ma("POWER",ma("DIVIDE",ma("ABSOLUTE",x),l),2.),-1.))
    c=img(os.path.abspath("carte.png")); a=img(actif); bo=img(os.path.abspath("bout.png")); bt,cou=bo.outputs[0],bo.outputs[1]; pe=img(os.path.abspath("peint.png")); sourcil,levre=pe.outputs[0],pe.outputs[1]; bord=ma("MULTIPLY",ma("SUBTRACT",c.outputs[0],.502),16.06)  # en mm
    st,tend=c.outputs[1],pe.outputs[2]; vo=ma("MAXIMUM",c.outputs[2],ma("SUBTRACT",1.,ma("MULTIPLY",cou,2.2))); dans=ma("MAXIMUM",fac(bord,.0,1.4),fac(cou,.12,.02)); trait=cloche(bord,.85); creux=cloche(bord,3.4)
    fibre=ma("MULTIPLY",fac(st,.30,.62),1.); fibre=ma("SUBTRACT",1.,fibre)      # 1 dans un sillon de fibre
    pres=ma("SUBTRACT",1.,fac(vo,.10,.75)); fin=ma("MULTIPLY",fibre,ma("ADD",.16,ma("MULTIPLY",pres,.34)))      # les fibres se lisent surtout près des bords
    corps=mel(fac(vo,.02,.80),lin("B3A99F"),lin("FEFBF7")); base=mel(dans,lin("FAF6F0"),corps); base=mel(ma("MULTIPLY",dans,fin),base,lin("8F8277"))
    tendon=ma("MAXIMUM",ma("SUBTRACT",1.,fac(bt,.0,.13)),fac(bt,.87,1.))      # attaches : la couleur s'éteint vers le tendon
    def muscle(b,m,h): x=mel(fac(vo,.0,.34),lin(b),lin(m)); x=mel(fac(vo,.34,1.),x,lin(h)); return mel(ma("MULTIPLY",fin,1.25),x,lin(b))
    fort=muscle("A32F1B","D34E32","EE8B69"); doux=muscle("CC7F69","E6A28E","F5CFC0"); eteint=ma("SUBTRACT",1.,ma("MULTIPLY",tendon,.55))
    base=mel(ma("MULTIPLY",a.outputs[1],eteint),base,doux); base=mel(ma("MULTIPLY",a.outputs[0],eteint),base,fort); base=mel(tend,base,lin("F8F3EC"))
    base=mel(ma("MULTIPLY",levre,.55),base,lin("D9B3A2")); base=mel(ma("MULTIPLY",ma("MULTIPLY",creux,.50),cou),base,lin("6E5F54")); base=mel(ma("MULTIPLY",ma("MULTIPLY",trait,.92),cou),base,lin("2E221C"))
    base=mel(ma("MULTIPLY",sourcil,.86),base,lin("54402F"))
    lw=N.new("ShaderNodeLayerWeight"); lw.inputs[0].default_value=.5; base=mel(ma("MULTIPLY",ma("POWER",lw.outputs[1],3.2),.62),base,lin("5E5047"))      # modelé au crayon : la peau fonce en tournant
    K.new(base,p.inputs["Base Color"]); p.inputs["Roughness"].default_value=.52; p.inputs["Specular IOR Level"].default_value=.30
    h=ma("ADD",ma("MULTIPLY",ma("MULTIPLY",fin,dans),-.0011),ma("MULTIPLY",ma("MULTIPLY",cloche(bord,2.1),cou),-.0019)); b=N.new("ShaderNodeBump"); b.inputs["Strength"].default_value=.9; b.inputs["Distance"].default_value=1.; K.new(h,b.inputs["Height"]); K.new(b.outputs[0],p.inputs["Normal"]); return m
def oeil():
    m=bpy.data.materials.new("oeil"); m.use_nodes=True; nt=m.node_tree; N=nt.nodes; K=nt.links; p=N["Principled BSDF"]; at=N.new("ShaderNodeAttribute"); at.attribute_name="repos"; se=N.new("ShaderNodeSeparateXYZ"); K.new(at.outputs["Vector"],se.inputs[0])
    def ma(op,a,b=None):
        n=N.new("ShaderNodeMath"); n.operation=op
        for k,x in enumerate((a,b)):
            if x is None: continue
            if isinstance(x,(int,float)): n.inputs[k].default_value=x
            else: K.new(x,n.inputs[k])
        return n.outputs[0]
    x=ma("SUBTRACT",ma("ABSOLUTE",se.outputs[0]),.0305); y=ma("SUBTRACT",se.outputs[2],1.6915); d=ma("MULTIPLY",ma("SQRT",ma("ADD",ma("MULTIPLY",x,x),ma("MULTIPLY",y,y))),1000/16.); r=N.new("ShaderNodeValToRGB"); e=r.color_ramp.elements
    e[0].position=0; e[0].color=(*lin("1B1310"),1); e[1].position=1; e[1].color=(*lin("EFE8DF"),1)
    for q,c in ((2.3,"1B1310"),(2.6,"6E4B34"),(4.9,"7E5A3F"),(5.7,"3A281E"),(6.2,"E9E1D7")): k=e.new(q/16.); k.color=(*lin(c),1)
    K.new(d,r.inputs[0]); K.new(r.outputs[0],p.inputs["Base Color"]); p.inputs["Roughness"].default_value=.18; return m
def scene(fort,aide,ech=24,taille=(520,900),cote=None,actif="actif.png"):
    bpy.ops.wm.open_mainfile(filepath="corps3d.blend"); sc=bpy.context.scene; mat3d.MATS.clear()
    for o in list(bpy.data.objects):
        if o.type in("LIGHT","CAMERA"): bpy.data.objects.remove(o)
    a=bpy.data.objects["Human.rig"]; a.hide_render=True; O=bpy.data.objects
    for n,m in (("Corps",peau(carte_muscles(fort,aide,actif,cote))),("Yeux",oeil())): O[n].data.materials.clear(); O[n].data.materials.append(m)
    LISSE=os.environ.get("LISSE","25,.6")
    if LISSE:      # la peau garde ses formes de repos quand elle se plie : ni creux ni accroc aux coudes, aux aisselles, à la poitrine
        k,f=LISSE.split(","); md=O["Corps"].modifiers.new("lisse","CORRECTIVE_SMOOTH"); md.iterations=int(k); md.factor=float(f); md.smooth_type="LENGTH_WEIGHTED"; md.rest_source="ORCO"; md.use_pin_boundary=False
    w=sc.world or bpy.data.worlds.new("m"); sc.world=w; w.use_nodes=True; bg=w.node_tree.nodes["Background"]; bg.inputs[0].default_value=(*lin("FFF6EA"),1); bg.inputs[1].default_value=float(os.environ.get('AMB','.38'))
    c=bpy.data.cameras.new("c"); co=bpy.data.objects.new("c",c); sc.collection.objects.link(co); sc.camera=co
    R=sc.render; R.engine="CYCLES"; sc.cycles.samples=ech; sc.cycles.use_denoising=True; R.resolution_x,R.resolution_y=taille; R.film_transparent=True; R.image_settings.file_format="PNG"; R.image_settings.color_mode="RGBA"; sc.view_settings.view_transform="Standard"; R.use_persistent_data=True; sc.cycles.max_bounces=4
    # la profondeur, à part : elle sert à tirer les traits d'encre
    sc.view_layers[0].use_pass_z=True; sc.use_nodes=True; t=sc.node_tree; t.nodes.clear(); rl=t.nodes.new("CompositorNodeRLayers"); cp=t.nodes.new("CompositorNodeComposite"); t.links.new(rl.outputs["Image"],cp.inputs[0]); fo=t.nodes.new("CompositorNodeOutputFile"); fo.name="prof"; fo.base_path=os.path.abspath("."); fo.format.file_format="OPEN_EXR"; fo.format.color_mode="RGB"; fo.format.color_depth="32"; fo.file_slots[0].path=f"prof-{os.getpid()}-"; t.links.new(rl.outputs["Depth"],fo.inputs[0])
    global PEAU; rg=rig3d.Rig(a); PEAU=peau3d.Peau(O["Corps"],rg); return sc,co,rg
def lampes(sc,az,vise):
    """éclairage attaché à la caméra : clé haute de côté, contre-jour, léger débouchage"""
    a=math.radians(az)
    def l(da,el,d,en,t,c="FFFFFF"):
        x=a+math.radians(da); e=math.radians(el); P=V(vise)+V((math.sin(x)*math.cos(e),-math.cos(x)*math.cos(e),math.sin(e)))*d; L=bpy.data.lights.new("l","AREA"); L.energy=en; L.size=t; L.color=lin(c); o=bpy.data.objects.new("l",L); sc.collection.objects.link(o); o.location=P; o.rotation_euler=(V(vise)-P).to_track_quat("-Z","Y").to_euler()
    kl=float(os.environ.get("CLE","125")); l(-48,52,3.6,kl,1.1,"FFFAF2"); l(150,38,3.6,80,.9,"FFFFFF"); l(58,18,4.,26,1.6,"F6F4FF")
def camera(co,az,el,d,vise,focale=62):
    az,el=math.radians(az),math.radians(el); P=V(vise)+V((math.sin(az)*math.cos(el),-math.cos(az)*math.cos(el),math.sin(el)))*d; co.location=P; co.rotation_euler=(V(vise)-P).to_track_quat("-Z","Y").to_euler(); co.data.lens=focale
def petits_trous(A):
    """les jours minuscules (entre les cuisses, sous un bras) : cernés d'encre, ils font un point noir"""
    H,W=A.shape; n,l,st,_=cv2.connectedComponentsWithStats((A<128).astype(np.uint8),connectivity=4); m=np.zeros((H,W),np.uint8)
    for k in range(1,n):
        x,y,w,h,a=st[k]
        if a<.00022*H*W and x>0 and y>0 and x+w<W and y+h<H: m[l==k]=1
    return m
def encre(f,prof,force=float(os.environ.get("ENCRE","1"))):
    """trait d'encre : le contour, et partout où une forme passe devant une autre"""
    I=cv2.imread(f,cv2.IMREAD_UNCHANGED).astype(np.float32); Z=cv2.imread(prof,cv2.IMREAD_UNCHANGED).astype(np.float32); Z=Z[...,0] if Z.ndim==3 else Z; Z=np.minimum(Z,60.); H,W=Z.shape; k=W/760.
    t=petits_trous(I[...,3])
    if t.any(): g=cv2.dilate(t,np.ones((3,3),np.uint8)); I[...,:3]=cv2.inpaint(I[...,:3].astype(np.uint8),g,3,cv2.INPAINT_TELEA); I[...,3][t>0]=255; Z=np.where(t>0,cv2.erode(Z,np.ones((9,9),np.uint8)),Z).astype(np.float32)
    E=np.zeros((H,W),np.float32)
    for ax in (0,1):
        a=np.roll(Z,1,ax); b=np.roll(Z,-1,ax); s=np.maximum(a,b)-Z; c=a+b-2*Z; E=np.maximum(E,np.clip((np.minimum(s,c)-.014)/.022,0,1))      # le bord de la forme de devant
    E[:1]=E[-1:]=0; E[:,:1]=E[:,-1:]=0
    E=cv2.GaussianBlur(E,(0,0),1.0*max(k,.7)); E=np.clip(E*2.3,0,1)*force*.84
    A=I[...,3]/255.; C=I[...,:3]; enc=np.array([0x22,0x2A,0x36],np.float32); C=C*(1-E[...,None])+enc*E[...,None]; cv2.imwrite(f,np.dstack([C,A*255.]).round().clip(0,255).astype(np.uint8))
def rend(f,pose=True):
    """pose=False : la peau est déjà posée (autre angle de la même pose)"""
    t=time.time(); sc=bpy.context.scene; PEAU.poser() if pose else None; f=os.path.abspath(f); sc.render.filepath=f; bpy.ops.render.render(write_still=True); p=os.path.abspath(f"prof-{os.getpid()}-{sc.frame_current:04d}.exr")
    if os.path.exists(p): encre(f,p); os.remove(p)
    return round(time.time()-t,1)
