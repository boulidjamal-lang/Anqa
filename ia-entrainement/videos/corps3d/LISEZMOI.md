# Les exercices en 3D

Un seul personnage en 3D (muscles dessinés fibre par fibre), les machines modelées d'après les photos des salles, une pose calculée : les pieds, les mains et les coudes tombent exactement où il faut. Le rendu se fait sur processeur, sans carte graphique ni IA : environ 3 minutes par exercice, hors ligne.

## Un exercice

1. `exos3d.py` (poulies, haltères, barre de traction) ou `machines3d.py` (machines à pile) : une classe par exercice. `mat` pose le matériel, `corps(q)` place le corps (`q` : 0 au départ, 1 à la fin de l'effort), `place` fait suivre le matériel (câbles, leviers, pile de poids). `fort` et `aide` : les muscles en corail et en corail pâle ; `cote` : un seul côté travaille ; `vue` : l'angle (le cadrage se fait tout seul).
2. `python exo3d.py voir nom "(0,.5,1)" essai-` : trois images, avec les angles des genoux, des coudes, des poignets, et l'écart entre la main et sa prise (doit être nul). `zoom` : chaque main de près, des deux côtés.
3. `./tout.sh nom…` : les 32 poses en pleine qualité (`films/<nom>/`), et une vidéo pour l'œil.
4. `python geste3d.py nom <identifiant>.geste` : le fichier de l'app (environ 80 Ko), à mettre dans `ios-natif/App/GestesEncre` ; il écrit aussi ce que l'iPhone montrera, sur les deux fonds, et la vignette des listes.

Une machine se modèle d'après une vraie photo (`../machines-salles.md`), sans logo. Son trajet vient de sa géométrie : le levier tourne autour de son axe, la main le suit ; une machine divergente ou convergente a des axes de travers (`rowing_div.py`).

## Le reste

- `rig3d.py` : la pose exacte (jambes et bras par calcul inverse, doigts refermés sur le diamètre de la prise, pouce). `bras` : la main est donnée ; `bras_dir` : les directions du bras et de l'avant-bras sont données.
- `mat3d.py` : tubes, disques, coussins, tôles. `salle3d.py` : colonne à pile. `kit3d.py` : tour à poulie réglable, corde, étrier, haltères, bancs, cage.
- `peau3d.py` : la peau, après les os. Bras levé, l'os seul écarte le dos comme une aile ; la peau se retend donc entre le flanc et le bras (rien sous 55°, tout à 125°), puis reprend son relief. L'objet « Peau » est le seul que l'on rend.
- `rendu3d.py` : la scène, l'écorché (couleurs, fibres, muscles qui travaillent), les lampes, la caméra, le trait d'encre. Le trait se tire de la profondeur de l'image : le contour, et partout où une forme passe devant une autre.
- `corps3d.blend`, `carte.png`, `lab.png`, `bout.png`, `peint.png`, `cote.png`, `noms.txt` : le corps prêt à l'emploi.

## Refaire le corps

Dans l'ordre (3 minutes en tout) :

1. `corps3d.py` (MPFB2, corps MakeHuman CC0), puis `ecorche.py` : la peau fine sur laquelle les muscles se posent.
2. `muscles3d.py` : 56 muscles et 11 tendons, chacun décrit par quelques fibres. `couture` dit si le sillon entre deux muscles est franc ou léger (deux chefs du même muscle), `famille` et `masse` ce qui forme une seule bosse.
3. `textures.py` : pour chaque point de la peau (4 096 × 4 096), son muscle, la distance au bord, le sens des fibres. Une nappe qui se replie n'enferme que ce qui la touche ; les petits trous entre trois muscles se comblent.
4. `corps3d.py carrure`, puis `carrure.py` : la même peau, plus athlétique (épaules, dos en V, taille). Mêmes points, même dépliage : la carte des muscles reste bonne.
5. `corps_final.py` : chaque muscle est gonflé comme une toile tendue sur son contour ; la bouche est fermée. `GONFLE` règle la force du relief.

`python exo3d.py mesure nom,nom…` puis `python controle.py nom nom…` : les 32 poses sans image, en quelques secondes. Rien ne doit être signalé (mains et pieds sur leur prise, poignets, sauts). À refaire après tout changement du corps.

Il faut Python 3.11 avec `bpy==4.5`, `numpy`, `scipy`, `opencv-python-headless`, `Pillow`, `imageio-ffmpeg`. Les scripts se lancent depuis ce dossier et finissent par `os._exit` (bpy ne rend pas la main tout seul).
