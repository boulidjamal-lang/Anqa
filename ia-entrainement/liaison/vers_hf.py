# Le Gemma de l'app (MLX, 4 ou 6 bits) remis au format Hugging Face, en bfloat16, tenseur par tenseur (mémoire bornée).
# MODELE et SORTIE : ses dossiers, pour en comparer plusieurs.
import gc, json, os, shutil, sys
import mlx.core as mx
S = os.environ.get("BANC", "travail")
SRC, DST = os.environ.get("MODELE", f"{S}/gemma3e/modele"), os.environ.get("SORTIE", f"{S}/gemma3e/modele-hf")
os.makedirs(DST, exist_ok=True)
hf = json.load(open(f"{S}/gemma3e/hf_noms.json"))
poids = mx.load(f"{SRC}/model.safetensors")
# Le nombre de bits de chaque partie, comme l'app le lit : la règle générale, sinon celle de la partie.
QUANT = json.load(open(f"{SRC}/config.json"))["quantization"]
def reglage(partie):
    r = QUANT.get(partie, QUANT)
    return {"group_size": r["group_size"], "bits": r["bits"]}
def vers_hf(k):
    for a, b in (("language_model.model.", "model.language_model."), ("vision_tower.", "model.vision_tower."),
                 ("embed_vision.", "model.embed_vision."), ("audio_tower.", "model.audio_tower."), ("embed_audio.", "model.embed_audio.")):
        if k.startswith(a): return b + k[len(a):]
    return k
bases = [k for k in poids if not (k.endswith((".scales", ".biases")) and k.rsplit(".", 1)[0] + ".weight" in poids)]
carte, lot, taille, n, ignores, transposes = {}, {}, 0, 0, [], 0
def ecrire():
    global lot, taille, n
    if not lot: return
    nom = f"model-{n:05d}.safetensors"
    mx.save_safetensors(f"{DST}/{nom}", lot, metadata={"format": "pt"})
    for k in lot: carte[k] = nom
    n += 1; lot = {}; taille = 0; gc.collect()
for k in bases:
    h = vers_hf(k)
    if h.startswith("model.audio_tower.") or h.startswith("model.embed_audio."):
        ignores.append(h); continue  # l'audio ne sert pas aux photos
    w = poids[k]
    pref = k.rsplit(".", 1)[0]
    if k.endswith(".weight") and pref + ".scales" in poids:
        sc, bi = poids[pref + ".scales"], poids[pref + ".biases"]
        morceaux = []
        for i in range(0, w.shape[0], 8192):  # par paquets de lignes : la table par couche fait 2,3 milliards de nombres
            m = mx.dequantize(w[i:i + 8192], sc[i:i + 8192], bi[i:i + 8192], **reglage(pref)).astype(mx.bfloat16)
            mx.eval(m); morceaux.append(m)
        w = mx.concatenate(morceaux, axis=0) if len(morceaux) > 1 else morceaux[0]
        del morceaux
    w = w.astype(mx.bfloat16) if mx.issubdtype(w.dtype, mx.floating) else w
    attendu = tuple(hf[h][1]) if h in hf else None
    if attendu and tuple(w.shape) != attendu:
        if w.ndim == 2 and tuple(w.shape[::-1]) == attendu: w = w.T; transposes += 1
        elif w.ndim == 4 and tuple(w.transpose(0, 3, 1, 2).shape) == attendu: w = w.transpose(0, 3, 1, 2); transposes += 1
        else: sys.exit(f"forme inattendue {h} {w.shape} {attendu}")
    mx.eval(w)
    lot[h] = w; taille += w.nbytes
    if taille > 1.5e9: ecrire()
ecrire()
json.dump({"metadata": {}, "weight_map": carte}, open(f"{DST}/model.safetensors.index.json", "w"))
print(len(carte), "tenseurs écrits ;", len(ignores), "audio ignorés ;", transposes, "transposés ;",
      len(set(hf) - set(carte) - set(ignores)), "absents (couches qui partagent le cache)")
