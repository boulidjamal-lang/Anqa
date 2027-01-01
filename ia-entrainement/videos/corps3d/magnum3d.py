"""Presses à disques Matrix Magnum (PL12 à PL15, PL23), en deux versions : axes de travers (les mains se rapprochent) ou axe droit (les mains restent à la même distance)."""
from pieces3d import *
def axe_conv(P,G,T,B):
    """axe d'un bras qui converge de B degrés : penché perpendiculairement au milieu de sa course"""
    r=rx_(D(T/2))@V((0,G[1]-P[1],G[2]-P[2])); r.normalize(); t=V((0,r.z,-r.y)); k=1 if (Matrix.Rotation(D(1 if T>0 else -1),3,t)@r).x<0 else -1; return tuple(X*math.cos(D(B))+t*(k*math.sin(D(B))))
def rx_(a): return Matrix.Rotation(a,3,"X")
class Magnum(Deux):
    CONV=True; B=20; XC,XD=.385,.335; XP=.52; INC=-12; HZ=.562; AY=.0; DOS=(.300,.78); SG=4; AV=(-22,8); HA=(-4,-4); POLE=((1.,.35,-.45),(.85,.25,-.55)); PIED=(.19,-.46); COU=(5,4); GA=(.985,.08,-.15); RP=.0182; aide=("deltoide_avant","triceps"); taille=(960,920)
    def __init_subclass__(c,**k):
        super().__init_subclass__(**k)
        if not (hasattr(c,"G0") and hasattr(c,"P0")): return
        G=c.G0; c.G=V((c.XC if c.CONV else c.XD,G[0],G[1])); c.P=V((c.XP,c.P0[0],c.P0[1])); c.AX=axe_conv(c.P,c.G,c.T,c.B) if c.CONV else (1,0,0)
    def siege_dos(s,m,pied=True):
        """assise et dossier réglables, inclinés ensemble"""
        t=D(-s.INC); u=V((0,math.sin(t),math.cos(t))); n=V((0,-u.z,u.y)); z=s.HZ-.092; l,L=s.DOS; B=V((0,s.AY+.100,z+.055)); s.u,s.n,s.Bd=u,n,B; planche("dossier",B+u*(L/2)-n*.035,l,L,.070,plan_de(u,n),m,rayon=.045,taille=.90); M.tole("tole_dos",[B+u*a+X*b-n*.074 for a,b in ((.06,-.09),(L-.08,-.09),(L-.08,.09),(.06,.09))],.009,m["no"])
        R=rx_(-D(s.SG)); planche("assise",V((0,s.AY-.060,z-.032)),.330,.350,.064,R,m,rayon=.055,taille=1.); M.tole("sous",[V((0,s.AY-.060,z-.070))+R@V((a*.10,b*.12,0)) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))],.010,m["no"]); return u,n,B
    def prise_(s,m,g,L,l,depuis):
        """poignée double : prise à plat, puis prise de côté qui retombe ; depuis = bout du bras (x,y,z au départ)"""
        x,y,z=s.G; ca,ch=m["ca"],m["ch"]; a=V(s.GA).normalized(); q=lambda k,dy=0.,dz=0.: l(x+a.x*k,y+a.y*k+dy,z+a.z*k+dz); dx,dy,dz=depuis
        M.balaye("poignee",[l(dx,dy,dz),l(dx*.45+(x+.085)*.55,dy*.5+(y+.01)*.5,dz*.35+(z+.012)*.65),q(.062),q(0),q(-.055),q(-.086,.012,-.014),q(-.096,.030,-.050),q(-.090,.050,-.120)],.0364,.0364,ca,L,n=130,ns=24); b=q(-.0902,.0495,-.118); c=q(-.0885,.0545,-.136); M.rond("embout",b,c,.0205,ch,L,n=32)
    def corps(s,q):
        m=lambda a:mel(a[0],a[1],q); d=s.assis((0,s.AY,s.HZ),s.INC,dos=(-1,-1,-1,0,1),cou=s.COU[0],tete=s.COU[1],pied=s.PIED); s.epaules(m(s.AV),m(s.HA)); return s.mains_(d,q,[mel(a,b,q) for a,b in zip(*s.POLE)])
