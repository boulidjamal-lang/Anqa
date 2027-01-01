"""Revue du corps : chaque articulation sur toute son amplitude, sous deux angles, avec des mesures muscle par muscle.
usage : revue.py nom[,nom…] poses [voir]    -> revue/<nom>/<vue>-<pose>.png, revue/<nom>.json"""
import sys, os, json; sys.path.insert(0, os.getcwd())
from rendu3d import *
import rendu3d, exos3d
from exos3d import dire, Exo
from mathutils import Matrix
D = math.radians; mel = lambda a, b, q: a + (b - a) * q; adou = lambda t: t * t * (3 - 2 * t)
class Corps(Exo):
    """le corps donné par ses angles"""
    def dos(s, pos=(0, 0, .977), incl=0, flex=(0, 0, 0, 0, 0), tours=0, cote=0, cou=0, tete=0, tcou=0):
        r = s.r; r.neuf(); r.tronc(pos, D(incl), dos=[D(a) for a in flex], cou=D(cou), tete=D(tete)); lat = r.lat; R0 = r.Rb
        if tours or cote or tcou:
            for n, a in zip(("spine05", "spine04", "spine03", "spine02", "spine01"), flex): r.tourne(n, Matrix.Rotation(D(tours / 5), 3, R0 @ V((0, 0, 1))) @ Matrix.Rotation(D(cote / 5), 3, R0 @ V((0, 1, 0))) @ Matrix.Rotation(D(a), 3, lat))
            r.Rt = r.M["spine01"].to_3x3() @ r.rest["spine01"].to_3x3().inverted(); up = r.Rt @ V((0, 0, 1)); l2 = r.Rt @ V((1, 0, 0))
            for n in ("neck01", "neck02", "neck03"): r.tourne(n, Matrix.Rotation(D(tcou / 3), 3, up) @ Matrix.Rotation(D(cou) / 3, 3, l2))
            r.tourne("head", Matrix.Rotation(D(tete), 3, l2))
        s.d = {"G": {}, "N": {}}; return s.d
    def jambe(s, c, cuisse, tibia, pied=0., ouvre=8., x=0., genou=None):
        """cuisse, tibia : angles de profil (0 = vers le bas, 90 = devant), x = écart vers l'extérieur ; pied = pointe baissée"""
        g = 1 if c == "L" else -1; r = s.r; r.suit("pelvis." + c); H = r.porte("upperleg01." + c).translation.copy(); K = H + dire(cuisse, g * x) * .455; F = K + dire(tibia, g * x) * .4515
        s.d["g" + c] = r.jambe(c, F, Matrix.Rotation(D(g * ouvre), 3, "Z") @ Matrix.Rotation(D(-tibia * 0 + pied), 3, "X"), genou or (g * (.25 + .8 * x), -1, .02))
    def debout_(s): [s.jambe(c, 1.5, -1.5, 0., 9., .05) for c in "LR"]
    def bras_(s, c, u, f, axe, avant=0, haut=0, vers=None):
        s.r.epaule(c, avant=D(avant), haut=D(haut)); s.d["b" + c] = s.r.bras_dir(c, u, f, axe, vers, libre=True)
    def droit(s, c, u, b, axe, avant=0, haut=0, ang=9.):
        """bras tendu : à peine plié, dans le sens du biceps (b)"""
        s.r.epaule(c, avant=D(avant), haut=D(haut)); u = V(u).normalized(); b = s.r.biceps(c, u) if b is None else V(b); b = (b - u * b.dot(u)).normalized(); s.r.suit("clavicle." + c, "shoulder01." + c); s.bras_(c, u, u * math.cos(D(ang)) + b * math.sin(D(ang)), axe, avant, haut)
    def relache(s, cs="LR"):
        for c in cs: g = 1 if c == "L" else -1; s.bras_(c, (g * .17, .04, -.98), (g * .04, -.16, -.98), (0, .97, -.16), 2, -2)
