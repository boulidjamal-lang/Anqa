"""La même machine dans son autre version : à pile au lieu des disques, ou l'inverse (d'après les photos des constructeurs)."""
from autres3d import *
import ast, inspect, textwrap, sys
import machines3d, pousser3d, tirer3d, magnum3d, jambes3d, cou3d, circ3d
from machines3d import tourpile, siege, dossier, bati, pied_rond, CurlPupitre, PresseTriceps
def sans(cls,mots,quoi="mat"):
    """le dessin de la machine (mat) sans les lignes qui contiennent un de ces mots"""
    src=textwrap.dedent(inspect.getsource(getattr(cls,quoi))); t=ast.parse(src); L=src
    def garde(c):
        o=[]
        for s in c:
            if hasattr(s,"body") and not isinstance(s,(ast.Expr,ast.Assign)):
                s.body=garde(s.body) or [ast.Pass()]; o.append(s); continue
            if not any(w in ast.get_source_segment(L,s) for w in mots): o.append(s)
        return o
    f=t.body[0]; f.body=garde(f.body); ast.fix_missing_locations(t); g={}; exec(compile(t,cls.__module__+":sans","exec"),sys.modules[cls.__module__].__dict__,g); return g[quoi]
class Pile:
    """à la place des disques, une colonne de poids reliée par une poutre au sol"""
    OTE=("corne(",); TO=(-.85,0,-math.pi/2); HT=1.62; POU=(); HP=.28; PARENT=None
    def mat(s):
        b=[c for c in type(s).__mro__ if "mat" in c.__dict__ and not issubclass(c,Pile) or c in (type(s),) and 0]; b=[c for c in b if c is not Pile][0]
        sans(b,s.OTE)(s); m=mm(); s.lev=tourpile(*s.TO,h=s.HT); e=next(o for o in reversed(list(bpy.data.objects)) if o.name.startswith("colonne")); p=getattr(s,s.PARENT) if s.PARENT else None
        if p: e.parent=p
        for a in s.POU: tube_(a[0],a[1],a[2],m,p,haut=a[3] if len(a)>3 else (0,0,1))
        s.plus(m,p)
    def plus(s,m,p): pass
    def place(s,d,q): super().place(d,q); S.monte(s.lev,s.HP*q)
def came(m,a,b,r=.105,parent=None): M.tourne("came",a,b,[(0,r),(.004,r*1.09),(.026,r*1.09),(.030,r)],m["no"],parent,64)
@exo("rowing-guide","m-rowing-guide")
class RowingGuide(Pile,tirer3d.RowingDisques):
    OTE=("corne(","charge_bras"); TO=(-.86,-.42,-math.pi/2); POU=(([(-.82,-.42,.10),(-.40,-.42,.10),(0,-.42,.075)],.075,.11),([(-.82,-.62,.30),(-.45,-.70,.30),(0,-.80,.30)],.05,.08))
