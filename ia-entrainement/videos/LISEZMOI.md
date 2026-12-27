# Vidéos d'exercices faites par une IA, en local (essai du 27 décembre 2026)

But : remplacer les vidéos SmartWorkout par les nôtres, sans film de personne. Le geste est calculé, l'IA dessine le personnage.

1. `personnage.py` : le bonhomme à l'encre de l'app, de face, avec des haltères ou une barre, les muscles qui travaillent en couleur.
2. `mouvement.py` : le geste. Un squelette en 3D aux proportions du personnage, animé par des angles (curl, squat, soulevé de terre roumain), vu sous l'angle qu'on veut, puis tracé comme Wan l'attend. Ajouter un exercice = écrire sa formule.
3. `preparer.py`, `animer.py`, `decoder.py` : Wan 2.2 Animate 14B (Alibaba, Apache 2.0) donne le geste au personnage. En 4 étapes avec la LoRA lightx2v (Apache 2.0).
4. `comparer.py` : retrouve les articulations sur la vidéo obtenue (DWPose, Apache 2.0) et mesure l'écart avec le geste demandé.
5. `montage.py` : la vidéo en boucle, et le squelette à côté du résultat.

```
./telecharger.sh                                             # une fois : 22 Go de modèles
python personnage.py 480 832 bonhomme.png halteres curl
python preparer.py curl1 bonhomme.png 384 672 61 curl        # nom, image, largeur, hauteur, images, geste [angle de vue] [zoom] [décalage]
python animer.py curl1 animate_curl 4 1                      # nom, consigne, étapes, graine
python decoder.py animate 20 sorties/curl1.latents
python comparer.py curl1 && python montage.py curl1 curl 20
```

`SANS_VISAGE=1` devant `preparer.py` : ne pas imposer de visage. Sans carte graphique, les poids sont lus du disque couche par couche (`grand.py`, `q8.c`) et calculés sur le processeur.
