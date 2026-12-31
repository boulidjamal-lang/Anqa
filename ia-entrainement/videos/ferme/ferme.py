# Les vidéos des exercices sur les deux cartes graphiques gratuites de Kaggle (T4). Le notebook lance ce programme, et le relance quand le dépôt change.
# Il lit ordre.txt (un exercice par ligne, « nom graine=5 » pour un autre tirage), calcule, agrandit, et envoie tout sur Hugging Face (<compte>/gestes) :
# images/ (ce que le modèle a dessiné), grandes/ (la même chose, quatre fois plus grand), poses/ (le geste demandé), planches/. L'assemblage avec le matériel se fait ailleurs (monter_lot.py).
# FERME_ESSAI=1 : la même chaîne sur processeur, deux blocs du modèle et une petite image, sans rien envoyer.
import os, re, sys, time, json, math, threading, subprocess, traceback, gc, glob, shutil, numpy as np, torch, torch.nn as nn, torch.nn.functional as F
ICI = os.path.dirname(os.path.abspath(__file__)); VIDEOS = os.path.dirname(ICI); W = os.environ["WAN"]; SORTIE = os.environ["SORTIE"]; ESSAI = bool(os.environ.get("FERME_ESSAI")); FIN = float(os.environ.get("FERME_FIN", time.time() + 3600))
P = W + "/prog/"; IMAGES = 29; FOND = (242, 234, 219); os.makedirs(P, exist_ok=True); [os.makedirs(f"{SORTIE}/{d}", exist_ok=True) for d in ("images", "grandes", "poses", "planches", "croquis")]
D0, D1 = ("cpu", "cpu") if ESSAI else ("cuda:0", "cuda:1"); DT = torch.float32 if ESSAI else torch.float16; BLOCS = int(os.environ.get("FERME_BLOCS", "40")); COUPE = BLOCS * 17 // 40; VERROU = [threading.Lock(), threading.Lock()]; _jl = threading.Lock(); MACHINE, COULEUR = [tuple(map(float, os.environ.get(k, d).split(","))) for k, d in (("FERME_MACHINE", "1,1,1"), ("FERME_COULEUR", "1,0,0"))]      # après chacune des trois premières étapes, le poids du croquis : hors du corps, et sur les muscles colorés
TEINTES = np.array([(235, 122, 95), (244, 187, 164)], np.int16)      # le corail du croquis (muscles_croquis)
def dire(*a):
    l = time.strftime("%H:%M:%S ", time.gmtime()) + " ".join(map(str, a)); print(l, flush=True)
    with _jl: open(SORTIE + "/journal.txt", "a").write(l + "\n")

# ---------------------------------------------------------------- le modèle : poids en entiers (Q8) sur les cartes, dépliés en f16 juste avant de servir
class Lineaire(nn.Module):
    def __init__(s, brut, biais, dev):
        super().__init__(); b = torch.from_numpy(np.array(brut)).to(dev).view(brut.shape[0], -1, 34); s.d = b[..., :2].contiguous().view(torch.float16)[..., 0].clone(); s.q = b[..., 2:].contiguous().view(torch.int8).clone(); s.biais = None if biais is None else biais.to(dev, torch.float32); s.A = s.B = None
    def poids(s, dt): return (s.q.to(dt) * s.d.to(dt)[..., None]).flatten(1)
    def poser(s, A, B):
        """La LoRA reste à côté des poids. La fondre et les réécrire en entiers ajoutait 3 % d'erreur à chaque bloc : dessins flous et pâles."""
        s.A, s.B = A.to(s.q.device, DT), B.to(s.q.device, DT)
    def forward(s, x): x = x.to(DT); y = F.linear(x, s.poids(DT), None if s.biais is None else s.biais.to(DT)); return y if s.A is None else y + F.linear(F.linear(x, s.A.to(DT)), s.B.to(DT))
