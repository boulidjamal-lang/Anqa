"""Machines des salles où l'on pousse (photos Matrix, Hammer Strength, gym80) : pectoraux et épaules."""
from pieces3d import *
def cadre_g3(s,m):
    """bâti des machines à pile Matrix : colonne à la droite de la personne, deux traverses, came et courroie"""
    no,ca=m["no"],m["ca"]; s.lev=tourpile(-.80,.16,-math.pi/2); bati([(-.76,.36,.275),(-.42,.37,.275),(0,.285,.275),(.20,.40,.275),(.415,.50,.275)],.050,.088,m); bati([(-.76,.38,.82),(-.40,.44,.82),(0,.46,.82),(.415,.50,.82)],.050,.088,m)
    M.tourne("came",(-.46,.33,.47),(-.43,.33,.47),[(0,.112),(.004,.122),(.026,.122),(.030,.112)],no,n=64); M.rond("arbre_came",(-.43,.33,.47),(-.03,.33,.47),.020,no,n=28); M.tube("courroie",(-.445,.225,.50),(-.72,.17,1.36),.024,.004,m["sa"],biseau=0)
@exo("pecs-convergent","m-presse-pectoraux-convergente")
class PecsConvergent(Deux):
    """deux bras articulés près du sol sur des axes de travers : les poignées se rapprochent en avançant (Matrix G3-S13)"""
    fort=("pectoral",); aide=("deltoide_avant","triceps"); vue=(38,15,5.,(0,0,.9),80); taille=(900,900); P=V((.235,-.315,.130)); AX=(math.cos(D(20)),-math.sin(D(20)),0); T=32; G=V((.365,-.115,.955)); GA=(.99,.12,0); HP=.30
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; cadre_g3(s,m); dossier((0,.105,.505),D(11),m=m); siege(-.045,.470,-.10,m)
        tube_([(0,.235,.02),(0,.300,.45),(0,.405,1.00),(0,.430,1.30)],.066,.080,m); pied_rond(0,.235,m); tube_([(.42,.50,.02),(.42,.50,.80),(.405,.49,1.06),(.31,.46,1.25),(.15,.435,1.31),(0,.430,1.31)],.062,.074,m,haut=(0,1,0)); pied_rond(.42,.50,m)
        tube_([(0,.28,.10),(0,.0,.10),(0,-.315,.118)],.055,.085,m); M.rond("traverse",(-.19,-.315,.130),(.19,-.315,.130),.038,no,n=40); M.tourne("galet",(-.075,.47,1.235),(-.045,.47,1.235),[(0,.052),(.006,.055),(.024,.055),(.030,.052)],ca,n=40)
        for g,L,l in s.leviers():
            u=s.ax(g)*g; p=s.pv(g); M.rond("axe",p-u*.052,p+u*.050,.047,no,n=44,biseau=.006); M.rond("axe_bout",p+u*.050,p+u*.058,.040,ca,n=40); M.boulon("vis",p+u*.058,u,.010,ch)
            M.balaye("bras",[l(.240,-.305,.15),l(.300,-.215,.33),l(.372,-.075,.60),l(.415,.000,.82),l(.424,.018,.96),l(.424,.014,1.055)],.050,.050,no,L,n=100,ns=28)
            M.balaye("poignee",[l(.424,.012,.955),l(.434,-.055,.956),l(.418,-.100,.955),l(.365,-.1145,.955),l(.292,-.1235,.955)],.0364,.0364,ca,L,n=70,ns=24); M.rond("embout",l(.294,-.1235,.955),l(.278,-.1252,.955),.0205,ch,L,n=32)
            M.balaye("poignee2",[l(.424,.014,1.050),l(.428,-.012,1.095),l(.424,-.060,1.118),l(.385,-.095,1.120),l(.315,-.108,1.116)],.0345,.0345,ca,L,n=70,ns=24); M.rond("embout",l(.317,-.108,1.116),l(.301,-.110,1.115),.0195,ch,L,n=32)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.assis((0,.0,.562),-11,dos=(-1,-1,-1,0,1),cou=5,tete=4,pied=(.145,-.46),ouvre=6,genou=(.06,-1,.45)); s.epaules(m(-20,10),m(-5,-5)); return s.mains_(d,q,(m(.85,.75),m(.45,.3),m(-.50,-.60)))
