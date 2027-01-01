"""Machines des photos, fin : abducteurs et adducteurs assis, glute press, fessiers à genoux, mollets penchés, tractions et dips assistés, poignets, rotation du buste, extension à 45°."""
from variantes4_3d import *
def Rz_(a): return Matrix.Rotation(D(a),3,"Z")
class HancheAssise(Bascule,Corps):
    """assis, dos calé ; chaque jambe repose sur un bras qui tourne sous la hanche, un coussin contre le genou"""
    vue=(24,20,5.,(0,0,.8),80); taille=(980,920); HZ=.600; I0=-16; SENS=1; BC=(0,.74,.44); BF=(0,.44,1.10); BR=.165
    def hanche(s,g): return s.H+s.r.Rb@(s.r.t["upperleg01."+("L" if g>0 else "R")]-s.r.mil)
    def assise_(s): return s.buste((0,.02,s.HZ),s.I0,dos=(0,0,0,0,1),cou=7,tete=6)
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; z=s.HZ-.092; s.assise_(); hl=s.hanche(1); s.hp=V((hl.x,hl.y,0)); dossier((0,.118,z+.030),D(-s.I0),m=m); planche("assise",(0,-.035,z-.034),.330,.330,.070,rx(D(-2)),m,rayon=.055); M.tole("sous",[(-.11,-.17,z-.068),(.11,-.17,z-.068),(.11,.11,z-.076),(-.11,.11,z-.076)],.010,no)
        tube_([(0,.235,z+.38),(0,.20,z),(0,.17,.06)],.060,.080,m,n=20); tube_([(0,.20,z+.34),(0,.36,1.04),(0,.44,1.10)],.045,.055,m,n=20); M.tourne("galet",(-.014,.44,1.10),(.014,.44,1.10),[(0,.040),(.006,.044),(.014,.036),(.022,.044),(.028,.040)],ca,n=44); tube_([(0,-.03,z-.08),(0,-.03,.06)],.066,.095,m,n=5); chassis(m,(-.03,.98),w=.36); M.tube("semelle_av",(0,-.03,.055),(0,-.20,.055),.07,.085,no)
        s.L={}; zb=.390
        for g in (1,-1):
            p=V((g*s.hp.x,s.hp.y,zb)); L=s.L[g]=vide("bras",loc=p); M.rond("pivot",p-Z*.11,p-Z*.030,.040,no,n=40); M.rond("moyeu",(0,0,-.030),(0,0,.030),.044,no,L,n=44); o=s.SENS*(.085+.030)*g      # dessiné droit devant
            M.balaye("bras",[(0,0,0),(o*.5,-.15,-.01),(o*1.15,-.30,0),(o*1.25,-.372,.06),(o*1.25,-.375,.13)],.044,.058,no,L,n=70,ns=26,r=.013); a=V((0,1,0)); planche("coussin",(o,-.375,z+.092-zb+.010),.170,.200,.055,Matrix((a,Z,a.cross(Z))).transposed() if o*1<0 else Matrix((-a,Z,(-a).cross(Z))).transposed(),m,L,rayon=.045)
            M.tole("tole_c",[(o*1.24,-.375+b,z+.102-zb+c) for b,c in ((-.06,-.07),(.06,-.07),(.06,.07),(-.06,.07))],.010,no,L); tube_([(o*1.0,-.30,0),(g*.085,-.42,-.10),(g*.085,-.46,-.24),(g*.085,-.50,.130-zb-.030)],.040,.050,m,L,n=40); M.tube("repose",(g*.085,-.64,.118-zb),(g*.085,-.43,.118-zb),.110,.022,no,L,haut=(0,0,1),biseau=.006)
            M.balaye("poignee",[(g*.15,.085,z-.085),(g*.262,.080,z-.070),(g*.285,.040,z-.010),(g*.285,-.070,z+.045)],.034,.034,ca,n=50,ns=22); M.rond("embout",(g*.285,-.069,z+.0445),(g*.285,-.084,z+.052),.0190,ch,n=30)
        s.zg=z; s.bascule(m)
    def corps(s,q):
        d=s.assise_(); s.epaules(-2,-6); f=mel(*s.F,q); d["f"]=f
        for c,g in (("L",1),("R",-1)):
            Hh=s.hanche(g); R=Rz_(g*f); K=Hh+R@V((0,-.4555*math.cos(D(2)),.4555*math.sin(D(2)))); an=K+R@V((g*(-.0),-.045,-.446)); an.z=.118+.011+.077; d["g"+c]=s.r.jambe(c,an,R@rx(D(0)),R@V((0,-1,.9))); s.tient(d,c,(g*.285,-.018,s.zg+.019),(0,.90,-.44),(.6,.9,.1),r=.0172)
        return d
    def place(s,d,q):
        super().place(d,q); [tourner(L,Rz_(g*d["f"])) for g,L in s.L.items()]