HAUT, BAS, TOUT = (0, -.02, 1.36), (0, -.02, .62), (0, -.04, .98)
def cote(a, x=0.):      # direction du bras dans le plan de face : 0 en bas, 90 à l'horizontale, 180 en l'air
    return lambda g: V((g * math.sin(D(a)), -x, -math.cos(D(a))))
M = {}
def mouv(nom, titre, fort, aide, v1, v2):
    def f(c): c.nom = nom; c.titre = titre; c.fort = fort; c.aide = aide; c.vues = (v1, v2); M[nom] = c; return c
    return f
V2 = lambda az, el, d, c: (az, el, d, c, 70)
@mouv("bras-cote", "Bras levés sur le côté", ("deltoide",), ("trapeze", "dentele"), V2(0, 3, 3.3, (0, -.02, 1.46)), V2(180, 3, 3.3, (0, -.02, 1.46)))
class _(Corps):
    def corps(s, q):
        d = s.dos(); s.debout_(); a = mel(8, 172, q)
        for c, g in (("L", 1), ("R", -1)): u = cote(a, .06)(g); s.bras_(c, u, (u + V((0, -.08, 0))).normalized(), (0, 1, 0) if a < 100 else (0, 1, 0), 0, 19 * adou(max(0, (a - 25) / 147)))
        return d
@mouv("bras-devant", "Bras levés devant", ("deltoide_avant", "pectoral_haut"), ("dentele", "trapeze"), V2(-90, 3, 3.3, (0, -.10, 1.46)), V2(150, 3, 3.3, (0, -.02, 1.46)))
class _(Corps):
    def corps(s, q):
        d = s.dos(); s.debout_(); a = mel(5, 172, q)
        for c, g in (("L", 1), ("R", -1)): u = dire(a, g * .10); s.droit(c, u, None, dire(a - 90), 10 * math.sin(D(a)), 18 * adou(max(0, (a - 30) / 142)))
        return d
@mouv("bras-arriere", "Coudes tirés en arrière", ("dorsal", "trapeze_moyen", "deltoide_arriere"), ("grand_rond", "infra"), V2(150, 6, 2.9, (0, 0, 1.36)), V2(-60, 4, 2.9, (0, -.05, 1.36)))
class _(Corps):
    def corps(s, q):
        d = s.dos(); s.debout_(); a = mel(70, -52, q)
        for c, g in (("L", 1), ("R", -1)): u = dire(a, g * .22); f = dire(mel(82, 62, q), 0.); s.bras_(c, u, f, (0, .2, -.98), mel(24, -16, q), mel(4, -6, q))
        return d
@mouv("bras-croises", "Bras ouverts puis croisés devant", ("pectoral",), ("deltoide_avant",), V2(12, 6, 3.3, (0, -.05, 1.42)), V2(172, 6, 3.3, (0, -.05, 1.42)))
class _(Corps):
    def corps(s, q):
        d = s.dos(); s.debout_(); t = mel(-28, 118, q)
        for c, g in (("L", 1), ("R", -1)): z = -.06 - (.10 if c == "R" else -.04) * q; u = V((g * math.cos(D(t)), -math.sin(D(t)), z)); f = V((g * math.cos(D(t + 16 * q + 6)), -math.sin(D(t + 16 * q + 6)), z)); s.bras_(c, u, f, (0, 0, -1), mel(-14, 26, q), 4)
        return d
@mouv("coude", "Coudes pliés", ("biceps", "brachial"), ("triceps",), V2(-38, 3, 2.7, (0, -.10, 1.34)), V2(140, 4, 2.7, (0, -.02, 1.34)))
class _(Corps):
    def corps(s, q):
        d = s.dos(); s.debout_(); a = mel(4, 146, q)
        for c, g in (("L", 1), ("R", -1)): s.bras_(c, dire(6, g * .16), dire(6 + a, g * mel(.10, .02, q)), (-g, 0, 0), 2, -2)
        return d
