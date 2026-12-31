"""Rowing barre en T sur la machine à disques des salles (d'après la photo) : rails ovales cintrés, axe arrière, bras rond, plateformes, poignées en T."""
import math, bpy
from mathutils import Vector as V, Matrix
import mat3d as M
PIV=V((0,1.45,.285)); LG=1.62; POT=.300; T0,T1=math.radians(6.8),math.radians(24.4); ZP=.262; YA=.205; XP=.225; XM=.292
def angle(q): return T0+(T1-T0)*q
def monde(q,p):
    a=angle(q); x,l,h=p; return PIV+V((x,-math.cos(a)*l+math.sin(a)*h,math.sin(a)*l+math.cos(a)*h))
def poignee(q): return monde(q,(0,LG,POT))
def machine():
    no=M.mat("noir",(.030,.031,.034),.36); ca=M.mat("caoutchouc",(.014,.014,.016),.72); ch=M.mat("chrome",(.70,.71,.73),.16,1.); fo=M.mat("fonte",(.032,.033,.037),.46); an=M.mat("plateforme",(.040,.041,.045),.50)
    # rails latéraux cintrés, pieds en caoutchouc
    for s in (-1,1):
        P=[(s*.215,1.60,.062),(s*.245,1.10,.078),(s*.330,.55,.098),(s*.455,-.02,.100),(s*.500,-.30,.092)]; M.balaye("rail",P,.058,.098,no,bouts=ca)
        for p in (P[0],P[-1]): M.tole("semelle",M.coins([(p[0]+a*.062,p[1]+b*.050,.008) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))],.012),.012,ca)
        # boîtier de l'axe arrière
        x=s*.172; M.tole("flasque",M.coins([(x,1.58,.105),(x,1.31,.105),(x,1.395,.315),(x,1.505,.315)],.022),.014,no); M.boulon("vis_axe",(x+s*.006,1.45,.285),(s,0,0),.017,ch)
        for y in (1.545,1.345): M.boulon("vis",(s*.215,y,.112),(0,0,1),.010,ch)
    M.tube("caisson",(-.166,1.445,.150),(.166,1.445,.150),.110,.170,no,biseau=.008); M.tourne("butee",(0,1.375,.205),(0,1.375,.265),[(0,.012),(.018,.020),(.048,.020),(.060,.010)],ca,n=24)
    # traverse avant et son montant : le bras s'y repose
    M.balaye("traverse",[(-.440,.02,.098),(-.20,.03,.108),(.20,.03,.108),(.440,.02,.098)],.058,.092,no,haut=(0,0,1))
    for s in (-1,1):
        for x in (.33,.40): M.boulon("vis",(s*x,-.006,.105),(0,-1,0),.010,ch)
        # plateforme inclinée, sur son gousset
        X0,X1,X2=s*.098,s*.330,s*.392; y0,y1=YA+.205,YA-.245; z=lambda y:ZP-.006+(YA-y)*.045
        M.tole("plateforme",M.coins([(X0,y0-.02,z(y0-.02)),(X1,y0,z(y0)),(X2,y1+.05,z(y1+.05)),(X0+s*.045,y1,z(y1))],.020),.009,an); M.tole("gousset",[(s*.222,YA+.10,ZP-.016),(s*.222,YA-.20,ZP-.004),(s*.222,-.01,.110),(s*.222,.06,.110)],.040,no)
        M.tole("aile",[(s*.13,.03,.120),(s*.31,.03,.120),(s*.31,YA-.06,ZP-.014),(s*.13,YA-.06,ZP-.014)],.010,no)
        for y in (YA+.13,YA-.17):
            for x in (.150,.300): M.boulon("rivet",(s*x,y,z(y)+.004),(0,0,1),.006,ch)
    ym=PIV.y-math.cos(T0)*(LG-.10); zm=PIV.z+math.sin(T0)*(LG-.10); M.tube("montant",(0,.03,.125),(0,.03,zm-.075),.060,.050,no); M.tole("berceau",M.coins([(0,ym+.075,zm-.045),(0,ym-.055,zm-.030),(0,ym-.055,zm-.115),(0,ym+.075,zm-.115)],.015),.050,ca)
    # bras de levier : pivot à l'origine, bras vers -y
    lev=bpy.data.objects.new("levier",None); bpy.context.scene.collection.objects.link(lev); lev.location=PIV; p=lambda x,l,h:(x,-l,h)
    M.rond("axe",(-.160,0,0),(.160,0,0),.046,no,lev,biseau=.004,n=56); M.tole("palette",M.coins([p(-.075,-.065,.085),p(.075,-.065,.085),p(.075,.060,.048),p(-.075,.060,.048)],.010),.008,no,lev)
    M.rond("bras",p(0,.03,0),p(0,LG-.21,0),.0385,no,lev,n=56); M.rond("bague1",p(0,LG-.225,0),p(0,LG-.19,0),.043,no,lev,n=56); M.rond("broche",p(0,LG-.20,0),p(0,LG+.345,0),.0247,ch,lev,biseau=.004,n=48); M.rond("manchon",p(0,LG-.055,0),p(0,LG+.045,0),.046,no,lev,n=56)
    # mât, goussets, traverse et poignées
    M.tube("mat",p(0,LG,.030),p(0,LG,POT-.012),.072,.046,no,lev,haut=(0,1,0),biseau=.012)
    for s in (-1,1): M.tole("gousset_mat",[p(s*.030,LG,POT-.018),p(s*.120,LG,POT-.018),p(s*.030,LG,POT-.130)],.012,no,lev)
    M.balaye("tete",[p(-.158,LG,POT),p(.158,LG,POT)],.048,.034,no,lev,n=8)
    for s in (-1,1):
        a,b=p(s*.150,LG,POT),p(s*.440,LG-.012,POT-.012); u=(V(b)-V(a)).normalized(); M.rond("tige",a,b,.0140,ch,lev); M.poignee("grip",V(a)+u*.040,V(a)+u*.262,.0168,ca,lev,20); M.rond("embout",V(b)-u*.022,b,.0190,ch,lev)
        a,b=p(s*.060,LG-.010,POT),p(s*.068,LG-.175,POT-.006); u=(V(b)-V(a)).normalized(); M.rond("tige2",a,b,.0140,ch,lev); M.poignee("grip2",V(a)+u*.030,V(b)-u*.018,.0168,ca,lev,10); M.rond("embout2",V(b)-u*.018,b,.0190,ch,lev)
    for i in range(2): M.disque(f"disque{i}",p(0,LG+.050+i*.046,0),(0,-1,0),.225,.044,fo,ch,lev)
    M.tourne("pince",p(0,LG+.146,0),p(0,LG+.172,0),[(0,.0255),(0,.043),(.026,.043),(.026,.0255)],no,lev,40,.003)
    return lev
