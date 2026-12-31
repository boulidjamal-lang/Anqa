# Vidéos d'exercices faites par une IA, en local

But : remplacer les vidéos SmartWorkout par les nôtres, sans film de personne. Le geste est calculé, l'IA dessine le personnage, le matériel est dessiné par formule.

## En 3D, sans IA (depuis le 31 décembre)

`corps3d/` : un corps écorché en 3D, posé par calcul, et les machines des salles modelées d'après leurs photos. Plus juste (mains sur la prise, coudes, trajet des machines), plus léger (environ 60 Ko), sans carte graphique ni Kaggle : c'est la chaîne à suivre pour les vidéos à refaire. Son mode d'emploi est dans `corps3d/LISEZMOI.md`. La suite de cette page décrit la chaîne d'avant, au trait d'encre.

## Une vidéo pour l'app

1. `exos.py` : le geste. Un squelette en 3D aux proportions du bonhomme, animé par une formule (où sont les mains, les coudes, le buste), et l'angle de vue. Ajouter un exercice = écrire sa formule et sa ligne dans `EXOS` (l'identifiant de l'exercice dans l'app, les muscles en couleur).
2. `materiel.py` : poulies, bancs, barres, machines, à l'encre, vus par la même caméra ; ce qu'il tient suit ses poings. `SCENES` : le cadrage.
3. `preparer_exercice.py`, `animer_exercice.py`, `decoder.py` : Wan 2.2 Animate 14B (Alibaba, Apache 2.0) donne le geste au bonhomme, en 4 étapes avec la LoRA lightx2v (Apache 2.0). Les haltères des développés sont dessinés sur l'image de départ : il les garde en main.
4. `monter_exercice.py` : agrandi quatre fois (realesr-animevideov3, BSD-3), détouré, posé avec son matériel, sans fond. `compresser.py` : les hachures qui tremblaient sont moyennées le long du mouvement, puis tout va dans un seul fichier, `<id>.geste`, à mettre dans `ios-natif/App/GestesEncre`. Il est fini : le même sur fond clair et sur fond sombre, avec la vignette des listes. La planche `prog/<nom>-monte.png` montre ce que l'iPhone lira vraiment (`lib_geste.sh` compile son lecteur).

```
./telecharger.sh                                  # une fois : 22 Go de modèles
./lib_geste.sh                                    # une fois : le lecteur de l'app, pour la planche de contrôle
python voir_exos.py ; python voir_materiel.py     # les gestes et le matériel en fils de fer, sans attendre
echo curl-corde >> ~/wan/prog/ordre.txt && ./programme.sh
```

L'aperçu : `python apercu.py ~/wan/prog/<nom>.apercu` dès la première étape sur quatre (4 minutes). Si le bras passe du mauvais côté, arrêter là et changer l'angle.

Environ 25 minutes par vidéo sans carte graphique (processeur Intel avec AMX, 15 Go de mémoire) : les poids sont lus du disque couche par couche (`grand.py`, `q8.c`).

## Toute la bibliothèque

Les 1 540 exercices sont décrits. Quarante ont leur formule à eux (`exos.py`, `materiel.py`) ; les autres viennent de règles, d'après leur nom anglais, leur muscle et leur matériel :

