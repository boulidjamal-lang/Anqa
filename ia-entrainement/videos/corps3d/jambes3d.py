"""Machines des salles pour les jambes (photos Matrix Magnum, Hammer Strength, Technogym)."""
from pieces3d import *
def rx(a): return Matrix.Rotation(a,3,"X")
class Corps(Assis):
    """poses de jambes : bassin et buste donnés, pieds posés, mains sur des prises"""
    lev=None
    def buste(s,H,incl,dos=(0,0,0,0,0),cou=0.,tete=0.,**k): s.r.neuf(); s.r.tronc(H,D(incl),dos=[D(a) for a in dos],cou=D(cou),tete=D(tete),**k); s.H=V(H); return {"G":{},"N":{}}
    def T(s,x,n,u): """point du buste droit : x à gauche, n devant, u au-dessus des hanches""" ; return s.H+s.r.Rb@V((x,-n,u))
    def pied(s,d,c,an,tourne=0.,plat=0.,genou=(.18,-1,.05)):
        """plat : pointe levée (deg) ; tourne : pointe vers l'extérieur"""
        g=1 if c=="L" else -1; d["g"+c]=s.r.jambe(c,an,Matrix.Rotation(D(g*tourne),3,"Z")@rx(-D(plat)),(g*genou[0],genou[1],genou[2])); return d["g"+c]
    def segment(s,d,c,K,ang,cheville=0.,x=0.,Lg=.4536):
        """jambe donnée par son genou et l'angle du tibia (0 : vers le bas, 90 : devant) ; cheville > 0 : pointe vers le tibia"""
        g=1 if c=="L" else -1; u=dire(ang,g*x); an=V(K)+u*Lg; s.r.suit("pelvis."+c); d["g"+c]=s.r.jambe(c,an,rx(-D(ang+cheville)),V(K)-(s.r.porte("upperleg01."+c).translation+an)/2); return u
    def tient(s,d,c,G,axe,pole,r=.0175,**k): g=1 if c=="L" else -1; return s.main(d,c,G,V(axe),None,(g*pole[0],pole[1],pole[2]),r,**k)
    def a_plat(s,d,c,G,axe,vers,pole,ep=0.,paume=.016): g=1 if c=="L" else -1; d["b"+c]=s.r.bras(c,V(G),V(axe),V(vers),(g*pole[0],pole[1],pole[2]),r=ep,paume=paume,libre=True)
def bras_tendus(s,d,tendu=.988,lim=(-30.,55.)):
    """les mains sur un levier qui tourne en P : l'angle du levier qui laisse les bras tendus sous les épaules"""
    r=s.r; A=r.porte("upperarm01.L").translation; La,Lf=r.longs("L")
    def ou(a): a=D(a); ax=V((0,math.cos(a),-math.sin(a))); G=s.P+ax*s.GR+X*s.XG; v=(G-A).normalized(); W=G-r.prise("L",ax,v,.0175); return (W-A).length-(La+Lf)*tendu,a,ax,G
    lo,hi=lim
    for _ in range(40):
        c=(lo+hi)/2
        if ou(c)[0]>0: hi=c
        else: lo=c
    _,a,ax,G=ou((lo+hi)/2); d["a"]=a
    for c,g in (("L",1),("R",-1)): s.tient(d,c,V((g*G.x,G.y,G.z)),ax,(.45,.9,-.1),r=.0175)
    return d