def place(lev,q): lev.rotation_euler=(-angle(q),0,0)
def corps(r,q):
    """genoux nettement fléchis au départ, hanches en arrière, dos plat ; la poignée vient au ventre"""
    m=lambda a,b:a+(b-a)*q; D=math.radians; r.neuf()
    r.tronc((0,YA+m(.165,.110),m(1.062,1.165)),D(m(38,43)),dos=[D(x) for x in (m(0,-1),m(0,-1),m(1,-1),m(1,-2),m(1,-2))],cou=D(m(-15,-12)),tete=D(m(-14,-12)))
    for c in "LR": r.epaule(c,avant=D(m(24,-22)),haut=D(m(-2,-5)))
    dep={}
    for c,g in (("L",1),("R",-1)):
        dep["g"+c]=r.jambe(c,(g*XP,YA,ZP+.075),Matrix.Rotation(D(g*9),3,"Z")@Matrix.Rotation(D(-2.5),3,"X"),(g*.17,-1,.1))
        G=monde(q,(g*XM,LG-.006,POT-.006)); axe=(V((g*.440,.012,-.012))-V((g*.150,0,0))); a=angle(q); axe=V((axe.x,axe.y*math.cos(a)+axe.z*math.sin(a),axe.z*math.cos(a)-axe.y*math.sin(a)))
        A=r.porte("upperarm01."+c).translation; vers=G-A; pole=(g*m(.55,.62),m(1.,1),m(.10,.45))
        for k in range(4): E,W,e=r.bras(c,G,axe,vers,pole,r=.0182); vers=(W-E).normalized()
        dep["b"+c]=(E,W,e)
    return dep
