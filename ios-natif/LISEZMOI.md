# L'app iPhone pure (Swift)

En chantier, à côté de l'app actuelle (`ios-app/`, l'appli web dans une coque iPhone). L'app du TestFlight ne
change pas tant que celle-ci ne fait pas au moins aussi bien. Les deux applis — le site et l'app iPhone — gardent
les mêmes comptes et le même serveur : ce qu'on note dans l'une se retrouve dans l'autre.

## Où on en est

| Pièce | État |
|---|---|
| `Coeur/` — données, réparation, fusion, synchronisation | fait, vérifié contre l'appli web |
| Connexion au serveur (comptes, lectures, envois) | à faire |
| Calculs (objectifs, totaux, tendance du poids…) | à faire |
| Écrans (SwiftUI) : Repas, Séance, Progrès, Profil | à faire |
| Santé, code-barres, IA, notifications, achats | à faire |

## Le cœur (`Coeur/`)

Un paquet Swift sans autre dépendance que Foundation : il se compile et se teste aussi hors d'un Mac.

- `JSON.swift` — une valeur JSON qui garde tout, y compris les champs que l'app ne connaît pas (l'appli web en
  ajoute au fil des versions : l'app iPhone ne doit jamais effacer ce qu'un autre appareil a écrit). Écriture
  canonique et lecture des nombres à l'identique de JavaScript.
- `Assainir.swift` — les données mal formées, réparées à l'entrée.
- `Fusion.swift` — la fusion à trois versions des journées et du profil.
- `Synchro.swift` — le dépôt d'un compte sur l'appareil et sa synchronisation (journées, profil, programmes,
  séances, exercices personnalisés).
- `Jours.swift` — les jours du calendrier (AAAA-MM-JJ).

### La règle : rendre exactement ce que rend l'appli web

Une règle différente d'un côté suffirait à perdre un repas ou à en doubler un. Le cœur n'est donc pas « réécrit
d'après » l'appli web : il est vérifié contre elle.

- `Tests/generer-vecteurs.js` ouvre l'appli web et appelle ses propres fonctions sur plus de 3 000 cas ; les
  tests Swift comparent (`VecteursTests`).
- `Tests/generer-scenarios.js` fait jouer à l'appli web des scénarios à deux appareils — gestes au hasard,
  synchros, pannes du serveur, gestes faits pendant un envoi — et note l'état de l'appareil et du serveur après
  chaque synchro ; le cœur Swift rejoue les mêmes gestes et doit retomber exactement sur les mêmes états
  (`ScenariosTests`). Le banc est celui de l'appli web (`mon-coach/tests/scenarios-synchro.js`), qui y vérifie
  aussi que tout finit d'accord, sans doublon ni perte.

Quand une règle de l'appli web change, les vecteurs se régénèrent depuis elle, et les tests disent ce qui ne suit
plus :

```
node ios-natif/Coeur/Tests/generer-vecteurs.js  <dossier du dépôt mon-coach>
node ios-natif/Coeur/Tests/generer-scenarios.js <dossier du dépôt mon-coach>
swift test --package-path ios-natif/Coeur
```

Sur un Mac de GitHub : Actions → « App iOS » → cocher « Seulement tester le cœur de l'app iPhone pure ».
