"""Les exercices en 3D : où est le corps, où sont les mains, quel matériel. q va de 0 (départ) à 1 (fin de l'effort)."""
import math, bpy
from mathutils import Vector as V, Matrix
import mat3d as M, salle3d as S
from kit3d import *
D=math.radians; EXOS={}
def exo(nom,i):
    def f(c): c.nom,c.id=nom,i; EXOS[nom]=c; return c
    return f
def mel(a,b,q): return a+(b-a)*q
def dire(ang,x=0.):
    """direction dans le plan de profil : 0 = vers le bas, 90 = devant, 180 = en haut"""
    a=D(ang); k=math.sqrt(max(0.,1-x*x)); return V((x,-math.sin(a)*k,-math.cos(a)*k))
def tour_(v,axe,ang): return Matrix.Rotation(ang,3,V(axe))@V(v)
def slerp(a,b,q):
    a,b=V(a).normalized(),V(b).normalized(); o=a.angle(b); return a if o<1e-4 else (a*math.sin((1-q)*o)+b*math.sin(q*o))/math.sin(o)
class Exo:
    fort=(); aide=(); cote=None; vue=(48,6,6.,(0,-.25,1.),62); taille=(760,900); t=None
    def mat(s): pass
    def place(s,d,q): pass
    def poser(s,q):
        r=s.r
        if not hasattr(s,"d0"): s.d0=s.corps(0.); s.L0=s.longueurs(s.d0)
        d=s.corps(q); r.pose(); s.place(d,q); return d
    def longueurs(s,d): return None
    def debout(s,q,incl=4.,fl=.022,ecart=.150,y=.0,pas=(0.,0.),ouvre=10.,dos=(0,0,0,0,0),cou=0.,tete=0.,x=0.,lacet=0.,talon=(0.,0.),z=0.):
        """debout ; pas = pied gauche, pied droit vers l'avant (m) ; talon = talon levé (deg)"""
        r=s.r; r.neuf(); r.tronc((x,y,.977-fl),D(incl),dos=[D(a) for a in dos],cou=D(cou),tete=D(tete),lacet=D(lacet)); d={}
        for c,g,p,ta in (("L",1,pas[0],talon[0]),("R",-1,pas[1],talon[1])):
            a=D(ta); R=Matrix.Rotation(D(g*ouvre),3,"Z")@Matrix.Rotation(a,3,"X"); f=R@V((0,-.128,-.060)); an=V((x+g*ecart,-.012-p,.076+z)); an=an+Matrix.Rotation(D(g*ouvre),3,"Z")@V((0,-.128,-.060))-f; d["g"+c]=s.r.jambe(c,an,R,(g*.18,-1,.05))
        return d
    def epaules(s,avant,haut,c="LR"):
        for k in c: s.r.epaule(k,avant=D(avant),haut=D(haut))
    def pend(s,c,g):
        """bras relâché le long du corps, main ouverte"""
        s.r.epaule(c,avant=D(2),haut=D(-2)); return s.r.bras_dir(c,(g*.17,.04,-.98),(g*.02,-.20,-.98),(0,.97,-.16),libre=True)
# ------------------------------------------------------------------ poulies
@exo("curl-corde","e295")
class CurlCorde(Exo):
    fort=("biceps","brachial"); aide=("long_sup","flechisseurs","extenseurs"); vue=(-66,5,6.7,(0,-.40,1.045),90)
    def mat(s): s.to=Tour(0,-.90,0,.18,cote=-1); s.ac=Corde()
    def corps(s,q):
        d=s.debout(q,incl=mel(5,3,q),y=.02,dos=(0,0,1,1,1),cou=mel(4,1,q),ecart=.155); s.epaules(mel(6,2,q),mel(-2,-3,q)); d["G"],d["N"]={},{}
        for c,g in (("L",1),("R",-1)):
            u=dire(mel(3,13,q),g*.12); f=dire(mel(24,139,q),-g*mel(.20,.27,q)); l=X.cross(f).normalized(); de=D(mel(20,2,q)); ax=(l*math.cos(de)+f*math.sin(de)).normalized(); E,W,e,G=s.r.bras_dir(c,u,f,ax,r=.0150); d["b"+c]=(E,W,e); d["G"][c]=G; d["N"][c]=-ax
        return d
    def longueurs(s,d): return s.ac.longueur(s.to,d["G"],d["N"])
    def place(s,d,q): s.ac.pose(s.to,d["G"],d["N"],s.L0)
