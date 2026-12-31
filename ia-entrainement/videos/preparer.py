# Ce que Wan-Animate reçoit : l'image du personnage, le squelette animé, le visage. Tout est encodé ici (petit VAE 2.1 + CLIP) et gardé dans un fichier.
# usage : preparer.py <nom> <image> <largeur> <hauteur> <images> <curl|squat|squat-barre> [tour°] [échelle] [agrandir]
import os, sys
ICI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, ICI)
W = os.environ.get("WAN", os.path.expanduser("~/wan"))      # les modèles (telecharger.sh) et, dans sorties/, ce qui est calculé
import sys, time, os, numpy as np, torch
from PIL import Image
from safetensors.torch import save_file, load_file
import pose, mouvement as mv
nom, fichier, L, H, F, geste = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), int(sys.argv[5]), sys.argv[6]
tour = float(sys.argv[7]) if len(sys.argv) > 7 else 0.; zoom = float(sys.argv[8]) if len(sys.argv) > 8 else 1.
torch.set_num_threads(4); BF = torch.bfloat16; t0 = time.time()
grande = Image.open(fichier).convert("RGB"); im = grande if grande.size == (L, H) else grande.resize((L, H), Image.LANCZOS)
a = np.asarray(im); P = pose.points(a); ref = pose.corps20(P)
# ---- le squelette, aux proportions du personnage et posé au même endroit
sol = (ref[10][1] + ref[13][1]) / 2; ech = (sol - ref[0][1]) / (1.80 * .93 - .085)
c = mv.Corps(1.80); s = sol + c.cheville * ech
cam = mv.Camera(ech, (ref[8][0] + ref[11][0]) / 2, s); mv.ajuster(c, cam, ref)
cote = float(sys.argv[9]) if len(sys.argv) > 9 else 0.
cam = mv.Camera(ech * zoom, (L / 2 if tour else cam.cx) + cote, s - (H * .02 if tour else 0), tour=tour)
seq = mv.curl(c, F) if geste == "curl" else mv.souleve(c, F) if geste == "souleve" else mv.squat(c, F, barre="barre" in geste)
images = [mv.dessiner(L, H, cam.voir(J), [cam.voir(m) for m in M]) for J, M in seq]
np.save(f"{W}/sorties/{nom}-voulu.npy", np.stack([cam.voir(J) for J, _ in seq]))
n = np.linspace(0, F - 1, 7).round().astype(int)
b = np.concatenate([a] + [images[i] for i in n], 1); v = Image.fromarray(b); v.thumbnail((2000, 2000)); v.save(f"{W}/sorties/{nom}-entrees.png")
# ---- le visage : un carré autour de la tête, toujours le même (visage neutre, regard devant)
vis = P[23:91, :2]; x0, y0 = vis.min(0); x1, y1 = vis.max(0); cx, cy, r = (x0 + x1) / 2, (y0 + y1) / 2, max(x1 - x0, y1 - y0) * .72
e = grande.width / L; visage = np.asarray(grande.crop(tuple(round(v * e) for v in (cx - r, cy - r, cx + r, cy + r))).resize((512, 512), Image.LANCZOS))
Image.fromarray(visage).save(f"{W}/sorties/{nom}-visage.png")
px = lambda x: torch.from_numpy(np.asarray(x)).float() / 127.5 - 1
# ---- CLIP
from transformers import CLIPVisionModel, CLIPImageProcessor
ip = CLIPImageProcessor.from_pretrained(f"{W}/animate/image_processor")
clip = CLIPVisionModel.from_pretrained(f"{W}/animate/image_encoder", dtype=torch.float32).eval()
# comme le code de Wan : l'image entière ramenée à 224 x 224, sans recadrer (le recadrage couperait la tête et les pieds)
with torch.inference_mode(): image = clip(**ip(images=im.resize((224, 224), Image.BICUBIC), return_tensors="pt"), output_hidden_states=True).hidden_states[-2]
del clip; print("CLIP", tuple(image.shape), round(time.time() - t0), "s", flush=True)
# ---- VAE
from diffusers import AutoencoderKLWan
vae = AutoencoderKLWan.from_pretrained(f"{W}/animate/vae", torch_dtype=BF).eval()
moy = torch.tensor(vae.config.latents_mean).view(1, 16, 1, 1, 1); inv = 1 / torch.tensor(vae.config.latents_std).view(1, 16, 1, 1, 1)
def coder(x):
    with torch.inference_mode(): return (vae.encode(x.to(BF)).latent_dist.mode().float() - moy) * inv
r = coder(px(a).permute(2, 0, 1)[None, :, None]); print("image codée", round(time.time() - t0), "s", flush=True)
p = coder(px(np.stack(images)).permute(3, 0, 1, 2)[None]); print("squelette codé", tuple(p.shape), round(time.time() - t0), "s", flush=True)
vide = f"{W}/sorties/vide-{L}x{H}x{F}.st"
if os.path.exists(vide): z = load_file(vide)["z"]
else: z = coder(torch.zeros(1, 3, F, H, L)); save_file({"z": z.contiguous()}, vide)
T, h, l = p.shape[2:]
ref20 = torch.cat([torch.cat([torch.ones(1, 4, 1, h, l), r], 1), torch.cat([torch.zeros(1, 4, T, h, l), z], 1)], 2)
save_file({"ref": ref20.contiguous(), "pose": p.contiguous(), "image": image.contiguous(), "visage": (torch.full((1, 3, 1, 512, 512), -1.) if "SANS_VISAGE" in os.environ else px(visage).permute(2, 0, 1)[None, :, None]).contiguous(), "n": torch.tensor([F])}, f"{W}/sorties/{nom}.cond")
print("prêt", tuple(ref20.shape), round(time.time() - t0), "s")
