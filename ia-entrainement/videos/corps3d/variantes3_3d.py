"""Machines des photos, haut du corps : écartés, arrière d'épaules, rowing circulaire, triceps au-dessus de la tête, tirage haut."""
from variantes2_3d import *
class Bascule:
    """les disques sur un balancier au pied de la machine, tiré vers le haut par une courroie"""
    BC=(0,.62,.50); BL=.40; BS=1; BA=(-20,24); BF=(0,.50,1.50); BW=.045; BN=2; BR=.170
    def bascule(s,m):
        c=V(s.BC); C=s.C=vide("balancier",loc=c); M.rond("arbre",(-.085,0,0),(.085,0,0),.028,m["ch"],C,n=32); M.balaye("bras_b",[(0,0,0),(0,s.BS*s.BL*.5,0),(0,s.BS*(s.BL+.05),0)],.052,.075,m["no"],C,haut=(1,0,0),n=20,ns=24,r=.014)
        for g in (1,-1): corne((g*s.BW,s.BS*s.BL,0),(g,0,0),m,C,n=s.BN,ray=s.BR,L=.06+.035*s.BN); tube_([(g*.075,c.y,.055),(g*.075,c.y,c.z*.5),(g*.075,c.y,c.z+.035)],.045,.065,m,n=5)
        s.filb=Cable()
    def place(s,d,q):
        super().place(d,q); R=rx(D(s.BS*mel(*s.BA,q))); tourner(s.C,R); s.filb.tend(V(s.BC)+R@V((0,s.BS*s.BL*.62,.035)),V(s.BF))
# ------------------------------------------------------------------ écartés, axes verticaux au-dessus des épaules
class BrasHauts(Deux):
    """deux bras suspendus à un portique : l'axe est vertical, au-dessus de l'épaule"""
    ZT=1.86; AX=(0,0,1); GA=(0,0,-1); RP=.0178; RG=.60; ZG=1.02; RV=.665; A0=0.
    def __init_subclass__(c,**k):
        super().__init_subclass__(**k)
        if hasattr(c,"PX"): a=D(c.A0); c.P=V((c.PX,c.PY,c.ZT)); c.G=V((c.PX+c.RG*math.cos(a),c.PY+c.RG*math.sin(a),c.ZG))
    def bras(s,m):
        no,ca,ch=m["no"],m["ca"],m["ch"]; zt,zg=s.ZT,s.ZG; a=D(s.A0)
        for g,L,l in s.leviers():
            e=V((g*math.cos(a),math.sin(a),0)); o=V((0,0,zg-zt)); M.rond("fourreau",s.pv(g)+Z*.005,s.pv(g)+Z*.085,.050,no,n=46,biseau=.006); M.rond("moyeu",-Z*.055,Z*.005,.048,no,L,n=46,biseau=.006); M.rond("moyeu_b",-Z*.063,-Z*.055,.034,ch,L,n=36)
            M.balaye("bras",[e*.02-Z*.025,e*s.RV*.55-Z*.025,e*(s.RV-.05)-Z*.03,e*s.RV-Z*.10,e*s.RV+o*.5,e*s.RV+o+Z*.02,e*(s.RV-.005)+o-Z*.115],.042,.042,no,L,haut=(-math.sin(a)*g,math.cos(a),0),n=120,ns=26)
            M.balaye("poignee",[e*s.RV+o+Z*.155,e*(s.RG+.02)+o+Z*.160,e*s.RG+o+Z*.135,e*s.RG+o,e*s.RG+o-Z*.095,e*(s.RG+.02)+o-Z*.112,e*s.RV+o-Z*.108],.0352,.0352,ca,L,n=100,ns=24)
@exo("ecarte-assis-disques","m-ecarte-assis-disques")
class EcarteAssisDisques(Bascule,BrasHauts):
    """écarté assis : dos calé, les mains se rejoignent devant la poitrine ; les bras pendent du portique (Panatta Pec Fly)"""
    fort=("pectoral",); aide=("deltoide_avant",); vue=(38,11,5.,(0,0,.9),80); taille=(960,940); PX=.120; PY=.03; A0=4; T=-97; BC=(0,.66,.46); BF=(0,.42,1.52)
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; dossier((0,.105,.505),D(6),tete=False,m=m); siege(-.045,.470,-.10,m); tube_([(0,.285,.05),(0,.285,.80),(0,.300,1.45),(0,.270,1.86),(0,.16,1.985),(0,.03,1.985)],.066,.085,m,n=110); M.tube("traverse_h",(-.185,.03,1.985),(.185,.03,1.985),.085,.085,no,biseau=.012)
        chassis(m,(.285,.98),w=.40); tube_([(0,.285,.058),(0,-.40,.058)],.066,.085,m,n=5,bouts=ca); M.tube("patte",(0,.25,.62),(0,.19,.62),.05,.05,no); tube_([(0,.32,1.45),(0,.42,1.50)],.045,.055,m,n=4); M.tourne("galet",(-.014,.42,1.50),(.014,.42,1.50),[(0,.046),(.006,.050),(.014,.042),(.022,.050),(.028,.046)],ca,n=44); s.bras(m); s.bascule(m)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.assis((0,.0,.562),-6,dos=(0,0,-1,m(-1,0),m(-1,1)),cou=3,tete=3); s.epaules(m(-20,16),m(-4,-5)); return s.mains_(d,q,(m(.15,1.),m(.9,.15),m(-.55,-.45)))
