# Une note pour chaque vidéo calculée : ce qui a l'air raté se regarde d'abord. Rien n'est refusé tout seul.
import numpy as np, cv2, pose
NOMS = "nez nuque épaule-d coude-d poignet-d épaule-g coude-g poignet-g hanche-d genou-d cheville-d hanche-g genou-g cheville-g œil-d œil-g oreille-d oreille-g orteils-g orteils-d".split()
def contour_blanc(im):
    """La part du tour du bonhomme où le fond touche du blanc au lieu de l'encre : au-delà d'un tiers, il est cerné de blanc."""
    a = im.astype(np.float32); fond = np.median(a[:12].reshape(-1, 3), 0); m = (np.abs(a - fond).max(2) < 12).astype(np.uint8); n, et = cv2.connectedComponents(m, connectivity=4); b = np.unique(np.concatenate([et[0], et[:, 0], et[:, -1]])); dehors = np.isin(et, b[b > 0])
    lisiere = (cv2.dilate(dehors.astype(np.uint8), np.ones((5, 5), np.uint8)) > 0) & ~dehors; return float(((a.min(2) > 246) & lisiere).sum() / max(lisiere.sum(), 1))
def tetes(im, e):
    """Combien de chevelures (e : pixels par mètre) : deux, et l'IA a ajouté quelqu'un."""
    a = im.astype(int); m = ((np.abs(a - (86, 58, 46)).max(2) < 34) & (a[..., 0] - a[..., 2] > 18) & (a[..., 0] - a[..., 2] < 58) & (a[..., 0] - a[..., 1] < 42)).astype(np.uint8); k = lambda x: np.ones((max(3, int(x * e)),) * 2, np.uint8); brut = m; m = cv2.morphologyEx(cv2.morphologyEx(m, cv2.MORPH_CLOSE, k(.13)), cv2.MORPH_OPEN, k(.055))
    n, et, st, ce = cv2.connectedComponentsWithStats(m); T = [i for i in sorted(range(1, n), key=lambda i: -st[i, 4]) if brut[et == i].mean() > .28]; G = []      # une chevelure est pleine ; le bord d'un muscle en couleur n'est qu'un fil
    for i in T:      # la barbe et les cheveux d'une même tête ne comptent qu'une fois
        if st[i, 4] > max(.008 * e * e, .3 * st[T[0], 4]) and all(np.linalg.norm(ce[i] - ce[j]) > .36 * e for j in G): G.append(i)
    return len(G)
OS = ((1, 2), (2, 3), (3, 4), (1, 5), (5, 6), (6, 7), (1, 8), (8, 9), (9, 10), (1, 11), (11, 12), (12, 13), (8, 11), (10, 19), (13, 18))
def rouge(im): a = im.astype(int); return (a[..., 0] - a[..., 2] > 75) & (a[..., 0] > 150) & (a[..., 1] < 200)
def loin_du_corps(im, v, p):
    """Ce qui est dessiné à plus de 23 cm de tout os, en cm² : une caisse, un banc que l'IA a ajouté (les taches à part, l'assemblage les enlève)."""
    a = im.astype(np.float32); m = np.abs(a - np.median(a[:12].reshape(-1, 3), 0)).max(2) > 40; n, et, st, _ = cv2.connectedComponentsWithStats(cv2.morphologyEx(m.astype(np.uint8), cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))); m = m & (et == 1 + int(np.argmax(st[1:, 4]))) if n > 1 else m; g = np.full(m.shape, 255, np.uint8); xy = lambda P: [tuple(np.int32(np.clip(x[:2], -9999, 9999)).tolist()) for x in v.voir(np.asarray(P))]; J = xy(p.J)
    for i, j in OS: cv2.line(g, J[i], J[j], 0, 1)
    cv2.circle(g, xy([p.tete])[0], int(.10 * v.e), 0, -1); [cv2.circle(g, x, 2, 0, -1) for M in p.M for x in xy(M)]
    k = (m & (cv2.distanceTransform(g, cv2.DIST_L2, 5) > .23 * v.e)).astype(np.uint8); return float(cv2.morphologyEx(k, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8)).sum() / v.e ** 2 * 1e4)
def gris_lisse(im):
    """La part du bonhomme remplie de gris uni : le nôtre est blanc à traits d'encre ; au-delà de 2 %, l'IA a changé de dessin, et souvent de personnage."""
    a = im.astype(np.float32); m = np.abs(a - np.median(a[:12].reshape(-1, 3), 0)).max(2) > 18; g = a.mean(2); y = cv2.blur(g, (5, 5)); lisse = cv2.blur(g * g, (5, 5)) - y * y < 120; return float((m & lisse & (a.max(2) - a.min(2) < 26) & (g > 70) & (g < 222)).sum() / max(m.sum(), 1))
