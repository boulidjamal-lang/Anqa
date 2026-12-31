"""Machines à pile des salles (d'après les photos Matrix G3), et les exercices qui vont dessus."""
from exos3d import *
def tourpile(x,y,lacet=0.,h=1.52,**k):
    """la colonne de poids, tournée : son côté ouvert regarde vers +y local"""
    avant=set(bpy.data.objects); lev=S.colonne(0.,h=h,**k); e=vide("colonne",loc=(x,y,0),lacet=lacet)
    for o in set(bpy.data.objects)-avant-{e}:
        if o.parent is None: o.parent=e
    return lev
def plan(P,u,n,pts):
    """contour (x, hauteur le long de u) -> points 3D dans le plan du coussin"""
    return [V(P)+X*a+V(u)*b for a,b in pts]
def dossier(P,incl,tete=True,m=None):
    """dossier galbé : P = bas du dossier, sur sa face avant ; incl = inclinaison vers l'arrière (rad)"""
    m=m or mm(); u=V((0,math.sin(incl),math.cos(incl))); n=V((0,-math.cos(incl),math.sin(incl))); c=V(P)-n*.031
    D_=[(.092,0),(.108,.035),(.146,.125),(.153,.205),(.140,.290),(.121,.360),(.116,.470),(.112,.545)]; g=[(p.x,p.y) for p in M.spl([(a,b,0) for a,b in D_],30)]; M.tole("dossier",plan(c,u,n,g+[(-a,b) for a,b in reversed(g)]),.062,m["cu"],biseau=.017); M.tole("tole_dos",plan(c-n*.034,u,n,[(.085,.03),(.085,.52),(-.085,.52),(-.085,.03)]),.008,m["no"])
    if tete: g=[(.112,.572),(.116,.66)]+[(math.cos(a)*.116,.735+math.sin(a)*.105) for a in [math.pi*k/16 for k in range(9)]]; M.tole("appui_tete",plan(c,u,n,g+[(-a,b) for a,b in reversed(g[:-1])]),.062,m["cu"],biseau=.017); M.tole("tole_tete",plan(c-n*.034,u,n,[(.07,.59),(.07,.78),(-.07,.78),(-.07,.59)]),.008,m["no"])
    return u,n
def siege(y,h,y_sol,m,l=.335,L=.40,cote=1):
    """assise galbée, tige graduée, collier et manette orange, pied incliné"""
    S.coussin("assise",(0,y,h-.030),l,L,.060,Matrix.Rotation(D(-3),3,"X"),m["cu"],rayon=.085,taille=.84); M.tole("sous_assise",[(-.10,y-.13,h-.066),(.10,y-.13,h-.066),(.10,y+.14,h-.062),(-.10,y+.14,h-.062)],.010,m["no"])
    a=V((0,y+.01,h-.065)); b=V((0,y_sol,0)); u=(b-a).normalized(); M.rond("tige_siege",a,a+u*.11,.021,m["ch"],n=28); M.rond("collier",a+u*.075,a+u*.115,.047,m["no"],n=40,biseau=.006); M.rond("pied_siege",a+u*.10,b-u*.02,.038,m["no"],n=40); M.rond("bouchon",b-u*.045,b,.045,m["ca"],n=40,biseau=.006)
    p=a+u*.135; M.rond("axe_manette",p,p+V((cote*.062,-.012,0)),.022,m["no"],n=28); M.rond("manette",p+V((cote*.055,-.010,0)),p+V((cote*.135,-.030,.008)),.0135,m["ja"],n=24,biseau=.005)