@exo("v-squat","m-v-squat")
class VSquat(Corps):
    """dos calé, épaules sous les coussins : tout le chariot bascule autour d'un axe loin derrière (Hammer Strength V-Squat)"""
    fort=("droit_femoral","vaste","grand_fessier"); aide=("adducteurs","ischios"); vue=(52,9,6.,(0,0,1.),80); taille=(980,980); P=V((0,1.130,.840)); T=17.5; H0=V((0,-.005,1.290)); I0=-5; PL=V((0,-.330,.375)); BP=10
    def R(s,q): return rx(D(s.T)*q)
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; R0=rx(D(s.I0)); L=s.L=vide("chariot",loc=s.P); w=lambda x,n,u: s.H0+R0@V((x,-n,u))-s.P; U=R0@Z; N=R0@V((0,-1,0))
        planche("dossier_bas",w(0,-.122,.085),.330,.400,.070,plan_de(U,N),m,L,rayon=.06,taille=.86); planche("dossier_haut",w(0,-.122,.520),.240,.440,.070,plan_de(U,N),m,L,rayon=.045,taille=.9); M.tole("tole_dos",[w(a,-.162,b) for a,b in ((-.07,-.08),(.07,-.08),(.07,.72),(-.07,.72))],.010,no,L)
        for g in (1,-1):
            planche("epauliere",w(g*.155,.040,.598),.105,.270,.085,Matrix(((1,0,0),tuple(-N),tuple(U))).transposed() if 0 else Matrix((X,-N,U)).transposed(),m,L,rayon=.035); M.tube("porte",w(g*.155,-.150,.655),w(g*.155,.130,.655),.050,.030,no,L); M.balaye("poignee",[w(g*.165,.120,.655),w(g*.200,.172,.650),w(g*.260,.190,.640),w(g*.375,.190,.630)],.0345,.0345,ca,L,n=50,ns=22); M.rond("embout",w(g*.373,.190,.630),w(g*.388,.190,.6288),.0190,ch,L,n=30)
            tube_([w(g*.085,-.190,-.060),w(g*.120,-.300,-.130),w(g*.235,-.700,-.300),V((g*.255,-.02,-.02))],.052,.070,m,L,n=70); tube_([w(g*.085,-.180,.640),w(g*.110,-.360,.560),w(g*.215,-.640,.130),w(g*.250,-.900,-.240)],.050,.062,m,L,n=80); M.rond("moyeu",(g*.215,0,0),(g*.295,0,0),.050,no,L,n=44); corne(w(g*.270,-.560,-.215),(g,0,0),m,L,n=2)
        M.tube("entretoise",w(-.20,-.640,-.262),w(.20,-.640,-.262),.050,.060,no,L); M.tube("entretoise",w(-.10,-.185,.30),w(.10,-.185,.30),.050,.050,no,L); tube_([w(0,-.185,.68),w(0,-.185,.25),w(0,-.185,-.10)],.050,.060,m,L,n=6)
        # bâti au sol, montants de l'axe, butée
        M.rond("arbre",s.P-X*.335,s.P+X*.335,.022,ch,n=32); carre((0,-.60,.045),(0,1.38,.045),.065,.060,m,bouts=ca)
        for g in (1,-1): carre((g*.325,1.34,.05),(g*.325,1.10,.880),.060,.060,m); carre((g*.325,.62,.05),(g*.325,1.12,.850),.055,.055,m); carre((g*.325,.30,.045),(g*.325,1.36,.045),.060,.055,m); [corne((g*.358,1.27,.33),(g,0,0),m,n=1)]; carre((g*.325,.34,.05),(g*.325,.52,.66),.050,.055,m); carre((g*.325,.50,.66),(g*.325,1.02,.72),.050,.055,m)
        for y,w_ in ((.33,.36),(1.33,.36)): carre((-w_,y,.045),(w_,y,.045),.060,.055,m,haut=(0,0,1)); [patin(g*(w_-.02),y,m) for g in (1,-1)]
        Rp=rx(-D(s.BP)); strie(s.PL,.78,.56,.022,m,R=Rp); M.tube("cadre_pf",s.PL+Rp@V((-.33,.20,-.05)),s.PL+Rp@V((.33,.20,-.05)),.05,.05,no); M.tube("cadre_pf",s.PL+Rp@V((-.33,-.20,-.05)),s.PL+Rp@V((.33,-.20,-.05)),.05,.05,no)
        for g in (1,-1): carre((g*.30,-.12,.045),tuple(s.PL+Rp@V((g*.30,.20,-.06))),.050,.050,m); carre((g*.30,-.56,.045),tuple(s.PL+Rp@V((g*.30,-.20,-.06))),.050,.050,m); carre((g*.30,-.60,.045),(g*.30,-.06,.045),.05,.05,m)
        carre((-.34,-.57,.045),(.34,-.57,.045),.055,.050,m,haut=(0,0,1),bouts=ca)
    def corps(s,q):
        R=s.R(q); H=s.P+R@(s.H0-s.P); d=s.buste(H,s.I0+s.T*q,dos=(0,0,0,0,1),cou=mel(2,-5,q),tete=mel(1,-7,q)); s.epaules(2,-3); Rp=rx(-D(s.BP)); n=Rp@Z
        for c,g in (("L",1),("R",-1)): s.pied(d,c,s.PL+Rp@V((g*.185,.055,0))+n*.077,tourne=14,plat=s.BP,genou=(.34,-1,.35))
        w=lambda x,n,u: s.P+R@(s.H0+rx(D(s.I0))@V((x,-n,u))-s.P)
        for c,g in (("L",1),("R",-1)): s.tient(d,c,w(g*.315,.190,.635),R@V((g,0,-.08)),(.55,.35,-.9),r=.0172)
        return d
    def place(s,d,q): tourner(s.L,s.R(q))
class Poignees(Corps):
    """machine à poignées : deux grands bras articulés devant, on se tient entre les deux (Hammer Strength Squat Lunge, Matrix Magnum PL79)"""
    P=V((0,-1.300,.990)); XG=.285; GR=1.262; BAS=True
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; L=s.L=vide("leviers",loc=s.P); p=lambda x,y,z: V((x,y,z))      # le levier est dessiné à l'horizontale
        M.rond("arbre",s.P-X*.46,s.P+X*.46,.024,ch,n=32)
        for y,z in ((.10,.0),(.36,.0)): M.tube("entretoise",p(-.38,y,z),p(.38,y,z),.045,.045,no,L)
        for g in (1,-1):
            M.rond("moyeu",(g*.365,0,0),(g*.440,0,0),.046,no,L,n=44); M.tube("bras",p(g*.400,-.05,0),p(g*.400,.92,0),.055,.075,no,L,haut=(1,0,0),biseau=.009); M.tube("montant",p(g*.400,.885,.090),p(g*.400,.885,-.420),.055,.070,no,L,haut=(1,0,0),biseau=.009)
            M.balaye("poignee",[p(g*.395,.890,.045),p(g*.345,.930,.030),p(g*s.XG,1.020,.010),p(g*s.XG,1.120,.003),p(g*s.XG,1.395,-.005)],.0350,.0350,ca,L,n=80,ns=24); M.rond("embout",p(g*s.XG,1.393,-.005),p(g*s.XG,1.409,-.0055),.0195,ch,L,n=32)
            M.balaye("poignee2",[p(g*.395,.890,-.290),p(g*.345,.930,-.300),p(g*s.XG,1.020,-.315),p(g*s.XG,1.120,-.320),p(g*s.XG,1.300,-.325)],.0350,.0350,ca,L,n=70,ns=24); M.rond("embout",p(g*s.XG,1.298,-.325),p(g*s.XG,1.314,-.3255),.0195,ch,L,n=32); corne(p(g*.430,.845,-.235),(g,0,0),m,L,n=2)
            carre((g*.400,-1.58,.045),(g*.400,-.52,.045),.060,.055,m); carre((g*.400,-1.50,.05),(g*.400,-1.305,1.045),.060,.065,m); carre((g*.400,-.80,.05),(g*.400,-1.270,.900),.055,.060,m); [patin(g*.400,y,m) for y in (-1.54,-.55)]; carre((g*.400,-.57,.05),(g*.400,-.57,.245),.055,.060,m); M.tube("butee",(g*.400,-.57,.240),(g*.400,-.57,.285),.050,.055,ca,haut=(0,1,0),biseau=.008); corne((g*.430,-1.44,.42),(g,0,0),m,n=0); M.tole("patte",M.coins([(g*.445,-1.36,1.055),(g*.445,-1.24,1.055),(g*.445,-1.24,.920),(g*.445,-1.36,.920)],.02),.012,no)
        for y,z in ((-1.56,.045),(-1.46,.52)): carre((-.40,y,z),(.40,y,z),.055,.060,m,haut=(0,0,1))
    def place(s,d,q): tourner(s.L,rx(-d["a"]))
