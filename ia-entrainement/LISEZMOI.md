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
