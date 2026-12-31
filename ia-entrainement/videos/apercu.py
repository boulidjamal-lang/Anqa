# L'aperçu d'une vidéo pendant qu'elle se calcule (décodeur LightTAE, Apache 2.0), une demi-minute : animer_exercice.py écrit prog/<nom>.apercu à chaque étape.
# Dès la première (4 minutes), on voit la coiffure, les couleurs et de quel côté passent les bras. usage : apercu.py prog/<nom>.apercu…  -> <nom>-vite.jpg et .mp4
import os, sys, time, torch, numpy as np, imageio, json
import torch.nn.functional as F
from safetensors.torch import load_file
from PIL import Image
W = os.environ.get("WAN", os.path.expanduser("~/wan"))
class Petit:
    def __init__(s, f, pa): s.w = {k[8:]: v for k, v in load_file(f).items() if k.startswith("decoder.")}; s.pa = pa
    def c(s, n, x, p=1): return F.conv2d(x, s.w[n + ".weight"], s.w.get(n + ".bias"), padding=p)
    def mem(s, n, x):
        prec = s.etat.get(n); avant = torch.cat([torch.zeros_like(x[:1]) if prec is None else prec, x[:-1]]); s.etat[n] = x[-1:].clone()
        y = torch.cat([x, avant], 1)
        return F.relu(s.c(f"{n}.conv.4", F.relu(s.c(f"{n}.conv.2", F.relu(s.c(f"{n}.conv.0", y))))) + x)
    def decoder(s, z):          # z : T, C, h, l
        s.etat, out = {}, []
        for t in range(len(z)):
            x = torch.tanh(z[t:t + 1] / 3) * 3; x = F.relu(s.c("1", x))
            for a, blocs, g, n in ((None, (3, 4, 5), "7", "8"), (None, (9, 10, 11), "13", "14"), (None, (15, 16, 17), "19", "20")):
                for b in blocs: x = s.mem(str(b), x)
                x = F.interpolate(x, scale_factor=2); x = s.c(g + ".conv", x, 0)
                k = x.shape[1] // s.w[n + ".weight"].shape[1]
                x = s.c(n, x.reshape(-1, x.shape[1] // k, *x.shape[2:]))
            x = s.c("22", F.relu(x))
            if s.pa > 1: x = F.pixel_shuffle(x, s.pa)
            out.append(x)
        return torch.cat(out)[3:].clamp(0, 1)
if __name__ == "__main__":
    torch.set_num_threads(4)
    c = json.load(open(f"{W}/animate/vae/config.json")); moy, ec = (torch.tensor(c[k]).view(1, -1, 1, 1) for k in ("latents_mean", "latents_std"))
    d = Petit(f"{W}/tae/lighttaew2_1.safetensors", 1)
    for f in sys.argv[1:]:
        t = time.time(); z = load_file(f)["x"].float()[0].transpose(0, 1)
        with torch.inference_mode(): v = d.decoder(z * ec + moy)
        v = (v * 255).round().to(torch.uint8).permute(0, 2, 3, 1).numpy(); s = f.rsplit(".", 1)[0]
        imageio.mimwrite(s + "-vite.mp4", list(v), fps=20, codec="libx264", quality=8, macro_block_size=1, pixelformat="yuv420p")
        n = np.linspace(0, len(v) - 1, 8).round().astype(int); p = Image.fromarray(np.concatenate([v[i] for i in n], 1)); p.thumbnail((2000, 2000)); p.save(s + "-vite.jpg", quality=90)
        print(s.rsplit("/", 1)[1], v.shape, round(time.time() - t), "s", flush=True)
