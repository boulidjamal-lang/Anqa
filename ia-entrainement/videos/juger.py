# Une note pour chaque vidéo calculée : ce qui a l'air raté se regarde d'abord. Rien n'est refusé tout seul.
import numpy as np, cv2, pose
NOMS = "nez nuque épaule-d coude-d poignet-d épaule-g coude-g poignet-g hanche-d genou-d cheville-d hanche-g genou-g cheville-g œil-d œil-g oreille-d oreille-g orteils-g orteils-d".split()
def contour_blanc(im):
    """La part du tour du bonhomme où le fond touche du blanc au lieu de l'encre : au-delà d'un tiers, il est cerné de blanc."""
    a = im.astype(np.float32); fond = np.median(a[:12].reshape(-1, 3), 0); m = (np.abs(a - fond).max(2) < 12).astype(np.uint8); n, et = cv2.connectedComponents(m, connectivity=4); b = np.unique(np.concatenate([et[0], et[:, 0], et[:, -1]])); dehors = np.isin(et, b[b > 0])
    lisiere = (cv2.dilate(dehors.astype(np.uint8), np.ones((5, 5), np.uint8)) > 0) & ~dehors; return float(((a.min(2) > 246) & lisiere).sum() / max(lisiere.sum(), 1))
def tetes(im, e):
    """Combien de chevelures (e : pixels par mètre) : deux, et l'IA a ajouté quelqu'un."""
    a = im.astype(int); m = ((np.abs(a - (92, 62, 48)).max(2) < 36) & (a[..., 0] - a[..., 2] > 18)).astype(np.uint8); k = lambda x: np.ones((max(3, int(x * e)),) * 2, np.uint8); m = cv2.morphologyEx(cv2.morphologyEx(m, cv2.MORPH_CLOSE, k(.13)), cv2.MORPH_OPEN, k(.055))
    n, _, st, _ = cv2.connectedComponentsWithStats(m); A = sorted((int(x) for x in st[1:, 4]), reverse=True); return sum(x > max(.008 * e * e, .3 * A[0]) for x in A) if A else 0
def noter(images, v, poses):
    """images : ce que le modèle a dessiné ; v, poses : ce qui était demandé. -> l'écart moyen des articulations (cm), la pire, le contour blanc, la couleur qui change."""
    N = len(images); E = []; pire = (0, "")
    for t in (0, N // 4, N // 2, 3 * N // 4, N - 1):
        q = pose.corps20(pose.points(images[t])); w = v.corps(poses[t])
        ecarts = lambda q: np.mean([np.linalg.norm(q[k][:2] - w[k][:2]) for k in range(2, 14) if q[k][2] >= .4 and w[k][2] > 0] or [0]); r = q[[0, 1, 5, 6, 7, 2, 3, 4, 11, 12, 13, 8, 9, 10, 15, 14, 17, 16, 19, 18]]; q = r if ecarts(r) < ecarts(q) else q      # de dos, le détecteur échange parfois la gauche et la droite
        for k in (2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13):
            if q[k][2] < .4 or w[k][2] <= 0 or not (0 <= w[k][0] < images[t].shape[1] and 0 <= w[k][1] < images[t].shape[0]): continue
            e = float(np.linalg.norm(q[k][:2] - w[k][:2]) / v.e * 100); E.append(e); pire = max(pire, (e, f"{NOMS[k]} image {t}"))
    coul = lambda im: float(((im[..., 0].astype(int) - im[..., 2]) > 60).mean()); c0, c1 = coul(images[0]), coul(images[-1])
    return dict(ecart=round(float(np.mean(E)), 1) if E else None, vus=len(E), pire=round(pire[0], 1), ou=pire[1], blanc=round(max(contour_blanc(images[t]) for t in (0, N // 2, N - 1)), 2), couleur=round(c1 / max(c0, 1e-4), 2), tetes=min(tetes(images[t], v.e) for t in (0, N // 2, N - 1)))
