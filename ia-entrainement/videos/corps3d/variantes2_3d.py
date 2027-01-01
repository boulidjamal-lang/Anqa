"""Machines des photos, suite : assises, debout, couchées."""
from variantes3d import *
def pousse(q,a,b):
    """part du trajet quand le genou s'ouvre à vitesse régulière, de la flexion a à la flexion b (deg)"""
    c=lambda x: math.cos(D(x)/2); return (c(a+(b-a)*q)-c(a))/(c(b)-c(a))
def levier_(s,nom,loc): L=vide(nom,loc=loc); return L
@exo("laterale-assise-disques","m-elevation-laterale-assise-disques")
class LateraleAssiseDisques(Deux):
    """assis face à la machine, coudes pliés, un boudin contre chaque bras ; les axes sont devant les épaules (Panatta)"""
    fort=("deltoide_milieu",); aide=("deltoide_avant","deltoide_arriere","trapeze_haut"); vue=(140,12,5.,(0,-.2,.8),80); taille=(960,920); e0=V((math.sin(D(14)),0,-math.cos(D(14)))); P=V((.185,-.560,1.030)); AX=(0,1,0); T=-72; G=V((.185,-.335,1.030))+e0*.262; GA=tuple(e0); RP=.0172
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; siege(.0,.470,.04,m,cote=-1); chassis(m,(.16,-1.02),w=.36); tube_([(0,-.50,.06),(0,-.54,.55),(0,-.60,.96)],.070,.090,m,n=10); tube_([(0,-.98,.06),(0,-.84,.60),(0,-.66,.98)],.062,.080,m,n=10); M.tube("tete",(-.215,-.600,1.030),(.215,-.600,1.030),.110,.090,no,biseau=.014)
        tirer3d.appui_poitrine(m,.86,h=.13); carre((0,-.16,.86),(0,-.575,.86),.050,.055,m,haut=(0,0,1)); [corne((g*.045,-.93,.34),(g,0,0),m,n=1,ray=.15,L=.18) for g in (1,-1)]
        for g,L,l in s.leviers():
            e=V((g*s.e0.x,0,s.e0.z)); k=V((g*-s.e0.z,0,g*g*s.e0.x)); k=V((-e.z*g,0,e.x*g)); p=s.pv(g); M.rond("fourreau",p+Y*.050,p-Y*.115,.052,no,n=48,biseau=.006); M.rond("arbre",(0,-.20,0),(0,.085,0),.028,ch,L,n=36); M.rond("moyeu",(0,.056,0),(0,.104,0),.050,no,L,n=44)
            M.balaye("bras",[Y*.080,e*.10+Y*.080+k*.02,e*.215+Y*.085+k*.085,e*.235+Y*.14+k*.108,e*.235+Y*.30+k*.108,e*.235+Y*.59+k*.108],.040,.040,no,L,n=100,ns=26); boudin(e*.235+Y*.455+k*.108,e*.235+Y*.640+k*.108,.056,m,L)
            M.balaye("poignee",[e*.19+k*.085+Y*.225,e*.19+k*.03+Y*.225,e*.20+Y*.225,e*.262+Y*.225,e*.335+Y*.225],.0344,.0344,ca,L,n=60,ns=22); M.rond("embout",e*.333+Y*.225,e*.348+Y*.225,.0195,ch,L,n=30)
            M.balaye("manivelle",[-Y*.165,e*.14-Y*.165,e*.27-Y*.165],.040,.060,no,L,haut=(0,1,0),n=20,ns=24,r=.012); corne(e*.255-Y*.180,(0,-1,0),m,L,n=1,ray=.140,L=.16)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.assis((0,.0,.562),2,dos=(0,0,0,1,1),cou=2,pied=(.25,-.34),ouvre=14,genou=(.45,-1,.3)); s.epaules(m(2,-3),m(-3,6))
        for c,g in (("L",1),("R",-1)): G,a=s.prise(g,q); e=s.Ro(g,q)@V((g*s.e0.x,0,s.e0.z)); s.main(d,c,G,a,None,e+Y*.25,s.RP)
        return d