@mouv("avant-bras", "Avant-bras qui tournent", ("long_sup", "flechisseurs", "extenseurs", "cubital"), (), V2(-25, 10, 2.1, (0, -.20, 1.24)), V2(60, 12, 2.1, (0, -.20, 1.24)))
class _(Corps):
    def corps(s, q):
        d = s.dos(); s.debout_()
        for c, g in (("L", 1), ("R", -1)): t = D(mel(-90, 90, q)); s.bras_(c, dire(4, g * .20), dire(88, g * .10), (g * math.sin(t), 0, -math.cos(t)), 2, -2)
        return d
@mouv("rotation", "Rotation de l'épaule, coudes à l'horizontale", ("infra", "grand_rond"), ("deltoide",), V2(0, 4, 3.2, (0, -.05, 1.42)), V2(180, 4, 3.2, (0, -.05, 1.42)))
class _(Corps):
    def corps(s, q):
        d = s.dos(); s.debout_(); t = D(mel(-62, 88, q))
        for c, g in (("L", 1), ("R", -1)): s.bras_(c, V((g, -.12, 0)), V((g * .02, -math.cos(t), math.sin(t))), (g, 0, 0) if False else (-g * 1., 0, 0), 0, 6)
        return d
@mouv("epaules", "Épaules : hausser, abaisser, avancer, serrer", ("trapeze",), ("dentele",), V2(180, 6, 2.7, (0, 0, 1.40)), V2(-30, 4, 2.7, (0, -.05, 1.40)))
class _(Corps):
    def corps(s, q):
        d = s.dos(); s.debout_(); t = q * 2 * math.pi; ha, av = 24 * math.sin(t) + 4, 24 * math.cos(t)
        for c, g in (("L", 1), ("R", -1)): s.bras_(c, (g * .17, .04, -.98), (g * .04, -.16, -.98), (0, .97, -.16), av, ha)
        return d
@mouv("dos", "Dos cambré puis enroulé", ("abdos", "lombaires"), ("oblique",), V2(-90, 2, 3.1, (0, -.10, 1.30)), V2(155, 6, 3.1, (0, -.05, 1.30)))
class _(Corps):
    def corps(s, q):
        a = mel(-22, 62, q); d = s.dos(incl=mel(-6, 16, q), flex=[a * k for k in (.16, .22, .24, .22, .16)], cou=mel(-14, 26, q), tete=mel(-8, 14, q)); s.debout_()
        for c, g in (("L", 1), ("R", -1)): s.bras_(c, (g * .30, -.02, -.95), (g * .16, -.10, -.98), (0, .97, -.16), 2, -2)
        return d
@mouv("torsion", "Buste qui tourne et se penche", ("oblique",), ("abdos", "lombaires"), V2(0, 4, 3.2, (0, -.02, 1.32)), V2(180, 4, 3.2, (0, -.02, 1.32)))
class _(Corps):
    def corps(s, q):
        d = s.dos(tours=mel(-42, 42, q), cote=20 * math.sin(math.pi * 2 * q), tcou=mel(-24, 24, q)); s.debout_(); R = s.r.Rt
        for c, g in (("L", 1), ("R", -1)): s.bras_(c, R @ V((g * .30, -.02, -.95)), R @ V((g * .16, -.10, -.98)), R @ V((0, .97, -.16)), 2, -2)
        return d
@mouv("hanche", "Buste penché, dos droit", ("ischios", "grand_fessier"), ("lombaires", "adducteurs"), V2(-90, 3, 4.4, (0, -.10, .92)), V2(145, 8, 4.4, (0, -.05, .92)))
class _(Corps):
    def corps(s, q):
        i = mel(0, 86, q); d = s.dos(pos=(0, .16 * q, .977 - .03 * q), incl=i, cou=-16 * q, tete=-10 * q)
        for c, g in (("L", 1), ("R", -1)): s.d["g" + c] = s.r.jambe(c, V((g * .125, -.012, .076)), Matrix.Rotation(D(g * 8), 3, "Z"), (g * .2, -1, .05))
        for c, g in (("L", 1), ("R", -1)): s.droit(c, (g * .10, 0, -1), (0, -1, 0), (0, 1, 0), 10 * q + 2, -2)
        return d
