"""Machines des salles : ischios au sol et au banc, tibias, obliques, cou, vélo à bras (photos Hammer Strength, Technogym)."""
from jambes3d import *
import numpy as np
def bras_croises(s,d,serre=1.):
    """bras croisés sur la poitrine, mains à plat sur les épaules opposées ; suit le buste"""
    R=s.r.Rb; p=lambda x,n,u: s.H+R@V((x,-n,u)); v=lambda x,n,u: R@V((x,-n,u))
    for c,g,k in (("L",1,0.),("R",-1,1.)):
        s.r.epaule(c,avant=D(16),haut=D(2)); s.a_plat(d,c,p(-g*.085,.150+.030*k,.405-.050*k),v(-g*.20,-.05,-.95),v(-g*.93,.05,.34),tuple(v(1.,.55,-.9)) if g>0 else tuple(V((-1,1,1))*v(-1.,.55,-.9)),ep=0.,paume=.012)
def poings_poitrine(s,d,bras=(.26,.34,-.90),avant=(-.70,.38,.61)):
    """les deux poings l'un contre l'autre devant la poitrine, coudes près du corps ; suivent le buste"""
    R=s.r.Rb; w=lambda v,g: R@V((g*v[0],-v[1],v[2]))
    for c,g in (("L",1),("R",-1)): s.r.epaule(c,avant=D(6),haut=D(0)); o=s.r.bras_dir(c,w(bras,g),w(avant,g),w((.10,.15,-1),g),r=.011); d["b"+c]=o[:3]; d["G"][c]=o[3]
class SurCoussin:
    """la cuisse posée sur un coussin de profil donné : la hauteur du genou, chevilles fixes (chair et mousse s'écrasent de 1,6 cm)"""
    RF=[.122,.116,.119,.121,.123,.122,.119,.108,.087,.070,.058]; RT=[.055,.045,.040,.042,.030,.045]; G=np.linspace(0,1,11)
    def __init__(s,yc,a,Zt,b,n,A,N=60): t=np.linspace(0,np.pi,N); c,q=np.cos(t),np.sin(t); s.P=np.c_[yc+a*np.sign(c)*abs(c)**(2/n),Zt-b+b*abs(q)**(2/n)]; s.A=np.array(A)
    def genou(s,ph): return s.A+.4536*np.array([-math.cos(ph),math.sin(ph)])
    def enfonce(s,th,ph):
        K=s.genou(ph); u=np.array([-math.sin(th),math.cos(th)]); n=np.array([-u[1],u[0]]); q=s.P-K; r=1-q@u/.4555; d=q@n; cu=np.where((r>=0)&(r<=1)&(d>0),np.interp(r,s.G,s.RF)-d,-9)
        t=(s.A-K)/.4536; nt=np.array([t[1],-t[0]]); nt=nt if nt[1]<0 else -nt; k=q@t/.4536; e=q@nt; ti=np.where((k>=0)&(k<=1)&(e>0),np.interp(k,[0,.1,.2,.3,.6,1],s.RT)-e,-9); return max(cu.max(),ti.max(),(.0565-np.hypot(*q.T)).max())
    def pose(s,th,ecrase=.016):
        th=D(th); lo,hi=-.8,.8
        for _ in range(36):
            c=(lo+hi)/2
            if s.enfonce(th,c)>ecrase: lo=c
            else: hi=c
        return V((0,*s.genou(hi))),hi