@exo("squat-poignees","m-squat-poignees")
class SquatPoignees(Poignees):
    fort=("droit_femoral","vaste","grand_fessier"); aide=("adducteurs","ischios"); vue=(132,8,6.,(0,0,1.),80); taille=(1040,900)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); k=math.sin(math.pi*q)*.02; d=s.buste((0,m(.005,.265)+k,m(.957,.520)),m(5,37),dos=(0,m(0,-1),m(0,-1),m(0,-1),m(0,-1)),cou=m(1,-16),tete=m(0,-10)); s.epaules(m(0,5),m(-4,-4))
        for c,g in (("L",1),("R",-1)): s.pied(d,c,(g*.170,.010,.077),tourne=14,genou=(.36,-1,.3))
        return bras_tendus(s,d)
@exo("fente-poignees","m-fente-poignees")
class FentePoignees(Poignees):
    fort=("droit_femoral","vaste","grand_fessier"); aide=("ischios","adducteurs"); vue=(118,7,6.,(0,0,1.),80); taille=(1040,900)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.buste((0,.010,m(.862,.560)),m(3,7),cou=m(1,-3),tete=m(0,-2)); s.epaules(m(0,5),m(-4,-5)); s.pied(d,"L",(.105,-.325,.077),tourne=3,genou=(.05,-1,.1))
        t=m(38,62); R=rx(D(t)); f=R@V((0,-.140,-.058)); an=V((-.105,.455,.012))-f; d["gR"]=s.r.jambe("R",an,R,(-.05,-1,-.35)); return bras_tendus(s,d)
@exo("souleve-de-terre","m-souleve-de-terre")
class SouleveDeTerre(Corps):
    """soulevé de terre : un grand bras en U articulé devant, poignées de chaque côté des jambes (Technogym)"""
    fort=("ischios","grand_fessier"); aide=("droit_femoral","vaste","lombaires","dorsal","trapeze_haut"); vue=(124,9,6.,(0,0,1.),80); taille=(1000,920); P=V((0,-1.150,.640)); GR=1.125; XG=.300
    def mat(s):
        m=mm(); no,ca,ch,cp=m["no"],m["ca"],m["ch"],m["cap"]; L=s.L=vide("u",loc=s.P); M.rond("arbre",s.P-X*.24,s.P+X*.24,.030,ch,n=36); M.rond("moyeu",(-.155,0,0),(.155,0,0),.062,no,L,n=52)
        D0=[(.150,-.075),(.165,.060),(.255,.200),(.385,.340),(.405,.520),(.385,.700),(.345,.860)]; D1=[(.255,.870),(.285,.700),(.290,.530),(.265,.420),(.180,.335),(0,.315)]; c=[(p.x,p.y) for p in M.spl([(a,b,0) for a,b in D0],34)]+[(p.x,p.y) for p in M.spl([(a,b,0) for a,b in D1],30)]
        M.tole("u",[V((a,b,0)) for a,b in c]+[V((-a,b,0)) for a,b in reversed(c[:-1])],.075,cp,L,biseau=.014)
        for g in (1,-1):
            M.rond("bague",(g*s.XG,.845,-.002),(g*s.XG,.885,-.002),.030,no,L,n=40); M.rond("tige",(g*s.XG,.87,0),(g*s.XG,1.235,0),.0150,ch,L,n=30); M.poignee("prise",(g*s.XG,1.030,0),(g*s.XG,1.222,0),.0168,ca,L,16); M.rond("embout",(g*s.XG,1.220,0),(g*s.XG,1.238,0),.0200,ch,L,n=32); corne((g*.375,.690,0),(g,0,0),m,L,n=2,ray=.165)
            M.balaye("poignee2",[(g*.325,.855,-.03),(g*.325,.90,-.155),(g*s.XG,.98,-.185),(g*s.XG,1.16,-.185)],.030,.030,ch,L,n=50,ns=20)
            tube_([(g*.205,-1.150,.640),(g*.215,-1.155,.400),(g*.245,-1.190,.055)],.060,.095,m); tube_([(g*.245,-1.42,.055),(g*.330,-1.30,.055),(g*.395,-1.00,.055),(g*.400,-.62,.055)],.062,.078,m,haut=(0,0,1),n=70,bouts=None); M.rond("bouchon",(g*.400,-.640,.055),(g*.400,-.605,.055),.044,ca,n=40); tube_([(g*.400,-.72,.07),(g*.400,-.72,.235)],.055,.070,m,n=4); M.tube("butee",(g*.400,-.72,.232),(g*.400,-.72,.270),.055,.060,ca,haut=(0,1,0),biseau=.008); corne((g*.245,-1.20,.24),(g,0,0),m,n=0)
        tube_([(-.245,-1.42,.055),(0,-1.45,.055),(.245,-1.42,.055)],.062,.078,m,haut=(0,0,1)); tube_([(-.395,-.98,.055),(0,-.98,.055),(.395,-.98,.055)],.055,.070,m,haut=(0,0,1),n=6); strie((0,.020,.030),.90,.90,.030,m); tube_([(0,-.98,.045),(0,-.42,.045)],.070,.050,m,n=4)
    def place(s,d,q): tourner(s.L,rx(-d["a"]))
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); k=math.sin(math.pi*q); d=s.buste((0,m(.310,.000)-.03*k,m(.655,.985)+.02*k),m(53,-1)+5*k,dos=(m(-1,0),m(-2,0),m(-2,0),m(-1,0),m(0,0)),cou=m(-18,1),tete=m(-12,0)); s.epaules(m(6,-4),m(-3,-5))
        for c,g in (("L",1),("R",-1)): s.pied(d,c,(g*.140,.040,.107),tourne=9,genou=(.22,-1,.2))
        return bras_tendus(s,d)