@exo("tirage-circulaire-guide","m-tirage-circulaire-guide")
class TirageCirculaireGuide(Pile,circ3d.TirageCirculaire): TO=(0,-.86,0); HT=1.50; HP=.30
@exo("developpe-incline-guide","m-developpe-incline-guide")
class InclineGuide(Pile,magnum3d.InclineMachine): bras_droit=sans(magnum3d.Basculee,("corne(",),"bras_droit"); TO=(-1.00,.55,-math.pi/2); HT=1.75; POU=(([(-.96,.60,.10),(-.55,.60,.10),(0,.60,.10)],.07,.11),)
@exo("developpe-decline-guide","m-developpe-decline-guide")
class DeclineGuide(Pile,magnum3d.DeclineMachine): TO=(-.95,.05,-math.pi/2); HT=1.85; POU=(([(-.92,.10,.10),(-.60,.10,.10),(0,.10,.10)],.07,.11),)
@exo("developpe-couche-guide","m-developpe-couche-guide")
class CoucheGuide(Pile,magnum3d.CoucheMachine): bras_droit=sans(magnum3d.Basculee,("corne(",),"bras_droit"); TO=(0,1.35,math.pi); HT=1.70
@exo("laterale-debout-guidee","m-elevation-laterale-debout-guidee")
class LateraleDeboutGuidee(Pile,pousser3d.LateraleDebout): OTE=("corne(","manivelle","(0,-.60,.70)","moyeu2"); TO=(0,-.90,0); HT=1.72; HP=.34
@exo("leg-curl-genoux-guide","m-leg-curl-genoux-guide")
class CurlGenouxGuide(Pile,jambes3d.CurlGenoux): TO=(0,-1.02,0); HT=1.62; POU=(([(0,-.60,.06),(0,-1.0,.06)],.066,.085),); HP=.30
@exo("hip-thrust-debout-guide","m-hip-thrust-debout-guide")
class HipThrustDeboutGuide(Pile,jambes3d.HipThrustDebout): TO=(0,-.93,0); HT=1.90; HP=.22
@exo("abduction-debout-guidee","m-abduction-debout-guidee")
class AbductionDeboutGuidee(Pile,jambes3d.AbductionDebout): TO=(0,-1.40,0); HT=1.72; HP=.20
class CouPile(Pile):
    OTE=("corne(","(.560,-.004,.02)","(.585,0,0)"); TO=(.84,.10,math.pi/2); PARENT="B"; HT=1.95; POU=(([(.49,.10,.10),(.80,.10,.10)],.07,.11),([(.49,.10,.86),(.80,.10,.86)],.05,.07)); HP=.16
    def plus(s,m,p): came(m,(.515,0,s.P.z),(.545,0,s.P.z),.085,p)
@exo("cou-avant-guide","m-cou-guide-avant")
class CouAvantGuide(CouPile,cou3d.CouAvant): pass
@exo("cou-arriere-guide","m-cou-guide-arriere")
class CouArriereGuide(CouPile,cou3d.CouArriere): pass
@exo("cou-cote-guide","m-cou-guide-cote")
class CouCoteGuide(CouPile,cou3d.CouCote): pass
# ------------------------------------------------------------------ à disques
def chassis(m,ys,w=.33,axe=True):
    """pieds en T : une traverse au sol à chaque y, reliées au milieu"""
    for y in ys: tube_([(-w,y,.055),(0,y,.055),(w,y,.055)],.062,.085,m,haut=(0,0,1),n=6,bouts=m["ca"]); [patin(g*(w-.05),y,m) for g in (1,-1)]
    if axe: tube_([(0,min(ys),.058),(0,max(ys),.058)],.066,.085,m,n=5)
@exo("curl-disques","m-curl-disques")
class CurlDisques(CurlPupitre):
    """pupitre à disques : de chaque côté un levier articulé au coude porte ses disques"""
    OTE=("tourpile","k*.21","travers","boitier","came","cache","-.95,.90",'"axe"',"levier","s.L",'"barre"','"embout"',"pied_rond","siege(","poignee","bague","r1,h1"); CDE=0.; XL=.395
    def prises(s,m,L):
        r1,h1=.350,.0335; ca,ch,no=m["ca"],m["ch"],m["no"]; M.rond("barre",(-s.XL,-r1,h1),(s.XL,-r1,h1),.0130,ch,L,n=28)
        for k in (-1,1): M.poignee("prise",(k*.105,-r1,h1),(k*.250,-r1,h1),.0165,ca,L,12); M.rond("bague",(k*.088,-r1,h1),(k*.104,-r1,h1),.0185,no,L,n=28)
    def mat(s):
        sans(CurlPupitre,s.OTE)(s); m=mm(); no,ca,ch=m["no"],m["ca"],m["ch"]; E=s.EP; x=s.XL; siege(.0,.470,.06,m,cote=-1); chassis(m,(-.86,.34)); L=s.L=vide("levier",loc=E); s.lev=None
        for k in (-1,1):
            tube_([(k*.455,E.y,.055),(k*.455,E.y,.45),(k*.455,E.y,E.z+.035)],.050,.070,m,n=8); M.rond("axe",(k*(x-.03),E.y,E.z),(k*.490,E.y,E.z),.024,ch,n=36); M.rond("moyeu",(k*(x-.026),0,0),(k*(x+.026),0,0),.046,no,L,n=44)
            M.balaye("levier",[(k*x,0,0),(k*x,-.12,.0),(k*x,-.25,.022),(k*x,-.375,.036)],.036,.056,no,L,haut=(1,0,0),n=40,ns=26,r=.012); s.charge(m,L,k)
        tube_([(-.47,E.y,.055),(0,E.y,.055),(.47,E.y,.055)],.062,.085,m,haut=(0,0,1),n=6,bouts=ca); s.prises(m,L)
    def charge(s,m,L,k): corne((k*(s.XL+.030),-.255,.022),(k,0,0),m,L,n=1,ray=.135,L=.16)
    def place(s,d,q): s.L.rotation_euler=(D(90-mel(*s.F,q)),0,0)
