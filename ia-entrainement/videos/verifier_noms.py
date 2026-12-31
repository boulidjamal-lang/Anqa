# Le geste de chaque exercice dit-il la même chose que son nom anglais ? « standing » debout, « lying » couché, « one-arm » une seule main, « curl » le coude qui plie… usage : verifier_noms.py [mot…]
import os, re, sys, numpy as np
ICI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, ICI)
import exos, regles
from corps_encre import corps_mesure
c = corps_mesure(); angle = lambda a, b: float(np.degrees(np.arccos(np.clip(a @ b / max(np.linalg.norm(a) * np.linalg.norm(b), 1e-9), -1, 1))))
def mesurer(e):
    r = []
    for q in np.linspace(0, 1, 7):
        p = e["geste"](c, q); J = p.J; b = (J[8] + J[11]) / 2; d = J[1] - b; h = np.array([0., 1, 0])
        r.append(dict(buste=angle(d, h), bassin=b[1], nuque=J[1][1], tete=p.tete[1], genou=min(J[9][1], J[12][1]), genoux=[J[9][1], J[12][1]], cheville=min(J[10][1], J[13][1]), mains=[J[4], J[7]], coudes=[180 - angle(J[3] - J[2], J[4] - J[3]), 180 - angle(J[6] - J[5], J[7] - J[6])],
                      jambes=[180 - angle(J[9] - J[8], J[10] - J[9]), 180 - angle(J[12] - J[11], J[13] - J[12])], cuisses=[angle(J[9] - J[8], -d), angle(J[12] - J[11], -d)], ventre=p.dev[1], epaules=J[2][1]))
    return r