@exo("extension-inclinee","m-extension-jambes-inclinee")
class ExtensionInclinee(Corps):
    """extension des jambes, dossier très incliné : l'axe passe par les genoux, le rouleau pousse devant les chevilles (Matrix Magnum PL73)"""
    fort=("droit_femoral","vaste"); aide=(); vue=(58,12,5.,(0,0,.8),80); taille=(1040,900); HZ=.650; K=V((.125,-.440,.655)); A=(-14,80.5); I0=-38
    def rouleau(s,ang): u=dire(ang); n=dire(ang+90); return V((0,s.K.y,s.K.z))+u*.375+n*.108
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; z=s.HZ-.092; planche("assise",(0,-.165,z-.033),.390,.470,.070,rx(D(-3)),m,rayon=.055,taille=1.); M.tole("sous",[(-.13,-.36,z-.062),(.13,-.36,z-.062),(.13,.04,z-.084),(-.13,.04,z-.084)],.010,no)
        t=D(-s.I0); u=V((0,math.sin(t),math.cos(t))); n=V((0,-u.z,u.y)); B=V((0,.060,z+.010)); planche("dossier",B+u*.395-n*.034,.345,.74,.072,plan_de(u,n),m,rayon=.06,taille=.74); M.tole("tole_dos",[B+u*a+X*b-n*.074 for a,b in ((.06,-.10),(.66,-.08),(.66,.08),(.06,.10))],.010,no)
        carre(B+u*.05-n*.10,B+u*.56-n*.10,.055,.060,m); tube_([tuple(B+u*.50-n*.12),(0,.60,.40),(0,.62,.06)],.060,.075,m,n=40); tube_([(0,-.14,z-.075),(0,-.14,.06)],.066,.095,m,n=6); tube_([(0,-.30,z-.10),(0,.10,z-.115)],.055,.070,m,n=6)
        tube_([(0,-.70,.055),(0,.0,.055),(0,.70,.055)],.062,.085,m,bouts=ca); tube_([(-.415,-.70,.055),(-.415,.0,.055),(-.400,.55,.055)],.058,.080,m,bouts=ca)
        for y,w in ((.62,.38),(-.52,.40)): tube_([(-w-.02,y,.055),(0,y,.055),(w*.75,y,.055)],.060,.082,m,haut=(0,0,1),n=8,bouts=ca)
        # montant de l'axe, à la droite de la personne : came, réglage, rangement
        x=-.345; tube_([(x-.055,-.300,.06),(x-.055,-.400,.52),(x-.055,-.440,.800)],.058,.082,m,n=30); M.rond("arbre",(x-.10,s.K.y,s.K.z),(x+.055,s.K.y,s.K.z),.028,ch,n=36); M.tourne("came",(x-.135,s.K.y,s.K.z),(x-.108,s.K.y,s.K.z),[(0,.125),(.005,.135),(.022,.135),(.027,.125)],no,n=64); M.rond("poignee_r",(x-.055,-.445,.80),(x-.055,-.445,.93),.016,ca,n=28); M.tourne("bouton",(x-.055,-.445,.930),(x-.055,-.445,.958),[(0,.014),(.004,.019),(.022,.019),(.028,.012)],m["ja"],n=28)
        L=s.L=vide("levier",loc=(0,s.K.y,s.K.z)); M.rond("moyeu",(x-.020,0,0),(x+.050,0,0),.050,no,L,n=44); M.tole("barre",M.coins([(x+.012,.033,.05),(x+.012,-.033,.05),(x+.012,-.033,-.43),(x+.012,.033,-.43)],.025),.030,no,L); M.tourne("cran",(x+.030,0,-.375),(x+.060,0,-.375),[(0,.015),(.006,.021),(.024,.021),(.030,.014)],m["ja"],L,28); M.rond("axe_r",(x+.01,-.108,-.375),(.235,-.108,-.375),.016,ch,L,n=24); M.tube("bras_r",(x+.012,0,-.375),(x+.012,-.108,-.375),.030,.045,no,L); boudin((-.225,-.108,-.375),(.225,-.108,-.375),.062,m,L)
        C=s.C=vide("charge_l",loc=(x-.075,s.K.y-.05,.34)); M.rond("moyeu",(-.035,0,0),(.035,0,0),.040,no,C,n=40); tube_([(x-.075,s.K.y-.05,.34),(x-.075,s.K.y-.045,.06)],.050,.070,m,n=4); M.rond("arbre",(x-.125,s.K.y-.05,.34),(x-.025,s.K.y-.05,.34),.018,ch,n=28); tube_([(0,0,0),(0,-.22,-.075),(0,-.50,-.090)],.050,.070,m,C,n=30); corne((-.030,-.47,-.090),(-1,0,0),m,C,n=2); corne((.030,-.47,-.090),(1,0,0),m,C,n=0,L=.10); s.fil=Cable()
        for g in (1,-1): w=V((0,-.866,.5)); G0=V((g*.278,-.015,z+.028)); M.balaye("poignee",[(g*.19,.095,z-.075),(g*.262,.090,z-.060),tuple(G0-w*.085),tuple(G0),tuple(G0+w*.085)],.034,.034,ca,n=50,ns=22); M.rond("embout",G0+w*.083,G0+w*.098,.0190,ch,n=30); s.zg=z+.028
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.buste((0,.020,s.HZ),s.I0,dos=(0,0,0,1,2),cou=14,tete=12); s.epaules(-6,-6); a=m(*s.A)
        for c,g in (("L",1),("R",-1)): s.segment(d,c,(g*s.K.x,s.K.y,s.K.z),a,cheville=m(-12,6)); s.tient(d,c,(g*.278,-.015,s.zg),(0,.866,-.5),(.55,.9,.1),r=.0172)
        d["a"]=a; return d
    def place(s,d,q): R=rx(-D(d["a"])); tourner(s.L,R); R2=rx(-D(34)*q); tourner(s.C,R2); P=V((-.4665,s.K.y,s.K.z)); s.fil.tend(V((-.420,s.K.y-.05,.34))+R2@V((0,-.30,-.05)),P+V((0,-.128,-.02)))
