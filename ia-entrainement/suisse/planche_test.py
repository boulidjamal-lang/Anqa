# Planches des candidats au lot de comparaison, numérotés, avec leurs étiquettes en français. Usage : planche_test.py <nb> <graine>
import os,json,glob,sys,io,random,textwrap,collections
from PIL import Image,ImageOps,ImageDraw,ImageFont
import pyarrow.parquet as pq
from concurrent.futures import ThreadPoolExecutor
S=os.path.join(os.environ.get('SUISSE','travail/suisse'),''); ICI=os.path.join(os.path.dirname(os.path.abspath(__file__)),'')
Image.MAX_IMAGE_PIXELS=80_000_000
C=json.load(open(S+'candidats.json')); L=json.load(open(S+'lignes.json')); info=C['info']; r=random.Random(int(sys.argv[2])); nb=int(sys.argv[1])
# Des repas variés : 2, 3 et 4 aliments, une seule photo par combinaison de familles, et quelques aliments seuls.
par=collections.defaultdict(list)
for i in r.sample(C['multi'],len(C['multi'])): par[len(info[str(i)]['noms'])].append(i)
choisis,vus=[],set()
for n,part in ((2,.40),(3,.35),(4,.25)):
    q=[]
    for i in par[n]:
        k=tuple(info[str(i)]['fam'])
        if k in vus or info[str(i)]['manque']>.12: continue
        vus.add(k); q.append(i)
        if len(q)>=round(nb*part*.9): break
    choisis+=q
for i in r.sample(C['seuls'],len(C['seuls'])):
    if len(choisis)>=nb: break
    k=tuple(info[str(i)]['fam'])
    if k not in vus: vus.add(k); choisis.append(i)
json.dump(choisis,open(S+'test_candidats.json','w'))
fic=sorted(glob.glob(S+'parquet/train-*.parquet'))
def image(i):
    k,rang=L[i][0],L[i][1]; p=pq.ParquetFile(fic[k]); g=d=0
    while d+p.metadata.row_group(g).num_rows<=rang: d+=p.metadata.row_group(g).num_rows; g+=1
    return ImageOps.fit(Image.open(io.BytesIO(p.read_row_group(g,columns=['image'])['image'][rang-d].as_py()['bytes'])).convert('RGB'),(394,394))
with ThreadPoolExecutor(3) as pool: ims=list(pool.map(image,choisis))
F=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',17)
for page in range(0,len(choisis),20):
    lot=choisis[page:page+20]; o=Image.new('RGB',(5*400,4*460),(28,26,24)); d=ImageDraw.Draw(o)
    for q,i in enumerate(lot):
        x,y=(q%5)*400,(q//5)*460; o.paste(ims[page+q],(x+3,y+3)); d.multiline_text((x+5,y+400),'\n'.join(textwrap.wrap(f"{page+q}. "+', '.join(info[str(i)]['noms']),38)[:3]),font=F,fill=(245,238,225))
    o.save(S+f'test{page//20}.jpg',quality=88); print(f'test{page//20}.jpg',len(lot))