def bati(P,l,h,m,**k): return M.balaye("bati",P,l,h,m["no"],r=min(l,h)*.32,n=60,ns=28,**k)
def pied_rond(x,y,m): M.rond("bouchon",(x,y,0),(x,y,.035),.046,m["ca"],n=40,biseau=.006)
class Assis(Exo):
    def assis(s,H,incl,dos=(0,0,0,0,0),cou=0.,tete=0.,pied=(.19,-.46),ouvre=9.,genou=(.20,-1,.45)):
        r=s.r; r.neuf(); r.tronc(H,D(incl),dos=[D(a) for a in dos],cou=D(cou),tete=D(tete)); d={"G":{},"N":{}}
        for c,g in (("L",1),("R",-1)): d["g"+c]=r.jambe(c,(g*pied[0],pied[1],.076),Matrix.Rotation(D(g*ouvre),3,"Z"),(g*genou[0],genou[1],genou[2]))
        return d
    def main(s,d,c,G,axe,vers,pole,r,fixe=False):
        v=V(vers) if vers is not None else (V(G)-s.r.porte("upperarm01."+c).translation)
        for k in range(1 if fixe else 4): E,W,e=s.r.bras(c,G,axe,v,pole,r=r); v=(W-E).normalized()
        d["b"+c]=(E,W,e); d["G"][c]=V(G); return E,W
@exo("presse-pecs","e10")
class PressePecs(Assis):
    """presse assise à grand arceau suspendu : les poignées avancent en montant un peu"""
    fort=("pectoral",); aide=("deltoide_avant","triceps"); vue=(36,9,5.,(0,0,.9),80); taille=(900,900); PV=V((0,.02,1.86)); T=(math.asin(.155/.905),math.asin(.528/.905)); GL=V((.352,-.010,-.905))
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; s.lev=tourpile(-.80,.16,-math.pi/2); dossier((0,.105,.505),D(11),m=m); siege(-.045,.470,-.10,m)
        bati([(0,.235,.02),(0,.300,.45),(0,.405,1.00),(0,.430,1.45),(0,.300,1.74),(0,.075,1.86)],.066,.080,m,haut=(1,0,0)); pied_rond(0,.233,m); bati([(.400,.52,.02),(.400,.53,.62),(.385,.53,1.08),(.300,.46,1.46),(.170,.26,1.76),(.095,.075,1.86)],.062,.074,m,haut=(1,0,0)); pied_rond(.400,.52,m)
        bati([(-.76,.36,.275),(-.42,.37,.275),(0,.285,.275),(.20,.40,.275),(.395,.52,.275)],.050,.088,m); bati([(-.76,.38,.82),(-.40,.44,.82),(0,.46,.82),(.395,.53,.82)],.050,.088,m)
        p=s.PV; M.rond("arbre",p-X*.225,p+X*.225,.047,no,n=48,biseau=.006); [M.boulon("vis_arbre",p+X*k*.225,(k,0,0),.012,ch) for k in (-1,1)]
        M.tourne("came",(-.46,.33,.47),(-.43,.33,.47),[(0,.112),(.004,.122),(.026,.122),(.030,.112)],no,n=64); M.rond("arbre_came",(-.43,.33,.47),(-.03,.33,.47),.020,no,n=28); M.tube("courroie",(-.445,.225,.50),(-.72,.17,1.36),.024,.004,m["sa"],biseau=0)
        L=s.L=vide("arceau",loc=p); P=[(k*.432,0,-.955) for k in (1,)]+[(.432,0,-.70),(.405,0,-.45),(.315,0,-.235),(.165,0,-.115),(0,0,-.082),(-.165,0,-.115),(-.315,0,-.235),(-.405,0,-.45),(-.432,0,-.70),(-.432,0,-.955)]; M.balaye("arceau",P,.050,.050,no,L,haut=(0,1,0),n=130,ns=28,bouts=None); M.tube("bielle",(0,0,-.095),(0,0,0),.095,.062,no,L,biseau=.012); [M.rond("bague",(k*.075,0,0),(k*.130,0,0),.054,no,L,n=48) for k in (-1,1)]
        for k in (-1,1):
            M.rond("embout",(k*.432,0,-.958),(k*.432,0,-.950),.026,ca,L,n=32); M.rond("collet",(k*.424,-.002,-.905),(k*.404,-.004,-.905),.0205,ch,L,n=32); M.balaye("poignee",[(k*.404,-.004,-.905),(k*.355,-.010,-.905),(k*.305,-.017,-.907),(k*.272,-.024,-.925),(k*.262,-.030,-.965),(k*.260,-.036,-1.060)],.0365,.0365,ca,L,n=60,ns=24); M.rond("embout2",(k*.260,-.0355,-1.052),(k*.260,-.037,-1.074),.0205,ch,L,n=32)
    def angle(s,q): return -(s.T[0]+(s.T[1]-s.T[0])*q)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.assis((0,.0,.562),-11,dos=(-1,-1,-1,0,1),cou=5,tete=4); s.epaules(m(-22,4),m(-5,-5)); R=Matrix.Rotation(s.angle(q),3,"X")
        for c,g in (("L",1),("R",-1)): G=s.PV+R@V((g*s.GL.x,s.GL.y,s.GL.z)); s.main(d,c,G,R@V((g,g*.0-.02,0)),None,(g*m(.85,.8),m(.45,.3),m(-.50,-.55)),.0185)
        return d
    def place(s,d,q): s.L.rotation_euler=(s.angle(q),0,0); S.monte(s.lev,.30*q)
