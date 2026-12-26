# Les réponses du Gemma de l'app sur les assiettes de test, une ligne JSON par assiette (reprend où il en était).
import json, os, sys, time, random
import torch
from PIL import Image
from transformers import AutoProcessor, AutoModelForImageTextToText
S = os.environ.get("BANC", "travail")  # le dossier de travail : banc/, gemma3e/, essai/run3/ (voir LISEZMOI)
# MODELE : le dossier au format Hugging Face (vers_hf.py) ; SORTIE : ses réponses. Un fichier par version, pour les comparer.
MODELE, SORTIE = os.environ.get("MODELE", f"{S}/gemma3e/modele-hf"), os.environ.get("SORTIE", f"{S}/banc/reponses.jsonl")
torch.set_num_threads(int(os.environ.get("FILS", "4")))
test = json.load(open(f"{S}/banc/test.json"))
# Ordre mélangé, sources alternées : des résultats partiels restent équilibrés.
par = {}
for e in test: par.setdefault(e["source"], []).append(e)
for l in par.values(): random.Random(7).shuffle(l)
ordre = []
while any(par.values()):
    for s in sorted(par):
        if par[s]: ordre.append(par[s].pop())
limite = int(sys.argv[1]) if len(sys.argv) > 1 else len(ordre)
faits = {json.loads(l)["plat"] for l in open(SORTIE)} if os.path.exists(SORTIE) else set()
processor = AutoProcessor.from_pretrained(MODELE)
model = AutoModelForImageTextToText.from_pretrained(MODELE, dtype=torch.bfloat16).eval()
for e in ordre[:limite]:
    if e["plat"] in faits: continue
    t = time.time()
    texte = processor.apply_chat_template([{"role": "user", "content": [{"type": "image"}, {"type": "text", "text": e["consigne"]}]}],
                                          add_generation_prompt=True)
    image = Image.open(f"{S}/{e['photo']}" if not e["photo"].startswith("/") else e["photo"]).convert("RGB")
    entree = processor(text=[texte], images=[[image]], add_special_tokens=False, return_tensors="pt")
    with torch.inference_mode():
        s = model.generate(**entree, max_new_tokens=900, do_sample=False)
    r = processor.batch_decode(s[:, entree["input_ids"].shape[1]:], skip_special_tokens=True)[0]
    with open(SORTIE, "a") as f:
        f.write(json.dumps({"plat": e["plat"], "source": e["source"], "reponse": r, "secondes": round(time.time() - t)}, ensure_ascii=False) + "\n")
    print(e["source"], e["plat"], round(time.time() - t), "s", r[:120].replace("\n", " "), flush=True)
