# Entraîner Gemma sur des repas pesés

`Gemma_repas_Askesis.ipynb` est un notebook pour Kaggle ou Google Colab (carte graphique T4 gratuite). Il :

1. entraîne Gemma 4 E2B (LoRA, Unsloth) sur les photos du dessus de Nutrition5k (Google, CC BY 4.0), au format exact de l'app :
   - la consigne de `MoteurGemma.analyserRepas` ;
   - le schéma JSON ;
   - la mesure de profondeur sur une photo sur deux.
2. n'apprend pas les champs que Nutrition5k ne connaît pas : type, nom, marge, x et y.
3. compare Gemma avant et après sur des assiettes jamais vues. Il s'arrête si l'entraînement ne fait pas mieux.
4. convertit Gemma en MLX 4 bits et le range exactement comme `mlx-community/gemma-4-e2b-it-4bit` à la révision de l'app :
   - mêmes 2 511 tenseurs ;
   - mêmes fichiers d'accompagnement.
5. l'envoie sur le compte Hugging Face de l'utilisateur. Le jeton `HF_TOKEN` vient des Secrets de Kaggle ou de Colab.

Pour l'adopter, il faudra changer `IALocale.modeles` (dépôt, révision, taille), puis l'essayer sur un iPhone.

Pour l'ouvrir :
- Kaggle : Create › New Notebook, puis File › Import Notebook. Dans Settings : Accelerator « GPU T4 x2 » et Internet « On » (téléphone vérifié). Dans Add-ons › Secrets : ajoute `HF_TOKEN` et coche-le.
- Colab : Fichier › Importer un notebook.

Commence par cocher `ESSAI_RAPIDE`.

## Étape suivante prévue (après le résultat du premier entraînement)

Seulement si le premier entraînement fait mieux que Gemma d'origine. Un notebook qui ajoute :

- **SNAPMe** (ministère de l'agriculture américain, CC BY-SA 4.0) : 3 311 photos de vrais repas prises au téléphone. Les quantités sont déclarées par les participants, pas pesées. Il faut retrouver les grammes et les calories à partir des codes d'aliments américains.
- **NutritionVerse-Real** (Kaggle, CC BY-NC-SA 4.0) : 889 photos de 251 assiettes, à l'iPhone, sous 10 angles, pesées. **Pas d'usage commercial** : si l'app devient payante, ré-entraîner sans elle.
- **Un extrait de 3 000 photos de MM-Food-100K** (Hugging Face) : quantités estimées par les contributeurs. Sa licence n'est pas claire : la vérifier avant de lancer. Mêmes réserves que NutritionVerse-Real si l'app devient payante.

Environ 9 500 photos en tout, soit 8 à 9 h sur une T4 de Kaggle (12 h au plus par session). MM-Food-100K en entier (~80 h) ne passe pas.
Le modèle publié garde la même taille (3,6 Go) : seuls les nombres changent, pas leur quantité.
