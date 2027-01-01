"""Machines des photos, jambes et bassin : hip thrust, presses, sprint, fessiers, mollets penchés, abducteurs et adducteurs assis, extension à 45°."""
from variantes3_3d import *
def rail_(a,b,m,r=.021): M.rond("rail",a,b,r,m["ch"],n=32)
def loc(s,x,n,u,parent=None): return s.H+s.r.Rb@V((x,-n,u))
@exo("hip-thrust-guide","m-hip-thrust-guide")
class HipThrustGuide(Corps):
    """hip thrust à pile : haut du dos sur l'appui, le rouleau sur les hanches monte avec son levier"""
    fort=("grand_fessier",); aide=("ischios","droit_femoral","vaste"); vue=(64,10,5.,(0,0,.6),80); taille=(1080,900); C=V((0,.420,.560)); A=(-38,-90); PV=V((0,-.900,.700)); HP=.28; DO=.088; RO=.066
    def H_(s,a): return s.C-rx(D(a))@V((0,s.DO,.385))
    def rouleau(s,a): return s.H_(a)+rx(D(a))@V((0,-(.108+s.RO),.035))
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; s.lev=tourpile(-.92,-.20,-math.pi/2,h=1.66,plaques=20,choisies=9); yb=s.C.y
        M.tourne("appui",(-.27,yb+.095,s.C.z-.095),(.27,yb+.095,s.C.z-.095),[(0,.085),(.010,.096),(.030,.100),(.510,.100),(.530,.096),(.540,.085)],m["cu"],None,64); tube_([(0,yb+.10,s.C.z-.19),(0,yb+.14,.30),(0,yb+.20,.06)],.066,.085,m,n=30); strie((0,-.300,.048),.62,.44,.022,m)
        for g in (1,-1): tube_([(g*.360,-1.05,.05),(g*.360,-.2,.05),(g*.360,.72,.05)],.060,.080,m,haut=(0,0,1),n=5,bouts=ca); [patin(g*.360,y,m) for y in (-1.0,.67)]; tube_([(g*.360,-.96,.06),(g*.360,-.93,.40),(g*.360,s.PV.y,s.PV.z+.03)],.055,.075,m,n=10); M.rond("arbre",(g*.27,s.PV.y,s.PV.z),(g*.395,s.PV.y,s.PV.z),.025,ch,n=34); carre((g*.03,-.11,.05),(g*.36,-.11,.05),.05,.05,m,haut=(0,0,1))
        for y in (-.98,.62): carre((-.36,y,.05),(.36,y,.05),.055,.070,m,haut=(0,0,1))
        carre((-.36,-.47,.05),(.36,-.47,.05),.055,.05,m,haut=(0,0,1)); tube_([(-.88,-.20,.10),(-.60,-.20,.10),(-.36,-.20,.08)],.07,.10,m,haut=(0,0,1)); tube_([(-.88,-.40,.62),(-.60,-.70,.66),(-.40,-.89,.69)],.05,.07,m); came(m,(-.465,s.PV.y,s.PV.z),(-.435,s.PV.y,s.PV.z),.12)
        r0=s.rouleau(s.A[0]); s.a0=math.atan2(r0.z-s.PV.z,r0.y-s.PV.y); L=s.L=vide("levier",loc=s.PV); R=(V((0,r0.y,r0.z))-s.PV).length; s.R=R
        for g in (1,-1): M.rond("moyeu",(g*.285,0,0),(g*.335,0,0),.046,no,L,n=44); M.balaye("bras",[(g*.310,0,0),(g*.310,R*.35,.045),(g*.310,R*.75,.050),(g*.310,R,0)],.040,.060,no,L,haut=(1,0,0),n=40,ns=26,r=.012); boudin((g*.012,R,0),(g*.262,R,0),s.RO,m,L)
        M.rond("axe_r",(-.325,R,0),(.325,R,0),.016,ch,L,n=26); carre((-.31,R*.30,.04),(.31,R*.30,.04),.045,.045,m,L,haut=(0,1,0))
    def corps(s,q):
        a=mel(*s.A,q); R=rx(D(a)); d=s.buste(s.H_(a),a,dos=(0,0,0,1,2),cou=mel(8,24,q),tete=mel(6,14,q)); s.epaules(mel(4,0,q),0); H1=s.H_(s.A[1]); r=s.rouleau(a); d["a"]=math.atan2(r.z-s.PV.z,r.y-s.PV.y)
        for c,g in (("L",1),("R",-1)): s.pied(d,c,(g*.165,H1.y-.440,.125),tourne=12,genou=(.22,-.6,1)); G=r+X*g*.290; s.tient(d,c,G,(g,0,0),(.75,.55,-.35),r=.0172)
        return d
    def place(s,d,q): tourner(s.L,rx(d["a"])); S.monte(s.lev,s.HP*q)
