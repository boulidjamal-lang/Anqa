# Les photos de l'archive de Flavoria (dataset_images_and_csv.tar) : leur place dans l'archive, le plateau et l'heure de la table → photos.pkl
import os, tarfile, pandas as pd
os.chdir(os.path.join(os.environ["CANTINES"], "flavoria")); noms = []
with tarfile.open("images.tar", "r:") as t:
    for m in t:
        if m.name.endswith(".png"): noms.append((m.name, m.offset_data, m.size))
p = pd.DataFrame(noms, columns=["fichier", "debut", "taille"])
p[["lot", "plateau", "t1", "t2", "sorte"]] = p.fichier.str.extract(r"images/(\w+)/tray(\d+)_(\d+)_([\d.]+)_(\w+)_0\.5\.png")
p["heure"] = pd.to_datetime(p.t1.astype(float), unit="s") + pd.Timedelta(hours=3)                    # heure de Finlande, été
p.loc[p.heure >= pd.Timestamp("2020-10-25 04:00"), "heure"] -= pd.Timedelta(hours=1)                  # puis d'hiver
p["plateau"] = "tray" + p.plateau
print(len(p), p.sorte.value_counts().to_dict(), p.heure.min(), p.heure.max()); p.to_pickle("photos.pkl")