@exo("abduction-assise-disques","m-abduction-assise-disques")
class AbductionAssise(HancheAssise): vue=(52,22,5.,(0,0,.8),80); fort=("fessier_moyen","tfl","grand_fessier"); F=(9,42); SENS=1
@exo("adduction-assise-disques","m-adduction-assise-disques")
class AdductionAssise(HancheAssise): fort=("adducteurs",); F=(44,9); SENS=-1
@exo("glute-press","m-glute-press")
class GlutePress(Inclinee):
    """assis épaules sous les coussins, pieds hauts sur la plateforme : on pousse dans les talons, le siège recule et monte"""
    fort=("grand_fessier",); aide=("droit_femoral","vaste","ischios","adducteurs"); vue=(60,10,6.,(0,0,.7),80); taille=(1100,920); PENTE=18; I0=-24; AN=V((0,-.640,.380)); BP=52; H0=V((0,-.215,.530)); LT=.445; DX=.175
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; v,nv=s.dirs(); Rp=rx(-D(s.BP)); np_=Rp@Z; C=s.AN-np_*.077+Rp@V((0,-.050,0)); strie(C,.66,.50,.026,m,R=Rp); up=Rp@Y; H=s.H0
        for g in (1,-1):
            x=g*.190; a=H+V((x,0,-.230))-v*.20; b=H+V((x,0,-.230))+v*.98; rail_(a,b,m); tube_([(g*.300,-1.02,.05),(g*.300,0,.05),(g*.300,1.00,.05)],.060,.080,m,haut=(0,0,1),n=5,bouts=ca); [patin(g*.300,y,m) for y in (-.97,.95)]; tube_([tuple(b-v*.02),(x*1.3,b.y+.02,b.z*.5),(g*.300,b.y+.04,.06)],.055,.075,m,n=20); tube_([tuple(a+v*.02),(x*1.3,a.y+.01,a.z*.5),(g*.300,a.y+.01,.06)],.055,.075,m,n=20)
            tube_([tuple(C+X*g*.24-np_*.045+up*.18),tuple(C+X*g*.24-np_*.045-up*.20),],.05,.05,m,n=3); tube_([tuple(C+X*g*.24-np_*.06+up*.10),(g*.29,C.y-.20,.30),(g*.300,C.y-.22,.06)],.055,.075,m,n=30); carre(C+X*g*.24-np_*.05-up*.18,(g*.28,C.y+.14,.06),.05,.06,m)
        for y in (-.95,-.25,.92): carre((-.30,y,.05),(.30,y,.05),.055,.070,m,haut=(0,0,1))
        L=s.L=vide("chariot",loc=(0,0,0)); u=rx(D(s.I0))@Z; n=rx(D(s.I0))@V((0,-1,0)); w=lambda x,nn,uu: H+u*uu+n*nn+X*x; planche("assise",H+V((0,-.055,-.124)),.350,.320,.066,rx(-D(8)),m,L,rayon=.055); planche("dossier",w(0,-.128,.300),.340,.62,.070,plan_de(u,n),m,L,rayon=.06,taille=.86); carre(w(0,-.19,.0),w(0,-.19,.68),.060,.055,m,L); tube_([tuple(w(0,-.19,.20)),tuple(H+V((0,.20,-.10))),tuple(H+V((0,.16,-.185)))],.06,.07,m,L,n=20); M.tube("plateau_c",H+V((0,0,-.190))-v*.16,H+V((0,0,-.190))+v*.24,.300,.040,no,L,biseau=.010); carre(H+V((0,-.05,-.16)),H+V((0,-.05,-.20)),.08,.08,m,L)
        for g in (1,-1):
            [M.rond("galet",H+V((g*.190,0,-.230))+v*k-v*.05,H+V((g*.190,0,-.230))+v*k+v*.05,.036,ca,L,n=36) for k in (-.10,.18)]; planche("epauliere",w(g*.150,.030,.590),.105,.270,.080,Matrix((X,-n,u)).transposed(),m,L,rayon=.035); M.tube("porte",w(g*.150,-.170,.645),w(g*.150,.120,.645),.050,.030,no,L); carre(w(-.0,-.19,.645),w(g*.17,-.17,.645),.05,.045,m,L,haut=tuple(u))
            M.balaye("poignee",[w(g*.160,.110,.645),w(g*.200,.160,.640),w(g*.260,.180,.630),w(g*.375,.180,.620)],.0345,.0345,ca,L,n=50,ns=22); M.rond("embout",w(g*.373,.180,.620),w(g*.389,.180,.619),.0195,ch,L,n=30); carre(H+V((0,.10,-.190)),H+V((g*.235,.10,-.190)),.05,.05,m,L,haut=(0,0,1)); corne(H+V((g*.240,.10,-.190)),(g,0,0),m,L,n=2,ray=.150,L=.15)
    def corps(s,q):
        v,_=s.dirs(); H=s.H0+v*s.LT*pousse(q,120,17); d=s.buste(H,s.I0,dos=(0,0,0,0,1),cou=6,tete=4); s.epaules(2,-3); u=s.r.Rb@Z; n=s.r.Rb@V((0,-1,0)); w=lambda x,nn,uu: H+u*uu+n*nn+X*x
        for c,g in (("L",1),("R",-1)): s.pied(d,c,s.AN+X*g*s.DX,tourne=10,plat=s.BP,genou=(.30,-.6,1)); s.tient(d,c,w(g*.315,.180,.625),(g,0,-.05),(.55,.35,-.9),r=.0172)
        d["dh"]=v*s.LT*pousse(q,120,17); return d
    def place(s,d,q): s.L.location=d["dh"]