@exo("pecs-large","m-presse-pectoraux-large")
class PecsLarge(Deux):
    """presse large à disques : les bras pendent du haut du bâti, coudes ouverts (Hammer Strength Wide Chest)"""
    fort=("pectoral",); aide=("deltoide_avant","triceps"); vue=(38,5,5.,(0,0,.9),80); taille=(940,900); P=V((.505,-.290,1.690)); AX=(math.cos(D(7)),-math.sin(D(7)),0); T=-28.7; G=V((.425,-.130,.972)); GA=(.985,.10,-.13)
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; u=V((0,math.sin(D(14)),math.cos(D(14)))); n=V((0,-u.z,u.y)); B=V((0,.100,.545)); planche("dossier",B+u*.36-n*.034,.290,.70,.068,plan_de(u,n),m,taille=.86,rayon=.05); M.tole("tole_dos",[B+u*a+X*b-n*.072 for a,b in ((.06,-.09),(.66,-.09),(.66,.09),(.06,.09))],.008,no)
        planche("assise",(0,-.050,.440),.360,.400,.060,Matrix.Rotation(D(-4),3,"X"),m,rayon=.06,taille=1.); M.tole("sous",[(-.11,-.20,.404),(.11,-.20,.404),(.11,.10,.408),(-.11,.10,.408)],.010,no)
        carre((0,.03,.415),(0,.170,.06),.060,.070,m); carre((0,.245,.10),(0,.330,1.10),.060,.070,m); carre((0,-.50,.045),(0,.74,.045),.065,.060,m,bouts=ca); carre((-.50,.72,.045),(.50,.72,.045),.065,.060,m,haut=(0,0,1),bouts=ca); carre((-.24,-.47,.045),(.24,-.47,.045),.060,.055,m,haut=(0,0,1),bouts=ca)
        for z in (.62,1.10): carre((-.48,.72,z),(.48,.72,z),.050,.060,m,haut=(0,0,1))
        carre((-.50,.72,1.70),(.50,.72,1.70),.060,.060,m,haut=(0,0,1)); carre((0,.33,1.08),(0,.70,1.10),.050,.060,m)
        for g in (1,-1):
            carre((g*.48,.72,.03),(g*.48,.72,1.72),.065,.065,m); carre((g*.48,.20,.055),(g*.50,.36,1.68),.060,.065,m); carre((g*.48,.74,.050),(g*.48,.10,.050),.060,.055,m); carre((g*.20,-.45,.050),(g*.48,.14,.050),.055,.050,m,haut=(0,0,1)); carre((g*.48,.76,1.72),(g*.475,-.30,1.72),.060,.070,m)
            [patin(g*.48,y,m) for y in (.72,.18)]; M.tole("patte",[(g*.475,-.24,1.76),(g*.475,-.345,1.76),(g*.475,-.345,1.655),(g*.475,-.24,1.655)],.070,no,biseau=.008); [corne((g*.515,.72,z),(g,0,0),m,n=k) for z,k in ((.95,0),(.48,1))]
        for g,L,l in s.leviers():
            u=s.ax(g)*g; p=s.pv(g); M.rond("axe",p-u*.045,p+u*.040,.030,ch,n=36); M.rond("axe_bout",p+u*.036,p+u*.046,.040,no,n=36)
            M.tube("bras",l(.545,-.305,1.755),l(.512,-.118,.955),.048,.075,no,L,haut=(1,0,0),biseau=.009); corne(l(.560,-.250,1.480),(g,0,0),m,L,n=2)
            M.balaye("poignee",[l(.512,-.110,.995),l(.500,-.122,.978),l(.462,-.128,.974),l(.425,-.130,.972),l(.352,-.137,.982)],.0364,.0364,ca,L,n=60,ns=24); M.rond("embout",l(.354,-.1368,.9817),l(.340,-.138,.9835),.0200,ch,L,n=32)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.assis((0,.0,.560),-13,dos=(-1,-1,-1,0,1),cou=6,tete=5,pied=(.20,-.47)); s.epaules(m(-22,8),m(-4,-4)); return s.mains_(d,q,(m(1.,.9),m(.35,.2),m(-.30,-.45)))