@exo("glute-ham","e189")
class GluteHam(Corps):
    """glute ham raise : chevilles bloquées, cuisses sur le coussin bombé ; les hanches se tendent jusqu'à l'horizontale, puis les genoux se plient et redressent le corps"""
    fort=("ischios","grand_fessier"); aide=("lombaires","jumeau"); vue=(75,12,6.,(0,0,1.),80); taille=(1100,960); AN=V((.115,.42,1.030)); CO=(-.19,.165,.970,.24,2.8); TH=(84,9); HA=46
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; y0,z0=s.AN.y,s.AN.z; yc,a,Zt,b,_=s.CO; s.sc=SurCoussin(*s.CO,(y0,z0)); zb=Zt-b
        for g in (1,-1): M.tole("coussin",[V((g*.130,y,z)) for y,z in s.sc.P],.232,m["cu"],biseau=.026); M.balaye("couture",[V((g*.228,yc+(y-yc)*.985,zb+(z-zb)*.99)) for y,z in s.sc.P[2:-2]],.006,.006,ca,n=70,ns=10)
        M.tole("platine",[(-.215,yc-.155,zb-.008),(.215,yc-.155,zb-.008),(.215,yc+.155,zb-.008),(-.215,yc+.155,zb-.008)],.016,no)
        # bâti : deux montants, la poutre qui règle la distance des pieds, l'embase
        tube_([(0,yc,zb-.02),(0,yc,.06)],.080,.100,m,n=5); tube_([(0,yc-.03,zb-.085),(0,y0+.04,zb-.085),(0,y0+.17,zb-.085)],.064,.090,m,n=8); M.tube("fourreau",(0,y0-.14,zb-.085),(0,y0+.06,zb-.085),.084,.110,no,biseau=.010); S.molette((.044,y0-.05,zb-.085),(1,0,0),m)
        tube_([(0,y0+.10,.06),(0,y0+.10,zb-.06)],.072,.090,m,n=6); tube_([(0,-.66,.055),(0,-.10,.055),(0,y0+.20,.055)],.072,.088,m,n=5)
        for y,w in ((-.62,.38),(y0+.17,.35)): tube_([(-w,y,.055),(0,y,.055),(w,y,.055)],.064,.088,m,haut=(0,0,1),n=6,bouts=ca); [patin(g*(w-.04),y,m) for g in (1,-1)]
        # appui des pieds : la plaque, un rouleau sous les chevilles, un dessus
        tube_([(0,y0+.115,zb-.06),(0,y0+.120,z0-.05),(0,y0+.120,z0+.14)],.060,.070,m,n=12); M.tole("plaque",M.coins([(x,y0+.088,z) for x,z in ((-.245,z0-.285),(.245,z0-.285),(.245,z0+.085),(-.245,z0+.085))],.03),.012,m["an"],biseau=.004)
        for y,z,p in ((y0-.030,z0+.103,z0+.12),(y0-.098,z0-.094,z0-.17)): M.rond("axe_b",(-.255,y,z),(.255,y,z),.014,ch,n=24); M.tube("porte",(0,y,z),(0,y0+.115,p),.042,.042,no); [boudin((g*.030,y,z),(g*.242,y,z),.056,m) for g in (1,-1)]
        for g in (1,-1): M.balaye("poignee",[(g*.03,yc,zb-.085),(g*.20,yc-.005,zb-.090),(g*.295,yc-.050,zb-.105),(g*.308,yc-.165,zb-.150)],.034,.034,ca,n=44,ns=22); M.rond("embout",(g*.3079,yc-.1635,zb-.1494),(g*.3092,yc-.178,zb-.155),.0185,ch,n=28)
    def corps(s,q):
        e=lambda a,b:(lambda t:t*t*(3-2*t))(min(1,max(0,(q-a)/(b-a)))); t=mel(s.TH[0],s.TH[1],e(.30,1.)); h=s.HA*(1-e(0,.52)); K,ph=s.sc.pose(t); u=V((0,-math.sin(D(t)),math.cos(D(t)))); H=K+u*.4555; c=t/90
        d=s.buste(H,t+h,dos=(h*.03,h*.03,h*.03,-1,-1),cou=-4-9*c,tete=-2-8*c); n=V((0,-math.cos(D(t)),-math.sin(D(t)))); d["K"]=K
        for c_,g in (("L",1),("R",-1)): d["g"+c_]=s.r.jambe(c_,V((g*s.AN.x,s.AN.y,s.AN.z)),rx(D(89)),n+V((g*.03,0,0)))
        poings_poitrine(s,d); return d