@exo("fessiers-a-genoux","m-fessiers-a-genoux")
class FessiersGenoux(Corps):
    """à genoux, le rouleau contre l'avant des hanches : elles partent en arrière puis poussent jusqu'à l'alignement"""
    fort=("grand_fessier",); aide=("ischios",); vue=(112,9,6.,(0,0,.9),80); taille=(980,940); K=V((.115,-.020,.395)); B=(44,1); IN=(41,-4); R=1.0; RO=.066; XL=.320
    def roul(s,b,i): R=rx(D(i)); hz=.4555-.012; return V((0,s.K.y+hz*math.sin(D(b)),s.K.z+hz*math.cos(D(b))+.012)),R
    def point(s,b,i): H,R=s.roul(b,i); return H+R@V((0,-(.108+s.RO),.020))
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; a_,b_=s.point(s.B[0],s.IN[0]),s.point(s.B[1],s.IN[1]); c_=b_-a_; n_=V((0,-c_.z,c_.y)).normalized(); n_=n_ if n_.z<0 else -n_; s.PV=(a_+b_)/2+n_*math.sqrt(s.R**2-c_.length_squared/4); s.PV.z+=0; zt=s.K.z-.058; planche("genoux",(0,.150,zt-.035),.440,.560,.070,Matrix.Identity(3),m,rayon=.055); M.tole("sous",[(-.17,-.08,zt-.076),(.17,-.08,zt-.076),(.17,.38,zt-.076),(-.17,.38,zt-.076)],.012,no); [tube_([(0,y,zt-.08),(0,y,.06)],.066,.090,m,n=4) for y in (.02,.32)]; chassis(m,(-.66,.44),w=.40)
        for g in (1,-1): tube_([(g*.400,-.86,.055),(g*.400,-.2,.055),(g*.400,.44,.055)],.055,.080,m,haut=(0,0,1),n=5,bouts=ca); M.tole("joue",M.coins([(g*.400,s.PV.y+a,z) for a,z in ((-.06,.05),(.06,.05),(.045,s.PV.z+.05),(-.045,s.PV.z+.05))],.015),.014,no); [patin(g*.400,y,m) for y in (-.80,.39)]
        tube_([(0,-.66,.06),(0,-.66,.60),(0,-.60,1.02)],.066,.085,m,n=20); planche("appui",(0,-.560,1.030),.300,.110,.070,plan_de(Z,(0,1,.25)),m,rayon=.04) if 0 else None; M.tube("tete",(-.245,-.605,1.035),(.245,-.605,1.035),.060,.060,no,biseau=.01)
        for g in (1,-1): M.balaye("poignee",[(g*.225,-.60,1.035),(g*.225,-.545,1.045),(g*.225,-.515,1.085),(g*.225,-.505,1.235)],.0346,.0346,ca,n=40,ns=22); M.rond("embout",(g*.225,-.505,1.233),(g*.225,-.5045,1.249),.0195,ch,n=30)
        M.rond("arbre",(-.43,s.PV.y,s.PV.z),(-.28,s.PV.y,s.PV.z),.024,ch,n=34); M.rond("arbre",(.43,s.PV.y,s.PV.z),(.28,s.PV.y,s.PV.z),.024,ch,n=34); L=s.L=vide("levier",loc=s.PV); x=s.XL; R=s.R
        for g in (1,-1): M.rond("moyeu",(g*(x-.028),0,0),(g*(x+.028),0,0),.046,no,L,n=44); M.balaye("bras",[(g*x,0,0),(g*x,R*.35,-.03),(g*x,R*.75,-.03),(g*x,R,0)],.040,.060,no,L,haut=(1,0,0),n=30,ns=26,r=.012); boudin((g*.012,R,0),(g*.268,R,0),s.RO,m,L); corne((g*(x+.022),R*.50,-.030),(g,0,0),m,L,n=2,ray=.140,L=.14)
        M.rond("axe_r",(-x-.01,R,0),(x+.01,R,0),.016,ch,L,n=26)
    def corps(s,q):
        b=mel(*s.B,q); t0=mel(*s.IN,q); f=lambda i:abs((s.point(b,i)-s.PV).length-s.R); i=min((f(t0+k/20)+.00002*abs(k/20),t0+k/20) for k in range(-240,241))[1]; H,R=s.roul(b,i); d=s.buste(H,i,dos=(0,0,0,0,0),cou=mel(-22,2,q),tete=mel(-14,1,q)); s.epaules(mel(12,2,q),mel(4,-2,q)); p=s.point(b,i); d["a"]=math.atan2(p.z-s.PV.z,p.y-s.PV.y); d["i"]=i
        for c,g in (("L",1),("R",-1)): s.segment(d,c,(g*s.K.x,s.K.y,s.K.z),-88,cheville=-62); s.tient(d,c,(g*.225,-.508,1.165),(0,-.04,-1),(.55,.5,-.7),r=.0173)
        return d
    def place(s,d,q): tourner(s.L,rx(d["a"]))