@exo("developpe-debout","m-developpe-debout")
class DeveloppeDebout(Deux):
    """debout, dos contre l'appui : deux montants percés basculent vers l'avant depuis le sol (gym80)"""
    fort=("pectoral",); aide=("deltoide_avant","triceps","abdos","oblique"); vue=(18,13,6.,(0,0,1.),80); taille=(820,940); P=V((.470,-.030,.200)); T=23; G=V((.362,-.1453,1.38)); Z0=.05; RP=.0185
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; strie((0,-.10,s.Z0),1.18,1.14,.05,m); planche("appui",(0,.134,1.345),.275,.98,.080,plan_de((0,0,1),(0,-1,0)),m,rayon=.035); M.tube("couture",(-.136,.0925,1.50),(.136,.0925,1.50),.003,.005,m["ca"],biseau=0); perce((0,.215,.05),(0,.215,1.78),.060,m); M.tole("tole_dos",[(-.10,.180,.95),(.10,.180,.95),(.10,.180,1.74),(-.10,.180,1.74)],.008,no)
        for g in (1,-1): perce((g*.470,.36,.085),(g*.470,1.02,.085),.065,m); perce((g*.30,.36,.10),(g*.30,1.02,.10),.055,m); M.tole("gousset",[(g*.522,.09,.055),(g*.522,-.13,.055),(g*.522,-.085,.245),(g*.522,.025,.245)],.014,no); M.tole("gousset",[(g*.418,.09,.055),(g*.418,-.13,.055),(g*.418,-.085,.245),(g*.418,.025,.245)],.014,no); M.boulon("vis",(g*.530,-.03,.20),(g,0,0),.018,ch); [patin(g*.47,y,m) for y in (1.0,.62)]
        for y in (.44,.98): perce((-.50,y,.17),(.50,y,.17),.060,m,faces=((0,0,1),))
        perce((-.34,.215,.085),(.34,.215,.085),.055,m,faces=((0,1,0),)); s.Q=V((.400,.70,.185)); s.B2={}; s.BI={}; v=V((0,-.0972,.9953)); w=V((0,-.0972,.9953))
        for g,L,l in s.leviers():
            perce(l(.470,-.014,.10),l(.470,-.030-1.80*.0972,.20+1.80*.9953),.080,m,L,pas=.11,faces=((1,0,0),(0,1,0))); h=lambda x,z: l(x,-.030-(z-.20)*.0977,z)
            for z in (1.24,1.38,1.52): M.poignee("prise",h(.428,z),h(.300,z),.0180,ca,L,12); M.rond("embout",h(.302,z),h(.286,z),.0200,ch,L,n=32)
            M.balaye("arceau",[h(.430,1.70),h(.330,1.70),h(.272,1.685),h(.252,1.63),h(.250,1.40),h(.252,1.13),h(.272,1.085),h(.330,1.07),h(.430,1.07)],.032,.032,ca,L,n=130,ns=22)
            for z in (1.07,1.70): M.rond("bague",h(.432,z),h(.418,z),.0205,ch,L,n=28)
            q=V((g*s.Q.x,s.Q.y,s.Q.z)); E=s.B2[g]=vide("levier2",loc=q); perce((0,0,-.05),tuple(w*.44),.060,m,E,pas=.085); corne(tuple(w*.37+X*g*.032),(g,0,0),m,E,n=3); M.boulon("vis",(g*.032,0,0),(g,0,0),.014,ch,E)
            R=s.BI[g]=vide("bielle"); a=V((g*.415,0,0))+V((0,s.P.y,s.P.z))+v*.26; b=q+w*.26+X*g*.0; M.balaye("bielle",[a,a.lerp(b,.12)+Z*.055,a.lerp(b,.5)+Z*.07,a.lerp(b,.88)+Z*.055,b],.022,.022,no,R,n=50,ns=18); M.boulon("vis",a,(-g,0,0),.012,ch,R); s.v=v
        return
    def place(s,d,q):
        super().place(d,q)
        for g in (1,-1): R=s.Ro(g,q); tourner(s.B2[g],R); s.BI[g].location=(R@s.v-s.v)*.26
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.debout(q,incl=m(1,2),fl=.030-s.Z0,y=.0,pas=(.20,-.11),z=s.Z0,ecart=.125,ouvre=8,dos=(0,0,0,m(-1,0),m(-1,1)),cou=m(1,0)); d["G"],d["N"]={},{}; s.epaules(m(-20,8),m(-4,-4)); return s.mains_(d,q,(m(.9,.8),m(.45,.25),m(-.45,-.60)))
@exo("ecarte-decline","m-ecarte-decline")
class EcarteDecline(Deux):
    """écarté : chaque bras tourne autour d'un axe couché vers l'avant qui passe par l'épaule, les mains finissent devant le ventre (Matrix Magnum PL22)"""
    fort=("pectoral_bas","pectoral_haut"); aide=("deltoide_avant",); vue=(34,17,5.,(0,0,.9),80); taille=(1000,900); AL=D(18); P=V((.165,.320,.200)); AX=(0,-math.sin(D(18)),math.cos(D(18))); T=-97; G=V((.750,-.055,1.030)); GA=(0,math.sin(D(18)),-math.cos(D(18))); RP=.0175
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; u=V(s.AX); ub=V((0,math.sin(D(9)),math.cos(D(9)))); n=V((0,-ub.z,ub.y)); B=V((0,.098,.560)); planche("dossier",B+ub*.345-n*.034,.285,.66,.068,plan_de(ub,n),m,taille=.84,rayon=.05); M.tole("tole_dos",[B+ub*a+X*b-n*.072 for a,b in ((.10,-.08),(.60,-.08),(.60,.08),(.10,.08))],.008,no); siege(-.045,.470,-.07,m)
        tube_([(0,.215,.30),(0,.235,.62),(0,.290,.96)],.060,.075,m); tube_([(0,.235,.60),(0,.34,.64)],.050,.070,m)
        tube_([(0,.345,.05),(0,.345,1.12),(0,.385,1.38),(0,.530,1.53),(0,.72,1.56),(0,.91,1.53),(0,1.055,1.38),(0,1.095,1.12),(0,1.095,.05)],.066,.085,m,n=120); tube_([(0,.22,.30),(0,-.02,.16),(0,-.07,.10)],.055,.075,m) if 0 else None
        tube_([(0,-.05,.085),(0,.345,.085),(0,1.10,.085)],.060,.085,m)
        for y,w in ((-.02,.33),(1.095,.40)): tube_([(-w,y,.058),(0,y,.058),(w,y,.058)],.062,.085,m,haut=(0,0,1),bouts=ca); [patin(g*(w-.04),y,m) for g in (1,-1)]
        for g in (1,-1): corne((g*.040,1.095,.98),(g,0,0),m,n=1,ray=.17); corne((g*.040,1.095,.52),(g,0,0),m,n=0)
        M.tourne("galet",(-.045,.60,1.475),(-.015,.60,1.475),[(0,.050),(.006,.054),(.024,.054),(.030,.050)],ca,n=40); M.tourne("galet",(.015,.60,1.475),(.045,.60,1.475),[(0,.050),(.006,.054),(.024,.054),(.030,.050)],ca,n=40); M.rond("axe",(-.06,.60,1.475),(.06,.60,1.475),.014,ch,n=24)
        # levier de charge : il monte quand les bras se ferment
        E=s.E=vide("charge_l",loc=(0,.345,.80)); tube_([(0,0,0),(0,.20,-.085),(0,.49,-.205)],.060,.080,m,E); M.rond("axe",(-.055,0,0),(.055,0,0),.030,ch,E,n=32); M.rond("traverse",(-.06,.49,-.205),(.06,.49,-.205),.030,no,E,n=32); [corne((g*.058,.49,-.205),(g,0,0),m,E,n=2) for g in (1,-1)]; s.fil=[Cable(),Cable(),Cable()]
        for g,L,l in s.leviers():
            p=s.pv(g); w=u; M.tourne("came",p-w*.014,p+w*.014,[(0,.112),(.005,.122),(.023,.122),(.028,.112)],no,n=64); M.rond("moyeu",p-w*.075,p+w*.060,.040,no,n=40); [M.boulon("vis",p+w*.060+V((math.cos(a)*.0,0,0)),w,.012,ch) for a in (0,)]; M.tole("patte",[(g*.03,.300,.155),(g*.03,.365,.155),(g*.175,.365,.115),(g*.175,.300,.115)],.030,no)
            e=V((g,0,0)); tourplat=[V((g*.03,0,0))]; M.tole("plat",M.coins([w*.030+V((g*a,b*w.z,-b*w.y)) for a,b in ((-.02,-.055),(.16,-.02),(.16,.075),(-.02,.060))],.02),.012,no,L)
            M.balaye("bras",[l(.215,.342,.237),l(.330,.420,.290),l(.470,.450,.430),l(.565,.390,.660),l(.600,.275,.880),l(.602,.215,1.010)],.046,.046,no,L,n=110,ns=28); a=l(.602,.226,.985); M.rond("collier",a,a+V((0,-.012,.026)),.034,no,L,n=40)
            M.balaye("poignee",[l(.602,.213,1.005),l(.618,.165,.985),l(.668,.070,.955),l(.722,-.003,.936),l(.747,-.032,.944),l(.750,-.0345,.966),l(.750,-.055,1.030),l(.750,-.0825,1.1145)],.035,.035,ca,L,n=130,ns=24); z=l(.750,-.0815,1.1115); M.rond("embout",z,z+w*.016,.0195,ch,L,n=32); z=l(.668,.070,.955); M.rond("bague",z+V((-g*.006,.010,.003)),z+V((g*.006,-.010,-.003)),.0205,ch,L,n=28)
    def place(s,d,q):
        super().place(d,q); R=Matrix.Rotation(D(24)*q,3,"X"); tourner(s.E,R); A=V((0,.345,.80))+R@V((0,.34,-.115)); T_=V((0,.655,1.475)); s.fil[0].tend(A,T_)
        for k,g in ((1,1),(2,-1)): s.fil[k].tend((g*.030,.545,1.475),(g*.060,.43,.215))
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.assis((0,.0,.562),-8,dos=(-1,-1,0,m(-1,1),m(-1,2)),cou=m(3,5),tete=m(3,6),pied=(.21,-.46)); s.epaules(m(-22,6),m(-4,-8)); return s.mains_(d,q,(m(.45,.9),m(.80,.10),m(-.45,-.55)))
@exo("ecarte-incline","m-ecarte-incline")
class EcarteIncline(Deux):
    """écarté sur dossier incliné : les bras tournent autour d'un axe parallèle au buste, à hauteur d'épaule (gym80 Butterfly Dual)"""
    fort=("pectoral_haut","pectoral_bas"); aide=("deltoide_avant",); A=D(42); vue=(60,20,5.,(0,0,.9),80); taille=(1000,900); RP=.0175
    U=V((0,math.cos(D(42)),math.sin(D(42)))); N=V((0,-math.sin(D(42)),math.cos(D(42)))); E0=V((math.cos(D(-14)),0,0))+N*math.sin(D(-14)); SH=V((.182,.351,.925)); P=SH+U*.215; AX=tuple(U); T=-112; G=SH+E0*.585; GA=tuple(-U)
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; u,n=s.U,s.N; O=V((0,0,.455)); R=Matrix((X,u,n)).transposed(); S.coussin("dossier",O+u*.475-n*.034,.285,.89,.068,R,m["cu"],rayon=.045); M.tube("couture",O+u*.66-X*.142+n*.0005,O+u*.66+X*.142+n*.0005,.003,.004,ca,biseau=0); se=D(16); us=V((0,-math.cos(se),math.sin(se))); ns=V((0,math.sin(se),math.cos(se))); S.coussin("assise",O+us*.185-ns*.034,.300,.340,.068,Matrix((X,-us,ns)).transposed(),m["cu"],rayon=.055,taille=.94)
        carre(O+u*.05-n*.100,O+u*.90-n*.100,.055,.065,m); M.tole("platine",[O+u*a+X*b-n*.070 for a,b in ((.08,-.09),(.08,.09),(.84,.09),(.84,-.09))],.008,no); carre(O+us*.02-ns*.095,O+us*.30-ns*.095,.050,.060,m); M.rond("bequille",O+us*.26-ns*.11,(0,-.02,.13),.019,ch,n=28); M.rond("axe",(-.05,0,.355),(.05,0,.355),.022,no,n=28)
        q=O+u*.60-n*.13; M.rond("mat",(0,.60,.06),q,.045,no,n=40); M.rond("poutre",(0,-.40,.065),(0,.86,.065),.045,no,n=40); M.rond("pied",(0,-.02,.07),(0,.0,.36),.040,no,n=40)
        for y,w in ((.84,.36),(-.38,.17)): M.rond("traverse",(-w,y,.060),(w,y,.060),.045,no,n=40); [M.rond("bouchon",(g*w,y,.060),(g*(w+.014),y,.060),.047,ca,n=40) for g in (1,-1)]; [patin(g*(w-.03),y,m,.07,.07) for g in (1,-1)]
        for g in (1,-1): a=V((g*s.P.x,s.P.y,s.P.z)); b=a-n*.235; M.rond("potence",b,a-n*.035,.030,no,n=36); M.rond("traverse_h",V((0,b.y,b.z)),b,.034,no,n=36)
        M.rond("noix",q,V((0,0,0))+s.P-X*s.P.x-n*.235,.040,no,n=36)
        for g,L,l in s.leviers():
            p=s.pv(g); e=V((g*s.E0.x,s.E0.y,s.E0.z)); M.rond("moyeu",p-u*.055,p+u*.060,.043,no,n=44,biseau=.006); M.rond("moyeu_b",p+u*.060,p+u*.068,.034,ch,n=36)
            M.balaye("bras",[e*.035,e*.20+n*.012,e*.38+n*.014,e*.50-u*.005,e*.560-u*.040,e*.582-u*.095,e*.585-u*.140],.042,.042,no,L,n=90,ns=26); M.poignee("prise",e*.585-u*.140,e*.585-u*.290,.0175,ca,L,14); M.rond("embout",e*.585-u*.288,e*.585-u*.304,.0200,ch,L,n=32); z=e*.585-u*.132; M.rond("bague",z-u*.008,z+u*.008,.0235,ch,L,n=30)
            f=(-n*.95+V((g*.30,0,0))).normalized(); M.balaye("contre",[f*.03+u*.02,f*.20+u*.02,f*.36+u*.02],.040,.060,no,L,haut=tuple(u),n=20,ns=24,r=.012); corne(f*.33+u*.045,u,m,L,n=1,L=.19,ray=.165)
    def corps(s,q):
        r=s.r; m=lambda a,b:mel(a,b,q); r.neuf(); u,n=s.U,s.N; r.tronc(V((0,0,.455))+u*.105+n*.092,D(-48),dos=[D(a) for a in (-3,-3,-2,m(0,1),m(1,3))],cou=D(8),tete=D(6)); d={"G":{},"N":{}}; s.epaules(m(-22,18),m(-6,-5))
        for c,g in (("L",1),("R",-1)): d["g"+c]=r.jambe(c,(g*.27,-.400,.076),Matrix.Rotation(D(g*16),3,"Z"),(g*.35,-1,.5))
        v=n*m(-.85,-.1)+u*m(-.25,-.35); return s.mains_(d,q,(m(.35,1.),v.y,v.z))