def ampl(r, f): v = [f(x) for x in r]; return max(v) - min(v)
def bouge(r, i): m = np.array([x["mains"][i] for x in r]); return float(np.linalg.norm(m.max(0) - m.min(0)))
def remarques(n, r):
    o = []; dit = lambda m: re.search(m, n) is not None; b = [x["buste"] for x in r]; d, f = r[0], r[-1]
    if dit(r"\bstanding\b") and (max(x["bassin"] for x in r) < .55 or min(b) > 70): o.append("debout ?")
    if dit(r"\b(seated|sitting)\b") and not (.0 <= min(x["bassin"] for x in r) < .85 and min(b) < 75): o.append("assis ?")
    if dit(r"\b(lying|supine|prone|floor press|bench press|skull)\b") and not dit("incline|decline|seated|standing|side|wall") and max(b) < 60: o.append("couché ?")
    if dit(r"\bsupine\b") and np.mean([x["ventre"] for x in r]) < .2: o.append("sur le dos ?")
    if dit(r"\bprone\b") and np.mean([x["ventre"] for x in r]) > -.2: o.append("sur le ventre ?")
    if dit(r"\bkneeling\b") and min(x["genou"] for x in r) > .25: o.append("à genoux ?")
    if dit(r"bent[- ]over") and max(b) < 25: o.append("penché ?")
    if dit(r"\bincline\b") and not dit("push|walk|treadmill|sit|crunch|leg|plank|raise") and not 12 < np.median(b) < 80: o.append("incliné ?")
    if dit(r"\b(one|single)[- ]arm(ed)?\b") and dit("row|press|curl|raise|pulldown|extension|fly|pushdown|kickback|snatch") and min(bouge(r, 0), bouge(r, 1)) > .15: o.append("une seule main ?")
    if dit(r"\b(one|single)[- ]leg\b") and dit("squat|deadlift|press|curl|extension|bridge|thrust") and abs(np.mean([x["genoux"][0] - x["genoux"][1] for x in r])) < .03 and ampl(r, lambda x: x["jambes"][0] - x["jambes"][1]) < 12 and np.mean([abs(x["cuisses"][0] - x["cuisses"][1]) for x in r]) < 12: o.append("une seule jambe ?")
    if dit(r"\bcurl\b") and not dit("leg|hamstring|wrist|nordic|sliding|ball|neck|jefferson|finger|toe|slider|roller|ring|trx|sissy|glute|crunch|curl up|curl-up") and max(ampl(r, lambda x: x["coudes"][i]) for i in (0, 1)) < 50: o.append("coude qui plie ?")
    if dit(r"leg curl|hamstring curl|leg extension|knee extension") and max(ampl(r, lambda x: x["jambes"][i]) for i in (0, 1)) < 40: o.append("genou qui plie ?")
    if dit(r"tricep|skull|pushdown|french press|kickback") and not dit("stretch|dip|push[- ]up|glute|leg|donkey|hip|cable kickback$|plank") and max(ampl(r, lambda x: x["coudes"][i]) for i in (0, 1)) < 45: o.append("coude qui tend ?")
    if dit(r"\bsquats?\b") and not dit("hold|calf|curl|press$|row|walk|thrust|isometric|stretch|wall sit|deadlift|jack") and ampl(r, lambda x: x["bassin"]) < .18: o.append("squat ?")
    if dit(r"deadlift|good morning|\brdl\b") and ampl(r, lambda x: x["buste"]) < 18: o.append("charnière ?")
    if dit(r"\blunges?\b") and not dit("stretch|hold|twist only") and ampl(r, lambda x: x["bassin"]) < .12: o.append("fente ?")
    if dit(r"calf raise") and max(ampl(r, lambda x: x["cheville"]), ampl(r, lambda x: x["nuque"])) < .02: o.append("mollets ?")
    if dit(r"pull[- ]?ups?\b|chin[- ]?ups?\b|pulldown|pull-down") and not dit("scapular|hold|hang|shrug|straight|stiff|band pull|assist.*knee|australian|inverted|row|pullover") and max(d["mains"][i][1] for i in (0, 1)) < d["epaules"] + .2: o.append("mains en l'air au départ ?")
    if dit(r"(overhead|shoulder|military|arnold|push|z|viking|bradford) press\b") and not dit("tricep|hold|bench|pallof") and max(max(x["mains"][i][1] for i in (0, 1)) for x in r) < max(x["epaules"] for x in r) + .25: o.append("bras au-dessus ?")
    if dit(r"\brow\b|\brows\b|rowing") and not dit("upright|machine$|ergometer") and max(ampl(r, lambda x: x["coudes"][i]) for i in (0, 1)) < 35: o.append("tirage ?")
    if dit(r"lateral raise|side raise|front raise") and max(ampl(r, lambda x: x["mains"][i][1] - x["epaules"]) for i in (0, 1)) < .2 and not dit("leg|hip|plank|knee"): o.append("bras qui montent ?")
    if dit(r"hip thrust|glute bridge|hip raise") and max(ampl(r, lambda x: x["cuisses"][i]) for i in (0, 1)) < 15 and not dit("hold|march"): o.append("hanches qui montent ?")
    if dit(r"crunch|sit[- ]?up") and not dit("reverse|bicycle|leg|knee|hold|frog|oblique|side|cable|standing|lying") and ampl(r, lambda x: x["buste"]) < 8: o.append("buste qui se relève ?")
    if dit(r"push[- ]?ups?\b") and not dit("hold|scapular|plus|wall|pike|handstand|plank|knee tuck|half") and max(ampl(r, lambda x: x["coudes"][i]) for i in (0, 1)) < 35: o.append("pompe ?")
    if dit(r"one dumbbell|goblet") and np.median([np.linalg.norm(x["mains"][0] - x["mains"][1]) for x in r]) > .28: o.append("les deux mains ensemble ?")
    if dit(r"altern") and not dit("leg|knee|toe|heel|bicycle|step|lunge|bird|dead bug|plank|climb|jump|kick|curtsy|rope|wave") and min(bouge(r, 0), bouge(r, 1)) < .1: o.append("l'un après l'autre ?")
    if dit(r"behind (the |your )?neck") and not dit("stretch") and min(max(x["mains"][i][2] - 0 for i in (0, 1)) for x in r) > .35: o.append("derrière la nuque ?")
    return o
if __name__ == "__main__":
    regles.charger(); T = regles.ligne(None); mots = [a for a in sys.argv[1:]]; k = 0
    for n, e in exos.EXOS.items():
        i = e["id"]
        if i not in T or n.startswith("essai") or (mots and not any(m in T[i][2].lower() for m in mots)): continue
        try: o = remarques(T[i][2].lower().replace("’", "'"), mesurer(e))
        except Exception as x: o = ["erreur " + repr(x)[:80]]
        if o: k += 1; print(f"{i:62.62s} {T[i][2]:58.58s} {T[i][3]:11.11s} {', '.join(o)}")
    print(k, "à regarder")
