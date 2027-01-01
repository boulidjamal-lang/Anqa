import re,glob
T="\n".join(open(f).read() for f in ["exos3d.py","machines3d.py"]+sorted(set(glob.glob("*3d.py"))-{"exos3d.py","machines3d.py"}))
def noms(l): return l or re.findall(r'^@exo\("([^"]+)"',T,re.M)
def ident(n):
    m=re.search(rf'^@exo\("{re.escape(n)}","([^"]*)"',T,re.M)
    if m: return m[1]