@exo("epaules-convergent","m-epaules-convergent")
class EpaulesConvergent(Deux):
    """développé épaules : les bras pivotent derrière le dossier sur des axes de travers, les poignées se rapprochent en montant (Matrix G3-S23)"""
    fort=("deltoide_avant","deltoide_milieu"); aide=("triceps","pectoral_haut"); vue=(38,10,5.,(0,0,.9),80); taille=(860,960); P=V((.205,.585,1.325)); AX=(math.cos(D(20)),0,math.sin(D(20))); T=-50.3; G=V((.398,-.090,1.110)); GA=(.985,.02,-.17); HP=.30
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; cadre_g3(s,m); dossier((0,.105,.505),D(9),m=m); siege(-.045,.470,-.10,m)
        tube_([(0,.235,.02),(0,.290,.45),(0,.400,.95),(0,.540,1.24),(0,.585,1.325)],.066,.080,m); pied_rond(0,.235,m); tube_([(.415,.50,.02),(.415,.50,.75),(.405,.510,1.02),(.340,.550,1.22),(.205,.585,1.325)],.062,.074,m,haut=(0,1,0)); pied_rond(.415,.50,m); tube_([(0,.28,.10),(0,.0,.10),(0,-.07,.10)],.055,.085,m); M.rond("arbre",(-.20,.585,1.325),(.20,.585,1.325),.034,no,n=40)
        for g,L,l in s.leviers():
            u=s.ax(g)*g; p=s.pv(g); M.rond("moyeu",p-u*.062,p+u*.058,.046,no,n=44,biseau=.006); M.rond("moyeu_b",p+u*.058,p+u*.066,.036,ch,n=36); M.boulon("vis",p+u*.066,u,.010,ch)
            M.balaye("bras",[l(.225,.545,1.322),l(.320,.440,1.305),l(.430,.260,1.255),l(.482,.060,1.190),l(.490,-.050,1.150)],.048,.048,no,L,n=90,ns=28); M.rond("bout_bras",l(.490,-.046,1.1515),l(.4905,-.062,1.1455),.0262,ca,L,n=36)
            M.balaye("poignee",[l(.488,-.022,1.160),l(.478,-.066,1.136),l(.455,-.086,1.121),l(.398,-.090,1.110),l(.318,-.092,1.096)],.0364,.0364,ca,L,n=70,ns=24); M.rond("embout",l(.320,-.092,1.0965),l(.304,-.0922,1.094),.0205,ch,L,n=32)
            M.balaye("contre",[l(.205,.60,1.327),l(.215,.72,1.345),l(.235,.80,1.355)],.040,.040,no,L,n=24,ns=24); M.rond("contrepoids",l(.235,.795,1.285),l(.235,.795,1.425),.058,m["fo"],L,n=48,biseau=.010)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.assis((0,.0,.562),-9,dos=(-1,-1,-1,0,0),cou=m(5,7),tete=m(4,0),pied=(.20,-.46)); s.epaules(m(-10,-4),m(4,30)); return s.mains_(d,q,(m(.75,.9),m(.30,.10),m(-.75,-.35)))
