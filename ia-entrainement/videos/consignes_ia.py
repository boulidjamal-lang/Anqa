# La consigne écrite donnée au modèle pour chaque exercice, en anglais (sa langue) : ce que le croquis montre, dit en mots précis. Tout est mesuré sur le geste
# (exos.py, familles*.py) : la position, la prise, la largeur des mains, les angles du début et de la fin, ce que la main tient. usage : consignes_ia.py [id]…
import sys, math, re, numpy as np
import regles, exos as X, materiel as mt, muscles_croquis as mc, consignes_precises as cp; from exos import HAUT, AVANT, GA, D, G, unit; from familles import _corps, MUSCLES as MUSCLES_BIB
MUSCLE = dict(chest="chest", deltoids="shoulders", triceps="triceps", biceps="biceps", forearm="forearms", trapezius="trapezius", abs="abs", quadriceps="thighs", hamstring="hamstrings", gluteal="glutes", calves="calves", adductors="inner thighs", obliques="obliques", tibialis="shins", omoplate="shoulder blades")
MUSCLE["upper-back"] = "back"; MUSCLE["lower-back"] = "lower back"
# ce que la mesure des coudes, des genoux et des hanches ne dit pas : le mouvement en une phrase
GESTES = [(re.compile(m), t) for m, t in (
    (r"hip abduction|side leg lift|lateral leg raise|clamshell", "one leg lifts out to the side, the rest of his body still"), (r"hip adduction", "one straight leg crosses in front of the other, the rest of his body still"),
    (r"(cable|standing|band|machine).*(hip extension|glute kickback|kickback glute)|donkey kick|glute kickback", "one leg pushes back behind him, the rest of his body still"), (r"shrug(?!.*(inverted|dip))", "his shoulders rise straight up toward his ears, his arms stay long"),
    (r"wrist (curl|flexion)|wrist dumbbell|forearm curl|finger curl", "only his hands move, bending at the wrist, his forearms stay still"), (r"external rotation|internal rotation", "his forearm swings around his elbow, the elbow stays against his side"),
    (r"woodchop|russian twist|landmine twist|trunk rotation|cable twist|torso rotation", "his torso turns from one side to the other, his hips stay still"), (r"side bend", "his torso bends to the side and comes back up"), (r"neck", "only his head and neck move"))]
def angle(a, b, c): u, v = unit(a - b), unit(c - b); return math.degrees(math.acos(max(-1., min(1., float(u @ v)))))
def coudes(p): return [angle(p.J[2 + 3 * i], p.J[3 + 3 * i], p.J[4 + 3 * i]) for i in (D, G)]
def genoux(p): return [angle(p.J[8 + 3 * i], p.J[9 + 3 * i], p.J[10 + 3 * i]) for i in (D, G)]
def hanches(p): return [angle(p.J[1], (p.J[8] + p.J[11]) / 2, p.J[9 + 3 * i]) for i in (D, G)]
def appuis(p, r):
    """Où sont les coussins : sous les fesses, dans le dos, contre la poitrine."""
    h = (p.J[8] + p.J[11]) / 2; m = p.J[1] * .55 + h * .45; R = set()
    for c, axes, dim in r.coussins:
        k = min(dim); v = c - m; e = float(v @ p.dev); cote = float(np.linalg.norm(v - e * p.dev))
        if min(dim[0], dim[1]) > .08 and cote < .34 and -.26 < e < -.06: R.add("dos")
        if cote < .28 and .06 < e < .26: R.add("poitrine")
        if -.26 < c[1] - h[1] < -.05 and math.hypot(c[0] - h[0], c[2] - h[2]) < .30 and abs(axes[2][1]) > .8: R.add("siege")
    return R