@exo("mollets-debout-disques","m-mollets-debout-disques")
class MolletsDeboutDisques(Corps):
    """debout face à la machine, coussins sur les épaules, avant des pieds sur la marche ; le levier pivote devant"""
    fort=("jumeau","soleaire"); aide=(); vue=(126,8,6.,(0,-.3,.9),80); taille=(960,960); Z0=.150; A=(-15,31); P=V((0,-1.08,1.335)); SX=.118
    def haut(s,a):
        t=D(a); return -.060+.128*math.sin(t)+.060*math.cos(t)
    def ang(s,q): d=s.haut(mel(*s.A,q))-s.haut(s.A[0]); return math.asin(d/1.06)
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; z=s.Z0; M.tube("marche",(-.30,-.235,z-.030),(.30,-.235,z-.030),.240,.060,no,haut=(0,0,1),biseau=.010); strie((0,-.235,z),.58,.225,.010,m); [carre((g*.24,y,.01),(g*.24,y,z-.05),.05,.05,m) for g in (1,-1) for y in (-.31,-.16)]
        for g in (1,-1):
            carre((g*.27,.02,.045),(g*.27,-1.34,.045),.060,.060,m,haut=(0,0,1),bouts=ca); tube_([(g*.27,-1.30,.06),(g*.20,-1.15,.80),(g*.115,-1.08,1.335)],.058,.078,m,n=30); tube_([(g*.27,-.62,.06),(g*.215,-.84,.72),(g*.125,-1.06,1.28)],.055,.070,m,n=30); [patin(g*.27,y,m) for y in (-.02,-1.31)]; corne((g*.245,-1.215,.50),(g,0,0),m,n=1,ray=.16,L=.18)
        for y,zz,w in ((-1.30,.045,.27),(-.62,.045,.27),(-.79,.58,.22)): carre((-w,y,zz),(w,y,zz),.055,.055,m,haut=(0,0,1))
        M.rond("arbre",s.P-X*.150,s.P+X*.150,.026,ch,n=36); L=s.L=vide("levier",loc=s.P); zs=1.449-.9765+s.hz(0)+.071-s.P.z
        M.rond("moyeu",(-.085,0,0),(.085,0,0),.046,no,L,n=44); tube_([(0,0,0),(0,.26,.095),(0,.52,zs*.9+.03),(0,.74,zs+.045)],.066,.088,m,L,n=60); M.tube("fourche",(-.165,.745,zs+.050),(.165,.745,zs+.050),.060,.055,no,L,haut=(0,0,1),biseau=.010)
        for g in (1,-1):
            tube_([(g*.140,.745,zs+.055),(g*.145,.90,zs+.060),(g*.140,1.16,zs+.060)],.050,.050,m,L,n=20); planche("epauliere",(g*.140,1.065,zs),.125,.270,.070,Matrix.Identity(3),m,L,rayon=.035); M.balaye("poignee",[(g*.165,.76,zs+.045),(g*.215,.775,zs+.02),(g*.235,.785,zs-.05),(g*.235,.79,zs-.19)],.0344,.0344,ca,L,n=60,ns=22); M.rond("embout",(g*.235,.7897,zs-.188),(g*.235,.7902,zs-.204),.0195,ch,L,n=30)
            corne((g*.045,.46,.165),(g,0,0),m,L,n=2,ray=.165)
        s.zs=zs
    def hz(s,q): a=mel(*s.A,q); return .974+s.Z0+s.haut(a)
    def corps(s,q):
        a=mel(*s.A,q); d=s.debout(q,incl=1.5,fl=.977-s.hz(q),ecart=.105,ouvre=4,cou=1,z=s.Z0,talon=(a,a)); d["G"],d["N"]={},{}; s.epaules(6,-4); R=rx(s.ang(q)); d["a"]=s.ang(q)
        for c,g in (("L",1),("R",-1)): s.tient(d,c,s.P+R@V((g*.235,.788,s.zs-.125)),R@V((0,-.02,-1)),(.6,.5,-.9),r=.0172)
        return d
    def place(s,d,q): tourner(s.L,rx(d["a"]))