class Inclinee(Corps):
    """chariot sur deux rails penchés : presse à 45° et hack squat"""
    def dirs(s): a=D(s.PENTE); return V((0,math.cos(a),math.sin(a))),V((0,-math.sin(a),math.cos(a)))
@exo("presse-45-guidee","m-presse-45-guidee")
class Presse45Guidee(Inclinee):
    """presse à 45° à pile : on est assis en bas, la plateforme monte le long des rails"""
    fort=("droit_femoral","vaste"); aide=("grand_fessier","adducteurs","ischios"); vue=(66,9,6.,(0,-.4,.8),80); taille=(1100,980); PENTE=-45; H0=V((0,.300,.420)); I0=-46; DX=.185; LE=(.560,.900); BAS=-.02; HP=.40
    def an(s,q):
        u=V((0,-math.cos(D(45)),math.sin(D(45)))); n=V((0,math.sin(D(45)),math.cos(D(45)))); return s.H0+u*mel(*s.LE,pousse(q,103,12))+n*s.BAS,u,n
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; A,u,n=s.an(0); H=s.H0; s.lev=tourpile(0,-1.56,0,h=1.98,plaques=22,choisies=11); t=D(-s.I0); ub=V((0,math.sin(t),math.cos(t))); nb=V((0,-ub.z,ub.y))
        planche("dossier",H+ub*.33-nb*.128,.360,.72,.072,plan_de(ub,nb),m,rayon=.06,taille=.9); planche("appui_tete",H+ub*.755-nb*.112,.230,.150,.072,plan_de(ub,nb),m,rayon=.05); su=rx(D(-24))@V((0,-1,0)); sn=rx(D(-24))@Z; su=V((0,-math.cos(D(24)),math.sin(D(24)))); sn=V((0,math.sin(D(24)),math.cos(D(24)))); planche("assise",H+su*.105-sn*.128,.360,.300,.072,plan_de(su,sn),m,rayon=.05)
        carre(H+ub*.02-nb*.185,H+ub*.78-nb*.175,.060,.060,m); tube_([tuple(H+ub*.50-nb*.20),(0,.86,.40),(0,.90,.06)],.060,.080,m,n=30); tube_([tuple(H-nb*.19),(0,.12,.15),(0,.10,.06)],.060,.080,m,n=20)
        for g in (1,-1):
            x=g*.330; a=H+u*.10-n*.30+X*x; b=H+u*1.52-n*.30+X*x; a.z=max(a.z,.10); rail_(a,b,m); tube_([(x,.96,.05),(x,-.3,.05),(x,-1.62,.05)],.060,.080,m,haut=(0,0,1),n=5,bouts=ca); [patin(x,y,m) for y in (.90,-1.58)]; tube_([tuple(b+u*.02),(x,-1.35,1.20),(x,-1.38,.06)],.060,.080,m,n=40); carre(a-n*.01,(x,a.y,.05),.05,.06,m)
            M.balaye("poignee",[(g*.19,H.y+.02,.235),(g*.27,H.y-.0,.245),(g*.292,H.y-.06,.33),(g*.292,H.y-.12,.42)],.034,.034,ca,n=50,ns=22); M.rond("embout",(g*.292,H.y-.1195,.419),(g*.292,H.y-.128,.433),.0190,ch,n=30)
        for y in (.90,-.60,-1.38): carre((-.33,y,.05),(.33,y,.05),.055,.070,m,haut=(0,0,1))
        carre((-.33,-1.35,1.36),(.33,-1.35,1.36),.06,.07,m,haut=(0,0,1)) if 0 else None
        L=s.L=vide("chariot",loc=(0,0,0)); R=plan_de(n,-u); Rf=Matrix((X,n*-1,u*-1)).transposed(); C=A+u*.077+n*.060; s.Rf=None
        o=strie(C,.62,.56,.026,m,R=Matrix((X,-n,-u)).transposed(),parent=L)
        for g in (1,-1): carre(C+X*g*.24+u*.045-n*.30,C+X*g*.24+u*.045+n*.26,.05,.05,m,L); carre(C+X*g*.27+u*.045-n*.32,C+X*g*.27-u*.20-n*.37,.05,.06,m,L) if 0 else None; M.tube("sabot",C+X*g*.330-u*.16-n*(C-(H+u*(C-H).dot(u)-n*.30)).dot(n),C+X*g*.330+u*.20-n*(C-(H+u*(C-H).dot(u)-n*.30)).dot(n),.080,.075,no,L,biseau=.010); carre(C+X*g*.29+u*.045-n*.26,C+X*g*.330+u*.045-n*.35,.05,.05,m,L)
        M.tube("entretoise",C-X*.27+u*.045-n*.27,C+X*.27+u*.045-n*.27,.05,.05,no,L,haut=tuple(u))
    def corps(s,q):
        A,u,n=s.an(q); d=s.buste(s.H0,s.I0,dos=(1,1,1,1,2),cou=14,tete=12); s.epaules(-4,-8); Rf=Matrix((X,-n,-u)).transposed()
        for c,g in (("L",1),("R",-1)): d["g"+c]=s.r.jambe(c,A+X*g*s.DX,Rf@Matrix.Rotation(D(g*10),3,"Z"),(g*.36,-.2,1)); s.tient(d,c,(g*.292,s.H0.y-.090,.375),(0,.55,-.83),(.6,.9,.1),r=.0172)
        d["u"]=u*(mel(*s.LE,pousse(q,103,12))-s.LE[0]); return d
    def place(s,d,q): s.L.location=d["u"]; S.monte(s.lev,s.HP*q)