# les positions que la mesure dit mal : le premier motif qui convient au nom complète « He is … »
POSTURES = [(re.compile(m), t) for m, t in (
    (r"^assisted machine dips", "holding himself up on two handles with straight arms, both knees on the padded lever of the machine"),
    (r"^l-sit$", "holding himself up on his two straight arms, torso upright, both legs stretched out horizontally in front of him"),
    (r"^(chest |weighted |straight bar |ring |planche )?dips$|korean dip|dip shrugs|inverted shrug|ring support|band-assisted dip|on dip bars", "holding himself up on his two straight arms, torso upright, both feet off the floor"),
    (r"captain", "holding himself up on his forearms on two padded arm rests, his back against a pad, both legs hanging"),
    (r"bench dip|chair dip", "in front of a flat bench, both hands on its edge behind him, hips off the bench, legs stretched forward"),
    (r"one-arm pull-up", "hanging from one hand, feet off the floor"), (r"rope climb", "climbing a thick vertical rope, both hands and both feet gripping it"),
    (r"front lever", "hanging from a high bar by his hands, his whole body held horizontal, face up"), (r"back lever", "hanging from a high bar by his hands, his whole body held horizontal, face down"), (r"^flag$", "holding a vertical pole with both hands, his whole body held horizontal to the side"),
    (r"dragon flag", "lying on a bench on his upper back only, body straight and lifted, both hands gripping the bench behind his head"),
    (r"bulgarian (squat|jump)", "standing on his front foot, the top of his rear foot resting on a flat bench behind him"),
    (r"kneeling hip thrust", "kneeling on the floor, torso upright"), (r"machine hip thrust", "sitting back against the padded backrest of the machine, feet on the platform"),
    (r"hip thrust|glute bridge on bench", "facing up, his upper back resting on the edge of a flat bench, knees bent, feet flat on the floor"),
    (r"australian pull-up|inverted row|suspension row", "facing up, hanging from his two hands with his body straight, heels on the floor"), (r"trx biceps|ring face pull|suspension face pull", "leaning back with his body in one straight line, heels on the floor, held by his two hands"),
    (r"crab pose", "facing up on his two hands and two feet, knees bent, hips lifted"), (r"reverse plank", "facing up, supported on his two hands behind him and his heels"),
    (r"glute-ham", "face down on a glute-ham bench, thighs on the rounded pad, feet locked behind him, body straight"), (r"ghd", "sitting on a glute-ham bench, thighs on the rounded pad, feet locked"),
    (r"^(band |dumbbell |prone )?lying leg curl|single-leg lying curl", "lying face down on a padded bench"), (r"seal row", "lying face down on a high flat bench, both arms hanging down"),
    (r"seated rear lateral|seated bent over", "sitting on the edge of a flat bench, bent forward, his chest close to his thighs"),
    (r"stability ball crunch", "lying back on a large exercise ball, feet flat on the floor"), (r"swiss ball plank", "face down, his forearms on a large exercise ball, his toes on the floor, body in one straight line"),
    (r"ring tuck planche", "balancing on two rings on his straight arms, knees tucked to his chest, feet off the floor"), (r"^(elbow lever|frog planche|full planche|full planche push-up|straddle planche|planche push-up)$", "balancing on his two hands, face down, both feet off the floor"),
    (r"supported headstand", "upside down, his head and forearms on the floor, legs straight up"), (r"shoulderstand", "upside down on his shoulders, his hands supporting his back, legs straight up"), (r"handstand", "upside down in a handstand, arms straight, legs straight up"),
    (r"pike push-up|^downward dog|modified hindu|sun salutation", "bent over with his hands and feet on the ground, hips high, body in an upside-down V"), (r"wall push-up|wall calf", "leaning forward against a wall, both hands flat on it, body straight"),
    (r"suspension (chest|triceps)", "leaning forward with his body in one straight line, toes on the floor, held by his two hands in the straps"), (r"^(knee |kneeling .*)push-up|^knee .*push-up", "face down on his hands and knees, body straight from his knees to his head"),
    (r"^(deep push up|push-up) on parallel|^incline (close grip )?push-up|^ring push-up", "face down in a push-up position, his hands raised off the floor, body in one straight line"),
    (r"^superman$|swimming|swimmer|^prone (lat|shoulder|t |w |y )|hand-release|reverse snow angel", "lying face down on the floor"), (r"upward dog", "face down, hips and legs on the floor, chest lifted on his straight arms"),
    (r"pigeon pose", "on the floor, one leg folded in front of him, the other stretched out behind him"), (r"lizard pose|world.s greatest", "in a long low lunge, both hands on the floor"),
    (r"^side plank|copenhagen", "on his side, supported on one arm, body in one straight line"), (r"45-degree side bend", "sideways on a 45-degree bench, one hip against the pad, feet locked"),
    (r"dumbbell bird dog", "on a flat bench on one hand and one knee, back flat"), (r"^dumbbell bent over row$|seated kickback|one[- ]arm (bent over )?dumbbell (bent over )?row|scapula row|single[- ]arm dumbbell row", "bent forward, one hand and one knee on a flat bench, back flat"), (r"one-arm low cable seated row", "bent forward over an inclined bench, one knee on its seat, his free arm resting on top of the backrest"),
    (r"^decline (barbell|dumbbell|smith|cable|bench|crunch|sit)|weighted decline|incline twisting sit up", "lying on his back on a declined bench, his head lower than his hips, feet locked"), (r"decline.*push-up", "face down, his hands on the floor and his feet raised on a bench, body in one straight line"),
    (r"wall sit", "sitting against a wall without a seat, his back flat on it, thighs horizontal"), (r"figure 4 stretch on chair", "sitting on a chair, one ankle resting on the other knee"), (r"band pulldown behind neck", "kneeling on one knee, torso upright"),
    (r"^bulgarian bag", "standing, torso upright"), (r"glutes roll|roll calves", "sitting on the floor over a foam roller, both hands behind him"), (r"assault|recumbent|stationary bike|cycling", "sitting on the seat of the bike"),
    (r"^(power )?snatch( pull)?$|atlas stone", "squatting low over the weight on the floor, back straight, torso leaning forward"), (r"ring pike|suspension v-up", "face down, supported on his hands, both feet in the straps, body in one straight line"), (r"(ring|suspension) leg curl", "lying on his back on the floor, hips lifted, both heels in the straps"))]
