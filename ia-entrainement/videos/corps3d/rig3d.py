"""Pose exacte du corps : bassin, dos, puis bras et jambes par calcul inverse (pieds et mains tombent pile), doigts fermés sur le tube.
Repère Blender : +x = gauche du personnage, -y = devant, +z = haut."""
import math, numpy as np
from mathutils import Vector as V, Matrix, Quaternion
def rep(a,h):
    a=V(a).normalized(); h=V(h); h=(h-a*h.dot(a)).normalized(); c=a.cross(h); m=Matrix((a,h,c)).transposed(); return m
def R4(m,p): r=m.to_4x4(); r.translation=p; return r
def rotx(a): return Matrix.Rotation(a,3,"X")
DOIGTS={2:"metacarpal1",3:"metacarpal2",4:"metacarpal3",5:"metacarpal4"}
# part de la rotation d'un os sur lui-même que prennent ses deux moitiés (haut, bas) ; le deltoïde se tord, le biceps et le triceps tournent avec l'os
KS={"upperarm":(.22,.92),"upperleg":(.12,.55)}
class Rig:
    def __init__(s,arm):
        s.a=arm; s.B=arm.data.bones; s.rest={b.name:b.matrix_local.copy() for b in s.B}; s.par={b.name:(b.parent.name if b.parent else None) for b in s.B}
        s.rel={n:(s.rest[p].inverted()@s.rest[n] if p else s.rest[n].copy()) for n,p in s.par.items()}
        s.ordre=[]; 
        def f(b): s.ordre.append(b.name); [f(c) for c in b.children]
        [f(b) for b in s.B if not b.parent]
        s.t={n:s.rest[n].translation.copy() for n in s.rest}; s.prises={}
        s.mil=(s.t["upperleg01.L"]+s.t["upperleg01.R"])/2
        s.neuf()
    def neuf(s): s.M={}
    def porte(s,n): p=s.par[n]; return (s.M[p]@s.rel[n]) if p else s.rel[n].copy()
    def suit(s,*noms):
        for n in noms: s.M[n]=s.porte(n)
    def met(s,n,R):
        """oriente l'os n : R = rotation appliquée à son orientation de repos, tête portée par le parent"""
        c=s.porte(n); s.M[n]=R4(R@s.rest[n].to_3x3(),c.translation)
    def tourne(s,n,R):
        c=s.porte(n); s.M[n]=R4(R@c.to_3x3(),c.translation)
    # --- tronc
    def tronc(s,bassin,incl,dos=(0,0,0,0,0),cou=0,tete=0,roulis=0,lacet=0):
        """incl = inclinaison du bassin vers l'avant (rad) ; dos = flexion ajoutée à chaque étage (rad, + = vers l'avant)"""
        R=Matrix.Rotation(lacet,3,"Z")@Matrix.Rotation(roulis,3,"Y")@rotx(incl); s.Rb=R
        s.M["root"]=Matrix.Translation(V(bassin))@R.to_4x4()@Matrix.Translation(-s.mil)@s.rest["root"]
        lat=R@V((1,0,0))
        for n,a in zip(("spine05","spine04","spine03","spine02","spine01"),dos): s.tourne(n,Matrix.Rotation(a,3,lat))
        for n in ("neck01","neck02","neck03"): s.tourne(n,Matrix.Rotation(cou/3,3,lat))
        s.tourne("head",Matrix.Rotation(tete,3,lat)); s.lat=lat
        s.Rt=(s.M["spine01"].to_3x3()@s.rest["spine01"].to_3x3().inverted())
    def tronc_vers(s,bassin,Rp,Rc,part=(.20,.42,.64,.84,1.),cou=0,tete=0):
        """le bassin (Rp) et la poitrine (Rc) orientés chacun de leur côté : la colonne se tord et s'enroule entre les deux, étage par étage"""
        s.Rb=Rp=Rp.copy(); s.M["root"]=Matrix.Translation(V(bassin))@Rp.to_4x4()@Matrix.Translation(-s.mil)@s.rest["root"]; q=(Rp.inverted()@Rc).to_quaternion(); u=Quaternion((1,0,0,0))
        for n,k in zip(("spine05","spine04","spine03","spine02","spine01"),part): s.met(n,Rp@u.slerp(q,k).to_matrix())
        lat=Rc@V((1,0,0))
        for n in ("neck01","neck02","neck03"): s.tourne(n,Matrix.Rotation(cou/3,3,lat))
        s.tourne("head",Matrix.Rotation(tete,3,lat)); s.lat=Rp@V((1,0,0)); s.Rt=(s.M["spine01"].to_3x3()@s.rest["spine01"].to_3x3().inverted())
    def epaule(s,c,avant=0,haut=0):
        """clavicule + acromion : avant = protraction, haut = élévation (rad)"""
        g=1 if c=="L" else -1; T=s.Rt; up=T@V((0,0,1)); fr=T@V((0,-1,0))
        s.tourne("clavicle."+c,Matrix.Rotation(-g*avant*.6,3,up)@Matrix.Rotation(-g*haut*.6,3,T@V((0,1,0))))
        s.tourne("shoulder01."+c,Matrix.Rotation(-g*avant*.4,3,up)@Matrix.Rotation(-g*haut*.4,3,T@V((0,1,0))))
    # --- membre à deux segments
    def _coude(s,A,C,La,Lb,pole):
        d=(C-A); D=d.length; D2=min(D,(La+Lb)*.9995); u=d.normalized(); x=(La*La-Lb*Lb+D2*D2)/(2*D2); h=math.sqrt(max(La*La-x*x,0)); p=V(pole); p=(p-u*p.dot(u)).normalized()
        return A+u*x+p*h, A+u*D2, D-D2
    def jambe(s,c,cheville,Rpied,genou):
        s.suit("pelvis."+c); A=s.porte("upperleg01."+c).translation; t=s.t
        a0=t["lowerleg01."+c]-t["upperleg01."+c]; f0=t["foot."+c]-t["lowerleg01."+c]; x0=V((1,0,0))
        K,C,e=s._coude(A,V(cheville),a0.length,f0.length,genou); a1=K-A; f1=C-K; h1=a1.cross(f1)
        if h1.length<1e-5 or h1.dot(s.lat)<0: h1=s.lat
        s._reparti("upperleg",c,rep(a1,h1)@rep(a0,x0).inverted(),a0,a1)
        s.met("lowerleg01."+c,rep(f1,h1)@rep(f0,x0).inverted()); s.suit("lowerleg02."+c)
        s.met("foot."+c,Rpied); return K,C,e
    def main0(s,c):
        t=s.t; i=t["finger2-1."+c]; o=t["finger5-1."+c]; m=(t["finger3-1."+c]+t["finger4-1."+c])/2; w=t["wrist."+c]; l=(o-i).normalized(); d=m-w; d=(d-l*d.dot(l)).normalized(); n=(l.cross(d) if c=="L" else d.cross(l)).normalized()
        return w,(i+o)/2,d,l,n
    def _neutre(s,seg,c,P,a0,u):
        """l'os tourné vers u sans se tordre. Le bras passe par le milieu de son champ (devant et de côté, à l'horizontale) : bras en l'air le biceps regarde la tête, bras en bas il regarde devant"""
        ap=(P@a0).normalized()
        if seg=="upperleg": return ap.rotation_difference(u).to_matrix()@P
        m=P@V((.707 if c=="L" else -.707,-.707,0)); return m.rotation_difference(u).to_matrix()@ap.rotation_difference(m).to_matrix()@P
    def biceps(s,c,u):
        """de quel côté regarde le biceps quand le bras, tourné vers u, ne se tord pas"""
        t=s.t; n="upperarm01."+c; a0=t["lowerarm01."+c]-t[n]; f0=t["wrist."+c]-t["lowerarm01."+c]; P=s.porte(n).to_3x3()@s.rest[n].to_3x3().inverted(); u=V(u).normalized(); k=a0.normalized(); b=(f0-k*f0.dot(k)).normalized(); return s._neutre("upperarm",c,P,a0,u)@b
    def _reparti(s,seg,c,R,a0,a1):
        """le muscle reste accroché en haut : l'os du haut suit la direction, sa rotation sur lui-même se fait surtout vers le bas du segment"""
        n1,n2=seg+"01."+c,seg+"02."+c; P=s.porte(n1).to_3x3()@s.rest[n1].to_3x3().inverted(); u=V(a1).normalized(); Rs=s._neutre(seg,c,P,a0,u); K1,K2=KS[seg]
        q=(R@Rs.inverted()).to_quaternion(); t=2*math.atan2(V((q.x,q.y,q.z)).dot(u),q.w); t=(t+math.pi)%(2*math.pi)-math.pi; s.tw=getattr(s,"tw",{}); s.tw[seg+"."+c]=t
        s.met(n1,Matrix.Rotation(t*K1,3,u)@Rs); s.met(n2,Matrix.Rotation(t*K2,3,u)@Rs)
    def bras(s,c,centre,axe,vers,coude,r=.016,recul=.013,paume=.017,torsion=.6,libre=False):
        """centre = milieu de la prise sur l'axe du tube ; axe = direction index->auriculaire ; vers = direction poignet->doigts"""
        w,k,d0,l0,n0=s.main0(c); l1=V(axe).normalized(); d1=V(vers); d1=(d1-l1*d1.dot(l1)).normalized(); n1=l1.cross(d1) if c=="L" else d1.cross(l1)
        H0=Matrix((d0,l0,n0)).transposed(); H1=Matrix((d1,l1,n1)).transposed(); Rm=H1@H0.inverted()
        off=V(((k-w).dot(d0)-recul,(k-w).dot(l0),(k-w).dot(n0)+paume+r)); W=V(centre)-H1@off
        A=s.porte("upperarm01."+c).translation; t=s.t; a0=t["lowerarm01."+c]-t["upperarm01."+c]; f0=t["wrist."+c]-t["lowerarm01."+c]; h0=a0.cross(f0)
        E,C,e=s._coude(A,W,a0.length,f0.length,coude); a1=E-A; f1=C-E; h1=a1.cross(f1)
        if h1.length<1e-4: h1=a1.cross(V(coude))
        s._reparti("upperarm",c,rep(a1,h1)@rep(a0,h0).inverted(),a0,a1)
        Rf=rep(f1,h1)@rep(f0,h0).inverted(); s.met("lowerarm01."+c,Rf)
        # torsion de l'avant-bras vers la main
        u=f1.normalized(); q=(Rm@Rf.inverted()).to_quaternion(); tw=2*math.atan2(V((q.x,q.y,q.z)).dot(u),q.w); tw=(tw+math.pi)%(2*math.pi)-math.pi
        s.tors=getattr(s,"tors",{}); s.tors[c]=math.degrees(tw); s.plie=getattr(s,"plie",{}); s.plie[c]=math.degrees((Rm@d0).angle(u))
        s.met("lowerarm01."+c,Matrix.Rotation(tw*.3,3,u)@Rf); s.met("lowerarm02."+c,Matrix.Rotation(tw*torsion,3,u)@Rf)
        s.met("wrist."+c,Rm)
        for i in range(1,5): s.suit(f"metacarpal{i}.{c}")
        if not libre: s._ferme(c,H0,H1,V(centre),r)
        return E,C,e
    def prise(s,c,axe,vers,r,recul=.013,paume=.017):
        """du poignet au centre de la prise"""
        w,k,d0,l0,n0=s.main0(c); l1=V(axe).normalized(); d1=V(vers); d1=(d1-l1*d1.dot(l1)).normalized(); n1=l1.cross(d1) if c=="L" else d1.cross(l1)
        return d1*((k-w).dot(d0)-recul)+l1*(k-w).dot(l0)+n1*((k-w).dot(n0)+paume+r)
    def longs(s,c): t=s.t; return (t["lowerarm01."+c]-t["upperarm01."+c]).length,(t["wrist."+c]-t["lowerarm01."+c]).length
    def bras_dir(s,c,u,f,axe,vers=None,r=.016,**k):
        """bras donné par ses directions : u = épaule->coude, f = coude->poignet, axe = index->auriculaire ; la main prolonge l'avant-bras (ou suit vers)"""
        A=s.porte("upperarm01."+c).translation; La,Lf=s.longs(c); u,f=V(u).normalized(),V(f).normalized(); E=A+u*La; W=E+f*Lf; v=f if vers is None else vers; G=W+s.prise(c,axe,v,r); p=E-(A+W)/2
        return s.bras(c,G,axe,v,p if p.length>.004 else u.cross(V((1,0,0))),r=r,**k)+(G,)
    def _ferme(s,c,H0,H1,G,r,ep=.0085):
        d0,l0,n0=[H0.col[i] for i in range(3)]; d1,l1,n1=[H1.col[i] for i in range(3)]; g=1 if c=="L" else -1; MAXI=(math.radians(95),math.radians(112),math.radians(80))
        for f in range(2,6):
            L=[s.B[f"finger{f}-{k}.{c}"].length for k in (1,2,3)]; e=ep*(.86 if f==5 else 1); prec=0.
            for k in (1,2,3):
                n=f"finger{f}-{k}.{c}"; P=s.porte(n).translation-G; x,y=P.dot(d1),P.dot(n1); D=math.hypot(x,y); R=r+e
                ang=math.atan2(-y,-x)-math.asin(min(1,R/max(D,1e-6))); ang=(ang+math.pi*2)%(2*math.pi)
                if ang>math.radians(330): ang-=2*math.pi
                ang=min(max(ang,prec),prec+MAXI[k-1]); prec=ang
                f0=(s.B[n].tail_local-s.B[n].head_local).normalized(); f1=d1*math.cos(ang)+n1*math.sin(ang); s.met(n,rep(f1,l1*g)@rep(f0,l0*g).inverted())
        # pouce : passe de l'autre côté du tube et se pose sur l'index
        cle=(c,round(r,4))
        if cle not in s.prises: s.prises[cle]=s._pouce(c,H1,G,r)
        for k,(a,b,z,ha,hb,hz) in zip((1,2,3),s.prises[cle]):
            n=f"finger1-{k}.{c}"; f0=(s.B[n].tail_local-s.B[n].head_local).normalized(); h0=s.rest[n].to_3x3().col[0]
            s.met(n,rep(d1*a+l1*b+n1*z,d1*ha+l1*hb+n1*hz)@rep(f0,h0).inverted())
    def _pouce(s,c,H1,G,r):
        T=H1.to_3x3().inverted(); P0=np.array(T@(s.porte(f"finger1-1.{c}").translation-G)); L=[s.B[f"finger1-{k}.{c}"].length for k in (1,2,3)]
        seg=[]  # phalanges de l'index et du majeur, à ne pas traverser
        for f in (2,3):
            for k in (1,2,3): m=s.M[f"finger{f}-{k}.{c}"]; a=T@(m.translation-G); b=a+T@(m.to_3x3().col[1]*s.B[f"finger{f}-{k}.{c}"].length); seg.append((np.array(a),np.array(b)))
        idx=np.array(T@(s.M[f"finger2-2.{c}"].translation-G)); but=np.array([.004,idx[1]+.010,r+.0165+.010])
        def pts(v):
            p=P0.copy(); o=[]; D=[]
            for k in range(3):
                t,f=v[2*k],v[2*k+1]; u=np.array([math.cos(t)*math.cos(f),math.sin(f),math.sin(t)*math.cos(f)]); D.append(u); o+= [p+u*L[k]*q for q in (.35,.7,1.)]; p=p+u*L[k]
            return np.array(o),p,D
        def dseg(p,a,b): ab=b-a; t=np.clip((p-a)@ab/(ab@ab),0,1); return np.linalg.norm(p-(a+np.outer(t,ab)),axis=1)
        def cout(v):
            o,p,D=pts(v); e=((p-but)**2).sum()*4e4; db=np.hypot(o[:,0],o[:,2]); e+=(np.clip(r+.0095-db,0,None)**2).sum()*2e5
            for a,b in seg: e+=(np.clip(.0170-dseg(o[3:],a,b),0,None)**2).sum()*8e4
            for i in range(2): e+=max(0,.62-D[i]@D[i+1])**2*14+ (1-D[i]@D[i+1])*.10
            return e
        rng=np.random.default_rng(3); best=(1e9,None)
        for z in range(24):
            v=np.array([rng.uniform(.5,2.0),rng.uniform(-.7,.3),rng.uniform(.3,1.9),rng.uniform(-.5,.5),rng.uniform(-.8,1.2),rng.uniform(-.2,.9)]); e=cout(v); p=.35
            for i in range(420):
                w=v+rng.normal(size=6)*p; q=cout(w)
                if q<e: v,e=w,q; p*=1.12
                else: p=max(p*.965,1e-3)
            if e<best[0]: best=(e,v)
        o,p,D=pts(best[1]); h=np.cross(D[0],D[2]); 
        if np.linalg.norm(h)<1e-3: h=np.array([0,1.,0])
        s.cout_pouce=best[0]; ref=s.rest[f"finger1-1.{c}"].to_3x3().col[0]
        H0inv=Matrix((s.main0(c)[2],s.main0(c)[3],s.main0(c)[4])); hh=H0inv@ref; hh=np.array(hh)
        return [(*D[k],*hh) for k in range(3)]
    def pose(s):
        """écrit la pose dans l'armature"""
        for n in s.ordre:
            if n not in s.M: s.M[n]=s.porte(n)
            s.a.pose.bones[n].matrix_basis=s.porte(n).inverted()@s.M[n]
    def ou(s,n): return s.M[n].translation.copy()