@exo("curl-genoux","m-leg-curl-genoux")
class CurlGenoux(Corps):
    """curl à genoux : cuisses contre le coussin, avant-bras posés, un levier et un rouleau derrière chaque cheville (Matrix Magnum PL72)"""
    fort=("ischios",); aide=("jumeau",); vue=(128,10,5.,(0,0,.9),80); taille=(960,920); K=V((.120,.130,.620)); A=(-12,-112); TH=7
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; tube_([(0,-.30,.05),(0,-.30,.75),(0,-.335,1.02)],.075,.110,m); M.tube("tete",(-.20,-.400,1.030),(.20,-.400,1.030),.090,.045,no,biseau=.012)
        for g in (1,-1):
            R=Matrix.Rotation(D(g*8),3,"Z")@rx(D(2)); planche("accoudoir",(g*.195,-.465,1.088),.150,.290,.066,R,m,rayon=.045); M.tole("sous",[V((g*.195,-.465,1.050))+R@V((a*.05,b*.10,0)) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))],.010,no)
            M.balaye("poignee",[(g*.06,-.430,1.030),(g*.10,-.580,1.030),(g*.150,-.700,1.060),(g*.165,-.735,1.110),(g*.165,-.745,1.170),(g*.165,-.750,1.260)],.0346,.0346,ca,n=80,ns=24); M.rond("embout",(g*.165,-.7498,1.258),(g*.165,-.7505,1.274),.0195,ch,n=30)
        th=D(s.TH); u=V((0,-math.sin(th),math.cos(th))); n=V((0,math.cos(th),math.sin(th))); B=V((0,s.K.y,s.K.z)); c=B+u*.235-n*.118; planche("cuisses",c,.420,.300,.075,Matrix((X*-1,u,n)).transposed() if 0 else plan_de(u,n),m,rayon=.05); M.tole("tole_c",[c+X*a-n*.042+u*b for a,b in ((-.15,-.11),(.15,-.11),(.15,.11),(-.15,.11))],.010,no); tube_([tuple(c-n*.045),tuple(c-n*.13-Z*.02),(0,-.30,.70)],.060,.070,m,n=24)
        planche("genoux",(0,.095,.528),.340,.190,.060,rx(D(-4)),m,rayon=.055,taille=1.); M.tole("sous",[(-.12,.03,.492),(.12,.03,.492),(.12,.16,.484),(-.12,.16,.484)],.010,no); tube_([(0,.10,.485),(0,-.02,.42),(0,-.27,.36)],.060,.075,m,n=30)
        tube_([(-.370,-.02,.700),(-.345,-.17,.715),(-.20,-.27,.700),(0,-.30,.690),(.20,-.27,.700),(.345,-.17,.715),(.370,-.02,.700)],.060,.085,m,haut=(0,0,1),n=100)
        tube_([(0,-.30,.06),(0,-.62,.055)],.066,.085,m,n=5); tube_([(-.36,-.62,.055),(0,-.62,.055),(.36,-.62,.055)],.062,.085,m,haut=(0,0,1),n=6,bouts=ca)
        for g in (1,-1): tube_([(g*.05,-.34,.058),(g*.36,-.18,.058),(g*.44,.10,.058),(g*.45,.44,.058)],.060,.085,m,haut=(0,0,1),n=60,bouts=ca); [patin(g*.45,.40,m)]; corne((g*.040,-.30,.30),(g,0,0),m,n=1,ray=.15,L=.20)
        s.L={}
        for g in (1,-1):
            x=g*.345; M.tube("patte",(x+g*.02,.02,.70),(x+g*.02,s.K.y,s.K.z),.035,.070,no); M.rond("arbre",(x-g*.02,s.K.y,s.K.z),(x+g*.075,s.K.y,s.K.z),.024,ch,n=32)
            L=s.L["L" if g>0 else "R"]=vide("levier",loc=(x,s.K.y,s.K.z)); M.rond("moyeu",(-.032,0,0),(.032,0,0),.044,no,L,n=44); M.tole("barre",M.coins([(0,.036,.045),(0,-.036,.045),(0,-.030,-.46),(0,.030,-.46)],.028),.034,no,L); M.rond("axe_r",(0,.100,-.370),(-g*.305,.100,-.370),.015,ch,L,n=24); M.tube("bras_r",(0,0,-.370),(0,.100,-.370),.034,.045,no,L); boudin((-g*.040,.100,-.370),(-g*.315,.100,-.370),.060,m,L); corne((g*.022,0,-.235),(g,0,0),m,L,n=1,ray=.150,L=.20); M.tourne("cran",(g*.018,0,-.370),(g*.048,0,-.370),[(0,.015),(.006,.021),(.024,.021),(.030,.014)],m["ja"],L,28)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); th=D(s.TH); H=V((0,s.K.y,s.K.z))+V((0,-math.sin(th),math.cos(th)))*.4555; d=s.buste(H,m(50,47),dos=(1,1,1,0,0),cou=-16,tete=-14); s.epaules(8,10); a=m(*s.A)
        for c,g in (("L",1),("R",-1)): s.segment(d,c,(g*s.K.x,s.K.y,s.K.z),a,cheville=m(-26,-6)); s.tient(d,c,(g*.165,-.7485,1.205),(0,.02,-1),(.45,.10,-1.),r=.0173)
        d["a"]=a; return d
    def place(s,d,q): [tourner(L,rx(-D(d["a"]))) for L in s.L.values()]
