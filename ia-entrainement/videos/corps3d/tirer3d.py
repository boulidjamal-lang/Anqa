"""Machines des salles où l'on tire (photos Matrix, Hammer Strength, Technogym) : dos."""
from pieces3d import *
DOS=("infra","deltoide_arriere","biceps","brachial","long_sup")
def appui_poitrine(m,z,y=-.113,h=.165):
    """coussin de poitrine, bas large et rond ; y = sa face"""
    c=[]; n=40
    for i in range(n):
        a=2*math.pi*i/n; k=math.sin(a)*h; w=.108 if k<-.02 else .108-.038*min(1,(k+.02)/.09); c.append((math.cos(a)*w,y-.029,z+k))
    M.tole("poitrine",c,.058,m["cu"],biseau=.017); M.tole("dos_poitrine",[(a*.05,y-.061,z+b*.07) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))],.008,m["no"])
class Tire(Deux):
    def assis_dos(s,q,H=(0,.105,.600),incl=(8,8),dos=((0,0),(0,-1),(1,-1),(2,-2),(3,-2)),av=(20,-24),ha=(1,-6),cou=(-6,-2),pied=(.165,-.485),genou=(.18,-1,.5)):
        m=lambda a:mel(a[0],a[1],q); d=s.assis(H,m(incl),dos=[m(x) for x in dos],cou=m(cou),tete=m(cou)*.6,pied=pied,ouvre=7,genou=genou); s.epaules(m(av),m(ha)); return d
