# Liaison IA → aliments : banc d'essai

Comment passer de la réponse de l'IA (Gemma ou Apple Intelligence : une liste d'aliments avec grammes, marge et valeurs pour 100 g) aux calories comptées dans le repas ? Ce dossier mesure les façons de faire sur des repas aux valeurs connues, avec les vraies réponses du Gemma de l'app. Le résultat est la liaison de l'app native (`ios-natif/Coeur/Sources/AskesisCoeur/LiaisonIA.swift` et `ReferenceAliments.swift`).

## Données

- **Repas de test** : les 295 assiettes jamais vues du 3e entraînement, mêmes tirages que sur Kaggle (Nutrition5k 120, JFB 60, SNAPMe 40, Nutrition5k de côté 40, NutritionVerse-Real 30, SimpleFood45 5). Les 24 consignes de JFB et SNAPMe qui donnaient une précision en anglais en sont retirées.
- **Réponses** : celles du Gemma de l'app (révision `0c072b16…`) remis en bfloat16 et lancé sur processeur. Elles retrouvent les erreurs mesurées sur Kaggle (Nutrition5k 105 kcal contre 109, de côté 88 contre 92, SimpleFood45 31 contre 31). 291 réponses sur 295 sont lisibles. Refait le 27 décembre 2026 avec le Gemma du quatrième entraînement (plus bas).
- **Table de référence** : CIQUAL 2020 de l'Anses (licence ouverte Etalab, compatible CC BY 4.0 : citer « Anses. 2020. Table de composition nutritionnelle des aliments Ciqual »). On garde 3 170 aliments ; pour 872 d'entre eux, les calories sont recalculées d'après les nutriments (coefficients du règlement UE 1169/2011).

## Méthode

- Chaque façon de faire donne un total de calories (et de protéines) par repas, comparé au vrai.
- Les réglages (seuil de confiance, poids du mélange, facteur) sont choisis sur 4/5 des repas et mesurés sur le 1/5 restant (validation croisée en 5 plis).
- L'écart à « IA brute » est donné avec son intervalle de confiance à 95 % (bootstrap apparié, 4 000 tirages).

## Résultats avec le Gemma du troisième entraînement (calories, 291 repas)

| Façon de faire | Erreur moyenne | Médiane | Erreur relative | Biais | Écart à l'IA brute [IC 95 %] |
|---|---|---|---|---|---|
| IA brute : grammes et valeurs de l'IA | 208 | 112 | 70 % | −157 | — |
| App avant : grammes + marge (20 % par défaut), valeurs de l'IA | 210 | 112 | 85 % | −75 | +2 [−12, +17] |
| App avant, valeurs CIQUAL | 207 | 106 | 85 % | −75 | −1 [−16, +16] |
| **App nouvelle : grammes de l'IA, CIQUAL si sûr (score ≥ 0,7), garde « cru »** | **207** | 115 | **70 %** | −157 | −1 [−8, +6] |
| Facteur seul ×1,15 (validation croisée) | 205 | | 75 % | | −2 [−7, +3] |
| Facteur ×1,2 + mélange IA/CIQUAL | 204 | | 87 % | | −4 [−12, +4] |

Protéines : même conclusion (nouvelle liaison 13,5 g contre 13,3 g pour l'IA brute, écart +0,2 [−0,2, +0,5]).

Ce qu'on en tire :

1. **Aucune liaison ne change significativement l'erreur** : tous les intervalles contiennent 0. Les valeurs pour 100 g de Gemma sont déjà bonnes (densité médiane à 0,94 du vrai, la même avec CIQUAL).
2. **L'erreur vient de ce que l'IA ne voit pas** : elle liste 1 aliment par repas en médiane quand il y en a 3, et sous-estime le poids (0,66 du vrai). Les calories annoncées valent 0,61 du vrai.
3. **Gonfler les grammes de la marge** baisse le biais mais double l'erreur sur les petits repas (85 % d'erreur relative contre 70 %) sans gain sur l'erreur moyenne : retiré.
4. **Une correction affine** (0,8 × total + 125 kcal pour les oublis) gagne 22 kcal en moyenne mais monte l'erreur relative à 172 % : écartée.
5. **CIQUAL comme filet** : quand le nom est sûr, la valeur vient d'une table officielle plutôt que d'une estimation, sans perte mesurable ; la garde « cru » évite les quinoa et riz crus (358 kcal) quand l'IA voit un plat cuit.

