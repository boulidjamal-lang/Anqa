# Entraîner Gemma sur des photos de repas

`Gemma_repas_Askesis.ipynb` est un notebook pour Kaggle ou Google Colab (carte graphique T4 gratuite). Il :

1. entraîne Gemma 4 E2B (LoRA, Unsloth) au format exact de l'app (consigne de `MoteurGemma.analyserRepas`, schéma JSON) sur :
   - **Nutrition5k** (Google, CC BY 4.0) : ~2 600 assiettes pesées, photographiées du dessus, avec la mesure de profondeur sur une photo sur deux ;
   - **SNAPMe** (ministère de l'agriculture américain, CC BY-SA 4.0) : ~1 300 repas du quotidien photographiés au téléphone. Les quantités viennent du carnet alimentaire des participants, pas d'une balance. Gemma traduit les noms américains en français avant l'entraînement ;
   - **NutritionVerse-Real** (université de Waterloo) : ~620 photos d'assiettes pesées, prises à l'iPhone. **Décoché par défaut** (`AJOUT_NUTRITIONVERSE = False`) : sa licence, CC BY-NC-SA 4.0, interdirait l'usage commercial du modèle.
2. n'apprend pas les champs que ces bases ne connaissent pas : type, nom, marge, x et y.
3. compare Gemma avant et après sur des repas jamais vus (120 de Nutrition5k, 40 de SNAPMe, et 30 de NutritionVerse-Real s'il est coché), source par source. Il s'arrête si l'erreur ne baisse pas d'au moins 5 %.
4. arrête l'entraînement de lui-même au bout de `HEURES_MAX` heures (9 par défaut) pour que la suite finisse avant la limite de 12 h de Kaggle. L'entraînement est gardé dans `/kaggle/working`.
5. convertit Gemma en MLX 4 bits et le range exactement comme `mlx-community/gemma-4-e2b-it-4bit` à la révision de l'app :
   - mêmes 2 511 tenseurs ;
   - mêmes fichiers d'accompagnement.
6. l'envoie sur le compte Hugging Face de l'utilisateur, avec la licence de la donnée la plus stricte : CC BY-SA 4.0 par défaut (usage commercial permis, en citant les sources et en gardant la même licence). Le jeton `HF_TOKEN` vient des Secrets de Kaggle ou de Colab.

Le modèle publié garde la même taille (3,6 Go) : seuls les nombres changent, pas leur quantité.
Adopté (18 décembre 2026) : `IALocale.modeles` pointe sur `Askesis/gemma-4-e2b-askesis-repas-4bit` à la révision `62afd51836b8085dad2a6467fe995c5ef382380e` (mêmes 10 fichiers et 2 511 tenseurs que l'original, vérifiés). L'ancien Gemma est effacé au lancement ; il faut retélécharger 3,6 Go. Reste à l'essayer sur un iPhone.

Puis (19 décembre 2026) la révision `0c072b167758c7d673001694afa577bc84c0b774` du troisième entraînement (mêmes fichiers, mêmes tailles, mêmes 2 511 tenseurs). Comme les tailles sont identiques, la reprise du téléchargement aurait gardé l'ancienne version : l'app écrit maintenant la révision en cours dans le dossier (`.revision`) et efface au lancement toute autre version du modèle.

L'entraînement lui-même (l'adaptateur LoRA, ~100 Mo) est gardé dans le dépôt **privé** `Askesis/gemma-repas-lora` : un prochain entraînement pourra en repartir (reprise à ajouter au notebook).

Pour l'ouvrir :
- Kaggle : Create › New Notebook, puis File › Import Notebook. Dans Settings : Accelerator « GPU T4 x2 » et Internet « On » (téléphone vérifié). Dans Add-ons › Secrets : ajoute `HF_TOKEN` et coche-le.
- Colab : Fichier › Importer un notebook.

`ESSAI_RAPIDE` est coché par défaut (environ 30 minutes, rien n'est envoyé). Décoche-le pour le vrai entraînement (environ 5 à 6 h).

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

## Écarté

- **MM-Food-100K** (Hugging Face) : licence OpenRAIL-M réservée à l'usage non commercial, et des valeurs grossières (par exemple 300 g de poulet frit annoncés à 400 kcal) qui apprendraient des erreurs à Gemma.