@exo("hip-thrust-debout","m-hip-thrust-debout")
class HipThrustDebout(Corps):
    """hip thrust debout : les hanches poussent deux boudins vers l'avant et vers le haut, mains sur l'arceau (Matrix Magnum PL82)"""
    fort=("grand_fessier",); aide=("ischios","droit_femoral","vaste"); vue=(140,9,6.,(0,0,1.),80); taille=(880,960); P=V((0,-.600,.440)); RB=.691; F=(28.0,54.1)
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; tube_([(0,-.675,.04),(0,-.675,1.0),(0,-.675,1.86)],.070,.115,m,r=.015,n=8); M.tube("chapeau",(0,-.675,1.855),(0,-.675,1.875),.074,.118,ca,haut=(1,0,0),biseau=.008); M.balaye("gousset",[(0,-.665,.30),(0,-.640,.42),(0,-.600,.44)],.070,.090,no,haut=(1,0,0),n=20,r=.014)
        for g in (1,-1): M.balaye("arceau",[(g*.030,-.660,1.72),(g*.130,-.645,1.725),(g*.225,-.585,1.71),(g*.262,-.540,1.62),(g*.250,-.530,1.42),(g*.238,-.530,1.27),(g*.200,-.565,1.205),(g*.110,-.640,1.190),(g*.030,-.660,1.190)],.0346,.0346,ca,n=130,ns=24)
        tube_([(-.42,-.675,.050),(0,-.675,.050),(.42,-.675,.050)],.062,.085,m,haut=(0,0,1),n=6,bouts=ca); tube_([(-.33,.50,.050),(0,.50,.050),(.33,.50,.050)],.062,.085,m,haut=(0,0,1),n=6,bouts=ca); tube_([(0,-.675,.060),(0,.50,.060)],.070,.085,m,n=5); [patin(g*x,y,m) for g in (1,-1) for x,y in ((.38,-.74),(.29,.50))]
        for g in (1,-1): strie((g*.215,-.060,.045),.335,.62,.018,m); M.tube("traverse",(g*.04,-.28,.018),(g*.36,-.28,.018),.045,.018,no); M.tube("traverse",(g*.04,.18,.018),(g*.36,.18,.018),.045,.018,no)
        tube_([(0,.46,.10),(0,.20,.235),(0,-.18,.380),(0,-.600,.430)],.060,.080,m,n=40); tube_([(0,.22,.24),(0,.36,.34),(0,.40,.425)],.055,.075,m,n=24); planche("siege",(0,.395,.455),.290,.250,.060,rx(D(5)),m,rayon=.045)
        M.rond("arbre",s.P-X*.085,s.P+X*.085,.022,ch,n=30); L=s.L=vide("levier",loc=s.P)      # dessiné à l'horizontale, vers la personne
        for g in (1,-1): M.tole("joue",M.coins([(g*.052,-.045,.040),(g*.052,-.045,-.040),(g*.052,.44,-.028),(g*.052,.44,.028)],.02),.014,no,L)
        M.balaye("bras",[(0,.38,.0),(0,.54,-.02),(0,.64,.0),(0,s.RB,.0)],.055,.070,no,L,haut=(1,0,0),n=30); M.rond("axe_b",(-.285,s.RB,0),(.285,s.RB,0),.016,ch,L,n=26)
        for g in (1,-1): boudin((g*.036,s.RB,0),(g*.275,s.RB,0),.078,m,L); corne((g*.060,.270,-.030),(g,0,0),m,L,n=2,ray=.150,L=.36)
    def boudin_(s,q): a=D(mel(s.F[0],s.F[1],q)); return a,s.P+V((0,math.cos(a),math.sin(a)))*s.RB
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); a,C=s.boudin_(q); o=slerp((0,-.985,.13),(0,-.998,-.06),q)*m(.200,.198); H=C-o; d=s.buste(H,m(43,-6),dos=(m(-1,0),m(-2,-1),m(-2,-1),m(-1,0),m(0,1)),cou=m(-16,3),tete=m(-12,2)); s.epaules(m(12,-4),m(4,-3)); d["a"]=a
        for c,g in (("L",1),("R",-1)): s.pied(d,c,(g*.190,-.045,.123),tourne=12,genou=(.34,-1,.2)); s.tient(d,c,(g*.2385,-.530,1.275),(0,0,-1),(.55,.55,-.6),r=.0173)
        return d
    def place(s,d,q): tourner(s.L,rx(d["a"]))