@exo("hack-squat-guide","m-hack-squat-guide")
class HackSquatGuide(Inclinee):
    """hack squat à pile : dos calé sur le chariot, épaules sous les coussins, pieds sur la plateforme penchée"""
    fort=("droit_femoral","vaste"); aide=("grand_fessier","adducteurs","soleaire","jumeau"); vue=(64,9,6.,(0,0,1.),80); taille=(980,1000); I0=-32; PB=V((0,-.420,.190)); BP=24; LE=(.900,.445); DX=.170; HP=.38; vignette=.6
    def axes(s): t=D(-s.I0); return V((0,math.sin(t),math.cos(t))),V((0,-math.cos(t),math.sin(t)))
    def H_(s,q): u,n=s.axes(); return s.AN+u*mel(*s.LE,pousse(q,10,120))-n*.075
    AN=V((0,-.400,.300))
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; u,n=s.axes(); H=s.H_(0); s.lev=tourpile(-.80,.42,-math.pi/2,h=1.86,plaques=22,choisies=10); Rp=rx(-D(s.BP)); np_=Rp@Z; C=s.AN-np_*.077+Rp@V((0,-.060,0)); strie(C,.66,.52,.026,m,R=Rp)
        for g in (1,-1):
            x=g*.240; a=H-u*.58-n*.235+X*x; b=H+u*.86-n*.235+X*x; rail_(a,b,m); tube_([(x*1.3,-.78,.05),(x*1.3,.3,.05),(x*1.3,1.20,.05)],.060,.080,m,haut=(0,0,1),n=5,bouts=ca); [patin(x*1.3,y,m) for y in (-.72,1.14)]; tube_([tuple(b-u*.02),(x,1.13,1.10),(x*1.3,1.12,.06)],.060,.080,m,n=40); carre(C+X*g*.26+Rp@V((0,-.20,-.03)),(g*.26,C.y-.20,.05),.05,.05,m); carre(a+u*.02,(x,a.y+.02,.05),.05,.06,m)
        for y in (-.66,.10,1.08): carre((-.31,y,.05),(.31,y,.05),.055,.070,m,haut=(0,0,1))
        carre(H+u*.84-n*.235-X*.24,H+u*.84-n*.235+X*.24,.055,.06,m,haut=(0,0,1)); tube_([(-.76,.42,.10),(-.5,.42,.10),(-.31,.42,.08)],.07,.10,m,haut=(0,0,1))
        L=s.L=vide("chariot",loc=(0,0,0)); w=lambda x,nn,uu: H+u*uu+n*nn+X*x; planche("dossier",w(0,-.128,.250),.350,.80,.070,plan_de(u,n),m,L,rayon=.06,taille=.86); planche("appui_tete",w(0,-.120,.745),.220,.150,.070,plan_de(u,n),m,L,rayon=.05); carre(w(0,-.19,-.10),w(0,-.19,.80),.060,.055,m,L)
        for g in (1,-1):
            planche("epauliere",w(g*.150,.030,.590),.105,.270,.080,Matrix((X,-n,u)).transposed(),m,L,rayon=.035); M.tube("porte",w(g*.150,-.160,.645),w(g*.150,.120,.645),.050,.030,no,L); M.balaye("poignee",[w(g*.160,.110,.645),w(g*.200,.160,.640),w(g*.260,.180,.630),w(g*.375,.180,.620)],.0345,.0345,ca,L,n=50,ns=22); M.rond("embout",w(g*.373,.180,.620),w(g*.389,.180,.619),.0195,ch,L,n=30)
            for uu in (-.02,.52): M.tube("sabot",w(g*.240,-.235,uu-.06),w(g*.240,-.235,uu+.06),.075,.070,no,L,biseau=.010); carre(w(g*.02,-.205,uu),w(g*.22,-.225,uu),.045,.050,m,L,haut=tuple(u))
    def corps(s,q):
        u,n=s.axes(); H=s.H_(q); d=s.buste(H,s.I0,dos=(0,0,0,0,1),cou=4,tete=3); s.epaules(2,-3); Rp=rx(-D(s.BP)); w=lambda x,nn,uu: H+u*uu+n*nn+X*x
        for c,g in (("L",1),("R",-1)): s.pied(d,c,s.AN+X*g*s.DX,tourne=12,plat=s.BP,genou=(.34,-1,.45)); s.tient(d,c,w(g*.315,.180,.625),(g,0,-.05),(.55,.35,-.9),r=.0172)
        d["dh"]=H-s.H_(0); return d
    def place(s,d,q): s.L.location=d["dh"]; S.monte(s.lev,s.HP*(1-pousse(q,10,120)))