def taches(im, v, p):
    """Les couleurs qui ne sont pas les nôtres (un reflet bleu, un trait violet), et les pavés d'encre bleu-noir sur le buste, en cm²."""
    k = lambda c: cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (max(2, round(c * v.e)),) * 2); cm = lambda m, c: float(cv2.morphologyEx(m.astype(np.uint8), cv2.MORPH_OPEN, k(c)).sum() / v.e ** 2 * 1e4); h = cv2.cvtColor(im, cv2.COLOR_RGB2HSV); a = im.astype(int); yy, xx = np.mgrid[0:im.shape[0], 0:im.shape[1]]; pt = lambda P: v.voir(P)[0][:2]
    t, b, n = pt(p.tete), pt((p.J[8] + p.J[11]) / 2), pt(p.J[1]); u = n - b; w = np.clip(((xx - b[0]) * u[0] + (yy - b[1]) * u[1]) / max(float(u @ u), 1), 0, 1); loin = (xx - t[0]) ** 2 + (yy - t[1]) ** 2 > (.24 * v.e) ** 2; buste = (xx - b[0] - w * u[0]) ** 2 + (yy - b[1] - w * u[1]) ** 2 < (.21 * v.e) ** 2
    return cm((h[..., 0] > 40) & (h[..., 0] < 165) & (h[..., 1] > 50) & (h[..., 2] > 45) & loin, .010), cm((a.mean(2) < 80) & (a[..., 2] - a[..., 0] >= 2) & loin & buste, .024)
def articulations(im):
    """Les articulations vues par le détecteur ; il lit mal un homme couché : on lui montre aussi l'image tournée, et on garde la lecture la plus complète."""
    H, L = im.shape[:2]; vus = lambda q: int((q[2:14, 2] >= .4).sum()); q = pose.corps20(pose.points(im))
    if vus(q) < 11 and L > 1.2 * H:
        for k in (1, 3):
            r = pose.corps20(pose.points(np.ascontiguousarray(np.rot90(im, k)))).copy(); x, y = r[:, 0].copy(), r[:, 1].copy(); r[:, 0], r[:, 1] = (L - 1 - y, x) if k == 1 else (y, H - 1 - x); q = r if vus(r) > vus(q) else q
    return q