@exo("leg-curl-debout-disques","m-leg-curl-debout-disques")
class CurlDeboutDisques(Corps):
    """une jambe après l'autre : cuisses contre le coussin, le rouleau derrière la cheville, les disques sur le levier (Legend)"""
    fort=("ischios",); aide=("jumeau",); cote="L"; vue=(118,9,6.,(0,-.1,.9),80); taille=(820,960); A=(-5,-112); K=V((.118,-.012,.530)); XL=.305
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; K=s.K
        for g in (1,-1): tube_([(g*.200,-.215,.06),(g*.200,-.215,.60),(g*.200,-.215,1.00)],.060,.070,m,n=6)
        planche("cuisses",(0,-.140,.800),.500,.300,.080,plan_de(Z,(0,1,0)),m,rayon=.055); M.tole("tole_c",[(-.19,-.186,.69),(.19,-.186,.69),(.19,-.186,.91),(-.19,-.186,.91)],.010,no); carre((-.20,-.215,.98),(.20,-.215,.98),.060,.070,m,haut=(0,0,1)); tube_([(0,-.215,.98),(0,-.30,1.14),(0,-.36,1.22)],.060,.070,m,n=20); M.tube("tete",(-.24,-.365,1.235),(.24,-.365,1.235),.060,.085,no,haut=(0,0,1),biseau=.012)
        for g in (1,-1): M.balaye("poignee",[(g*.205,-.365,1.225),(g*.205,-.425,1.230),(g*.205,-.4515,1.275),(g*.205,-.386,1.450)],.0346,.0346,ca,n=30,ns=22); M.rond("embout",(g*.205,-.3867,1.448),(g*.205,-.3811,1.463),.0195,ch,n=30)
        tube_([(-.34,-.215,.055),(0,-.215,.055),(.50,-.215,.055)],.062,.085,m,haut=(0,0,1),n=6,bouts=ca); [tube_([(x,-.52,.055),(x,-.215,.055),(x,.46,.055)],.062,.085,m,haut=(0,0,1),n=6,bouts=ca) for x in (-.30,.46)]; strie((-.06,.06,.030),.42,.44,.020,m)
        tube_([(.46,.02,.06),(.46,-.005,.40),(.46,K.y,K.z+.04)],.055,.075,m,n=8); M.rond("arbre",(s.XL-.03,K.y,K.z),(.50,K.y,K.z),.024,ch,n=36)
        L=s.L=vide("levier",loc=(0,K.y,K.z)); x=s.XL; M.rond("moyeu",(x-.03,0,0),(x+.035,0,0),.046,no,L,n=44); M.tole("barre",M.coins([(x,.032,.05),(x,-.032,.05),(x,-.028,-.43),(x,.028,-.43)],.025),.030,no,L); M.rond("axe_r",(x,.102,-.370),(K.x-.090,.102,-.370),.015,ch,L,n=24); M.tube("bras_r",(x,0,-.370),(x,.102,-.370),.034,.045,no,L); boudin((K.x-.095,.102,-.370),(x-.045,.102,-.370),.055,m,L); corne((x+.020,0,-.250),(1,0,0),m,L,n=2,ray=.115,L=.13)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.buste((0,.030,.982),m(12,15),dos=(0,0,1,1,1),cou=-5,tete=-5); s.epaules(8,0); s.pied(d,"R",(-.105,.045,.106),tourne=6,genou=(.12,-1,.05)); a=m(*s.A); s.segment(d,"L",s.K,a,cheville=m(-22,-8)); d["a"]=a
        for c,g in (("L",1),("R",-1)): s.tient(d,c,(g*.205,-.420,1.360),(0,-.35,-.94),(.55,.35,-.8),r=.0173)
        return d
    def place(s,d,q): tourner(s.L,rx(-D(d["a"])))