@exo("viking-press","m-viking-press")
class VikingPress(Deux):
    """debout face à la machine : deux longs bras qui pivotent en haut des montants, poignées à hauteur d'épaules (gym80)"""
    fort=("deltoide_avant","deltoide_milieu"); aide=("triceps","pectoral_haut","abdos"); vue=(64,8,6.,(0,0,1.),80); taille=(1040,960); P=V((.165,-1.300,1.740)); T=34; G=V((.325,-.240,1.395)); RP=.0178; GA=(.985,.17,0)
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; u=(V((0,1.055,-.355))).normalized()
        for g in (1,-1):
            M.rond("montant",(g*.235,-1.50,.05),(g*.212,-1.285,1.80),.044,no,n=44); M.rond("chapeau",(g*.2118,-1.2835,1.80),(g*.2117,-1.2825,1.812),.046,ca,n=44); M.rond("pied_av",(g*.245,-.56,.05),(g*.185,-.66,.72),.040,no,n=40); M.rond("bouchon",(g*.185,-.66,.72),(g*.184,-.6615,.732),.042,ca,n=40)
            for z,k in ((1.18,0),(.62,1)): a=V((g*.235,-1.50,.05)).lerp(V((g*.212,-1.285,1.80)),(z-.05)/1.75); corne(a+X*g*.045,(g,0,0),m,n=k,ray=.16)
        for y,w in ((-.56,.36),(-1.50,.33)): M.rond("traverse",(-w,y,.050),(w,y,.050),.046,no,n=44); [M.rond("bouchon",(g*w,y,.050),(g*(w+.014),y,.050),.049,ca,n=44) for g in (1,-1)]
        M.rond("poutre_sol",(0,-.56,.050),(0,-1.50,.050),.040,no,n=40); M.rond("traverse_m",(-.19,-.645,.620),(.19,-.645,.620),.038,no,n=40); M.rond("poutre_m",(0,-.645,.620),(0,-1.415,.72),.045,no,n=40); M.rond("traverse_a",(-.23,-1.415,.72),(.23,-1.415,.72),.034,no,n=36); M.rond("arbre",(-.25,-1.300,1.740),(.25,-1.300,1.740),.024,ch,n=36)
        M.rond("butee_mat",(0,-.80,.62),(0,-.765,1.13),.055,no,n=44); M.tole("plaque",M.coins([(a*.070,-.722,b) for a,b in ((-1,1.06),(1,1.06),(1,1.32),(-1,1.32))],.03,8),.010,m["ra"]); M.tube("butee",(-.19,-.735,1.345),(.19,-.735,1.345),.060,.050,ca,biseau=.010); M.tube("patte",(0,-.755,1.10),(0,-.738,1.33),.06,.05,no)
        for g,L,l in s.leviers():
            M.rond("bras",-u*.36,u*.965,.0385,no,L,n=44,biseau=.004); M.rond("bouchon",u*.962,u*.975,.0400,ca,L,n=44); M.rond("bouchon",-u*.372,-u*.358,.0400,ca,L,n=44); M.rond("moyeu",(-.055,0,0),(.055,0,0),.048,no,L,n=44); M.tole("carter",M.coins([u*a+V((0,.0,0))+V((0,-u.z,u.y))*b for a,b in ((-.02,.052),(.30,.052),(.36,.0),(.30,-.050),(-.02,-.050))],.02),.088,no,L,biseau=.008)
            a=u*.915; b=V((g*(s.G.x-s.P.x),s.G.y-s.P.y,s.G.z-s.P.z)); w=V((g*s.GA[0],s.GA[1],0)).normalized(); M.balaye("poignee",[a,a+V((g*.050,.030,-.006)),b-w*.095+V((0,-.022,.0)),b-w*.050,b,b+w*.085],.0356,.0356,ch,L,n=90,ns=26); M.rond("embout",b+w*.083,b+w*.097,.0195,ca,L,n=32)
            a=u*.72; M.balaye("poignee2",[a,a+V((g*.07,.005,.0)),a+V((g*.13,.03,.045)),a+V((g*.165,.06,.15)),a+V((g*.175,.07,.24))],.034,.034,ch,L,n=70,ns=24); corne(u*.47+X*g*.040,(g,0,0),m,L,n=2,ray=.165)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.debout(q,incl=m(1,4),fl=.022,y=.02,ecart=.150,dos=(0,0,m(-1,0),m(-1,0),m(-1,1)),cou=m(-2,-6),tete=m(0,-6)); d["G"],d["N"]={},{}; s.epaules(m(0,4),m(4,30)); return s.mains_(d,q,(m(.55,.9),m(-.20,.25),m(-.90,-.40)))