D'où la nouvelle liaison : grammes de l'IA (« ± marge » affichée, pas ajoutée), ton aliment au même nom s'il est plausible (à ×2 près des valeurs de l'IA), sinon CIQUAL si le nom est sûr, sinon l'estimation de l'IA. Plus de second appel à l'IA pour choisir une entrée. Les entrées de ta base, des aliments partagés et de la recherche en ligne restent proposées.

Non mesurable ici : ta base et la base partagée (données de production), et l'ancien choix par l'IA.

## Avec le nouveau Gemma (quatrième entraînement, 27 décembre 2026)

Mêmes 295 repas, avec la révision `a8b1a513…` telle que l'app la reçoit (6 bits). Sept réponses coupées à la limite du banc (900 jetons) sont refermées comme dans l'app (`JSONCoupe.swift`) : toutes sont lisibles. Moyenne et médiane de l'erreur, puis biais, en kcal :

| Façon de faire | Ancien Gemma (292 repas) | Nouveau Gemma (295 repas) | Écart à l'IA brute, nouveau Gemma [IC 95 %] |
|---|---|---|---|
| IA brute | 207, 113, −157 | 128, 58, +24 | — |
| Grammes + marge, valeurs de l'IA (l'app jusqu'au 19 décembre) | 209, 112, −74 | 245, 125, +207 | +117 [+91, +145] |
| **App : grammes de l'IA, CIQUAL si c'est le même aliment** | 207, 113, −158 | **129, 64, +21** | +1 [−3, +4] |
| Facteur seul, ×0,85 (validation croisée) | | 128, 66, −9 | 0 [−6, +6] |
| Correction affine, 0,85 × total + 25 kcal (validation croisée) | | 126, 60, −11 | −3 [−10, +6] |

1. **Gemma tombe juste en médiane** : poids annoncé 0,99 du vrai (0,66 avant), densité 1,00 (0,94), calories 1,01 (0,61), 3 aliments par repas quand il y en a 3 (1 avant). Il reste l'erreur de chaque repas, dans les deux sens.
2. **Ajouter la marge aux grammes doublerait presque l'erreur** : elle compensait un Gemma qui voyait trop peu. Ne pas la remettre.
3. **Rien ne fait mieux que la liaison de l'app** : ni l'IA brute, ni un facteur, ni une correction affine ne s'en écartent significativement. Elle reste donc comme elle est.
4. Protéines : 10,4 g d'erreur contre 10,1 pour l'IA brute (+0,3 [+0,1, +0,6]), surtout à cause de « bœuf », dont l'entrée la plus proche est « Boeuf, braisé » (32 g pour 100 g, 26 pour Gemma).

Les vraies valeurs du banc viennent surtout de tables américaines, que Gemma a apprises : elles avantagent un peu ses estimations face à CIQUAL.

## Le même aliment, ou rien (26 décembre 2026)

En relisant ce que la table donnait pour un millier de noms (ceux que Gemma a appris ou écrits, et 330 aliments courants), l'entrée prise d'office n'était pas toujours le bon aliment :

| Nom donné par l'IA | Pris avant | Maintenant |
|---|---|---|
| thé | Thé, feuille (232 kcal) | l'estimation de l'IA |
| pain de viande | Pain (aliment moyen) : 54 g de glucides au lieu de 0 | l'estimation de l'IA |
| patate douce | Pomme de terre, cuite | Patate douce, crue |
| poulet | Poulet, viande, crue (113 kcal) | l'estimation de l'IA |
| riz blanc, quinoa, pâtes | l'estimation de l'IA (l'entrée crue, à plus d'un facteur 2, était refusée) | l'entrée cuite |
| noix | Noix, fraîche (378 kcal) | l'estimation de l'IA |
| jambon | Jambon cru | l'estimation de l'IA |
| steak haché 5 % | Steak haché, cuit (aliment moyen), 231 kcal | Steak haché 5 % MG, cuit, 155 kcal |