class Verticale(Magnum):
    """bâti des presses assises (PL12, PL15) : deux montants, bras en V qui pendent du haut, arceaux de côté"""
    P0=(.130,1.900); T=-24; G0=(-.128,.935); XP=.590; vue=(21,12,5.,(0,0,.9),80)
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; u,n,B=s.siege_dos(m); z=s.HZ
        tube_([(0,s.AY-.05,z-.17),(0,s.AY-.01,z-.30),(0,s.AY+.02,.06)],.066,.085,m,n=20); M.rond("collier",(0,s.AY-.045,z-.185),(0,s.AY-.030,z-.245),.052,no,n=40); M.rond("manette",(.045,s.AY-.05,z-.215),(.135,s.AY-.075,z-.205),.0135,m["ja"],n=24,biseau=.005)
        tube_([tuple(B+u*.10-n*.085),tuple(B-u*.06-n*.085),(0,s.AY+.13,.30),(0,s.AY+.11,.06)],.060,.080,m,n=40); tube_([tuple(B+u*.50-n*.080),tuple(B+u*.50-n*.15),(0,.285,1.20)],.050,.060,m,n=20)
        for g in (1,-1):
            x=g*s.XP; tube_([(g*.655,.46,.055),(g*.640,.40,.20),(x,.245,.52),(x,.205,.95),(x,.185,1.50),(x,.175,1.865)],.074,.090,m,n=110); tube_([(g*.640,-.640,.055),(g*.628,-.560,.28),(g*.610,-.440,.62),(g*.602,-.330,.800),(g*.598,-.190,.860),(x,.01,.865),(x,.205,.865)],.060,.075,m,n=110)
            tube_([(g*.650,-.70,.052),(g*.668,-.10,.052),(g*.650,.55,.052)],.060,.088,m,haut=(0,0,1),n=40,bouts=ca); [patin(g*.655,y,m) for y in (-.66,.50)]; [corne((g*xx,y,zz),(g,0,0),m,n=0,L=.17) for xx,y,zz in ((.640,-.250,.840),(.650,-.470,.545))]
        for y,z_ in ((.190,1.700),(.225,1.200)): tube_([(-s.XP,y,z_),(-.30,y+.055,z_),(0,y+.070,z_),(.30,y+.055,z_),(s.XP,y,z_)],.058,.085,m,haut=(0,0,1),n=50)
        tube_([(-.62,.40,.25),(0,.44,.25),(.62,.40,.25)],.055,.075,m,haut=(0,0,1),n=10); tube_([(-.645,-.10,.055),(0,-.10,.055),(.645,-.10,.055)],.055,.075,m,haut=(0,0,1),n=10); tube_([(0,-.14,.055),(0,.42,.055),(0,.43,.25)],.060,.080,m,n=24)
        if not s.CONV: M.rond("arbre",(-s.XP,s.P.y,s.P.z),(s.XP,s.P.y,s.P.z),.030,no,n=40)
        for g,L,l in s.leviers():
            a=s.ax(g)*g; p=s.pv(g); M.rond("fourreau",p-a*.085,p+a*.075,.056,no,n=48,biseau=.010); M.tole("patte",[p+V((0,.06,.045)),p+V((0,.06,-.07)),p+V((0,-.02,-.055)),p+V((0,-.02,.045))],.06,no,biseau=.008); M.boulon("vis",p+a*.075,a,.011,ch)
            x,y,z=s.G; xe=s.XP+.005; E=(xe,y-.155,z+.400); C=(x+.125,y+.060,z+.055); M.balaye("bras",[l(s.XP-.01,s.P.y-.02,s.P.z-.02),l(xe-.003,(s.P.y+E[1])/2-.01,(s.P.z+E[2])/2),l(*E)],.058,.058,no,L,n=60,ns=32); M.balaye("bras2",[l(xe,E[1]+.002,E[2]+.055),l(xe,E[1]-.012,E[2]-.01),l((xe+C[0])/2,(E[1]+C[1])/2,(E[2]+C[2])/2),l(*C)],.050,.050,no,L,n=60,ns=30); M.rond("bout",l(*C),l(C[0]-.003,C[1]+.014,C[2]-.022),.0275,ca,L,n=40)
            corne(l(xe+.032,E[1]+.01,E[2]+.02),(g,0,0),m,L,n=1,L=.20); s.prise_(m,g,L,l,(C[0],C[1]-.012,C[2]+.018))