def position(p, A=frozenset(), nom=""):
    t = cp.dit(cp.POSES, nom) or next((t for m, t in POSTURES if m.search(nom)), None)
    if t: return t
    h = (p.J[8] + p.J[11]) / 2; ge = min(p.J[9][1], p.J[12][1]); ch = min(p.J[10][1], p.J[13][1]); main = min(p.J[4][1], p.J[7][1]); tete = p.J[0][1]; v = float(p.dev[1]); d = float(p.dos[1]); pen = math.degrees(math.acos(max(-1., min(1., d)))) * (1 if p.dos @ AVANT > 0 else -1); a5 = lambda x: round(abs(x) / 5) * 5; genou = min(genoux(p)); assise = "on a padded seat" if "siege" in A else ""
    if abs(float(p.lat[1])) > .70: return "lying on his side " + ("on the floor" if h[1] < .32 else "on a bench")
    if main > tete + .10 and ch > .16 and d > .5 and "siege" not in A: return "hanging from his hands, feet off the floor"
    if v > .70: return "lying on his back on the floor" if h[1] < .32 else "lying on his back on a flat bench" if d < .30 else f"leaning back on an inclined bench, his back flat against the pad"
    if v < -.70 and d < .45 and h[1] < .75 and main < .25: return f"face down, supported on his {'forearms' if max(p.J[3][1], p.J[6][1]) < .14 else 'hands'} and his toes, body in one straight line" if ge > .12 else "on his hands and knees"
    if "poitrine" in A and pen > 24: return "face down on an inclined bench, chest against the pad, legs straight behind him" if genou > 140 else "straddling an inclined bench, his chest against its pad, knees bent, one foot on the floor on each side of the bench"
    if v < -.70 and abs(d) < .20 and h[1] > .45 and ch > .30: return "lying face down on a flat bench"
    if ge < .14 and h[1] > .30: return ("kneeling on one knee, the other foot flat on the floor in front of him" if max(p.J[9][1], p.J[12][1]) > .30 else "kneeling on the floor") + (f", torso leaning forward about {a5(pen)} degrees" if pen > 14 else ", torso upright")
    if h[1] < .22: s = "sitting on the floor"
    elif "siege" in A or h[1] < .72 and genou < 135 and h[1] > .30 and min(hanches(p)) < 130 and (ch < .30 or "dos" in A): s = "sitting " + (assise or "on a bench" if "dos" not in A or "siege" in A else "back against a padded backrest")
    else:      # comment ses pieds sont posés : sur une marche, l'un loin devant l'autre, très écartés
        e = p.J[10] - p.J[13]; s = "standing"; marche = "with the balls of his feet on the edge of a low step, heels low, " if .10 < ch < .30 and d > .8 and max(p.J[18][1], p.J[19][1]) - ch > .02 else ""
        if d > .5: s += " in a split stance, one foot far ahead of the other," if abs(float(e @ AVANT)) > .45 and abs(float(e[1])) < .16 else " with his feet very wide apart," if abs(float(e @ GA)) > .75 else ""
        if marche: s += " " + marche[:-1]
    if "siege" not in A and s == "sitting on a bench": return f"squatting low, both feet flat on the floor, back straight" + (f", torso leaning forward about {a5(pen)} degrees" if pen > 14 else "")
    if "dos" in A and s.startswith("sitting on"): s += ", his back against the backrest"
    if "poitrine" in A: s += ", his chest against a pad"
    if s.startswith("standing") and d < .80 and pen > 0: return f"{s.rstrip(',')}, bent forward at the hips, back straight and flat, about {a5(pen)} degrees from vertical"
    s = s.rstrip(","); return s + (f", torso leaning forward about {a5(pen)} degrees" if pen > 14 else f", torso leaning back about {a5(pen)} degrees" if pen < -14 else ", torso upright")
def ou(p, i):
    """Où est cette main, dite par rapport au corps."""
    v = p.prise[i][0] - p.J[1]; h, f, c = float(v @ p.dos), float(v @ p.dev), abs(float(v @ p.lat)); droit = coudes(p)[i] > 150
    if h > .30: return "stretched out above his head" if droit else "above his head"
    if h > .02: return "straight up and out to the side, higher than the shoulder" if c > .50 else "behind his head" if f < -.03 else "beside his head" if f < .24 else "in front of his face"
    if h > -.24:
        if c > .52 and f < .35: return "straight out to the side at shoulder height" if droit else "out to the side at shoulder height"
        if f > .42: return "straight in front of his chest, arm extended" if droit else "in front of his chest"
        return "close to his shoulder" if c > .24 or h > -.10 else "against his chest"
    if h > -.46: return "at his waist" if f < .34 else "in front of his belly"
    if f > .42: return "in front of his knees"
    return "beside his thigh" if c > .22 and f < .14 else "in front of his thighs" if f >= .02 else "behind his hips"