- `familles.py`, `familles_haut.py`, `familles_bas.py` : les gestes (développé, tirage, squat…), les poses libres (`corps`, `S`, `g_poses` : des poses clés mélangées) et le matériel qui les accompagne ; le cadrage se mesure tout seul (`cadrer`).
- `regles_haut.py`, `regles_bas.py`, `regles_sol.py` (abdos, gainage, poulies), `regles_poses.py` (haltérophilie, cardio, gymnastique, étirements, yoga) : qui prend quel geste. La première règle qui convient l'emporte. `regles.charger({id})` inscrit un exercice comme s'il était dans `exos.py`.
- `verifier_familles.py [id…]` : rien sous le sol, pas de coude ni de main qui se retourne d'une image à l'autre. `voir_familles.py 1900 planche.png "/motif du nom/"` : début, milieu et fin, pour l'œil.
- `verifier_corps.py <sortie.tsv> regles [id…]` (ou `app <clés> <poses>` pour les vidéos déjà faites) : l'angle de chaque articulation, les mains sur le matériel, ce qui traverse le corps, les pieds au sol, image par image ; les limites sont dans `LIMITES`.
- Les bras restent possibles tout seuls : `exos.bras_naturel` fait pivoter un coude qui forcerait l'épaule ou l'avant-bras, `exos.poignet_naturel` limite le poignet, `familles.accorder` met la main dans l'axe de la barre ou de la poignée que le matériel dessine (`materiel.Releve` la dessine à blanc). `exos.bras_imposes(geste)` garde les bras de la formule. `g_poses` ne s'arrête pas aux poses de passage.
- `verifier_noms.py` : chaque geste comparé à son nom anglais (assis, incliné, un bras, corde…). `verifier_membres.py` : genoux qui plient du mauvais côté, membres sous le sol.
- `ANGLES` (dans `regles.py`) : les angles de vue corrigés à la main, après avoir vu la vidéo. Quand le muscle qui travaille ne se voit que de dos, `familles.inscrire` passe derrière tout seul ; ce que le corps cache alors n'est pas demandé au modèle (`exos.Vue.cache`).
- Les noms qui tombaient dans une règle trop large (rowing renégat, pompes superman, cobra, jack…, étirements) ont leur propre geste à la fin de `regles_poses.py` (`revu`, `pareil`), d'après les consignes écrites de l'app. Toute la bibliothèque se relit en croquis avec `voir_familles.py`.
- Le cadre de la vidéo compte la chair (`Vue.chair` : fesses, dos, cheveux, semelles), et l'image de l'app s'élargit jusqu'au dessin (`monter_exercice.etendue`).
- Allongé, le modèle inventait un autre homme : `corps_encre.reference(couche=±90)` lui montre le personnage déjà couché. Ce qu'il invente quand même (un tabouret, des taches) est effacé à l'assemblage (`sans_objet`, `sans_taches`).
- `memes_gestes.tsv` : les exercices en double, qui prennent la vidéo de l'autre.

## Comparé à SmartWorkout

