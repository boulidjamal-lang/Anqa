"""Matériel commun aux exercices : tour à poulie réglable, câbles tendus, corde, poignée étrier, haltères, bancs, barre de traction."""
import math, bpy, bmesh
from mathutils import Vector as V, Matrix
import mat3d as M, salle3d as S
X,Y,Z=V((1,0,0)),V((0,1,0)),V((0,0,1))
def vide(nom,parent=None,loc=(0,0,0),lacet=0.):
    e=bpy.data.objects.new(nom,None); bpy.context.scene.collection.objects.link(e); e.location=loc; e.rotation_euler=(0,0,lacet); e.parent=parent; return e
def repere(p,x,y):
    x=V(x).normalized(); y=V(y); y=(y-x*y.dot(x)).normalized(); z=x.cross(y); m=Matrix((x,y,z)).transposed().to_4x4(); m.translation=V(p); return m
def perp(a,b):
    """a rendu perpendiculaire à b"""
    a,b=V(a),V(b).normalized(); return (a-b*a.dot(b)).normalized()
def mm(): 
    m=S.mats(); m["ra"]=M.mat("rail",(.30,.31,.33),.34,.75); m["cap"]=M.mat("capot",(.105,.107,.114),.30,.35); m["et"]=M.mat("etiquette",(.62,.62,.60),.6); m["sa"]=M.mat("sangle",(.022,.022,.025),.82); m["to"]=M.mat("corde",(.020,.020,.022),.68); m["go"]=M.mat("gomme",(.012,.012,.013),.60); return m
class Cable:
    def __init__(s,r=.0030): s.o=M.rond("fil",(0,0,0),(0,0,1),r,mm()["ca"],n=12,biseau=0)
    def tend(s,a,b): a,b=V(a),V(b); d=b-a; s.o.matrix_world=Matrix.Translation(a)@d.to_track_quat("Z","Y").to_matrix().to_4x4()@Matrix.Diagonal((1,1,d.length,1))