@exo("abduction-debout","m-abduction-debout")
class AbductionDebout(Corps):
    """abduction debout : chaque pied est sur un plateau qui pivote derrière le talon, un coussin pousse le côté du genou (Matrix Magnum PL75, Technogym Standing Abductor)"""
    fort=("fessier_moyen","tfl","grand_fessier"); aide=(); vue=(136,15,6.,(0,0,1.),80); taille=(900,960); PV=V((.075,.215,.150)); T=(0.,30.); ZP=.165
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; zp=s.ZP
        for g in (1,-1): tube_([(g*.30,.62,.055),(g*.285,0,.055),(g*.235,-.85,.055),(g*.190,-1.28,.055)],.062,.085,m,haut=(0,0,1),n=60)
        for y,w in ((.60,.37),(-.52,.27),(-1.24,.30)): tube_([(-w,y,.055),(0,y,.055),(w,y,.055)],.060,.082,m,haut=(0,0,1),n=8,bouts=ca)
        [patin(g*.33,.60,m) for g in (1,-1)]; [patin(g*.26,-1.24,m) for g in (1,-1)]
        strie((0,.455,.205),.60,.36,.030,m); [carre((g*.22,y,.06),(g*.22,y,.185),.055,.055,m) for g in (1,-1) for y in (.33,.57)]; M.tube("socle",(0,.16,.100),(0,.27,.100),.28,.035,no,biseau=.008,haut=(0,0,1))
        tube_([(0,-.66,.07),(0,-.690,.60),(0,-.735,1.16)],.085,.110,m,n=20); tube_([(0,-.70,.66),(0,-.98,.50),(0,-1.22,.10)],.060,.075,m,n=40); M.tube("traverse_h",(-.165,-.715,1.115),(.165,-.715,1.115),.055,.055,no)
        A=[(.150,-.690,.905),(.172,-.672,1.02),(.172,-.655,1.28),(.168,-.650,1.48),(.130,-.655,1.575),(.05,-.660,1.605)]; M.balaye("arceau",A+[(-x,y,z) for x,y,z in reversed(A)],.0346,.0346,ca,n=170,ns=24); M.balaye("arceau_b",[(.150,-.690,.905),(0,-.700,.890),(-.150,-.690,.905)],.0346,.0346,ca,n=30,ns=24)
        for g in (1,-1): corne((g*.050,-1.02,.44),(g,0,0),m,n=2,ray=.160,L=.24)
        s.L={}
        for g in (1,-1):
            p=V((g*s.PV.x,s.PV.y,s.PV.z)); M.rond("pivot",p-Z*.060,p+Z*.020,.040,no,n=40); M.rond("pivot_b",p+Z*.020,p+Z*.028,.030,ch,n=32); L=s.L[g]=vide("plateau",loc=p); l=lambda x,y,z,g=g: V((g*(x-s.PV.x),y-s.PV.y,z-s.PV.z))
            planches=M.coins([l(.022,.150,zp-.011),l(.190,.150,zp-.011),l(.215,-.300,zp-.011),l(.022,-.300,zp-.011)],.02); M.tole("plateau",planches,.022,m["an"],L,biseau=.005)
            for k in range(13): y=.120-k*.0325; M.tube("strie",l(.040,y,zp+.0008),l(.186+.0012*k,y,zp+.0008),.005,.004,ca,L,biseau=0)
            M.tube("longeron",l(.110,.15,zp-.045),l(.120,-.29,zp-.045),.060,.045,no,L); M.balaye("bras",[l(.130,-.215,zp-.045),l(.215,-.225,zp-.030),l(.285,-.230,.27),l(.318,-.222,.43),l(.300,-.200,.58),l(.282,-.190,.72)],.046,.062,no,L,haut=(0,1,0),n=90,ns=28,r=.016)
            R=Matrix((l(.10+s.PV.x,.215,.15).normalized()*0+V((0,1,0)),V((0,0,1)),V((-g,0,0)))).transposed(); a=V((0,1,0)); R=Matrix((a,Z,a.cross(Z))).transposed(); planche("coussin",l(.246,-.185,.665),.150,.300,.055,R,m,L,rayon=.045,taille=.9); M.tole("tole_c",[l(.277,-.185+b,.665+c) for b,c in ((-.05,-.11),(.05,-.11),(.05,.11),(-.05,.11))],.008,no,L)
    def Rz(s,g,q): return Matrix.Rotation(D(g*mel(*s.T,q)),3,"Z")
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.buste((0,m(.130,.118),m(1.005,.992)),m(27,26),dos=(-1,-1,-1,0,0),cou=-10,tete=-8); s.epaules(6,-2)
        for c,g in (("L",1),("R",-1)):
            p=V((g*s.PV.x,s.PV.y,s.PV.z)); R=s.Rz(g,q); an=p+R@(V((g*.118,-.020,s.ZP+.077))-p); w=D(m(7,50)); d["g"+c]=s.r.jambe(c,an,R@Matrix.Rotation(D(g*5),3,"Z"),(g*math.sin(w),-math.cos(w),.05)); s.tient(d,c,(g*.1715,-.652,1.315),(0,.03,-1),(.55,.35,-.75),r=.0173)
        return d
    def place(s,d,q): [tourner(L,s.Rz(g,q)) for g,L in s.L.items()]