@exo("mollets-penche-disques","m-mollets-penche-disques")
class MolletsPenche(MolletsDeboutDisques):
    """buste penché, mains sur les poignées, le coussin du levier sur le bas du dos ; on monte sur la pointe des pieds (Panatta Donkey Calf)"""
    vue=(70,9,6.,(0,0,.8),80); taille=(1160,900); PV=V((0,1.120,1.060)); DY=.060; I0=80
    def H_(s,q): return V((0,s.DY,s.hz(q)))
    def coussin(s,q): R=rx(D(s.I0)); return s.H_(q)+R@V((0,.107,.130))
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; z=s.Z0; M.tube("marche",(-.30,-.235,z-.030),(.30,-.235,z-.030),.240,.060,no,haut=(0,0,1),biseau=.010); strie((0,-.235,z),.58,.225,.010,m); [carre((g*.24,y,.01),(g*.24,y,z-.05),.05,.05,m) for g in (1,-1) for y in (-.31,-.16)]
        for g in (1,-1): tube_([(g*.300,-.86,.05),(g*.300,0,.05),(g*.300,1.34,.05)],.060,.080,m,haut=(0,0,1),n=5,bouts=ca); [patin(g*.300,y,m) for y in (-.81,1.29)]; tube_([(g*.300,1.28,.06),(g*.25,1.22,.60),(g*.130,s.PV.y,s.PV.z+.03)],.058,.078,m,n=20); tube_([(g*.300,.66,.06),(g*.24,.86,.55),(g*.130,1.08,1.00)],.050,.065,m,n=20)
        for y in (-.80,-.235,.66,1.27): carre((-.30,y,.05),(.30,y,.05),.055,.065,m,haut=(0,0,1))
        tube_([(0,-.80,.06),(0,-.80,.50),(0,-.74,.82)],.066,.085,m,n=20); planche("appui",(0,-.640,.880),.460,.250,.070,rx(D(-4)),m,rayon=.055); M.tole("sous",[(-.17,-.73,.838),(.17,-.73,.838),(.17,-.55,.826),(-.17,-.55,.826)],.012,no); carre((0,-.77,.80),(0,-.60,.815),.06,.05,m,haut=(0,0,1))
        for g in (1,-1): M.balaye("poignee",[(g*.10,-.765,.83),(g*.10,-.825,.835),(g*.10,-.850,.87),(g*.10,-.855,1.03)],.0346,.0346,ca,n=40,ns=22); M.rond("embout",(g*.10,-.855,1.028),(g*.10,-.8552,1.044),.0195,ch,n=30)
        M.rond("arbre",s.PV-X*.165,s.PV+X*.165,.026,ch,n=36); L=s.L=vide("levier",loc=s.PV); c=s.coussin(0)-s.PV; s.a0=math.atan2(c.z,-c.y); M.rond("moyeu",(-.085,0,0),(.085,0,0),.046,no,L,n=44); top=c+V((0,0,.055)); tube_([(0,0,0),(0,c.y*.45,top.z*.45+.085),(0,c.y*.85,top.z+.045),(0,c.y-.05,top.z+.010)],.066,.085,m,L,n=60); planche("coussin",c+V((0,0,.018)),.340,.240,.075,rx(D(s.I0-90)),m,L,rayon=.05); [corne((g*.045,c.y*.50,top.z*.5+.085),(g,0,0),m,L,n=2,ray=.165) for g in (1,-1)]
    def corps(s,q):
        a=mel(*s.A,q); d=s.buste(s.H_(q),s.I0,dos=(1,1,0,-1,-1),cou=-24,tete=-14); s.epaules(6,4); t=D(a)
        for c,g in (("L",1),("R",-1)):
            Rf=Rz_(g*4)@rx(t); f=Rf@V((0,-.128,-.060)); an=V((g*.105,-.012,.076+s.Z0))+Rz_(g*4)@V((0,-.128,-.060))-f; d["g"+c]=s.r.jambe(c,an,Rf,(g*.14,-1,.05)); s.tient(d,c,(g*.10,-.853,.955),(0,.02,-1),(.9,.35,-.55),r=.0173)
        p=s.coussin(q)-s.PV; d["a"]=-(math.atan2(p.z,-p.y)-s.a0); return d
    def place(s,d,q): tourner(s.L,rx(d["a"]))