class Tour:
    """tour à poulie réglable : +y local = vers la personne ; cote = côté ouvert, où l'on voit la pile monter"""
    RP=.046
    def __init__(s,x,y,vers,h,cote=1,haut=2.14,plaques=19,choisies=9,sens=None,rapport=.5):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; s.h=h; s.W=Matrix.Translation((x,y,0))@Matrix.Rotation(vers,4,"Z"); e=s.e=vide("tour",loc=(x,y,0),lacet=vers); c=cote; s.sens=sens if sens is not None else (1 if h>1.3 else -1); s.rapport=rapport
        # rail percé, montant arrière, tête
        M.tube("rail",(0,0,.06),(0,0,haut-.05),.056,.080,m["ra"],e,biseau=.008)
        for i in range(24):
            z=.20+i*.075; M.rond("trou",(c*.0275,0,z),(c*.0288,0,z),.0075,ca,e,biseau=0,n=14); M.rond("trou",(0,.0395,z),(0,.0408,z),.0075,ca,e,biseau=0,n=14)
        M.rond("montant",(0,-.405,.0),(0,-.405,haut),.038,no,e,n=36); M.tourne("chapeau",(0,-.405,haut),(0,-.405,haut+.012),[(0,.038),(.008,.034),(.012,.02)],no,e,36)
        M.tube("tete",(0,.050,haut-.055),(0,-.415,haut-.055),.125,.120,no,e,biseau=.014)
        for z in (.5,1.0,1.5): M.tube("entretoise",(0,-.03,z),(0,-.385,z),.028,.040,no,e) if 0 else None
        # capot arrondi côté fermé
        co=[(-c*.050,-.060),(-c*.128,-.078),(-c*.172,-.125),(-c*.186,-.205),(-c*.172,-.285),(-c*.128,-.335),(-c*.050,-.355)]; C=[(p.x,p.y) for p in M.spl([(a,b,0) for a,b in co],26)]; I=[(p.x,p.y) for p in M.spl([(a+c*.010*(1 if abs(a)>.06 else .2),b*(1-.02)-.004,0) for a,b in co],26)]
        zc=(.22+haut-.13)/2; M.tole("capot",[(a,b,zc) for a,b in C]+[(a,b,zc) for a,b in reversed(I)],haut-.13-.22,m["cap"],e,biseau=.002)
        for z in (.36,.95,1.55,1.92): M.rond("vis_capot",(-c*.168,-.128,z),(-c*.181,-.112,z),.010,ca,e,n=16)
        # guides, pile de poids
        for d in (-1,1): M.rond("guide",(0,-.205+d*.072,.10),(0,-.205+d*.072,haut-.10),.0085,ch,e,n=20)
        s.lev=vide("charge",e); ep=.0275; s.z0=.150
        for i in range(plaques):
            zz=s.z0+i*ep; p=s.lev if i>=plaques-choisies else e; M.tube("plaque",(0,-.205,zz+.0015),(0,-.205,zz+ep-.0015),.165,.225,m["fo"],p,biseau=.003); M.tube("num",(c*.0830,-.205-.050,zz+ep/2),(c*.0834,-.205-.050,zz+ep/2),.030,.011,m["et"],p,biseau=0,haut=(0,0,1))
        zs=s.z0+(plaques-choisies+.5)*ep; M.rond("goupille",(c*.080,-.205,zs),(c*.118,-.205,zs),.0125,m["ja"],s.lev,n=24); s.zh=s.z0+plaques*ep; M.tube("tete_pile",(0,-.205,s.zh),(0,-.205,s.zh+.030),.060,.090,no,s.lev); s.zt=haut-.115
        s.cp=M.rond("cable_pile",(0,0,0),(0,0,1),.0032,ca,e,n=10,biseau=0)
        for zz in (.115,): M.tube("butee",(0,-.09,zz),(0,-.32,zz),.13,.040,no,e)
        # socle : poutre et anneau
        M.tube("socle",(0,.095,.045),(0,-.47,.045),.090,.060,no,e,biseau=.012,bouts=None); A=[(math.sin(a)*.315,-.205+math.cos(a)*.330,.028) for a in [2*math.pi*k/40 for k in range(41)]]; M.balaye("anneau",A,.062,.044,no,e,n=120,ns=28,r=.016)
        for a in (.6,-.6,math.pi-.6,math.pi+.6): M.rond("patin",(math.sin(a)*.315,-.205+math.cos(a)*.330,0),(math.sin(a)*.315,-.205+math.cos(a)*.330,.012),.030,ca,e,n=28)
        # chariot, chape qui pivote, poulie
        M.tube("chariot",(0,0,h-.080),(0,0,h+.080),.098,.120,no,e,biseau=.012); S.molette((0,0,0),(1,0,0),m) if 0 else None
        p=V((c*.049,0,h)); M.rond("tigemol",p,p+V((c*.030,0,0)),.009,ch,e,n=16); M.tourne("molette",p+V((c*.026,0,0)),p+V((c*.056,0,0)),[(0,.015),(.006,.021),(.024,.021),(.030,.015)],m["ja"],e,28)
        s.piv=V((0,.078,h)); s.ch=vide("chape",e,s.piv); M.rond("axe_chape",(0,-.022,-.045),(0,-.022,.045),.016,ch,s.ch,n=24) if 0 else None; M.rond("pivot",(0,0,-.052),(0,0,.052),.0155,ch,s.ch,n=24)
        for d in (-1,1): M.tourne("flasque",(d*.017,.060,0),(d*.0215,.060,0),[(0,.064),(.0045,.064)],no,s.ch,48,.0015); M.tole("bras_chape",[(d*.0192,-.012,.040),(d*.0192,.062,.060),(d*.0192,.062,-.060),(d*.0192,-.012,-.040)],.0045,no,s.ch,.001); M.boulon("axe_p",(d*.0215,.060,0),(d,0,0),.008,ch,s.ch)
        M.tourne("poulie",(-.013,.060,0),(.013,.060,0),[(0,.054),(.004,.055),(.013,s.RP-.003),(.022,.055),(.026,.054)],ca,s.ch,56); s.cab=Cable(); s.L0=None
        M.tole("porte_acc",M.coins([(c*.030,.045,1.10),(c*.030,-.05,1.10),(c*.030,-.05,1.02),(c*.030,.045,1.02)],.02),.012,ca,e) if 0 else None
    def geo(s,b):
        """bout du câble b -> (lacet de la chape, départ sur la gorge, longueur)"""
        l=s.W.inverted()@V(b); d=l-s.piv; hx,hy=d.x,d.y; k=math.hypot(hx,hy); u=V((hx/k,hy/k,0)); C=s.piv+u*.060; w=l-C; h,z=w.dot(u),w.z; L=math.hypot(h,z); g=math.asin(min(1,s.RP/L)); th=math.atan2(z,h)-s.sens*g*-1 if 0 else math.atan2(z,h)
        # tangente à la gorge : perpendiculaire au câble, du côté extérieur
        a=math.atan2(z,h); t=a+s.sens*math.acos(min(1,s.RP/L)); n=u*math.cos(t)+Z*math.sin(t); P=C+n*s.RP; return math.atan2(-u.x,u.y),s.W@P,(l-P).length
    def tend(s,b,L0):
        la,P,L=s.geo(b); s.ch.rotation_euler=(0,0,la); s.cab.tend(P,b); s.monte(max(0.,(L-L0)*s.rapport)); return P
    def monte(s,h): s.lev.location=(0,0,h); b=s.zh+.03+h; s.cp.scale=(1,1,s.zt-b); s.cp.location=(0,-.205,b)