class HancheMulti(Corps):
    """machine de hanche multi-directions à pile : un bras tourne autour d'un axe à hauteur de hanche (Matrix G3-S76)"""
    GX=.330; PG=50.; ZA=1.085; ZP=.115; RL=.345; LAC=0.; BX=0.
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; avant=set(bpy.data.objects); zp=s.ZP      # dessinée tournée vers la personne (+y), l'axe en x=0
        s.lev=S.colonne(-.155,h=1.95,plaques=20,choisies=7,larg=.60,vers=-1) if 0 else S.colonne(-.155,h=1.95,plaques=18,choisies=7,larg=.60,vers=1)
        M.rond("arbre",(0,-.05,s.ZA),(0,.085,s.ZA),.045,no,n=48); M.tole("platine",M.coins([(a*.265,-.058,s.ZA+b*.185) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))],.07,8),.014,m["pa"]); M.tourne("disque_p",(0,-.050,s.ZA),(0,-.030,s.ZA),[(0,.150),(.006,.158),(.020,.158)],m["cap"],n=80)
        for k in range(20): a=2*math.pi*k/20; p=V((math.cos(a)*.136,-.0302,s.ZA+math.sin(a)*.136)); M.rond("cran",p,p+Y*.0012,.0085,ca,n=16,biseau=0)
        for g in (1,-1): M.rond("rail",(g*.235,-.085,.55),(g*.235,-.085,1.52),.016,ch,n=24); M.tube("chape",(g*.235,-.085,s.ZA-.12),(g*.235,-.085,s.ZA+.12),.050,.050,no)
        tube_([(-.31,-.10,.055),(-.325,.10,.055),(-.31,.58,.055)],.070,.095,m,haut=(0,0,1),n=30); tube_([(.31,-.10,.055),(.325,.10,.055),(.31,.58,.055)],.070,.095,m,haut=(0,0,1),n=30); tube_([(-.31,.585,.055),(0,.605,.055),(.31,.585,.055)],.070,.095,m,haut=(0,0,1),n=24); strie((0,.245,zp),.60,.68,.030,m)
        for g in (1,-1): w=V((0,math.cos(D(s.PG)),math.sin(D(s.PG)))); G0=V((g*s.GX,.165,1.365)); M.balaye("guidon",[(g*.255,-.075,1.12),(g*.275,-.020,1.17),(g*(s.GX-.02),.070,1.235),tuple(G0-w*.100),tuple(G0),tuple(G0+w*.090)],.0348,.0348,ca,n=90,ns=24); M.rond("embout",G0+w*.088,G0+w*.104,.0198,ch,n=32)
        L=s.L=vide("bras",loc=(0,0,s.ZA)); M.rond("moyeu",(0,-.028,0),(0,.040,0),.058,no,L,n=48); M.tube("barre",(0,.006,.16),(0,.006,-.43),.050,.030,ch,L,haut=(0,1,0),biseau=.005); M.rond("contrepoids",(0,-.026,.185),(0,.046,.185),.070,no,L,n=52,biseau=.010); M.tube("chariot",(0,.006,-s.RL+.055),(0,.006,-s.RL-.055),.075,.060,no,L,haut=(0,1,0)); M.tourne("cran_j",(.036,.006,-s.RL),(.068,.006,-s.RL),[(0,.015),(.006,.021),(.024,.021),(.032,.014)],m["ja"],L,28); M.rond("axe_r",(0,.03,-s.RL),(0,s.BO[1],-s.RL),.015,ch,L,n=24); boudin((0,s.BO[0],-s.RL),(0,s.BO[1],-s.RL),s.RO,m,L)
        e=s.E=vide("machine",loc=s.OU,lacet=s.LAC)
        for o in set(bpy.data.objects)-avant-{e}:
            if o.parent is None: o.parent=e
    def W(s,p): return V(s.OU)+Matrix.Rotation(s.LAC,3,"Z")@V(p)
    def place(s,d,q): s.L.rotation_euler=(0,d["bras"],0); S.monte(s.lev,s.HP*q)
@exo("adduction-debout","m-adduction-debout")
class AdductionDebout(HancheMulti):
    """la jambe écartée revient vers l'autre, le rouleau pousse l'intérieur de la cuisse"""
    fort=("adducteurs",); aide=(); cote="L"; PG=76.; vue=(-66,12,6.,(0,0,1.),80); taille=(900,960); vignette=0.; HP=.16; RO=.055; BO=(.105,.330); F=(36,-3); OU=(.100,-.500,0)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.buste((0,.035,s.ZP+.960),3,cou=1,roulis=0); s.epaules(4,-2); s.pied(d,"R",(-.118,.020,s.ZP+.077),tourne=8,genou=(.15,-1,.05)); H=s.H+s.r.Rb@(s.r.t["upperleg01.L"]-s.r.mil); f=D(m(*s.F)); u=V((math.sin(f),-.235,-math.cos(f))).normalized(); an=H+u*.900; R=Matrix.Rotation(-f,3,"Y")@rx(-D(10)); d["gL"]=s.r.jambe("L",an,R,(.25,-1,.0)); d["u"]=u; s.Hl=H
        # le rouleau touche l'intérieur de la cuisse : son angle autour de l'axe de la machine
        w=V((u.x,0,u.z)).normalized(); i=V((w.z,0,-w.x)); i=i if i.x<0 else -i; A=V((s.OU[0],0,s.ZA)); C=V((H.x,0,H.z)); best=None
        for k in range(-500,901):
            a=D(k/10); c=A+V((math.sin(a),0,-math.cos(a)))*s.RL; e=abs((c-C).dot(i)-(.066+s.RO))
            if best is None or e<best[0]: best=(e,a)
        d["bras"]=-best[1]
        for c,g in (("L",1),("R",-1)): s.tient(d,c,s.W((g*s.GX,.165,1.365)),(0,-math.cos(D(s.PG)),-math.sin(D(s.PG))),(.45,.6,-.8),r=.0174)
        return d
@exo("flexion-hanche","m-flexion-hanche-debout")
class FlexionHanche(HancheMulti):
    """de profil à la machine : le genou monte jusqu'à la hanche, le rouleau sur le devant de la cuisse"""
    fort=("droit_femoral","tfl"); aide=("abdos","couturier"); cote="R+abdos"; vue=(40,10,6.,(0,0,1.),80); taille=(860,960); HP=.24; RO=.055; BO=(.215,.468); LAC=-math.pi/2; OU=(-.475,0,0); F=(4,92)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.buste((0,.0,s.ZP+.962),m(2,-3),dos=(0,0,0,0,m(0,1)),cou=m(1,4),tete=m(0,2)); s.epaules(2,-3); s.pied(d,"L",(.105,-.012,s.ZP+.077),tourne=8,genou=(.15,-1,.05)); H=s.H+s.r.Rb@(s.r.t["upperleg01.R"]-s.r.mil); f=m(*s.F); u=dire(f,-.02); K=H+u*.4555; s.segment(d,"R",K,m(-6,-2),cheville=m(0,4)); n=dire(f+90); w=(V((0,u.y,u.z))).normalized(); A=V((0,0,s.ZA)); C=V((0,H.y,H.z)); best=None
        for k in range(-200,1400):
            a=D(k/10); c=A+V((0,-math.sin(a),-math.cos(a)))*s.RL; e=abs((c-C).dot(n)-(.072+s.RO))
            if best is None or e<best[0]: best=(e,a)
        d["bras"]=-best[1]; w=Matrix.Rotation(s.LAC,3,"Z")@V((0,math.cos(D(s.PG)),math.sin(D(s.PG)))); s.tient(d,"R",s.W((s.GX,.165,1.365)),-w,(.75,.6,-.5),r=.0174); d["bL"]=s.pend("L",1)[:3]; return d