class Assistee(Suspendu,Assis):
    """les genoux sur un support porté par un levier : les disques, de l'autre côté de l'axe, aident à monter"""
    PV=V((0,-.640,1.000)); BRAS=.640; HB=2.36; taille=(900,1060); XC=.0
    def tour(s,m):
        no,ca,ch=m["no"],m["ca"],m["ch"]
        for g in (1,-1): tube_([(g*.330,-.70,.06),(g*.330,-.70,1.20),(g*.330,-.66,s.HB+.02)],.070,.085,m,n=12); tube_([(g*.330,-1.30,.05),(g*.330,-.5,.05),(g*.330,.36,.05)],.062,.085,m,haut=(0,0,1),n=5,bouts=ca); [patin(g*.330,y,m) for y in (-1.25,.31)]
        for y,z in ((-1.24,.05),(-.70,.05),(-.70,1.00),(-.67,s.HB-.05)): carre((-.33,y,z),(.33,y,z),.055,.075,m,haut=(0,0,1))
        for g in (1,-1): M.tube("marchepied",(g*.33,-.10,.30),(g*.20,-.10,.30),.10,.03,no,haut=(0,0,1)); carre((g*.33,-.10,.05),(g*.33,-.10,.31),.05,.06,m)
        M.rond("arbre",(-.33,s.PV.y,s.PV.z),(.33,s.PV.y,s.PV.z),.025,ch,n=34); L=s.L=vide("levier",loc=s.PV); M.rond("moyeu",(-.075,0,0),(.075,0,0),.050,no,L,n=44)      # dessiné à l'horizontale, vers la personne
        for g in (1,-1): M.balaye("bras",[(g*.060,-.50,0),(g*.060,0,0),(g*.060,s.BRAS*.5,0),(g*.060,s.BRAS,0)],.040,.065,no,L,haut=(1,0,0),n=30,ns=24,r=.012); corne((g*.085,-.440,0),(g,0,0),m,L,n=2,ray=.165,L=.16)
        M.rond("axe_s",(-.10,s.BRAS,0),(.10,s.BRAS,0),.020,ch,L,n=28); K=s.S_=vide("support",loc=(0,0,1)); planche("coussin",(0,.060,.085),.420,.300,.070,Matrix.Identity(3),m,K,rayon=.055); M.tole("sous",[(-.16,-.05,.045),(.16,-.05,.045),(.16,.17,.045),(-.16,.17,.045)],.012,no,K); M.tube("chape",(0,0,-.03),(0,0,.045),.10,.06,no,K)
    def genoux(s,d):
        z=min(d["gL"][0].z,d["gR"][0].z); return z-.060-.120
    def place(s,d,q):
        z=s.genoux(d); k=max(-.98,min(.98,(z-s.PV.z)/s.BRAS)); a=math.asin(k); tourner(s.L,rx(a)); s.S_.location=(0,s.PV.y+s.BRAS*math.cos(a),z)
@exo("tractions-assistees-disques","m-tractions-assistees-disques")
class TractionsAssistees(Assistee):
    fort=("dorsal","grand_rond"); aide=("trapeze_moyen","trapeze_bas","infra","deltoide_arriere","biceps","brachial"); vue=(132,4,7.,(0,-.3,1.3),70); xm=.300; AXL=(0,-1,0)
    def mat(s):
        m=mm(); s.tour(m); ca,ch,no=m["ca"],m["ch"],m["no"]; carre((-.36,-.20,s.HB),(.36,-.20,s.HB),.05,.05,m,haut=(0,0,1)); [carre((g*.33,-.70,s.HB),(g*.33,-.18,s.HB),.05,.06,m,haut=(0,0,1)) for g in (1,-1)]
        for g in (1,-1): x=g*s.xm; M.rond("bras_prise",(x,-.190,s.HB),(x,.110,s.HB),.0150,ch,n=32); M.poignee("prise",(x,-.068,s.HB),(x,.098,s.HB),.0168,ca,None,13); M.rond("embout",(x,.096,s.HB),(x,.112,s.HB),.0200,ch,n=32)
    def corps(s,q): m=lambda a,b:mel(a,b,q); d=s.accroche(q,m(.03,.095),m(2,-10),(0,m(0,-1),m(0,-2),m(0,-2),m(0,-2)),m(-6,8),m(-6,2),m(8,-18),m(26,-6),m(.975,.520),(m(6,16),-84,0)); return s.mains(d,(m(.45,.40),m(-.75,-.25),m(-.45,-.90)))