def poutre(xa,xb,y,z,barre=True):
    """poutre qui relie les deux tours, avec sa barre de traction"""
    m=mm(); M.tube("poutre",(xa,y,z),(xb,y,z),.085,.110,m["no"],biseau=.012)
def toron(nom,P,r,m,parent=None,n=110,ns=24,pas=.050,lobes=3):
    """corde tressée : trois torons qui tournent le long de la courbe"""
    C=M.spl(P,n) if len(P)>2 else [V(P[0]).lerp(V(P[1]),i/(n-1)) for i in range(n)]; bm=bmesh.new(); an=[]; x=None; s=0.
    for i,p in enumerate(C):
        z=(C[min(i+1,n-1)]-C[max(i-1,0)]).normalized()
        if x is None: x=z.orthogonal().normalized()
        x=(x-z*x.dot(z)).normalized(); y=z.cross(x)
        if i: s+=(p-C[i-1]).length
        an.append([bm.verts.new(p+(x*math.cos(a)+y*math.sin(a))*r*(1+.10*(abs(math.cos(lobes/2*(a-2*math.pi*s/pas)))-.6))) for a in [2*math.pi*k/ns for k in range(ns)]])
    for A,B in zip(an,an[1:]):
        for i in range(ns): bm.faces.new((A[i],A[(i+1)%ns],B[(i+1)%ns],B[i]))
    bm.faces.new(list(reversed(an[0]))); bm.faces.new(an[-1]); bm.normal_update(); me=bpy.data.meshes.new(nom); bm.to_mesh(me); bm.free(); return M.obj(nom,me,m,parent)
def anneau(nom,R,r,m,parent=None,alongé=0.,n=48):
    """maillon dans le plan (x,y), centré ; allongé selon y"""
    P=[(math.cos(a)*R,math.sin(a)*R+(alongé if math.sin(a)>0 else -alongé),0) for a in [2*math.pi*k/n for k in range(n+1)]]; return M.balaye(nom,P,2*r,2*r,m,parent,n=n*2,ns=14)
class Attache:
    """bout du câble : butée, émerillon, mousqueton ; origine = là où s'accroche l'accessoire, +y = vers la poulie"""
    LG=.098
    def __init__(s):
        m=mm(); s.e=vide("attache"); M.tourne("butee_cable",(0,.082,0),(0,.112,0),[(0,.006),(.005,.0145),(.022,.0145),(.030,.006)],m["ca"],s.e,28); M.rond("manchon",(0,.066,0),(0,.084,0),.0055,m["ch"],s.e,n=16); anneau("mousqueton",.0135,.0036,m["ch"],s.e,.020).location=(0,.034,0)
    def pose(s,p,vers,cote=X): s.e.matrix_world=repere(p,perp(cote,vers),vers); return V(p)+V(vers).normalized()*s.LG
