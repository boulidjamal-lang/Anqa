"""Tirage circulaire à disques : deux bras croisés qui tournent de face (photos Titanium Strength EL-PL52)."""
from tirer3d import *
@exo("tirage-circulaire","sw-tirage-circulaire")
class TirageCirculaire(Tire):
    """tirage vertical circulaire : chaque bras a son pivot de l'autre côté du corps, il monte en croisant l'autre et se courbe au-dessus de la tête ; les mains descendent sur un cercle en s'écartant"""
    fort=("dorsal","grand_rond"); aide=("trapeze_moyen","trapeze_bas","infra","deltoide_arriere","biceps","brachial"); vue=(163,8,5.,(0,-.3,1.),80); taille=(1000,980); RP=.0175
    P=V((-.239,-.50,1.365)); AX=(0,1,0); T0=15.9; T=47.; YH=-.165; YB=-.50; MAIN=.280; PENTE=10.7      # T0 : du repos sur les butées (photo) au départ du mouvement
    def w(s,x,z):
        """point de la photo (bras au repos) -> même point au départ du mouvement"""
        a=D(s.T0); x-=s.P.x; z-=s.P.z; return s.P.x+x*math.cos(a)+z*math.sin(a),s.P.z-x*math.sin(a)+z*math.cos(a)
    @property
    def G(s): x,z=s.w(s.MAIN,1.860+(s.MAIN-.181)*math.tan(D(s.PENTE))); return V((x,s.YH,z))
    @property
    def GA(s): a=D(s.PENTE-s.T0); return (math.cos(a),0,math.sin(a))
    def mat(s):
        m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; YB=s.YB
        # plateau, cadre au sol, rangements
        M.tole("plateau",M.coins([(a*.50,y,-.007) for a,y in ((-1,.43),(1,.43),(1,-.66),(-1,-.66))],.05),.014,ca,biseau=.004)
        for g in (1,-1):
            carre((g*.505,.45,-.045),(g*.505,-.98,-.045),.060,.060,m,haut=(0,0,1),bouts=ca); M.rond("ergot",(g*.400,-.90,-.02),(g*.400,-.90,.285),.0245,no,n=36); M.rond("ergot_b",(g*.400,-.90,-.02),(g*.400,-.90,-.008),.045,no,n=36)
        for y in (.41,-.64,-.92): carre((-.50,y,-.045),(.50,y,-.045),.055,.055,m,haut=(0,0,1))
        # assise en porte-à-faux, son montant penché, rouleau de cuisses
        planche("assise",(0,.000,.506),.290,.400,.060,Matrix.Identity(3),m,rayon=.035,taille=1.); M.tole("sous",[(-.10,-.14,.471),(.10,-.14,.471),(.10,.17,.471),(-.10,.17,.471)],.010,no); carre((0,.13,.438),(0,-.262,.438),.055,.058,m,haut=(0,0,1))
        carre((0,-.170,.0),(0,-.318,1.00),.058,.075,m); M.tole("semelle",M.coins([(a*.062,y,.006) for a,y in ((-1,-.095),(1,-.095),(1,-.245),(-1,-.245))],.012),.010,no); carre((0,-.300,.945),(0,-.44,.945),.050,.060,m,haut=(0,0,1)); S.molette((.030,-.245,.455),(1,0,0),m)
        carre((0,-.285,.690),(0,-.205,.722),.042,.048,m,haut=(0,0,1)); M.rond("axe_b",(-.262,-.205,.724),(.262,-.205,.724),.013,ch,n=24); S.molette((.024,-.275,.735),(1,0,0),m)
        for g in (1,-1): boudin((g*.050,-.205,.724),(g*.268,-.205,.724),.060,m)
        # colonne, portique, traverse des pivots
        carre((0,-.435,.0),(0,-.435,1.235),.070,.062,m); M.tole("semelle",M.coins([(a*.065,y,.006) for a,y in ((-1,-.37),(1,-.37),(1,-.50),(-1,-.50))],.012),.010,no)
        for g in (1,-1):
            carre((g*.272,YB,.0),(g*.272,YB,.800),.070,.060,m); carre((g*.283,YB,.775),(g*.096,YB,1.040),.070,.060,m); M.tole("semelle",M.coins([(g*.272+a*.060,YB+b*.055,.006) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))],.012),.010,no)
            carre((g*.128,YB,1.222),(g*.246,YB,1.392),.058,.056,m); M.rond("palier",(g*.239,YB-.075,1.365),(g*.239,YB+.075,1.365),.034,no,n=44,biseau=.005); M.rond("bout",(g*.239,YB+.074,1.365),(g*.239,YB+.082,1.365),.025,ch,n=36)
        carre((-.115,YB,1.027),(.115,YB,1.027),.070,.060,m,haut=(0,0,1)); carre((-.158,YB,1.232),(.158,YB,1.232),.055,.056,m,haut=(0,0,1)); M.tole("gousset",[(-.125,YB+.030,1.215),(.125,YB+.030,1.215),(.034,YB+.030,1.085),(-.034,YB+.030,1.085)],.010,no); carre((0,YB,1.02),(0,YB,1.22),.060,.052,m)
        for z in (1.17,1.11): M.boulon("vis",(0,-.404,z),(0,1,0),.009,ch)
        # les deux bras : celui de la main gauche passe devant, celui de la main droite derrière
        for g,L,l in s.leviers():
            f=lambda x,y,z: l(s.w(x,z)[0],y,s.w(x,z)[1]); ya=YB+.062 if g>0 else YB-.062; a=s.w(-.326,1.232); b=s.w(.133,2.086); n=V((g*(b[1]-a[1]),0,-(b[0]-a[0]))).normalized(); k=V((g*(b[0]-a[0]),0,b[1]-a[1])).normalized()
            M.balaye("bras",[f(-.326,ya,1.232),f(-.190,ya,1.485),f(-.060,ya,1.727),f(.040,ya+.004,1.912),f(.092,ya+.050,2.008),f(.116,ya+.125,2.050),f(.128,s.YH-.090,2.076),f(.134,s.YH+.012,2.090)],.056,.082,no,L,haut=n,r=.012,n=150,ns=32)
            M.tube("bout",f(-.326,ya,1.232)-k*.006,f(-.326,ya,1.232)+k*.018,.064,.090,ca,L,haut=n,biseau=.005); M.rond("moyeu",f(-.239,ya-(.034 if g>0 else -.034),1.365),f(-.239,ya+(.034 if g>0 else -.034),1.365),.043,no,L,n=46,biseau=.005); M.rond("chapeau",f(-.239,YB+.094,1.365) if g>0 else f(-.239,ya-.034,1.365),f(-.239,YB+.102,1.365) if g>0 else f(-.239,ya-.042,1.365),.027,ch,L,n=36)
            # bras du bas : coude, corne des disques vers l'arrière, contrepoids
            M.tube("bas",f(-.285,YB,1.262),f(-.160,YB,1.136),.060,.070,no,L,haut=(0,1,0),biseau=.008); M.tube("bas",f(-.158,YB,1.165),f(-.433,YB,.715),.060,.070,no,L,haut=(0,1,0),biseau=.008); M.rond("masse",f(-.433,YB-.05,.715),f(-.433,YB+.058,.715),.066,no,L,n=56,biseau=.007)
            M.rond("entretoise",f(-.318,YB-.028,.903),f(-.318,YB-.085,.903),.030,no,L,n=36); corne(f(-.318,YB-.085,.903),(0,-1,0),m,L,n=2,ray=.170)
            for t in (.38,.66): M.boulon("vis",f(-.158-.275*t,YB+.035,1.165-.450*t),(0,1,0),.009,ch,L)
            # prise neutre en épingle, grande prise droite
            Y=s.YH; M.balaye("poignee",[f(.128,Y-.010,2.108),f(.200,Y+.000,2.098),f(.272,Y+.018,2.086),f(.302,Y+.070,2.070),f(.304,Y+.130,2.052),f(.304,Y+.158,2.030),f(.303,Y+.135,2.008),f(.302,Y+.060,2.003),f(.300,Y-.050,1.998)],.0335,.0335,ca,L,n=120,ns=24); M.rond("embout",f(.300,Y-.048,1.998),f(.300,Y-.062,1.9975),.0188,ch,L,n=32)
            M.balaye("poignee",[f(.126,Y-.012,2.060),f(.110,Y-.026,1.990),f(.100,Y-.030,1.918),f(.110,Y-.018,1.872),f(.142,Y-.003,1.856),f(.190,Y,1.8617)],.0335,.0335,ca,L,n=70,ns=24)
            q=lambda x: f(x,Y,1.860+(x-.181)*math.tan(D(s.PENTE))); M.rond("bague",q(.176),q(.192),.0195,ch,L,n=32); M.rond("prise",q(.190),q(.515),s.RP,ca,L,n=32,biseau=.002); M.rond("embout",q(.513),q(.528),.0192,ch,L,n=32)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.assis_dos(q,H=(0,.005,.628),incl=(1,-8),dos=((0,-1),(0,-2),(0,-2),(0,-2),(0,-1)),av=(6,-20),ha=(28,-9),cou=(-8,6),pied=(.165,-.415),genou=(.18,-1,.4)); return s.mains_(d,q,(m(.80,-.02),m(-.35,.55),m(-.55,-1.)))
