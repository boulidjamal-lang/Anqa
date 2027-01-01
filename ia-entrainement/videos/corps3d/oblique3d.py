"""Crunch oblique à disques (Hammer Strength Abdominal Oblique Crunch) : le siège pivote et se bloque de travers, le haut du corps reste face à la machine ; les deux moitiés tournent autour du même axe, à hauteur de la taille."""
from jambes3d import *
Vector2=V
@exo("crunch-oblique","m-crunch-oblique")
class CrunchOblique(Corps):
    """PSI : le siège tourné vers la droite ; HAUT : la poitrine, du départ à la fin (deg) ; BAS : le siège et les jambes qui remontent"""
    fort=("oblique",); aide=("abdos",); vue=(32,10,5.,(0,0,.8),80); taille=(960,1000); PSI=-32; HAUT=(-7,33); BAS=(0,-13); I0=-5; HZ=.592; ZA=.130
    G0=V((.100,.120,1.185)); G1=V((.195,-.075,1.505)); KG=.60
    def base(s,F,b,P=None):
        """corps posé : poitrine à F deg, bas du corps tourné de b deg autour de l'axe P"""
        Rp=rx(D(b))@Matrix.Rotation(D(s.PSI),3,"Z")@rx(D(s.I0)); H=V((0,0,s.HZ)); H=P+rx(D(b))@(H-P) if P else H; s.r.neuf(); s.r.tronc_vers(H,Rp,rx(D(F)),part=(.08,.24,.48,.77,1.),cou=D(mel(0,9,max(0,F)/33)),tete=D(mel(-2,7,max(0,F)/33))); s.H=H; return {"G":{},"N":{}}
    def pivot(s):
        M=[]
        for F in s.HAUT: s.base(F,0.); M.append(s.r.M["spine01"].copy())
        T=M[1]@M[0].inverted(); R=T.to_3x3(); t=T.translation; A=Matrix(((1-R[1][1],-R[1][2]),(-R[2][1],1-R[2][2]))); b=A.inverted()@Vector2((t.y,t.z)); return V((0,b[0],b[1]))
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; P=s.P=s.pivot(); y0,z0=P.y,P.z; print("axe",P)
        for g in (1,-1):      # deux chevalets : patin, jambe arrière coudée, jambe avant
            x=lambda z,g=g: g*(.600-.075*z); tube_([(x(.055),-.50,.055),(x(.055),.10,.055),(x(.055),.58,.055)],.072,.090,m,haut=(0,0,1),n=8,bouts=ca); [patin(x(.055),y,m,.10,.09) for y in (-.455,.545)]
            tube_([(x(.06),.555,.06),(x(.30),.550,.30),(x(.46),.500,.46),(x(.70),.285,.70),(x(z0+.06),y0-.03,z0+.06)],.070,.085,m,n=70); carre((x(.08),-.22,.08),(x(.62),.345,.62),.066,.080,m); [M.boulon("vis",(x(z)+g*.036,y,z),(g,0,0),.012,ch) for y,z in ((.545,.20),(.44,.53),(.25,.53),(y0+.075,z0-.06))]
            M.rond("palier",(g*.440,y0,z0),(g*.600,y0,z0),.045,no,n=46,biseau=.006)
        for y,z,l,h in ((.515,.43,.060,.080),(.555,.24,.060,.080),(.205,z0+.045,.055,.070)): carre((-.60+.075*z,y,z),(.60-.075*z,y,z),l,h,m,haut=(0,0,1))
        # le haut : arceau articulé dehors, dossier, longues poignées
        A=s.Ha=vide("haut",loc=P); w=lambda x,y,z: V((x,y-y0,z-z0)); yd=.096; zb=z0+.300; C=rx(D(s.HAUT[0]))
        k=lambda x,y,z: C.transposed()@(C@V((x,y-y0,z-z0)))      # dessiné poitrine droite : la rotation part de là
        tube_([w(-.625,y0-.01,z0-.050),w(-.625,y0+.010,z0+.080),w(-.600,.170,zb-.055),w(-.500,.215,zb),w(0,.220,zb),w(.500,.215,zb),w(.600,.170,zb-.055),w(.625,y0+.010,z0+.080),w(.625,y0-.01,z0-.050)],.062,.085,m,A,n=200,haut=(0,1,0)); [M.rond("moyeu",w(g*.590,y0,z0),w(g*.665,y0,z0),.058,no,A,n=46,biseau=.006) for g in (1,-1)]
        planche("dossier",w(0,yd+.035,z0+.185),.235,.300,.070,plan_de((0,.02,1),(0,-1,.02)),m,A,rayon=.05,taille=.86); M.tole("tole_dos",M.coins([w(a*.07,yd+.074,z0+.185+b*.11) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))],.02),.010,no,A); carre(w(0,yd+.075,zb),w(0,.20,zb),.085,.075,m,A); carre(w(0,yd+.088,z0+.06),w(0,yd+.088,zb+.04),.060,.028,m,A)
        for g in (1,-1):
            a,b=(V((g*q.x,q.y,q.z)) for q in (s.G0,s.G1)); M.balaye("poignee",[w(g*.045,.185,zb+.01),w(g*.085,.180,zb+.045),w(*a),w(*a.lerp(b,.5)),w(*b)],.036,.036,ca,A,n=110,ns=24); u=(b-a).normalized(); M.rond("embout",w(*(b-u*.002)),w(*(b+u*.012)),.0195,ch,A,n=30)
        x=-.665; tube_([w(x,y0,z0),w(x,.24,z0-.155),w(x,.36,z0-.27)],.055,.075,m,A,n=20); corne(w(x-.03,.335,z0-.245),(-1,0,0),m,A,n=2,ray=.175,L=.20)
        # le bas : berceau articulé dedans, appui des reins, siège qui pivote, rouleaux
        B=s.Ba=vide("bas",loc=P); tube_([w(.445,y0,z0+.035),w(.445,y0+.01,z0-.20),w(.425,.045,.47),w(.300,.060,.375),w(0,.065,.365),w(-.300,.060,.375),w(-.425,.045,.47),w(-.445,y0+.01,z0-.20),w(-.445,y0,z0+.035)],.055,.070,m,B,n=200,haut=(0,1,0)); [M.rond("moyeu",w(g*.405,y0,z0),w(g*.480,y0,z0),.050,no,B,n=46,biseau=.006) for g in (1,-1)]
        tube_([w(.440,y0+.04,z0-.135),w(.30,.165,z0-.145),w(0,.170,z0-.145),w(-.30,.165,z0-.145),w(-.440,y0+.04,z0-.135)],.045,.055,m,B,n=80,haut=(0,0,1)); carre(w(0,.150,.38),w(0,.150,z0+.0),.055,.065,m,B); [M.tube("cran",w(-.022,.1165,.52+i*.028),w(.022,.1165,.52+i*.028),.004,.012,m["ca"],B,biseau=0) for i in range(6)]
        planche("reins",w(0,.078+.030,z0-.085),.235,.150,.060,plan_de((0,0,1),(0,-1,0)),m,B,rayon=.05,taille=.86); carre(w(0,.135,z0-.085),w(0,.155,z0-.085),.08,.08,m,B)
        Q=Matrix.Rotation(D(s.PSI),3,"Z"); zs=s.HZ-.092; c=lambda x,n,z: (Q@V((x,-n,0))+V((0,0,z)))-P; planche("assise",c(0,.055,zs-.034),.370,.400,.068,Q,m,B,rayon=.075); M.rond("couronne",V((0,0,zs-.110))-P,V((0,0,zs-.070))-P,.085,no,B,n=60,biseau=.006); M.rond("axe_s",V((0,0,.35))-P,V((0,0,zs-.10))-P,.034,ch,B,n=40)
        ya=.4555*.985; yr=ya+.036+.062; zr=s.ZA+.100; tube_([c(0,-.02,zs-.092),c(0,.20,zs-.092),c(0,yr-.14,zs-.115),c(0,yr-.03,zr+.10),c(0,yr,zr-.01)],.050,.062,m,B,n=70,haut=tuple(Q@X)); M.rond("axe_r",c(-.258,yr,zr),c(.258,yr,zr),.016,ch,B,n=28); [boudin(c(g*.034,yr,zr),c(g*.244,yr,zr),.063,m,B) for g in (1,-1)]
        M.balaye("manette",[c(.03,.02,zs-.100),c(.14,.05,zs-.105),c(.235,.09,zs-.100)],.018,.018,ca,B,n=30,ns=16); M.rond("bout_m",c(.233,.0892,zs-.100),c(.262,.100,zs-.0985),.014,m["ja"],B,n=24)
    def corps(s,q):
        F,b=mel(*s.HAUT,q),mel(*s.BAS,q); d=s.base(F,b,s.P); d["a"]=(F,b); Rb=rx(D(b)); Q=Matrix.Rotation(D(s.PSI),3,"Z"); w=lambda x,n,z: s.P+Rb@(Q@V((x,-n,0))+V((0,0,z))-s.P); s.epaules(mel(4,10,q),mel(16,12,q))
        for c,g in (("L",1),("R",-1)): d["g"+c]=s.r.jambe(c,w(g*.125,.4555*.985,s.ZA),Rb@Q@Matrix.Rotation(D(g*6),3,"Z")@rx(D(-6)),Rb@Q@V((g*.14,-1,.9)))
        R=rx(D(F)); u=(s.G1-s.G0)
        for c,g in (("L",1),("R",-1)): G=s.G0+u*s.KG; s.tient(d,c,s.P+R@(V((g*G.x,G.y,G.z))-s.P),R@V((g*u.x,u.y,u.z)),tuple(V((g,1,1))*(R@V((g*.62,-.75,-.30)))),r=.0182)
        return d
    def place(s,d,q): F,b=d["a"]; tourner(s.Ha,rx(D(F))); tourner(s.Ba,rx(D(b)))
