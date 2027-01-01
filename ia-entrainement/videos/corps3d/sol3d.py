"""Sans machine : élastiques, anneaux, au sol, sur un banc, et le tirage circulaire à la poulie."""
from jambes3d import *
def olive(): return M.mat("elastique",(.235,.270,.070),.55,0.,.35)
class Brin(Cable):
    """un brin d'élastique tendu entre deux points"""
    def __init__(s,r=.0062): s.o=M.rond("elastique",(0,0,0),(0,0,1),r,olive(),n=18,biseau=0)
class Sangle(Cable):
    """une sangle plate"""
    def __init__(s,l=.030,e=.0035): s.o=M.tube("sangle",(0,0,0),(0,0,1),l,e,mm()["sa"],biseau=0,haut=(0,1,0))
class PoigneeBande:
    """poignée d'élastique : prise le long de x, les deux sangles rejoignent l'élastique vers +y"""
    LG=.125
    def __init__(s,r=.0160):
        m=mm(); s.e=vide("poignee"); s.r=r; M.poignee("prise",(-.056,0,0),(.056,0,0),r,m["go"],s.e,13)
        for d in (-1,1): M.rond("bout",(d*.055,0,0),(d*.066,0,0),.0195,m["ca"],s.e,n=32); M.balaye("sangle",[(d*.0685,0,0),(d*.066,.035,0),(d*.045,.080,0),(d*.010,.118,0)],.004,.020,m["sa"],s.e,haut=(0,0,1),n=24,ns=12,r=.0012)
        M.rond("noeud",(0,.108,0),(0,.140,0),.0115,olive(),s.e,n=26); s.b=Brin()
    def pose(s,G,axe,ancre): v=perp(V(ancre)-V(G),axe); s.e.matrix_world=repere(G,axe,v); s.b.tend(V(G)+v*.134,ancre)
def tapis(y0,y1,l=.60): m=mm(); M.tole("tapis",M.coins([(a*l/2,y,.006) for a,y in ((-1,y0),(1,y0),(1,y1),(-1,y1))],.03),.012,m["an"],biseau=.004)
@exo("rotation-russe","sw-rotation-russe-avec-elastique")
class RotationRusse(Corps):
    """assis au sol, buste en arrière, l'élastique passé sous les pieds et tenu à deux mains : le buste tourne d'un côté à l'autre"""
    fort=("oblique",); aide=("abdos",); vue=(38,17,5.,(0,-.2,.4),80); taille=(900,880); TH=(-44,44); HZ=.108; AN=V((.085,-.585,.094)); PL=16
    def mat(s): tapis(-.86,.62); s.b=[Brin(.0078) for _ in range(3)]
    def corps(s,q):
        t=mel(*s.TH,q); Rp=Matrix.Rotation(D(t*.10),3,"Z")@rx(D(-31)); Rc=rx(D(-25))@Matrix.Rotation(D(t),3,"Z"); s.r.neuf(); s.r.tronc_vers((0,0,s.HZ),Rp,Rc,part=(.06,.18,.38,.68,1.),cou=D(10),tete=D(8)); s.H=V((0,0,s.HZ)); d={"G":{},"N":{}}; s.epaules(10,-3)
        for c,g in (("L",1),("R",-1)): s.pied(d,c,(g*s.AN.x,s.AN.y,s.AN.z),tourne=4,plat=s.PL,genou=(.10,-.5,1))
        m=(s.r.porte("upperarm01.L").translation+s.r.porte("upperarm01.R").translation)/2
        for c,g in (("L",1),("R",-1)): s.tient(d,c,m+Rc@V((g*.040,-.405,-.085)),Rc@V((g*.12,.10,-1)),tuple(V((g,1,1))*(Rc@V((g*.55,.15,-.85)))),r=.0125)
        return d
    def place(s,d,q):
        k=rx(-D(s.PL)); P=[V((g*s.AN.x,s.AN.y,s.AN.z))+k@V((g*.056,-.065,-.074)) for g in (1,-1)]; G=[d["G"][c] for c in "LR"]; u=(G[0]-G[1]).normalized()
        s.b[0].tend(P[0],G[0]+V((0,0,-.03))); s.b[1].tend(P[1],G[1]+V((0,0,-.03))); s.b[2].tend(P[0],P[1])
