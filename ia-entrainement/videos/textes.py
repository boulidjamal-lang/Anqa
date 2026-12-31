# Les consignes écrites (consignes_ia.py) -> ce que le modèle lit (UMT5-xxl). Le fichier de 11 Go n'est jamais posé sur le disque : chaque couche est prise à son tour, sert, et s'en va.
# usage : textes.py <sortie.safetensors> <id>…      (une carte graphique si elle est là, sinon le processeur)
import os, sys, json, struct, time, inspect, urllib.request, numpy as np, torch
from concurrent.futures import ThreadPoolExecutor
SOURCE = os.environ.get("UMT5", "https://huggingface.co/Comfy-Org/Wan_2.1_ComfyUI_repackaged/resolve/main/split_files/text_encoders/umt5_xxl_fp16.safetensors"); JETONS = os.environ.get("JETONS", "google/umt5-xxl")
def prendre(a, b, essais=6):
    """Les octets a à b (exclu) du fichier distant."""
    for k in range(essais):
        try:
            with urllib.request.urlopen(urllib.request.Request(SOURCE, headers={"Range": f"bytes={a}-{b - 1}", "User-Agent": "Mozilla/5.0"}), timeout=120) as r: x = r.read()
            assert len(x) == b - a; return x
        except Exception as e: err = e; time.sleep(2 * (k + 1))
    raise RuntimeError(repr(err))
def gros(a, b, n=8, bloc=1 << 26):
    P = [(x, min(x + bloc, b)) for x in range(a, b, bloc)]
    with ThreadPoolExecutor(n) as e: return b"".join(e.map(lambda p: prendre(*p), P))
def entete(): n = struct.unpack("<Q", prendre(0, 8))[0]; h = json.loads(prendre(8, 8 + n)); return h, 8 + n
def tenseur(h, base, nom): d = h[nom]; a, b = d["data_offsets"]; return torch.frombuffer(bytearray(gros(base + a, base + b)), dtype=dict(F16=torch.float16, F32=torch.float32, BF16=torch.bfloat16)[d["dtype"]]).reshape(d["shape"])
def encoder(phrases, dire=print):
    from transformers import AutoTokenizer, UMT5Config
    from transformers.models.umt5.modeling_umt5 import UMT5Block
    dev = "cuda" if torch.cuda.is_available() else "cpu"; t0 = time.time(); jet = AutoTokenizer.from_pretrained(JETONS); L = [jet(p, truncation=True, max_length=512).input_ids for p in phrases]; h, base = entete(); emb = "shared.weight"; dim = h[emb]["shape"][1]; o = 2 if h[emb]["dtype"] != "F32" else 4
    U = sorted({t for l in L for t in l}); a0 = base + h[emb]["data_offsets"][0]
    with ThreadPoolExecutor(16) as e: R = dict(zip(U, e.map(lambda t: torch.frombuffer(bytearray(prendre(a0 + t * dim * o, a0 + (t + 1) * dim * o)), dtype=torch.float16 if o == 2 else torch.float32).float(), U)))
    dire("mots", len(U), round(time.time() - t0), "s"); H = [torch.stack([R[t] for t in l]) for l in L]; cfg = UMT5Config(vocab_size=256384, d_model=dim, d_kv=64, d_ff=10240, num_layers=24, num_heads=64, dropout_rate=0., feed_forward_proj="gated-gelu", is_decoder=False, use_cache=False)
    ordre = sorted(range(len(L)), key=lambda i: len(L[i])); lots = [ordre[k:k + 16] for k in range(0, len(ordre), 16)]; pret = {}
    def charger(i):
        d = f"encoder.block.{i}."; N = [n for n in h if n.startswith(d)]; a, b = min(h[n]["data_offsets"][0] for n in N), max(h[n]["data_offsets"][1] for n in N)
        if b - a < 1.3 * sum(h[n]["data_offsets"][1] - h[n]["data_offsets"][0] for n in N): x = gros(base + a, base + b); return {n[len(d):]: torch.frombuffer(bytearray(x[h[n]["data_offsets"][0] - a:h[n]["data_offsets"][1] - a]), dtype=torch.float16 if h[n]["dtype"] == "F16" else torch.float32).reshape(h[n]["shape"]).float() for n in N}
        return {n[len(d):]: tenseur(h, base, n).float() for n in N}
    with ThreadPoolExecutor(1) as e, torch.inference_mode():
        suivant = e.submit(charger, 0)
        for i in range(24):
            w = suivant.result(); suivant = e.submit(charger, i + 1) if i < 23 else None
            with torch.device("meta"): B = UMT5Block(cfg, layer_idx=i) if "has_relative_attention_bias" not in inspect.signature(UMT5Block.__init__).parameters else UMT5Block(cfg, has_relative_attention_bias=True, layer_idx=i)
            r = B.load_state_dict(w, strict=False, assign=True); assert not r.missing_keys, r.missing_keys; B = B.to(dev).eval()
            for lot in lots:
                m = max(len(L[j]) for j in lot); x = torch.zeros(len(lot), m, dim); q = torch.full((len(lot), 1, 1, m), torch.finfo(torch.float32).min)
                for k, j in enumerate(lot): x[k, :len(L[j])] = H[j]; q[k, 0, 0, :len(L[j])] = 0
                y = B(x.to(dev), attention_mask=q.to(dev))[0].float().cpu()
                for k, j in enumerate(lot): H[j] = y[k, :len(L[j])].clone()
            del B, w; dire("couche", i + 1, round(time.time() - t0), "s")
    g = tenseur(h, base, "encoder.final_layer_norm.weight").float(); return [x * torch.rsqrt(x.pow(2).mean(-1, keepdim=True) + 1e-6) * g for x in H]
if __name__ == "__main__":
    from safetensors.torch import save_file; import consignes_ia
    I = sys.argv[2:]
    if sys.argv[1].startswith("+"):      # « +dossier » : un fichier par exercice, par paquets
        import exos
        def phrase(n):
            try: return consignes_ia.consigne(exos.EXOS[n]["id"] if n in exos.EXOS else n)
            except Exception as e: print(n, repr(e)[:200], flush=True); return None
        P = [(n, p) for n, p in ((n, phrase(n)) for n in I) if p]; T = encoder([p for _, p in P], lambda *a: print(*a, flush=True)); [save_file({"t": t.to(torch.bfloat16).contiguous()}, f"{sys.argv[1][1:]}/{n}.st") for (n, _), t in zip(P, T)]; sys.exit(0)
    T = encoder([consignes_ia.consigne(i) if not i.startswith("=") else i[1:] for i in I], lambda *a: print(*a, flush=True)); save_file({(i if not i.startswith("=") else "essai"): t.to(torch.bfloat16).contiguous() for i, t in zip(I, T)}, sys.argv[1]); print([tuple(t.shape) for t in T])
