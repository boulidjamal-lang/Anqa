# Ce que coûte la compression de Gemma : écart (KL, en nats par jeton) entre le Gemma 16 bits et ses versions compressées, sur de vraies
# photos de repas et leurs vraies réponses, écrites comme l'app les demande. Environ 40 s par variante, 11 Go de mémoire.
# Usage : kl.py 8 lang:4:64+ple:4:64 lang:6:64+ple:4:64 … (partie : bits : taille des groupes ; la dernière règle l'emporte)
import json,sys,time,random,os,gc,torch
from PIL import Image
from safetensors import safe_open
from transformers import AutoProcessor,AutoModelForImageTextToText
S=os.path.join(os.environ.get('BANC','travail'),'')  # le dossier de travail du banc (../liaison) : banc/test.json et les photos
BASE=os.path.join(os.environ.get('GEMMA','travail/gemma-base'),'')  # unsloth/gemma-4-E2B-it, 16 bits
torch.set_num_threads(4); nb=int(sys.argv[1]); variantes=sys.argv[2:]
def compresser(w,bits,gs):
    """Comme mx.quantize (affine, par groupes), puis décompressé."""
    n=2**bits-1; f=w.shape; x=w.float().reshape(-1,gs); hi=x.max(1,keepdim=True).values; lo=x.min(1,keepdim=True).values
    masque=lo.abs()>hi.abs(); e=((hi-lo)/n).clamp(min=1e-7); e=torch.where(masque,e,-e); bord=torch.where(masque,lo,hi); q0=torch.round(bord/e)
    e=torch.where(q0!=0,bord/torch.where(q0!=0,q0,torch.ones_like(q0)),e); b=torch.where(q0==0,torch.zeros_like(bord),bord)
    return (torch.round((x-b)/e).clamp(0,n)*e+b).reshape(f).to(w.dtype)
def appliquer(p,bits,gs,pas=4096):
    if p.shape[-1]%gs: return False
    for i in range(0,p.shape[0],pas): p[i:i+pas]=compresser(p[i:i+pas],bits,gs)
    return True
T=json.load(open(S+'banc/test.json')); par={}
for e in T: par.setdefault(e['source'],[]).append(e)
for l in par.values(): random.Random(3).shuffle(l)
lot=[par[s][i] for i in range(nb) for s in ('JFB','NutritionVerse-Real','SNAPMe','Nutrition5k')][:nb]
pr=AutoProcessor.from_pretrained(BASE); m=AutoModelForImageTextToText.from_pretrained(BASE,dtype=torch.bfloat16).eval()
E=[]
for e in lot:
    al=e['vrais_aliments'][:6]; rep=json.dumps({'type':'recette' if len(al)>1 else 'aliment','nom':'repas','aliments':al},ensure_ascii=False)
    t=pr.apply_chat_template([{"role":"user","content":[{"type":"image"},{"type":"text","text":e["consigne"]}]}],add_generation_prompt=True); im=Image.open(e['photo'] if e['photo'].startswith('/') else S+e['photo']).convert('RGB')
    x=pr(text=[t+rep],images=[[im]],add_special_tokens=False,return_tensors='pt'); d=x['input_ids'].shape[1]-len(pr.tokenizer.encode(rep,add_special_tokens=False)); E.append((x,d))
print(len(E),'repas',sum(x['input_ids'].shape[1]-d for x,d in E),'jetons de réponse',flush=True)
NJ=sum(x['input_ids'].shape[1]-d for x,d in E)
def un(x,d):
    with torch.inference_mode(): return torch.log_softmax(m(**x,logits_to_keep=x['input_ids'].shape[1]-d+1).logits[0,:-1].float(),-1)
def nll1(l,x,d): return float(-l.gather(1,x['input_ids'][0,d:,None]).sum())
t=time.time(); ref=[]; p0=0.
for x,d in E: l=un(x,d); p0+=nll1(l,x,d); ref.append(l.half()); del l
print('16 bits : perte',round(p0/NJ,4),round(time.time()-t),'s',flush=True)
ids=torch.unique(torch.cat([x['input_ids'][0] for x,_ in E]).clamp(max=262143))  # la table par couche : seules les lignes des jetons lus servent
P=dict(m.named_parameters()); f=safe_open(BASE+'model.safetensors','pt'); cles=set(f.keys())
lang=[k for k in P if 'language_model.layers' in k and k.endswith('.weight') and P[k].ndim==2]; ple=[k for k in P if 'per_layer' in k and 'embed' in k and P[k].ndim==2]; tab=[k for k in P if k.endswith('language_model.embed_tokens.weight')]
print(len(lang),'matrices de langue',round(sum(P[k].numel() for k in lang)/1e6),'M ;',ple,[tuple(P[k].shape) for k in ple],tab,[tuple(P[k].shape) for k in tab],flush=True)
def restaurer(ks):
    with torch.no_grad():
        for k in ks:
            w=f.get_tensor(k if k in cles else 'model.'+k)
            if k in ple: P[k][ids]=w[ids]
            else: P[k].copy_(w)
def couche(k): return int(k.split('layers.')[1].split('.')[0])
N=max(couche(k) for k in lang)+1
def choix(v):
    """variante → {matrice: (bits, groupe)}"""
    c={}
    for bout in v.split('+'):
        nom,b,g=bout.split(':'); b,g=int(b),int(g)
        if nom=='lang': c.update({k:(b,g) for k in lang}); c.update({k:(b,g) for k in tab})
        elif nom=='ple': c.update({k:(b,g) for k in ple})
        elif nom=='sens': c.update({k:(b,g) for k in lang if any(x in k for x in ('v_proj','down_proj')) and (couche(k)<N//8 or couche(k)>=7*N//8 or (couche(k)-N//8)%3==2)}) # comme mixed_4_6 de mlx-lm
        elif nom=='bouts': c.update({k:(b,g) for k in lang if couche(k)<2 or couche(k)>=N-2})
        elif nom=='down': c.update({k:(b,g) for k in lang if 'down_proj' in k})
        elif nom=='attn': c.update({k:(b,g) for k in lang if 'self_attn' in k})
        elif nom=='mlp': c.update({k:(b,g) for k in lang if '.mlp.' in k})
        elif nom=='tab': c.update({k:(b,g) for k in tab})
        else: raise SystemExit(nom)
    return c
for v in variantes:
    t=time.time(); c=choix(v)
    with torch.no_grad():
        for k,(b,g) in c.items():
            if b<16 and k in ple: P[k][ids]=compresser(P[k][ids],b,g)
            elif b<16: appliquer(P[k],b,g)
    kl=ac=pe=0.
    for a,(x,d) in zip(ref,E):
        l=un(x,d); pe+=nll1(l,x,d); ac+=int((a.argmax(1)==l.argmax(1)).sum())
        for i in range(0,l.shape[0],64): q=a[i:i+64].float(); kl+=float((q.exp()*(q-l[i:i+64])).nan_to_num(0,0,0).sum())
        del l
    kl/=NJ; ac/=NJ; pe/=NJ
    mo=sum(P[k].numel()*(b/8+4/g if b<16 else 2) for k,(b,g) in c.items())/1e6
    print(f'{v:44} KL {kl:.4f}  perte {pe:.4f}  même jeton {100*ac:.1f} %  poids compressés {mo:.0f} Mo  {time.time()-t:.0f} s',flush=True); restaurer(c)
