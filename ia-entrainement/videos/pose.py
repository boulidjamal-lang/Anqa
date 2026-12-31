# Repérer les articulations sur une image (DWPose, 133 points) et mesurer un mouvement sur une vidéo.
import os, sys
ICI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, ICI)
W = os.environ.get("WAN", os.path.expanduser("~/wan"))      # les modèles (telecharger.sh) et, dans sorties/, ce qui est calculé
import sys, json, numpy as np, cv2, onnxruntime as ort
_s = None
def session():
    global _s
    if _s is None:
        o = ort.SessionOptions(); o.intra_op_num_threads = int(os.environ.get("FILS", 4))
        _s = ort.InferenceSession(f"{W}/pose/dw-ll_ucoco_384.onnx", o, providers=["CPUExecutionProvider"])
    return _s
MOY, EC = np.array([123.675, 116.28, 103.53]), np.array([58.395, 57.12, 57.375])
def points(rvb, boite=None):
    """rvb : image H×L×3 (uint8). Rend 133×3 (x, y, confiance) dans l'image."""
    H, L = rvb.shape[:2]
    x0, y0, x1, y1 = boite or (0, 0, L, H)
    c = np.array([(x0 + x1) / 2, (y0 + y1) / 2], np.float32)
    l, h = (x1 - x0) * 1.05, (y1 - y0) * 1.05
    if l / h > 288 / 384: h = l * 384 / 288
    else: l = h * 288 / 384
    e = 288 / l
    M = np.array([[e, 0, 144 - e * c[0]], [0, e, 192 - e * c[1]]], np.float32)
    im = cv2.warpAffine(rvb, M, (288, 384), flags=cv2.INTER_LINEAR)
    x = ((im[..., ::-1].astype(np.float32) - MOY[::-1]) / EC[::-1]).transpose(2, 0, 1)[None].astype(np.float32)
    s = session()
    sx, sy = s.run(None, {s.get_inputs()[0].name: x})
    px, py = sx[0].argmax(1) / 2.0, sy[0].argmax(1) / 2.0
    conf = np.minimum(sx[0].max(1), sy[0].max(1))
    p = np.stack([(px - M[0, 2]) / e, (py - M[1, 2]) / e, conf], 1)
    return p
def corps20(p):
    """Les 20 points du corps dans l'ordre de Wan : nez, cou, épaule D, coude D, poignet D, épaule G…, orteils."""
    a = p[[0, 6, 6, 8, 10, 5, 7, 9, 12, 14, 16, 11, 13, 15, 2, 1, 4, 3, 17, 20]]
    b = p[[0, 5, 6, 8, 10, 5, 7, 9, 12, 14, 16, 11, 13, 15, 2, 1, 4, 3, 18, 21]]
    return (a + b) / 2
def angle(a, b, c):
    u, v = a[:2] - b[:2], c[:2] - b[:2]
    return float(np.degrees(np.arccos(np.clip(u @ v / (np.linalg.norm(u) * np.linalg.norm(v) + 1e-6), -1, 1))))
def lire(f):
    import imageio
    r = imageio.get_reader(f); v = [np.asarray(i)[..., :3] for i in r]; r.close(); return v
if __name__ == "__main__":
    for f in sys.argv[1:]:
        v = lire(f)
        P = np.stack([corps20(points(i)) for i in v])
        np.save(f.rsplit(".", 1)[0] + "-points.npy", P)
        s = lambda x: " ".join(f"{q:4.0f}" for q in x[:: max(1, len(x) // 12)])
        print(f.rsplit("/", 1)[1], len(v), "images")
        for nom, i in (("coude D", (2, 3, 4)), ("coude G", (5, 6, 7)), ("genou D", (8, 9, 10)), ("genou G", (11, 12, 13)), ("hanche D", (2, 8, 9)), ("hanche G", (5, 11, 12))):
            a = [angle(*q[list(i)]) for q in P]
            print(f"  {nom:9s} min {min(a):4.0f}  max {max(a):4.0f}  | {s(a)}")
        print("  confiance moyenne", round(float(P[..., 2].mean()), 2))