@exo("presse-cuisses-guidee","m-presse-cuisses-guidee")
class PresseGuidee(Corps):
    """presse assise à pile : les pieds sur une plaque fixe, le siège recule sur ses rails (Panatta, Matrix)"""
    fort=("droit_femoral","vaste","grand_fessier"); aide=("adducteurs","ischios"); vue=(58,10,6.,(0,-.3,.7),80); taille=(1080,900); YP=-1.02; PL=78; AN=V((.150,-.940,.610)); YS=(-.440,-.040); HZ=.540; I0=-30; HP=.34
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; s.lev=tourpile(-.80,-.22,-math.pi/2,h=1.66,plaques=20,choisies=10); Rp=rx(-D(s.PL)); n=Rp@Z; C=V((0,s.AN.y,s.AN.z))-n*.077+Rp@V((0,-.070,0)); strie(C,.62,.56,.026,m,R=Rp); u=Rp@Y
        for g in (1,-1): carre(C+X*g*.20-n*.045-u*.24,C+X*g*.20-n*.045+u*.22,.05,.05,m); tube_([tuple(C+X*g*.20-n*.05+u*.10),(g*.20,-1.20,.40),(g*.20,-1.20,.06)],.058,.075,m,n=30); M.rond("rail",(g*.130,-.92,.215),(g*.130,.52,.215),.020,ch,n=32); carre((g*.20,-1.24,.050),(g*.20,.62,.050),.065,.065,m,haut=(0,0,1),bouts=ca); [patin(g*.20,y,m) for y in (-1.18,.56)]
        for y in (-.93,.53): carre((-.20,y,.215),(.20,y,.215),.055,.060,m,haut=(0,0,1)); [carre((g*.20,y,.05),(g*.20,y,.215),.055,.055,m) for g in (1,-1)]
        for y in (-1.20,.58): carre((-.20,y,.05),(.20,y,.05),.060,.060,m,haut=(0,0,1))
        tube_([(-.76,-.22,.10),(-.45,-.22,.10),(-.20,-.22,.08)],.075,.11,m,haut=(0,0,1)); tube_([(-.76,-.40,.10),(-.45,-.40,.10),(-.20,-.40,.08)],.055,.07,m,haut=(0,0,1))
        L=s.L=vide("chariot",loc=(0,0,0)); z=s.HZ-.092; t=D(-s.I0); u=V((0,math.sin(t),math.cos(t))); n=V((0,-u.z,u.y)); B=V((0,.085,z+.02)); planche("assise",(0,-.060,z-.032),.360,.340,.066,rx(-D(6)),m,L,rayon=.055); planche("dossier",B+u*.36-n*.034,.330,.66,.072,plan_de(u,n),m,L,rayon=.055,taille=.86); planche("appui_tete",B+u*.79-n*.020,.230,.160,.070,plan_de(u,n),m,L,rayon=.05)
        carre(B+u*.06-n*.095,B+u*.84-n*.085,.055,.055,m,L); tube_([(0,-.16,z-.095),(0,.06,z-.095),tuple(B+u*.08-n*.10)],.060,.070,m,L,n=30); tube_([(0,.10,.245),(0,.16,.34),tuple(B+u*.22-n*.11)],.060,.070,m,L,n=24); tube_([(0,-.12,.245),(0,-.10,z-.11)],.060,.070,m,L,n=4); M.tube("chariot",(-.165,-.02,.262),(.165,-.02,.262),.300,.040,no,L,haut=(0,0,1),biseau=.010)
        for g in (1,-1):
            [M.rond("galet",(g*.130,y-.05,.215),(g*.130,y+.05,.215),.037,ca,L,n=36) for y in (-.13,.10)]; M.balaye("poignee",[(g*.10,.05,z-.10),(g*.215,.05,z-.10),(g*.262,.03,z-.06),(g*.262,-.02,z+.005),(g*.262,-.14,z+.045)],.0346,.0346,ca,L,n=70,ns=22); M.rond("embout",(g*.262,-.139,z+.0447),(g*.262,-.155,z+.050),.0195,ch,L,n=30)
        s.zg=z
    def corps(s,q):
        y=mel(*s.YS,pousse(q,112,12)); d=s.buste((0,y,s.HZ),s.I0,dos=(1,1,1,1,2),cou=12,tete=10); s.epaules(-6,-8); d["y"]=y
        for c,g in (("L",1),("R",-1)): s.pied(d,c,(g*s.AN.x,s.AN.y,s.AN.z),tourne=0,plat=s.PL,genou=(.20,-.3,1)); s.tient(d,c,(g*.262,y-.075,s.zg+.0235),(0,.94,-.32),(.55,.9,.1),r=.0173)
        return d
    def place(s,d,q): s.L.location=(0,d["y"],0); S.monte(s.lev,s.HP*(d["y"]-s.YS[0])/(s.YS[1]-s.YS[0]))