def prise(p):
    """Où pointent les pouces : l'un vers l'autre (pronation), vers le dehors (supination), vers le haut ou l'avant (neutre)."""
    s = [float(p.prise[D][1] @ GA), float(-p.prise[G][1] @ GA)]; m = sum(s) / 2
    return "overhand grip, thumbs pointing toward each other" if m > .55 else "underhand grip, thumbs pointing outward" if m < -.55 else "neutral grip, palms facing each other"
def libres(p, so=(False, False)):
    """Des mains qui ne tiennent rien et ne s'appuient sur rien : où elles sont."""
    x = [float((p.prise[i][0] - p.J[1]) @ p.lat) for i in (D, G)]; o = [ou(p, i) for i in (D, G)]; h = [float((p.prise[i][0] - p.J[1]) @ p.dos) for i in (D, G)]
    if x[D] > .02 and x[G] < -.02 and min(h) > -.40 and max(h) < .05: return "His arms are crossed over his chest."
    if o[D] != o[G]: return ""
    return "His open hands rest on his hips." if o[D] == "at his waist" and min(abs(z) for z in x) > .13 else f"His empty hands are {'open and relaxed, ' if so[D] and so[G] else ''}{o[D]}."
def monte(p0, p1):
    """Les talons montent, les orteils restent en place."""
    return any(float(((p1.J[10 + 3 * i] - p1.J[o]) - (p0.J[10 + 3 * i] - p0.J[o]))[1]) > .045 and np.linalg.norm(p1.J[o] - p0.J[o]) < .05 for i, o in ((D, 19), (G, 18)))
def tenu(e, p, q=0.):
    r = mt.Releve(); E = {"pres": 0}; e["mat"](r, r, r, p, q, E); R = []
    for i in (D, G):
        g, l, a, n = p.prise[i]; b = None
        for (P, Q, ray) in r.tubes:
            L = float(np.linalg.norm(Q - P))
            if ray > .031 or L < .04: continue
            w = (Q - P) / L; z = min(L, max(0., float((g - P) @ w))); d = float(np.linalg.norm(g - P - w * z))
            if d < .032 and abs(float(w @ l)) > .75 and (b is None or d < b[0]): b = (d, L)
        R.append(b)
    return R