Les règles ajoutées (`ciqual_lien.py`, et les mêmes dans l'app) :

1. l'entrée a tous les mots du nom (sauf la cuisson, comparée à part) et le nom a la garniture et le pourcentage de l'entrée ; sinon elle est seulement proposée ;
2. une viande, un poisson, un œuf ou une céréale crus ne sont trouvés que si le nom dit « cru » ;
3. feuille, graine, purée, fumé, fourré, germé, frais, moulu, boulettes, mousseux, demi-sel : comptés comme des formes transformées, à éviter quand le nom ne les demande pas ;
4. « patate douce », « sans sucre » et « 5 % » se lisent d'un bloc ; « non salé », « rayon frais », « à réchauffer » ne comptent pas.

Vérifié ensuite sur 20 noms donnés par le nouveau Gemma et jamais relus avant : un seul est pris dans la table (« oignons cuits »), à raison ; les autres gardent l'estimation de l'IA.

L'app et le prototype donnent exactement les mêmes entrées et les mêmes scores sur les 1 409 noms de `noms.txt` (`vecteurs_swift.py`).

## Liste des aliments habituels dans la consigne

L'app ajoutait à la consigne les aliments que tu manges souvent, avec « quand c'est le même aliment, reprends exactement son nom ». Même Gemma, mêmes 40 repas (10 par source), avec et sans une liste de 20 aliments courants (`habitudes.py`, `habitudes_analyse.py`), 37 réponses lisibles des deux côtés :

- 24 réponses sur 37 changent ;
- 15 noms de la liste sont recopiés, dont 5 sur des assiettes qui n'en ont pas : un poisson frit, des pois chiches au thon, un jus avec un œuf, tous notés « blanc de poulet cuit » ; une « souris d'agneau » et un « steak haché 5 % » sur deux plateaux de travers de porc et de makis ;
- la liste fait aussi oublier des aliments (une salade de 9 ingrédients réduite à « feuilles de moutarde ») ;
- erreur moyenne 296 kcal sans la liste, 322 avec : +26 [−14, +74], non significatif mais dans le mauvais sens.

La liste ne part donc plus dans la consigne des IA de l'iPhone (Gemma et Apple Intelligence ; Apple Intelligence n'a pas pu être mesuré ici). Tes aliments au même nom sont toujours pris, et les autres restent proposés après l'analyse. La consigne du serveur (identique à l'appli web) ne change pas.

## Scripts

Ils lisent et écrivent dans le dossier donné par la variable `BANC` (par défaut `travail`) : `banc/`, `gemma3e/` (le modèle) et `essai/run3/` (les données du notebook).

| Script | Rôle |
|---|---|
| `construire_test.py` | Les 295 assiettes de test, en exécutant les cellules du notebook (traduction remplacée par l'identité). |
| `vers_hf.py` | Le Gemma de l'app (MLX, 4 ou 6 bits) en bfloat16 au format Hugging Face, par morceaux (mémoire bornée). |
| `repondre.py` | Les réponses de Gemma, une ligne JSON par repas ; reprend où il en était. `FILS` règle le nombre de fils. |
| `construire_ciqual.py` | La table CIQUAL en JSON pour le banc et, en 2e argument, pour l'app (fichier identique à celui de l'app). |
| `ciqual_lien.py` | Le prototype de la recherche dans CIQUAL (mot principal, cuisson, morceau, mots pondérés). |
| `vecteurs_swift.py` | Les 1 409 noms (`noms.txt`) qui vérifient que `ReferenceAliments.swift` trouve exactement comme le prototype. |
| `evaluer.py` | La comparaison des façons de faire (validation croisée, bootstrap). `REPONSES` choisit le fichier de réponses, donc la version de Gemma. |
| `strategie_app.py` | La façon de l'app face à l'IA brute, pour une ou plusieurs versions de Gemma : à repasser à chaque nouvel entraînement. |
| `decomposer.py` | D'où vient l'erreur : poids, densité, nombre d'aliments. |
| `corriger.py` | Les corrections du total (facteur, affine, selon le nombre d'aliments). |
| `habitudes.py` | Les réponses de Gemma avec la liste des aliments habituels dans la consigne. |
| `habitudes_analyse.py` | Les mêmes repas avec et sans la liste : réponses changées, noms recopiés, erreur. |

Dépendances : `torch`, `transformers` 5.5, `pillow`, `xlrd`, `numpy` ; `mlx` pour `vers_hf.py`.
