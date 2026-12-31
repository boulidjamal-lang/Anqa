"""Matériel précis : tubes biseautés, ronds, disques tournés, caoutchouc."""
import bpy, bmesh, math
from mathutils import Vector as V, Matrix
MATS={}
def mat(nom,coul,rug=.5,metal=0.,spec=.5):
    if nom in MATS: return MATS[nom]
    m=bpy.data.materials.new(nom); m.use_nodes=True; p=m.node_tree.nodes["Principled BSDF"]; p.inputs["Base Color"].default_value=(*coul,1); p.inputs["Roughness"].default_value=rug; p.inputs["Metallic"].default_value=metal; p.inputs["Specular IOR Level"].default_value=spec
    m["base"]=coul; MATS[nom]=m; return m
def obj(nom,me,m,parent=None,lisse=True,biseau=0,seg=3):
    o=bpy.data.objects.new(nom,me); bpy.context.scene.collection.objects.link(o); me.materials.append(m)
    if lisse:
        for p in me.polygons: p.use_smooth=True
    if biseau:
        b=o.modifiers.new("biseau","BEVEL"); b.width=biseau; b.segments=seg; b.limit_method="ANGLE"; b.angle_limit=math.radians(40); b.harden_normals=True
    if parent: o.parent=parent
    return o
def base(a,b,haut=(0,0,1)):
    z=(V(b)-V(a)).normalized(); h=V(haut)
    if abs(z.dot(h.normalized()))>.98: h=V((0,1,0))
    x=h.cross(z).normalized(); y=z.cross(x); return Matrix((x,y,z)).transposed(), (V(b)-V(a)).length
def tube(nom,a,b,l,h,m,parent=None,biseau=.006,haut=(0,0,1),bouts=None):
    """tube rectangulaire de a à b : l = largeur, h = hauteur"""
    R,L=base(a,b,haut); bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1); me=bpy.data.meshes.new(nom); T=Matrix.Translation((V(a)+V(b))/2)@R.to_4x4()@Matrix.Diagonal((l,h,L,1)); bm.transform(T); bm.to_mesh(me); bm.free()
    o=obj(nom,me,m,parent,biseau=biseau)
    if bouts:
        u=(V(b)-V(a)).normalized()
        for P,d in ((V(a),-1),(V(b),1)): tube(nom+"_bout",P-u*d*.004,P+u*d*.022,l+.008,h+.008,bouts,parent,biseau=.005,haut=haut)
    return o
def tourne(nom,a,b,profil,m,parent=None,n=64,biseau=0):
    """solide de révolution autour de a->b ; profil = [(position le long de l'axe en m, rayon)]"""
    R,L=base(a,b); bm=bmesh.new(); an=[]
    for z,r in profil:
        an.append([bm.verts.new(V(a)+R@V((math.cos(2*math.pi*i/n)*r,math.sin(2*math.pi*i/n)*r,z))) for i in range(n)])
    for A,B in zip(an,an[1:]):
        for i in range(n): bm.faces.new((A[i],A[(i+1)%n],B[(i+1)%n],B[i]))
    bm.faces.new(list(reversed(an[0]))); bm.faces.new(an[-1]); bm.normal_update(); me=bpy.data.meshes.new(nom); bm.to_mesh(me); bm.free()
    return obj(nom,me,m,parent,biseau=biseau,seg=2)
def rond(nom,a,b,r,m,parent=None,biseau=.003,n=40):
    L=(V(b)-V(a)).length; return tourne(nom,a,b,[(0,r),(L,r)],m,parent,n,biseau)
def poignee(nom,a,b,r,m,parent=None,anneaux=16):
    """manchon de caoutchouc avec stries et bourrelets"""
    L=(V(b)-V(a)).length; p=[(0,r+.004),(.006,r+.005),(.010,r+.001)]
    for i in range(anneaux):
        z=.012+(L-.024)*i/anneaux; w=(L-.024)/anneaux; p+=[(z+w*.15,r+.0014),(z+w*.65,r+.0014),(z+w*.75,r),(z+w*.95,r)]
    p+=[(L-.010,r+.001),(L-.006,r+.005),(L,r+.004)]; return tourne(nom,a,b,p,m,parent,40)
def disque(nom,a,u,ray,ep,m,moyeu,parent=None):
    """disque de fonte caoutchoutée : jante, creux, moyeu"""
    a=V(a); u=V(u).normalized(); e=ep; p=[(0,.026),(0,.060),(e*.10,.066),(e*.22,.072),(e*.22,ray*.74),(e*.02,ray*.80),(0,ray*.96),(e*.12,ray),(e*.88,ray),(e,ray*.96),(e*.98,ray*.80),(e*.78,ray*.74),(e*.78,.072),(e*.90,.066),(e,.060),(e,.026)]
    o=tourne(nom,a,a+u*e,p,m,parent,96); tourne(nom+"_moyeu",a-u*.001,a+u*(e+.001),[(0,.0255),(0,.036),(e+.002,.036),(e+.002,.0255)],moyeu,parent,48); return o