class CurlJambe(Corps):
    """levier du côté droit, axe aux genoux, rouleau derrière les chevilles"""
    fort=("ischios",); aide=("jumeau",); XL=-.335; KX=.115
    def levier(s,m,contre=None,r=.245):
        no,ca,ch=m["no"],m["ca"],m["ch"]; x=s.XL; K=s.K; L=s.L=vide("levier",loc=(0,K.y,K.z)); M.rond("moyeu",(x-.035,0,0),(x+.030,0,0),.048,no,L,n=44); M.tole("barre",M.coins([(x,.033,.05),(x,-.033,.05),(x,-.028,-.43),(x,.028,-.43)],.025),.030,no,L); M.rond("axe_r",(x,.104,-.370),(.225,.104,-.370),.015,ch,L,n=24); M.tube("bras_r",(x,0,-.370),(x,.104,-.370),.034,.045,no,L)
        for g in (1,-1): boudin((g*.012,.104,-.370),(g*.222,.104,-.370),.056,m,L)
        M.tourne("cran",(x-.020,0,-.370),(x-.045,0,-.370),[(0,.015),(.006,.021),(.020,.021),(.025,.014)],m["ja"],L,28); M.rond("arbre",(x-.12,K.y,K.z),(x+.05,K.y,K.z),.025,ch,n=36)
        if contre is None: corne((x-.020,0,-r),(-1,0,0),m,L,n=2,ray=.135,L=.17)
        else: a=D(contre); e=V((0,-math.sin(a),-math.cos(a))); M.balaye("contre",[V((x-.045,0,0)),e*r*.5+X*(x-.045),e*(r+.03)+X*(x-.045)],.040,.060,no,L,haut=(1,0,0),n=20,ns=24,r=.012); corne(e*r+X*(x-.065),(-1,0,0),m,L,n=2,ray=.135,L=.17)
    def place(s,d,q): tourner(s.L,rx(-D(d["a"])))
@exo("leg-curl-assis-disques","m-leg-curl-assis-disques")
class CurlAssisDisques(CurlJambe):
    """assis, cuisses tenues par le boudin du haut : les talons ramènent le rouleau sous le siège (Panatta)"""
    vue=(56,11,5.,(0,0,.8),80); taille=(960,920); HZ=.640; K=V((0,-.432,.640)); A=(76,-18); I0=-14
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; z=s.HZ-.092; planche("assise",(0,-.120,z-.034),.400,.420,.070,rx(D(-2)),m,rayon=.055); M.tole("sous",[(-.13,-.29,z-.066),(.13,-.29,z-.066),(.13,.06,z-.078),(-.13,.06,z-.078)],.010,no); dossier((0,.118,z+.030),D(-s.I0),m=m); tube_([(0,.20,z+.35),(0,.20,z-.02),(0,.16,.06)],.060,.080,m,n=20); tube_([(0,-.20,z-.10),(0,.17,z-.12)],.060,.070,m,n=4); tube_([(0,-.15,z-.09),(0,-.15,.06)],.066,.095,m,n=5)
        chassis(m,(-.46,.52),w=.42); x=s.XL-.085; tube_([(x,-.30,.06),(x,-.38,.42),(x,s.K.y,s.K.z+.04)],.055,.078,m,n=20); tube_([(x,-.52,.055),(x,-.2,.055),(x,.30,.055)],.055,.075,m,haut=(0,0,1),n=5,bouts=ca)
        # boudins des cuisses, sur leur potence
        for g in (1,-1): boudin((g*.030,-.300,z+.232),(g*.225,-.300,z+.232),.060,m)
        M.rond("axe_c",(-.300,-.300,z+.232),(.226,-.300,z+.232),.014,ch,n=24); tube_([(-.285,-.300,z+.245),(-.285,-.285,z+.02),(-.285,-.24,z-.10)],.045,.055,m,n=10); carre((-.285,-.20,z-.10),(0,-.20,z-.10),.050,.055,m,haut=(0,0,1)); s.levier(m,contre=180)
        for g in (1,-1): M.balaye("poignee",[(g*.17,.085,z-.085),(g*.262,.080,z-.070),(g*.285,.040,z-.010),(g*.285,-.070,z+.045)],.034,.034,ca,n=50,ns=22); M.rond("embout",(g*.285,-.069,z+.0445),(g*.285,-.084,z+.052),.0190,ch,n=30)
        s.zg=z
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.buste((0,.022,s.HZ),s.I0,dos=(0,0,0,0,1),cou=6,tete=5); s.epaules(-4,-6); a=m(*s.A); d["a"]=a
        for c,g in (("L",1),("R",-1)): s.segment(d,c,(g*s.KX,s.K.y,s.K.z),a,cheville=m(-10,4)); s.tient(d,c,(g*.285,-.018,s.zg+.019),(0,.90,-.44),(.55,.9,.1),r=.0172)
        return d