@exo("dips-assistes-disques","m-dips-assistes-disques")
class DipsAssistes(Assistee):
    fort=("triceps","pectoral_bas"); aide=("deltoide_avant",); vue=(48,5,7.,(0,-.3,1.2),70); HB=2.00; ZM=1.420; XB=.285; PV=V((0,-.640,.780)); RP=.0178
    def mat(s):
        m=mm(); s.tour(m); ca,ch,no=m["ca"],m["ch"],m["no"]
        for g in (1,-1): tube_([(g*.33,-.70,s.ZM-.14),(g*.33,-.52,s.ZM-.06),(g*.31,-.34,s.ZM)],.045,.055,m,n=20); M.balaye("barre",[(g*.315,-.38,s.ZM),(g*.295,-.24,s.ZM),(g*s.XB,-.14,s.ZM),(g*s.XB,.10,s.ZM)],.0356,.0356,ca,n=50,ns=24); M.rond("embout",(g*s.XB,.098,s.ZM),(g*s.XB,.114,s.ZM),.0200,ch,n=32)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); r=s.r; z=1.3; G=V((s.XB,-.010,s.ZM)); y=m(.045,.075)
        for k in range(14):
            r.neuf(); r.tronc((0,y,z),D(m(5,16)),dos=[D(a) for a in (0,0,0,m(0,1),m(0,1))],cou=D(m(-2,-8)),tete=D(m(-1,-5))); s.epaules(m(2,-10),m(-8,6)); A=r.porte("upperarm01.L").translation; La,Lf=r.longs("L"); v=(G-A).normalized(); W=G-r.prise("L",(0,1,0),v,s.RP); w=V((W.x-A.x,W.y-A.y,0)).length; L=(La+Lf)*m(.985,.66); z+=(W.z+math.sqrt(max(L*L-w*w,.01)))-A.z
        d={"G":{},"N":{}}
        for c,g in (("L",1),("R",-1)):
            H=V((0,y,z))+Matrix.Rotation(D(m(5,16)),3,"X")@(r.t["upperleg01."+c]-r.mil); K=H+dire(m(4,14),g*.02)*.455; F=K+dire(-84,-g*.03)*.4515; d["g"+c]=r.jambe(c,F,rx(D(84))@rx(D(42)),(g*.12,-1,.0)); s.main(d,c,V((g*G.x,G.y,G.z)),(0,1,0),None,(g*m(.30,.35),1.,m(-.1,.15)),s.RP)
        return d
@exo("flexion-poignets-disques","m-flexion-poignets-disques")
class FlexionPoignets(Assis):
    """avant-bras à plat sur le coussin, paumes vers le haut : seuls les poignets bougent, la barre et ses disques pivotent avec eux"""
    fort=("flechisseurs",); aide=(); vue=(44,14,5.,(0,-.3,.7),80); taille=(960,880); EB=V((.165,-.275,.778)); W=(46,132); XL=.300; RP=.0165; AV=6
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; siege(.0,.470,.06,m,cote=-1); chassis(m,(-.60,.20),w=.36); f=dire(90-s.AV); n=V((0,-math.sin(D(s.AV)),math.cos(D(s.AV)))); f=V((0,-math.cos(D(s.AV)),-math.sin(D(s.AV)))); n=V((0,-math.sin(D(s.AV)),math.cos(D(s.AV)))); s.f,s.n=f,n; C=s.EB+f*.115-n*.076; C.x=0; planche("pupitre",C,.480,.270,.070,plan_de(f,n),m,rayon=.05); M.tole("sous",[C+X*a+f*b-n*.042 for a,b in ((-.18,-.10),(.18,-.10),(.18,.10),(-.18,.10))],.012,no); tube_([tuple(C-n*.05),(0,C.y-.03,.40),(0,-.52,.06)],.066,.090,m,n=20)
        s.pose0=None; d=s.assis((0,.0,.562),14,dos=(1,2,3,3,3)); s.epaules(12,0); P=s.poignet("L"); s.Pv=V((0,P.y,P.z))
        for g in (1,-1): carre(V((g*.22,C.y-.03,C.z-.06)),V((g*(s.XL+.03),C.y-.03,C.z-.06)),.05,.05,m,haut=(0,0,1)); tube_([(g*(s.XL+.035),C.y-.03,C.z-.06),(g*(s.XL+.035),P.y+.06,P.z-.07),(g*(s.XL+.035),P.y,P.z+.02)],.034,.050,m,n=20); M.rond("arbre",(g*(s.XL-.025),P.y,P.z),(g*(s.XL+.060),P.y,P.z),.018,ch,n=30)
        L=s.L=vide("levier",loc=s.Pv); g0=s.grip("L",0)-P; s.r0=V((0,g0.y,g0.z))
        for g in (1,-1): M.rond("moyeu",(g*(s.XL-.018),0,0),(g*(s.XL+.012),0,0),.030,no,L,n=40); M.tube("bras",(g*(s.XL-.003),0,0),(g*(s.XL-.003),s.r0.y,s.r0.z),.022,.034,no,L,haut=(1,0,0)); corne((g*(s.XL+.085),s.r0.y,s.r0.z),(g,0,0),m,L,n=1,ray=.125,L=.11)
        M.rond("barre",(-s.XL-.09,s.r0.y,s.r0.z),(s.XL+.09,s.r0.y,s.r0.z),.0145,ch,L,n=30); [M.poignee("prise",(g*.085,s.r0.y,s.r0.z),(g*.245,s.r0.y,s.r0.z),s.RP,ca,L,12) for g in (1,-1)]
    def poignet(s,c): g=1 if c=="L" else -1; La,Lf=s.r.longs(c); return V((g*s.EB.x,s.EB.y,s.EB.z))+s.f*Lf
    def grip(s,c,q): g=1 if c=="L" else -1; return s.poignet(c)+s.r.prise(c,(-g,0,0),dire(mel(*s.W,q)),s.RP)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.assis((0,.0,.562),14,dos=(1,2,3,3,3),cou=8,tete=8,pied=(.25,-.34),ouvre=14,genou=(.45,-1,.3)); s.epaules(12,0)
        for c,g in (("L",1),("R",-1)): A=s.r.porte("upperarm01."+c).translation; P=s.poignet(c); E=V((g*s.EB.x,s.EB.y,s.EB.z)); s.main(d,c,s.grip(c,q),(-g,0,0),dire(m(*s.W)),E-(A+P)/2,s.RP,fixe=True)
        d["r"]=V((0,*(s.grip("L",q)-s.poignet("L"))[1:])); return d
    def place(s,d,q): a=math.atan2(d["r"].z,d["r"].y)-math.atan2(s.r0.z,s.r0.y); tourner(s.L,rx(a))