class Basculee(Magnum):
    """bâti des presses dont les bras pivotent derrière la tête (PL13, PL14, PL23)"""
    ZM=(.0,); YP=1.0
    def bras_droit(s,m,ki=.45,nd=2,ray=.19):
        no,ca,ch=m["no"],m["ca"],m["ch"]
        if not s.CONV: M.rond("arbre",(-s.XP,s.P.y,s.P.z),(s.XP,s.P.y,s.P.z),.030,no,n=40)
        for g,L,l in s.leviers():
            a=s.ax(g)*g; p=s.pv(g); M.rond("fourreau",p-a*.080,p+a*.075,.055,no,n=48,biseau=.010); M.boulon("vis",p+a*.075,a,.011,ch); x,y,z=s.G; C=(x+.125,y+.090,z+.050)
            k=lambda t: l(s.P.x+(C[0]-s.P.x)*t,s.P.y+(C[1]-s.P.y)*t,s.P.z+(C[2]-s.P.z)*t); M.balaye("bras",[k(.01),k(.5),k(1.)],.060,.060,no,L,n=60,ns=32); M.rond("bout",k(.995),k(1.018),.0315,ca,L,n=40); c=k(ki); corne(c+X*g*.040,(g,0,0),m,L,n=nd,ray=ray); s.prise_(m,g,L,l,(C[0]-.01,C[1]+.03,C[2]))
@exo("presse-assise-conv","m-presse-assise-convergente")
class PresseAssiseConv(Verticale): CONV=True; T=-29.3; fort=("pectoral",)
@exo("presse-assise","sw-presse-pectorale-a-la-machine")
class PresseAssise(Verticale): CONV=False; T=-24.6; fort=("pectoral",)
class Decline_(Verticale): fort=("pectoral_bas",); aide=("pectoral_haut","triceps","deltoide_avant"); INC=-27; HZ=.655; AY=-.030; SG=17; PIED=(.20,-.47); COU=(13,11); AV=(-20,10); HA=(-5,-9); G0=(-.110,.930); T=-22; POLE=((.85,.55,-.45),(.70,.35,-.70)); DOS=(.300,.74)
@exo("decline-conv","m-developpe-decline-convergent")
class DeclineConv(Decline_): CONV=True; T=-25.2
@exo("decline-machine","sw-developpe-couche-decline")
class DeclineMachine(Decline_): CONV=False; T=-20.6
class Incline_(Basculee):
    """développé incliné à disques (PL14) : dossier à 45°, bras articulés en haut des montants arrière"""
    fort=("pectoral",); aide=("deltoide_avant","triceps"); INC=-43; HZ=.545; SG=27; DOS=(.300,.90); PIED=(.24,-.43); COU=(8,6); AV=(-22,-4); HA=(-4,-2); P0=(1.000,1.430); G0=(.085,.965); T=-27; XP=.470; XC,XD=.400,.345; B=19; vue=(40,14,5.,(0,0,.9),80); taille=(980,880); POLE=((.95,.25,-.75),(.85,.20,-.60))
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; u,n,B=s.siege_dos(m); z=s.HZ; a=V((0,-.045,z-.085)); b=V((0,-.215,.085)); M.rond("tige",a,a.lerp(b,.25),.024,ch,n=28); M.rond("collier",a.lerp(b,.16),a.lerp(b,.30),.050,no,n=40); M.rond("pied_s",a.lerp(b,.24),b,.040,no,n=40); M.rond("manette",a.lerp(b,.30)+X*.045,a.lerp(b,.30)+V((.135,-.02,.01)),.0135,m["ja"],n=24,biseau=.005)
        tube_([tuple(B-u*.20-n*.075),tuple(B+u*.10-n*.085),tuple(B+u*.55-n*.085)],.058,.075,m,n=20); q=B-u*.20-n*.075; tube_([tuple(q),(0,-.02,.095),(0,-.215,.105)],.058,.080,m,n=24)
        tube_([(0,.02,.095),(0,.45,.420),(0,.86,.735)],.066,.110,m,n=8); M.rond("bequille",B+u*.34-n*.10,(0,.60,.50),.026,ch,n=32); M.rond("bequille_f",(0,.60,.50),V((0,.60,.50)).lerp(B+u*.34-n*.10,.45),.036,no,n=36); M.tourne("bouton",(.030,.52,.545),(.062,.52,.545),[(0,.015),(.006,.024),(.024,.024),(.032,.016)],m["ja"],n=28)
        tube_([(-.40,.02,.052),(0,-.06,.052),(.40,.02,.052)],.062,.090,m,haut=(0,0,1),n=30,bouts=ca); tube_([(-.56,1.12,.052),(0,1.16,.052),(.56,1.12,.052)],.062,.090,m,haut=(0,0,1),n=30,bouts=ca); [patin(g*x,y,m) for g in (1,-1) for x,y in ((.36,.01),(.52,1.12))]
        for g in (1,-1):
            x=g*s.XP; tube_([(g*.52,1.13,.06),(g*.505,1.075,.60),(x,1.030,1.05),(x,1.005,1.395)],.066,.085,m,n=60); tube_([(x,1.00,1.33),(g*.40,.86,1.22),(g*.24,.72,1.02),(g*.10,.72,.84),(g*.045,.84,.735),(g*.10,1.00,.66),(g*.505,1.08,.56)],.052,.060,m,haut=(0,1,0),n=130); [corne((g*.545,y,zz),(g,0,0),m,n=k,L=.19,ray=.16) for y,zz,k in ((1.085,.80,0),(1.105,.42,1))]
        tube_([(-.50,1.07,.60),(0,1.07,.60),(.50,1.07,.60)],.050,.070,m,haut=(0,0,1),n=6); s.bras_droit(m,ki=.42)