@exo("presse-triceps","sw-presse-a-triceps-a-la-machine")
class PresseTriceps(Assis):
    """presse à triceps assise : deux leviers qui pivotent derrière le dossier, on pousse vers le bas"""
    fort=("triceps",); aide=("pectoral_bas","deltoide_avant"); vue=(116,11,5.,(0,.1,.8),80); taille=(900,900); PV=V((0,.660,.545)); LG=.690; XP=.345; T=(D(17),D(-13))
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; s.lev=tourpile(-.86,.12,-math.pi/2); dossier((0,.105,.505),D(5),m=m); siege(-.045,.470,-.09,m)
        bati([(0,.235,.02),(0,.235,.50),(0,.225,1.00),(0,.215,1.30)],.066,.080,m,haut=(1,0,0)); pied_rond(0,.235,m); bati([(0,.215,1.27),(.10,.42,1.12),(.19,.62,.88),(.200,.690,.60),(.200,.690,.02)],.062,.074,m,haut=(1,0,0)); pied_rond(.200,.690,m)
        bati([(-.82,.30,.275),(-.42,.34,.275),(0,.235,.275),(.10,.45,.275),(.200,.690,.275)],.050,.088,m); bati([(-.82,.32,.80),(-.45,.42,.80),(0,.40,.80),(.17,.62,.80)],.050,.080,m)
        L=s.L=vide("leviers",loc=s.PV); M.rond("arbre",(-s.XP-.02,0,0),(s.XP+.02,0,0),.026,no,L,n=36); M.rond("palier",s.PV-X*.085,s.PV+X*.085,.042,no,n=40); M.tube("support",s.PV+V((0,0,0)),(.03,.690,.545),.10,.07,no) if 0 else None; bati([(0,.660,.545),(.10,.680,.545),(.200,.690,.545)],.060,.070,m)
        M.rond("contrepoids",(-.13,.175,-.01),(.13,.175,-.01),.058,m["fo"],L,n=48,biseau=.008); M.tube("bras_cp",(0,0,0),(0,.16,-.01),.05,.045,no,L)
        for k in (-1,1):
            x=k*s.XP; M.balaye("levier",[(x,.05,-.030),(x,-.12,-.030),(x,-.215,-.026),(x,-.262,.0),(x,-.300,.0),(x,-.46,.0)],.048,.050,no,L,haut=(1,0,0),n=70,ns=26); M.rond("tube_p",(x,-.44,0),(x,-.80,0),.0150,ch,L,n=28); M.poignee("prise",(x,-.56,0),(x,-.805,0),.0180,ca,L,20); M.tourne("boule",(x,-.800,0),(x,-.835,0),[(0,.0215),(.008,.0245),(.022,.0230),(.035,.010)],ca,L,36); M.rond("collet",(x,-.45,0),(x,-.475,0),.0265,no,L,n=32)
    def angle(s,q): return -(s.T[0]+(s.T[1]-s.T[0])*q)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.assis((0,.0,.562),-4,dos=(-1,-1,0,m(1,0),m(2,1)),cou=4,tete=2); s.epaules(m(-16,-2),m(10,-8)); R=Matrix.Rotation(s.angle(q),3,"X")
        for c,g in (("L",1),("R",-1)): G=s.PV+R@V((g*s.XP,-s.LG,0)); s.main(d,c,G,R@Y,(g*m(.30,.42),m(-.35,-.05),-.90),(g*m(.55,.45),1.,m(.35,.10)),.0190,fixe=True)
        return d
    def place(s,d,q): s.L.rotation_euler=(s.angle(q),0,0); S.monte(s.lev,.26*q)