@exo("rotation-ascendante","sw-rotation-ascendante")
class RotationAscendante(Corps):
    """allongé sur le dos, jambes à la verticale : le bassin décolle et tourne"""
    fort=("abdos","oblique"); aide=(); vue=(66,19,5.,(0,.1,.5),80); taille=(960,900); F=(3,56); CH=(0,16); PSI=(0,36)
    def mat(s): tapis(-.42,1.12)
    def corps(s,q):
        r=s.r; F=mel(*s.F,q); h=mel(*s.CH,q); p=mel(*s.PSI,q*q*(3-2*q)); Q=Matrix.Rotation(D(p),3,"Z"); Rc=rx(D(-90-h)); Rp=Q@rx(D(-90-F-h)); k=dict(part=(.28,.52,.74,.90,1.),cou=D(6+h*.8),tete=D(4+h*.4))      # h : la poitrine s'enroule un peu, seules les omoplates restent au sol
        r.neuf(); r.tronc_vers((0,0,0),Rp,Rc,**k); H=V((0,.420,.016))-r.M["spine01"]@r.rest["spine01"].inverted()@(r.mil+V((0,.086,.420))); r.neuf(); r.tronc_vers(H,Rp,Rc,**k); s.H=H; d={"G":{},"N":{}}; s.epaules(-2,2)
        for c,g in (("L",1),("R",-1)):
            r.suit("pelvis."+c); h=r.porte("upperleg01."+c).translation; an=h+Q@V((-g*.030,.040,.9045)); d["g"+c]=r.jambe(c,an,Q@rx(D(212)),Q@V((0,1,.1)))
            s.a_plat(d,c,(g*.285,-.085,.014),(g,0,0),(0,-1,0),(.9,0,.25))
        return d
@exo("pont-kas","sw-pont-fessier-kas")
class PontKas(Corps):
    """pont fessier KAS : haut du dos sur le banc, tibias verticaux, les hanches ne descendent que de quelques centimètres et remontent jusqu'à l'alignement"""
    fort=("grand_fessier",); aide=("ischios",); vue=(74,6,5.,(0,0,.4),80); taille=(1000,760); B=.415; A=(-74,-91); C=V((0,.400,.415))
    def mat(s):
        m=mm(); no,ca=m["no"],m["ca"]; yb=s.C.y+.115; planche("banc",(0,yb,s.B-.034),1.10,.290,.068,Matrix.Identity(3),m,rayon=.045); tube_([(-.44,yb,s.B-.098),(0,yb,s.B-.098),(.44,yb,s.B-.098)],.060,.065,m,haut=(0,0,1),n=5)
        for g in (1,-1): tube_([(g*.38,yb,s.B-.10),(g*.38,yb,.07)],.060,.065,m,n=5); tube_([(g*.38,yb-.20,.040),(g*.38,yb,.040),(g*.38,yb+.20,.040)],.055,.060,m,haut=(0,0,1),n=5,bouts=ca)
        tapis(-.78,.24)
    def corps(s,q):
        a=mel(*s.A,q); R=rx(D(a)); H=s.C-R@V((0,.086,.400)); d=s.buste(H,a,dos=(0,0,0,1,2),cou=mel(16,24,q),tete=mel(10,14,q)); s.epaules(-2,2); H1=s.C-rx(D(s.A[1]))@V((0,.086,.400))
        for c,g in (("L",1),("R",-1)):
            s.pied(d,c,(g*.150,H1.y-.447,.076),tourne=10,genou=(.19,-.6,1)); s.a_plat(d,c,H+R@V((g*.122,-.112,.050)),R@V((g*.55,0,-.83)),R@V((-g*.83,0,-.55)),tuple(V((g,1,1))*(R@V((g*.95,.25,.10)))),paume=.012)
        return d
