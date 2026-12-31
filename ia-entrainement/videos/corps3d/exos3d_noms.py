import re
def noms(l): return l or [m for f in ("exos3d.py","machines3d.py") for m in re.findall(r'^@exo\("([^"]+)"',open(f).read(),re.M)]
def ident(n):
    for f in ("exos3d.py","machines3d.py"):
        m=re.search(rf'^@exo\("{re.escape(n)}","([^"]*)"',open(f).read(),re.M)
        if m: return m[1]