@exo("pousse-corde","e69")
class PousseCorde(CurlCorde):
    fort=("triceps",); aide=(); vue=(-99,5,6.7,(0,-.40,1.045),90)
    def mat(s): s.to=Tour(0,-.86,0,2.00,cote=-1); s.ac=Corde()
    def corps(s,q):
        d=s.debout(q,incl=mel(8,9,q),y=.055,fl=.028,dos=(0,0,1,1,2),cou=-4,tete=-3,ecart=.150); s.epaules(mel(2,-2,q),mel(0,-6,q)); d["G"],d["N"]={},{}
        for c,g in (("L",1),("R",-1)):
            u=dire(mel(10,13,q),g*.07); f=dire(mel(114,25,q),-g*mel(.20,.10,q)); l=X.cross(f).normalized(); de=D(mel(4,20,q)); ax=(l*math.cos(de)+f*math.sin(de)).normalized(); ax=tour_(ax,f,-g*D(mel(0,24,q))); E,W,e,G=s.r.bras_dir(c,u,f,ax,r=.0150); d["b"+c]=(E,W,e); d["G"][c]=G; d["N"][c]=ax
        return d
@exo("nuque-corde","e306")
class NuqueCorde(CurlCorde):
    fort=("triceps",); aide=(); vue=(70,5,7.2,(0,.36,1.09),90)
    def mat(s): s.to=Tour(0,1.36,math.pi,.30,cote=-1); s.ac=Corde()
    def corps(s,q):
        d=s.debout(q,incl=mel(9,8,q),y=-.02,fl=.040,pas=(.24,-.26),talon=(0,28),dos=(0,-1,-1,-1,-1),cou=mel(8,4,q),tete=4,ecart=.115,ouvre=6); s.epaules(mel(-2,0,q),mel(26,32,q)); d["G"],d["N"]={},{}
        for c,g in (("L",1),("R",-1)):
            b=mel(152,170,q); u=dire(b,g*mel(.10,.02,q)); w=X.cross(u).normalized()*-1; al=D(mel(122,9,q)); f=(u*math.cos(al)+w*math.sin(al)+V((-g*mel(.18,.24,q),0,0))).normalized(); l=X.cross(f).normalized(); de=D(mel(6,22,q)); ax=(l*math.cos(de)+f*math.sin(de)).normalized(); E,W,e,G=s.r.bras_dir(c,u,f,ax,r=.0150); d["b"+c]=(E,W,e); d["G"][c]=G; d["N"][c]=ax
        return d
@exo("ecarte-poulie","sw-ecarte-couche-a-la-poulie-basse-haute")
class EcartePoulie(Exo):
    fort=("pectoral",); aide=("deltoide_avant",); vue=(-24,6,8.3,(0,.0,1.03),85); taille=(1080,900); XT=1.38; YT=.16
    def mat(s):
        s.to={"L":Tour(s.XT,s.YT,math.pi/2,.18,cote=-1),"R":Tour(-s.XT,s.YT,-math.pi/2,.18,cote=1)}; s.ac={c:Etrier() for c in "LR"}; poutre(-s.XT-.05,s.XT+.05,s.YT,2.085)
    def corps(s,q):
        d=s.debout(q,incl=mel(6,8,q),y=.0,fl=.045,pas=(.20,-.27),talon=(0,30),dos=(0,-1,-1,mel(-1,1,q),mel(-1,1,q)),cou=mel(-2,-4,q),ecart=.11,ouvre=6); s.epaules(mel(-14,24,q),mel(-3,1,q)); d["G"],d["N"]={},{}
        for c,g in (("L",1),("R",-1)):
            A=s.r.porte("upperarm01."+c).translation; a=slerp((g*.66,.10,-.74),(-g*.30,-.95,-.02),q); G=A+a*mel(.600,.592,q); pole=V((g*mel(.30,.85,q),mel(.95,.25,q),mel(-.10,-.50,q))); cab=(s.to[c].geo(G)[1]-G).normalized(); ax=perp(slerp((-g*.80,-.30,-.52),(-g*.80,-.10,-.60),q),cab); v=a
            for k in range(4): E,W,e=s.r.bras(c,G,ax,v,pole,r=.0172); v=(W-E).normalized()
            d["b"+c]=(E,W,e); d["G"][c]=G; d["N"][c]=ax
        return d
    def longueurs(s,d): return {c:s.ac[c].longueur(s.to[c],d["G"][c],d["N"][c]) for c in d["G"]}
    def place(s,d,q): [s.ac[c].pose(s.to[c],d["G"][c],d["N"][c],s.L0[c]) for c in d["G"]]
