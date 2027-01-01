"""lit revue/*.json : ce qui s'étire, se tasse ou grossit trop, muscle par muscle"""
import json,sys,glob,os
R=sorted(glob.glob("revue/*.json")) if len(sys.argv)<2 else [f"revue/{n}.json" for n in sys.argv[1:]]
for f in R:
    J=json.load(open(f)); n=os.path.basename(f)[:-5]; o=[]
    for m in J[0]:
        for c in "LR":
            l=[p[m]["long"+c] for p in J]; a=[p[m].get("aire"+c,1) for p in J]; e=[x/max(y,1e-3) for x,y in zip(a,l)]      # largeur = aire / longueur
            if max(l)>1.45 or min(l)<.62 or max(a)>1.40 or min(a)<.60 or max(e)>1.35 or min(e)<.70: o.append((max(max(l)/1.45,.62/max(min(l),.01),max(a)/1.4,.6/max(min(a),.01),max(e)/1.35,.7/max(min(e),.01)),f"{m}.{c} long {min(l):.2f}-{max(l):.2f} aire {min(a):.2f}-{max(a):.2f} large {min(e):.2f}-{max(e):.2f}"))
    o.sort(reverse=True); vus=set(); t=[]
    for k,s in o:
        b=s.split(".")[0]
        if b in vus: continue
        vus.add(b); t.append(s)
    print(f"== {n} : {len(vus)} muscles à voir"); [print("  ",s) for s in t[:9]]
