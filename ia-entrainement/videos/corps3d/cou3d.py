"""Machine de cou à quatre sens (Hammer Strength 4-Way Neck) : la tête pousse deux rouleaux portés par un bras qui tourne à la base du cou ; on s'assoit face à eux, dos à eux ou de côté."""
from jambes3d import *
Vector2=V
def coude_(P,r,pas=.035):
    """une ligne brisée aux angles arrondis, points régulièrement espacés : un tube cintré net, sans bosse"""
    P=[V(p) for p in P]; o=[P[0]]
    for i in range(1,len(P)-1):
        a,b=P[i-1]-P[i],P[i+1]-P[i]; ra=min(r,a.length*.45,b.length*.45); A,B=P[i]+a.normalized()*ra,P[i]+b.normalized()*ra; o+=[A*(1-k/10)**2+P[i]*(2*k/10*(1-k/10))+B*(k/10)**2 for k in range(11)]
    o.append(P[-1]); L=[0.]
    for a,b in zip(o,o[1:]): L.append(L[-1]+(b-a).length)
    n=max(4,round(L[-1]/pas)); r_=[]; j=0
    for k in range(n+1):
        s=L[-1]*k/n
        while j<len(L)-2 and L[j+1]<s: j+=1
        r_.append(o[j].lerp(o[j+1],(s-L[j])/max(L[j+1]-L[j],1e-9)))
    return r_
