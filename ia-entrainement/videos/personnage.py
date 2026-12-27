# Le bonhomme à l'encre de l'app, de face, avec ou sans matériel : l'image de départ donnée à Wan-Animate.
# usage : personnage.py <largeur> <hauteur> <sortie.png> <rien|halteres|barre> <curl|squat|souleve>
import os, sys, json, math, re, numpy as np
ICI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, ICI)
from PIL import Image, ImageDraw
import pose
NATIF = os.path.join(ICI, "..", "..", "ios-natif")
A = os.path.join(NATIF, "App", "Ressources")
FOND, ENCRE, PAPIER, CHEVEUX = (242, 234, 219), (23, 18, 31), (255, 253, 248), (0x6B, 0x4A, 0x3A)
FER, ACIER = (58, 52, 66), (150, 142, 156)
FORT, DOUX = (0xEB, 0x7A, 0x5F), (0xF4, 0xBB, 0xA4)          # les muscles qui travaillent, ceux qui aident
MUSCLES = {"curl": {"biceps": FORT, "forearm": DOUX}, "squat": {"quadriceps": FORT, "adductors": DOUX, "gluteal": FORT},
           "souleve": {"hamstring": FORT, "gluteal": FORT, "lower-back": FORT, "forearm": DOUX, "adductors": DOUX}}

def corps(q, ech, muscles):
    """Le corps tel que l'app le compose avec ses ressources : papier, cheveux, couleurs un peu décalées, encre."""
    plats = json.load(open(f"{A}/corps-aplats.json"))[q]
    x, y, l, h = [float(v) for v in re.split(r"[\s,]+", json.load(open(f"{NATIF}/Coeur/Sources/AskesisCoeur/Ressources/mannequin.json"))[q.split("-")[0]]["vb"][q.split("-")[1]])]
    S = 3; W, H = round(l * ech * S), round(h * ech * S)
    aire = lambda p: np.dot(p[:, 0], np.roll(p[:, 1], -1)) - np.dot(p[:, 1], np.roll(p[:, 0], -1))
    def masque(d, dx=0, dy=0):
        im = Image.new("L", (W, H), 0); dr = ImageDraw.Draw(im)
        P = sorted((np.array([tuple(map(float, v.split())) for v in t[1:].split("L")]) for t in d.split("Z") if t), key=lambda p: -abs(aire(p)))
        for p in P: dr.polygon([((a + dx - x) * ech * S, (b + dy - y) * ech * S) for a, b in p], fill=255 if np.sign(aire(p)) == np.sign(aire(P[0])) else 0)
        return np.asarray(im, np.float32) / 255
    papier = masque(plats["papier"]); im = np.zeros((H, W, 3), np.float32); im[:] = PAPIER
    for d, c, dx, dy in [(plats["cheveux"], CHEVEUX, 0, 0)] + [(plats[m], c, 2.3, 1.9) for m, c in muscles.items() if m in plats]:
        k = masque(d, dx, dy)[..., None]; im = im * (1 - k) + np.array(c) * k
    trait = np.zeros((H, W), np.float32)
    if "omoplate" in muscles:
        # De dos, les rotateurs de l'épaule (sous-épineux, petit rond) : le haut du grand aplat du dos, jusqu'au trait d'encre qui les sépare du grand dorsal.
        X = np.arange(W)[None] / (ech * S) + x; Y = np.arange(H)[:, None] / (ech * S) + y; bx = [952, 961, 975, 993, 1008, 1023, 1036]; by = [398, 403, 410, 414, 411, 400, 396]
        k = (masque(plats["upper-back"], 2.3, 1.9) * (Y < np.interp(np.minimum(X, 2167 - X), bx, by)))[..., None]; im = im * (1 - k) + np.array(muscles["omoplate"]) * k
    if "triceps-dehors" in muscles:
        # De face, le triceps ne se voit qu'en dedans du bras ; de trois quarts, c'est son bord extérieur. On lui donne la moitié extérieure du bras, un trait entre les deux.
        k = masque(plats["biceps"], 2.3, 1.9); X = np.arange(W)[None]; Y = np.arange(H)[:, None]
        for gauche in (True, False):
            m = k * ((X < W / 2) if gauche else (X >= W / 2)); plein = m > .5; r = np.where(plein.any(1))[0]; a, b = plein.argmax(1)[:, None], (W - 1 - plein[:, ::-1].argmax(1))[:, None]
            t = np.clip((X - a) / np.maximum(b - a, 1), 0, 1); t = t if gauche else 1 - t; u = np.clip((Y - r[0]) / (r[-1] - r[0]), 0, 1); part = .40 + .20 * np.sin(np.pi * u)
            z = (m * (t < part))[..., None]; im = im * (1 - z) + np.array(muscles["triceps-dehors"]) * z
            ep = 1.15 * ech * S * np.sin(np.pi * np.clip(u, .04, .96)) ** .6; trait = np.maximum(trait, m * np.clip(ep - np.abs(t - part) * (b - a), 0, 1) * ((u > .06) & (u < .93)))
    e = np.asarray(Image.open(f"{A}/Assets.xcassets/corps-encre-{q}.imageset/corps-encre-{q}.png").getchannel("A").resize((W, H), Image.LANCZOS), np.float32) / 255; e = np.maximum(e, trait)
    im = im * (1 - e[..., None]) + np.array(ENCRE) * e[..., None]
    return Image.fromarray(np.dstack([im, np.maximum(papier, e) * 255]).clip(0, 255).astype(np.uint8), "RGBA").resize((round(l * ech), round(h * ech)), Image.BOX)

