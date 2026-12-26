# L'index des photos : fichier, rang, identifiant, largeur, hauteur, cadres, étiquettes, nombre d'objets → lignes.json.
import json,glob,os,pyarrow.parquet as pq
S=os.path.join(os.environ.get('SUISSE','travail/suisse'),'')
L=[]
for k,f in enumerate(sorted(glob.glob(S+'parquet/train-*.parquet'))):
    t=pq.read_table(f,columns=['image_id','width','height','objects','name_label']).to_pylist()
    L+=[[k,i,r['image_id'],r['width'],r['height'],r['objects']['bbox'],r['name_label'],len(r['objects']['bbox'])] for i,r in enumerate(t)]
json.dump(L,open(S+'lignes.json','w')); print(len(L),'photos')