@mouv("squat", "Accroupi jusqu'en bas", ("droit_fem", "vaste", "grand_fessier"), ("ischios", "adducteurs"), V2(-40, 5, 4.4, (0, -.12, .90)), V2(140, 6, 4.4, (0, -.05, .90)))
class _(Corps):
    def corps(s, q):
        z = mel(.965, .40, q); d = s.dos(pos=(0, mel(0, .20, q), z), incl=mel(2, 44, adou(q)), flex=(0, 0, 0, -2 * q, -3 * q), cou=-10 * q, tete=-10 * q)
        for c, g in (("L", 1), ("R", -1)): s.d["g" + c] = s.r.jambe(c, V((g * .205, -.012, .076)), Matrix.Rotation(D(g * 20), 3, "Z"), (g * .62, -1, .05))
        for c, g in (("L", 1), ("R", -1)): t = mel(12, 74, q); s.droit(c, dire(t, g * .10), dire(t + 90), dire(t - 90), 8, 2)
        return d
@mouv("cuisse", "Cuisse levée, genou plié", ("droit_fem", "tfl", "couturier"), ("abdos3",), V2(-62, 4, 4.0, (0, -.12, .86)), V2(150, 4, 4.0, (0, -.05, .86)))
class _(Corps):
    def corps(s, q):
        d = s.dos(); a = mel(2, 118, q); s.jambe("R", 1.5, -1.5, 0, 9, .02); s.jambe("L", a, mel(-1.5, -6, q), mel(0, 8, q), 6, .05); s.relache(); return d
@mouv("genou", "Talon à la fesse", ("ischios",), ("jumeau",), V2(-115, 4, 3.6, (0, .06, .74)), V2(160, 4, 3.6, (0, .04, .74)))
class _(Corps):
    def corps(s, q):
        d = s.dos(); s.jambe("R", 1.5, -1.5, 0, 9, .02); a = mel(0, -132, q); s.jambe("L", mel(1, -8, q), a, -a + mel(0, 18, q), 4, .012, genou=(.02, -1, -.2)); s.relache(); return d
@mouv("jambe-arriere", "Jambe tendue en arrière puis devant", ("grand_fessier",), ("ischios",), V2(-90, 3, 4.2, (0, .0, .86)), V2(155, 4, 4.2, (0, .02, .86)))
class _(Corps):
    def corps(s, q):
        a = mel(-30, 74, q); d = s.dos(); s.jambe("R", 1.5, -1.5, 0, 9, .02); s.jambe("L", a, a - 3, -a * .92, 4, .03, genou=(.10, -1, .6 * math.sin(D(max(a, 0))))); s.relache(); return d
@mouv("jambe-cote", "Jambe levée sur le côté", ("fessier_moyen", "tfl"), ("grand_fessier",), V2(0, 3, 4.2, (.10, -.02, .86)), V2(180, 3, 4.2, (.10, -.02, .86)))
class _(Corps):
    def corps(s, q):
        d = s.dos(); s.jambe("R", 1.5, -1.5, 0, 9, .02); x = math.sin(D(mel(3, 50, q))); s.jambe("L", 1.5, 0, 0, 4, x); s.relache(); return d
@mouv("cheville", "Pointe des pieds et talons", ("jumeau", "soleaire"), ("tibial",), V2(-70, 4, 2.2, (0, -.02, .34)), V2(160, 5, 2.2, (0, .0, .34)))
class _(Corps):
    def corps(s, q):
        a = mel(-22, 44, q); d = s.dos(pos=(0, 0, .985)); 
        for c, g in (("L", 1), ("R", -1)): s.jambe(c, 1.5, -1.5, a, 9, .05)
        s.relache(); return d
