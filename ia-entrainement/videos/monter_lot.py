# L'assemblage, sans carte graphique : les vidéos calculées par la ferme (Hugging Face, public, ou un dossier) deviennent les fichiers de l'app, le matériel posé.
# usage : monter_lot.py <sortie> <part>/<parts> [clé…]   (sans clé : tout ce que la ferme a fini et qui n'est pas dans ferme/montes.txt)
import os, re, sys, glob, json, shutil, subprocess, threading, time, urllib.parse, urllib.request
from concurrent.futures import ThreadPoolExecutor
ICI = os.path.dirname(os.path.abspath(__file__)); W = os.environ["WAN"]; SOURCE = os.environ.get("GESTES", "Askesis/gestes"); NOTE = threading.Lock(); BASE = f"https://huggingface.co/datasets/{SOURCE}/resolve/main/"; LOCAL = os.path.isdir(SOURCE)
def liste():
    if LOCAL: return [os.path.basename(f)[:-4] for f in glob.glob(SOURCE + "/grandes/*.mp4")]
    u = f"https://huggingface.co/api/datasets/{SOURCE}/tree/main/grandes?limit=1000"; r = []
    while u:
        with urllib.request.urlopen(u, timeout=60) as x: r += [y["path"].split("/")[-1][:-4] for y in json.load(x) if y["path"].endswith(".mp4")]; s = x.headers.get("Link", ""); u = s[s.index("<") + 1:s.index(">")] if 'rel="next"' in s else None
    return r
def prendre(chemin, vers):
    os.makedirs(os.path.dirname(vers), exist_ok=True)
    if LOCAL: shutil.copy(f"{SOURCE}/{chemin}", vers); return
    for essai in range(6):
        try:
            with urllib.request.urlopen(BASE + urllib.parse.quote(chemin), timeout=120) as r, open(vers + ".tmp", "wb") as f: shutil.copyfileobj(r, f)
            os.rename(vers + ".tmp", vers); return
        except Exception as e: erreur = e; time.sleep(5 * (essai + 1))
    raise RuntimeError(f"{chemin} : {erreur!r}")
def un(cle):
    import cv2, imageio, numpy as np; t = time.time(); d = f"{W}/prog"; lire = lambda f: [np.asarray(x) for x in imageio.mimread(f, memtest=False)]
    try:
        prendre(f"images/{cle}.mp4", f"{d}/recu/{cle}-p.mp4"); prendre(f"grandes/{cle}.mp4", f"{d}/recu/{cle}-g.mp4"); prendre(f"poses/{cle}.npz", f"{d}/poses/{cle}.npz")
        petites = np.stack(lire(f"{d}/recu/{cle}-p.mp4")); np.save(f"{d}/{cle}-images.npy", petites); entier = re.search(r"-e\d+", cle)
        if entier: prendre(f"croquis/{cle}.mp4", f"{d}/recu/{cle}-c.mp4"); np.save(f"{d}/{cle}-croquis.npy", np.stack(lire(f"{d}/recu/{cle}-c.mp4")))
        g = f"{d}/grandes/{cle}"; os.makedirs(g, exist_ok=True); [cv2.imwrite(f"{g}/{i:02d}.png", x[..., ::-1], [cv2.IMWRITE_PNG_COMPRESSION, 1]) for i, x in enumerate(lire(f"{d}/recu/{cle}-g.mp4"))]
        r = subprocess.run([sys.executable, ICI + "/monter_exercice.py", cle], capture_output=True, text=True, timeout=5400, env=dict(os.environ, PAR_CLE="1", FILS="1", OMP_NUM_THREADS="1")); assert r.returncode == 0, (r.stderr or r.stdout)[-900:]
        with NOTE:      # une note pour chaque vidéo : les douteuses se regardent d'abord
            sys.path.insert(0, ICI); import juger, poses_fichier, exos; v, poses, _ = poses_fichier.lire(f"{d}/poses/{cle}.npz", exos); note = dict(cle=cle, **(juger.noter(petites, v, poses) if not entier else (lambda z: (lambda a: juger.noter_entier(petites[a:], np.load(f"{d}/{cle}-croquis.npy")[a:], v, poses[a:], z["cadre"]))(int(z["amorce"]) if "amorce" in z else 0))(np.load(f"{d}/poses/{cle}.npz")))); open(f"{SORTIE}/notes-{PART[0]}.jsonl", "a").write(json.dumps(note, ensure_ascii=False) + "\n")
        shutil.copy(f"{d}/fini/{cle}.geste", f"{SORTIE}/fini/{cle}.geste"); b = f"{d}/{cle}-monte.png"
        if os.path.exists(b): from PIL import Image; k = Image.open(b).convert("RGB"); k = k.crop((0, 0, k.width, k.height * 2 // 3 if entier else k.height // 2)); k.thumbnail((1500, 1500)); k.save(f"{SORTIE}/planches/{cle}.jpg", quality=85)      # tout dessiné par l'IA : le croquis, puis le dessin entier
        l = f"FAIT {cle} {os.path.getsize(f'{SORTIE}/fini/{cle}.geste') // 1024} Ko {round(time.time() - t)} s ; " + next((x.split(":", 1)[1].strip() for x in r.stdout.split("\n") if "poings" in x), "")
    except Exception as e: l = f"ÉCHEC {cle} {str(e)[-700:]}"
    for f in (f"{d}/recu/{cle}-p.mp4", f"{d}/recu/{cle}-g.mp4", f"{d}/recu/{cle}-c.mp4", f"{d}/{cle}-images.npy", f"{d}/{cle}-croquis.npy"): os.path.exists(f) and os.remove(f)
    shutil.rmtree(f"{d}/grandes/{cle}", ignore_errors=True); print(l, flush=True); open(f"{SORTIE}/journal-{PART[0]}.txt", "a").write(l + "\n"); return l
if __name__ == "__main__":
    SORTIE = sys.argv[1]; PART = [int(x) for x in sys.argv[2].split("/")]; [os.makedirs(f"{SORTIE}/{x}", exist_ok=True) for x in ("fini", "planches")]; m = ICI + "/ferme/montes.txt"; deja = set(open(m).read().split()) if os.path.exists(m) else set()
    C = sys.argv[3:] or [c for c in sorted(liste()) if c not in deja]; C = C[PART[0]::PART[1]]; print(len(C), "gestes à assembler", flush=True); n = int(os.environ.get("ENSEMBLE", os.cpu_count() or 4))
    with ThreadPoolExecutor(n) as e: L = list(e.map(un, C))
    print(sum(x.startswith("FAIT") for x in L), "faits,", sum(x.startswith("ÉCHEC") for x in L), "ratés")