def plaque(nom,centre,l,L,ep,R,m,parent=None,stries=True,ms=None):
    bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1); me=bpy.data.meshes.new(nom); T=Matrix.Translation(V(centre))@R.to_4x4()@Matrix.Diagonal((l,L,ep,1)); bm.transform(T); bm.to_mesh(me); bm.free(); o=obj(nom,me,m,parent,biseau=.004)
    if stries:
        k=int(L/.026)
        for i in range(k):
            y=-L/2+.02+(L-.04)*i/(k-1); c=V(centre)+R@V((0,y,ep/2)); tube(nom+"_strie",c-R@V((l*.42,0,0)),c+R@V((l*.42,0,0)),.004,.004,ms or m,parent,biseau=0)
    return o
def boulon(nom,p,u,r,m,parent=None):
    u=V(u).normalized(); return tourne(nom,V(p),V(p)+u*.010,[(0,r*1.5),(.003,r*1.5),(.0031,r),(.010,r)],m,parent,6)
def spl(P,n):
    P=[V(p) for p in P]
    if len(P)==2: return [P[0].lerp(P[1],i/(n-1)) for i in range(n)]
    P=[2*P[0]-P[1]]+P+[2*P[-1]-P[-2]]; k=len(P)-3; o=[]
    for j in range(n):
        t=k*j/(n-1); i=min(int(t),k-1); u=t-i; a,b,c,d=P[i:i+4]; o.append(.5*((2*b)+(-a+c)*u+(2*a-5*b+4*c-d)*u*u+(-a+3*b-3*c+d)*u**3))
    return o
def ovale(l,h,n=36,r=None):
    """section : rectangle l x h aux coins arrondis de rayon r (par défaut un vrai ovale)"""
    r=min(l,h)/2*.999 if r is None else r; o=[]
    for i in range(n):
        a=2*math.pi*(i+.5)/n; cx=(l/2-r)*(1 if math.cos(a)>0 else -1); cy=(h/2-r)*(1 if math.sin(a)>0 else -1); o.append((cx+r*math.cos(a),cy+r*math.sin(a)))
    return o
def balaye(nom,pts,l,h,m,parent=None,haut=(0,0,1),r=None,n=48,ns=40,bouts=None):
    """tube cintré : la section l x h suit la courbe"""
    C=spl(pts,n); sec=ovale(l,h,ns,r); bm=bmesh.new(); an=[]
    for i,p in enumerate(C):
        z=(C[min(i+1,n-1)]-C[max(i-1,0)]).normalized(); H=V(haut); x=H.cross(z); x=x.normalized() if x.length>1e-4 else V((1,0,0)); y=z.cross(x); an.append([bm.verts.new(p+x*a+y*b) for a,b in sec])
    for A,B in zip(an,an[1:]):
        for i in range(ns): bm.faces.new((A[i],A[(i+1)%ns],B[(i+1)%ns],B[i]))
    bm.faces.new(list(reversed(an[0]))); bm.faces.new(an[-1]); bm.normal_update(); me=bpy.data.meshes.new(nom); bm.to_mesh(me); bm.free(); o=obj(nom,me,m,parent,biseau=min(l,h)*.12,seg=3)
    if bouts:
        for a,b in ((C[0],C[1]),(C[-1],C[-2])):
            u=(a-b).normalized(); balaye(nom+"_bout",[a-u*.030,a+u*.006],l+.006,h+.006,bouts,parent,haut,r=None if r is None else r+.003,n=2,ns=ns)
    return o
def tole(nom,contour,ep,m,parent=None,biseau=.003):
    """plaque découpée : contour 3D plan, épaisseur ep (centrée)"""
    P=[V(p) for p in contour]; nn=V((0,0,0))
    for a,b in zip(P,P[1:]+P[:1]): nn+=V(((a.y-b.y)*(a.z+b.z),(a.z-b.z)*(a.x+b.x),(a.x-b.x)*(a.y+b.y)))
    nn.normalize(); bm=bmesh.new(); A=[bm.verts.new(p-nn*ep/2) for p in P]; B=[bm.verts.new(p+nn*ep/2) for p in P]; bm.faces.new(list(reversed(A))); bm.faces.new(B)
    for i in range(len(P)): j=(i+1)%len(P); bm.faces.new((A[i],A[j],B[j],B[i]))
    bm.normal_update(); me=bpy.data.meshes.new(nom); bm.to_mesh(me); bm.free(); return obj(nom,me,m,parent,biseau=biseau,seg=2)
def coins(P,r,n=5):
    """arrondit les coins d'un contour 3D"""
    P=[V(p) for p in P]; o=[]
    for i,p in enumerate(P):
        a=(P[i-1]-p); b=(P[(i+1)%len(P)]-p); ra=min(r,a.length*.45,b.length*.45); A=p+a.normalized()*ra; B=p+b.normalized()*ra
        for k in range(n): t=k/(n-1); o.append(A*(1-t)**2+p*2*t*(1-t)+B*t*t)
    return o
