# Les exercices en 3D

Un seul personnage en 3D (muscles dessinés fibre par fibre), les machines modelées d'après les photos des salles, une pose calculée : les pieds, les mains et les coudes tombent exactement où il faut. Le rendu se fait sur processeur, sans carte graphique ni IA : environ 3 minutes par exercice, hors ligne.

## Un exercice

1. Une classe par exercice, rangée par famille : `exos3d.py` (poulies, haltères, barre de traction), `machines3d.py` (machines à pile), `pousser3d.py` et `tirer3d.py` (machines à disques), `magnum3d.py` (presses à disques, chacune en version convergente et en version droite), `jambes3d.py`, `autres3d.py` (ischios au banc, tibias), `oblique3d.py`, `cou3d.py`, `velo3d.py`, `sol3d.py` (élastiques, anneaux, au sol), `circ3d.py` (tirage circulaire à bras croisés). `mat` pose le matériel, `corps(q)` place le corps (`q` : 0 au départ, 1 à la fin de l'effort), `place` fait suivre le matériel (câbles, leviers, pile de poids). `fort` et `aide` : les muscles en corail et en corail pâle ; `cote` : un seul côté travaille ; `vue` : l'angle (le cadrage se fait tout seul).
2. `python exo3d.py voir nom "(0,.5,1)" essai-` : trois images, avec les angles des genoux, des coudes, des poignets, et l'écart entre la main et sa prise (doit être nul). `zoom` : chaque main de près, des deux côtés.
3. `./tout.sh nom…` : les 32 poses en pleine qualité (`films/<nom>/`), et une vidéo pour l'œil.
4. `python geste3d.py nom <identifiant>.geste` : le fichier de l'app (environ 80 Ko), à mettre dans `ios-natif/App/GestesEncre` ; il écrit aussi ce que l'iPhone montrera, sur les deux fonds, et la vignette des listes.

Un mouvement qui tourne sans revenir en arrière (le vélo à bras) se marque `TOUR = True` : ses 32 poses font un tour complet, et l'app le rejoue toujours dans le même sens.

Une machine se modèle d'après une vraie photo (`../machines-salles.md`), sans logo. Son trajet vient de sa géométrie : le levier tourne autour de son axe, la main le suit ; une machine divergente ou convergente a des axes de travers (`rowing_div.py`).

## Le reste

- `rig3d.py` : la pose exacte (jambes et bras par calcul inverse, doigts refermés sur le diamètre de la prise, pouce). L'humérus tourne autour d'une position neutre (`_neutre`) : bras en bas le biceps regarde devant, bras en l'air il regarde la tête ; le deltoïde se tord, le biceps et le triceps tournent avec l'os. `bras` : la main est donnée ; `bras_dir` : les directions du bras et de l'avant-bras sont données.
- `mat3d.py` : tubes, disques, coussins, tôles. `pieces3d.py` : les pièces des machines de salle (cornes et disques, boudins, tôles à larmes) et les deux leviers symétriques, droits ou à l'axe de travers. `salle3d.py` : colonne à pile. `kit3d.py` : tour à poulie réglable, corde, étrier, haltères, bancs, cage.
- `peau3d.py` : la peau, après les os. La rotation d'un os sur lui-même se répartit le long du segment (le deltoïde reste à l'épaule), un muscle qui se raccourcit s'épaissit et un muscle étiré s'amincit, le relief vient en dernier. L'objet « Peau » est le seul que l'on rend.
- `epaule3d.py` : l'épaule élastique. Chaque muscle reste accroché où il l'est vraiment : le dentelé, les obliques et le bas des pectoraux aux côtes, le sous-épineux et les ronds à l'omoplate (qui pivote d'un tiers de la montée du bras), les tendons à l'humérus. Entre ces attaches la chair garde sa forme. Un nouveau muscle du tronc s'y déclare avec son attache, sinon il s'étire avec le bras.
- `rendu3d.py` : la scène, l'écorché (couleurs, fibres, muscles qui travaillent), les lampes, la caméra, le trait d'encre. Le trait se tire de la profondeur de l'image : le contour, et partout où une forme passe devant une autre.
- `corps3d.blend`, `carte.png`, `lab.png`, `bout.png`, `peint.png`, `cote.png`, `noms.txt`, `grossier.npz`, `vlab.npy` : le corps prêt à l'emploi.

## Refaire le corps

Dans l'ordre (3 minutes en tout) :

1. `corps3d.py` (MPFB2, corps MakeHuman CC0), puis `ecorche.py` : la peau fine sur laquelle les muscles se posent.
2. `muscles3d.py` : les muscles et les tendons, chacun décrit par quelques fibres. `couture` dit si le sillon entre deux muscles est franc ou léger (deux chefs du même muscle), `famille` et `masse` ce qui forme une seule bosse.
3. `textures.py` : pour chaque point de la peau (4 096 × 4 096), son muscle, la distance au bord, le sens des fibres. Une nappe qui se replie n'enferme que ce qui la touche ; les petits trous entre trois muscles se comblent.
4. `corps3d.py carrure`, puis `carrure.py` : la même peau aux proportions voulues. Mêmes points, même dépliage : la carte des muscles reste bonne. Les largeurs (épaules, côtes, taille) ont été mesurées sur une vidéo de référence, rapportées à la taille : épaules 27 % bras le long du corps, tronc 22 % sous les bras écartés, taille 15 %.
5. `corps_final.py` : chaque muscle est gonflé comme une toile tendue sur son contour ; la bouche est fermée, le mamelon effacé. Le relief est gardé à part (`relief_mm`), la peau est enregistrée sans lui. `GONFLE` règle sa force.

`python revue.py nom,nom… 15` : le corps sur toute l'amplitude de chaque articulation (17 mouvements, deux angles), puis `film_revue.py sortie.mp4` pour la vidéo et `bilan_revue.py` pour les muscles qui s'étirent ou grossissent trop. À regarder après tout changement du corps.

`python exo3d.py mesure nom,nom…` puis `python controle.py nom nom…` : les 32 poses sans image, en quelques secondes. Rien ne doit être signalé (mains et pieds sur leur prise, poignets, sauts). À refaire après tout changement du corps.

Il faut Python 3.11 avec `bpy==4.5`, `numpy`, `scipy`, `opencv-python-headless`, `Pillow`, `imageio-ffmpeg`. Les scripts se lancent depuis ce dossier et finissent par `os._exit` (bpy ne rend pas la main tout seul).