def dessiner(L, H, materiel, geste, K=4):
    im = corps("homme-face", 2.6, MUSCLES[geste]); e = H * K * .86 / im.height; im = im.resize((round(im.width * e), round(im.height * e)), Image.LANCZOS)
    g = Image.new("RGB", (L * K, H * K), FOND); g.paste(im, ((L * K - im.width) // 2, round(H * K * .955) - im.height), im)
    c = pose.corps20(pose.points(np.asarray(g.resize((L, H), Image.LANCZOS))))[:, :2] * K
    m = np.linalg.norm(c[2] - c[5]) / .372                   # pixels par mètre (largeur d'épaules)
    d = ImageDraw.Draw(g); t = max(round(m * .0085), 3)
    def forme(pts, rempli): pts = [tuple(q) for q in pts]; d.polygon(pts, fill=rempli); d.line(pts + pts[:2], fill=ENCRE, width=t, joint="curve")
    def rond(cx, a, b, ra, rb, r, n=10):                     # rectangle à coins ronds : axes a et b, demi-tailles ra et rb
        return [cx + a * (sx * (ra - r) + r * math.cos(w)) + b * (sy * (rb - r) + r * math.sin(w))
                for sx, sy, deb in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)) for w in (math.radians(deb + 90 * k / n) for k in range(n + 1))]
    def efface(pts): d.polygon([tuple(v) for v in pts], fill=FOND)
    if materiel == "halteres":
        for co, po, s in ((c[3], c[4], -1), (c[6], c[7], 1)):
            a = (po - co) / np.linalg.norm(po - co); b = np.array([-a[1], a[0]]); b = b * np.sign(b[0]) * s      # vers la main ; vers le pouce
            q = po + a * m * .012; efface((q - b * m * .12, q + b * m * .17, q + b * m * .17 + a * m * .24, q - b * m * .12 + a * m * .24))
            ce = po + a * m * .068
            for q in (-1, 1):
                h = ce + b * q * m * .098; forme(rond(h, a, b, m * .072, m * .036, m * .012), FER)
                d.line([tuple(h + a * m * .052 - b * m * .012), tuple(h - a * m * .045 - b * m * .012)], fill=ACIER, width=t)
                forme(rond(h + b * q * m * .040, a, b, m * .050, m * .010, m * .006), FER)
            forme(rond(ce, b, a, m * .066, m * .014, m * .008), ACIER)
            forme([po - b * m * .030, po + b * m * .030, po + a * m * .040 + b * m * .043, po + a * m * .040 - b * m * .040], PAPIER)
            for i, q in enumerate((-.031, -.010, .011, .031)): forme(rond(ce + b * m * q + a * m * .004, a, b, m * (.036 if i in (1, 2) else .032), m * .0112, m * .011), PAPIER)
            forme(rond(ce + b * m * .014 - a * m * .034, b + a * .25, a, m * .032, m * .0115, m * .011), PAPIER)
    if materiel == "barre":
        X, V = np.array([1., 0]), np.array([0, 1.]); Y = (c[4][1] + c[7][1]) / 2 + m * .062; ce = np.array([(c[4][0] + c[7][0]) / 2, Y])
        for po, s in ((c[4], -1), (c[7], 1)): efface((po + X * s * m * .155 + V * m * .02, po - X * s * m * .055 + V * m * .02, po - X * s * m * .055 + V * m * .235, po + X * s * m * .155 + V * m * .235))
        forme(rond(ce, X, V, m * .60, m * .0135, m * .008), ACIER)
        for q in (-1, 1):
            h = ce + X * q * m * .515
            forme(rond(h, X, V, m * .020, m * .150, m * .010), FER); forme(rond(h + X * q * m * .036, X, V, m * .014, m * .115, m * .008), FER); forme(rond(h - X * q * m * .034, X, V, m * .012, m * .030, m * .006), ACIER)
            d.line([tuple(h - X * m * .006 - V * m * .12), tuple(h - X * m * .006 + V * m * .10)], fill=ACIER, width=t)
        for po in (c[4], c[7]):
            q0 = np.array([po[0], Y]); forme([po - X * m * .030 + V * m * .004, po + X * m * .030 + V * m * .004, q0 + X * m * .043 - V * m * .012, q0 - X * m * .043 - V * m * .012], PAPIER)
            for q in (-.031, -.010, .011, .031): forme(rond(q0 + X * m * q + V * m * .004, X, V, m * .0112, m * .030, m * .011), PAPIER)
    return g.resize((L, H), Image.LANCZOS)

if __name__ == "__main__":
    dessiner(int(sys.argv[1]), int(sys.argv[2]), sys.argv[4], sys.argv[5]).save(sys.argv[3])