@exo("ecarte-debout-guide","m-ecarte-debout-guide")
class EcarteDeboutGuide(BrasHauts):
    """écarté debout, dos à la machine, un pied devant l'autre"""
    fort=("pectoral",); aide=("deltoide_avant",); vue=(38,8,6.,(0,0,1.1),80); taille=(900,1000); ZT=2.16; ZG=1.34; PX=.120; PY=.0; A0=5; T=-98; HP=.34
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; s.lev=tourpile(0,.60,math.pi,h=2.12,plaques=22,choisies=9); M.tole("plateau",M.coins([(a*.46,y,.020) for a,y in ((-1,.55),(1,.55),(1,-.62),(-1,-.62))],.05),.030,ca,biseau=.006); [carre((g*.46,-.60,.03),(g*.46,.66,.03),.05,.05,m,haut=(0,0,1)) for g in (1,-1)]
        for g in (1,-1): tube_([(g*.20,.56,1.86),(g*.20,.42,2.14),(g*.17,.22,2.285),(g*.12,.0,2.285)],.055,.075,m,n=60)
        M.tube("traverse_h",(-.185,.0,2.285),(.185,.0,2.285),.085,.085,no,biseau=.012); s.bras(m)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.debout(q,incl=6,fl=.045-.035,y=.02,z=.035,pas=(.16,-.20),talon=(0,26),ecart=.10,ouvre=5,cou=-1); d["G"],d["N"]={},{}; s.epaules(m(-20,16),m(-4,-5)); return s.mains_(d,q,(m(.15,1.),m(.9,.15),m(-.55,-.45)))
@exo("arriere-epaules-disques","m-arriere-epaules-disques")
class ArriereEpaulesDisques(Bascule,BrasHauts):
    """arrière d'épaules : poitrine contre l'appui, les bras s'ouvrent à l'horizontale (Panatta)"""
    fort=("deltoide_arriere","infra"); aide=("trapeze_moyen","grand_rond","trapeze_haut"); vue=(142,14,5.,(0,-.2,.9),80); taille=(960,940); PX=.175; PY=-.02; A0=-92; T=90; ZG=1.075; RG=.570; BC=(0,-.76,.46); BS=-1; BF=(0,-.56,1.52)
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; siege(.10,.500,.02,m,cote=-1); tirer3d.appui_poitrine(m,1.000,h=.16); M.tube("coulisse",(0,-.16,1.0),(0,-.38,1.0),.045,.050,ch); tube_([(0,-.40,.05),(0,-.40,.80),(0,-.42,1.45),(0,-.36,1.86),(0,-.22,1.985),(0,-.02,1.985)],.062,.080,m,n=110); M.tube("traverse_h",(-.235,-.02,1.985),(.235,-.02,1.985),.085,.085,no,biseau=.012)
        chassis(m,(-1.08,.14),w=.38); tube_([(0,-.44,1.45),(0,-.56,1.50)],.045,.055,m,n=4); M.tourne("galet",(-.014,-.56,1.50),(.014,-.56,1.50),[(0,.046),(.006,.050),(.014,.042),(.022,.050),(.028,.046)],ca,n=44); s.bras(m); s.bascule(m)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.assis((0,.105,.592),5,dos=(0,0,0,m(0,-1),m(1,-2)),cou=m(-3,0),pied=(.20,-.36),ouvre=10,genou=(.34,-1,.3)); s.epaules(m(12,-22),m(0,2)); return s.mains_(d,q,(m(1.,.15),m(.1,.55),m(-.35,-.75)))