@exo("rotation-buste-disques","m-rotation-buste-disques")
class RotationBusteDisques(Corps):
    """debout, les mains en haut d'un grand bras articulé au sol : le bassin et la poitrine tournent, le bras passe d'un côté à l'autre (Combo Twist)"""
    fort=("oblique",); aide=("deltoide_avant","abdos"); vue=(128,12,6.,(0,-.2,.9),80); taille=(940,960); P=V((0,-.455,.300)); RH=.930; F=(-23,23); vignette=.0
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; chassis(m,(-1.00,-.42),w=.52); tube_([(0,-.80,.06),(0,-.78,.20),(0,-.72,.300)],.090,.110,m,n=20); M.rond("fourreau",(0,-.86,.300),(0,-.655,.300),.056,no,n=48,biseau=.008); M.tole("tapis",M.coins([(a*.56,y,.004) for a,y in ((-1,.42),(1,.42),(1,-.36),(-1,-.36))],.06),.008,ca)
        L=s.L=vide("bras",loc=s.P); M.rond("arbre",(0,-.24,0),(0,.05,0),.030,ch,L,n=36); M.rond("moyeu",(0,-.055,0),(0,.045,0),.060,no,L,n=48); tube_([(0,0,-.02),(0,-.02,.35),(0,-.02,.72),(0,0,s.RH-.14)],.066,.066,m,L,n=40); M.tube("traverse_p",(-.150,0,s.RH-.125),(.150,0,s.RH-.125),.050,.045,no,L,biseau=.008)
        for g in (1,-1): M.balaye("poignee",[(g*.118,0,s.RH-.12),(g*.118,.028,s.RH-.095),(g*.118,.040,s.RH-.05),(g*.118,.040,s.RH+.085)],.0350,.0350,ca,L,n=40,ns=22); M.rond("embout",(g*.118,.040,s.RH+.083),(g*.118,.040,s.RH+.099),.0195,ch,L,n=30); tube_([(0,-.02,.16),(g*.16,-.03,.13),(g*.30,-.03,.135)],.045,.060,m,L,n=20); corne((g*.300,-.03,.135),(g,0,0),m,L,n=1,ray=.125,L=.12); tube_([(g*.47,-1.0,.06),(g*.40,-.80,.42),(0,-.80,.30)],.04,.05,m,n=10) if 0 else None
    def corps(s,q):
        f=mel(*s.F,q); d={"G":{},"N":{}}; r=s.r; r.neuf(); k=f/23.; Rp=Rz_(k*22)@rx(D(7)); Rc=Rz_(k*44)@rx(D(10)); H=V((k*.030,.02,.940)); s.H=H; r.tronc_vers(H,Rp,Rc,cou=D(-3),tete=D(-2)); s.epaules(14,2); R=Matrix.Rotation(D(f),3,"Y"); d["R"]=R
        for c,g in (("L",1),("R",-1)): piv=max(0.,-g*k)*16; d["g"+c]=r.jambe(c,(g*.215,.0,.076+.0),Rz_(g*12+k*6),(g*.40,-1,.05)); s.tient(d,c,s.P+R@V((g*.118,.040,s.RH+.020)),R@V((0,0,-1)),(.7,.45,-.75),r=.0174)
        return d
    def place(s,d,q): tourner(s.L,d["R"])