@exo("rotation-basse","sw-rotation-externe-de-l-epaule-a-la-poulie")
class RotationBasse(EcartePoulie):
    fort=("infra","grand_rond"); aide=("deltoide_arriere",); cote="R"; vue=(208,6,6.9,(.34,0,1.045),85); taille=(860,900)
    def mat(s): s.to={"R":Tour(1.16,-.24,math.pi/2,1.075,cote=1)}; s.ac={"R":Etrier()}
    def corps(s,q):
        d=s.debout(q,incl=3,y=.0,dos=(0,0,0,0,0),cou=2,ecart=.165); d["G"],d["N"]={},{}; d["bL"]=s.pend("L",1)[:3]; s.r.epaule("R",avant=D(mel(9,-13,q)),haut=D(-4)); p=D(mel(-58,44,q)); u=V((-.13,-.03,-.99)); f=V((-math.sin(p),-math.cos(p),.03)); E,W,e,G=s.r.bras_dir("R",u,f,(0,0,-1),r=.0172); d["bR"]=(E,W,e); d["G"]["R"]=G; d["N"]["R"]=V((0,0,-1)); return d
@exo("rotation-haute","e1268")
class RotationHaute(EcartePoulie):
    fort=("infra","grand_rond"); aide=("deltoide_arriere","deltoide_milieu"); cote="R"; vue=(222,7,6.9,(-.10,-.36,1.075),85)
    taille=(860,900)
    def mat(s): s.to={"R":Tour(-.462,-1.28,0,1.02,cote=-1)}; s.ac={"R":Etrier()}
    def corps(s,q):
        d=s.debout(q,incl=3,y=.0,cou=2,ecart=.150,pas=(.10,-.10)); d["G"],d["N"]={},{}; d["bL"]=s.pend("L",1)[:3]; s.r.epaule("R",avant=D(mel(6,-10,q)),haut=D(12)); u=V((-.985,-.13,.03)).normalized(); p=D(mel(-12,86,q)); f=perp(V((0,-math.cos(p),math.sin(p))),u); E,W,e,G=s.r.bras_dir("R",u,f,u,r=.0172); d["bR"]=(E,W,e); d["G"]["R"]=G; d["N"]["R"]=u; return d
# ------------------------------------------------------------------ haltères
class Couche(Exo):
    fort=("pectoral",); aide=("deltoide_avant","triceps")
    def place(s,d,q): [s.ha[c].pose(d["G"][c],d["N"][c],Z) for c in d["G"]]
@exo("developpe-couche","e4")
class DeveloppeCouche(Couche):
    vue=(-128,22,5.6,(0,.10,.62),62); taille=(1000,900); H=.445
    def mat(s): banc_plat(-.16,.98,s.H); s.ha={c:Haltere() for c in "LR"}
    def corps(s,q):
        r=s.r; r.neuf(); r.tronc((0,.0,s.H+.090),D(-91),dos=[D(a) for a in (-4,-4,-3,1,4)],cou=D(6),tete=D(4)); d={"G":{},"N":{}}; s.epaules(mel(-20,-10,q),mel(-6,-5,q))
        for c,g in (("L",1),("R",-1)): d["g"+c]=r.jambe(c,(g*.255,-.400,.076),Matrix.Rotation(D(g*16),3,"Z"),(g*.35,-1,.9))
        for c,g in (("L",1),("R",-1)):
            u=slerp((g*.80,-.42,-.40),(g*.10,-.12,.985),q); f=slerp((-g*.02,.05,1.),(-g*.13,.05,.99),q); ax=slerp((g*.93,.36,.0),(g*.985,.17,-.02),q); E,W,e,G=r.bras_dir(c,u,f,ax,r=.0158); d["b"+c]=(E,W,e); d["G"][c]=G; d["N"][c]=ax
        return d