@exo("ecarte-allonge-disques","m-ecarte-allonge-disques")
class EcarteAllongeDisques(Deux):
    """écarté allongé : axes le long du corps, à hauteur d'épaule, les mains se rejoignent au-dessus de la poitrine (Panatta)"""
    fort=("pectoral",); aide=("deltoide_avant",); vue=(56,20,5.,(0,0,.7),80); taille=(1020,880); E0=V((math.cos(D(-8)),0,math.sin(D(-8)))); P=V((.150,.640,.575)); AX=(0,1,0); T=-97; G=V((.150,.285,.575))+E0*.585; GA=(0,-1,0); RP=.0175
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; planche("banc",(0,.145,.431),.300,.980,.062,Matrix.Identity(3),m,rayon=.05); M.tole("sous",[(-.11,-.30,.394),(.11,-.30,.394),(.11,.58,.394),(-.11,.58,.394)],.012,no); tube_([(0,-.30,.365),(0,.20,.365),(0,.60,.365)],.060,.075,m,n=6); tube_([(0,-.22,.34),(0,-.27,.05)],.060,.075,m,n=6)
        chassis(m,(-.30,1.02),w=.40); tube_([(0,.66,.05),(0,.68,.35),(0,.72,.560)],.066,.085,m,n=10); M.tube("tete",(-.20,.735,.575),(.20,.735,.575),.090,.090,no,biseau=.012)
        for g,L,l in s.leviers():
            e=V((g*s.E0.x,0,s.E0.z)); p=s.pv(g); M.rond("fourreau",p+Y*.050,p+Y*.165,.050,no,n=46,biseau=.006); M.rond("arbre",(0,-.03,0),(0,.245,0),.027,ch,L,n=36); M.rond("moyeu",(0,-.012,0),(0,.046,0),.048,no,L,n=44)
            M.balaye("bras",[Y*.015,e*.22+Y*.012,e*.44+Y*.004,e*.545-Y*.045,e*.583-Y*.125,e*.585-Y*.215],.042,.042,no,L,n=100,ns=26); M.poignee("prise",e*.585-Y*.270,e*.585-Y*.440,.0175,ca,L,14); M.rond("embout",e*.585-Y*.438,e*.585-Y*.454,.0200,ch,L,n=32); M.rond("bague",e*.585-Y*.210,e*.585-Y*.272,.0225,ch,L,n=30)
            f=V((g*.26,0,-.96)).normalized(); M.balaye("contre",[f*.03+Y*.205,f*.16+Y*.205,f*.31+Y*.205],.040,.060,no,L,haut=(0,1,0),n=20,ns=24,r=.012); corne(f*.285+Y*.228,(0,1,0),m,L,n=2,L=.16,ray=.155)
    def corps(s,q):
        r=s.r; m=lambda a,b:mel(a,b,q); r.neuf(); r.tronc(V((0,-.195,.555)),D(-90),dos=[D(a) for a in (-1,-1,-1,m(-1,0),m(0,2))],cou=D(4),tete=D(3)); d={"G":{},"N":{}}; s.epaules(m(-20,16),m(-5,-5))
        for c,g in (("L",1),("R",-1)): d["g"+c]=r.jambe(c,(g*.255,-.640,.076),Matrix.Rotation(D(g*14),3,"Z"),(g*.35,-.7,1.))
        return s.mains_(d,q,(m(.1,1.),m(-.25,-.25),m(-1.,-.1)))
# ------------------------------------------------------------------ rowing circulaire
class RowingCirc_(tirer3d.RowingHautDos):
    fort=("dorsal","grand_rond","trapeze_moyen"); aide=("trapeze_bas","infra","deltoide_arriere","biceps","brachial"); vue=(140,20,5.,(0,-.3,.8),80); P=V((.046,-.310,.985)); T=97; G=V((.150,-.640,.985)); GA=(0,.04,-1); HP=.30
    LOIN=("fourreau","moyeu","M.balaye(","embout","pv(g)")
    def bras(s,m):
        no,ca,ch=m["no"],m["ca"],m["ch"]; zb=-.155
        M.tube("noix",(-.085,-.330,.770),(.085,-.330,.770),.090,.060,no,biseau=.010); tube_([(0,-.235,.80),(0,-.330,.775)],.05,.06,m,n=4)
        for g,L,l in s.leviers():
            p=s.pv(g); M.rond("moyeu",Z*(zb-.030),Z*(zb+.030),.037,no,L,n=44,biseau=.006); M.rond("moyeu_b",Z*(zb+.030),Z*(zb+.038),.026,ch,L,n=36); M.rond("arbre",p+Z*(zb-.060),p+Z*(zb-.028),.022,ch,n=30)
            k=V((g*(s.G.x-s.P.x),s.G.y-s.P.y,0)); u=k.normalized(); w=V((-u.y*g,u.x*g,0))      # w : du côté extérieur
            M.balaye("bras",[u*.02+Z*zb,k*.45+Z*zb+w*.045,k*.85+Z*zb+w*.060,k+w*.045+Z*(zb+.015),k+w*.030+Z*(zb+.045)],.040,.040,no,L,n=80,ns=26); M.balaye("poignee",[k+w*.030+Z*(zb+.035),k+w*.006+Z*(zb+.065),k+Z*(zb+.095),k,k+Z*.085],.0354,.0354,ca,L,n=60,ns=24); M.rond("embout",k+Z*.083,k+Z*.099,.0200,ch,L,n=32)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.assis_dos(q,H=(0,.118,.630),incl=(7,6),av=(22,-24),ha=(2,-4),pied=(.175,-.480),genou=(.20,-1,.4)); return s.mains_(d,q,(1.,m(.35,.95),m(-.60,-.50)))