@exo("laterale-debout","m-elevation-laterale-debout")
class LateraleDebout(Deux):
    """debout face à la colonne : chaque bras tourne autour d'un axe à hauteur d'épaule (gym80)"""
    fort=("deltoide_milieu",); aide=("deltoide_avant","deltoide_arriere","trapeze_haut"); vue=(147,9,6.,(0,0,1.),80); taille=(980,960); Z0=.12; R0=.600; P=V((.185,-.360,1.545)); AX=(0,1,0); T=-76; e0=V((math.sin(D(12)),0,-math.cos(D(12)))); G=V((.185,-.060,1.545))+e0*.600; GA=(0,1,0); RP=.0170
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; h=s.Z0; strie((0,.02,h),.72,.66,.030,m); [carre((g*.30,-.29,h-.055),(g*.30,.33,h-.055),.05,.05,m) for g in (1,-1)]; [carre((-.33,y,h-.055),(.33,y,h-.055),.05,.05,m,haut=(0,0,1)) for y in (-.27,.31)]; [patin(a*.29,b,m,.06,.06) for a in (1,-1) for b in (-.25,.29)]
        M.rond("colonne",(0,-.560,.03),(0,-.560,1.60),.072,no,n=56); M.rond("chapeau",(0,-.560,1.60),(0,-.560,1.612),.060,ca,n=48); M.tube("tete",(-.20,-.560,1.545),(.20,-.560,1.545),.110,.085,no,biseau=.014); tube_([(0,-.56,.055),(0,-1.05,.055)],.07,.07,m); tube_([(-.34,-1.05,.055),(0,-1.05,.055),(.34,-1.05,.055)],.062,.070,m,haut=(0,0,1),bouts=ca); [patin(g*.30,-1.05,m) for g in (1,-1)]
        M.tole("glissiere",[(-.33,-.345,.07),(.33,-.345,.07),(.33,-.345,.30),(-.33,-.345,.30)],.030,no); [M.rond("guide",(g*.20,-.315,.10),(g*.20,-.315,.33),.014,ch,n=24) for g in (1,-1)]; M.tole("console",M.coins([(-.36,-.38,.335),(.36,-.38,.335),(.36,-.30,.335),(-.36,-.30,.335)],.03),.030,no); M.rond("vis_h",(0,-.315,.10),(0,-.315,.40),.012,ch,n=24); M.tourne("volant",(0,-.315,.385),(0,-.315,.410),[(0,.020),(.004,.055),(.018,.058),(.025,.050)],no,n=48); tube_([(0,-.36,.10),(0,-.56,.10)],.10,.09,m)
        tube_([(0,-.60,.70),(0,-.78,.70),(0,-.86,.60),(0,-.88,.08)],.070,.070,m,n=50); [corne((g*.036,-.875,.38),(g,0,0),m,n=2,ray=.17) for g in (1,-1)]
        for g,L,l in s.leviers():
            e=V((g*s.e0.x,0,s.e0.z)); p=s.pv(g); M.rond("fourreau",p+Y*.030,p-Y*.340,.052,no,n=48,biseau=.006); M.rond("arbre",(0,-.42,0),(0,.055,0),.030,ch,L,n=36); M.rond("moyeu",(0,.036,0),(0,.084,0),.050,no,L,n=44); M.boulon("vis",(0,.084,0),(0,1,0),.012,ch,L)
            y=.060; M.balaye("bras",[V((0,y,0)),e*.20+Y*y,e*.38+Y*(y+.002),e*.510+Y*(y+.020),e*.580+Y*(y+.075),e*.600+Y*(y+.135),e*.600+Y*(y+.172)],.042,.042,no,L,n=100,ns=28); M.poignee("prise",e*.600+Y*.228,e*.600+Y*.375,.0170,ca,L,14); M.rond("embout",e*.600+Y*.373,e*.600+Y*.388,.0195,ch,L,n=30)
            # de l'autre côté, la manivelle porte les disques
            M.balaye("manivelle",[V((0,-.385,0)),e*.16-Y*.385,e*.33-Y*.385],.040,.060,no,L,haut=(0,1,0),n=20,ns=24,r=.012); M.rond("moyeu2",(0,-.360,0),(0,-.412,0),.048,no,L,n=40); corne(e*.31-Y*.400,(0,-1,0),m,L,n=2,ray=.140,L=.18)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.debout(q,incl=2,fl=.022-s.Z0,y=.0,z=s.Z0,ecart=.145,cou=1); d["G"],d["N"]={},{}; s.epaules(m(2,-4),m(-3,7)); return s.mains_(d,q,(m(.5,.15),m(.9,.9),m(-.1,-.45)))