@exo("developpe-incline","e5")
class DeveloppeIncline(Couche):
    vue=(-50,10,5.9,(0,.16,.86),62); taille=(900,900); A=D(34)
    def mat(s): banc_incline(s.A,ys=0.,h=.455); s.ha={c:Haltere() for c in "LR"}
    def corps(s,q):
        r=s.r; r.neuf(); u=V((0,math.cos(s.A),math.sin(s.A))); n=V((0,-math.sin(s.A),math.cos(s.A))); H=V((0,0,.455))+u*.105+n*.092; r.tronc(H,D(-(90-math.degrees(s.A))),dos=[D(a) for a in (-3,-3,-2,1,3)],cou=D(8),tete=D(6)); d={"G":{},"N":{}}; s.epaules(mel(-20,-9,q),mel(-6,-4,q))
        for c,g in (("L",1),("R",-1)): d["g"+c]=r.jambe(c,(g*.30,-.395,.076),Matrix.Rotation(D(g*18),3,"Z"),(g*.40,-1,.5))
        for c,g in (("L",1),("R",-1)):
            w=slerp((g*.80,-.10,-.62),(g*.10,-.16,.98),q); f=slerp((-g*.02,.0,1.),(-g*.13,.04,.99),q); ax=slerp((g*.93,.36,.0),(g*.985,.17,-.02),q); E,W,e,G=r.bras_dir(c,w,f,ax,r=.0158); d["b"+c]=(E,W,e); d["G"][c]=G; d["N"][c]=ax
        return d
# ------------------------------------------------------------------ barre de traction
class Suspendu(Exo):
    HB=2.34; xm=.45; cote=None; AXL=(1,0,0)      # AXL : axe de la prise gauche, index -> auriculaire
    def mat(s): portique(-.52,s.HB,1.30 if s.xm>.35 else 1.10)
    def accroche(s,q,y,incl,dos,cou,tete,av,ha,ouvert,plis):
        """le bassin monte jusqu'à ce que la distance épaule-main vaille 'ouvert' (part de la longueur du bras)"""
        r=s.r; z=1.2
        for k in range(12):
            r.neuf(); r.tronc((0,y,z),D(incl),dos=[D(a) for a in dos],cou=D(cou),tete=D(tete)); s.epaules(av,ha); A=r.porte("upperarm01.L").translation; La,Lf=r.longs("L"); v=(V((s.xm,0,s.HB))-A).normalized(); v=(V((s.xm,0,s.HB))-r.prise("L",s.AXL,v,.0168)-A).normalized(); W=V((s.xm,0,s.HB))-r.prise("L",s.AXL,v,.0168); w=V((W.x-A.x,W.y-A.y,0)).length; L=(La+Lf)*ouvert; z+=(W.z-math.sqrt(max(L*L-w*w,.01)))-A.z
        d={"G":{},"N":{}}
        for c,g in (("L",1),("R",-1)):
            h=r.t["upperleg01."+c]-r.mil; H=V((0,y,z))+Matrix.Rotation(D(incl),3,"X")@h; an,ge,cr=plis; T=dire(an,g*.02); K=H+T*.455; F=K+dire(ge,-g*.03)*.4515+V((0,cr*g,0)); d["g"+c]=r.jambe(c,F,Matrix.Rotation(D(ge*-1),3,"X")@Matrix.Rotation(D(42),3,"X"),(g*.12,-1,.0))
        return d
    def mains(s,d,pole):
        for c,g in (("L",1),("R",-1)):
            G=V((g*s.xm,0,s.HB)); A=s.r.porte("upperarm01."+c).translation; v=(G-A).normalized(); p=V((g*pole[0],pole[1],pole[2]))
            for k in range(4): E,W,e=s.r.bras(c,G,(g*s.AXL[0],s.AXL[1],s.AXL[2]),v,p,r=.0168); v=(W-E).normalized()
            d["b"+c]=(E,W,e); d["G"][c]=G
        return d
