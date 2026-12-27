# Entraîner Gemma sur des photos de repas

`Gemma_repas_Askesis.ipynb` est un notebook pour Kaggle ou Google Colab (carte graphique T4 gratuite), réglé pour le cinquième entraînement (plus bas). Il :

1. entraîne Gemma 4 E2B (LoRA, Unsloth) au format exact de l'app (consigne de `MoteurGemma.analyserRepas`, schéma JSON), en repartant du dernier entraînement ;
2. n'apprend pas ce que les photos ne disent pas : type, nom du repas, x et y partout ; et, selon la source, les grammes ou les valeurs pour 100 g ;
3. compare Gemma avant et après sur des repas jamais vus, source par source. S'il ne fait pas mieux que le Gemma de l'app, rien n'est converti ni envoyé, et le notebook finit sans erreur (l'entraînement reste dans sa sortie) ;
4. arrête l'entraînement de lui-même au bout de `HEURES_MAX` heures (10 par défaut) pour que la suite finisse avant la limite de 12 h de Kaggle. L'entraînement est gardé dans `/kaggle/working` ;
5. convertit Gemma en MLX, vérifie qu'il est rangé exactement comme `mlx-community/gemma-4-e2b-it-4bit` à la révision de l'app (mêmes 2 511 tenseurs, mêmes fichiers d'accompagnement), puis passe ses couches de langue en 6 bits et retire l'audio.
6. l'envoie sur le compte Hugging Face de l'utilisateur, avec la licence de la donnée la plus stricte : CC BY-NC-SA 4.0 avec les sources cochées aujourd'hui (pas d'usage commercial). Le jeton `HF_TOKEN` vient des Secrets de Kaggle ou de Colab.

Le modèle publié pèse 3,5 Go (3,6 Go jusqu'au troisième entraînement).
Depuis le 26 décembre 2026, `IALocale.modeles` pointe sur la révision `a8b1a5139413fb563aeef3d43d3d9456e6022f4b` (quatrième entraînement, 3 541 825 436 octets, 1 757 tenseurs ; chaque partie a bien le nombre de bits que dit `config.json`). L'app garde un dossier par révision : l'ancienne version répond jusqu'à ce que la nouvelle soit téléchargée.

Avant : (18 décembre 2026) `IALocale.modeles` pointe sur `Askesis/gemma-4-e2b-askesis-repas-4bit` à la révision `62afd51836b8085dad2a6467fe995c5ef382380e` (mêmes 10 fichiers et 2 511 tenseurs que l'original, vérifiés). L'ancien Gemma est effacé au lancement ; il faut retélécharger 3,6 Go. Reste à l'essayer sur un iPhone.

Puis (19 décembre 2026) la révision `0c072b167758c7d673001694afa577bc84c0b774` du troisième entraînement (mêmes fichiers, mêmes tailles, mêmes 2 511 tenseurs). Comme les tailles sont identiques, la reprise du téléchargement aurait gardé l'ancienne version : l'app écrit maintenant la révision en cours dans le dossier (`.revision`) et efface au lancement toute autre version du modèle.

L'entraînement lui-même (l'adaptateur LoRA, ~100 Mo) : celui du **4e** est dans le dépôt privé `Askesis/gemma-repas-lora` : le suivant en repartira tout seul. Celui du **3e** n'est que dans la sortie de son notebook Kaggle.

Pour l'ouvrir :
- Kaggle : Create › New Notebook, puis File › Import Notebook. Dans Settings : Accelerator « GPU T4 x2 » et Internet « On » (téléphone vérifié). Dans Add-ons › Secrets : coche `HF_TOKEN`. Rien à attacher : le dernier entraînement vient du dépôt privé `gemma-repas-lora` (un notebook attaché ne sert que si ce dépôt ne répond pas). La cellule 1 dit ce qui manque : il faut quatre ✅.
- Colab : Fichier › Importer un notebook.

`ESSAI_RAPIDE` : environ 40 minutes, rien n'est envoyé. Décoché par défaut ; le vrai entraînement prend 8 à 9 h.

## Résultats

- Premier entraînement, Nutrition5k seul (18 décembre 2026) : erreur moyenne 196 → 125 kcal, médiane 127 → 74 kcal, 106 % → 49 %. Refusé à tort par l'ancien critère (115 réponses lisibles sur 120 au lieu de 116).
- Deuxième entraînement, Nutrition5k + SNAPMe (18 décembre 2026, 134 min) : erreur moyenne 203 → 142 kcal, médiane 123 → 77 kcal, 106 % → 52 % (Nutrition5k 196 → 123 kcal, SNAPMe 225 → 199 kcal). Refusé à tort lui aussi (152 réponses lisibles sur 160 au lieu de 156) ; envoyé avec `FORCER_ENVOI`. Le critère tolère maintenant 5 % de réponses illisibles en plus : une réponse illisible compte déjà comme 100 % d'erreur, et l'app impose le format JSON.

## Troisième entraînement (préparé le 18 décembre 2026)

Sur demande, en assumant les licences non libres :
- reprise de l'entraînement précédent (`REPRISE = "Askesis/gemma-repas-lora"`) : « Avant » est alors le Gemma déjà dans l'app ;
- Nutrition5k vu de côté : la première image d'une vidéo par assiette (2,5 Mo téléchargés sur 30 à 45), environ 3 500 photos ;
- SNAPMe montré deux fois ;
- NutritionVerse-Real (CC BY-NC-SA 4.0) ;
- January Food Benchmark (January AI, licence des données non précisée) : 861 repas sur 1 000. Les quantités (tasses, tranches) sont converties en grammes : au poids s'il est donné, au volume pour les boissons, sinon calories ÷ kcal pour 100 g (table de 413 aliments écrite pour l'occasion, puis table USDA SR Legacy). 90 aliments frits ou panés.