def nom_diffusers(base):
    hors = {"img_emb.proj.0": "condition_embedder.image_embedder.norm1", "img_emb.proj.1": "condition_embedder.image_embedder.ff.net.0.proj", "img_emb.proj.3": "condition_embedder.image_embedder.ff.net.2", "img_emb.proj.4": "condition_embedder.image_embedder.norm2",
            "text_embedding.0": "condition_embedder.text_embedder.linear_1", "text_embedding.2": "condition_embedder.text_embedder.linear_2", "time_embedding.0": "condition_embedder.time_embedder.linear_1", "time_embedding.2": "condition_embedder.time_embedder.linear_2",
            "time_projection.1": "condition_embedder.time_proj", "head.head": "proj_out", "patch_embedding": "patch_embedding"}
    if base in hors: return hors[base]
    if not base.startswith("blocks."): return None
    n, q = base.split(".", 2)[1:]; q = "." + q.replace("self_attn", "attn1").replace("cross_attn", "attn2").replace("norm_k_img", "norm_added_k").replace("norm3", "norm2").replace("ffn.0", "ffn.net.0.proj").replace("ffn.2", "ffn.net.2")
    for a, b in ((".k_img", ".add_k_proj"), (".v_img", ".add_v_proj"), (".q", ".to_q"), (".k", ".to_k"), (".v", ".to_v"), (".o", ".to_out.0")):
        if q.endswith(a): q = q[: -len(a)] + b; break
    return f"blocks.{n}{q}"
def carte(n):
    """Sur quelle carte va ce morceau du modèle."""
    t = n.split("."); return D0 if (t[0] == "blocks" and int(t[1]) < COUPE) or (t[0] == "face_adapter" and int(t[1]) * 5 < COUPE) or t[0] not in ("blocks", "face_adapter", "norm_out", "proj_out", "scale_shift_table") else D1
