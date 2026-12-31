# Le grand modèle (Wan 2.2 Animate 14B, GGUF Q8_0) sur processeur : les poids restent sur le disque, chaque couche est lue juste avant de
# servir puis calculée en bf16 (AMX). La mémoire ne porte donc que les activations.
import os, sys
ICI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, ICI)
W = os.environ.get("WAN", os.path.expanduser("~/wan"))      # les modèles (telecharger.sh) et, dans sorties/, ce qui est calculé
import ctypes, json, os, time, numpy as np, torch, torch.nn as nn, torch.nn.functional as F
from concurrent.futures import ThreadPoolExecutor
from safetensors import safe_open
from safetensors.torch import load_file, save_file
from gguf import GGUFReader, GGMLQuantizationType as T, quants
from accelerate import init_empty_weights
BF = torch.bfloat16
_l = ctypes.CDLL(f"{ICI}/libq8.so"); _l.q8_bf16.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_int64]
_ex = ThreadPoolExecutor(4)

class Disque:
    """Les poids dans le fichier, dans l'ordre où ils servent ; demande les suivants au disque pendant que la couche se calcule."""
    def __init__(s, chemin):
        s.fd = os.open(chemin, os.O_RDONLY); s.suite, s.tampon = [], None
    def inscrire(s, off, n): s.suite.append((off, n)); return len(s.suite) - 1
    def avance(s, k, devant=6):
        off, n = s.suite[(k + devant) % len(s.suite)]
        os.posix_fadvise(s.fd, off, n, os.POSIX_FADV_WILLNEED)

class LineaireQ8(nn.Module):
    def __init__(s, disque, donnees, off, l_in, l_out, biais):
        super().__init__()
        s.d, s.q, s.forme = disque, donnees, (l_out, l_in)
        s.k = disque.inscrire(off, donnees.nbytes)
        s.biais, s.lora = None if biais is None else biais.to(BF), None
        n = l_out * l_in
        if disque.tampon is None or disque.tampon.numel() < n: disque.tampon = torch.empty(n, dtype=BF)
    def poids(s):
        s.d.avance(s.k)
        n = s.forme[0] * s.forme[1] // 32; p = -(-n // 4); src, dst = s.q.ctypes.data, s.d.tampon.data_ptr()
        list(_ex.map(lambda i: _l.q8_bf16(src + 34 * p * i, dst + 64 * p * i, min(p, n - p * i)), range(4)))
        return s.d.tampon[: s.forme[0] * s.forme[1]].view(s.forme)
    def forward(s, x):
        x = x.to(BF)
        y = F.linear(x, s.poids(), s.biais)
        if s.lora is not None:
            A, B = s.lora
            y = y + F.linear(F.linear(x, A), B)
        return y