@exo("tirage-divergent","m-tirage-divergent")
class TirageDivergent(Tire):
    """tirage vertical : deux bras articulés sur la colonne, les poignées s'écartent en descendant (Matrix G3-S33)"""
    fort=("dorsal","grand_rond"); aide=("trapeze_moyen","trapeze_bas","infra","deltoide_arriere","biceps","brachial"); vue=(152,10,5.,(0,-.3,1.),80); taille=(820,940); HP=.34; RP=.0180
    P=V((.190,-.720,1.170)); AX=(math.cos(D(24)),-.36*math.sin(D(24)),.93*math.sin(D(24))); T=-50; G=V((.160,-.230,1.705)); GA=(1,0,0)
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; s.lev=tourpile(0,-.93,0,h=1.88,plaques=20,choisies=10); S.coussin("assise",(0,.055,.470),.310,.400,.060,Matrix.Identity(3),m["cu"],rayon=.07,taille=.84); M.tole("sous",[(-.10,-.10,.434),(.10,-.10,.434),(.10,.20,.434),(-.10,.20,.434)],.010,no)
        tube_([(0,.095,.02),(0,.095,.43)],.062,.085,m,n=6); pied_rond(0,.095,m); tube_([(0,.09,.155),(0,-.45,.155),(0,-.90,.155)],.055,.085,m)
        tube_([(0,-.50,.16),(0,-.475,.40),(0,-.385,.60),(0,-.275,.715)],.052,.070,m); M.rond("axe_b",(-.255,-.265,.742),(.255,-.265,.742),.014,ch,n=24); M.rond("noix",(-.035,-.265,.742),(.035,-.265,.742),.036,no,n=36); S.molette((.030,-.33,.66),(1,0,0),m)
        for g in (1,-1): boudin((g*.042,-.265,.742),(g*.258,-.265,.742),.070,m)
        # collier de la colonne et grand arceau
        tube_([(.250,-.93,1.205),(.250,-.82,1.205),(.205,-.735,1.205),(.10,-.705,1.205),(0,-.700,1.205),(-.10,-.705,1.205),(-.205,-.735,1.205),(-.250,-.82,1.205),(-.250,-.93,1.205)],.050,.062,m,haut=(0,0,1),n=110)
        tube_([(.252,-.90,1.20),(.262,-.74,1.46),(.262,-.585,1.74),(.245,-.480,1.93),(.165,-.405,2.065),(0,-.375,2.115),(-.165,-.405,2.065),(-.245,-.480,1.93),(-.262,-.585,1.74),(-.262,-.74,1.46),(-.252,-.90,1.20)],.050,.060,m,haut=(0,1,0),n=150)
        for g in (1,-1): tube_([(g*.215,-.455,1.985),(g*.235,-.68,1.93),(g*.240,-.90,1.70)],.042,.052,m,n=40); M.tourne("galet",(g*.130-.014,-.425,1.99),(g*.130+.014,-.425,1.99),[(0,.046),(.006,.050),(.014,.042),(.022,.050),(.028,.046)],ca,n=44); M.tole("chape",M.coins([(g*.130+g*.020,-.455,2.07),(g*.130+g*.020,-.385,2.07),(g*.130+g*.020,-.405,1.965),(g*.130+g*.020,-.445,1.965)],.015),.006,no); M.tube("renvoi",(g*.130,-.43,2.038),(g*.06,-.90,1.86),.006,.006,ca,biseau=0)
        s.fil={g:Cable() for g in (1,-1)}
        for g,L,l in s.leviers():
            u=s.ax(g)*g; p=s.pv(g); M.rond("moyeu",p-u*.055,p+u*.050,.041,no,n=44,biseau=.006); M.rond("moyeu_b",p+u*.050,p+u*.058,.033,ch,n=36); M.rond("patte",p+V((0,.0,.055)),p,.026,no,n=32)
            M.balaye("bras",[l(.196,-.71,1.185),l(.222,-.505,1.418),l(.246,-.305,1.633),l(.252,-.232,1.735)],.046,.046,no,L,n=70,ns=28); M.rond("bout",l(.2516,-.2355,1.7305),l(.2536,-.22,1.75),.0255,ca,L,n=36)
            M.balaye("poignee",[l(.248,-.265,1.693),l(.235,-.242,1.703),l(.205,-.231,1.706),l(.16,-.23,1.705),l(.085,-.23,1.703)],.0360,.0360,ca,L,n=60,ns=24); M.rond("embout",l(.087,-.23,1.703),l(.07,-.23,1.7025),.0205,ch,L,n=32); M.boulon("oeil",l(.252,-.258,1.743),(0,.3,.9),.008,ch,L)
    def place(s,d,q):
        super().place(d,q)
        for g in (1,-1): p=s.pv(g); a=p+s.Ro(g,q)@(V((g*.252,-.255,1.751))-p); s.fil[g].tend(a,(g*.130,-.380,1.985))
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.assis_dos(q,H=(0,.055,.585),incl=(3,-15),dos=((0,-1),(0,-2),(0,-2),(0,-2),(0,-1)),av=(8,-22),ha=(30,-9),cou=(-10,8),pied=(.20,-.40),genou=(.18,-1,.4)); return s.mains_(d,q,(m(.75,.55),m(-.45,.25),m(-.45,-.95)))
@exo("rowing-disques","m-rowing-disques")
class RowingDisques(Tire):
    """rowing assis à disques : deux grands bras cintrés articulés près du sol, les disques montent devant (Matrix Magnum PL34)"""
    fort=("dorsal","grand_rond","trapeze_moyen","trapeze_bas"); aide=DOS; vue=(146,16,5.,(0,-.42,.78),80); taille=(1000,900); P=V((.300,-.400,.215)); AX=(math.cos(D(13)),-math.sin(D(13)),0); T=-37; G=V((.205,-.673,.985)); GA=(-.05,.22,-.97)
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; planche("assise",(0,.120,.474),.330,.400,.060,Matrix.Rotation(D(4),3,"X"),m,rayon=.05); M.tole("sous_assise",[(-.11,-.04,.436),(.11,-.04,.436),(.11,.27,.452),(-.11,.27,.452)],.010,no)
        tube_([(0,.15,.425),(0,.13,.28),(0,.02,.16),(0,-.10,.075)],.062,.080,m,n=40); M.rond("collier",(0,.146,.36),(0,.139,.30),.050,no,n=40); S.molette((.045,.142,.335),(1,0,0),m); tube_([(0,-.19,.05),(0,-.19,.985)],.066,.085,m,n=6); appui_poitrine(m,.935); M.rond("coulisse",(0,-.19,.94),(0,-.17,.94),.03,ch,n=28)
        tube_([(0,-.19,.965),(0,-.42,.900),(0,-.70,.745),(0,-.80,.56),(0,-.80,.06)],.060,.080,m,n=90); tube_([(0,.02,.058),(0,-.60,.058),(0,-1.26,.058)],.065,.090,m); [corne((g*.036,-.80,z),(g,0,0),m,n=k,ray=.15,L=.16) for g in (1,-1) for z,k in ((.47,1),)]
        for y,w in ((-.10,.36),(-1.24,.44)): tube_([(-w,y,.058),(0,y,.058),(w,y,.058)],.062,.088,m,haut=(0,0,1),bouts=ca); [patin(g*(w-.05),y,m) for g in (1,-1)]
        for g in (1,-1): tube_([(g*.315,-.10,.062),(g*.335,-.62,.062),(g*.385,-1.24,.062)],.058,.085,m,bouts=None)
        for g,L,l in s.leviers():
            u=s.ax(g)*g; p=s.pv(g); M.rond("axe",p-u*.062,p+u*.062,.030,ch,n=36); [M.tole("joue",M.coins([p+u*(d*.050)+V((0,a,b)) for a,b in ((-.055,-.155),(.055,-.155),(.045,.045),(-.045,.045))],.02),.012,no) for d in (1,-1)]; M.rond("moyeu",-u*.042,u*.042,.050,no,L,n=44)
            M.balaye("bras",[l(.3,-.4,.225),l(.318,-.4835,.48),l(.322,-.6145,.76),l(.308,-.76,1.02),l(.296,-.82,1.11)],.062,.062,no,L,n=100,ns=32); M.rond("bout",l(.2965,-.8175,1.1065),l(.2945,-.827,1.121),.0345,ca,L,n=40)
            M.balaye("charge_bras",[l(.302,-.400,.205),l(.330,-.620,.190),l(.368,-.900,.215),l(.395,-1.100,.285)],.058,.070,no,L,n=70,ns=28,r=.02); corne(l(.425,-1.085,.280),(g,0,0),m,L,n=2)
            M.balaye("poignee",[l(.3,-.78,1.06),l(.262,-.75,1.108),l(.226,-.713,1.098),l(.209,-.69,1.06),l(.205,-.673,.985),l(.201,-.656,.91)],.0364,.0364,ca,L,n=90,ns=24); M.rond("embout",l(.2012,-.6565,.912),l(.2002,-.6525,.896),.0205,ch,L,n=32)
            M.balaye("poignee2",[l(.303,-.735,.985),l(.24,-.71,.995),l(.165,-.7,.99)],.033,.033,ca,L,n=40,ns=22) if 0 else None
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); return s.mains_(s.assis_dos(q,incl=(9,8)),q,(m(.45,.55),m(.8,1),m(-.65,-.60)))
@exo("rowing-haut-dos","m-rowing-haut-du-dos")
class RowingHautDos(Tire):
    """haut du dos : deux bras horizontaux qui tournent devant la poitrine, coudes à hauteur d'épaules (Technogym Upper Back)"""
    fort=("trapeze_moyen","deltoide_arriere","infra"); aide=("trapeze_bas","grand_rond","trapeze_haut","biceps","brachial"); vue=(138,20,5.,(0,-.3,.8),80); taille=(980,900); P=V((.145,-.270,1.090)); AX=(0,0,1); T=92; G=V((.200,-.625,1.085)); GA=(0,.06,-1); RP=.0178
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; s.lev=tourpile(-.78,-.52,-math.pi/2); S.coussin("assise",(0,.130,.505),.300,.360,.065,Matrix.Rotation(D(3),3,"X"),m["cu"],rayon=.10,taille=.66); M.tole("sous_assise",[(-.09,-.01,.466),(.09,-.01,.466),(.09,.26,.478),(-.09,.26,.478)],.010,no)
        tube_([(0,.14,.47),(0,.08,.33),(0,-.10,.22)],.050,.060,m,n=30); S.molette((.030,.07,.33),(1,0,0),m); tube_([(0,-.06,.02),(0,-.13,.35),(0,-.215,.80),(0,-.245,.985)],.066,.085,m); pied_rond(0,-.058,m); appui_poitrine(m,1.010,h=.155); M.tube("coulisse",(0,-.17,1.0),(0,-.25,1.0),.045,.050,ch)
        tube_([(0,-.072,.095),(0,-.40,.095),(0,-.70,.095)],.058,.090,m); tube_([(0,-.72,.02),(0,-.70,.45),(0,-.60,.82),(0,-.44,.955),(0,-.245,.985)],.062,.080,m,n=90); pied_rond(0,-.72,m); M.tube("tete",(-.185,-.270,1.000),(.185,-.270,1.000),.070,.055,no,biseau=.012)
        bati([(-.74,-.52,.30),(-.35,-.54,.30),(0,-.70,.30)],.050,.088,m); M.rond("arbre_came",(-.73,-.38,.94),(-.17,-.285,.985),.022,no,n=28); M.tourne("came",(-.545,-.338,.955),(-.515,-.331,.957),[(0,.105),(.004,.115),(.026,.115),(.030,.105)],no,n=60)
        for g,L,l in s.leviers():
            p=s.pv(g); M.rond("fourreau",p-Z*.105,p-Z*.030,.046,no,n=44,biseau=.006); M.rond("moyeu",-Z*.028,Z*.030,.050,no,L,n=44,biseau=.006); M.rond("moyeu_b",Z*.030,Z*.037,.036,ch,L,n=36)
            M.balaye("bras",[l(.145,-.27,1.09),l(.225,-.285,1.09),l(.292,-.362,1.088),l(.305,-.483,1.07),l(.29,-.5765,1.02),l(.246,-.623,.985),l(.205,-.6255,.99)],.042,.042,no,L,n=110,ns=26); M.balaye("poignee",[l(.212,-.6252,.988),l(.202,-.6255,1),l(.2,-.6255,1.03),l(.2,-.625,1.085),l(.2,-.6215,1.15)],.0356,.0356,ca,L,n=50,ns=24); M.rond("embout",l(.2,-.6216,1.148),l(.2,-.6206,1.164),.0200,ch,L,n=32)
            M.balaye("poignee2",[l(.306,-.4555,1.076),l(.308,-.4885,1.122),l(.308,-.5435,1.142),l(.308,-.625,1.142)],.032,.032,ca,L,n=40,ns=22); M.rond("embout",l(.308,-.623,1.142),l(.308,-.637,1.142),.018,ch,L,n=28)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.assis_dos(q,H=(0,.118,.630),incl=(5,6),av=(20,-26),ha=(6,2),pied=(.175,-.480),genou=(.20,-1,.4)); return s.mains_(d,q,(1.,m(.25,.55),m(-.18,-.04)))