@exo("nordique-assiste","m-nordique-assiste")
class NordiqueAssiste(Corps):
    """curl nordique : à genoux, chevilles bloquées ; un bras de la machine porte la poitrine pendant la descente (Hammer Strength Assisted Nordic Ham)"""
    fort=("ischios",); aide=("grand_fessier","jumeau"); vue=(66,9,6.,(0,0,.8),80); taille=(1080,900); K=V((0,.0,.515)); A=(4,66); UB=.345; NB=.225
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; K=s.K
        for g in (1,-1): planche("genoux",(g*.130,.120,K.z-.095),.235,.480,.085,Matrix.Identity(3),m,rayon=.035); carre((g*.235,-.11,K.z-.165),(g*.235,.37,K.z-.165),.055,.060,m); carre((g*.235,.34,K.z-.17),(g*.235,.40,.05),.055,.060,m); carre((g*.235,-.09,K.z-.17),(g*.235,-.26,.05),.055,.060,m); carre((g*.235,-.78,.045),(g*.235,.62,.045),.060,.055,m); [patin(g*.235,y,m) for y in (-.74,.58)]
        for y in (-.02,.28): carre((-.25,y,K.z-.165),(.25,y,K.z-.165),.050,.055,m,haut=(0,0,1))
        for y in (-.70,.50): carre((-.26,y,.045),(.26,y,.045),.055,.050,m,haut=(0,0,1))
        for g in (1,-1): carre((g*.300,.50,.06),(g*.300,.445,K.z+.14),.050,.055,m); carre((g*.262,.50,.10),(g*.300,.50,.10),.05,.05,m)
        M.rond("axe_ch",(-.30,.440,K.z+.095),(.30,.440,K.z+.095),.016,ch,n=26); boudin((-.262,.440,K.z+.095),(.262,.440,K.z+.095),.060,m)
        # bras d'appui : il tourne autour des genoux, côté droit ; les disques font contrepoids derrière
        x=-.405; carre((x,-.10,.05),(x,-.01,K.z-.03),.060,.070,m); carre((x,.30,.05),(x,.03,K.z-.05),.055,.060,m); carre((x,-.14,.045),(x,.62,.045),.060,.055,m); patin(x,.58,m); carre((x,.50,.045),(-.22,.50,.045),.055,.05,m,haut=(0,0,1)); M.rond("arbre",(x-.06,0,K.z),(x+.055,0,K.z),.026,ch,n=34)
        L=s.L=vide("bras",loc=K); M.rond("moyeu",(x-.045,0,0),(x+.045,0,0),.055,no,L,n=46); tube_([(x,0,.02),(x,-.05,.30),(x,-.145,.52),(x,-.225,.70),(x,-.225,.8005)],.060,.075,m,L,n=60); M.rond("axe_b",(x,-s.NB,.8005),(.375,-s.NB,.8005),.0150,ch,L,n=26); boudin((-.232,-s.NB,.8005),(.232,-s.NB,.8005),.072,m,L); [M.poignee("prise",(g*.242,-s.NB,.8005),(g*.352,-s.NB,.8005),.0165,ca,L,10) for g in (1,-1)]; M.rond("embout",(.352,-s.NB,.8005),(.378,-s.NB,.8005),.0200,ch,L,n=30)
        tube_([(x-.0,0,0),(x-.02,.18,-.055),(x-.02,.40,-.120)],.055,.070,m,L,n=24); corne((x-.055,.36,-.108),(-1,0,0),m,L,n=2,ray=.160)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); t=m(*s.A); u=V((0,-math.sin(D(t)),math.cos(D(t)))); H=s.K+u*.4555; d=s.buste(H,t,dos=(0,0,0,0,0),cou=m(0,-14),tete=m(0,-12)); s.epaules(m(6,10),m(0,2)); R=s.r.Rb; d["t"]=t
        for c,g in (("L",1),("R",-1)):
            d["g"+c]=s.r.jambe(c,V((g*.120,s.K.y+.4536,s.K.z)),rx(D(150)),R@V((0,-1,0))*.6+V((0,0,-1))); s.tient(d,c,s.K+R@V((g*.296,-s.NB,.8005)),R@V((g,0,0)),tuple(V((g,1,1))*(R@V((g*.60,.75,-.45)))),r=.0172)
        return d
    def place(s,d,q): tourner(s.L,rx(D(d["t"])))