@exo("tractions","sw-tractions-prise-large")
class Tractions(Suspendu):
    fort=("dorsal","grand_rond"); aide=("trapeze_moyen","trapeze_bas","infra","deltoide_arriere","biceps","brachial","long_sup"); vue=(158,-2,7.6,(0,-.10,1.42),62)
    def corps(s,q): m=lambda a,b:mel(a,b,q); d=s.accroche(q,m(.03,.085),m(2,-13),(0,m(0,-1),m(0,-2),m(0,-2),m(0,-2)),m(-6,8),m(-6,2),m(6,-20),m(26,-6),m(.985,.545),(m(4,9),m(-14,-24),0)); return s.mains(d,(m(.8,.75),m(-.35,.35),m(-.5,-.75)))
@exo("retractions","sw-retractions-scapulaires-suspendues")
class Retractions(Suspendu):
    fort=("trapeze_bas","trapeze_moyen","dorsal"); aide=("grand_rond","infra","flechisseurs","cubital"); xm=.285; vue=(150,-2,7.6,(0,-.10,1.42),62)
    def corps(s,q): m=lambda a,b:mel(a,b,q); d=s.accroche(q,m(.02,.050),m(1,-10),(0,m(0,-1),m(0,-3),m(0,-3),m(0,-2)),m(4,-2),m(2,-2),m(11,-13),m(22,-9),.988,(m(10,14),m(-62,-62),.03)); return s.mains(d,(.6,-.5,-.4))
@exo("tractions-neutre","sw-traction-en-prise-neutre")
class TractionsNeutre(Suspendu):
    """tractions paumes face à face, sur deux poignées parallèles fixées à la barre"""
    fort=("dorsal","grand_rond"); aide=("trapeze_moyen","trapeze_bas","infra","deltoide_arriere","biceps","brachial","long_sup"); vue=(134,-5,7.6,(0,-.10,1.42),62); xm=.255; AXL=(0,-1,0)
    def mat(s):
        portique(-.52,s.HB,1.16,yb=-.175); m=mm()
        for g in (1,-1): x=g*s.xm; M.rond("bras_prise",(x,-.190,s.HB),(x,.098,s.HB),.0150,m["ch"],n=32); M.poignee("prise",(x,-.068,s.HB),(x,.088,s.HB),.0168,m["ca"],None,13); M.rond("embout",(x,.086,s.HB),(x,.102,s.HB),.0200,m["ch"],n=32); M.rond("soudure",(x,-.160,s.HB),(x,-.145,s.HB),.0200,m["no"],n=28)
    def corps(s,q): m=lambda a,b:mel(a,b,q); d=s.accroche(q,m(.03,.095),m(2,-12),(0,m(0,-1),m(0,-2),m(0,-2),m(0,-2)),m(-6,8),m(-6,2),m(8,-18),m(26,-6),m(.985,.500),(m(4,9),m(-14,-24),0)); return s.mains(d,(m(.45,.34),m(-.75,-.30),m(-.45,-.90)))
@exo("corde-bras-tendus","sw-tirage-a-la-corde-bras-tendus")
class CordeBrasTendus(CurlCorde):
    """tirage à la corde bras tendus : buste penché, hanches en arrière, la corde descend du haut jusqu'aux cuisses"""
    fort=("dorsal","grand_rond"); aide=("triceps_long","deltoide_arriere"); vue=(-114,7,6.9,(0,-.60,1.045),90); taille=(900,900)
    def mat(s): s.to=Tour(0,-1.48,0,2.02,cote=-1); s.ac=Corde()
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.debout(q,incl=m(55,47),y=.215,fl=.088,ecart=.145,ouvre=8,dos=(0,0,m(0,1),m(0,1),m(1,1)),cou=m(-10,-24),tete=m(-8,-16)); s.epaules(m(6,-3),m(26,-6)); d["G"],d["N"]={},{}
        for c,g in (("L",1),("R",-1)):
            b=m(112,6); u=dire(b-m(5,5),g*m(.03,.10)); f=dire(b+m(7,7),-g*m(.13,.02)); l=X.cross(f).normalized(); de=D(m(26,20)); ax=(l*math.cos(de)+f*math.sin(de)).normalized(); E,W,e,G=s.r.bras_dir(c,u,f,ax,r=.0150); d["b"+c]=(E,W,e); d["G"][c]=G; d["N"][c]=ax
        return d