@exo("rowing-supination","m-rowing-supination")
class RowingSupination(Tire):
    """rowing paumes vers le haut : les bras pendent du haut du bâti et ramènent les mains vers la taille (Hammer Strength D.Y. Row)"""
    fort=("dorsal","grand_rond","trapeze_moyen","trapeze_bas"); aide=DOS; vue=(118,9,5.,(0,-.1,.9),80); taille=(900,960); P=V((.290,-.085,1.900)); AX=(math.cos(D(6)),-math.sin(D(6)),0); T=36; G=V((.205,-.673,1.030)); GA=(-.985,-.10,-.14)
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; planche("assise",(0,.110,.474),.350,.390,.062,Matrix.Rotation(D(3),3,"X"),m,rayon=.06); M.tole("sous",[(-.11,-.05,.436),(.11,-.05,.436),(.11,.26,.448),(-.11,.26,.448)],.010,no); carre((0,.13,.43),(0,-.19,.36),.055,.060,m); carre((0,-.200,.05),(0,-.200,.97),.060,.070,m); M.tube("coulisse",(0,-.200,.42),(0,-.200,.60),.075,.085,ca,biseau=.006,haut=(1,0,0)); appui_poitrine(m,.925); carre((0,-.17,.93),(0,-.24,.93),.05,.05,m)
        carre((0,-.20,.72),(0,-.62,.50),.055,.060,m); carre((0,-.62,.52),(0,-.70,.05),.055,.060,m); carre((0,.02,.045),(0,-.96,.045),.060,.055,m,bouts=ca)
        for y,w in ((.02,.20),(-.94,.50),(1.00,.50)): carre((-w,y,.045),(w,y,.045),.060,.055,m,haut=(0,0,1),bouts=ca)
        carre((-.46,-.085,2.010),(.46,-.085,2.010),.060,.060,m,haut=(0,0,1)); carre((-.47,.86,1.05),(.47,.86,1.05),.050,.060,m,haut=(0,0,1))
        for g in (1,-1):
            carre((g*.47,-.94,.05),(g*.44,-.48,1.44),.060,.060,m); carre((g*.44,-.49,1.42),(g*.44,-.085,2.03),.060,.060,m); carre((g*.47,1.00,.05),(g*.44,.62,1.70),.060,.060,m); carre((g*.44,.63,1.68),(g*.44,-.125,2.02),.060,.060,m); carre((g*.465,-.90,.045),(g*.465,.98,.045),.055,.050,m); carre((g*.452,-.66,.85),(g*.462,.80,.85),.045,.050,m) if 0 else None
            [patin(g*.46,y,m) for y in (-.94,1.0)]; M.tole("patte",M.coins([(g*.235,-.140,1.99),(g*.235,-.030,1.99),(g*.235,-.030,1.855),(g*.235,-.140,1.855)],.02),.012,no); [corne((g*(.475),y,z),(g,0,0),m,n=k) for y,z,k in ((.94,.42,1),(.80,.98,0))]
        for g,L,l in s.leviers():
            u=s.ax(g)*g; p=s.pv(g); M.rond("axe",p-u*.065,p+u*.060,.024,ch,n=32); M.rond("moyeu",-u*.042,u*.042,.044,no,L,n=40); M.tube("bras",l(.290,-.052,1.948),l(.300,-.615,1.160),.048,.072,no,L,haut=(1,0,0),biseau=.009); M.tube("bras_r",l(.290,-.100,1.912),l(.315,.500,1.867),.048,.070,no,L,haut=(1,0,0),biseau=.009); corne(l(.345,.435,1.872),(g,0,0),m,L,n=2)
            M.balaye("poignee",[l(.3,-.618,1.182),l(.303,-.683,1.12),l(.3,-.701,1.065),l(.27,-.688,1.042),l(.205,-.673,1.03),l(.14,-.666,1.021)],.0364,.0364,ca,L,n=90,ns=24); M.rond("embout",l(.142,-.666,1.0212),l(.126,-.6645,1.019),.0205,ch,L,n=32)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); return s.mains_(s.assis_dos(q,incl=(10,7),ha=(2,-8)),q,(m(.18,.22),m(.7,1),m(-.75,-.50)))