OUTIL = dict(barre="the steel bar", haltere="the dumbbell handle", poulie="the handle", machine="the machine handle", kettlebell="the kettlebell handle", elastique="the band", autre="the handle", poids_corps="the bar")
MACHINES = [      # les machines des salles, pièce par pièce
 (r"smith", "a Smith machine: a loaded barbell with large round dark plates, sliding on two vertical steel guide rods between two tall steel uprights"),
 (r"hip thrust|glute drive", "a hip thrust machine: a padded backrest that tilts back, a thick padded roller across his hips carried by two steel lever arms with round dark plates, and a sloped foot platform"),
 (r"horizontal leg press", "a horizontal leg press: a padded seat with a backrest sliding on two steel rails, side handles, and a fixed vertical foot platform"),
 (r"vertical leg press", "a vertical leg press: a flat foot platform with round dark plates sliding up and down between two vertical steel rails above him"),
 (r"calf (leg )?press", "a 45-degree leg press used for calves: a reclined padded seat, two inclined steel rails, and a sled with a flat foot platform and round dark plates, only the balls of his feet on the lower edge"),
 (r"leg press", "a 45-degree leg press: a reclined padded seat with side handles, two inclined steel rails, and a sled with a large flat foot platform and round dark plates on both sides"),
 (r"hack squat machine calf", "a hack squat machine used for calves: a padded back carriage with two shoulder pads sliding on two inclined steel rails, round dark plates on both sides, the balls of his feet on the edge of the platform"),
 (r"hack squat", "a hack squat machine: a padded back carriage with two shoulder pads and handles, sliding on two inclined steel rails, round dark plates on both sides, and a wide foot platform"),
 (r"belt squat", "a belt squat machine: a steel platform, two uprights with handles, and a loaded lever arm between his feet linked to a belt around his hips"),
 (r"leg extension|single-leg extension", "a leg extension machine: a padded seat with a backrest and side handles, a padded roller in front of his ankles on a pivoting steel lever, and a weight stack"),
 (r"lying.*curl", "a lying leg curl machine: a flat padded bench with handles, a padded roller behind his ankles on a pivoting steel lever, and a weight stack"),
 (r"standing.*(leg )?curl", "a standing leg curl machine: a padded support in front of his thighs, a padded roller behind one ankle on a pivoting steel lever, and a weight stack"),
 (r"seated.*(leg )?curl", "a seated leg curl machine: a padded seat with a backrest, a padded roller under his ankles on a pivoting steel lever, and a weight stack"),
 (r"abduct", "a hip abduction machine: a padded seat with a backrest, two padded arms on the outside of his knees, and a weight stack"),
 (r"adduct", "a hip adduction machine: a padded seat with a backrest, two padded arms on the inside of his knees, and a weight stack"),
 (r"rotary calf", "a seated calf machine: an upright padded seat with a backrest and side handles, a pivoting foot pedal under the balls of his feet, his legs straight, and a weight stack"),
 (r"seated.*calf", "a seated calf raise machine: a seat, a thick pad resting on his knees carried by a loaded steel lever, and a low step under the balls of his feet"),
 (r"donkey calf", "a donkey calf raise machine: a pad on his lower back carried by a steel lever, forearms on a support, and a step under the balls of his feet"),
 (r"calf", "a standing calf raise machine: two shoulder pads on steel lever arms, a tall frame with a weight stack, and a step under the balls of his feet"),
 (r"pec deck", "a pec deck machine: a padded seat with a backrest, two steel arms swinging from an overhead axis, each with a vertical pad pressed by his forearm and a handle, and a weight stack behind"),
 (r"revers.*fl|rear delt", "a reverse fly machine: a padded seat, a pad against his chest, two steel arms swinging from an overhead axis with vertical handles, and a weight stack"),
 (r"butterfly|chest fly", "a chest fly machine: a padded seat with a backrest, two steel arms swinging from an overhead axis with vertical handles, and a weight stack behind"),
 (r"lateral raise", "a lateral raise machine: a padded seat, two steel arms with pads against the outside of his forearms, turning around his shoulders, and a weight stack"),
 (r"shoulder press", "a shoulder press machine: a padded seat with a high backrest, and two steel press arms with handles beside his shoulders"),
 (r"chest press|strength press", "a chest press machine: a padded seat with a backrest, and two steel press arms with handles in front of his chest"),
 (r"pulldown", "a lat pulldown machine: a padded seat, a padded roller over his thighs, a tall steel frame with a weight stack, and a long bar hanging from a cable overhead"),
 (r"high row", "a high row machine: a padded seat, a pad against his chest, and two loaded steel lever arms coming down from above, each with a handle"),
 (r"row(?!ing machine)", "a chest-supported row machine: a padded seat, a vertical pad against his chest, and two loaded steel lever arms with handles"),
 (r"assisted", "an assisted dip and pull-up machine: a tall steel frame with a weight stack, handles, and a padded platform under his knees"),
 (r"dip", "a seated dip machine: a padded seat with a backrest, and two steel lever arms with handles beside his hips"),
 (r"preacher|curl machine", "a preacher curl machine: a seat, a sloped arm pad under his upper arms, and a loaded steel lever with a handle bar"),
 (r"wrist", "a wrist curl machine: a waist-high horizontal pad under his forearms, a short bar in his hands, and a cable down to a small weight stack"),
 (r"biceps", "a biceps curl machine: a padded seat with a backrest, and one steel lever on each side, turning at his elbow, with a handle"),
 (r"triceps", "a triceps extension machine: a seat, a sloped arm pad under his upper arms, and one steel lever on each side, turning at his elbow, with a handle"),
 (r"pullover", "a pullover machine: a padded seat with a backrest, elbow pads and a curved bar moving in a wide arc over his head"),
 (r"back extension", "a back extension machine: a padded seat, a thick padded roller against his upper back on a pivoting steel lever, a foot rest, and a weight stack"),
 (r"hyperextension", "a reverse hyperextension machine: a high flat padded bench under his belly, and a loaded swinging steel arm with a padded roller behind his ankles"),
 (r"crunch", "an abdominal crunch machine: a padded seat, a padded lever with handles that comes forward and down with his chest, a padded roller at his ankles, and a weight stack"),
 (r"trunk rotation", "a torso rotation machine: a turning padded seat, pads holding his chest, and a weight stack"),
 (r"shrug", "a shrug machine: two loaded steel lever arms with handles beside his thighs"),
 (r"glute", "a glute kickback machine: a pad under his forearms with two handles, a foot pedal on a long pivoting steel lever, and a weight stack"),
 (r"hand grip", "a hand grip machine: a small steel frame with a squeeze handle and weight plates"),
 (r"treadmill", "a treadmill: a black running belt, a steel frame and a console with side rails"), (r"air ?bike|assault", "an air bike: a saddle, pedals, two moving handles and a big front fan wheel"), (r"recumbent", "a recumbent bike: a low seat with a backrest and pedals in front"), (r"bike", "a stationary bike: a saddle, a handlebar, pedals and a flywheel"),
 (r"elliptical", "an elliptical trainer: two foot pedals gliding on arms and two moving handles"), (r"rowing", "an indoor rower: a sliding seat on a long rail, foot plates, a flywheel and a handle on a chain"), (r"ski", "a ski ergometer: a tall upright column with two handles on cords"), (r"stair", "a stair climber: a short flight of moving steps with side rails"), (r"sled", "a steel prowler sled loaded with round plates, with two vertical push poles"),
]
POIDS_NOM = dict(barre="barbell", haltere="dumbbell")
def materiel(l, n, T=None, r=None, p=None):
    e = l[5]; seul = T is not None and sum(x is not None for x in T) == 1; main_ = "" if not seul else " in his right hand" if T[D] is not None else " in his left hand"
    if re.search(r"^(prowler|sled|lu raises|knee raise ab|svend|kettlebell svend|calf-machine)", n) or e == "haltere" and re.search("^weighted", n): x = cp.dit(cp.CHARGES + PARTICULIERS, n); x = x or None; return x if x else materiel_(l, n, T, r, p)
    return materiel_(l, n, T, r, p)