@exo("incline-conv","m-developpe-incline-convergent")
class InclineConv(Incline_): CONV=True; T=-27.1
@exo("incline-machine","sw-developpe-incline-marteau")
class InclineMachine(Incline_): CONV=False; T=-23.5
class Couche_(Basculee):
    """développé couché à disques (PL13) : banc plat, bras articulés derrière la tête"""
    fort=("pectoral",); aide=("deltoide_avant","triceps"); P0=(1.235,.840); G0=(.395,.760); T=-26; XP=.500; XC,XD=.420,.360; B=21; vue=(-58,24,5.,(0,.3,.6),80); taille=(1040,820); AV=(-20,-8); HA=(-6,-5); POLE=((.90,-.15,-.75),(.90,-.30,-.30)); H=.445
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; S.coussin("banc",(0,.215,s.H-.035),.300,.860,.070,Matrix.Identity(3),m["cu"],rayon=.045); S.coussin("tete",(0,.775,s.H-.035),.260,.230,.070,Matrix.Identity(3),m["cu"],rayon=.045); tube_([(0,-.16,s.H-.105),(0,.40,s.H-.105),(0,.98,s.H-.105)],.062,.085,m,n=6); M.tole("platine",[(-.10,-.12,s.H-.074),(.10,-.12,s.H-.074),(.10,.84,s.H-.074),(-.10,.84,s.H-.074)],.008,no)
        tube_([(0,-.06,s.H-.10),(0,-.16,.07)],.060,.080,m,n=6); tube_([(-.33,-.17,.050),(0,-.17,.050),(.33,-.17,.050)],.062,.088,m,haut=(0,0,1),n=8,bouts=ca); tube_([(-.56,1.22,.050),(0,1.22,.050),(.56,1.22,.050)],.062,.088,m,haut=(0,0,1),n=8,bouts=ca); [patin(g*x,y,m) for g in (1,-1) for x,y in ((.29,-.17),(.52,1.22))]
        carre((-.40,.70,.170),(.40,.70,.170),.055,.060,m,haut=(0,0,1)); carre((-.50,1.10,.34),(.50,1.10,.34),.055,.060,m,haut=(0,0,1)); carre((0,.95,.335),(0,1.12,.335),.055,.060,m)
        for g in (1,-1): carre((g*.415,.70,.02),(g*.415,.70,.640),.070,.080,m); patin(g*.415,.70,m,.12,.13); M.tube("butee",(g*.415,.70,.635),(g*.415,.70,.680),.070,.075,ca,haut=(0,1,0),biseau=.010); tube_([(g*.52,1.23,.06),(g*.505,1.245,.45),(g*s.XP,1.24,.810)],.060,.080,m,n=20); carre((g*.415,.72,.34),(g*.50,1.24,.34),.050,.055,m); corne((g*.455,.70,.30),(g,0,0),m,n=0,L=.17)
        s.bras_droit(m,ki=.38)
    def corps(s,q):
        r=s.r; m=lambda a:mel(a[0],a[1],q); r.neuf(); r.tronc((0,.0,s.H+.090),D(-91),dos=[D(a) for a in (-4,-4,-3,1,4)],cou=D(6),tete=D(4)); d={"G":{},"N":{}}; s.epaules(m(s.AV),m(s.HA))
        for c,g in (("L",1),("R",-1)): d["g"+c]=r.jambe(c,(g*.255,-.400,.076),Matrix.Rotation(D(g*16),3,"Z"),(g*.35,-1,.9))
        return s.mains_(d,q,[mel(a,b,q) for a,b in zip(*s.POLE)])