class Corde:
    """corde à triceps : anneau, deux brins, deux embouts ; noeud[c] = sens de l'embout le long du poing"""
    def __init__(s,L=.225,r=.0140): m=mm(); s.L,s.r=L,r; s.o=[]; s.att=Attache(); s.an=anneau("anneau_corde",.017,.0042,m["ch"]); s.m=m
    def geo(s,tour,G,noeud):
        B={c:G[c]-noeud[c]*.052 for c in G}; M0=sum(B.values(),V())/len(B); se=(B["L"]-B["R"]).length/2; k=math.sqrt(max(s.L**2-se**2,.03**2)); R=M0; 
        for _ in range(4): P=tour.geo(R)[1]; u=(P-M0).normalized(); R=M0+u*k
        return B,R,u
    def longueur(s,tour,G,noeud): B,R,u=s.geo(tour,G,noeud); return tour.geo(R+u*(.017+Attache.LG))[2]
    def pose(s,tour,G,noeud,L0):
        for o in s.o: me=o.data; bpy.data.objects.remove(o); bpy.data.meshes.remove(me)
        s.o=[]; B,R,u=s.geo(tour,G,noeud); s.an.matrix_world=repere(R,perp(X,u),u); b=s.att.pose(R+u*.017,u); tour.tend(b,L0); m=s.m
        for c in G:
            k=noeud[c]; d=(B[c]-R).normalized(); ray=.045; a0=R+d*.012; a1=B[c]-d*ray; a2=B[c]+k*ray*.75; pts=[a0,a0.lerp(a1,.33),a0.lerp(a1,.66)]+[a1*(1-t)**2+B[c]*2*t*(1-t)+a2*t*t for t in (0,.25,.5,.75,1)]+[G[c],G[c]+k*.045,G[c]+k*.062]
            s.o.append(toron("brin",pts,s.r,m["to"])); s.o.append(M.tourne("embout",G[c]+k*.050,G[c]+k*.098,[(0,.0165),(.004,.0245),(.012,.0268),(.034,.0268),(.044,.0225),(.048,.012)],m["go"],n=40))
class Etrier:
    """poignée simple : prise en caoutchouc le long de x, sangle vers +y"""
    LG=.150
    def __init__(s,r=.0165):
        m=mm(); s.e=vide("etrier"); s.r=r; M.poignee("prise",(-.058,0,0),(.058,0,0),r,m["go"],s.e,13); s.att=Attache()
        for d in (-1,1):
            M.tourne("joue",(d*.058,0,0),(d*.070,0,0),[(0,.0185),(.004,.0205),(.010,.0185),(.012,.012)],m["ch"],s.e,32); P=[(d*.0715,0,0),(d*.0712,.030,0),(d*.060,.075,0),(d*.030,.118,0),(d*.006,.140,0)]; M.balaye("sangle",P,.0035,.024,m["sa"],s.e,haut=(0,0,1),n=30,ns=12,r=.0012)
        anneau("anneau_etrier",.013,.0036,m["ch"],s.e).location=(0,.146,0)
    def geo(s,tour,G,axe):
        v=perp(tour.geo(G)[1]-G,axe)
        for _ in range(4): b=G+v*(s.LG+.013); P=tour.geo(b)[1]; v=perp(P-G,axe)
        b=G+v*(s.LG+.008); u=(tour.geo(b)[1]-b).normalized(); return v,b,u
    def longueur(s,tour,G,axe): v,b,u=s.geo(tour,G,axe); return tour.geo(b+u*Attache.LG)[2]
    def pose(s,tour,G,axe,L0): v,b,u=s.geo(tour,G,axe); s.e.matrix_world=repere(G,axe,v); tour.tend(s.att.pose(b,u,axe),L0)
