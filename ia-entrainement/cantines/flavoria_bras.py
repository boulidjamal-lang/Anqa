# Empreintes SigLIP2 des photos finlandaises gardées, ce qu'un texte y reconnaît (bras, main devant l'assiette), et la photo la plus dégagée de chaque repas → u.pkl
import os, torch, io, numpy as np, pandas as pd, time
from PIL import Image
from transformers import AutoModel, AutoImageProcessor, AutoTokenizer
os.chdir(os.path.join(os.environ['CANTINES'], 'flavoria')); torch.set_num_threads(4); nom = 'google/siglip2-base-patch16-224'
pr = AutoImageProcessor.from_pretrained(nom); m = AutoModel.from_pretrained(nom, dtype=torch.bfloat16).eval(); tk = AutoTokenizer.from_pretrained(nom)
r = pd.read_pickle('photos_ok.pkl'); f = open('images.tar', 'rb'); t0 = time.time(); E = []
for a in range(0, len(r), 32):
    ims = []
    for _, x in r.iloc[a:a + 32].iterrows():
        f.seek(x.debut); ims.append(Image.open(io.BytesIO(f.read(x.taille))).convert('RGB').resize((224, 224), Image.BILINEAR))
    with torch.inference_mode(): e = m.get_image_features(pixel_values=pr(images=ims, return_tensors='pt')['pixel_values'].to(torch.bfloat16)).pooler_output.float()
    E.append(torch.nn.functional.normalize(e, dim=-1))
E = torch.cat(E); np.save('emp.npy', E.half().numpy()); print(len(E), round(time.time() - t0), 's')
T = {'bras': ['a person arm in front of a plate of food', 'a hand covering part of a plate of food', 'a sleeve blocking the view of a plate', 'a forearm over a plate of food'],
     'net': ['a plate of food seen from above', 'a full plate of food on a white plate', 'a lunch plate, top view, nothing in front']}
with torch.inference_mode():
    V = {k: torch.nn.functional.normalize(m.get_text_features(**tk(t, padding='max_length', max_length=64, return_tensors='pt')).pooler_output.float(), dim=-1) for k, t in T.items()}
s = (E @ V['bras'].T).max(1).values - (E @ V['net'].T).max(1).values; r['bras'] = s.numpy(); r.to_pickle('photos_ok2.pkl'); print(r.groupby('sorte').bras.describe().round(3).to_string())
# La meilleure des deux photos d'un repas : celle où l'on voit le moins de bras (à score voisin, celle de la borne).
r['note'] = r.bras + (r.sorte == 'enter') * .006
u = r.sort_values('note').drop_duplicates('repas').sort_values('bras', ascending=False).reset_index(drop=True); u.to_pickle('u.pkl'); print(len(u), 'repas')
