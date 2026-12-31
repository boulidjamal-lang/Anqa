# Progrès en une page

Les maquettes de la page Progrès (demandées puis acceptées le 28 décembre 2026) et ce qui a été passé en revue avant de la coder. La page est dans
l'app : les règles dans `Coeur/Sources/AskesisCoeur/Reperes.swift` et les fichiers qu'il cite, les écrans dans `App/Sources/EcranProgres.swift`.

- `maquette.js` : les premières images (la page, le détail des repas, de la force et du poids).
- `etats.js` : la suite de `maquette.js` (à coller après elle, sans son dernier bloc) : la page et ses états — rien de noté, première
  semaine, plus de pesée, repas à moitié notés, valeur bizarre, but trop bas, objectif contraire, ça remonte, trop vite, but atteint, garder son
  poids.
- `mesurer.js` : la largeur, avec la vraie police, de tous les textes que la page peut écrire.
- `apercu.js` : un aperçu des vraies pages sans Mac, d'après ce que le cœur écrit et dessine (`ApercuProgresTests`, avec `APERCU=dossier`).

`BROUILLON` : le dossier de travail (les images, les polices). Sur un Mac, les mêmes cas se photographient par leur compte d'essai
(`Demonstration.casDeProgres`, captures `progres-vite`, `progres-vite.repas`…).

## Ce qui était faux dans l'ancien Progrès

1. La date d'arrivée glisse les jours sans pesée : avec une pesée par semaine et une perte parfaitement régulière, du 22 février au 18 mars en
   une semaine (vue sur 30 jours), puis elle revient. `rythmeTendance` compte les six jours où la ligne tient après la dernière pesée.
2. En 7 jours, une personne qui se pèse une fois par semaine ne voit jamais rien.
3. « Rythme durable », en vert, pour une prise de poids pendant une sèche, et en même temps « tu t'éloignes de ton objectif ».
4. « Ton poids est stable » et « à ce rythme, tu t'éloignes » ensemble : deux seuils différents.
5. Une date d'arrivée et « rythme durable » pour une personne trop mince, ou de moins de 18 ans, qui maigrit.
6. But dépassé dans le bon sens (visé 76, à 74,9 en sèche) : « Attention, tu t'éloignes ».
7. Période passée : la date d'arrivée part d'aujourd'hui avec le poids d'alors.
8. Pas et eau comptés seulement les jours où des repas sont notés : 9 000 pas tous les jours, et « Aucun pas noté ».
9. Un seul repas noté par jour, ou seulement aujourd'hui : « Aucune journée renseignée ».
10. Une seule pesée : « — » au lieu du poids.
11. « Protéines : 1,6 g/kg. Vise au moins 1,6 g/kg » (comparé avant l'arrondi) ; et jugées sur 70 kg quand aucun poids n'est connu.
12. Une journée à 25 000 kcal : 5 763 kcal par jour en moyenne sur la semaine, maintenance de 2 330 à 2 590 kcal.
13. Une pesée absurde écrase la courbe (749 kg : une ligne plate) ; trois pesées d'une autre personne : +4,5 kg par semaine, maintenance à 610 kcal.
14. Force « — » pour « Tout » et pour les premiers mois ; −40 % pendant une semaine légère, en 7 jours.
15. Zéro minute de cardio en rouge le premier jour, et chaque lundi matin.
16. « 1 jours », « 0 jours », « +0,0 kg » ; avec des données abîmées, « −0 L » et « durée moyenne NaN min ». Aucun plantage sur 600 comptes au
    hasard.

## Ce que fait la page

- Elle parle de maintenant, sur une fenêtre fixe ; la période reste dans le détail.
- Le rythme : six semaines comptées depuis la dernière pesée. Un avis à partir de quatre semaines, « à confirmer » à partir de deux (avant, il se
  trompe une fois sur deux). La date d'arrivée part de la dernière pesée, en début, milieu ou fin de mois.
- La balance est le juge : si le poids va au bon rythme, les repas vont bien, quoi que dise le carnet.
- Le rond est dans la bande verte quand le mot est vert, et seulement là. Pas de rond sans avis. Rien de rouge pour ce qui manque.
- Une valeur bizarre ne compte pas (ou est plafonnée), et la carte du bas demande de la vérifier.
- Un seul conseil à la fois ; jamais « mange moins » ni « encore … à perdre » quand maigrir est déconseillé.
