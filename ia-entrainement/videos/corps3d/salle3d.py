"""Pièces communes des machines à pile de poids : colonne en arche, pile, câbles, assise, dossier."""
import math, bpy
from mathutils import Vector as V, Matrix
import mat3d as M
def mats():
    return dict(no=M.mat("noir",(.030,.031,.034),.36),ca=M.mat("caoutchouc",(.014,.014,.016),.72),ch=M.mat("chrome",(.70,.71,.73),.16,1.),fo=M.mat("fonte",(.032,.033,.037),.46),cu=M.mat("coussin",(.050,.051,.056),.62),pa=M.mat("panneau",(.155,.157,.165),.42),ja=M.mat("reglage",(.83,.48,.03),.35),an=M.mat("plateforme",(.040,.041,.045),.50))
def coussin(nom,centre,l,L,ep,R,m,parent=None,rayon=.05,taille=1.):
    """coussin aux coins ronds : l x L dans le plan (x,y) de R, épaisseur ep selon z"""
    c=V(centre); P=[c+R@V((a*l/2*(1. if b<0 else taille),b*L/2,0)) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))]; return M.tole(nom,M.coins(P,rayon,8),ep,m,parent,biseau=ep*.30)
def colonne(y,h=1.52,x=0,larg=.50,plaques=17,choisies=8,vers=1):
    """colonne en arche (pieds à x±larg/2), panneaux, pile ; rend l'objet qui monte avec la charge"""
    m=mats(); r=larg/2; z=h-r*.92; P=[(x-r,y,.03),(x-r,y,z*.5),(x-r,y,z)]+[(x-r*math.cos(a),y,z+r*.92*math.sin(a)) for a in [math.pi*k/8 for k in range(1,8)]]+[(x+r,y,z),(x+r,y,z*.5),(x+r,y,.03)]
    M.balaye("arche",P,.058,.100,m["no"],haut=(0,1,0),n=90,bouts=None)
    for s in (-1,1): M.tole("semelle",M.coins([(x+s*r+a*.045,y+b*.075,.010) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))],.015),.020,m["ca"])
    M.tube("traverse_bas",(x-r+.03,y,.10),(x+r-.03,y,.10),.07,.05,m["no"]); C=[(x-r+.03,y,z)]+[(x-(r-.03)*math.cos(a),y,z+(r*.92-.03)*math.sin(a)) for a in [math.pi*k/14 for k in range(1,14)]]+[(x+r-.03,y,z)]
    M.tole("capot",C+[(x+r-.03,y,z-.05),(x-r+.03,y,z-.05)],.085,m["no"],biseau=.010); M.tole("panneau",M.coins([(x-r*.66,y-vers*.062,.16),(x+r*.66,y-vers*.062,.16),(x+r*.66,y-vers*.062,z-.03),(x-r*.66,y-vers*.062,z-.03)],.04),.006,m["pa"])
    for s in (-1,1): M.rond("guide",(x+s*.085,y,.11),(x+s*.085,y,z-.03),.0085,m["ch"],n=20)
    lev=bpy.data.objects.new("charge",None); bpy.context.scene.collection.objects.link(lev); e=.0275
    for i in range(plaques):
        zz=.15+i*e; M.tube("plaque",(x,y,zz+.0015),(x,y,zz+e-.0015),.30,.095,m["fo"],lev if i>=plaques-choisies else None,biseau=.003,haut=(0,1,0))
    zh=.15+plaques*e; M.rond("tige",(x,y,.15+(plaques-choisies)*e),(x,y,zh+.075),.011,m["ch"],lev,n=20); cab=M.rond("cable",(x,y,0),(x,y,1),.0032,m["ca"],n=10,biseau=0); lev["bas"],lev["haut"]=zh+.07,z+.02; bpy.context.scene["cable"]=cab.name; M.rond("goupille",(x+.0,y+vers*.050,.15+(plaques-choisies+.5)*e),(x+.0,y+vers*.085,.15+(plaques-choisies+.5)*e),.012,m["ja"],lev,n=20)
    M.tourne("poulie",(x-.014,y,z+.03),(x+.014,y,z+.03),[(0,.058),(.006,.060),(.014,.050),(.022,.060),(.028,.058)],m["ca"],n=40); return lev
def molette(p,u,m,r=.020):
    p,u=V(p),V(u).normalized(); M.rond("tigemol",p,p+u*.035,.008,m["ch"],n=16); M.tourne("molette",p+u*.030,p+u*.058,[(0,r*.7),(.006,r),(.022,r),(.028,r*.75)],m["ja"],n=28)

def monte(lev,h):
    """la charge monte de h, le câble se raccourcit d'autant"""
    lev.location=(0,0,h); c=bpy.data.objects[bpy.context.scene["cable"]]; b=lev["bas"]+h; c.scale=(1,1,lev["haut"]-b); c.location=(0,0,b)