@exo("leg-curl-allonge-disques","m-leg-curl-allonge-disques")
class CurlAllongeDisques(CurlJambe):
    """à plat ventre sur un banc en dos d'âne, les genoux juste après le bord ; les talons remontent vers les fessiers (Panatta)"""
    vue=(62,15,5.,(0,0,.7),80); taille=(1120,820); H0=V((0,-.06,.860)); TH=-76; A=(-80,-194); I0=99
    K=V((0,-.06+.4555*math.sin(D(76)),.860-.4555*math.cos(D(76))))
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; H=s.H0; u=rx(D(s.I0))@Z; n=rx(D(s.I0))@V((0,-1,0)); t=dire(s.TH); nt=dire(s.TH+90); B=H+u*.285+n*.168; planche("buste",B,.330,.460,.070,plan_de(u,-n),m,rayon=.055); C=H+t*.190+nt*.142; planche("cuisses",C,.400,.380,.070,plan_de(t,-nt),m,rayon=.055)
        M.tole("tole",[B+X*a+u*b+n*.040 for a,b in ((-.11,-.20),(.11,-.20),(.11,.18),(-.11,.18))],.010,no); M.tole("tole",[C+X*a+t*b+nt*.040 for a,b in ((-.14,-.16),(.14,-.16),(.14,.15),(-.14,.15))],.010,no)
        tube_([tuple(B+u*.16+n*.07),tuple(H+u*.02+n*.20),tuple(C+t*.12+nt*.075)],.060,.075,m,n=50); tube_([tuple(B+u*.10+n*.09),(0,-.52,.30),(0,-.58,.06)],.062,.085,m,n=40); tube_([tuple(C+t*.02+nt*.09),(0,.16,.40),(0,.30,.06)],.062,.085,m,n=40); chassis(m,(-.58,.42),w=.36); x=s.XL-.085; tube_([(x,.40,.06),(x,.39,.40),(x,s.K.y,s.K.z+.04)],.055,.078,m,n=20); tube_([(x,.12,.055),(x,.4,.055),(x,.70,.055)],.055,.075,m,haut=(0,0,1),n=5,bouts=ca); carre((x,.42,.055),(-.30,.42,.055),.055,.075,m,haut=(0,0,1)); s.levier(m,r=.255)
        G=V((.205,-.700,.545)); s.Gp=G; carre((-.205,-.585,.47),(.205,-.585,.47),.050,.055,m,haut=(0,0,1))
        for g in (1,-1): M.balaye("poignee",[(g*.205,-.585,.47),(g*.205,-.660,.475),(g*.205,-.700,.51),(g*.205,-.705,.63)],.0346,.0346,ca,n=50,ns=22); M.rond("embout",(g*.205,-.705,.628),(g*.205,-.7055,.644),.0195,ch,n=30)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.buste(s.H0,s.I0,dos=(-1,-2,-2,-2,-2),cou=-26,tete=-14); s.epaules(12,2); a=m(*s.A); d["a"]=a
        for c,g in (("L",1),("R",-1)): s.segment(d,c,(g*s.KX,s.K.y,s.K.z),a,cheville=m(-30,-4)); s.tient(d,c,(g*.205,-.7025,.572),(0,.02,-1),(.9,.5,-.3),r=.0173)
        return d
@exo("curl-un-bras-guide","m-curl-un-bras-guide")
class CurlUnBras(CurlPupitre):
    """un bras à la fois au pupitre à pile ; l'autre main tient la poignée fixe"""
    cote="L"; OTE=('M.poignee("prise"','M.rond("bague"','"barre"','-.292')
    def mat(s):
        sans(CurlPupitre,("poignee(",'"bague"',"-.292","-.275"))(s); m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; L=s.L; r1,h1=.350,.0335; x=.385; M.rond("barre",(.085,-r1,h1),(x-.080,-r1,h1),.0130,ch,L,n=28); M.poignee("prise",(.105,-r1,h1),(.250,-r1,h1),.0165,ca,L,12); M.rond("bague",(.088,-r1,h1),(.104,-r1,h1),.0185,no,L,n=28); M.rond("embout",(.070,-r1,h1),(.088,-r1,h1),.0175,ch,L,n=28)
        M.balaye("poignee",[(-.03,-.455,.60),(-.20,-.455,.60),(-.305,-.455,.62),(-.335,-.460,.68),(-.335,-.465,.82)],.0346,.0346,ca,n=60,ns=22); M.rond("embout",(-.335,-.4649,.818),(-.335,-.4655,.834),.0195,ch,n=30)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.assis((0,.0,.562),9,dos=(1,1,2,3,3),cou=m(4,-1),tete=m(4,-2),pied=(.25,-.36),ouvre=14,genou=(.45,-1,.3)); s.epaules(14,2); f=dire(m(*s.F)); n=X.cross(f)*-1; G=s.EP+f*.350+n*.0335+X*.178; A=s.r.porte("upperarm01.L").translation; E=V((.215,s.EP.y,s.EP.z)); s.main(d,"L",G,(-1,0,0),None,E-(A+G)/2+V((0,-.02,-.05)),.0178); s.main(d,"R",(-.335,-.4625,.755),(0,.03,-1),None,(-.7,.5,-.7),.0173)
        return d