@exo("curl-pupitre","e417")
class CurlPupitre(Assis):
    """curl au pupitre : l'axe du levier passe par les coudes, posés sur le coussin"""
    fort=("biceps","brachial"); aide=("long_sup","flechisseurs"); vue=(-56,10,5.,(0,-.5,.8),80); taille=(960,900); EP=V((0,-.420,.886)); UA=65; F=(79,181)
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; s.lev=tourpile(0,-1.22,math.pi); siege(.0,.470,.03,m,cote=-1); u=dire(s.UA); n=X.cross(u)*-1; n=n if n.z>0 else -n; E=s.EP; p=lambda a,b:E+u*a-n*(.050+b)
        # pupitre : profil en crosse balayé sur toute la largeur
        prof=[p(.155,0),p(.165,.020),p(.160,.055),p(-.055,.060),p(-.075,.075),p(-.080,.150),p(-.095,.165),p(-.125,.160),p(-.140,.135),p(-.142,.040),p(-.128,.010),p(-.105,0)]; M.tole("pupitre",M.coins(prof,.022,6),.560,m["cu"],biseau=.016); M.tole("tole_pup",[p(.13,.065)+X*a for a in (-.17,.17)]+[p(-.05,.065)+X*a for a in (.17,-.17)],.010,no)
        bati([(0,-.420,.02),(0,-.425,.45),(0,-.415,.76)],.062,.078,m,haut=(1,0,0)); pied_rond(0,-.42,m)
        for k in (-1,1): bati([(k*.21,-1.20,.235),(k*.30,-1.02,.235),(k*.315,-.72,.235),(k*.20,-.42,.235),(k*.05,-.05,.235),(0,.02,.235)],.048,.080,m)
        M.tube("travers",(-.19,-.42,.235),(.19,-.42,.235),.05,.07,no); x=.385
        # boîtier de la came, du côté gauche, relié à la colonne
        M.tole("boitier",M.coins([(x+.052,-.30,1.055),(x+.052,-1.02,1.055),(x+.052,-1.02,.755),(x+.052,-.33,.755)],.09,8),.070,no,biseau=.010); M.tourne("came",(x+.010,E.y,E.z),(x+.018,E.y,E.z),[(0,.150),(.008,.150)],m["cap"],n=72); M.rond("axe",(x-.030,E.y,E.z),(x+.085,E.y,E.z),.026,no,n=36); M.tourne("cache",(x-.034,E.y,E.z),(x-.028,E.y,E.z),[(0,.018),(.006,.020)],m["ja"],n=32); bati([(x+.05,-.95,.90),(x+.02,-1.12,.90),(.250,-1.22,.90)],.055,.070,m)
        L=s.L=vide("levier",loc=E); r1,h1=.350,.0335; M.balaye("levier",[(x-.005,0,0),(x-.005,-.10,-.004),(x-.004,-.22,.006),(x-.012,-.315,.026),(x-.050,-r1,h1),(x-.095,-r1,h1)],.036,.036,no,L,n=70,ns=24); M.rond("barre",(-.275,-r1,h1),(x-.080,-r1,h1),.0130,ch,L,n=28)
        for k in (-1,1): M.poignee("prise",(k*.105,-r1,h1),(k*.250,-r1,h1),.0165,ca,L,12); M.rond("bague",(k*.088,-r1,h1),(k*.104,-r1,h1),.0185,no,L,n=28)
        M.rond("embout",(-.292,-r1,h1),(-.272,-r1,h1),.0175,ch,L,n=28)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.assis((0,.0,.562),9,dos=(1,1,2,3,3),cou=m(4,8),tete=m(4,8),pied=(.25,-.36),ouvre=14,genou=(.45,-1,.3)); s.epaules(14,2); r=s.r; f=dire(m(*s.F)); n=X.cross(f)*-1
        for c,g in (("L",1),("R",-1)):
            G=s.EP+f*.350+n*.0335+X*g*.178; A=r.porte("upperarm01."+c).translation; E=V((g*.215,s.EP.y,s.EP.z)); s.main(d,c,G,(-g,0,0),None,E-(A+G)/2+V((0,-.02,-.05)),.0178)
        return d
    def place(s,d,q): a=mel(*s.F,q); s.L.rotation_euler=(D(90-a),0,0); S.monte(s.lev,.27*q)