@exo("pompes-anneaux","sw-pompes-aux-anneaux-a-genoux")
class PompesAnneaux(Corps):
    """à genoux, une main dans chaque anneau : le corps reste droit des genoux à la tête"""
    fort=("pectoral",); aide=("deltoide_avant","triceps"); vue=(41,13,5.,(0,-.3,.6),80); taille=(1000,960); YK=.30; ZG=.125; YH=-.395; HB=1.26; RA=.100; XH=(.285,.190); PHI=(13.5,45.5)
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; y=s.YH; tapis(-.10,.88)
        for g in (1,-1): carre((g*.60,y,.05),(g*.60,y,s.HB+.07),.070,.070,m); tube_([(g*.60,y-.44,.040),(g*.60,y,.040),(g*.60,y+.44,.040)],.065,.065,m,haut=(0,0,1),n=5,bouts=ca); [carre((g*.60,y+k*.34,.07),(g*.60,y+k*.03,.50),.045,.050,m) for k in (1,-1)]; M.boulon("vis",(g*.636,y,s.HB),(g,0,0),.012,ch)
        M.rond("barre",(-.60,y,s.HB),(.60,y,s.HB),.020,ch,n=40); s.an={c:M.balaye("anneau",[(math.cos(a)*s.RA,math.sin(a)*s.RA,0) for a in [2*math.pi*k/64 for k in range(65)]],.029,.029,M.mat("bois",(.420,.255,.120),.5),n=130,ns=22) for c in "LR"}; s.sa={c:Sangle() for c in "LR"}
        for g in (1,-1): M.tourne("boucle",(g*.245,y,s.HB),(g*.285,y,s.HB),[(0,.0235),(.002,.0245),(.038,.0245),(.040,.0235)],m["sa"],n=40)
    def corps(s,q):
        f=D(mel(*s.PHI,q)); K=V((0,s.YK,.064)); u=V((0,-math.cos(f),math.sin(f))); H=K+u*.4555; a=90-math.degrees(f); d=s.buste(H,a,dos=(0,0,0,0,0),cou=-6,tete=mel(-8,-4,q)); s.epaules(mel(-20,8,q),mel(-4,-2,q)); x=mel(*s.XH,q)
        for c,g in (("L",1),("R",-1)):
            d["g"+c]=s.r.jambe(c,(g*.115,s.YK+.4500,.072),rx(D(166)),V((0,-.5,-1))); G=V((g*x,s.YH+mel(-.035,.015,q),s.ZG)); s.tient(d,c,G,(g*mel(.0,.30,q),1,0),(mel(.55,.40,q),.80,.35),r=.0155); d["N"][c]=V((g*mel(.0,.30,q),1,0)).normalized()
        return d
    def place(s,d,q):
        for c,g in (("L",1),("R",-1)): G=d["G"][c]; haut=V((g*.265,s.YH,s.HB-.02)); w=(haut-G).normalized(); w=perp(w,d["N"][c]); s.an[c].matrix_world=repere(G+w*s.RA,d["N"][c],w); s.sa[c].tend(G+w*(2*s.RA+.012),haut)
@exo("ecarte-incline-elastique","sw-ecarte-incline-debout-avec-bande-elastique")
class EcarteElastique(Corps):
    """debout, l'élastique accroché bas derrière soi : les bras se referment vers le haut, devant le visage"""
    fort=("pectoral",); aide=("deltoide_avant",); vue=(42,8,5.,(0,0,.9),80); taille=(900,980); AP=V((0,.930,.360))
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; y=s.AP.y+.050; perce((0,y,.03),(0,y,1.62),.075,m,pas=.0625,faces=((0,-1,0),(1,0,0))); M.tole("plat",M.coins([(a*.24,y+.02+b*.24,.012) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))],.03),.024,no); [M.boulon("vis",(a*.19,y+.02+b*.19,.024),(0,0,1),.014,ch) for a in (1,-1) for b in (1,-1)]
        M.tole("bout",M.coins([(a*.0385,y+b*.0385,1.622) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))],.01),.006,ca); M.balaye("boucle",[(.030,y-.050,s.AP.z),(.046,y,s.AP.z+.004),(.030,y+.046,s.AP.z+.006),(-.030,y+.046,s.AP.z+.006),(-.046,y,s.AP.z+.004),(-.030,y-.050,s.AP.z)],.0125,.0125,olive(),n=60,ns=16,haut=(0,0,1)); s.p={c:PoigneeBande() for c in "LR"}
    def corps(s,q):
        d=s.debout(q,incl=7.,pas=(-.17,.17),ecart=.115,ouvre=7.,cou=2.,tete=-3.); d.setdefault("G",{}); d.setdefault("N",{}); s.epaules(mel(-22,16,q),mel(-4,4,q))
        for c,g in (("L",1),("R",-1)):
            u=slerp((g*.90,.16,-.40),(g*.09,-.945,.30),q); f=slerp((g*.84,-.30,-.45),(-g*.33,-.84,.43),q); E,W,e,G=s.r.bras_dir(c,u,f,(g*mel(.25,.10,q),.10,-1),r=.0160); d["b"+c]=(E,W,e); d["G"][c]=G; d["N"][c]=V((g*mel(.25,.10,q),.10,-1)).normalized()
        return d
    def place(s,d,q): [s.p[c].pose(d["G"][c],d["N"][c],s.AP+V((g*.030,0,0))) for c,g in (("L",1),("R",-1))]