@exo("extension-hanche-45","m-extension-hanche-45")
class Extension45(Corps):
    """banc à 45° : hanches sur le coussin, chevilles tenues ; le buste remonte, mains sur les poignées du levier qui porte les disques"""
    fort=("grand_fessier",); aide=("ischios",); vue=(66,9,6.,(0,0,.8),80); taille=(1020,940); AN=V((0,.640,.330)); PH=44; A=(122,46); XL=.350
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; t=V((0,-math.sin(D(s.PH)),math.cos(D(s.PH)))); n=V((0,-math.cos(D(s.PH)),-math.sin(D(s.PH)))); s.t,s.n=t,n; H=s.AN+t*.898; s.Hp=H
        for g in (1,-1): planche("cuisses",H-t*.155+n*.136+X*g*.105,.175,.290,.075,plan_de(t,-n),m,rayon=.05)
        M.tole("tole",[H-t*.155+n*.180+X*a+t*b for a,b in ((-.16,-.10),(.16,-.10),(.16,.10),(-.16,.10))],.012,no); tube_([tuple(H-t*.155+n*.19),tuple(H-t*.30+n*.24),tuple(s.AN+t*.20+n*.24),tuple(s.AN-t*.08+n*.20)],.066,.085,m,n=60)
        Rf=rx(D(s.PH)); C=s.AN-t*.077+Rf@V((0,-.050,0)); strie(C,.46,.30,.022,m,R=Rf); carre(C-t*.03+X*0,C-t*.03+n*.20,.08,.05,m,haut=(1,0,0))
        for g in (1,-1): boudin(s.AN+t*.075-n*.100+X*g*.03,s.AN+t*.075-n*.100+X*g*.225,.050,m); tube_([tuple(H-t*.24+n*.21+X*g*.03),(g*.20,H.y-.02,.40),(g*.30,H.y-.06,.06)],.055,.075,m,n=20)
        M.rond("axe_c",s.AN+t*.075-n*.100-X*.25,s.AN+t*.075-n*.100+X*.25,.014,ch,n=24); [carre(s.AN+t*.075-n*.100+X*g*.250,s.AN-t*.06+n*.10+X*g*.250,.035,.05,m) for g in (1,-1)]; carre(s.AN-t*.06+n*.10-X*.26,s.AN-t*.06+n*.10+X*.26,.05,.05,m,haut=tuple(t))
        y0,y1=H.y-.06,s.AN.y+.10; chassis(m,(y0,y1),w=.42); tube_([tuple(s.AN-t*.06+n*.16),(0,s.AN.y+.02,.16),(0,s.AN.y+.05,.06)],.06,.08,m,n=10)
        for g in (1,-1): x=s.XL+.085; tube_([(g*x,y0,.06),(g*x,H.y-.02,.50),(g*x,H.y,H.z+.03)],.055,.078,m,n=10); M.rond("arbre",(g*(s.XL-.03),H.y,H.z),(g*(x+.04),H.y,H.z),.024,ch,n=34)
        carre((-s.XL-.085,y0,.055),(s.XL+.085,y0,.055),.062,.085,m,haut=(0,0,1)); L=s.L=vide("levier",loc=H); x=s.XL      # dessiné buste vertical
        for g in (1,-1): M.rond("moyeu",(g*(x-.028),0,0),(g*(x+.028),0,0),.046,no,L,n=44); M.balaye("bras",[(g*x,0,0),(g*x,-.12,.10),(g*x,-.30,.20),(g*x,-.365,.27),(g*(x-.05),-.375,.30),(g*.19,-.375,.30)],.042,.042,no,L,n=80,ns=26); corne((g*(x+.022),-.24,.165),(g,0,0),m,L,n=1,ray=.140,L=.12)
        M.rond("barre",(-.20,-.375,.30),(.20,-.375,.30),.0160,ch,L,n=30); [M.poignee("prise",(g*.095,-.375,.30),(g*.235,-.375,.30),.0178,ca,L,12) for g in (1,-1)]
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); i=m(*s.A); d=s.buste(s.Hp,i,dos=(m(2,0),m(2,-1),m(1,-1),0,0),cou=m(-10,-12),tete=m(-6,-8)); s.epaules(10,0); R=rx(D(i)); d["i"]=i
        for c,g in (("L",1),("R",-1)): d["g"+c]=s.r.jambe(c,s.AN+X*g*.105,rx(D(s.PH))@Rz_(g*6),(g*.12,-1,-.6)); s.tient(d,c,s.Hp+R@V((g*.165,-.375,.30)),(g,0,0),tuple(V((g,1,1))*(R@V((g*.70,.15,-.60)))),r=.0178)
        return d
    def place(s,d,q): tourner(s.L,rx(D(d["i"])))