@exo("couche-conv","m-developpe-couche-convergent")
class CoucheConv(Couche_): CONV=True; T=-24.0
@exo("couche-machine","sw-developpe-couche-prise-marteau")
class CoucheMachine(Couche_): CONV=False; T=-20.6
class Epaules_(Basculee):
    """développé épaules à disques (PL23) : dossier presque droit, bras articulés en haut des montants arrière"""
    fort=("deltoide_avant","deltoide_milieu"); aide=("triceps","pectoral_haut"); INC=-19; HZ=.560; SG=14; DOS=(.300,.84); PIED=(.21,-.46); COU=(9,2); AV=(-10,-4); HA=(4,30); P0=(.960,1.270); G0=(-.035,1.125); T=-32; XP=.470; XC,XD=.410,.345; B=19; GA=(.985,.03,-.17); vue=(38,11,5.,(0,0,.9),80); taille=(920,960); POLE=((.75,.25,-.75),(.90,.10,-.35))
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; u,n,B=s.siege_dos(m); z=s.HZ; a=V((0,-.050,z-.085)); b=V((0,-.150,.060)); M.rond("tige",a,a.lerp(b,.25),.024,ch,n=28); M.rond("collier",a.lerp(b,.16),a.lerp(b,.30),.050,no,n=40); M.rond("pied_s",a.lerp(b,.24),b,.042,no,n=40); M.rond("manette",a.lerp(b,.30)+X*.045,a.lerp(b,.30)+V((.135,-.02,.01)),.0135,m["ja"],n=24,biseau=.005)
        tube_([(0,.07,.06),tuple(B-u*.10-n*.085),tuple(B+u*.20-n*.085),tuple(B+u*.62-n*.085)],.060,.080,m,n=30); tube_([(0,-.115,.33),(0,.02,.335),(0,.085,.34)],.056,.085,m,n=10); tube_([tuple(B+u*.42-n*.10),(0,.60,.90),(0,.90,.90)],.056,.075,m,n=24)
        tube_([(-.38,.10,.052),(0,.05,.052),(.38,.10,.052)],.062,.090,m,haut=(0,0,1),n=30,bouts=ca); tube_([(-.58,1.02,.052),(0,1.06,.052),(.58,1.02,.052)],.062,.090,m,haut=(0,0,1),n=30,bouts=ca); [patin(g*x,y,m) for g in (1,-1) for x,y in ((.34,.095),(.54,1.02))]; tube_([(0,.07,.055),(0,1.05,.055)],.060,.080,m,n=4)
        for g in (1,-1): tube_([(g*.56,1.03,.06),(g*.53,1.00,.55),(g*s.XP,.965,1.235)],.066,.085,m,n=40); tube_([(g*.56,.98,.07),(g*.42,.60,.60),(g*.30,.58,.86),(g*.08,.62,.905)],.056,.070,m,n=60); [corne((g*.565,y,zz),(g,0,0),m,n=k,L=.19,ray=.16) for y,zz,k in ((1.005,.72,0),(1.02,.34,1))]
        tube_([(-.50,.985,.90),(0,.92,.90),(.50,.985,.90)],.052,.070,m,haut=(0,0,1),n=20); s.bras_droit(m,ki=.40)
@exo("epaules-disques-conv","m-developpe-epaules-convergent-disques")
class EpaulesDisquesConv(Epaules_): CONV=True; T=-34.4
@exo("epaules-disques","sw-developpe-des-epaules-a-la-machine-a-disques")
class EpaulesDisques(Epaules_): CONV=False; T=-29.8
