# Entraîner Gemma sur des photos de repas

`Gemma_repas_Askesis.ipynb` est un notebook pour Kaggle ou Google Colab (carte graphique T4 gratuite), réglé pour le quatrième entraînement (plus bas). Il :

1. entraîne Gemma 4 E2B (LoRA, Unsloth) au format exact de l'app (consigne de `MoteurGemma.analyserRepas`, schéma JSON), en repartant du dernier entraînement ;
2. n'apprend pas ce que les photos ne disent pas : type, nom du repas, x et y partout ; et, selon la source, les grammes ou les valeurs pour 100 g ;
3. compare Gemma avant et après sur des repas jamais vus, source par source. Il s'arrête s'il ne fait pas mieux que le Gemma de l'app ;
4. arrête l'entraînement de lui-même au bout de `HEURES_MAX` heures (10 par défaut) pour que la suite finisse avant la limite de 12 h de Kaggle. L'entraînement est gardé dans `/kaggle/working` ;
5. convertit Gemma en MLX, vérifie qu'il est rangé exactement comme `mlx-community/gemma-4-e2b-it-4bit` à la révision de l'app (mêmes 2 511 tenseurs, mêmes fichiers d'accompagnement), puis passe ses couches de langue en 6 bits et retire l'audio.
6. l'envoie sur le compte Hugging Face de l'utilisateur, avec la licence de la donnée la plus stricte : CC BY-NC-SA 4.0 avec les sources cochées aujourd'hui (pas d'usage commercial). Le jeton `HF_TOKEN` vient des Secrets de Kaggle ou de Colab.

Le modèle publié garde la même taille (3,6 Go) : seuls les nombres changent, pas leur quantité.
Adopté (18 décembre 2026) : `IALocale.modeles` pointe sur `Askesis/gemma-4-e2b-askesis-repas-4bit` à la révision `62afd51836b8085dad2a6467fe995c5ef382380e` (mêmes 10 fichiers et 2 511 tenseurs que l'original, vérifiés). L'ancien Gemma est effacé au lancement ; il faut retélécharger 3,6 Go. Reste à l'essayer sur un iPhone.

Puis (19 décembre 2026) la révision `0c072b167758c7d673001694afa577bc84c0b774` du troisième entraînement (mêmes fichiers, mêmes tailles, mêmes 2 511 tenseurs). Comme les tailles sont identiques, la reprise du téléchargement aurait gardé l'ancienne version : l'app écrit maintenant la révision en cours dans le dossier (`.revision`) et efface au lancement toute autre version du modèle.

L'entraînement lui-même (l'adaptateur LoRA, ~100 Mo) : celui du **2e** est dans le dépôt privé `Askesis/gemma-repas-lora`, celui du **3e** seulement dans la sortie du notebook Kaggle. Le quatrième range le sien dans le dépôt privé : le suivant en repartira tout seul.

Pour l'ouvrir :
- Kaggle : Create › New Notebook, puis File › Import Notebook. Dans Settings : Accelerator « GPU T4 x2 » et Internet « On » (téléphone vérifié). Dans Add-ons › Secrets : coche `HF_TOKEN`. Dans Input › Add Input › Your Work : le notebook du dernier entraînement (le +). La cellule 1 dit ce qui manque : il faut quatre ✅.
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

Passer en 6 bits seulement l'attention, les MLP, la table des mots ou les couches des recettes mixtes ne suffit pas (0,16 à 0,22). La table par couche, elle, ne perd rien en 4 bits (0,002). Le notebook met donc toutes les couches de langue en 6 bits et retire la partie audio, que l'app n'utilise pas (`Gemma4.sanitize` de mlx-swift-lm l'écarte) : 3,51 Go à télécharger au lieu de 3,55, 1 757 tenseurs au lieu de 2 511, environ 0,6 Go de mémoire en plus. `config.json` dit le nombre de bits de chaque partie ; l'app le lit déjà. Reste à mesurer sur le banc et sur un iPhone.

Le choix des photos (`suisse/`, dossier de travail donné par `SUISSE`) : `index.py` (les étiquettes des quatre fichiers de la copie Hugging Face), `empreintes.py` (une empreinte SigLIP2 par photo, environ 40 minutes sur 4 processeurs), `bruit.py` (les aliments qu'on voit sans étiquette), `choisir.py`, `planche_test.py` (les planches regardées à l'œil), `finir_choix.py` (les rangs collés dans le notebook). Les noms français sont dans `noms_fr.txt`, les familles d'aliments dans `familles.py`.

Ne pas apprendre « type : recette » pour tous les repas de plusieurs aliments : dans l'app, ce mot change le bouton en « Créer la recette et l'ajouter ».

## Écarté

- **MM-Food-100K** (Hugging Face) : licence OpenRAIL-M réservée à l'usage non commercial, et des valeurs grossières (par exemple 300 g de poulet frit annoncés à 400 kcal) qui apprendraient des erreurs à Gemma.
