# Latents -> images -> mp4 (et une planche de 8 images). usage : decoder.py animate <images/s> <latents>…
import os, sys
ICI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, ICI)
W = os.environ.get("WAN", os.path.expanduser("~/wan"))      # les modèles (telecharger.sh) et, dans sorties/, ce qui est calculé
import sys, time, torch, numpy as np, imageio
from safetensors.torch import load_file
from diffusers import AutoencoderKLWan
modele, ips = sys.argv[1], int(sys.argv[2])
torch.set_num_threads(4)
vae = AutoencoderKLWan.from_pretrained(f"{W}/{modele}/vae", torch_dtype=torch.bfloat16).eval()
c = vae.config
moy = torch.tensor(c.latents_mean).view(1, -1, 1, 1, 1); ec = torch.tensor(c.latents_std).view(1, -1, 1, 1, 1)
for f in sys.argv[3:]:
    t = time.time()
    x = load_file(f)["x"].float() * ec + moy
    with torch.inference_mode():
        v = vae.decode(x.to(torch.bfloat16), return_dict=False)[0].float()
    v = ((v[0].clamp(-1, 1) + 1) * 127.5).round().to(torch.uint8).permute(1, 2, 3, 0).numpy()
    s = f.rsplit(".", 1)[0]
    if "prog/" in f: np.save(s + "-images.npy", v)      # sans compression, pour le montage avec le matériel
    imageio.mimwrite(s + ".mp4", list(v), fps=ips, codec="libx264", quality=9, macro_block_size=1, pixelformat="yuv420p")
    n = np.linspace(0, len(v) - 1, 8).round().astype(int)
    p = np.concatenate([v[i] for i in n], axis=1)
    from PIL import Image
    p = Image.fromarray(p); p.thumbnail((2000, 2000)); p.save(s + ".jpg", quality=90)
    print(s.rsplit("/", 1)[1], v.shape, round(time.time() - t), "s", flush=True)