@exo("tibias","m-tibias")
class Tibias(Corps):
    """flexion des pieds : assis sur un banc, talons calés, le dessus des pieds soulève la barre chargée (Hammer Strength Tibia Dorsi-Flexion)"""
    fort=("tibial",); aide=(); vue=(26,24,5.,(0,0,.6),80); taille=(900,900); AN=V((.105,-.735,.365)); A=(-40,14)      # cheville : pointe basse, pointe vers le tibia
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; planche("banc",(0,.145,.410),.300,.700,.070,Matrix.Identity(3),m,rayon=.045); tube_([(0,-.16,.345),(0,.45,.345)],.062,.075,m,n=4)
        for y in (-.11,.41): tube_([(0,y,.33),(0,y,.06)],.058,.070,m,n=4); tube_([(-.22,y,.045),(0,y,.045),(.22,y,.045)],.058,.065,m,haut=(0,0,1),n=5,bouts=ca); [patin(g*.19,y,m,.07,.07) for g in (1,-1)]
        tube_([(0,-.11,.10),(0,.41,.10)],.050,.060,m,n=4); y0,z0=s.AN.y,s.AN.z
        for g in (1,-1):
            carre((g*.335,y0+.215,.035),(g*.335,y0+.010,z0-.035),.050,.060,m); carre((g*.335,y0-.235,.035),(g*.335,y0-.010,z0-.035),.050,.060,m); M.rond("palier",(g*.300,y0,z0),(g*.372,y0,z0),.050,no,n=46,biseau=.006); M.boulon("vis",(g*.372,y0,z0),(g,0,0),.012,ch); M.tole("semelle",M.coins([(g*.335+a*.045,y0+b*.285,.018) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))],.02),.016,no); [patin(g*.335,y0+b,m,.08,.06) for b in (.25,-.25)]
        for dy in (.215,-.235): carre((-.335,y0+dy,.045),(.335,y0+dy,.045),.050,.040,m,haut=(0,0,1))
        planche("talons",(0,y0+.052,z0-.082),.470,.085,.060,rx(D(-8)),m,rayon=.022); carre((-.325,y0+.060,z0-.125),(.325,y0+.060,z0-.125),.045,.045,m,haut=(0,0,1))
        L=s.L=vide("levier",loc=(0,y0,z0)); f=V((0,-1,0)); h=Z      # repère du pied : pointe devant (-y), dessus (+z)
        for g in (1,-1): M.rond("axe",(g*.235,0,0),(g*.305,0,0),.024,ch,L,n=32); M.tole("joue",M.coins([(g*.262,.050,-.045),(g*.262,.050,.050),(g*.262,-.155,.175),(g*.262,-.225,.150),(g*.262,-.215,.060)],.03),.016,no,L)
        M.tube("barre",(-.262,-.185,.155),(.262,-.185,.155),.060,.085,no,L,haut=(0,1,0),biseau=.010); boudin((-.215,-.135,.090),(.215,-.135,.090),.046,m,L,axe=False); [M.boulon("vis",(g*.07,-.215,.158),(0,-1,0),.012,ch,L) for g in (1,-1)]
        for g in (1,-1): M.rond("bras_c",(g*.262,-.185,.155),(g*.330,-.185,.155),.032,no,L,n=40); corne((g*.335,-.185,.155),(g,0,0),m,L,n=1,ray=.115,L=.170)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.buste((0,.090,.540),-9,dos=(1,1,2,2,2),cou=12,tete=12); s.epaules(-4,-4); a=D(m(*s.A))
        for c,g in (("L",1),("R",-1)):
            A=s.r; an=V((g*s.AN.x,s.AN.y,s.AN.z)); s.r.suit("pelvis."+c); h=s.r.porte("upperleg01."+c).translation; K=s.r._coude(h,an,.4555,.4536,V((g*.12,-.2,1)))[0]; u=(an-K).normalized(); ang=math.degrees(math.atan2(-u.y,-u.z)); d["g"+c]=s.r.jambe(c,an,rx(-D(ang)-a),(g*.12,-.2,1)); s.angt=ang
            s.tient(d,c,(g*.165,.185,.418),(0,1,0),(.75,.9,.1),r=.021)
        d["pied"]=-D(s.angt)-a; return d
    def place(s,d,q): tourner(s.L,rx(d["pied"]))
