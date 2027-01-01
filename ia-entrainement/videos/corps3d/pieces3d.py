"""Pièces des machines à leviers : cornes et disques, boudins, tôles, tubes percés, et deux leviers symétriques à l'axe de travers."""
from machines3d import *
def tourner(e,R): e.rotation_mode="QUATERNION"; e.rotation_quaternion=R.to_quaternion()
def corne(p,u,m,parent=None,n=2,L=.235,ray=.190,ep=.032):
    """corne chromée avec n disques contre son collier"""
    p,u=V(p),V(u).normalized(); M.rond("corne",p,p+u*L,.0245,m["ch"],parent,n=36,biseau=.006); M.tourne("collier",p-u*.012,p+u*.012,[(0,.032),(.004,.038),(.020,.038),(.024,.032)],m["no"],parent,40)
    for k in range(n): M.disque("disque",p+u*(.014+k*(ep+.0015)),u,ray if k<2 else ray*.72,ep,m["fo"],m["ch"],parent)
def boudin(a,b,r,m,parent=None,axe=True):
    """boudin de mousse aux bords ronds, bout chromé"""
    a,b=V(a),V(b); L=(b-a).length; u=(b-a).normalized(); M.tourne("boudin",a,b,[(0,r*.80),(.005,r*.93),(.016,r),(L-.016,r),(L-.005,r*.93),(L,r*.80)],m["cu"],parent,56)
    if axe:
        for p,d in ((a,-1),(b,1)): M.rond("bout",p,p+u*d*.005,r*.42,m["no"],parent,n=32)
def tube_(pts,l,h,m,parent=None,**k): k.setdefault("haut",(1,0,0)); return M.balaye("bati",pts,l,h,m["no"],parent,r=k.pop("r",min(l,h)*.32),n=k.pop("n",60),ns=28,**k)
def carre(a,b,l,h,m,parent=None,**k): k.setdefault("haut",(1,0,0)); return M.tube("profil",a,b,l,h,m["no"],parent,biseau=k.pop("biseau",.009),**k)
def perce(a,b,c,m,parent=None,pas=.10,faces=((1,0,0),)):
    """profil carré percé de trous ronds sur les faces données"""
    a,b=V(a),V(b); u=(b-a).normalized(); L=(b-a).length; h=V(faces[0]); M.tube("montant",a,b,c,c,m["no"],parent,biseau=.006,haut=tuple(u.cross(h)) if abs(u.dot(h))<.9 else (0,1,0))
    for f in faces:
        f=perp(f,u)
        for i in range(1,int(L/pas)):
            p=a+u*(i*pas)
            for d in (-1,1): M.tourne("trou",p+f*d*(c/2+.0002),p+f*d*(c/2+.0012),[(0,c*.17),(.001,c*.16)],m["go"],parent,20)
def patin(x,y,m,l=.085,L=.085): M.tole("semelle",M.coins([(x+a*l/2,y+b*L/2,.008) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))],.015),.016,m["ca"])
def strie(c,l,L,ep,m,R=None,parent=None,pas=.045):
    """plateforme en tôle à larmes"""
    R=R or Matrix.Identity(3); c=V(c); o=M.tole("plateforme",M.coins([c+R@V((a*l/2,b*L/2,-ep/2)) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))],.025),ep,m["an"],parent,biseau=.005); nx,ny=int(l/pas),int(L/pas)
    bm=bpy.data.meshes.new("larmes"); v=[]; f=[]
    for i in range(nx):
        for j in range(ny):
            p=V((-l/2+(i+.5)*l/nx,-L/2+(j+.5)*L/ny,.0008)); t=(1 if (i+j)%2 else -1)*.785; d=V((math.cos(t),math.sin(t),0)); e=V((-d.y,d.x,0)); k=len(v)
            if abs(p.x)>l/2-.03 and abs(p.y)>L/2-.03: continue
            v+=[c+R@q for q in (p+d*.014,p+e*.0042,p-d*.014,p-e*.0042)]; f.append((k,k+1,k+2,k+3))
    bm.from_pydata([x[:] for x in v],[],f); bm.update(); M.obj("larmes",bm,m["ca"],parent,lisse=False); return o
def planche(nom,c,l,L,ep,R,m,parent=None,rayon=.04,taille=1.): return S.coussin(nom,c,l,L,ep,R,m["cu"],parent,rayon=rayon,taille=taille)
def plan_de(u,n):
    """repère d'un coussin : x = largeur, y = le long de u, z = face avant n"""
    u=V(u).normalized(); n=perp(n,u); return Matrix((u.cross(n),u,n)).transposed()
class Deux(Assis):
    """deux leviers symétriques, dessinés dans leur position de départ : P = pivot gauche, AX = son axe, T = l'angle total (deg), G = la prise gauche, GA = son axe (index -> auriculaire)"""
    AX=(1,0,0); GA=(1,0,0); RP=.0182; HP=.28; lev=None
    def ax(s,g): return V((s.AX[0],g*s.AX[1],g*s.AX[2])).normalized()
    def pv(s,g): return V((g*s.P[0],s.P[1],s.P[2]))
    def Ro(s,g,q): return Matrix.Rotation(D(s.T)*q,3,s.ax(g))
    def prise(s,g,q): R=s.Ro(g,q); p=s.pv(g); return p+R@(V((g*s.G[0],s.G[1],s.G[2]))-p),R@V((g*s.GA[0],s.GA[1],s.GA[2]))
    def leviers(s):
        s.LV={g:vide("levier",loc=s.pv(g)) for g in (1,-1)}
        for g in (1,-1): yield g,s.LV[g],(lambda x,y,z,g=g: V((g*(x-s.P[0]),y-s.P[1],z-s.P[2])))
    def place(s,d,q):
        for g,L in s.LV.items(): tourner(L,s.Ro(g,q))
        if s.lev: S.monte(s.lev,s.HP*q)
    def mains_(s,d,q,pole):
        for c,g in (("L",1),("R",-1)): G,a=s.prise(g,q); s.main(d,c,G,a,None,(g*pole[0],pole[1],pole[2]),s.RP)
        return d