# ---------------------------------------------------------------- mesures
def fibres(cor):
    """les fibres du milieu de chaque muscle, suivies sur la peau : [indices de points] par muscle"""
    import muscles3d as MU; from mathutils.bvhtree import BVHTree; from scipy.spatial import cKDTree
    f = "fibres.npz"
    if not os.path.exists(f):
        b = np.load("ecorche.npz", allow_pickle=True)["co"]; me = cor.data; T = cKDTree(b); bvh = BVHTree.FromPolygons([V(p) for p in b], [tuple(p.vertices) for p in me.polygons]); mus = MU.carte(bvh); o = {}
        for k, l in mus.items():
            if k.startswith(("peint", "tendon")): continue
            F = []
            for fi, h, ep in l:
                g = MU.nappe(fi, 9, 33, bvh); F += [T.query(g[:, j])[1] for j in (2, 4, 6)]; F += [T.query(g[:, j] * [-1, 1, 1])[1] for j in (2, 4, 6)]
            o[k] = np.array(F)
        np.savez(f, **o)
    z = np.load(f); return {k: z[k] for k in z.files}
class Mesure:
    def __init__(s, cor):
        me = cor.data; n = len(me.vertices); X = np.empty(n * 3, np.float32); me.vertices.foreach_get("co", X); s.X = X.reshape(-1, 3).astype(float); s.tr = rendu3d.PEAU.tr; s.F = fibres(cor); s.lab = np.load("vlab.npy") if os.path.exists("vlab.npy") else None; s.a0 = s.aires(s.X); s.g = s.X[s.tr].mean(1)[:, 0] > 0
        s.noms = open("noms.txt").read().split("\n"); s.lt = np.array([np.bincount(t[t >= 0], minlength=1).argmax() if (t >= 0).any() else -1 for t in s.lab[s.tr]]) if s.lab is not None and False else (s.lab[s.tr[:, 0]] if s.lab is not None else None)
    def aires(s, P): a, b, c = (P[s.tr[:, k]] for k in range(3)); return np.linalg.norm(np.cross(b - a, c - a), axis=1) / 2
    def lire(s, P):
        L = lambda Y, F: np.linalg.norm(np.diff(Y[F], axis=1), axis=2).sum(1); a = s.aires(P); o = {}
        for i, k in enumerate(s.noms):
            if k not in s.F: continue
            F = s.F[k]; n = len(F) // 2; r = L(P, F) / L(s.X, F); m = len(F); gauche = np.array([(j // 3) % 2 == 0 for j in range(m)]); d = {"longL": round(float(r[gauche].mean()), 3), "longR": round(float(r[~gauche].mean()), 3)}
            if s.lt is not None:
                for c, sel in (("L", s.g), ("R", ~s.g)): t = (s.lt == i) & sel; d["aire" + c] = round(float(a[t].sum() / max(s.a0[t].sum(), 1e-9)), 3)
            o[k] = d
        return o
if __name__ == "__main__":
    N = int(sys.argv[2])
    for n in sys.argv[1].split(","):
        X = M[n](); sc, co, r = scene(X.fort, X.aide, int(os.environ.get("ECH", "8")), eval(os.environ.get("TAILLE", "(540,640)")), None, f"actif-rv{os.getpid()}.png"); X.r = r; os.makedirs(f"revue/{n}", exist_ok=True); me = Mesure(bpy.data.objects["Corps"]); J = []; pos = [k / (N - 1) for k in range(N)] if N > 1 else [1.]
        for i, q in enumerate(pos):
            X.poser(q); bpy.context.view_layer.update(); rendu3d.PEAU.poser(); P = np.empty(rendu3d.PEAU.n * 3, np.float32); rendu3d.PEAU.p.data.vertices.foreach_get("co", P); J.append(me.lire(P.reshape(-1, 3).astype(float)))
            if "sans" in sys.argv: continue
            for j, v in enumerate(X.vues):
                for o in list(bpy.data.objects):
                    if o.type == "LIGHT": bpy.data.objects.remove(o)
                lampes(sc, v[0], v[3]); camera(co, *v); rend(f"revue/{n}/{j}-{i:02d}.png", False)
        json.dump(J, open(f"revue/{n}.json", "w")); print("revue", n, len(J), flush=True)
    os._exit(0)
