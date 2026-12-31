"""Rowing assis divergent (pile de poids) : deux bras indépendants qui pivotent au sol autour d'axes de travers ; les mains s'écartent en tirant."""
import math, bpy
from mathutils import Vector as V, Matrix
import mat3d as M, salle3d as S
B=math.radians(15.5); PX,PY,PZ=.300,-.370,.105; T0,T1=math.radians(-16.5),math.radians(19.5); RAY=.850; HX=.215
YT=-1.06
def axe(s): return V((-math.cos(B),s*math.sin(B),0))
def bras_pt(s,q,p):
    """point p du bras (repère au repos : pivot à l'origine, bras vertical) -> monde"""
    return V((s*PX,PY,PZ))+Matrix.Rotation(T0+(T1-T0)*q,3,axe(s))@V(p)
def G0(s): return V((s*(HX-PX)+s*RAY*0,-.045,RAY))
def machine():
    m=S.mats(); no,ca,ch=m["no"],m["ca"],m["ch"]; O={"charge":S.colonne(YT)}
    M.balaye("base",[(0,.155,.062),(0,-.45,.062),(0,YT+.03,.062)],.062,.100,no,haut=(1,0,0),n=12)
    M.tube("pied_siege",(0,.165,.012),(0,.165,.415),.062,.105,no,haut=(0,1,0),biseau=.012); M.tole("semelle",M.coins([(a*.085,.165+b*.075,.010) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))],.02),.020,ca); M.rond("tube_siege",(0,.165,.40),(0,.165,.455),.026,ch); S.molette((.031,.165,.37),(1,0,0),m)
    S.coussin("assise",(0,.120,.475),.335,.430,.058,Matrix.Identity(3),m["cu"],rayon=.075,taille=.86); M.tole("sous_assise",[(-.12,-.05,.442),(.12,-.05,.442),(.12,.29,.442),(-.12,.29,.442)],.010,no)
    # colonne centrale cintrée et support de poitrine
    M.balaye("colonne",[(0,-.470,.10),(0,-.520,.40),(0,-.610,.72),(0,-.690,.915)],.062,.095,no,haut=(1,0,0)); M.balaye("poutre",[(0,-.270,.945),(0,-.60,.945),(0,YT+.03,.935)],.055,.075,no,haut=(0,0,1),n=10); M.tube("fourreau",(0,-.300,.945),(0,-.225,.945),.062,.082,no,biseau=.008); M.tube("coulisse",(0,-.235,.945),(0,-.165,.945),.038,.050,ch); S.molette((0,-.262,.985),(0,0,1),m)
    R=Matrix(((1,0,0),(0,0,-1),(0,1,0))); c=[]; n=40
    for i in range(n):   # coussin de poitrine : bas large et rond, haut étroit
        a=2*math.pi*i/n; z=math.sin(a)*.165; w=.105 if z<-.02 else .105-.040*min(1,(z+.02)/.09); c.append((math.cos(a)*w if abs(z)<.10 or z<0 else math.cos(a)*w*1.02,-.142,.915+z))
    M.tole("poitrine",c,.058,m["cu"],biseau=.017); M.tole("dos_poitrine",[(-.05,-.174,.86),(.05,-.174,.86),(.05,-.174,1.0),(-.05,-.174,1.0)],.008,no)
    # repose-pieds
    for s in (-1,1): M.balaye("repose",[(s*.115,-.905,.235),(s*.175,-.905,.235),(s*.235,-.905,.235)],.010,.135,m["an"],haut=(0,.75,.66),n=8); M.tube("equerre",(s*.17,-.915,.225),(s*.17,YT+.02,.13),.040,.030,no)
    # axe au sol et bras
    for s in (-1,1):
        M.balaye("traverse",[(0,PY+.02,PZ-.030),(s*.16,PY+.012,PZ-.022),(s*(PX-.035),PY-s*0+.0,PZ)],.060,.060,no,n=12); u=axe(s)*(-s); P=V((s*PX,PY,PZ)); M.rond("axe",P-u*.045,P+u*.050,.033,no,n=40); M.rond("axe_ch",P+u*.050,P+u*.056,.030,ch,n=40); M.boulon("axe_vis",P+u*.056,u,.010,ch)
        lev=bpy.data.objects.new(f"bras{s}",None); bpy.context.scene.collection.objects.link(lev); lev.location=P; O[s]=lev; g=G0(s)
        M.balaye("bras",[(s*.0,0,.02),(s*.012,-.018,.30),(s*.030,-.050,.62),(s*.040,-.072,.80),(s*.022,-.066,.905),(s*-.030,-.020,.938),(s*(HX-PX)*.80,.030,.940)],.046,.046,no,lev,n=60); 
        a,b=g+V((0,-.014,.070)),g+V((0,.014,-.070)); t=g+V((0,-.020,.098)); M.rond("raccord",(s*(HX-PX)*.80,.030,.940),t,.0155,no,lev,n=28); M.rond("tige",t,b,.0130,ch,lev,n=28); M.poignee("grip",a,b,.0170,ca,lev,14); M.rond("embout",b,b+(b-a).normalized()*.016,.0195,ch,lev,n=32)
        a=V((s*(HX-PX)*.80,.028,.940)); b=a+V((s*-.004,.02,0)); c0=V((s*(HX-PX)*.80+s*.02,.034,.944)); M.poignee("grip2",c0+V((s*.02,0,0)),c0+V((s*.135,.012,.006)),.0165,ca,lev,12); M.rond("embout2",c0+V((s*.135,.012,.006)),c0+V((s*.150,.0135,.007)),.019,ch,lev,n=32)
    return O
def place(O,q):
    for s in (-1,1): O[s].rotation_mode="QUATERNION"; O[s].rotation_quaternion=Matrix.Rotation(T0+(T1-T0)*q,3,axe(s)).to_quaternion()
    S.monte(O["charge"],.30*q)
def corps(r,q):
    m=lambda a,b:a+(b-a)*q; D=math.radians; r.neuf(); H=(0,.105,.600)
    r.tronc(H,D(m(8,8)),dos=[D(x) for x in (m(0,0),m(0,-1),m(1,-1),m(2,-2),m(3,-2))],cou=D(m(-6,-2)),tete=D(m(-4,-2)))
    for c in "LR": r.epaule(c,avant=D(m(20,-24)),haut=D(m(1,-6)))
    dep={}
    for c,g in (("L",1),("R",-1)):
        dep["g"+c]=r.jambe(c,(g*.165,-.485,.078),Matrix.Rotation(D(g*7),3,"Z"),(g*.18,-1,.5))
        R=Matrix.Rotation(T0+(T1-T0)*q,3,axe(g)); G=bras_pt(g,q,G0(g)); a=R@V((0,.028,-.140)); A=r.porte("upperarm01."+c).translation; vers=G-A; pole=(g*m(.50,.62),m(.8,1),m(-.65,-.55))
        for k in range(4): E,W,e=r.bras(c,G,a,vers,pole,r=.0182); vers=(W-E).normalized()
        dep["b"+c]=(E,W,e)
    return dep