PARTICULIERS = cp._t(r"""
^knee raise ab => an ab coaster: a curved steel rail with a padded knee sled, two forearm pads and two handles
^kettlebell svend => one round dark weight plate
^calf-machine => a standing calf raise machine: two shoulder pads on steel lever arms, and a tall frame with a weight stack
""")
def materiel_(l, n, T=None, r=None, p=None):
    e = l[5]; seul = T is not None and sum(x is not None for x in T) == 1; main_ = "" if not seul else " in his right hand" if T[D] is not None else " in his left hand"; n = "smith " + n if n.strip() == "chair squat" else n
    if e == "machine" or "smith" in n: return next((t for m, t in MACHINES if re.search(m, n)), f"the gym machine for this exercise, with its steel frame, pads, levers and weights ({n})")
    if e == "barre": return "an EZ curl bar loaded with round dark plates" if re.search(r"\bez\b", n) else "a T-bar row machine: a long loaded steel lever pivoting on the floor behind him, a wide handle and a foot platform" if "t-bar" in n and "land" not in n else "a landmine: a long barbell with one end anchored in a steel pivot on the floor, and round dark plates near the other end, the one he holds" if "landmine" in n else "a hexagonal trap bar loaded with round dark plates, he stands inside it" if "trap bar" in n else "a long straight Olympic barbell, about two meters, perfectly rigid, with large round dark plates near both ends"
    if e == "haltere": return f"one dumbbell{main_}" if seul or r is not None and 0 < len(r.disques) <= 4 or re.search(r"one[- ]arm|single|goblet|kroc|overhead dumbbell|pullover|one dumbbell|french press|good morning|side lunge|side bend|sit up|russian", n) else "two dumbbells, one in each hand"
    if e == "poulie":
        P = [c[-1] for c in (r.cables if r else [])]; k = [x for i, x in enumerate(P) if all(np.linalg.norm(x - y) > .45 for y in P[:i])]; u = "a padded strap around his ankle" if p is not None and any(np.linalg.norm(c[0] - p.J[10 + 3 * i]) < .13 for c in (r.cables if r else []) for i in (D, G)) else "the rope" if "rope" in n else "the handle"
        return "two cable columns, one on each side: tall steel posts with a pulley each, and two taut cables that run straight to his hands" if len(k) > 1 else f"a cable machine: a tall steel column with a weight stack, a pulley and one taut cable that runs straight from the pulley to {u}"
    if e == "kettlebell": return f"one kettlebell{main_}" if seul or r is not None and sum(abs(x[2] - .0135) < 1e-6 for x in r.tubes) <= 2 else "two kettlebells"
    if e == "elastique": return cp.dit(cp.BANDES, n) or elastique(r, p)
    return cp.dit(cp.CHARGES, n) or ""