@exo("tres-incline","m-developpe-tres-incline")
class TresIncline(Deux):
    """développé très incliné à disques : les bras pivotent en haut, derrière le dossier (Hammer Strength Super Incline)"""
    fort=("pectoral_haut","deltoide_avant"); aide=("pectoral_bas","triceps","deltoide_milieu"); vue=(42,12,5.,(0,0,.9),80); taille=(940,920); P=V((.330,.640,1.330)); AX=(math.cos(D(14)),0,math.sin(D(14))); T=-39.2; G=V((.385,-.075,1.075)); GA=(.985,.05,-.16)
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; t=D(25); u=V((0,math.sin(t),math.cos(t))); n=V((0,-u.z,u.y)); B=V((0,.092,.530)); planche("dossier",B+u*.400-n*.034,.300,.80,.068,plan_de(u,n),m,taille=.80,rayon=.05); M.tole("tole_dos",[B+u*a+X*b-n*.072 for a,b in ((.08,-.09),(.74,-.08),(.74,.08),(.08,.09))],.008,no)
        planche("assise",(0,-.055,.445),.360,.400,.062,Matrix.Rotation(D(-10),3,"X"),m,rayon=.06,taille=1.); M.tole("sous",[(-.11,-.20,.428),(.11,-.20,.428),(.11,.10,.378),(-.11,.10,.378)],.010,no); carre((0,.04,.385),(0,.17,.05),.060,.070,m); carre((0,.225,.44),(0,.545,1.12),.060,.060,m); carre((0,.17,.10),(0,.235,.47),.060,.070,m)
        carre((0,-.42,.045),(0,.94,.045),.065,.060,m,bouts=ca); carre((-.50,.92,.045),(.50,.92,.045),.065,.060,m,haut=(0,0,1),bouts=ca); carre((-.47,-.10,.045),(.47,-.10,.045),.060,.055,m,haut=(0,0,1),bouts=ca)
        for z in (.55,1.12): carre((-.46,.92,z),(.46,.92,z),.050,.060,m,haut=(0,0,1))
        carre((0,.545,1.12),(0,.90,1.12),.050,.060,m); carre((-.46,.70,1.40),(.46,.70,1.40),.050,.055,m,haut=(0,0,1))
        for g in (1,-1):
            carre((g*.46,.92,.03),(g*.46,.92,1.42),.065,.065,m); carre((g*.46,.90,1.40),(g*.455,.60,1.400),.060,.065,m); carre((g*.47,-.08,.055),(g*.46,.30,.90),.055,.060,m); carre((g*.46,.30,.88),(g*.46,.66,1.37),.055,.060,m); carre((g*.47,-.10,.050),(g*.46,.92,.050),.055,.050,m); [patin(g*.46,y,m) for y in (.92,-.08)]
            M.tole("patte",M.coins([(g*.455,.585,1.43),(g*.455,.70,1.43),(g*.455,.70,1.275),(g*.455,.585,1.275)],.02),.012,no); [corne((g*.495,.92,z),(g,0,0),m,n=k) for z,k in ((.92,1),(.42,1))]
        for g,L,l in s.leviers():
            u_=s.ax(g)*g; p=s.pv(g); M.rond("axe",p-u_*.055,p+u_*.125,.024,ch,n=32); M.rond("moyeu",-u_*.045,u_*.050,.044,no,L,n=40)
            M.tube("bras",l(.335,.700,1.352),l(.475,-.020,1.095),.048,.072,no,L,haut=(1,0,0),biseau=.009); M.tole("bout",[l(.452,.022,1.145),l(.500,.022,1.145),l(.500,-.040,1.050),l(.452,-.040,1.050)],.020,no,L); corne(l(.435,.300,1.212),(g,0,0),m,L,n=2)
            M.balaye("poignee",[l(.476,-.005,1.108),l(.470,-.048,1.090),l(.442,-.070,1.083),l(.385,-.075,1.075),l(.305,-.079,1.062)],.0364,.0364,ca,L,n=70,ns=24); M.rond("embout",l(.307,-.079,1.0625),l(.291,-.0798,1.060),.0205,ch,L,n=32)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.assis((0,.0,.560),-24,dos=(-1,-1,-1,0,1),cou=12,tete=10,pied=(.20,-.47)); s.epaules(m(-20,4),m(0,14)); return s.mains_(d,q,(m(.80,.85),m(.35,.10),m(-.65,-.50)))
