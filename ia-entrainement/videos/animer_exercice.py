# usage : animer_exercice.py <nom> <consigne> <étapes> <graine> [force LoRA] [décalage]   (lit prog/<nom>.cond, écrit prog/<nom>.latents)
import os, sys, time, torch
ICI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, ICI)
W = os.environ.get("WAN", os.path.expanduser("~/wan"))      # les modèles (telecharger.sh) et, dans prog/, ce qui est calculé
from safetensors.torch import load_file, save_file
import grand
torch.set_num_threads(4)
nom, cons, N, G = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
if os.path.exists(f"{W}/prog/{nom}.graine"): G = int(open(f"{W}/prog/{nom}.graine").read())      # un autre tirage pour celui-ci
force = float(sys.argv[5]) if len(sys.argv) > 5 else 1.; dec = float(sys.argv[6]) if len(sys.argv) > 6 else 5.
m = grand.charger(f"{W}/animate/Wan2.2-Animate-14B-Q8_0.gguf", f"{W}/animate/transformer/config.json",
                  f"{W}/animate/lightx2v_I2V_14B_480p_cfg_step_distill_rank64_bf16.safetensors" if force else None, force)
c = load_file(f"{W}/prog/{nom}.cond"); txt = load_file(f"{W}/consignes.safetensors")[cons]
e = torch.zeros(1, 512, 4096); e[0, :len(txt)] = txt.float()
F = int(c["n"][0]); vis = c["visage"].repeat(1, 1, F, 1, 1)
p = grand.Animer(m, e, c["image"], c["pose"], vis)
t = time.time(); etat = {"n": 0}
def suivi(i):
    etat["n"] += 1
    if etat["n"] in (1, 5, 20, 40): print("  bloc", etat["n"], round(time.time() - t), "s", flush=True)
garde = f"{W}/prog/{nom}.reprise"
x = grand.debruiter(p, (1, 16) + tuple(c["ref"].shape[2:]), c["ref"], N, dec, G, suivi, garde)
save_file({"x": x[:, :, 1:].contiguous()}, f"{W}/prog/{nom}.latents")
os.remove(garde); print("fini", round(time.time() - t), "s")
