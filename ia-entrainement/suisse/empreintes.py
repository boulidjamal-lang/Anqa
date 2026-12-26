# Une empreinte SigLIP2 par photo, fichier par fichier (reprend où il en était).
import time,torch,io,glob,os,numpy as np
from PIL import Image
import pyarrow.parquet as pq
from transformers import AutoModel,AutoImageProcessor
torch.set_num_threads(4)
S=os.path.join(os.environ.get('SUISSE','travail/suisse'),'')
nom='google/siglip2-base-patch16-224'
pr=AutoImageProcessor.from_pretrained(nom); m=AutoModel.from_pretrained(nom,dtype=torch.bfloat16).eval()
t0=time.time(); n=0
for k,f in enumerate(sorted(glob.glob(S+'parquet/train-*.parquet'))):
    sortie=S+f'emp{k}.npy'
    if os.path.exists(sortie): continue
    p=pq.ParquetFile(f); lot=[]
    for g in range(p.metadata.num_row_groups):
        ims=[]
        for r in p.read_row_group(g,columns=['image']).to_pylist():
            try: ims.append(Image.open(io.BytesIO(r['image']['bytes'])).convert('RGB').resize((224,224),Image.BILINEAR))
            except Exception: ims.append(Image.new('RGB',(224,224)))
        x=pr(images=ims,return_tensors='pt')['pixel_values'].to(torch.bfloat16)
        with torch.inference_mode(): e=m.get_image_features(pixel_values=x).pooler_output.float()
        lot.append(torch.nn.functional.normalize(e,dim=-1).half().numpy()); n+=len(ims)
        if g%20==0: print(k,g,n,round(n/(time.time()-t0),1),'img/s',flush=True)
    np.save(sortie,np.concatenate(lot)); print('fini',k,flush=True)