@exo("rowing-circulaire-guide","m-rowing-circulaire-guide")
class RowingCirculaireGuide(RowingCirc_):
    def mat(s): sans(tirer3d.RowingHautDos,s.LOIN)(s); s.bras(mm())
@exo("rowing-circulaire-disques","m-rowing-circulaire-disques")
class RowingCirculaireDisques(Bascule,RowingCirc_):
    BC=(0,-.88,.42); BS=-1; BL=.38; BF=(0,-.62,1.02); BR=.165
    def mat(s):
        m=mm(); sans(tirer3d.RowingHautDos,s.LOIN+("tourpile","-.74,-.52","arbre_came",'"came"'))(s); s.lev=None; s.bras(m); chassis(m,(-1.16,.12),w=.36); tube_([(0,-.50,.90),(0,-.62,1.00)],.045,.055,m,n=4); M.tourne("galet",(-.014,-.62,1.00),(.014,-.62,1.00),[(0,.040),(.006,.044),(.014,.036),(.022,.044),(.028,.040)],m["ca"],n=44); s.bascule(m)
# ------------------------------------------------------------------ triceps au-dessus de la tête
class TricepsTete_(Assis):
    """assis, coudes vers le haut : la barre part derrière la tête et monte ; l'axe passe par les coudes (Panatta French Press)"""
    fort=("triceps",); aide=(); vue=(46,9,5.,(0,0,1.),80); taille=(960,980); E=V((0,-.050,1.380)); F=(262,172); RB=.345; XL=.350; XM=.46; XG=.105; HP=.30
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; E=s.E; dossier((0,.105,.505),D(6),tete=False,m=m); siege(-.045,.470,-.10,m); tube_([(0,.265,.05),(0,.265,.60),(0,.285,1.02)],.066,.085,m,n=10); chassis(m,(.265,),w=s.XM+.05,axe=False); tube_([(0,.265,.058),(0,-.50,.058)],.066,.085,m,n=5,bouts=ca); M.tube("patte",(0,.25,.62),(0,.19,.62),.05,.05,no)
        for g in (1,-1): tube_([(g*s.XM,.265,.055),(g*s.XM,.245,.60),(g*s.XM,.13,1.05),(g*s.XM,E.y,E.z+.03)],.052,.075,m,n=50); M.rond("arbre",(g*(s.XL-.030),E.y,E.z),(g*(s.XM+.045),E.y,E.z),.024,ch,n=34)
        carre((-s.XM,.25,.48),(s.XM,.25,.48),.055,.070,m,haut=(0,0,1)); L=s.L=vide("levier",loc=E); x=s.XL
        for g in (1,-1): M.rond("moyeu",(g*(x-.028),0,0),(g*(x+.030),0,0),.046,no,L,n=44); M.balaye("bras",[(g*x,0,0),(g*x,0,-.18),(g*x,0,-s.RB+.05),(g*(x-.045),0,-s.RB),(g*(x-.10),0,-s.RB)],.036,.036,no,L,haut=(0,1,0),n=60,ns=26); M.poignee("prise",(g*.030,0,-s.RB),(g*.185,0,-s.RB),.0175,ca,L,12); corne((g*(x+.022),0,-.245),(g,0,0),m,L,n=1,ray=.135,L=.12)
        M.rond("barre",(-x+.09,0,-s.RB),(x-.09,0,-s.RB),.0160,ch,L,n=30)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); a=m(*s.F); d=s.assis((0,.0,.562),-6,dos=(0,0,-1,-1,0),cou=7,tete=6); s.epaules(m(6,4),m(34,38)); e=dire(a)
        for c,g in (("L",1),("R",-1)): G=s.E+e*s.RB+X*g*s.XG; A=s.r.porte("upperarm01."+c).translation; s.main(d,c,G,(g,0,0),None,V((g*.195,s.E.y,s.E.z))-(A+G)/2,.0180)
        d["a"]=a; return d
    def place(s,d,q): s.L.rotation_euler=(-D(d["a"]),0,0)