@exo("tirage-vertical","sw-tirage-vertical-a-la-poulie")
class TirageVertical(Assis):
    """tirage vertical : potence, longue barre coudée, boudins sur les cuisses"""
    fort=("dorsal","grand_rond"); aide=("trapeze_moyen","trapeze_bas","infra","deltoide_arriere","biceps","brachial"); vue=(150,8,5.,(0,-.3,1.),80); taille=(820,900); PO=V((0,-.252,2.105)); XM=.430
    def barre(s,x): a=abs(x); return V((x,0,0 if a<.29 else -(a-.29)*.27))
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; s.lev=tourpile(0,-.88,0,h=1.88,plaques=20,choisies=10); S.coussin("assise",(0,.055,.470),.300,.400,.060,Matrix.Identity(3),m["cu"],rayon=.05,taille=.86); M.tole("sous",[(-.10,-.10,.434),(.10,-.10,.434),(.10,.20,.434),(-.10,.20,.434)],.010,no)
        M.tube("pied",(0,.095,.02),(0,.095,.43),.062,.078,no,haut=(0,1,0),biseau=.012); M.tole("semelle",M.coins([(a*.12,.095+b*.075,.009) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))],.015),.018,no); bati([(0,.09,.175),(0,-.45,.175),(0,-.86,.175)],.052,.085,m)
        for k in (-1,1): bati([(k*.235,-.86,1.18),(k*.205,-.74,1.42),(k*.110,-.44,1.82),(k*.045,-.285,2.045),(k*.030,-.235,2.125)],.046,.066,m)
        M.tube("entretoise",(-.17,-.655,1.545),(.17,-.655,1.545),.045,.055,no); P=s.PO
        for k in (-1,1): M.tourne("flasque",(k*.018,P.y,P.z),(k*.024,P.y,P.z),[(0,.078),(.006,.078)],no,n=56); M.boulon("vis",(k*.024,P.y,P.z),(k,0,0),.010,ch)
        M.tourne("poulie",(-.014,P.y,P.z),(.014,P.y,P.z),[(0,.062),(.005,.064),(.014,.052),(.023,.064),(.028,.062)],ca,n=56); M.tube("renvoi",(0,P.y-.02,P.z+.048),(0,-.86,1.88),.006,.006,ca,biseau=0)
        # boudins de cuisses, sur leur bras réglable
        bati([(0,-.80,.52),(0,-.60,.60),(0,-.40,.735),(0,-.265,.742)],.045,.055,m,haut=(1,0,0)); M.tourne("secteur",(.030,-.52,.70),(.038,-.52,.70),[(0,.085),(.008,.085)],no,n=48); S.molette((.038,-.545,.735),(1,0,0),m); M.rond("axe_b",(-.255,-.265,.742),(.255,-.265,.742),.014,ch,n=24)
        for k in (-1,1): M.tourne("boudin",(k*.042,-.265,.742),(k*.262,-.265,.742),[(0,.058),(.006,.066),(.016,.070),(.204,.070),(.214,.066),(.220,.058)],m["cu"],n=56); M.rond("bout",(k*.262,-.265,.742),(k*.266,-.265,.742),.034,no,n=32)
        s.b=vide("barre"); xs=[.60*(-1+2*i/60) for i in range(61)]; M.balaye("barre",[s.barre(x) for x in xs],.0260,.0260,ch,s.b,haut=(0,1,0),n=140,ns=24)
        for k in (-1,1): M.balaye("manchon",[s.barre(k*x) for x in [.165+.42*i/24 for i in range(25)]],.0350,.0350,ca,s.b,haut=(0,1,0),n=60,ns=24); a,b=s.barre(k*.585),s.barre(k*.612); M.rond("embout",a,b,.0195,ch,s.b,n=32)
        M.tourne("moyeu",(-.030,0,0),(.030,0,0),[(0,.017),(.006,.020),(.054,.020),(.060,.017)],ch,s.b,32); M.tole("oreille",M.coins([(0,-.018,.0),(0,.018,.0),(0,.012,.045),(0,-.012,.045)],.008),.010,ch,s.b,.002); s.att=Attache(); s.fil=Cable()
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.assis((0,.055,.585),m(3,-15),dos=(m(0,-1),m(0,-2),m(0,-2),m(0,-2),m(0,-1)),cou=m(-10,8),tete=m(-8,4),pied=(.20,-.40),ouvre=10,genou=(.18,-1,.4)); s.epaules(m(8,-22),m(30,-9)); r=s.r
        if not hasattr(s,"C0"):
            A=r.porte("upperarm01.L").translation; La,Lf=r.longs("L"); y0=-.150; W0=V((s.XM,y0,0))+V((0,0,s.barre(s.XM).z))-r.prise("L",(1,0,-.27),(0,0,1),.0182); w=math.hypot(W0.x-A.x,W0.y-A.y); s.C0=V((0,y0,A.z+math.sqrt(((La+Lf)*.975)**2-w*w)-W0.z))
        if q>=0 and not hasattr(s,"C1"): s.C1=V((0,-.050,1.125))
        C=s.C0.lerp(s.C1,q)+V((0,-.035*math.sin(math.pi*q),0)); d["C"]=C
        for c,g in (("L",1),("R",-1)): s.main(d,c,C+s.barre(g*s.XM),V((g,0,-.27)),None,(g*m(.75,.62),m(-.45,.20),m(-.45,-.95)),.0182)
        return d
    def place(s,d,q):
        C=d["C"]; s.b.location=C; P=s.PO+V((0,.054,0)); a=C+V((0,0,.040)); u=(P-a).normalized(); b=s.att.pose(a,u); s.fil.tend(b,P); L=(P-b).length; s.L00=getattr(s,"L00",None) or (s.PO+V((0,.054,0))-(s.C0+V((0,0,.04)))).length-Attache.LG; S.monte(s.lev,max(0,L-s.L00)*.92)
