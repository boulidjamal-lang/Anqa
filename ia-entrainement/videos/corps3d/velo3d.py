"""Vélo à bras (Technogym Top) : deux manivelles opposées à hauteur d'épaules, qui tournent toujours dans le même sens. Le clip est un tour complet (TOUR), pas un aller."""
from jambes3d import *
@exo("velo-a-bras","m-velo-a-bras")
class VeloABras(Corps):
    TOUR=True; fort=("deltoide_avant","deltoide_milieu","biceps","triceps"); aide=("dorsal","pectoral"); vue=(58,10,5.,(0,0,.8),80); taille=(1000,960); AX_=V((0,-.542,1.045)); RM=.160; XP=.190; HZ=.572; INC=3; vignette=.25
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; y,z=s.AX_.y,s.AX_.z
        # embase, colonne, carter du volant, tête réglable en hauteur
        tube_([(0,-.98,.060),(0,-.30,.060),(0,.46,.060)],.085,.095,m,n=8)
        for yy,w in ((-.93,.33),(.40,.30)): tube_([(-w,yy,.055),(0,yy,.055),(w,yy,.055)],.070,.085,m,haut=(0,0,1),n=8,bouts=ca); [patin(g*(w-.04),yy,m) for g in (1,-1)]
        yc=y-.265; M.tole("carter",M.coins([(0,yc+a,b) for a,b in ((.135,.09),(.150,.46),(.105,.78),(-.105,.80),(-.200,.50),(-.215,.09))],.075,n=9),.175,m["cap"],biseau=.022); M.rond("colonne",(0,yc-.005,.74),(0,yc-.005,z+.02),.046,m["ra"],n=44); M.rond("collier",(0,yc-.005,.775),(0,yc-.005,.835),.062,no,n=46,biseau=.006); S.molette((.062,yc-.005,.805),(1,0,0),m)
        for g in (1,-1): M.rond("joue",(g*.0875,yc-.030,.33),(g*.0945,yc-.030,.33),.155,no,n=70,biseau=.004); M.rond("joue2",(g*.094,yc-.030,.33),(g*.0965,yc-.030,.33),.060,m["ra"],n=50,biseau=.002)
        M.tole("tete",M.coins([(0,a,b) for a,b in ((yc-.085,z-.085),(yc-.085,z+.075),(y-.045,z+.070),(y+.062,z+.045),(y+.062,z-.045),(y-.045,z-.080))],.035,n=7),.118,m["cap"],biseau=.016)
        # écran
        tube_([(0,yc-.030,z+.06),(0,yc-.055,z+.17),(0,yc-.045,z+.27)],.050,.040,m,n=16); n=V((0,.93,.36)).normalized(); u=V((0,-.36,.93)).normalized(); E=V((0,yc-.018,z+.315)); R=Matrix((X,-n,u)).transposed(); M.tole("ecran",M.coins([E+X*a*.165+u*b*.110 for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))],.03,n=7),.030,no,biseau=.008); M.tole("vitre",M.coins([E+X*a*.145+u*b*.090+n*.0155 for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))],.015),.002,m["go"],biseau=0)
        # manivelles et poignées
        B=s.Bm=vide("manivelles",loc=s.AX_); M.rond("arbre",(-.098,0,0),(.098,0,0),.020,ch,B,n=34)
        for g in (1,-1):
            r=g*s.RM; M.rond("moyeu",(g*.066,0,0),(g*.112,0,0),.036,no,B,n=44,biseau=.006); M.tole("bras",[(g*.100,a,b) for a,b in [(-math.sin(t)*.030*1.,-g*.0+(-g)*math.cos(t)*.030) for t in [math.pi*(k/12-.5) for k in range(13)]]+[(math.sin(t)*.021*-1.,r+g*math.cos(t)*.021) for t in [math.pi*(.5-k/12) for k in range(13)]]],.020,m["ra"],B,biseau=.005)
            M.rond("vis",(g*.108,0,r),(g*.116,0,r),.015,ch,B,n=30); M.rond("axe_p",(g*.108,0,r),(g*.128,0,r),.011,ch,B,n=26); M.rond("garde",(g*.127,0,r),(g*.134,0,r),.029,no,B,n=40); M.poignee("poignee",(g*.134,0,r),(g*.250,0,r),.0172,ca,B); M.rond("embout",(g*.249,0,r),(g*.259,0,r),.0205,no,B,n=34)
        # siège à dossier, réglable sur le rail
        zs=s.HZ-.092; planche("assise",(0,-.050,zs-.034),.370,.370,.068,rx(D(-2)),m,rayon=.075); M.tole("sous",M.coins([(a*.12,-.04+b*.12,zs-.076) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))],.02),.014,no); tube_([(0,.0,zs-.08),(0,.02,.28),(0,.05,.11)],.066,.085,m,n=14); M.tube("chariot",(0,-.06,.125),(0,.17,.125),.115,.060,no,biseau=.010); M.rond("manette",(.06,-.02,.125),(.12,-.03,.125),.014,m["ja"],n=24)
        v=V((0,.115,.99)).normalized(); w=V((0,-.99,.115)).normalized(); planche("dossier",(0,.168,zs+.300),.320,.330,.065,plan_de(v,w),m,rayon=.065,taille=.90); tube_([(0,.10,zs-.085),(0,.215,zs-.06),(0,.235,zs+.06),(0,.225,zs+.30)],.050,.065,m,n=40)
    def corps(s,q):
        t=2*math.pi*q; c=math.sin(t); s.r.neuf(); s.r.tronc_vers((0,0,s.HZ),rx(D(s.INC-3)),Matrix.Rotation(D(-3.5*c),3,"Z")@rx(D(s.INC)),cou=D(2),tete=D(-3)); s.H=V((0,0,s.HZ)); d={"G":{},"N":{},"t":t}
        # la manivelle gauche : en haut à q = 0, loin devant à q = 1/4 ; la droite à l'opposé
        for k,g in (("L",1),("R",-1)):
            s.pied(d,k,(g*.205,-.455,.076),tourne=8,genou=(.24,-1,.6)); G=s.AX_+V((g*s.XP,-g*math.sin(t)*s.RM,g*math.cos(t)*s.RM)); s.r.epaule(k,avant=D(7+7*g*c),haut=D(-2+3*g*math.cos(t))); s.tient(d,k,G,(g,0,0),(.62,.30,-.75),r=.0172)
        return d
    def place(s,d,q): tourner(s.Bm,rx(d["t"]))