def elastique(r, p):
    """Où l'élastique est noué, et ce qu'il tire : lu sur le croquis."""
    T = [(P, Q) for P, Q, ray in (r.tubes if r else []) if ray < .0095 and np.linalg.norm(Q - P) > .16]
    if not T or p is None: return "a red mini band around both his " + ("ankles" if p is not None and p.dos[1] > .9 and min(genoux(p)) > 150 else "thighs")
    pres = lambda M, L, d=.17: any(np.linalg.norm(M - q) < d for q in L); mains, pieds = [p.prise[i][0] for i in (D, G)], [p.J[k] for k in (10, 13, 18, 19)]; B = [M for t in T for M in t]; ancre = [M for M in B if not pres(M, mains) and not pres(M, pieds)]; bout = "his hands" if sum(pres(m, B, .12) for m in mains) == 2 else "his hand" if any(pres(m, B, .12) for m in mains) else "his ankle"
    if not ancre: return "a red resistance band stretched between his two hands" if not any(pres(M, pieds) for M in B) else "a long red resistance band held down under his feet, stretched straight up to " + bout if p.dos[1] > .5 and max(p.J[10][1], p.J[13][1]) < .25 and p.J[1][1] > 1. else "a long red resistance band looped around his foot, its ends in his hands"
    cage = any(abs(P[0] - Q[0]) < .02 and abs(P[2] - Q[2]) < .02 and abs(P[1] - Q[1]) > 1.6 for P, Q, ray in r.tubes); h = max(float(M[1]) for M in ancre); ou_ = "to the top bar" if h > 1.9 else "high on the upright" if h > 1.5 else "low on the upright" if h < .6 else "to the upright"
    return f"a long red resistance band tied {ou_} of a steel squat rack, stretched in a straight line to {bout}" if cage else "a long red resistance band stretched in a straight line to " + bout
def de_face(p, tour):
    """L'angle entre la caméra et ce qui lui fait face : 0, la poitrine ; 180, le dos. Couché sur le côté, c'est le corps qui compte, pas le sol."""
    h = p.dev * np.array([1., 0, 1.]); l = np.linalg.norm(h); a = math.radians(tour); return math.degrees(math.acos(max(-1., min(1., float(h @ np.array([-math.sin(a), 0, math.cos(a)])) / l)))) if l > .8 else tour
