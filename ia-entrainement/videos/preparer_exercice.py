# Ce que Wan-Animate reçoit pour un exercice : le bonhomme (face ou dos), le squelette du demi-geste (l'aller ; le retour se rejoue à l'envers). usage : preparer_exercice.py <nom> [images]
import sys, time, os, numpy as np, torch
ICI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, ICI)
W = os.environ.get("WAN", os.path.expanduser("~/wan"))      # les modèles (telecharger.sh) et, dans prog/, ce qui est calculé
from PIL import Image
from safetensors.torch import save_file, load_file
import mouvement as mv, exos
from corps_encre import corps_mesure, reference
nom=sys.argv[1]; F=int(sys.argv[2]) if len(sys.argv)>2 else 29; e=exos.EXOS[nom]; c=corps_mesure(); v=exos.Vue(e,c); L,H=v.L,v.H
torch.set_num_threads(4); BF=torch.bfloat16; t0=time.time(); FOND=(242,234,219)
if e.get("materiel"):      # le matériel tenu en main est dessiné sur l'image de départ : le modèle le garde dans les mains (essai du soulevé de terre)
    import personnage; from corps_encre import couleurs
    personnage.MUSCLES[nom]=couleurs(e["vue"],e["muscles"]); personnage.FOND=FOND; a=np.asarray(personnage.dessiner(L,H,e["materiel"],nom))
else: a=np.asarray(reference(L,H,e["vue"],e["muscles"],FOND,.60 if e.get("buste") else 1,e.get("profil",False),e.get("mains")=="ouvertes"))
poses=[e["geste"](c,mv.doux(i/(F-1))) for i in range(F)]; images=[mv.dessiner(L,H,v.corps(p),v.mains(p)) for p in poses]
np.save(f"{W}/prog/{nom}-voulu.npy",np.stack([v.corps(p) for p in poses]))
n=np.linspace(0,F-1,5).round().astype(int); b=Image.fromarray(np.concatenate([a]+[images[i] for i in n],1)); b.thumbnail((1800,1800)); b.save(f"{W}/prog/{nom}-entrees.png")
px=lambda x: torch.from_numpy(np.asarray(x)).float()/127.5-1
from transformers import CLIPVisionModel, CLIPImageProcessor
ip=CLIPImageProcessor.from_pretrained(f"{W}/animate/image_processor"); clip=CLIPVisionModel.from_pretrained(f"{W}/animate/image_encoder",dtype=torch.float32).eval()
with torch.inference_mode(): image=clip(**ip(images=Image.fromarray(a).resize((224,224),Image.BICUBIC),return_tensors="pt"),output_hidden_states=True).hidden_states[-2]
del clip
from diffusers import AutoencoderKLWan
vae=AutoencoderKLWan.from_pretrained(f"{W}/animate/vae",torch_dtype=BF).eval()
moy=torch.tensor(vae.config.latents_mean).view(1,16,1,1,1); inv=1/torch.tensor(vae.config.latents_std).view(1,16,1,1,1)
def coder(x):
    with torch.inference_mode(): return (vae.encode(x.to(BF)).latent_dist.mode().float()-moy)*inv
r=coder(px(a).permute(2,0,1)[None,:,None]); p=coder(px(np.stack(images)).permute(3,0,1,2)[None])
vide=f"{W}/sorties/vide-{L}x{H}x{F}.st"
if os.path.exists(vide): z=load_file(vide)["z"]
else: z=coder(torch.zeros(1,3,F,H,L)); save_file({"z":z.contiguous()},vide)
T,h,l=p.shape[2:]
ref20=torch.cat([torch.cat([torch.ones(1,4,1,h,l),r],1),torch.cat([torch.zeros(1,4,T,h,l),z],1)],2)
save_file({"ref":ref20.contiguous(),"pose":p.contiguous(),"image":image.contiguous(),"visage":torch.full((1,3,1,512,512),-1.).contiguous(),"n":torch.tensor([F])},f"{W}/prog/{nom}.cond")
import shutil; shutil.copy(exos.__file__,f"{W}/prog/{nom}-exos.py")      # le geste tel qu'il a été demandé : le montage le reprend, même si la formule change ensuite
print("prêt",nom,L,"x",H,"x",F,tuple(ref20.shape),round(time.time()-t0),"s")