@exo("pull-over-guide","m-pull-over-guide")
class PullOverGuide(Assis):
    """assis, deux bras articulés aux épaules : les coudes poussent les coussins de haut en bas, les mains suivent la barre (Panatta)"""
    fort=("dorsal","grand_rond"); aide=("pectoral_bas","triceps","trapeze_bas"); vue=(48,9,5.,(0,0,.9),80); taille=(960,960); P=V((0,.072,1.035)); A=(168,52); RB=.500; HP=.36
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; s.lev=tourpile(-.92,.12,-math.pi/2,h=1.70,plaques=19,choisies=9); dossier((0,.105,.505),D(6),tete=False,m=m); siege(-.045,.470,-.10,m); bati([(0,.235,.02),(0,.235,.50),(0,.262,1.06)],.066,.080,m,haut=(1,0,0)); pied_rond(0,.235,m)
        for g in (1,-1): tube_([(g*.03,.262,.98),(g*.22,.262,.99),(g*.40,.19,1.01),(g*.475,.072,1.035)],.055,.070,m,haut=(0,0,1),n=50); M.rond("palier",(g*.440,s.P.y,s.P.z),(g*.505,s.P.y,s.P.z),.052,no,n=48,biseau=.008)
        bati([(-.88,.12,.275),(-.45,.20,.275),(0,.235,.275)],.050,.088,m); bati([(-.88,.12,1.10),(-.62,.10,1.08),(-.47,.072,1.035)],.050,.07,m); came(m,(-.545,s.P.y,s.P.z),(-.515,s.P.y,s.P.z),.13); tube_([(-.42,.235,.055),(0,.235,.055),(.42,.235,.055)],.062,.085,m,haut=(0,0,1),n=6,bouts=ca); tube_([(0,.235,.058),(0,-.48,.058)],.066,.085,m,n=5,bouts=ca)
        L=s.L=vide("bras",loc=s.P); x=.405      # dessiné vers le bas (0 deg) : e = vers le bas, le coussin est du côté -n (le sens du mouvement)
        for g in (1,-1):
            M.rond("moyeu",(g*(x-.028),0,0),(g*.445,0,0),.046,no,L,n=44); M.balaye("bras",[(g*x,0,0),(g*x,0,-.25),(g*x,0,-s.RB+.06),(g*(x-.05),0,-s.RB),(g*(x-.12),0,-s.RB)],.038,.038,no,L,haut=(0,1,0),n=70,ns=26)
            planche("coude",(g*.300,.152,-.262),.150,.190,.055,plan_de(Z,(0,-1,0)),m,L,rayon=.045); M.tube("porte",(g*x,.0,-.262),(g*x,.190,-.262),.034,.045,no,L); M.tube("porte",(g*(x+.015),.192,-.262),(g*.26,.192,-.262),.045,.030,no,L,haut=(0,0,1))
        M.rond("barre",(-x+.10,0,-s.RB),(x-.10,0,-s.RB),.0165,ch,L,n=30); [M.poignee("prise",(g*.090,0,-s.RB),(g*.235,0,-s.RB),.0175,ca,L,12) for g in (1,-1)]
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); a=m(*s.A); d=s.assis((0,.0,.562),-7,dos=(0,0,0,m(-2,1),m(-2,2)),cou=m(3,6),tete=m(2,5)); s.epaules(m(6,2),m(30,-6)); e=dire(a); v=dire(a-90)
        for c,g in (("L",1),("R",-1)): s.main(d,c,s.P+e*s.RB+X*g*.162,(g,0,0),None,v*.9+X*g*.75,.0180)
        d["a"]=a; return d
    def place(s,d,q): s.L.rotation_euler=(-D(d["a"]),0,0); S.monte(s.lev,s.HP*q)