def consigne(id_):
    k = next((k for k, e in X.EXOS.items() if e["id"] == id_), id_)
    if k not in X.EXOS: r = regles.charger({k}); assert not r, k
    import croquis_scene; croquis_scene.regler(k)      # le même geste que le croquis, mains libres ouvertes
    e = dict(X.EXOS[k], mat=mt.MATERIEL[k]); l = regles.ligne(id_); n = l[2].lower(); c = _corps(); p0, p1 = e["geste"](c, 0.), e["geste"](c, 1.); pm = e["geste"](c, .5)
    mu = mc.tous(e, l, MUSCLES_BIB); forts, doux = ([MUSCLE.get(m, m) for m, v in mu.items() if bool(v) == f] for f in (True, False)); so = getattr(p0, "souples", (False, False)); pl = [a and not b for a, b in zip(getattr(p0, "plates", (False, False)), so)]; T = tenu(e, p0); r = mt.Releve(); e["mat"](r, r, r, p0, 0., {"pres": 0}); mo = getattr(p0, "montant", None); M = materiel(l, n, T if not (pl[D] or pl[G]) and mo is None else None, r, p0); v = de_face(p0, e["tour"]); vue = "seen from behind" if abs(v) > 135 else "seen from the side and slightly from behind" if abs(v) > 95 else "seen from the side" if abs(v) > 70 else "seen from the front at an angle"
    L = ["Hand-drawn ink comic illustration: bold clean black outlines, white body with fine ink hatching" + (f", {' and '.join(forts)} filled in flat coral orange" if forts else "") + (f", {' and '.join(doux)} in pale coral" if doux else "") + ", plain empty cream background.", f"The same athletic bearded man with short brown hair, shirtless and barefoot, {vue}, performs the exercise: {l[2]}.", f"He is {position(p0, appuis(p0, r), n)}."]
    if l[5] == "barre" and re.search(r"bench press|larsen|spoto", n) and not re.search(r"floor|smith|pin ", n) and M: M += ", and a flat or inclined bench with two steel rack uprights standing behind his head"
    if M and "chains" in n: M += ", and a heavy steel chain hanging from each end of the bar"
    if M: L.append(f"He uses {M}. The equipment is complete, solid, drawn in the same ink style, and stays in contact with him.")
    ec = float(np.linalg.norm(p0.prise[D][0] - p0.prise[G][0])); act = [i for i in (D, G) if not pl[i] and T[i] is not None and i != mo]
    if e.get("tenue"): L.append(e["tenue"])
    elif cp.dit(cp.MAINS, n): L.append(cp.dit(cp.MAINS, n)); act, mo, pl, so = [], None, [False, False], (False, False)
    elif len(act) == 2:
        o = "the dumbbell handle" if (M or "").startswith("two dumbbells") else OUTIL.get(l[5], "the handle"); o = "the rope" if "rope" in n else "the steel bar" if l[5] == "poulie" and "bar" in n or "smith" in n or n.strip() == "chair squat" else o
        L.append(f"Both hands are fully closed around {o}: four fingers wrapped over it, the thumb locked around the other side, {o} passing through each fist and visible on both sides of it; {prise(p0)}, hands {'close together' if ec < .22 else 'shoulder-width apart' if ec < .62 else 'wide apart'}.")
    elif len(act) == 1: L.append(f"His {'right' if act[0] == D else 'left'} hand is fully closed around {OUTIL.get(l[5], 'the handle')}: four fingers wrapped over it, the thumb locked around the other side.")
    elif not (pl[D] or pl[G]) and mo is None: L.append(libres(p0, so))
    if mo is not None: L.append(f"His {'right' if mo == D else 'left'} hand holds the steel upright of the machine for support." + ("" if act else " His other hand rests on his hip."))
    if len(act) == 1 and so[1 - act[0]] and mo is None and not e.get("aussi") and not e.get("tenue"): L.append(f"His other hand is empty, open and relaxed, {ou(p0, 1 - act[0])}.")
    if l[5] == "barre" or "smith" in n or n.strip() == "chair squat":      # où la barre repose, quand ce ne sont pas ses mains qui la portent
        g = (p0.prise[D][0] + p0.prise[G][0]) / 2; h_, f_ = float((g - p0.J[1]) @ p0.dos), float((g - p0.J[1]) @ p0.dev); b_ = (p0.J[8] + p0.J[11]) / 2
        if abs(h_) < .15 and -.24 < f_ < -.015 and abs(p0.dos[1]) > .5 or "safety bar" in n: L.append("The bar lies across his upper back, just behind his neck.")
        elif re.search(r"front squat|clean and press|thruster|(front|devant)", n) and abs(h_) < .16 and .015 < f_ < .24 and not re.search("raise", n): L.append("The bar rests on the front of his two shoulders, under his chin.")
        elif re.search(r"hip thrust|glute bridge", n) and "kneeling" not in n and np.linalg.norm(g - b_) < .30: L.append("The bar lies across the front of his hips.")
    if e.get("aussi"): L.append(e["aussi"])
    if (pl[D] or pl[G]) and not e.get("tenue"): L.append(("Both hands are" if pl[D] and pl[G] else f"His {'right' if pl[D] else 'left'} hand is") + " open and flat, fingers spread, pressing on the surface.")
    A = [np.array([f(p0), f(pm), f(p1)]) for f in (coudes, genoux, hanches)]; dire = []
    for nom, a, (droit, seuil) in zip(("elbows", "knees", "hips"), A, ((158, 18), (160, 12), (160, 14))):
        j = int(np.abs(a[2] - a[0]).argmax()) if nom != "elbows" or mo is None else 1 - mo; x, y = float(a[0, j]), float(a[2, j])
        f = lambda z: "straight" if z > droit else f"bent at about {round(z / 5) * 5} degrees"
        if abs(y - x) > seuil and f(x) != f(y): dire.append((f"{nom} go" if abs(a[2, 1 - j] - a[0, 1 - j]) > .35 * abs(y - x) else f"his {'right' if j == D else 'left'} {nom[:-1]} goes") + f" from {f(x)} to {f(y)}")
    g_ = cp.dit(cp.MOUVEMENTS, n) or next((t for m, t in GESTES if m.search(n)), None); g_ and dire.append(g_)
    if monte(p0, p1): dire.append("his heels go from low to high, up on the balls of his feet")
    fixes = act and all(np.linalg.norm(p1.prise[i][0] - p0.prise[i][0]) < .06 for i in act); dy = float((p1.J[1] - p0.J[1])[1])
    if fixes and abs(dy) > .12: dire.append(f"his hands stay in place while his whole body goes {'up' if dy > 0 else 'down'}")
    for i in (D, G) if len(act) != 2 or np.linalg.norm((p0.prise[D][0] - p0.J[1]) * [-1, 1, 1] - (p0.prise[G][0] - p0.J[1])) > .12 else (G,):      # d'où à où va la main
        x, y, z = (ou(p, i) for p in (p0, pm, p1)); d = np.linalg.norm((p1.prise[i][0] - p1.J[1]) - (p0.prise[i][0] - p0.J[1])); qui = "both hands go" if len(act) == 2 and i == G and len(dire) >= 0 and abs(float((p0.prise[D][0] - p0.prise[G][0])[1])) < .10 else f"his {'right' if i == D else 'left'} hand goes"
        if d > .16 and not pl[i] and np.linalg.norm(p1.prise[i][0] - p0.prise[i][0]) > .06 and (x != z or y != x): dire.append(f"{qui} from {x}" + (f", through {y}," if y not in (x, z) and len(L) else "") + f" to {z}")
    if any(x.startswith("hips go") for x in dire): dire = [x.replace(", his hips stay still", "") for x in dire]
    if dire: L.append("Movement, slow and controlled: " + ", ".join(dire) + ".")
    L.append("Anatomically correct: exactly two arms, two hands with five fingers each, two legs and two bare feet. Static camera, nothing else in the picture."); return " ".join(x for x in L if x)
if __name__ == "__main__":
    for i in sys.argv[1:] or ["e265"]: print(i, "|", consigne(i), "\n")