class Cou(Corps):
    """LO : la machine tournée autour de la personne (0 : rouleaux sur le front, 180 : derrière la tête, 90 : sur la tempe gauche) ; A : l'inclinaison de la tête vers les rouleaux, au départ et à la fin"""
    LO=0; A=(-12,40); HZ=.572; RR=.050; taille=(900,1000); aide=(); C=V((0,-.1515,1.757)); ANK=(.165,-.455); POLE=(.35,.75,-.55); PARTS=(("neck01",.24),("neck02",.22),("neck03",.20),("head",.34))
    def tete_(s,a):
        ax=Matrix.Rotation(D(s.LO),3,"Z")@X
        for n,k in s.PARTS: s.r.tourne(n,Matrix.Rotation(D(a*k),3,ax))
    def assise(s,a): d=s.buste((0,0,s.HZ),0.); s.tete_(a); return d
    def pivot(s):
        """le point fixe de la tête entre le départ et la fin : là où tourne le bras de la machine"""
        M=[]; ax=Matrix.Rotation(D(s.LO),3,"Z")@X
        for a in s.A: s.assise(a); M.append(s.r.M["head"].copy())
        T=M[1]@M[0].inverted(); R=T.to_3x3(); t=T.translation; e1=ax.cross(Z); A=Matrix(((1-e1.dot(R@e1),-e1.dot(R@Z)),(-Z.dot(R@e1),1-Z.dot(R@Z)))); b=A.inverted()@Vector2((e1.dot(t),t.z)); return e1*b[0]+Z*b[1]
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; W=Matrix.Rotation(D(s.LO),3,"Z"); ax=W@X; P=s.pivot(); C=s.C-s.r.mil+V((0,0,s.HZ)); P+=ax*ax.dot(C-P); s.P=P; PZ=P.z; c=W.transposed()@(C-P); yr,zr=c.y-s.RR+.004,c.z
        B=s.B=vide("machine",loc=(P.x,P.y,0)); tourner(B,W); t=lambda p,l=.060,h=.078,**k: tube_(p,l,h,m,B,**k); k=lambda a,b,l=.055,h=.070,**q: carre(a,b,l,h,m,B,**q)
        for g in (1,-1):
            t(coude_([(g*.530,-.80,.05),(g*.488,-.500,1.400),(g*.470,.055,1.625),(g*.480,.335,1.420),(g*.486,.345,.05)],.13),n=230); k((g*.504,-.625,.86),(g*.484,.335,.86),.050,.065); k((g*.528,-.78,.055),(g*.486,.34,.055)); M.tole("support",M.coins([(g*.470,y,z) for y,z in ((-.050,.86),(.050,.86),(.028,PZ+.035),(-.028,PZ+.035))],.02),.020,no,B)
            for y in (-.795,.345): M.tole("semelle",M.coins([(g*(.530 if y<0 else .486)+a*.05,y+b*.05,.008) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))],.015),.016,ca,B)
            for y,z in ((-.630,.86),(.335,.86)): M.boulon("vis",(g*.514 if y>0 else g*.530,y,z),(g,0,0),.010,ch,B)
            M.balaye("poignee",[(g*.505,-.645,.745),(g*.400,-.590,.745),(g*.270,-.470,.745),(g*.240,-.440,.775),(g*.238,-.438,.86),(g*.238,-.438,.965)],.034,.034,ca,B,n=90,ns=22); M.rond("embout",(g*.238,-.438,.964),(g*.238,-.438,.977),.0190,ch,B,n=30); M.rond("poignee",(g*.200,.335,.74),(g*.200,.335,.940),.0170,ca,B,n=30); M.rond("embout",(g*.200,.335,.939),(g*.200,.335,.952),.0190,ch,B,n=30)
            M.rond("palier",(g*.440,0,PZ),(g*.505,0,PZ),.042,no,B,n=46,biseau=.006)
        for z in (.72,.055): k((-.485,.338,z),(.485,.338,z),.055,.070,haut=(0,0,1))
        k((0,.338,.055),(0,.338,.72),.060,.070); y0=W.transposed()@V((-P.x,-.050-P.y,0)); planche("assise",(y0.x,y0.y,s.HZ-.092-.032),.330,.330,.064,Matrix.Identity(3),m,B,rayon=.055); k((0,.325,s.HZ-.170),(y0.x*.5,y0.y-.06,s.HZ-.170),.060,.075); M.tole("sous",M.coins([(y0.x+a*.12,y0.y+b*.12,s.HZ-.130) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))],.02),.012,no,B)
        planche("appui",(0,.276,.60),.130,.300,.065,plan_de(Z,(0,-1,0)),m,B,rayon=.035)
        L=s.L=vide("bras",loc=P); xb=.372; yt=yr-.080
        for g in (1,-1): M.rond("arbre",(g*(xb-.030),0,0),(g*.470,0,0),.024,ch,L,n=34); M.rond("moyeu",(g*(xb-.026),0,0),(g*(xb+.026),0,0),.034,no,L,n=40); tube_([(g*xb,0,-.01),(g*xb,-.010,zr*.45),(g*xb,yt*.30,zr*.86),(g*xb,yt*.72,zr),(g*xb,yt-.012,zr)],.032,.044,m,L,n=50)
        M.rond("arbre",(.46,0,0),(.585,0,0),.024,ch,L,n=34); tube_([(.560,-.004,.02),(.560,.050,-.170),(.560,.100,-.345)],.045,.060,m,L,n=16); corne((.580,.092,-.318),(1,0,0),m,L,n=1,ray=.135,L=.17)
        M.rond("traverse",(-xb-.02,yt,zr),(xb+.02,yt,zr),.0165,no,L,n=34); M.tube("etrier",(0,yt,zr-.090),(0,yt,zr+.090),.042,.014,no,L,haut=(1,0,0))
        for z in (-.085,.085): M.tole("patte",M.coins([(a*.072,yr+b,zr+z) for a,b in ((-1,.014),(1,.014),(1,-.090),(-1,-.090))],.014),.010,no,L)
        for g in (1,-1): boudin((g*.0575,yr,zr-.077),(g*.0575,yr,zr+.077),s.RR,m,L,axe=False); M.rond("axe_r",(g*.0575,yr,zr-.097),(g*.0575,yr,zr+.097),.009,ch,L,n=20)
        # les deux poignées qui sont devant la personne
        G=sorted([s.P+W@V((x,y,0)) for x,y in ((.238,-.438),(-.238,-.438),(.200,.335),(-.200,.335))],key=lambda p:p.y)[:2]; G.sort(key=lambda p:-p.x); s.G={c:V((p.x,p.y,.875)) for c,p in zip("LR",G)}
    def corps(s,q):
        d=s.assise(mel(*s.A,q)); s.epaules(5,-3)
        for c,g in (("L",1),("R",-1)): s.pied(d,c,(g*s.ANK[0],s.ANK[1],.076),tourne=8,genou=(.10+s.ANK[0]*.6,-1,.6)); s.tient(d,c,s.G[c],(0,0,-1),s.POLE,r=.0170)
        return d
    def place(s,d,q): tourner(s.L,Matrix.Rotation(D(s.LO),3,"Z")@rx(D(mel(*s.A,q))))
@exo("cou-avant","m-cou-avant")
class CouAvant(Cou): LO=0; A=(-14,38); fort=("sterno","scalenes"); aide=("sous_hyoidiens",); vue=(-70,8,5.,(0,0,.8),80)
@exo("cou-arriere","m-cou-arriere")
class CouArriere(Cou): LO=180; A=(-26,30); C=V((0,.036,1.716)); fort=("trapeze_haut",); vue=(112,9,5.,(0,0,.8),80); ANK=(.245,-.50)
@exo("cou-cote","m-cou-cote")
class CouCote(Cou): LO=90; A=(-20,30); C=V((.066,-.040,1.752)); fort=("sterno","scalenes"); aide=("trapeze_haut",); cote="L"; vue=(-16,8,5.,(0,0,.8),80); ANK=(.150,-.56)
