# La liste des aliments habituels ajoutée à la consigne (« reprends exactement son nom ») pousse-t-elle Gemma à recopier
# un aliment qui n'est pas dans l'assiette ? Mêmes repas, avec et sans la liste (40 repas, 10 par source).
import json, os, random, time, torch
from PIL import Image
from transformers import AutoProcessor, AutoModelForImageTextToText
S = os.environ.get("BANC", "travail")  # le dossier de travail : banc/, gemma3e/, essai/run3/ (voir LISEZMOI)
torch.set_num_threads(4)
HABITUDES = " ; ".join(["Blanc de poulet cuit", "Riz basmati cuit", "Souris d'agneau", "Yaourt grec", "Banane", "Pain complet",
                        "Oeuf dur", "Pâtes cuites", "Saumon cuit", "Brocoli cuit", "Fromage blanc", "Pomme", "Café", "Lait demi-écrémé",
                        "Amandes", "Steak haché 5 %", "Haricots verts", "Avocat", "Compote de pomme", "Chocolat noir"])[:300]
PHRASE = " Aliments que l'utilisateur mange souvent : quand c'est le même aliment, reprends exactement son nom. " + HABITUDES + "."
test = {e["plat"]: e for e in json.load(open(f"{S}/banc/test.json"))}
faits = [json.loads(l) for l in open(f"{S}/banc/reponses.jsonl")]
choix = []
for s in ("JFB", "SNAPMe", "NutritionVerse-Real", "Nutrition5k"):
    l = [r["plat"] for r in faits if r["source"] == s]; random.Random(11).shuffle(l); choix += l[:10]
SORTIE = f"{S}/banc/reponses_habitudes.jsonl"
deja = {json.loads(l)["plat"] for l in open(SORTIE)} if os.path.exists(SORTIE) else set()
processor = AutoProcessor.from_pretrained(f"{S}/gemma3e/modele-hf")
model = AutoModelForImageTextToText.from_pretrained(f"{S}/gemma3e/modele-hf", dtype=torch.bfloat16).eval()
for p in choix:
    if p in deja: continue
    e = test[p]
    c = e["consigne"]
    i = c.index("\n\n")
    c = c[:i] + PHRASE + c[i:]          # même place que dans l'app : après les consignes, avant « Analyse ce repas »
    texte = processor.apply_chat_template([{"role": "user", "content": [{"type": "image"}, {"type": "text", "text": c}]}], add_generation_prompt=True)
    entree = processor(text=[texte], images=[[Image.open(e["photo"]).convert("RGB")]], add_special_tokens=False, return_tensors="pt")
    t = time.time()
    with torch.inference_mode():
        s = model.generate(**entree, max_new_tokens=900, do_sample=False)
    r = processor.batch_decode(s[:, entree["input_ids"].shape[1]:], skip_special_tokens=True)[0]
    open(SORTIE, "a").write(json.dumps({"plat": p, "source": e["source"], "reponse": r, "secondes": round(time.time() - t)}, ensure_ascii=False) + "\n")
    print(e["source"], p, round(time.time() - t), "s", r[:100], flush=True)