- Food Portion Benchmark (ISSAI, CC BY-NC 4.0) : 2 000 photos de plats d'Asie centrale pesés, sous plusieurs angles. Il ne donne que les grammes : les valeurs pour 100 g sont masquées à l'entraînement (Gemma n'apprend que les noms et les grammes) ;
- SimpleFood45 (Purdue, CC BY-NC-ND 4.0) : 420 photos de 45 aliments pesés avec leurs calories ; protéines, glucides, lipides masqués.

Comparaison sur 120 + 40 + 30 + 40 + 60 + 5 repas jamais vus. La fiche du modèle publié dit « CC BY-NC-SA 4.0 » et que la licence de JFB n'est pas précisée.

Résultat (Kaggle, 18-19 décembre 2026, environ 8 h ; 12 269 exemples, 1 534 pas), adopté sans forcer l'envoi :

| Sur 295 repas jamais vus | Avant (2e entraînement) | Après |
|---|---|---|
| Réponses lisibles | 272 | 285 |
| Erreur moyenne | 211 kcal | 180 kcal |
| Erreur médiane | 109 kcal | 94 kcal |
| Erreur moyenne en grammes | 140 g | 118 g |

Par source (erreur moyenne) : JFB 268 → 241 kcal, Nutrition5k 123 → 109, vues de côté 103 → 92, NutritionVerse-Real 606 → 452, SimpleFood45 89 → 31, SNAPMe 215 → 205 kcal mais 62 → 106 % en erreur relative (il surestime de petits repas de SNAPMe : à surveiller, ce sont les photos les plus proches de l'app).

Les essais ratés avant celui-ci, tous par manque de mémoire de la machine (environ 29 Go) : la liste d'exemples gardait les 12 000 photos ouvertes (corrigé : le collateur ouvre chaque photo au moment du pas) ; la version d'Unsloth du 18 décembre à 13 h change le rangement de l'entraînement en mémoire (le notebook installe maintenant `unsloth==2026.12.10` et `unsloth_zoo==2026.12.8`, celles des entraînements réussis) ; la mémoire est rendue au système après chaque étape et relevée (« 🧠 Mémoire »).

## Quatrième entraînement (préparé le 26 décembre 2026)

Le but : que Gemma nomme tous les aliments d'une photo.

Pourquoi il n'en nommait qu'un, mesuré sur les 295 réponses du banc (`liaison/`) : quand il donne au repas le nom de son premier aliment (« poulet grillé »), il s'arrête à cet aliment 140 fois sur 156 alors qu'il y en a plusieurs ; quand il lui donne un autre nom (« petit-déjeuner »), il en liste plusieurs 46 fois sur 46. Les entraînements d'avant l'avaient appris sans le vouloir : un repas de plusieurs aliments s'y appelait toujours « Assiette composée », un aliment seul portait son nom. Le nom n'était pas appris, mais Gemma lit ce qu'il vient d'écrire.

Ce qui change :
- le nom et le type du repas ne disent plus combien il y a d'aliments (`entete`, cellule 5) ;
- une photo sur six ne montre qu'un aliment, au lieu de près d'une sur deux ;
- **MyFoodRepo** (EPFL, Suisse, CC BY 4.0) : 5 600 photos de repas du quotidien prises au téléphone, dont 4 900 à plusieurs aliments, choisies parmi 37 910. Chaque aliment y est nommé, sans poids : Gemma n'y apprend que les noms. Étiquettes traduites en français (498 noms). Écartées : les photos dont l'étiquette semble oublier un aliment (repérées par un classifieur appris sur les autres photos), les presque-doublons, les floues ;
- la marge d'erreur de chaque poids est apprise (30, 50 ou 60 % selon l'aliment, d'après les erreurs mesurées) : Gemma disait 100 % une fois sur deux ;
- trois réponses sur quatre sont écrites avec des espaces, comme Gemma les écrit de lui-même ;
- la comparaison compte aussi les aliments retrouvés, avec 60 repas suisses vérifiés à l'œil en plus des 295 repas du troisième entraînement. L'envoi est permis si l'erreur sur les calories baisse d'au moins 5 %, ou si elle ne monte pas (à 2 % près) et que Gemma retrouve au moins 10 points d'aliments de plus sur les repas suisses.

La compression, aussi. Les mesures de Kaggle portent sur Gemma en 16 bits ; l'app reçoit une version compressée, et sur le même banc elle se trompe de 220 kcal en moyenne au lieu de 180. Ce que chaque réglage change à ses réponses (`compression/kl.py`, Gemma d'origine, 8 repas, 1 609 jetons) :

| Couches de langue | En mémoire | Écart aux réponses 16 bits (KL) | Même mot choisi |
|---|---|---|---|
| 4 bits (jusqu'ici) | 1,3 Go | 0,22 | 91 % |
| 4 bits, groupes de 32 | 1,4 Go | 0,20 | 92 % |
| 5 bits | 1,6 Go | 0,07 | 95 % |
| **6 bits** | 1,9 Go | 0,015 | 97 % |
| 8 bits | 2,4 Go | 0,003 | 99 % |

Passer en 6 bits seulement l'attention, les MLP, la table des mots ou les couches des recettes mixtes ne suffit pas (0,16 à 0,22). La table par couche, elle, ne perd rien en 4 bits (0,002). Le notebook met donc toutes les couches de langue en 6 bits et retire la partie audio, que l'app n'utilise pas (`Gemma4.sanitize` de mlx-swift-lm l'écarte) : 3,51 Go à télécharger au lieu de 3,55, 1 757 tenseurs au lieu de 2 511, environ 0,6 Go de mémoire en plus. `config.json` dit le nombre de bits de chaque partie ; l'app le lit déjà. Mesuré sur le banc (résultats plus bas) ; reste à mesurer la vitesse et la mémoire sur un iPhone.

Le choix des photos (`suisse/`, dossier de travail donné par `SUISSE`) : `index.py` (les étiquettes des quatre fichiers de la copie Hugging Face), `empreintes.py` (une empreinte SigLIP2 par photo, environ 40 minutes sur 4 processeurs), `bruit.py` (les aliments qu'on voit sans étiquette), `choisir.py`, `planche_test.py` (les planches regardées à l'œil), `finir_choix.py` (les rangs collés dans le notebook). Les noms français sont dans `noms_fr.txt`, les familles d'aliments dans `familles.py`.

Résultat (Kaggle, 26 décembre 2026, 9 h 30 ; 13 131 exemples, 1 642 pas), adopté sans forcer l'envoi :

| Sur les repas jamais vus | Avant (3e entraînement) | Après |
|---|---|---|
| Réponses lisibles (sur 355) | 349 | 345 |
| Aliments par repas (3,5 en vrai) | 1,7 | 3,1 |
| Aliments retrouvés | 36 % | 63 % |
| Aliments justes | 75 % | 72 % |
| Erreur moyenne | 173 kcal | 118 kcal |
| Erreur médiane | 89 kcal | 50 kcal |
| Erreur moyenne en grammes | 113 g | 77 g |

Par source (erreur moyenne, puis aliments retrouvés) : JFB 241 → 168 kcal, 25 → 53 % ; Nutrition5k 99 → 67 kcal, 41 → 64 % ; vues de côté 92 → 64 kcal, 40 → 60 % ; NutritionVerse-Real 452 → 230 kcal, 43 → 85 % ; SNAPMe 182 → 173 kcal, 29 → 47 % ; SimpleFood45 31 → 44 kcal (5 photos) ; repas suisses 39 → 79 % des aliments retrouvés.

Compressé comme dans l'app, sur les 295 repas du banc (`liaison/`, 27 décembre 2026) :

| 295 repas aux calories connues | Avant (3e, 4 bits) | Après (4e, 6 bits) |
|---|---|---|
| Erreur moyenne | 220 kcal | 136 kcal, écart −85 [−129, −41] |
| Erreur médiane | 124 kcal | 62 kcal |
| Erreur moyenne en grammes | 129 g | 84 g |
| Aliments par repas (3,7 en vrai) | 1,7 | 3,2 |

Par source : Nutrition5k 112 → 72 kcal, vues de côté 96 → 56, JFB 314 → 216, NutritionVerse-Real 597 → 292, SNAPMe 271 → 177, SimpleFood45 31 → 47 (5 photos). Une réponse illisible compte ici pour une erreur entière ; les sept du nouveau Gemma étaient coupées par la limite du banc, et l'app les referme : 128 kcal d'erreur moyenne. La compression coûte donc 10 à 18 kcal, contre 40 pour l'ancienne en 4 bits.

Ne pas apprendre « type : recette » pour tous les repas de plusieurs aliments : dans l'app, ce mot change le bouton en « Créer la recette et l'ajouter ».

## Cinquième entraînement (27 décembre 2026, pas adopté)

Le but : que Gemma pèse mieux les repas de plusieurs aliments. Il y manquait des assiettes dont chaque aliment est pesé.

| Photos | Combien | Ce que Gemma y apprend |
|---|---|---|
| **Flavoria** (université de Turku, Finlande ; CC BY 4.0) : un self où chaque plat est posé sur une balance, 5 aliments par assiette | 747 assiettes, montrées 2 fois | noms et grammes |
| **FLIC** (universités de Milan-Bicocca et de Parme, Italie ; CC BY 4.0) : plateaux de cantine, pleins puis avec les restes | 322 plateaux, montrés 2 fois | noms et grammes |
| **MyFoodRepo** (Suisse) : aucune des 5 600 photos du quatrième | 2 432 | noms |
| **Nutrition5k** de côté : une autre caméra pour chaque assiette | 1 900 | tout |
| **Nutrition5k** du dessus : d'autres assiettes qu'au quatrième, retournées | 950 | tout |
| **Food Portion Benchmark** : aucune des photos des troisième et quatrième | 700 | noms et grammes |
| SNAPMe, JFB, NutritionVerse-Real, SimpleFood45 : les mêmes, en miroir | 2 457 | comme avant |

Environ 10 600 exemples, dont un sur dix d'un seul aliment : 5 à 6 h d'entraînement, 9 h en tout.

- La deuxième photo d'une assiette de Flavoria (détourée en rond sur fond noir) est tournée au hasard et posée sur une table, avec son ombre (`sur_table`) : elle ressemble à une photo de téléphone. Celle d'un plateau de FLIC est retournée.
- Ce qui se voit sans avoir été pesé (surtout les sauces en libre-service de Flavoria, 214 assiettes en tout) est nommé, et ses grammes ne s'apprennent pas (`"grams:mayonnaise"` dans `masquer`, `champs_caches` cellule 7).
- Les étiquettes de Flavoria ont été comparées aux photos : un classifieur par aliment et par jour montre les assiettes où l'étiquette et la photo se contredisent (`flavoria_controle.py`), regardées une par une. Une centaine d'assiettes corrigées, et onze jours où un bac de crudités ne contenait pas ce que disait le menu (`flavoria_corrections.txt`).
- La comparaison garde les 295 repas aux calories connues et les 60 repas suisses, et y ajoute 62 assiettes de Flavoria et 50 plateaux de FLIC, de jours jamais montrés. Elle sépare calories connues et poids connus, et dit quelle part du vrai poids Gemma annonce.
- L'envoi est permis si l'erreur sur les calories baisse d'au moins 5 % ; ou si elle ne monte pas (à 2 % près) et que Gemma retrouve au moins 5 points d'aliments de plus (repas suisses et cantines) ou se trompe d'au moins 10 % de moins sur les poids. La référence est la meilleure des deux : « Avant », ou les 118 kcal du quatrième entraînement. Si « Avant » est bien au-dessus, l'entraînement repris n'est pas le bon : le notebook s'arrête avant d'entraîner.
- Un gros téléchargement coupé reprend où il en était. Flavoria n'est lu que par morceaux (1,4 Go sur 2,6). Si Zenodo ou Google Drive ne répondent pas, l'entraînement continue sans ces photos et le dit.

Le choix des photos (`cantines/`, dossier de travail donné par `CANTINES`) : `flavoria_index.py` et `flavoria_lire.py` (les photos de l'archive, les pesées de chaque plateau), `flavoria_choisir.py` (les associer, écarter les pesées invraisemblables), `flavoria_bras.py` (la photo la plus dégagée de chaque repas), `flavoria_finir.py` (assiettes cachées écartées, sauces ajoutées, corrections), `flic_choisir.py` (menu de chaque jour vérifié à l'œil), `suisse_2.py` (les photos suisses restantes, tri un peu moins sévère), `ecrire_choix.py` (les listes collées dans le notebook). Les noms français de Flavoria sont dans `flavoria_noms_fr.txt` ; `sortes.txt` donne à chaque plat des valeurs courantes pour 100 g, que Gemma lit sans les apprendre.

Résultat (Kaggle, 27 décembre 2026, un peu moins de 9 h dont 386 minutes d'entraînement, allé au bout) : **pas mieux, rien n'est publié**. L'app garde le Gemma du quatrième entraînement.

| Repas jamais vus | Avant (4e entraînement) | Après |
|---|---|---|
| Erreur moyenne sur les calories (295 repas) | 118 kcal | 121 kcal |
| Erreur moyenne en grammes (407 repas) | 88 g | 81 g |
| Aliments retrouvés (467 repas) | 64 % | 67 % |

| Source | Calories | Grammes | Aliments retrouvés |
|---|---|---|---|
| FLIC (50) | — | 101 → 69 | 54 → 78 % |
| Flavoria (62) | — | 145 → 118 | 72 → 77 % |
| JFB (60) | 168 → 181 | 117 → 128 | 53 → 55 % |
| MyFoodRepo (60) | — | — | 76 → 72 % |
| Nutrition5k (120) | 66 → 82 | 50 → 51 | 64 → 63 % |
| Nutrition5k de côté (40) | 64 → 57 | 47 → 47 | 60 → 63 % |
| NutritionVerse-Real (30) | 230 → 199 | 100 → 103 | 85 → 84 % |
| SNAPMe (40) | 173 → 163 | 118 → 106 | 49 → 55 % |
| SimpleFood45 (5) | 44 → 58 | 8 → 19 | 100 → 100 % |

Tout le gain vient des deux cantines qu'il venait d'apprendre (grammes 125 → 96, aliments retrouvés 64 → 77 %). Sur les 355 autres repas, rien ne change : 118 → 121 kcal, 77 → 78 g, 64 → 65 % d'aliments retrouvés. Il a manqué l'envoi de peu (120 kcal auraient suffi, grâce aux noms), mais il n'aurait rien apporté aux repas de tous les jours, pour 3,5 Go à retélécharger. Encore plus de photos publiques n'améliorent donc plus ce modèle : un sixième entraînement du même genre n'est pas utile.

## Deux étiquettes fausses (27 décembre 2026)

Dans NutritionVerse-Real, le poulet entier porte les valeurs d'une barre de céréales (480 kcal, 64 g de glucides pour 100 g) et l'œuf dur celles du blanc d'œuf (48 kcal). Le Gemma de l'app les a apprises, avec le poids du plat, toujours le même : devant du poulet rôti, il récite 525 g à 480 kcal, soit 2 520 kcal. L'app les corrige (`liaison/LISEZMOI.md`). Le notebook lit maintenant les bonnes valeurs et laisse de côté les 32 assiettes qui montrent un poulet ou un pain de viande entier. Avant d'ajouter une collection : comparer ses valeurs à CIQUAL, et se méfier d'un aliment au poids toujours identique.

## Écarté

- **MM-Food-100K** (Hugging Face) : licence OpenRAIL-M réservée à l'usage non commercial, et des valeurs grossières (par exemple 300 g de poulet frit annoncés à 400 kcal) qui apprendraient des erreurs à Gemma.
- **FoodLogAthl-218** (Japon) : réservé aux universités. **UTokyoFood3D** : formulaire qui demande d'appartenir à une université.
- **Intake24**, repas nordiques, **LeFood-Set** : photos derrière une connexion ou un contrôle anti-robot, donc pas téléchargeables par le notebook.
- **CGMacros** : pas de noms d'aliments. **NutriConv**, **PANCAKE** : trop peu de photos, trop petites. **DishSeg24K** (cantines chinoises) : noms sans poids, cuisine éloignée de celle de l'app.
- **ASA24** (ministère américain, 17 146 photos de portions, chacune à un poids connu) : un seul aliment détouré par photo, 307 × 230 pixels au plus. Possible plus tard pour les portions.
- **foodv2** (Turquie) : photos prises sur des sites de livraison.