class Haltere:
    """haltère rond de salle : poignée chromée striée, têtes en uréthane"""
    def __init__(s,ray=.078,lg=.066,r=.0152):
        m=mm(); s.e=vide("haltere"); s.r=r; L=.068; M.tourne("manche",(-L,0,0),(L,0,0),[(0,r+.003),(.006,r+.0025)]+[(.010+i*.0029,r+(.0006 if i%2 else -.0004)) for i in range(41)]+[(2*L-.006,r+.0025),(2*L,r+.003)],m["ch"],s.e,36)
        for d in (-1,1):
            q=ray; M.tourne("tete",(d*L,0,0),(d*(L+lg),0,0),[(0,.030),(.002,q*.62),(.007,q*.86),(.013,q*.97),(.019,q),(lg-.019,q),(lg-.013,q*.97),(lg-.007,q*.86),(lg-.003,q*.70),(lg-.0045,q*.62),(lg-.0045,.012)],m["fo"],s.e,72); M.tourne("cerclage",(d*(L+lg-.0046),0,0),(d*(L+lg-.0030),0,0),[(0,q*.60),(.0016,q*.585)],m["ra"],s.e,56)
    def pose(s,G,axe,haut=Z): s.e.matrix_world=repere(G,axe,haut)
def pied(p,l,L,m,parent=None): M.tole("patin",M.coins([(p[0]+a*l/2,p[1]+b*L/2,p[2]) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))],.012),.016,m,parent)
def banc_plat(y0,y1,h=.445):
    """banc plat : coussin de y0 (pieds) à y1 (tête)"""
    m=mm(); no=m["no"]; ym=(y0+y1)/2; S.coussin("coussin",(0,ym,h-.034),.275,y1-y0,.068,Matrix.Identity(3),m["cu"],rayon=.045); M.tube("longeron",(0,y0+.10,h-.095),(0,y1-.08,h-.095),.060,.070,no,biseau=.010); M.tole("platine",[(-.09,y0+.12,h-.066),(.09,y0+.12,h-.066),(.09,y1-.12,h-.066),(-.09,y1-.12,h-.066)],.008,no)
    for y,w in ((y0+.16,.17),(y1-.14,.27)): M.balaye("pied",[(0,y,h-.11),(0,y+(.02 if y<ym else -.0),.16),(0,y,.05)],.060,.060,no,haut=(1,0,0),n=10,r=.012); M.tube("traverse",(-w,y,.040),(w,y,.040),.060,.055,no,biseau=.010,bouts=m["ca"]); [pied((s*(w-.03),y,.006),.07,.075,m["ca"]) for s in (-1,1)]
    M.tube("bas",(0,y0+.16,.055),(0,y1-.14,.055),.050,.050,no)