@exo("rowing-genou-banc","")
class RowingGenouBanc(EcartePoulie):
    """comme SmartWorkout : un genou sur le banc incliné, la main libre en haut du dossier, la poulie basse devant"""
    fort=("dorsal","trapeze_moyen","trapeze_bas"); aide=("infra","grand_rond","deltoide_arriere","biceps","brachial"); cote="R"; vue=(-112,9,6.,(0,-.5,.8),80); taille=(1040,900); XB=.115; A=D(56)
    def mat(s):
        s.to={"R":Tour(-.235,-1.62,0,.24,cote=-1)}; s.ac={"R":Etrier()}; avant=set(bpy.data.objects); banc_incline(s.A,ys=0.,h=.445); e=vide("banc",loc=(s.XB,-.03,0),lacet=math.pi)
        for o in set(bpy.data.objects)-avant-{e}:
            if o.parent is None: o.parent=e
    def corps(s,q):
        r=s.r; m=lambda a,b:mel(a,b,q); r.neuf(); r.tronc((0,.285,.862),D(m(47,43)),dos=[D(x) for x in (m(0,-1),m(0,-1),0,m(1,-1),m(1,-1))],cou=D(-16),tete=D(-16),lacet=D(m(5,-5))); d={"G":{},"N":{}}
        d["gR"]=r.jambe("R",(-.255,.035,.076),Matrix.Rotation(D(-12),3,"Z"),(-.22,-1,.1)); H=r.mil; hl=r.M["root"]@r.rest["root"].inverted()@r.t["upperleg01.L"]; kz=.505; dz=hl.z-kz; ky=hl.y-math.sqrt(max(.455**2-dz*dz-.01**2,.01)); K=V((hl.x+.01,ky,kz)); an=K+V((.0,.452,.045)); d["gL"]=r.jambe("L",an,Matrix.Rotation(D(76),3,"X"),(0,-1,-1.2))
        r.epaule("L",avant=D(8),haut=D(4)); u=V((0,-math.cos(s.A),math.sin(s.A))); T=V((s.XB,-.03,.445))+u*.892; Gh=T+V((.03,.012,.020)); d["bL"]=r.bras("L",Gh,(.95,-.15,-.05),(-.1,-.93,-.25),(.55,.35,-.6),r=.004,paume=.012,libre=True)
        r.epaule("R",avant=D(m(26,-22)),haut=D(m(2,-4))); w=slerp((.0,-.66,-.75),(-.15,.60,-.79),q); P=V((-.235,-1.46,.24)); A=r.porte("upperarm01.R").translation; f0=slerp((.0,-.74,-.67),(.02,-.92,-.39),q); cab=(P-(A+w*.267+f0*.3)).normalized(); ax=perp((0,.12,-1),cab); E,W,e,G=r.bras_dir("R",w,f0,ax,r=.0172); ax=perp((0,.12,-1),(s.to["R"].geo(G)[1]-G)); E,W,e,G=r.bras_dir("R",w,f0,ax,r=.0172); d["bR"]=(E,W,e); d["G"]["R"]=G; d["N"]["R"]=ax; return d