@exo("power-runner","m-power-runner")
class PowerRunner(Corps):
    """poussée de sprint : buste penché contre l'appui, une jambe pousse la pédale en arrière jusqu'à s'aligner avec le buste (Panatta)"""
    fort=("droit_femoral","vaste","grand_fessier"); aide=("ischios","soleaire","jumeau"); cote="L"; vue=(104,9,6.,(0,0,.9),80); taille=(1180,920); H0=V((0,.060,1.000)); I0=36; PV=V((0,.568,1.238)); R0=.957
    def pedale(s,q):
        """cheville gauche : de genou haut devant à la jambe tendue en arrière, autour de l'axe du levier"""
        a=D(mel(*s.ANG,q)); return s.PV+V((0,-math.cos(a),-math.sin(a)))*s.R0,a
    ANG=(56.,91.)
    def appui(s,m):
        no,ca,ch=m["no"],m["ca"],m["ch"]; R=rx(D(s.I0)); u=R@Z; n=R@V((0,-1,0)); H=s.H0; C=H+u*.300+n*.165; planche("buste",C,.300,.420,.075,plan_de(u,-n),m,rayon=.055); M.tole("tole",[C+X*a+u*b+n*.044 for a,b in ((-.10,-.17),(.10,-.17),(.10,.17),(-.10,.17))],.010,no)
        for g in (1,-1): tube_([tuple(C+n*.07+X*g*.05),(g*.13,C.y-.14,C.z-.36),(g*.235,C.y-.13,.06)],.055,.075,m,n=50); M.balaye("poignee",[tuple(C+u*.15+n*.06+X*g*.06),tuple(C+u*.20+n*.10+X*g*.22),tuple(C+u*.15+n*.20+X*g*.245),tuple(C+u*.17+n*.235+X*g*.245),tuple(C+u*.335+n*.235+X*g*.245)],.0346,.0346,ca,n=60,ns=22); M.rond("embout",C+u*.333+n*.235+X*g*.245,C+u*.349+n*.235+X*g*.245,.0195,ch,n=30)
        s.Gp={g:C+u*.262+n*.235+X*g*.245 for g in (1,-1)}; s.nG=u; yb=C.y-.13
        carre((-.235,yb,.05),(.235,yb,.05),.06,.08,m,haut=(0,0,1)); strie((-.10,.10,.060),.34,.66,.022,m)
        for g in (1,-1): tube_([(g*.300,yb-.06,.05),(g*.300,.5,.05),(g*.300,1.12,.05)],.060,.080,m,haut=(0,0,1),n=5,bouts=ca); [patin(g*.300,y,m) for y in (yb,1.07)]
        for y in (-.16,.36,1.05): carre((-.30,y,.045),(.30,y,.045),.05,.05,m,haut=(0,0,1))
        for g in (1,-1): tube_([(g*.300,1.06,.06),(g*.285,.98,.70),(g*.225,.80,1.12),(g*.215,s.PV.y,s.PV.z+.02)],.060,.080,m,n=20)
        M.rond("arbre",(-.245,s.PV.y,s.PV.z),(.245,s.PV.y,s.PV.z),.025,ch,n=34)
    def mat(s):
        m=mm(); s.appui(m); no,ca,ch=m["no"],m["ca"],m["ch"]; s.L={}; A0,a0=s.pedale(0)
        for g in (1,-1):
            L=s.L[g]=vide("pedale",loc=s.PV); x=g*.118; r=s.R0; M.rond("moyeu",(x-.040,0,0),(x+.040,0,0),.046,no,L,n=44)      # dessiné vers l'avant (-y), horizontal
            M.balaye("bras",[(x,0,0),(x,-r*.35,-.040),(x,-r*.72,-.085),(x,-r*.90,-.130),(x,-r+.01,-.115)],.048,.062,no,L,haut=(1,0,0),n=60,ns=26,r=.014); s.pied_(m,L,x,r); s.charge(m,L,g,x,r)
    def pied_(s,m,L,x,r):
        q0=s.pedale(0)[1]; f=s.FR; R=rx(-q0)@rx(-D(f)) ; n=R@Z; c=V((x,-r,0))-n*.077+R@V((0,-.055,0)); strie(c,.150,.300,.022,m,R=R,parent=L); 
    FR=-40.
    def charge(s,m,L,g,x,r): corne((x+g*.030,-r*.40,-.050),(g,0,0),m,L,n=1,ray=.150,L=.13)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.buste(s.H0,s.I0,dos=(-1,-1,-1,-1,-1),cou=-18,tete=-12); s.epaules(14,2); A,a=s.pedale(q); a0=D(s.ANG[0])
        d["gL"]=s.r.jambe("L",A+X*.118,rx(a-a0)@rx(-D(s.FR)),(.10,-1,.6)); s.pied(d,"R",(-.118,.215,.147),tourne=4,genou=(.10,-1,.2)); d["a"]=a
        for c,g in (("L",1),("R",-1)): s.tient(d,c,s.Gp[g],s.nG*-1,(.8,.55,-.5),r=.0173)
        return d
    def place(s,d,q): tourner(s.L[1],rx(d["a"])); tourner(s.L[-1],rx(D(s.ANG[0])))