def banc_incline(ang,ys=0.,h=.445,Ld=.86,La=.40,seat=8.):
    """banc réglable : assise et dossier articulés ; ang = angle du dossier (rad au-dessus de l'horizontale), charnière en (0,ys,h) ; rend le point et la direction du dossier"""
    m=mm(); no=m["no"]; ca,sa=math.cos(ang),math.sin(ang); u=V((0,ca,sa)); n=V((0,-sa,ca)); R=Matrix((X,u,n)).transposed(); P=V((0,ys,h)); se=math.radians(seat); us=V((0,-math.cos(se),math.sin(se))); ns=V((0,math.sin(se),math.cos(se))); Rs=Matrix((X,-us,ns)).transposed()
    S.coussin("dossier",P+u*(Ld/2+.030)-n*.034,.275,Ld,.068,R,m["cu"],rayon=.045); S.coussin("assise",P+us*(La/2+.012)-ns*.034,.310,La,.068,Rs,m["cu"],rayon=.055,taille=.94)
    M.tube("dos_d",P+u*.05-n*.095,P+u*(Ld*.80)-n*.095,.052,.055,no,haut=tuple(n),biseau=.008); M.tole("platine_d",[P+u*a+X*b-n*.066 for a,b in ((.06,-.085),(.06,.085),(Ld*.82,.085),(Ld*.82,-.085))],.007,no); M.tube("dos_a",P+us*.0-ns*.092,P+us*(La*.86)-ns*.092,.052,.055,no,haut=tuple(ns),biseau=.008); M.tole("platine_a",[P+us*a+X*b-ns*.066 for a,b in ((.04,-.085),(.04,.085),(La*.84,.085),(La*.84,-.085))],.007,no)
    y0,y1=ys-La-.02,ys+.72; M.rond("axe",(-.055,ys+.005,h-.105),(.055,ys+.005,h-.105),.017,m["ch"],n=28); M.tole("fourche",M.coins([(0,ys-.055,h-.080),(0,ys+.060,h-.080),(0,ys+.045,h-.200),(0,ys-.040,h-.200)],.02),.092,no,biseau=.006); M.balaye("mat",[(0,ys+.0,h-.15),(0,ys-.03,.20),(0,ys-.09,.075)],.060,.070,no,haut=(1,0,0),n=16,r=.012)
    M.tube("poutre_b",(0,y0+.03,.068),(0,y1-.02,.068),.060,.060,no,biseau=.010); q=P+u*(Ld*.55)-n*.115; b=V((0,ys+.30+.10*math.cos(ang),.105)); M.tube("bequille",b,q,.040,.040,no,haut=(1,0,0)); M.rond("axe_b",(-.045,q.y,q.z),(.045,q.y,q.z),.011,m["ch"],n=20); M.rond("axe_c",(-.045,b.y,b.z),(.045,b.y,b.z),.011,m["ch"],n=20); M.tole("cremaillere",[(0,ys+.12,.100),(0,ys+.58,.100),(0,ys+.58,.130),(0,ys+.12,.130)],.070,no)
    for y,w in ((y0+.04,.19),(y1-.03,.24)): M.tube("traverse",(-w,y,.050),(w,y,.050),.060,.060,no,biseau=.010,bouts=m["ca"]); [pied((s*(w-.03),y,.008),.07,.075,m["ca"]) for s in (-1,1)]
    for s in (-1,1): M.rond("roue",(s*.262,y1-.03,.045),(s*.290,y1-.03,.045),.045,m["ca"],n=40)
    return P,u,n
def portique(y,h=2.30,l=1.16,yb=0.,large=1.08):
    """cage ouverte : deux montants percés, une barre de traction portée par deux consoles jusqu'à y=yb"""
    m=mm(); no=m["no"]; X2=l/2
    for s in (-1,1):
        M.tube("montant",(s*X2,y,.03),(s*X2,y,h+.10),.075,.075,no,biseau=.010); M.tole("plat",M.coins([(s*X2+a*.085,y+b*.11,.010) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))],.02),.020,no)
        for i in range(34): z=.14+i*.0625; M.rond("trou",(s*X2,y+.0372,z),(s*X2,y+.0385,z),.0085,m["ch"] if 0 else m["ca"],biseau=0,n=14); M.rond("trou",(s*(X2-.0372),y,z),(s*(X2-.0385),y,z),.0085,m["ca"],biseau=0,n=14)
        M.tube("base",(s*X2,y-.42,.035),(s*X2,y+.42,.035),.070,.060,no,biseau=.010,bouts=m["ca"]); M.tube("jambe",(s*X2,y-.38,.07),(s*X2,y-.03,.62),.050,.050,no,haut=(1,0,0)); M.tole("console",M.coins([(s*X2,y+.02,h+.075),(s*X2,yb+.045,h+.040),(s*X2,yb+.045,h-.040),(s*X2,y+.02,h-.150)],.02),.016,no); M.tourne("noix",(s*(X2-.012),yb,h),(s*(X2+.012),yb,h),[(0,.030),(.024,.030)],no,n=36)
        for z in (h+.045,h-.105): M.boulon("vis",(s*(X2+.0375),y,z),(s,0,0),.011,m["ch"])
    M.tube("haut",(-X2,y,h+.065),(X2,y,h+.065),.075,.075,no,biseau=.010); M.rond("barre",(-X2,yb,h),(X2,yb,h),.0155,m["ch"],n=40)
    M.tube("bas",(-X2,y-.30,.10),(X2,y-.30,.10),.05,.05,no) if 0 else None