Le 31 décembre, les 532 vidéos ont été mises côte à côte avec la vidéo SmartWorkout du même exercice (la machine, la place des mains, l'exécution) : 318 bonnes, 25 petits défauts, 189 à refaire.

- `comparaison-smartworkout.tsv` : chaque écart (D : le dessin, E : l'exécution, K : le matériel, M : les mains, s : petit défaut), et ce que montre SmartWorkout.
- `a-redessiner.txt` : ceux qui ont été retirés de l'app en attendant leur nouvelle version ; elle montre leur vidéo SmartWorkout à la place, toute seule (`GestesEncre.geste` ne trouve plus de fichier). Une fois redessiné et jugé, un geste remis dans `GestesEncre` reprend sa place : l'enlever de cette liste.

## Tout dessiné par l'IA (« e=1 »)

Depuis le 31 décembre, l'homme, ses mains, la barre et la machine sont dessinés ensemble, dans la même image. Les formules ne posent plus rien sur le dessin final : elles donnent un croquis à suivre.

1. `croquis_scene.py` : le croquis complet (silhouette, poings refermés de `poings.py`, machine, poids, câble) et la place du corps (`place_du_corps`). Le cadre (`familles.cadrer`) garde toute la silhouette, et toute la machine tant que l'homme reste assez grand. Une main qui ne tient rien s'ouvre (`mains.py`) : à plat au sol ou contre un mur, souple sur la hanche ou à la tempe.
2. `consignes_ia.py` : la consigne écrite de l'exercice, mesurée sur le geste (position, prise, largeur des mains, angles, mains fixes ou libres), sauf les positions que la mesure dit mal (`POSTURES`). `consignes_precises.py` la complète, d'après le nom anglais : la position exacte, la charge ou le banc que le croquis montre, où l'élastique est noué, ce que tiennent les mains, le mouvement ; tout ce que le croquis dessine doit être nommé. `textes.py` l'encode (512 jetons au plus).
3. `ferme/ferme.py`, quatre étapes : le corps se dessine d'après le personnage et le squelette ; les mains, la machine et le fond repartent du croquis après chacune des trois premières (`FERME_MACHINE`, 1,1,1) ; la dernière reprend toute l'image ensemble. La couleur des muscles, posée sur le croquis (`muscles_croquis.py`), ne passe qu'après la première étape (`FERME_COULEUR`, 1,0,0) : elle dit où ils sont, l'IA les dessine avec leurs traits. Sans elle, le corps sort parfois blanc ; plus longtemps, les muscles deviennent des aplats ; un poids de 0,6 à la troisième étape laisse des ombres autour des disques.
4. `monter_exercice.monter_entier` détoure et range ; `juger.noter_entier` compare au croquis.

Les gestes suivent SmartWorkout et les machines des salles, exercice par exercice : `tirages.py`, `regles_sol.py`, `regles_fin.py`, et `regles_sw.py` (les écarts vus en comparant les 1 028 vidéos de référence une par une ; ces règles passent avant toutes les autres : `repris` reprend un geste existant, `bras_refaits` ne change que les bras, `renomme` décrit un exercice comme un autre). Un élastique est toujours noué à quelque chose (`familles._cage_bande`), et le cardio a ses muscles (`familles.CARDIO`), et une main ne retourne pas sa prise au milieu du mouvement (`exos.prise_tenue`). Un croquis corrigé après coup : « e=2 » sur sa ligne d'`ordre.txt`.

Les gestes ont aussi été mesurés : les articulations trouvées sur les deux images de SmartWorkout, comparées aux miennes sous le même angle (1 001 exercices : écart médian de 7 cm, 12 cm au plus pour neuf sur dix). Les machines sont rigides (`familles.py`, dans cet ordre) : `accorder` met la main dans l'axe de ce qu'elle tient ; `leve` lui fait suivre l'arc du levier autour de son pivot, à longueur constante (`.levier` sur le matériel) ; `prise_fixe` l'empêche de glisser sur la barre (`.barre`) ; à la Smith, `sur_rails` fait monter la barre droit et `visse` boulonne le bâti au sol (`.smith`).

Après un changement : `verifier_familles.py` (rien sous le sol, pas de saut, pas de main qui se retourne ; les gestes vifs restent signalés), `verifier_machines.py` (aucune barre ne s'allonge, aucun bâti ne glisse), `relire_consignes.py position|materiel|mains` (chaque phrase et ses exercices : une phrase fausse saute aux yeux).

## La ferme (Kaggle)

`ferme/Videos_exercices_Askesis.ipynb` calcule tout sur les deux cartes graphiques gratuites de Kaggle (T4). Il lance `ferme/ferme.py`, pris dans ce dépôt : le modèle est coupé en deux (17 blocs sur une carte, 23 sur l'autre), trois vidéos s'y croisent. La liste est `ferme/ordre.txt`, faite par `ferme/faire_ordre.py` (le programme de l'utilisateur, les classiques, ceux qui étaient faux, puis les plus courants ; `<nom> e=1` : dessiné en entier par l'IA, `graine=5` pour un autre tirage : la clé du fichier devient `<nom>-e1`, `<nom>-e1-g5`) ; les exercices que l'app n'affiche plus — les 497 « retirés » — viennent après une ligne `#`, tout à la fin ; elle est relue chaque minute, et le programme repart quand il change dans le dépôt. Tout part au fur et à mesure sur Hugging Face, dans `<compte>/gestes` : `images/` (ce que le modèle a dessiné), `grandes/` (quatre fois plus grand), `poses/` (le geste demandé et sa caméra), `planches/`, `journal.txt`, `panne.txt`.

L'assemblage n'a pas besoin de carte graphique : `monter_lot.py`, ou l'action « Vidéos des exercices » (`.github/workflows/gestes.yml`), qui le partage entre plusieurs machines ; les `.geste` et leurs planches sont dans ses artefacts. Une fois une vidéo jugée, sa clé va dans `ferme/montes.txt`. `juger.py` note chaque vidéo toute seule (écart avec le geste demandé, nombre de têtes, stabilité des couleurs) : ce qu'il signale est redemandé avec un autre tirage, le reste est quand même regardé avant d'entrer dans l'app.

`FERME_ESSAI=1 FERME_BLOCS=2 WAN=… SORTIE=… python ferme/ferme.py` : la même chaîne sur processeur, avec deux blocs du modèle ; l'action a son essai aussi (`essai`, sur `ferme/essai` : `squat`, matériel posé ; `squat-e1`, tout dessiné par l'IA).

## Le poids

Environ 100 Ko par exercice au lieu de 1,2 Mo, à la même netteté (1080 points de large). Ce qui compte, dans l'ordre mesuré :

- l'aller seul (l'app le rejoue à l'envers) et un seul fichier pour les deux fonds : quatre fois moins ;
- l'AV1 (libaom) au lieu du H.264, en pleine taille et très serré plutôt qu'en plus petit et moins serré : à poids égal, 1080 points à `crf` 56 sont plus fidèles que 810 points à `crf` 48 ;
- les couleurs sur deux axes à nous (celui du corail et son perpendiculaire), amplifiés : très serrées, les couleurs ordinaires tournent au vert et au gris ;
- `crf` 59 : au-dessous de cette qualité (61, 63), le trait reste net mais les bords droits qui bougent (les bras d'une machine) se crénellent.

## Choisir l'angle de vue (`tour`, `plongee` dans `EXOS`)

Le modèle ne reçoit qu'un squelette à plat : il ne sait pas ce qui est devant ou derrière.

- Des mains derrière la tête, vues de face, sont dessinées devant le visage : prendre le personnage de dos (extension des triceps derrière la nuque).
- Une main cachée par le buste se dessine quand même par-dessus : `cache=True` enlève du squelette les points que le corps couvre (rotation externe, de dos).
- Assis, les bras tendus devant et vu de trois quarts dos (`tour=-124`), le modèle retourne le personnage de face et colore la poitrine : tourner à -142 (rowing assis).
- Un bras pointé vers l'œil ne se lit pas : tourner de 40 à 50° (écarté à la poulie).
- Une pièce qui passe entre le buste et les bras (le pupitre) : de profil, elle se dessine devant le buste, sous les bras.
- De dos, le dessin ne montre pas la barbe : dès que la tête est de profil, le modèle invente un visage nu. `profil=True` met sur l'image de départ sa tête de profil (`tete-profil.png`), tournée vers la gauche.
- Le muscle en couleur doit se voir : les rotateurs de l'épaule (`omoplate`) seulement de dos ; de face, le triceps prend le dehors du bras (`triceps-dehors`).

## L'essai du 27 décembre 2026

`personnage.py`, `mouvement.py`, `preparer.py`, `animer.py`, `comparer.py` (retrouve les articulations sur la vidéo avec DWPose, Apache 2.0, et mesure l'écart avec le geste demandé), `montage.py`. Écart moyen, pour un homme de 1,80 m : curl 1,5 cm ; squat 2,1 cm (genou plié à 72° pour 71° demandés) ; soulevé de terre roumain à la barre 3,0 cm. Avec une consigne en texte seulement, le geste est une loterie : squat juste, curl faux.

```
python personnage.py 480 832 bonhomme.png halteres curl
python preparer.py curl1 bonhomme.png 384 672 61 curl        # nom, image, largeur, hauteur, images, geste [angle de vue] [zoom] [décalage]
python animer.py curl1 animate_curl 4 1                      # nom, consigne, étapes, graine
python decoder.py animate 20 sorties/curl1.latents
python comparer.py curl1 && python montage.py curl1 curl 20
```

`SANS_VISAGE=1` devant `preparer.py` : ne pas imposer de visage.