@exo("power-runner-guide","m-power-runner-guide")
class PowerRunnerGuide(Pile,PowerRunner):
    TO=(-.88,.55,-math.pi/2); HT=1.90; POU=(([(-.84,.55,.10),(-.5,.55,.10),(-.30,.55,.08)],.07,.10),([(-.84,.55,1.22),(-.50,.56,1.235),(-.245,.568,1.238)],.05,.07)); HP=.34
    def charge(s,m,L,g,x,r): pass
@exo("kickback-disques","m-kickback-disques")
class KickbackDisques(Corps):
    """extension de hanche : buste penché calé, un pied pousse la plaque en arrière et vers le haut, genou presque fixe (GluteBuilder)"""
    fort=("grand_fessier",); aide=("ischios",); cote="L"; vue=(152,13,6.,(0,0,.9),80); taille=(900,960); H0=V((0,.030,.985)); I0=52; XC=.300; AC=(38.,-38.); GE=(58.,30.)
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; R=rx(D(s.I0)); u=R@Z; n=R@V((0,-1,0)); H=s.H0; C=H+u*.300+n*.165; planche("buste",C,.300,.440,.075,plan_de(u,-n),m,rayon=.055); M.tole("tole",[C+X*a+u*b+n*.044 for a,b in ((-.10,-.17),(.10,-.17),(.10,.17),(-.10,.17))],.010,no); tube_([tuple(C+n*.07),(0,C.y-.03,.50),(0,C.y-.06,.06)],.070,.095,m,n=40)
        for g in (1,-1): M.balaye("poignee",[tuple(C+u*.12+n*.07+X*g*.03),tuple(C+u*.16+n*.12+X*g*.19),tuple(C+u*.13+n*.20+X*g*.215),tuple(C+u*.15+n*.235+X*g*.215),tuple(C+u*.315+n*.235+X*g*.215)],.0346,.0346,ca,n=60,ns=22); M.rond("embout",C+u*.313+n*.235+X*g*.215,C+u*.329+n*.235+X*g*.215,.0195,ch,n=30)
        s.Gp={g:C+u*.242+n*.235+X*g*.215 for g in (1,-1)}; s.nG=u; yb=C.y-.06; tube_([(0,yb-.05,.055),(0,.3,.055),(0,.80,.055)],.066,.085,m,n=5,bouts=ca)
        for y,w in ((yb,.34),(.74,.36)): tube_([(-w,y,.055),(0,y,.055),(w,y,.055)],.062,.085,m,haut=(0,0,1),n=6,bouts=ca); [patin(g*(w-.05),y,m) for g in (1,-1)]
        strie((-.155,.02,.050),.24,.56,.022,m); x=s.XC; h=s.H0; tube_([(x+.085,-.18,.055),(x+.085,-.10,.50),(x+.085,h.y,h.z+.035)],.055,.078,m,n=10); tube_([(0,-.18,.055),(x+.085,-.18,.055)],.06,.08,m,haut=(0,0,1),n=3,bouts=ca)
        L=s.L=vide("levier",loc=(0,h.y,h.z)); M.rond("arbre",(x-.05,h.y,h.z),(x+.13,h.y,h.z),.025,ch,n=34); M.rond("moyeu",(x-.033,0,0),(x+.030,0,0),.048,no,L,n=44)
        an,a=s.chev(0); R0=rx(D(s.AC[0])).inverted() if 0 else rx(D(s.AC[0])); loc_=R0@(an-V((0,h.y,h.z))); s.l0=loc_; z=loc_.z; y=loc_.y; n2=(R0@rx(-D(s.pl(0))))@Z; c=V((.100,y,z))-n2*.077+(R0@rx(-D(s.pl(0))))@V((0,-.055,0)); M.balaye("bras",[(x,0,0),(x,y*.4,z*.45),(x,y+.02,z*.80),(x-.02,y+.05,z-.05),(x-.10,y+.05,z-.115)],.046,.060,no,L,haut=(1,0,0),n=70,ns=26,r=.014); strie(c,.170,.310,.022,m,R=R0@rx(-D(s.pl(0))),parent=L); corne((x+.030,y*.28,z*.45),(1,0,0),m,L,n=2,ray=.150,L=.16)
    def pl(s,q): return mel(s.AC[0]-s.GE[0],s.AC[0]-s.GE[0],q)+4
    def chev(s,q):
        """cheville : portée par le levier, à distance fixe de la hanche"""
        a0=s.AC[0]; g=s.GE[0]; k=dire(a0)*.4555+dire(a0-g)*.4536; r=rx(-D(mel(*s.AC,q)-a0))@k; return V((0,s.H0.y,s.H0.z))+r,mel(*s.AC,q)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.buste(s.H0,s.I0,dos=(-1,-1,-1,-1,-1),cou=-22,tete=-14); s.epaules(14,2); A,a=s.chev(q); Rr=rx(-D(a-s.AC[0])); d["gL"]=s.r.jambe("L",A+X*.100,Rr@rx(-D(s.pl(0))),Rr@V((.10,-1,.4))); s.pied(d,"R",(-.115,.030,.126),tourne=5,genou=(.10,-1,.1)); d["a"]=a
        for c,g in (("L",1),("R",-1)): s.tient(d,c,s.Gp[g],s.nG*-1,(.8,.6,-.4),r=.0173)
        return d
    def place(s,d,q): tourner(s.L,rx(-D(d["a"])))
