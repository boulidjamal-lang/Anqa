# La consigne écrite donnée au modèle pour chaque exercice, en anglais (sa langue) : ce que le croquis montre, dit en mots précis. Tout est mesuré sur le geste
# (exos.py, familles*.py) : la position, la prise, la largeur des mains, les angles du début et de la fin, ce que la main tient. usage : consignes_ia.py [id]…
import sys, math, re, numpy as np
import regles, exos as X, materiel as mt; from exos import HAUT, AVANT, GA, D, G, unit; from familles import _corps
MUSCLE = dict(chest="chest", deltoids="shoulders", triceps="triceps", biceps="biceps", forearm="forearms", trapezius="trapezius", abs="abs", quadriceps="thighs", hamstring="hamstrings", gluteal="glutes", calves="calves", adductors="inner thighs", obliques="obliques", tibialis="shins", omoplate="shoulder blades")
MUSCLE["upper-back"] = "back"; MUSCLE["lower-back"] = "lower back"
def angle(a, b, c): u, v = unit(a - b), unit(c - b); return math.degrees(math.acos(max(-1., min(1., float(u @ v)))))
def coudes(p): return [angle(p.J[2 + 3 * i], p.J[3 + 3 * i], p.J[4 + 3 * i]) for i in (D, G)]
def genoux(p): return [angle(p.J[8 + 3 * i], p.J[9 + 3 * i], p.J[10 + 3 * i]) for i in (D, G)]
def hanches(p): return [angle(p.J[1], (p.J[8] + p.J[11]) / 2, p.J[9 + 3 * i]) for i in (D, G)]
def position(p):
    h = (p.J[8] + p.J[11]) / 2; ge = min(p.J[9][1], p.J[12][1]); ch = min(p.J[10][1], p.J[13][1]); main = min(p.J[4][1], p.J[7][1]); tete = p.J[0][1]; v = float(p.dev[1]); d = float(p.dos[1]); pen = math.degrees(math.acos(max(-1., min(1., d)))) * (1 if p.dos @ AVANT > 0 else -1)
    if main > tete + .10 and ch > .16 and d > .5: return "hanging from his hands, feet off the floor"
    if v > .70: return "lying on his back on the floor" if h[1] < .32 else "lying on his back on a bench" if d < .30 else "leaning back on an inclined bench"
    if v < -.70 and d < .45 and h[1] < .75 and main < .25: return "face down, supported on his hands and his toes, body in one straight line" if ge > .12 else "on his hands and knees"
    if v < -.70 and abs(d) < .20 and h[1] > .45 and ch > .30: return "lying face down on a flat bench"
    if ge < .14 and h[1] > .30: return "kneeling on the floor"
    s = "sitting on the floor" if h[1] < .22 else "sitting" if h[1] < .72 and min(genoux(p)) < 135 and ch < .30 and h[1] > .30 and min(hanches(p)) < 130 else "standing"
    if s == "standing" and d < .80: return f"standing, bent forward at the hips, back straight and flat, about {round(abs(pen) / 5) * 5} degrees from vertical"
    return s + (f", torso leaning forward about {round(pen / 5) * 5} degrees" if pen > 14 else f", torso leaning back about {round(-pen / 5) * 5} degrees" if pen < -14 else ", torso upright")
def prise(p):
    """Où pointent les pouces : l'un vers l'autre (pronation), vers le dehors (supination), vers le haut ou l'avant (neutre)."""
    s = [float(p.prise[D][1] @ GA), float(-p.prise[G][1] @ GA)]; m = sum(s) / 2
    return "overhand grip, thumbs pointing toward each other" if m > .55 else "underhand grip, thumbs pointing outward" if m < -.55 else "neutral grip, palms facing each other"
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
def materiel(l, n):
    e = l[5]
    if "smith" in n: return "a Smith machine: a loaded barbell sliding on two vertical steel guides"
    if e == "barre": return "an EZ curl bar loaded with round dark plates" if re.search(r"\bez\b", n) else "a T-bar row machine: a long loaded lever pivoting behind him, with a wide handle" if "t-bar" in n else "a barbell with one end anchored to the floor and dark plates on the other end" if "landmine" in n else "a trap bar loaded with round dark plates" if "trap bar" in n else "a long straight Olympic barbell, about two meters, with large round dark plates near both ends"
    if e == "haltere": return "one dumbbell" if re.search(r"one[- ]arm|single|goblet|kroc|overhead triceps|pullover", n) else "two dumbbells, one in each hand"
    if e == "poulie": return "a cable machine: a tall steel column with a weight stack, a pulley and a taut cable that runs straight to " + ("the rope" if "rope" in n else "the handle")
    if e == "machine": return f"the gym machine for this exercise, with its steel frame, pads, levers and weights ({n})"
    if e == "kettlebell": return "a kettlebell" if re.search("one|single|goblet|swing|halo", n) else "two kettlebells"
    if e == "elastique": return "a resistance band"
    return ""