def charger():
    from gguf import GGUFReader, GGMLQuantizationType as T, quants
    from accelerate import init_empty_weights
    from diffusers import WanAnimateTransformer3DModel
    from diffusers.loaders.single_file_utils import convert_wan_transformer_to_diffusers
    from safetensors import safe_open
    t0 = time.time(); r = GGUFReader(f"{W}/animate/Wan2.2-Animate-14B-Q8_0.gguf", "r"); L = list(r.tensors); etat = {}
    for i, t in enumerate(L):
        forme = [int(v) for v in reversed(t.shape)]; cle = f"comfy.gguf.orig_shape.{t.name}"
        if cle in r.fields: f = r.fields[cle]; forme = [int(f.parts[p][0]) for p in f.data]
        if t.tensor_type == T.Q8_0 and (".blocks." in "." + t.name or "fuser_blocks" in t.name) and len(forme) == 2: etat[t.name] = torch.stack([torch.full((forme[0],), i), torch.arange(forme[0])], 1)      # un repère : quel poids, quelles lignes
        elif t.tensor_type == T.BF16: etat[t.name] = torch.from_numpy(np.array(t.data)).view(torch.uint8).view(torch.bfloat16).float().reshape(forme)
        elif t.tensor_type in (T.F32, T.F16): etat[t.name] = torch.from_numpy(np.array(t.data)).float().reshape(forme)
        else: etat[t.name] = torch.from_numpy(quants.dequantize(np.array(t.data), t.tensor_type)).float().reshape(forme)
    etat = convert_wan_transformer_to_diffusers(etat); cfg = json.load(open(f"{W}/animate/transformer/config.json"))
    with init_empty_weights(include_buffers=False): m = WanAnimateTransformer3DModel.from_config(cfg)
    m.blocks = m.blocks[:BLOCS]; m.face_adapter = m.face_adapter[:(BLOCS + 4) // 5]; m.eval(); garder32 = ("time_embedder", "scale_shift_table", "norm1", "norm2", "norm3", "motion_encoder", "face_encoder")
    for n, x in list(m.named_modules()):
        rep = etat.get(n + ".weight")
        if not isinstance(x, nn.Linear) or rep is None or rep.dtype != torch.int64: continue
        t = L[int(rep[0, 0])]; l0, nl = int(rep[0, 1]), rep.shape[0]; d = t.data.reshape(-1, t.data.shape[-1])[l0:l0 + nl]; mod = Lineaire(d, etat.pop(n + ".bias", None), carte(n)); etat.pop(n + ".weight"); parent, feuille = n.rsplit(".", 1); p = m.get_submodule(parent)
        if isinstance(p, nn.ModuleList): p[int(feuille)] = mod
        else: setattr(p, feuille, mod)
    for n, _ in list(m.named_parameters()):
        v = etat[n]; v = v.float() if any(g in n for g in garder32) else v.to(DT); parent, feuille = n.rsplit(".", 1) if "." in n else ("", n); (m.get_submodule(parent) if parent else m)._parameters[feuille] = nn.Parameter(v.to(carte(n)), requires_grad=False)
    for n, b in list(m.named_buffers()): parent, feuille = n.rsplit(".", 1) if "." in n else ("", n); (m.get_submodule(parent) if parent else m)._buffers[feuille] = b.to(carte(n))
    vus = {}; modules = dict(m.named_modules())
    with safe_open(f"{W}/animate/lightx2v_I2V_14B_480p_cfg_step_distill_rank64_bf16.safetensors", "pt") as f:
        for c in f.keys():
            n = c.replace("diffusion_model.", "").replace("lora_A.", "lora_down.").replace("lora_B.", "lora_up.")
            for fin in (".lora_down.weight", ".lora_up.weight", ".diff_b", ".diff", ".alpha"):
                if n.endswith(fin): d = nom_diffusers(n[: -len(fin)]); break
            else: d = None
            if d in modules: vus.setdefault(d, {})[fin] = f.get_tensor(c).float()
    for n, d in vus.items():
        mod = modules[n]; dev = carte(n)
        if ".lora_down.weight" in d:
            A, B = d[".lora_down.weight"], d[".lora_up.weight"]; e = float(d[".alpha"]) / A.shape[0] if ".alpha" in d else 1.
            if isinstance(mod, Lineaire): mod.poser(A, B * e)
            else: mod.weight.data = (mod.weight.data.float() + e * (B @ A).to(dev)).to(mod.weight.dtype)
        if ".diff_b" in d:
            if isinstance(mod, Lineaire): mod.biais = mod.biais + d[".diff_b"].to(dev)
            else: mod.bias.data = (mod.bias.data.float() + d[".diff_b"].to(dev).reshape(mod.bias.shape)).to(mod.bias.dtype)
        if ".diff" in d: mod.weight.data = (mod.weight.data.float() + d[".diff"].to(dev).reshape(mod.weight.shape)).to(mod.weight.dtype)
    dire("modèle prêt en", round(time.time() - t0), "s ;", len(vus), "couches affinées", "" if ESSAI else [f"{torch.cuda.memory_allocated(d) / 2**30:.1f} Go" for d in (D0, D1)]); return m

class Atelier:
    """Tout ce qui reste en mémoire : le modèle coupé en deux, le codeur d'images, le petit codeur des poses, l'œil (CLIP), l'agrandisseur."""
    def __init__(s):
        from diffusers import AutoencoderKLWan
        from safetensors.torch import load_file
        s.m = charger(); s.vae = AutoencoderKLWan.from_pretrained(f"{W}/animate/vae", torch_dtype=torch.float32 if ESSAI else torch.float16).to(D0).eval(); c = s.vae.config; s.moy, s.ec = (torch.tensor(getattr(c, k)).view(1, 16, 1, 1, 1).to(D0) for k in ("latents_mean", "latents_std"))
        s.w = {k[8:]: v.to(D0).float() for k, v in load_file(f"{W}/tae/lighttaew2_1.safetensors").items() if k.startswith("encoder.")}; q = load_file(ICI + "/consigne.st")["animate"]; s.texte = torch.zeros(1, 512, 4096); s.texte[0, :len(q)] = q.float(); s.texte = s.texte.to(D0, DT); s.textes = consignes()
        from transformers import CLIPVisionModel
        s.oeil = None if ESSAI else CLIPVisionModel.from_pretrained(f"{W}/animate/image_encoder", torch_dtype=DT).to(D1).eval(); d = torch.load(W + "/agrandir/realesr-animevideov3.pth", map_location="cpu", weights_only=True); s.gros = {k: v.to(D0, DT) for k, v in d.get("params", d).items()}; s.unis, s.visages, s.vues = {}, {}, {}
        with torch.inference_mode(): s.mouv = s.m.motion_encoder(torch.full((1, 3, 512, 512), -1., device=D0))
    def consigne(s, nom):
        """La consigne écrite de cet exercice, ou la phrase générale."""
        t = s.textes.get(nom)
        if t is None: return s.texte
        x = torch.zeros(1, 512, 4096); x[0, :len(t)] = t.float(); return x.to(D0, DT)
    def coder(s, x): return ((s.vae.encode(x.to(D0, s.vae.dtype)).latent_dist.mode().float() - s.moy) / s.ec).float()
    def coder_film(s, im):
        """Un croquis animé -> ses latents ; si la carte est pleine, par morceaux."""
        x = torch.from_numpy(im.copy()).float().permute(3, 0, 1, 2)[None] / 127.5 - 1
        try: return s.coder(x)
        except RuntimeError as e:
            if "memory" not in str(e): raise
            dire("croquis codé par morceaux"); gc.collect(); torch.cuda.empty_cache(); s.vae.enable_tiling(); return s.coder(x)
    def decoder(s, z): v = s.vae.decode((z.to(D0).float() * s.ec + s.moy).to(s.vae.dtype), return_dict=False)[0].float(); assert torch.isfinite(v).all(), "image perdue"; return ((v[0].clamp(-1, 1) + 1) * 127.5).round().to(torch.uint8).permute(1, 2, 3, 0)
    def poses(s, x):
        w = s.w; C = lambda n, x, p=1, pas=1: F.conv2d(x, w[n + ".weight"], w.get(n + ".bias"), padding=p, stride=pas)
        def mem(n, x): y = torch.cat([x, torch.cat([torch.zeros_like(x[:1]), x[:-1]])], 1); return F.relu(C(f"{n}.conv.4", F.relu(C(f"{n}.conv.2", F.relu(C(f"{n}.conv.0", y))))) + x)
        x = F.relu(C("0", torch.cat([x, x[-1:].repeat((-len(x)) % 4, 1, 1, 1)])))
        for a, b, k, blocs in (("2", "3", 2, "4 5 6"), ("7", "8", 2, "9 10 11"), ("12", "13", 1, "14 15 16")):
            x = C(b, C(a + ".conv", x.reshape(len(x) // k, x.shape[1] * k, *x.shape[2:]), 0), 1, 2)
            for n in blocs.split(): x = mem(n, x)
        return (C("17", x).transpose(0, 1)[None] - s.moy) / s.ec
    def uni(s, n, h, l):
        """Les latents d'une vidéo grise : calculés en petit, le milieu répété."""
        if n not in s.unis: s.unis[n] = s.coder(torch.zeros(1, 3, n, 160, 160))
        rang = lambda k: torch.tensor([i if i < 8 else (i - k + 20 if i >= k - 8 else 10) for i in range(k)], device=D0); return s.unis[n][:, :, :, rang(h)][..., rang(l)]
    def agrandir(s, x):
        x = x.to(D0, DT).permute(2, 0, 1)[None] / 255; y = x; w = s.gros
        for i in range(0, 35):
            if f"body.{i}.bias" in w: y = F.conv2d(y, w[f"body.{i}.weight"], w[f"body.{i}.bias"], padding=1)
            else: y = F.prelu(y, w[f"body.{i}.weight"])
        return ((F.pixel_shuffle(y, 4) + F.interpolate(x, scale_factor=4, mode="nearest"))[0].float().clamp(0, 1) * 255).round().byte().permute(1, 2, 0).cpu().numpy()
    def conditions(s, a, im, cle):
        """a : l'image de départ ; im : les dessins de pose (images, H, L, 3)."""
        n = len(im); H, L = a.shape[:2]; h, l = H // 8, L // 8; T = 1 + (n - 1) // 4; px = lambda x: torch.from_numpy(x.copy()).float() / 127.5 - 1; v = {}
        with VERROU[0]:
            r = s.coder(px(a).permute(2, 0, 1)[None, :, None]); p = s.poses(torch.from_numpy(im.copy()).to(D0).permute(0, 3, 1, 2).float() / 255); un, ze = torch.ones(1, 4, 1, h, l, device=D0), torch.zeros(1, 4, T, h, l, device=D0)
            v["ref"] = torch.cat([torch.cat([un, r], 1), torch.cat([ze, s.uni(n, h, l)], 1)], 2); v["pose"] = s.m.pose_patch_embedding(p.to(DT)); v["forme"] = (1, 16, T + 1, h, l)
            if n not in s.visages: z = s.m.face_encoder(s.mouv.repeat(n, 1).view(1, n, -1).float()); s.visages[n] = torch.cat([torch.zeros_like(z[:, :1]), z], 1).to(DT)
        with VERROU[1]:
            if ESSAI: s.vues[cle] = torch.randn(1, 257, 1280)
            if cle not in s.vues:
                from PIL import Image; q = torch.from_numpy(np.array(Image.fromarray(a).resize((224, 224), Image.BICUBIC))).float() / 255      # pas cv2 : sans lissage, l'œil voit un dessin abîmé, et tout devient gris et haché
                q = (q - torch.tensor([.48145466, .4578275, .40821073])) / torch.tensor([.26862954, .26130258, .27577711]); s.vues[cle] = s.oeil(q.permute(2, 0, 1)[None].to(D1, DT), output_hidden_states=True).hidden_states[-2].to(D0)
        v["image"] = s.vues[cle]; v["visage"] = (s.visages[n], s.visages[n].to(D1)); return v
    def passe(s, x, v, sigma):
        m = s.m; vers = lambda z, d: z.to(d) if not isinstance(z, tuple) else tuple(k.to(d) for k in z)
        with VERROU[0]:
            e = torch.cat([x.to(D0), v["ref"]], 1); B, _, nt, h, l = e.shape; rot = m.rope(e); y = m.patch_embedding(e.to(DT)); y[:, :, 1:] = y[:, :, 1:] + v["pose"]; y = y.flatten(2).transpose(1, 2).contiguous()
            temb, tp, txt, img = m.condition_embedder(torch.tensor([sigma * 1000], device=D0), v.get("texte", s.texte), v["image"].to(DT), timestep_seq_len=None); tp = tp.unflatten(1, (6, -1)); txt = torch.cat([img, txt], 1).to(DT)
            for i in range(COUPE):
                y = m.blocks[i](y, txt, tp, rot)
                if i % 5 == 0: y = m.face_adapter[i // 5](y, v["visage"][0]) + y
            y, txt, tp, rot, temb = (vers(z, D1) for z in (y, txt, tp, rot, temb))
        with VERROU[1]:
            for i in range(COUPE, BLOCS):
                y = m.blocks[i](y, txt, tp, rot)
                if i % 5 == 0: y = m.face_adapter[i // 5](y, v["visage"][1]) + y
            a, e = (m.scale_shift_table + temb.unsqueeze(1)).chunk(2, dim=1); y = m.proj_out((m.norm_out(y.float()) * (1 + e) + a).to(DT)).float()
            y = y.reshape(B, nt, h // 2, l // 2, 1, 2, 2, -1).permute(0, 7, 1, 4, 2, 5, 3, 6).flatten(6, 7).flatten(4, 5).flatten(2, 3)
        return y.to(D0)

# ---------------------------------------------------------------- la chaîne : préparer (processeur), calculer (cartes), monter (processeur), envoyer
def depot(): subprocess.run(["git", "-C", VIDEOS, "pull", "-q", "--ff-only"], timeout=120, capture_output=True)
def travaux():
    """Les lignes d'ordre.txt : (clé, nom, graine). « graine=5 » : un autre tirage ; « v=2 » : le même, recalculé."""
    for l in open(ICI + "/ordre.txt"):
        t = l.split("#")[0].split()
        if not t: continue
        o = dict(x.split("=") for x in t[1:]); g = int(o.get("graine", 3)); yield t[0] + (f"-e{o['e']}" if "e" in o else "") + (f"-g{g}" if g != 3 else "") + (f"-v{o['v']}" if "v" in o else ""), t[0], g      # « e=1 » : dessiné en entier par l'IA, machine comprise
def faits(api, ou):
    try: return {f.rsplit("/", 1)[1][:-4] for f in api.list_repo_files(ou, repo_type="dataset") if f.startswith("grandes/")} if api else set()
    except Exception as e: dire("liste des gestes déjà faits :", repr(e)[:120]); return set()
def consignes():
    """Les consignes écrites des exercices de la liste (consignes_ia.py), encodées avant de charger le modèle : ce qui est fait reste sur le disque."""
    d = W + "/consignes"; os.makedirs(d, exist_ok=True); from safetensors.torch import load_file; return {os.path.basename(f)[:-3]: load_file(f)["t"] for f in glob.glob(d + "/*.st")}
def ecrire_consignes(pris):
    """À part, dans un programme qui rend toute la mémoire en partant."""
    d = W + "/consignes"; os.makedirs(d, exist_ok=True); N = list(dict.fromkeys(n for c, n, _ in travaux() if re.search(r"-e\d+", c) and c not in pris and not os.path.exists(f"{d}/{n}.st")))[:420]
    if not N: return
    t = time.time(); r = subprocess.run([sys.executable, VIDEOS + "/textes.py", "+" + d] + N, capture_output=True, text=True, timeout=3600); dire("consignes écrites :", len(N), "exercices,", round(time.time() - t), "s", "" if r.returncode == 0 else (r.stderr or r.stdout)[-600:])
class Ferme:
    def __init__(s, api, ou): s.api, s.ou = api, ou; s.pris = faits(api, ou) | {os.path.basename(f)[:-4] for f in glob.glob(SORTIE + "/grandes/*.mp4")}; s.v = threading.Lock(); s.vu = 0.; s.fils = []; s.arret = False; s.code = open(__file__).read(); s.actif = time.time(); s.rates = {}
    def suivant(s):
        with s.v:
            if time.time() - s.vu > 60 and not ESSAI: s.vu = time.time(); depot()
            if open(__file__).read() != s.code: s.arret = "neuf"
            if s.arret or time.time() > FIN: return None
            for cle, nom, g in travaux():
                if cle not in s.pris: s.pris.add(cle); s.actif = time.time(); return cle, nom, g
            return ()
    def un(s, at, cle, nom, g):
        t0 = time.time(); r = subprocess.run([sys.executable, ICI + "/preparer_ferme.py", nom, cle] + (["entier"] if re.search(r"-e\d+", cle) else []), capture_output=True, text=True, timeout=900, env=dict(os.environ, CUDA_VISIBLE_DEVICES="")); assert r.returncode == 0, "préparation : " + (r.stderr or r.stdout)[-900:]
        z = np.load(f"{P}{cle}-entrees.npz"); a, im = z["a"], z["im"]
        with torch.inference_mode():
            t1 = time.time(); v = at.conditions(a, im, str(z["cle"])); q = torch.linspace(1, 0, 5); q = [float(x) for x in 5 * q / (1 + 4 * q)]; bruit = x = torch.randn(v["forme"], generator=torch.Generator().manual_seed(g)).to(D0); k = None
            if "cr" in z:      # le croquis complet. L'IA dessine le corps d'elle-même (personnage et squelette) ; pour les mains, la machine et le fond, elle repart du croquis sous le même bruit à chaque étape, sauf la dernière, où elle reprend le tout ensemble ; la couleur des muscles du croquis ne passe qu'après la première : elle dit où ils sont, l'IA les dessine
                v["texte"] = at.consigne(nom); n, H, L = z["cr"].shape[:3]; cr = z["cr"].astype(np.int16)
                def bas(m): m = torch.from_numpy(m).float(); m = F.avg_pool2d(torch.cat([m[:1], m[1:].reshape(-1, 4, H, L).mean(1)])[:, None], 8)[:, 0]; return torch.cat([torch.zeros_like(m[:1]), m])[None, None].to(D0)
                libre = bas(z["libre"]); teinte = bas(np.logical_or.reduce([np.abs(cr - c).max(3) < 16 for c in TEINTES])); del cr
                with VERROU[0]: k = torch.cat([v["ref"][:, 4:, :1], at.coder_film(z["cr"])], 2).float()
            for i in range(4):
                u = at.passe(x, v, q[i]); assert torch.isfinite(u).all(), f"étape {i + 1}"; x = x + (q[i + 1] - q[i]) * u
                if k is not None and i < 3: w = (1 - libre) * MACHINE[i] + libre * teinte * COULEUR[i]; x = (1 - w) * x + w * ((1 - q[i + 1]) * k + q[i + 1] * bruit)
            with VERROU[0]:
                try: im = at.decoder(x[:, :, 1:])
                except RuntimeError as e:      # plus assez de place sur la carte : l'image se décode par morceaux
                    if "memory" not in str(e): raise
                    dire("décodage par morceaux"); gc.collect(); torch.cuda.empty_cache(); at.vae.enable_tiling(); im = at.decoder(x[:, :, 1:])
                petites = im.cpu().numpy(); grandes = [at.agrandir(k) for k in im]
        t2 = time.time(); os.remove(f"{P}{cle}-entrees.npz"); f = threading.Thread(target=s.ranger, args=(cle, petites, grandes, t0, t1, t2, z["cr"] if "cr" in z else None)); f.start(); s.fils.append(f)
    def ranger(s, cle, petites, grandes, t0, t1, t2, croquis=None):
        """Les images en fichiers vidéo presque sans perte, et une planche pour l'œil ; la grande en dernier : c'est elle qui dit que le geste est fait."""
        try:
            import imageio; from PIL import Image
            def video(d, im, crf, vite): imageio.mimwrite(f"{SORTIE}/{d}/{cle}.tmp.mp4", list(im), fps=20, codec="libx264", macro_block_size=1, pixelformat="yuv444p", output_params=["-crf", str(crf), "-preset", vite]); os.rename(f"{SORTIE}/{d}/{cle}.tmp.mp4", f"{SORTIE}/{d}/{cle}.mp4")
            if croquis is not None: video("croquis", croquis, 16, "fast")      # ce qu'on lui a demandé : pour vérifier, et pour enlever ce qu'il aurait inventé
            video("images", petites, 7, "slow"); n = len(petites) - 1; Image.fromarray(np.concatenate([petites[i] for i in (0, n // 4, n // 2, 3 * n // 4, n)], 1)).save(f"{SORTIE}/planches/{cle}.jpg", quality=88); video("grandes", grandes, 12, "veryfast")
            dire("FAIT", cle, f"{len(petites)} images {petites.shape[2]}x{petites.shape[1]},", os.path.getsize(f"{SORTIE}/grandes/{cle}.mp4") // 1024, "Ko ; préparé", round(t1 - t0), "s, calculé", round(t2 - t1), "s, rangé", round(time.time() - t2), "s")
        except Exception as e: dire("ÉCHEC du rangement", cle, repr(e)[:400])
    def ouvrier(s, at, i):
        while True:
            t = s.suivant()
            if t is None: return
            if not t: time.sleep(20); continue
            while sum(f.is_alive() for f in s.fils) > 5: time.sleep(2)      # la mémoire ne déborde pas
            try: s.un(at, *t)
            except Exception as e:
                dire("ÉCHEC", t[0], repr(e)[:900], traceback.format_exc()[-500:] if "préparation" not in repr(e) else ""); gc.collect(); ESSAI or torch.cuda.empty_cache(); s.rates[t[0]] = s.rates.get(t[0], 0) + 1
                if s.rates[t[0]] < 2 and "memory" in repr(e): s.pris.discard(t[0])
    def envoyer(s, message="gestes"):
        """Ce qui est parti s'efface ici : le dossier reste petit, un envoi fait une seule remise (Hugging Face en compte 128 par heure, puis refuse tout pendant un moment)."""
        if not s.api: return
        L = [f for f in glob.glob(SORTIE + "/*/*") if ".tmp" not in f]
        try: s.api.upload_folder(folder_path=SORTIE, repo_id=s.ou, repo_type="dataset", commit_message=message, ignore_patterns=["*.tmp*"])
        except Exception as e: dire("envoi :", repr(e)[:200]); return
        [os.remove(f) for f in L if os.path.exists(f)]
    def alleger(s):
        """À l'ouverture : ce que Hugging Face a déjà n'est pas renvoyé."""
        try: R = set(s.api.list_repo_files(s.ou, repo_type="dataset")); [os.remove(f) for f in glob.glob(SORTIE + "/*/*") if ".tmp" not in f and "/".join(f.split("/")[-2:]) in R]
        except Exception as e: dire("liste des fichiers déjà envoyés :", repr(e)[:120])
def principal():
    api = ou = None
    if not ESSAI:
        from huggingface_hub import HfApi
        api = HfApi(token=os.environ["HF_TOKEN"]); ou = api.whoami()["name"] + "/gestes"; api.create_repo(ou, repo_type="dataset", private=False, exist_ok=True); assert torch.cuda.device_count() >= 2, "il faut deux cartes : Settings › Accelerator › GPU T4 x2"
    f = Ferme(api, ou); api and f.alleger(); dire("ferme ouverte :", sum(c not in f.pris for c, _, _ in travaux()), "gestes à faire,", len(f.pris), "déjà faits"); ecrire_consignes(f.pris); at = Atelier(); O = [threading.Thread(target=f.ouvrier, args=(at, i)) for i in range(1 if ESSAI else 3)]; [o.start() for o in O]; t = time.time()
    while any(o.is_alive() for o in O):
        time.sleep(5)
        if time.time() - t > 200: f.envoyer(); t = time.time()
        if time.time() - f.actif > (30 if ESSAI else 2700): f.arret = f.arret or "fini"      # plus rien à faire depuis 45 minutes : on rend les cartes
    [x.join() for x in f.fils]; dire("ferme fermée", f.arret or "(heure)"); f.envoyer("fin"); return 3 if f.arret == "neuf" else 0
if __name__ == "__main__": sys.exit(principal())