def noter(images, v, poses):
    """images : ce que le modèle a dessiné ; v, poses : ce qui était demandé. -> l'écart moyen des articulations (cm), la pire, le contour blanc, la couleur qui change."""
    N = len(images); E = []; pire = (0, "")
    for t in (0, N // 4, N // 2, 3 * N // 4, N - 1):
        q = articulations(images[t]); w = v.corps(poses[t])
        ecarts = lambda q: np.mean([np.linalg.norm(q[k][:2] - w[k][:2]) for k in range(2, 14) if q[k][2] >= .4 and w[k][2] > 0] or [0]); r = q[[0, 1, 5, 6, 7, 2, 3, 4, 11, 12, 13, 8, 9, 10, 15, 14, 17, 16, 19, 18]]; q = r if ecarts(r) < ecarts(q) else q      # de dos, le détecteur échange parfois la gauche et la droite
        for k in (2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13):
            if q[k][2] < .4 or w[k][2] <= 0 or not (0 <= w[k][0] < images[t].shape[1] and 0 <= w[k][1] < images[t].shape[0]): continue
            e = float(np.linalg.norm(q[k][:2] - w[k][:2]) / v.e * 100); E.append(e); pire = max(pire, (e, f"{NOMS[k]} image {t}"))
    coul = lambda im: float(((im[..., 0].astype(int) - im[..., 2]) > 60).mean()); c0, c1 = coul(images[0]), coul(images[-1])
    T = [taches(np.asarray(images[t]), v, poses[t]) for t in (0, N // 2, N - 1)]
    return dict(ecart=round(float(np.mean(E)), 1) if E else None, vus=len(E), pire=round(pire[0], 1), ou=pire[1], blanc=round(max(contour_blanc(images[t]) for t in (0, N // 2, N - 1)), 2), couleur=round(c1 / max(c0, 1e-4), 2), tetes=min(tetes(images[t], v.e) for t in (0, N // 2, N - 1)),
                rouge=round(max(rouge(images[t]).sum() for t in (0, N // 2, N - 1)) / v.e ** 2 * 1e4), loin=round(float(np.median([loin_du_corps(images[t], v, poses[t]) for t in (0, N // 2, N - 1)]))), gris=round(float(np.median([gris_lisse(images[t]) for t in (0, N // 2, N - 1)])), 3), bleu=round(float(np.median([x[0] for x in T]))), noir=round(float(np.median([x[1] for x in T]))))
def noter_entier(images, croquis, v, poses, cadre):
    """Un dessin fait en entier par l'IA, comparé au croquis demandé : les articulations (cm), ce qui manque de la machine, ce qui a été inventé, les têtes, la couleur."""
    N, H, L = images.shape[:3]; m = min(L / (cadre[1] - cadre[0]), H / (cadre[3] - cadre[2])); mx, my = (L - (cadre[1] - cadre[0]) * m) / 2, (H - (cadre[3] - cadre[2]) * m) / 2; E = []; pire = (0, ""); fond = np.array((242, 234, 219), np.float32); K = (0, N // 4, N // 2, 3 * N // 4, N - 1); manque, invente, meme = [], [], []; r = lambda c: cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * max(1, int(c * m)) + 1,) * 2)
    def placer(a): a = np.array(a, float); a[:, 0] = ((a[:, 0] - v.ox) / v.e - cadre[0]) * m + mx; a[:, 1] = (cadre[3] - (v.oy - a[:, 1]) / v.e) * m + my; return a
    for t in K:
        q = articulations(images[t]); w = placer(v.corps(poses[t])); ecarts = lambda q: np.mean([np.linalg.norm(q[k][:2] - w[k][:2]) for k in range(2, 14) if q[k][2] >= .4 and w[k][2] > 0] or [0]); x = q[[0, 1, 5, 6, 7, 2, 3, 4, 11, 12, 13, 8, 9, 10, 15, 14, 17, 16, 19, 18]]; q = x if ecarts(x) < ecarts(q) else q
        for k in range(2, 14):
            if q[k][2] >= .4 and w[k][2] > 0 and 0 <= w[k][0] < L and 0 <= w[k][1] < H: e = float(np.linalg.norm(q[k][:2] - w[k][:2]) / m * 100); E.append(e); pire = max(pire, (e, f"{NOMS[k]} image {t}"))
        a = images[t].astype(np.float32); f = np.median(a[:12].reshape(-1, 3), 0); ia = (np.abs(a - f).max(2) > 24).astype(np.uint8); cr = croquis[t].astype(np.float32); de = (np.abs(cr - fond).max(2) > 14).astype(np.uint8); fonte = ((cr.max(2) < 118) & (cr.max(2) - cr.min(2) < 40) & (cr.max(2) > 50)).astype(np.uint8); fonte = cv2.morphologyEx(fonte, cv2.MORPH_OPEN, r(.012))
        manque.append(float((fonte & (cv2.dilate(ia, r(.012)) == 0)).sum() / max(fonte.sum(), 1)) if fonte.sum() > 60 else 0.); invente.append(float((ia & (cv2.dilate(de, r(.05)) == 0)).sum() / max(ia.sum(), 1))); meme.append(float((ia & de).sum() / max((ia | de).sum(), 1)))
    rg = [rouge(images[t]).sum() / m ** 2 * 1e4 for t in (0, N // 2, N - 1)]; dem = [(np.abs(croquis[t].astype(int) - np.array((235, 122, 95))).max(2) < 24).astype(np.uint8) for t in (0, N // 2, N - 1)]      # la couleur demandée dans le croquis (muscles_croquis.py), et ce qu'il en reste au même endroit
    teinte = [float((rouge(images[t]).astype(np.uint8) & cv2.dilate(d, r(.03))).sum() / d.sum()) for t, d in zip((0, N // 2, N - 1), dem) if d.sum() > .0012 * m * m]
    return dict(ecart=round(float(np.mean(E)), 1) if E else None, vus=len(E), pire=round(pire[0], 1), ou=pire[1], manque=round(max(manque), 2), invente=round(max(invente), 2), meme=round(min(meme), 2), tetes=min(tetes(images[t], m) for t in (0, N // 2, N - 1)), rouge=round(max(rg)), couleur=round(rg[-1] / max(rg[0], 1), 2), teinte=round(float(np.mean(teinte)), 2) if teinte else None, entier=True)
def douteuse(n):
    """Ce qui cloche dans une note, ou rien."""
    if n.get("entier"): return ", ".join(x for x, c in ((f"{n['tetes']} têtes", n["tetes"] > 1), ("corps méconnaissable", n["vus"] < 24), (f"geste à {n['ecart']} cm", (n["ecart"] or 0) > 11), (f"machine : {round(100 * n['manque'])} % manquent", n["manque"] > .12), (f"inventé : {round(100 * n['invente'])} %", n["invente"] > .06), (f"silhouette à {n['meme']}", n["meme"] < .72), ("muscle sans couleur", n["rouge"] < 40 or n.get("teinte") is not None and n["teinte"] < .4)) if c)
    r = []; n["tetes"] > 1 and r.append(f"{n['tetes']} têtes"); n["vus"] < 24 and r.append("corps méconnaissable"); (n["ecart"] or 0) > 11 and r.append(f"geste à {n['ecart']} cm"); n["blanc"] > .10 and r.append("contour blanc"); not .15 < n["couleur"] < 6 and r.append("couleur qui change"); n.get("rouge", 99) < 40 and r.append("muscle sans couleur"); n.get("gris", 0) > .03 and r.append("autre dessin"); n.get("bleu", 0) > 35 and r.append("tache de couleur"); n.get("noir", 0) > 110 and r.append("pavé noir"); return ", ".join(r)
