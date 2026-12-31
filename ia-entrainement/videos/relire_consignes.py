# Toutes les consignes écrites, rangées par phrase : chaque phrase de position, de matériel ou de mains, et tous les exercices qui la reçoivent. Une phrase fausse saute aux yeux. usage : relire_consignes.py position|materiel|mains [motif]
import sys, os, re, collections; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import regles, consignes_ia as c; from multiprocessing import Pool
B = regles.ligne(None); TOUJOURS = "The equipment is complete, solid, drawn in the same ink style, and stays in contact with him."
def un(i):
    try: t = c.consigne(i)
    except Exception as x: return i, ["PLANTE " + repr(x)[:90]] * 3
    P = re.split(r"(?<=\.) ", t); pos = next((x for x in P if x.startswith("He is ")), ""); m = " ".join(x for x in P if x.startswith("He uses ")); return i, [pos, m, t.split(m or pos, 1)[-1].split("Movement")[0].split("Anatomically")[0].replace(TOUJOURS, "").strip()]
if __name__ == "__main__":
    j = ("position", "materiel", "mains").index(sys.argv[1]); M = re.compile(sys.argv[2] if len(sys.argv) > 2 else "."); g = collections.defaultdict(list)
    with Pool(4) as p: [g[v[j]].append(B[i][2].strip()) for i, v in p.map(un, [i for i, l in sorted(B.items()) if M.search(l[2].lower())], 16)]
    for k, v in sorted(g.items(), key=lambda x: -len(x[1])): print(k or "(rien)"); print(f"   ({len(v)})", " | ".join(sorted(v)))