@exo("triceps-disques","m-triceps-disques")
class TricepsDisques(CurlDisques):
    """extension au pupitre à disques : les coudes sur le coussin, les mains descendent, les disques montent de l'autre côté de l'axe"""
    fort=("triceps",); aide=("anconé",); F=(146,58); UA=62
    def prises(s,m,L):
        ca,ch,no=m["ca"],m["ch"],m["no"]; r=.345; M.tube("traverse_p",(-s.XL,-r,.060),(s.XL,-r,.060),.034,.034,no,L)
        for k in (-1,1): M.rond("poignee",(k*.155,-r,.058),(k*.155,-r,-.085),.0178,ca,L,n=30); M.rond("embout",(k*.155,-r,-.083),(k*.155,-r,-.098),.0200,ch,L,n=30)
    def charge(s,m,L,k): M.balaye("contre",[(k*s.XL,0,0),(k*s.XL,.12,-.02),(k*s.XL,.27,-.045)],.036,.056,m["no"],L,haut=(1,0,0),n=20,ns=24,r=.012); corne((k*(s.XL+.030),.245,-.040),(k,0,0),m,L,n=1,ray=.135,L=.16)
    def corps(s,q):
        m=lambda a,b:mel(a,b,q); d=s.assis((0,.0,.562),9,dos=(1,1,2,3,3),cou=m(-1,4),tete=m(-2,4),pied=(.25,-.36),ouvre=14,genou=(.45,-1,.3)); s.epaules(14,2); f=dire(m(*s.F)); n=X.cross(f)*-1
        for c,g in (("L",1),("R",-1)):
            G=s.EP+f*.345-n*.012+X*g*.155; A=s.r.porte("upperarm01."+c).translation; E=V((g*.205,s.EP.y,s.EP.z)); s.main(d,c,G,-n,None,E-(A+G)/2+V((0,-.02,-.05)),.0180)
        return d
@exo("presse-triceps-disques","m-presse-triceps-disques")
class PresseTricepsDisques(PresseTriceps):
    OTE=("tourpile","-.82","contrepoids","bras_cp")
    def mat(s):
        sans(PresseTriceps,s.OTE)(s); m=mm(); L=s.L; s.lev=None; M.balaye("bras_cp",[(0,0,0),(0,.20,-.01),(0,.44,-.01)],.055,.075,m["no"],L,haut=(1,0,0),n=20,ns=24,r=.014); [corne((g*.040,.400,-.010),(g,0,0),m,L,n=2,ray=.165) for g in (1,-1)]
        chassis(m,(.235,.690),w=.30); tube_([(0,.235,.058),(0,-.55,.058)],.066,.085,m,n=5); tube_([(-.30,-.55,.055),(0,-.55,.055),(.30,-.55,.055)],.062,.085,m,haut=(0,0,1),n=6,bouts=m["ca"])
    def place(s,d,q): s.L.rotation_euler=(s.angle(q),0,0)