def charger(gguf, config, lora=None, force=1.0, classe=None):
    from diffusers.loaders.single_file_utils import convert_wan_transformer_to_diffusers
    if classe is None: from diffusers import WanAnimateTransformer3DModel as classe
    t0 = time.time(); r = GGUFReader(gguf, "r"); L = list(r.tensors)
    etat = {}
    for i, t in enumerate(L):
        forme = [int(v) for v in reversed(t.shape)]
        cle = f"comfy.gguf.orig_shape.{t.name}"
        if cle in r.fields: f = r.fields[cle]; forme = [int(f.parts[p][0]) for p in f.data]
        if t.tensor_type == T.Q8_0 and (".blocks." in "." + t.name or "fuser_blocks" in t.name) and len(forme) == 2:
            etat[t.name] = torch.stack([torch.full((forme[0],), i), torch.arange(forme[0])], 1)      # un repère : quel poids, quelles lignes
        elif t.tensor_type == T.BF16:
            etat[t.name] = torch.from_numpy(np.array(t.data)).view(torch.uint8).view(BF).float().reshape(forme)
        elif t.tensor_type in (T.F32, T.F16):
            etat[t.name] = torch.from_numpy(np.array(t.data)).float().reshape(forme)
        else:
            etat[t.name] = torch.from_numpy(quants.dequantize(np.array(t.data), t.tensor_type)).float().reshape(forme)
    etat = convert_wan_transformer_to_diffusers(etat)
    with init_empty_weights(include_buffers=False): m = classe.from_config(json.load(open(config)))
    m.eval(); disque = Disque(gguf)
    garder32 = ("time_embedder", "scale_shift_table", "norm1", "norm2", "norm3", "motion_encoder", "face_encoder")
    # les couches des blocs, dans l'ordre d'exécution
    ordre = []
    for i in range(len(m.blocks)):
        ordre.append(f"blocks.{i}")
        if hasattr(m, "face_adapter") and i % 5 == 0 and i // 5 < len(m.face_adapter): ordre.append(f"face_adapter.{i // 5}")
    rang = {p: k for k, p in enumerate(ordre)}
    noms = [n for n, x in m.named_modules() if isinstance(x, nn.Linear) and etat.get(n + ".weight") is not None and etat[n + ".weight"].dtype == torch.int64]
    noms.sort(key=lambda n: rang[".".join(n.split(".")[:2])])      # tri stable : l'ordre interne du bloc est gardé
    for n in noms:
        rep = etat.pop(n + ".weight"); t = L[int(rep[0, 0])]; l0, nl = int(rep[0, 1]), rep.shape[0]
        d = t.data; d = d.reshape(-1, d.shape[-1])[l0:l0 + nl]
        off = int(t.data_offset) + l0 * d.shape[-1]
        parent, feuille = n.rsplit(".", 1)
        mod = LineaireQ8(disque, d, off, d.shape[-1] // 34 * 32, nl, etat.pop(n + ".bias", None))
        p = m.get_submodule(parent)
        if isinstance(p, nn.ModuleList): p[int(feuille)] = mod
        else: setattr(p, feuille, mod)
    reste = [n for n, _ in m.named_parameters() if n not in etat]
    assert not reste, reste[:10]
    en_trop = [k for k in etat if k not in dict(m.named_parameters())]
    print("poids lus du disque :", len(noms), "| en mémoire :", len(etat), "| ignorés :", en_trop[:6], flush=True)
    for n, _ in list(m.named_parameters()):
        v = etat[n]; v = v if any(g in n for g in garder32) else v.to(BF)
        parent, feuille = n.rsplit(".", 1) if "." in n else ("", n)
        p = m.get_submodule(parent) if parent else m
        assert tuple(getattr(p, feuille).shape) == tuple(v.shape), (n, getattr(p, feuille).shape, v.shape)
        p._parameters[feuille] = nn.Parameter(v, requires_grad=False)
    if lora: poser_lora(m, lora, force)
    print("modèle prêt en", round(time.time() - t0), "s", flush=True)
    return m

HORS_BLOCS = {"img_emb.proj.0": "condition_embedder.image_embedder.norm1", "img_emb.proj.1": "condition_embedder.image_embedder.ff.net.0.proj",
              "img_emb.proj.3": "condition_embedder.image_embedder.ff.net.2", "img_emb.proj.4": "condition_embedder.image_embedder.norm2",
              "text_embedding.0": "condition_embedder.text_embedder.linear_1", "text_embedding.2": "condition_embedder.text_embedder.linear_2",
              "time_embedding.0": "condition_embedder.time_embedder.linear_1", "time_embedding.2": "condition_embedder.time_embedder.linear_2",
              "time_projection.1": "condition_embedder.time_proj", "head.head": "proj_out", "patch_embedding": "patch_embedding"}
def nom_diffusers(base):
    if base in HORS_BLOCS: return HORS_BLOCS[base]
    if not base.startswith("blocks."): return None
    n, q = base.split(".", 2)[1:]
    q = "." + q.replace("self_attn", "attn1").replace("cross_attn", "attn2").replace("norm_k_img", "norm_added_k").replace("norm3", "norm2").replace("ffn.0", "ffn.net.0.proj").replace("ffn.2", "ffn.net.2")
    for a, b in ((".k_img", ".add_k_proj"), (".v_img", ".add_v_proj"), (".q", ".to_q"), (".k", ".to_k"), (".v", ".to_v"), (".o", ".to_out.0")):
        if q.endswith(a): q = q[: -len(a)] + b; break
    return f"blocks.{n}{q}"

def poser_lora(m, fichier, force):
    """LoRA au format d'origine : .lora_down/.lora_up (petites matrices), .diff_b (biais), .diff (poids). Dans les blocs, posé à côté ; ailleurs, fondu."""
    vus, laisses = {}, []
    with safe_open(fichier, "pt") as f:
        for c in f.keys():
            n = c.replace("diffusion_model.", "").replace("lora_A.", "lora_down.").replace("lora_B.", "lora_up.")
            for fin in (".lora_down.weight", ".lora_up.weight", ".diff_b", ".diff", ".alpha"):
                if n.endswith(fin): base, quoi = n[: -len(fin)], fin; break
            else: laisses.append(c); continue
            d = nom_diffusers(base)
            if d is None: laisses.append(c); continue
            vus.setdefault(d, {})[quoi] = f.get_tensor(c).float()
    pose = fondu = 0
    for n, d in vus.items():
        mod = m.get_submodule(n)
        if ".lora_down.weight" in d:
            A, B = d[".lora_down.weight"], d[".lora_up.weight"]
            e = force * (float(d[".alpha"]) / A.shape[0] if ".alpha" in d else 1.0)
            if isinstance(mod, LineaireQ8):
                assert A.shape[1] == mod.forme[1] and B.shape[0] == mod.forme[0], n
                mod.lora = (A.to(BF), (B * e).to(BF)); pose += 1
            else: mod.weight.data = (mod.weight.data.float() + e * (B @ A)).to(mod.weight.dtype); fondu += 1
        if ".diff_b" in d:
            if isinstance(mod, LineaireQ8): mod.biais = (mod.biais.float() + force * d[".diff_b"]).to(BF)
            else: mod.bias.data = (mod.bias.data.float() + force * d[".diff_b"].reshape(mod.bias.shape)).to(mod.bias.dtype)
        if ".diff" in d: mod.weight.data = (mod.weight.data.float() + force * d[".diff"].reshape(mod.weight.shape)).to(mod.weight.dtype)
    print("LoRA :", pose, "couches posées,", fondu, "fondues,", len(laisses), "clés laissées", laisses[:4], flush=True)

class Animer:
    """Une passe du modèle Animate ; ce qui ne change pas d'une étape à l'autre (visage, texte, image) n'est calculé qu'une fois."""
    def __init__(s, m, texte, image, pose, visage):
        s.m = m
        with torch.inference_mode():
            t = time.time()
            x = visage.permute(0, 2, 1, 3, 4).reshape(-1, 3, 512, 512).float()
            fixe = bool((x == x[:1]).all())
            v = m.motion_encoder(x[:1]).repeat(len(x), 1) if fixe else torch.cat([m.motion_encoder(b) for b in x.split(8)])
            v = m.face_encoder(v.view(1, len(x), -1).float())
            s.visage = torch.cat([torch.zeros_like(v[:, :1]), v], 1).to(BF)
            s.pose = m.pose_patch_embedding(pose.to(BF)); s.texte, s.image = texte.to(BF), image.to(BF)
            print("visage encodé", round(time.time() - t, 1), "s", flush=True)
    def __call__(s, x, t, suivi=None):
        m = s.m
        with torch.inference_mode():
            B, _, nt, h, l = x.shape; ph, pl = h // 2, l // 2
            rot = m.rope(x)
            y = m.patch_embedding(x.to(BF)); y[:, :, 1:] = y[:, :, 1:] + s.pose
            y = y.flatten(2).transpose(1, 2).contiguous()
            temb, tp, txt, img = m.condition_embedder(torch.tensor([t]), s.texte, s.image, timestep_seq_len=None)
            tp = tp.unflatten(1, (6, -1)); txt = torch.cat([img, txt], 1).to(BF)
            for i, b in enumerate(m.blocks):
                y = b(y, txt, tp, rot)
                if i % 5 == 0: y = m.face_adapter[i // 5](y, s.visage) + y
                if suivi: suivi(i)
            a, e = (m.scale_shift_table + temb.unsqueeze(1)).chunk(2, dim=1)
            y = m.proj_out((m.norm_out(y.float()) * (1 + e) + a).to(BF))
            y = y.reshape(B, nt, ph, pl, 1, 2, 2, -1).permute(0, 7, 1, 4, 2, 5, 3, 6)
            return y.flatten(6, 7).flatten(4, 5).flatten(2, 3).float()

def debruiter(passe, forme, ref, etapes, decalage, graine, suivi=None, garde=None):
    """Euler sur le flot : du bruit (sigma 1) à l'image (sigma 0). `garde` : un fichier écrit à chaque étape, d'où l'on repart si le calcul est coupé."""
    s = torch.linspace(1, 0, etapes + 1); s = decalage * s / (1 + (decalage - 1) * s)
    x = torch.randn(forme, generator=torch.Generator().manual_seed(graine))
    t0 = time.time(); debut = 0
    if garde and os.path.exists(garde):
        g = load_file(garde); debut, x = int(g["fait"][0]), g["x"]; print("repris après l'étape", debut, flush=True)
    for i in range(debut, etapes):
        v = passe(torch.cat([x, ref], 1), float(s[i]) * 1000, suivi)
        assert torch.isfinite(v).all(), f"étape {i + 1}"
        if garde: save_file({"x": (x - s[i] * v)[:, :, 1:].contiguous()}, garde.rsplit(".", 1)[0] + ".apercu")      # l'image finale, telle qu'on la devine déjà
        x = x + (s[i + 1] - s[i]) * v
        if garde: save_file({"x": x.contiguous(), "fait": torch.tensor([i + 1])}, garde)
        print(f"étape {i + 1}/{etapes} (sigma {float(s[i]):.2f} -> {float(s[i + 1]):.2f})", round(time.time() - t0), "s", flush=True)
    return x