@exo("triceps-tete-disques","m-triceps-tete-disques")
class TricepsTeteDisques(TricepsTete_): XM=.560
@exo("triceps-tete-guide","m-triceps-tete-guide")
class TricepsTeteGuide(Pile,TricepsTete_):
    TO=(-.96,.10,-math.pi/2); HT=1.72; POU=(([(-.92,.265,.10),(-.60,.265,.10),(-.40,.265,.08)],.075,.11),([(-.92,.06,1.32),(-.66,-.02,1.35),(-.46,-.050,1.365)],.05,.07))
    def plus(s,m,p): came(m,(-.545,s.E.y,s.E.z),(-.515,s.E.y,s.E.z),.11)
# ------------------------------------------------------------------ tirage haut
@exo("tirage-haut-guide","m-tirage-haut-guide")
class TirageHautGuide(tirer3d.Tire):
    """tirage haut : poitrine contre l'appui, deux bras articulés devant ; les mains partent en haut devant et reviennent aux épaules en s'écartant (Precor)"""
    fort=("dorsal","grand_rond","trapeze_moyen"); aide=("trapeze_bas","infra","deltoide_arriere","biceps","brachial"); vue=(146,12,5.,(0,-.4,1.),80); taille=(900,960); P=V((.235,-.720,.990)); AX=(math.cos(D(13)),-math.sin(D(13)),0); T=-56; G=V((.190,-.475,1.530)); GA=(1,.0,-.12); HP=.34; RP=.0180
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; s.lev=tourpile(0,-1.02,0,h=1.80,plaques=20,choisies=9); siege(.10,.508,.06,m,cote=-1); tirer3d.appui_poitrine(m,1.010,h=.15); tube_([(0,-.17,1.0),(0,-.32,.98),(0,-.40,.80),(0,-.42,.06)],.060,.075,m,n=70); tube_([(0,-.94,.10),(0,-.42,.10),(0,.10,.10)],.062,.090,m,n=5); chassis(m,(-.42,.16),w=.34,axe=False)
        M.rond("axe_b",(-.255,-.330,.765),(.255,-.330,.765),.014,ch,n=24); M.tube("patte",(0,-.40,.765),(0,-.325,.765),.045,.05,no); [boudin((g*.045,-.330,.765),(g*.255,-.330,.765),.058,m) for g in (1,-1)]
        M.tube("tete",(-.330,-.795,.980),(.330,-.795,.980),.085,.100,no,biseau=.012); [tube_([(g*.215,-.95,.98),(g*.215,-.79,.98)],.05,.07,m,n=3) for g in (1,-1)]
        for g,L,l in s.leviers():
            u=s.ax(g)*g; p=s.pv(g); M.tole("joue",[p+u*.045+V((0,a,b)) for a,b in ((-.075,-.045),(.035,-.045),(.035,.045),(-.075,.045))],.012,no); M.tole("joue",[p-u*.045+V((0,a,b)) for a,b in ((-.075,-.045),(.035,-.045),(.035,.045),(-.075,.045))],.012,no); M.rond("axe",p-u*.058,p+u*.058,.024,ch,n=36); M.rond("moyeu",-u*.036,u*.036,.044,no,L,n=44)
            f=lambda x,y,z: l(x,y+.07,z-.07); M.balaye("bras",[f(.235,-.79,1.06),f(.262,-.765,1.26),f(.285,-.690,1.46),f(.292,-.605,1.585),f(.290,-.560,1.635)],.046,.046,no,L,n=90,ns=28); M.rond("bout",f(.290,-.562,1.633),f(.290,-.549,1.648),.0255,ca,L,n=36); M.balaye("poignee",[f(.289,-.590,1.600),f(.262,-.562,1.602),f(.235,-.548,1.602),f(.19,-.545,1.600),f(.105,-.545,1.600)],.0360,.0360,ca,L,n=60,ns=24); M.rond("embout",f(.107,-.545,1.600),f(.090,-.545,1.600),.0205,ch,L,n=32)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.assis_dos(q,H=(0,.108,.600),incl=(7,4),av=(14,-24),ha=(26,-8),cou=(-10,-2),pied=(.19,-.33),genou=(.20,-1,.4)); return s.mains_(d,q,(.62,m(-.2,.45),m(-.75,-.95)))