@exo("tirage-une-main","sw-rowing-assis-a-un-bras-avec-poulie-basse")
class TirageUneMain(EcartePoulie):
    """tirage horizontal à une main, assis au banc, les pieds sur la plaque inclinée"""
    fort=("dorsal","trapeze_moyen","trapeze_bas","grand_rond"); aide=("infra","deltoide_arriere","biceps","brachial"); cote="R"; vue=(-122,11,6.,(0,-.5,.8),80); taille=(960,900); PB=V((0,-.765,.095)); PH=V((0,-.985,.615))
    def mat(s):
        m=mm(); no=m["no"]; s.to={"R":Tour(0,-1.30,0,.725,cote=-1)}; s.ac={"R":Etrier()}; S.coussin("assise",(0,.075,.430),.320,.430,.060,Matrix.Identity(3),m["cu"],rayon=.075,taille=1.); M.tole("sous",[(-.10,-.08,.394),(.10,-.08,.394),(.10,.23,.394),(-.10,.23,.394)],.010,no)
        M.tube("pied",(0,.105,.02),(0,.105,.39),.062,.080,no,haut=(0,1,0),biseau=.012); M.tube("traverse",(-.215,.150,.055),(.215,.150,.055),.066,.066,no,biseau=.014,bouts=m["ca"]); [M.rond("patin",(k*.17,.150,0),(k*.17,.150,.020),.042,m["ca"],n=36) for k in (-1,1)]
        M.tube("poutre",(0,.10,.150),(0,-1.26,.150),.062,.100,no,biseau=.012); u=(s.PH-s.PB).normalized(); n=V((0,u.z,-u.y)); L=(s.PH-s.PB).length; c=(s.PB+s.PH)/2-n*.016; M.tole("plaque",M.coins([c+X*a*.262+u*b*L/2 for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))],.045,8),.030,m["an"],biseau=.006)
        for k in range(26): q=s.PB+u*(.035+(L-.07)*k/25)-n*.0005; [M.tube("strie",q+X*g*.045,q+X*g*.235,.0045,.004,m["ca"],biseau=0) for g in (-1,1)]
        for k in (-1,1): M.balaye("bras_plaque",[c+X*k*.13-n*.02+u*.12,c+X*k*.10-n*.13-u*.02,V((k*.05,-1.06,.17))],.040,.050,no,haut=(1,0,0),n=20); M.boulon("vis",s.PB+u*(L*.62)+X*k*.10,n,.007,m["ch"]); M.boulon("vis",s.PB+u*(L*.30)+X*k*.10,n,.007,m["ch"])
        s.n,s.u=n,u
    def corps(s,q):
        r=s.r; m=lambda a,b:mel(a,b,q); r.neuf(); r.tronc((0,.085,.550),D(m(10,-5)),dos=[D(x) for x in (m(1,-1),m(1,-1),m(2,-1),m(2,-2),m(2,-2))],cou=D(m(-8,2)),tete=D(m(-8,-1)),lacet=D(m(6,-5))); d={"G":{},"N":{}}
        for c,g in (("L",1),("R",-1)): P=s.PB+s.u*.145+X*g*.130; d["g"+c]=r.jambe(c,P+s.n*.077,Matrix.Rotation(D(g*7),3,s.n)@Matrix.Rotation(math.atan2(-s.u.z,-s.u.y*1.),3,"X"),(g*.22,-.35,1))
        r.epaule("L",avant=D(6),haut=D(-3)); d["bL"]=r.bras("L",(.195,-.225,.640),(.97,.22,0),(-.12,-.98,-.10),(.75,.55,-.2),r=.0,paume=.016,libre=True)
        r.epaule("R",avant=D(m(24,-24)),haut=D(m(1,-5))); w=slerp((.13,-.93,-.34),(-.17,.60,-.78),q); f=slerp((.12,-.95,-.29),(.20,-.945,-.26),q); ax=V((0,.1,-1)); G=None
        for k in range(3): E,W,e,G=r.bras_dir("R",w,f,ax,r=.0172); ax=perp((0,.12,-1),s.to["R"].geo(G)[1]-G)
        d["bR"]=(E,W,e); d["G"]["R"]=G; d["N"]["R"]=ax; return d

import barre_t, rowing_div
class DejaFait(Exo):
    mod=None
    def mat(s): s.m=s.mod.machine()
    def corps(s,q): return s.mod.corps(s.r,q)
    def place(s,d,q): s.mod.place(s.m,q)
@exo("rowing-t","sw-rameur-a-la-barre-en-t-penche")
class RowingT(DejaFait): mod=barre_t; fort=("dorsal","grand_rond","trapeze_moyen","trapeze_bas"); aide=("infra","deltoide_arriere","biceps","brachial","long_sup","lombaires"); vue=(-114,9,5.,(0,0,.9),80); taille=(1040,900)
@exo("rowing-divergent","m-rowing-divergent")
class RowingDivergent(DejaFait): mod=rowing_div; fort=("dorsal","grand_rond","trapeze_moyen","trapeze_bas"); aide=("infra","deltoide_arriere","biceps","brachial","long_sup"); vue=(152,30,5.,(0,-.42,.78),80); taille=(820,900)