def consigne(id_):
    k = next((k for k, e in X.EXOS.items() if e["id"] == id_), id_)
    if k not in X.EXOS: r = regles.charger({k}); assert not r, k
    e = dict(X.EXOS[k], mat=mt.MATERIEL[k]); l = regles.ligne(id_); n = l[2].lower(); c = _corps(); p0, p1 = e["geste"](c, 0.), e["geste"](c, 1.); pm = e["geste"](c, .5)
    mu = [MUSCLE.get(m, m) for m in e["muscles"]]; pl = getattr(p0, "plates", (False, False)); T = tenu(e, p0); M = materiel(l, n); v = e["tour"]; vue = "seen from behind" if abs(v) > 135 else "seen from the side and slightly from behind" if abs(v) > 95 else "seen from the side" if abs(v) > 70 else "seen from the front at an angle"
    L = ["Hand-drawn ink comic illustration: bold clean black outlines, white body with fine ink hatching" + (f", {' and '.join(mu)} filled in coral orange" if mu else "") + ", plain empty cream background.", f"The same athletic bearded man with short brown hair, shirtless and barefoot, {vue}, performs the exercise: {l[2]}.", f"He is {position(p0)}."]
    if M: L.append(f"He uses {M}. The equipment is complete, solid, drawn in the same ink style, and stays in contact with him.")
    ec = float(np.linalg.norm(p0.prise[D][0] - p0.prise[G][0])); act = [i for i in (D, G) if not pl[i] and (T[i] is not None)]
    if len(act) == 2:
        o = OUTIL.get(l[5], "the handle"); o = "the rope" if "rope" in n else "the steel bar" if l[5] == "poulie" and "bar" in n else o
        L.append(f"Both hands are fully closed around {o}: four fingers wrapped over it, the thumb locked around the other side, {o} passing through each fist and visible on both sides of it; {prise(p0)}, hands {'close together' if ec < .22 else 'shoulder-width apart' if ec < .62 else 'wide apart'}.")
    elif len(act) == 1: L.append(f"His {'right' if act[0] == D else 'left'} hand is fully closed around {OUTIL.get(l[5], 'the handle')}: four fingers wrapped over it, the thumb locked around the other side.")
    if pl[D] or pl[G]: L.append(("Both hands are" if pl[D] and pl[G] else f"His {'right' if pl[D] else 'left'} hand is") + " open and flat, fingers spread, pressing on the surface.")
    A = [np.array([f(p0), f(pm), f(p1)]) for f in (coudes, genoux, hanches)]; dire = []
    for nom, a, (droit, seuil) in zip(("elbows", "knees", "hips"), A, ((158, 18), (160, 12), (160, 14))):
        j = int(np.abs(a[2] - a[0]).argmax()); x, y = float(a[0, j]), float(a[2, j])
        if abs(y - x) > seuil: f = lambda z: "straight" if z > droit else f"bent at about {round(z / 5) * 5} degrees"; dire.append(f"{nom} go from {f(x)} to {f(y)}")
    if dire: L.append("Movement, slow and controlled: " + ", ".join(dire) + ".")
    L.append("Anatomically correct: exactly two arms, two hands with five fingers each, two legs and two bare feet. Static camera, nothing else in the picture."); return " ".join(L)
if __name__ == "__main__":
    for i in sys.argv[1:] or ["e265"]: print(i, "|", consigne(i), "\n")