@exo("tirage-croise","m-tirage-croise-poulie")
class TirageCroise(Corps):
    """tirage croisé à une main, pas encore dans l'app (across-body lat pull-around) : de côté à une poulie haute, un genou au sol ; c'est le bras le plus loin de la machine qui tire, d'abord en travers du corps, puis le coude fait le tour du buste jusqu'à la poche arrière"""
    fort=("dorsal","grand_rond"); aide=("biceps","brachial","trapeze_bas","deltoide_arriere"); cote="R"; vue=(128,12,6.,(0,-.4,.8),80); taille=(960,1040); PSI=-50; vignette=.62; U=((.50,-.78,.38),(-.52,-.74,-.34),(-.46,.10,-.88)); F=(.62,-.68,.42)
    def mat(s): s.to={"R":Tour(0,-1.36,0,1.66,cote=1)}; s.ac={"R":Etrier()}
    def corps(s,q):
        r=s.r; m=lambda a,b:mel(a,b,q); Q=Matrix.Rotation(D(s.PSI),3,"Z"); ZH=.060+.4540; r.neuf(); Rc=Q@Matrix.Rotation(D(m(7,-5)),3,"Z")@rx(D(m(5,-2))); r.tronc_vers((0,0,ZH),Q@rx(D(2)),Rc,cou=D(m(-4,0)),tete=D(m(-6,-2))); s.H=V((0,0,ZH)); d={"G":{},"N":{}}
        h=r.t["upperleg01.R"]-r.mil; K=s.H+Q@V((h.x,.012,-.454)); d["gR"]=r.jambe("R",K+Q@V((0,.4500,.010)),Q@rx(D(166)),Q@V((0,-1,-.3))); d["gL"]=r.jambe("L",Q@V((.125,-.470,0))+V((0,0,.076)),Q@Matrix.Rotation(D(6),3,"Z"),Q@V((.14,-1,.8)))
        s.epaules(m(15,-12),m(12,-5),"R"); s.epaules(-2,0,"L"); A=r.porte("upperarm01.R").translation; La,Lf=r.longs("R"); a,b,c=[V(x).normalized() for x in s.U]; u=(Rc@(a*(1-q)**2+b*(2.1*q*(1-q))+c*q*q)).normalized(); P=s.to["R"].geo(A)[1]; E=A+u*La; f=(P-E).normalized()
        for _ in range(3): f=(f*(1-q**3)+(Rc@V(s.F)).normalized()*q**3).normalized(); ax=perp((.10,.15,-1),f); o=r.bras_dir("R",u,f,ax,r=.0165); G=o[3]; P=s.to["R"].geo(G)[1]; f=(P-o[0]).normalized()
        d["bR"]=o[:3]; d["G"]["R"]=G; d["N"]["R"]=ax; k=d["gL"][0]; s.a_plat(d,"L",k+Q@V((.012,.090,.074)),Q@V((1,0,0)),Q@V((-.05,-1,-.02)),tuple(Q@V((.75,.6,-.1))),paume=.012); return d
    def longueurs(s,d): return {"R":s.ac["R"].longueur(s.to["R"],d["G"]["R"],d["N"]["R"])}
    def place(s,d,q): s.ac["R"].pose(s.to["R"],d["G"]["R"],d["N"]["R"],s.L0["R"])
