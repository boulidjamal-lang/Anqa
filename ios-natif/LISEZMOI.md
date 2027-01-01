# L'app iPhone pure (Swift)

En chantier, à côté de l'app actuelle (`ios-app/`, l'appli web dans une coque iPhone). L'app du TestFlight ne
change pas tant que celle-ci ne fait pas au moins aussi bien. Les deux applis — le site et l'app iPhone — gardent
les mêmes comptes et le même serveur : ce qu'on note dans l'une se retrouve dans l'autre.

## Où on en est

| Pièce | État |
|---|---|
| `Coeur/` — données, réparation, fusion, synchronisation | fait, vérifié contre l'appli web |
| Connexion au serveur (compte, lectures par pages, envois) | fait, vérifié contre les demandes de l'appli web |
| Données gardées sur l'appareil (journal d'écritures, photo du compte) | fait : une écriture coupée ne perd ni n'abîme rien |
| Session gardée dans le trousseau de l'iPhone | écrit, à essayer sur un Mac puis sur un iPhone |
| L'app sans ses écrans (compte, données, envois) et un compte de démonstration | fait |
| Écrans : connexion, accord à donner, Repas du jour, ajout à la main, profil | écrits, compilés et photographiés sur un Mac de GitHub |
| Feuille « Ajouter » : habitués du repas, repas à reprendre, « Déjà mangé », portion à régler, favoris | fait, mêmes règles et mêmes données que l'appli web. Disposition (`FeuilleAjout.swift`, décembre 2026) : en haut, le nom du repas (le toucher en propose un autre) ; au milieu, les repas à reprendre (« Comme hier ») et les habitués en tuiles, qu'un toucher ajoute à la quantité de la dernière fois et qu'un autre retire (appui long : corriger ses valeurs, l'épingler, le retirer de la liste) ; tout le reste en bas, sous le pouce : le dernier ajout et sa quantité (−, +, tapée, ou toute prête), la recherche, Scanner, Photo IA, Recette, où en est le repas, « Terminé ». Pendant une recherche, les résultats prennent la place des tuiles, puis « Saisir … à la main » au nom tapé. Un code-barres tapé dans la recherche (8, 12, 13 ou 14 chiffres, clé juste) est cherché tout de suite comme au scanner — ta base, les aliments partagés, puis OpenFoodFacts — ; 8 à 14 chiffres sans clé juste : la ligne « Chercher le code-barres … » (`CodeBarre`, `codeBarreComplet` du site, `CodeBarreTests`) |
| Un aliment noté : toucher pour modifier sa quantité ou son unité, glisser pour le dupliquer ou le retirer | fait, mêmes règles que l'appli web (fibres, sel, poids cuit et eau bue suivent) ; en plus, dans l'app : le passer à un autre repas (la fiche, ou l'appui long › « Déplacer vers ») et corriger ses valeurs pour 100 g |
| Eau bue (besoin du jour, +250 ml, +500 ml, +1 L, autre quantité), pas du jour, pesée du jour | fait, mêmes règles, mêmes garde-fous et mêmes phrases que l'appli web |
| Profil : objectif (maintien, recomposition, sèche, prise de masse), ajustement d'après la balance, sexe, âge, taille | fait, mêmes règles que l'appli web |
| « Ta journée » : d'où vient l'objectif (dépense estimée ligne par ligne, eau, ajustement d'après la balance) | fait, mêmes lignes que l'appli web |
| Création de compte (email, mot de passe, nom d'utilisateur, deux accords), email à confirmer, mot de passe oublié, changement de mot de passe, nom d'utilisateur (enregistré à la première connexion, demandé s'il manque), suppression du compte | fait, mêmes vérifications dans le même ordre, mêmes phrases et mêmes demandes que l'appli web ; écrans écrits |
| Calculs du jour (totaux, objectif, macros, séance prévue, ajustement à la balance) | fait, mêmes chiffres que l'appli web |
| Recherche d'aliments en ligne (base, aliments des utilisateurs, USDA), aide « pesé cuit ? » | fait, mêmes demandes et mêmes règles que l'appli web |
| Code-barres : lu par la caméra ou tapé ; notre base d'abord (aliments des utilisateurs, base d'aliments), puis OpenFoodFacts, puis ce qui a déjà été mangé | fait, mêmes demandes et mêmes règles que l'appli web ; la caméra reste à essayer sur un iPhone |
| Recettes : les siennes (créer, modifier, supprimer, une portion d'un toucher, les ingrédients d'un aliment réglés un à un), celles que l'administration partage, et les 1 723 d'Askēsis (catégories, recherche par nom puis ingrédients, affinages « protéinées / mon reste / végétariennes », tri, fiche à ½–4 portions, source citée) | fait, mêmes valeurs, même ordre et mêmes phrases que l'appli web ; écrans écrits |
| Apple Santé : pas des 7 derniers jours (la plus grande valeur gagne), pesées et masse grasse des 90 derniers (jamais par-dessus une saisie), à l'ouverture et à chaque retour dans l'app, une fois par minute au plus ; dans l'app, les séances de sport aussi (`SanteSeances.swift`) | cœur fait, mêmes journées et mêmes mesures que l'appli web sur 300 comptes au hasard ; lecture HealthKit et réglage dans Profil écrits, à essayer sur un iPhone |
| Notifications : fin de repos (sonne écran verrouillé), séance laissée en plan 30 min après la dernière action ; rappels des 7 prochains jours — protéines, hydratation, séance prévue (1 h avant, puis si pas faite), pesée, série en danger ; réglés dans Profil | cœur fait, mêmes notifications que l'appli web (468 fins de repos, 201 rappels de pause, 2 438 rappels du jour sous 3 fuseaux) ; envoi par l'iPhone essayé au simulateur (accueil, écran verrouillé, app ouverte, app fermée) ; le rappel « défi de la semaine » attend le passe de saison |
| Analyser un repas (photo, description, ou les deux) par l'IA en ligne : l'accord demandé une fois, la photo réduite, l'analyse déposée au serveur qui la relance jusqu'à réussir (appli ouverte ou fermée), le résultat retrouvé au retour (« Ton analyse de repas est prête »), puis chaque aliment associé à une entrée de ta base (ou créé), ses quantités réglées, l'ajout au repas ou la création de la recette ; l'aliment nouveau rejoint la base des utilisateurs | fait, mêmes consignes, mêmes calculs (poids, médiane des trois estimations, marge, total annoncé), mêmes demandes au serveur (72 scénarios) et mêmes phrases que l'appli web ; écrans écrits, à essayer sur un iPhone avec le vrai serveur |
| Analyse d'un repas par Apple Intelligence (sur l'iPhone, sans réseau ni accord ; le texte dès iOS 26, la photo avec iOS 27), le coach du jour, les idées de repas et le bilan de période par elle aussi ; choix du moteur dans Profil › Intelligence artificielle ; repli sur l'IA en ligne si elle échoue (coach, idées, bilan) ou manque | fait côté cœur (14 scénarios avec un faux moteur : aucune demande en ligne, aucun accord, la photo seulement quand l'iPhone la lit, le choix du moteur, les replis) ; le modèle lui-même (FoundationModels, même code que l'app Capacitor) ne se lance que sur un iPhone compatible : à essayer sur un vrai iPhone 15 Pro ou plus récent |
| Modèle des serveurs privés d'Apple (Private Cloud Compute, iOS 27) : les demandes d'Apple Intelligence passent d'abord par lui, l'iPhone répond seul sans réseau, à la limite du jour ou si le serveur échoue ; interrupteur « Serveurs privés d'Apple » dans Profil › Intelligence artificielle, avec la dernière réponse ; coupé au lancement suivant si l'app s'est fermée pendant une de ses réponses (le plantage de FoundationModels vu sur iOS 27.2 et 27.2.1 dans l'app Capacitor) | actif : Apple a accordé l'autorisation au compte (décembre 2026) ; `com.apple.developer.private-cloud-compute` dans les autorisations de l'app et `AskesisModeleServeur: true` dans Info.plist (project.yml). La conversation avec Hector passe aussi par lui, l'iPhone reprenant le fil s'il ne répond pas. Si la signature refuse l'autorisation, cocher la capacité « Access to models on Private Cloud Compute » sur l'identifiant de l'app, com.jambou.askesis (developer.apple.com, Identifiers). Erreurs du serveur dans le SDK (Xcode 27.2) : `networkFailure`, `quotaLimitReached`, `serviceUnavailable` |
| Analyse d'un repas par le modèle libre téléchargé (Gemma, MLX), et Hector avec lui | fait : le paquet `IALocale` de l'ancienne app (téléchargé une fois, 3,5 Go, iPhone avec 6 Go de mémoire) ; c'est Gemma entraîné sur des photos de repas (`Askesis/gemma-4-e2b-askesis-repas-4bit`, 4e entraînement depuis le 26 décembre, voir `ia-entrainement/`) ; quand l'app connaît une version plus récente, celle de l'iPhone continue de répondre, « Mettre à jour Gemma » la remplace, et l'ancienne ne s'efface qu'une fois la nouvelle entière (`Versions.swift`, un dossier par révision ; s'il n'y a pas la place des deux, elle s'efface avant) ; au choix de chacun dans Réglages › Intelligence artificielle (Apple Intelligence ou Gemma ; sans choix, Apple Intelligence si elle est là), `MoteurIPhone` route ; à essayer sur un vrai iPhone |
| **IA en ligne (Gemini) coupée pour l'instant** | `Application.iaEnLigneCoupee` (réglé dans `Demarrage`) : rien ne part au serveur « ia », pas d'accord demandé, pas d'essais ; le texte, les photos et Hector passent par Apple Intelligence ou Gemma ; les programmes par l'IA ne se proposent plus. Pour la rallumer : retirer la ligne de `Demarrage` (le code et ses tests restent) |
| Un aliment noté à la main, scanné ou repris de la recherche qui rejoint la base des utilisateurs (une fois gardé, jamais un aliment déjà dans la base) ; la photo d'un repas gardée en vignette avec lui (40 au plus, sur l'iPhone) | fait, mêmes demandes que l'appli web (`PartageAjoutTests`) |
| Envoi sur TestFlight (app « Askesis », com.jambou.askesis) | prêt : Actions → « App iOS » → « natif_app_store » (tests, captures — « ecrans: aucun » pour les sauter —, puis envoi). Décembre 2026 : l'app native a pris l'identifiant de l'app web emballée (version 1.1, au-dessus de sa 1.0.0) ; l'app web emballée est passée sous com.jambou.askesis.natif (« Askēsis web »). Seconde app : « app:2 » (ou « app:1+2 » pour les deux) dans ecrans (ex. « gestes parts:4 app:2 ») envoie l'app native sous com.jambou.askesis.natif (« Askēsis natif »), pour deux comptes sur le même iPhone |
| Séance : la séance du jour, les programmes et leur aperçu, les séances passées et leur détail, la séance en cours, un exercice à la fois (le geste, ses séries, la charge et les répétitions au pouce, « Valider la série » ; puis le repos en grand avec « il t'en restait combien ? » ; toute la séance derrière « 3/5 » ; records, types de série, paliers, tenues chronométrées, charges proposées, notes, exercices ajoutés, remplacés, déplacés), le bilan | fait, mêmes règles et mêmes données que l'appli web ; écrans écrits |
| Séance : créer, modifier, dupliquer, supprimer ses programmes ; la bibliothèque (recherche, muscle, matériel, onglets Tous / Pratiqués / Niveau, exercices proches) ; ses propres exercices (nom, muscles, matériel, au temps, photo) | fait, mêmes règles et même ordre que l'appli web ; écrans écrits |
| Séance : la fiche d'un exercice — photos, muscles, faisceaux, consignes ; chiffres, courbe de progression, records, niveau de force ; toutes les séances où il a été fait | fait, mêmes textes et mêmes chiffres que l'appli web ; écran écrit |
| Séance : la bibliothèque partagée — exercices renommés, retirés, fusionnés ou restaurés dans Administration, exercices créés par les autres comptes — lue à chaque synchronisation complète, gardée sur l'appareil | fait, mêmes demandes et mêmes règles que l'appli web |
| Séance › Cardio : les minutes de la semaine face à l'objectif (150 à 300 min, une minute intense compte double), les dernières séances mois par mois, plus longue sortie, meilleure allure, minutes par jour ; la fenêtre « Séance cardio » (« Tu as fait quoi ? » : le sport et la dernière fois ; puis « Bien joué ! » : durée, distance, ressenti, jour, note ; dépense et allure en direct ; modifier, déplacer, supprimer, annuler) | fait, mêmes règles et mêmes données que l'appli web ; écrans écrits |
| Séance : vidéos de démonstration | à faire |
| **Progrès en une page** : le chemin à l'encre jusqu'au poids visé (Hector là où l'on en est, le drapeau au but), une phrase et une jauge par sujet (Poids, Repas, Force, Cardio), un seul conseil et son bouton. Chaque ligne ouvre son détail, sur 7 jours, 30 jours, 3 mois… tout, ou une plage choisie | fait (`Reperes.swift`, `DetailsProgres.swift`, `Dessin.swift` ; App : `EcranProgres`, `DetailsProgresVues`, `SuitesProgres`, `DessinVue`) ; tous les cas passés en revue : `ReperesTests`, `DetailsProgresTests`, `DemonstrationProgresTests` |
| Progrès › Poids : la courbe et ce qu'il reste jusqu'au but, le poids visé, toutes les pesées, la composition, les mensurations, la fenêtre « Mesures » | fait, chiffres de l'appli web (`Progres.swift`, 365 jours), lecture du poids refaite (`LecturePoids.swift`) |
| Progrès › Repas : un bâton par jour face à l'idéal, les protéines, l'eau ; puis la moyenne par jour face à l'objectif, les journées dans la cible, les protéines par kilo, l'eau, chacun avec son évolution face à la période d'avant ; l'écart du week-end ; les courbes calories, protéines, glucides, lipides et eau face à l'objectif de chaque jour ; la répartition moyenne ; les aliments les plus mangés ; la régularité sur 20 semaines ; la dépense réelle | fait, mêmes chiffres et mêmes phrases que l'appli web ; écran écrit |
| Progrès › Cardio : les minutes de chaque semaine face à l'idéal et les pas ; puis la semaine en cours face à l'objectif (anneau, ce qu'il reste), le total et la moyenne de la période, les minutes semaine par semaine (facile, modérée, intense comptée double), l'allure d'un sport au choix, les records, les pas | fait, mêmes chiffres et mêmes phrases que l'appli web ; écran écrit |
| Progrès › Force : ce que l'on soulevait et ce que l'on soulève, les muscles de la semaine ; puis les chiffres de la période (séances, volume, force) face à la période d'avant, la progression d'un exercice au choix (1RM estimé), les records (ceux qui viennent d'être battus d'abord), le niveau de force, les séances par mois et par groupe musculaire, les programmes | fait, mêmes chiffres et mêmes phrases que l'appli web ; écran écrit |
| Progrès › Force › Tes muscles : séries par muscle sur les 8 dernières semaines (une case par semaine, colorée selon sa zone de volume), la semaine en cours muscle par muscle (barre, ce qu'il reste à faire, détail par faisceau et points à surveiller), les quatre zones | fait, mêmes chiffres et mêmes phrases que l'appli web ; écran écrit ; les zones personnalisées (réglages de l'appli web) sont lues, pas encore modifiables |
| Progrès : photos avant / après (liste, ajout par la caméra ou la galerie à la date choisie, suppression, comparaison de la plus ancienne et de la plus récente) | fait, mêmes demandes de stockage que l'appli web (photos réduites, lien signé une heure) ; la caméra reste à essayer sur un iPhone |
| Analyses par l'IA : « Analyser ma période » (le + de Progrès : Hector répond dans sa conversation), « Analyser ma journée » (Repas › journée), « Idées de l'IA selon mes macros » (feuille Recettes) | fait, mêmes consignes que l'appli web, vérifiées sur des milliers de comptes (`AnalysesIATests`, `ProgresTests`) |
| Passe de saison : saison de deux mois, 50 paliers de 250 XP, XP des séances, records, journées notées, eau, pesées et défis ; les trois défis de la semaine (en haut de Jour, rangés dans le palier) ; bilans de saison (celui d'une saison qui se termine s'ouvre une fois) ; rappel « Défi de la semaine » le week-end | fait : XP, paliers, défis et rappels identiques à ceux de l'appli web sur 360 cas (`SaisonTests`, `generer-saison.js`). Les défis entre gymbros gagnés comptent (+200 XP) ; le classement de la saison entre amis est dans Gymbro. Pas repris : le choix du cadre d'avatar |
| Réglages musculation : seuils des zones de volume muscle par muscle, RIR après chaque série, repos par défaut, pas de charge de chaque matériel | fait, mêmes règles et mêmes limites que l'appli web (`ReglagesMuscuTests`) |
| Progrès › Force › Tes séances : toucher un programme ouvre sa dernière séance en détail | fait |
| Programme par IA (onglet Séance) : le questionnaire en sept étapes (objectif, expérience et charges pré-remplies, jours, durée, répartition, matériel, muscles à mettre en avant, exercices à garder ou éviter, sommeil, stress, zones gênantes), le récapitulatif, la consigne contrainte à la bibliothèque d'exercices, les programmes proposés à cocher avec leurs séries par semaine et par muscle, l'ajout au compte | fait, même questionnaire, même consigne et même lecture de la réponse que l'appli web sur 120 cas (`ProgrammeIATests`, `generer-programme-ia.js`) |
| Progrès › Repas : toucher « Ce que tu dépenses vraiment » l'explique avec les chiffres de la personne (le calcul pas à pas, ce qu'elle en mange, comment rendre le chiffre juste ; ce qu'il manque quand elle n'est pas encore calculée) | fait, mêmes phrases et mêmes chiffres que l'appli web sur 671 périodes (`ProgresTests`) |
| L'icône de chaque aliment (journal, feuille d'ajout, aliments les plus mangés) : celle que son nom suggère, ou celle choisie à la main (appui long › « Changer l'icône ») | fait : la liste de mots-clés est celle de l'appli web, 9 157 noms vérifiés (`IconesAlimentsTests`, `generer-icones.js`) |
| Achats (Askēsis Pro) | à faire |

## L'app (`App/`)

Les écrans, en SwiftUI, au-dessus du cœur : ils lisent ses modèles (`Application`, `ModeleRepas`) et appellent leurs
gestes, rien d'autre. Le projet Xcode n'est pas gardé dans le dépôt : `xcodegen generate` le fabrique depuis
`App/project.yml`.

Pour voir les écrans sans Mac : Actions → « App iOS » → cocher « Seulement l'app iPhone pure ». La chaîne compile
l'app pour le simulateur (sans signature), la lance sur son compte de démonstration — sans réseau ni vrai compte, le
jour fixé au mardi 8 décembre 2026 — et photographie chaque écran en clair et en sombre (`App/scripts/captures.sh`).
Avec « ecrans: gestes », elle lance à la place un test de gestes (`App/Gestes`, `App/project-gestes.yml`,
`App/scripts/gestes.sh`) : un doigt simulé retire, remet et déplace les exercices de la séance en cours.
Rien n'est envoyé nulle part.
Le même test vérifie les boutons qui ferment une fenêtre pour en ouvrir une autre, et ceux qui doivent garder ce qu'on
vient de taper (`EnchainementsTests`) ; `SaisiesTests` touche ce qu'on tape et ce qu'on corrige (une feuille gardée, une pesée effacée, un aliment déplacé, une
séance finie corrigée) et les raccourcis (l'appui long sur le +, l'icône de l'app). `FenetreAjoutTests` touche la fenêtre d'ajout d'un aliment : tuiles, dernier ajout, recherche au-dessus du clavier, repas changé, « Modifier ». `GestesProgresTests` touche Progrès : la page tient à l'écran, chaque ligne ouvre son détail et chaque détail ses chiffres, on revient d'un glissement, un bâton touché dit son jour, le conseil fait ce qu'il promet. « gestes parts:4 » partage tous ces tests entre quatre Mac. « lot:2 » en plus : ce lot-là tourne à côté d'une vérification déjà en cours, sans l'arrêter. « ecrans: robot » touche chaque bouton de chaque écran de démonstration
(`RobotBoutonsTests`, cinq Mac à la fois ; « robot écran1 écran2 » : seulement ceux-là) et écrit dans `robot.txt` ce que chacun a changé à l'écran, ou rien.

Règles tirées de ces tests, à garder pour tout nouvel écran :

- une ligne qu'on peut retirer ou déplacer porte l'identité de ce qu'elle montre, jamais son rang ;
- une feuille qui en ouvre une autre (ou une question) attend d'être refermée : `onDismiss`, ou
  `attendreLesFeuillesRefermees()` ; un message né dans une feuille se montre dans cette feuille ;
- une valeur tapée compte à mesure : aucun bouton ne suppose que le clavier a été fermé, et tout clavier de chiffres a
  son « OK » (`fermerLeClavier()`) ;
- un écran qui montre « aujourd'hui » suit le jour (`Application.suivreLeJour`, à minuit et au retour dans l'app) ;
- dans la séance en plein écran, une fenêtre se présente au niveau de l'écran (`FeuilleDeSeance`), jamais depuis la page
  qui défile : iOS ne l'ouvrait pas ;
- rien ne change de hauteur tout seul au-dessus d'un bouton, et rien ne le recouvre : les bandeaux se posent au-dessus de
  la barre d'onglets (`hauteurBandeaux`), le message du coach prend sa place d'un coup ;
- toute la surface d'un bouton répond (`contentShape`), une petite icône un peu plus (`toucherLarge`) ; un glissement ne
  prend le doigt que de côté (`glisserDeCote`), la page garde le haut et le bas ;
- un doigt qui glisse n'appuie sur rien : les grands boutons d'une page prennent `.buttonStyle(.pose)`, une carte entière `auToucher`
  (`Toucher.swift` : `Doigt`, un observateur posé sur la fenêtre, sait que le doigt a glissé) ; et une page qui tient sans défiler rebondit
  quand même (`scrollBounceBehavior(.always)`) : c'est ce rebond qui annule l'appui ;
- une feuille où l'on tape se garde : `gardeLaSaisie(modifiee)` et `BoutonAnnuler()` (`GardeSaisie.swift`). Glissée ou annulée, elle demande ;
  rien de tapé, elle se ferme comme avant ;
- un champ de chiffres touché se choisit tout entier (`ChiffresTouches`, d'un seul endroit) ;
- pas d'emoji dans l'interface : un symbole d'Apple dans le texte (`MotAvecSymbole`). Restent les icônes des aliments ; un seul bouton en relief
  par écran (`BoutonOlive`), les autres sont petits (`.buttonStyle(.petit)`).

### L'activité en direct de la séance (`App/Activite/`)

Pendant une séance, l'écran verrouillé et la Dynamic Island montrent l'exercice, la série à faire (charge × reps), le
repos qui défile et l'avancement, avec trois boutons : « Série faite », « +30 s », « Passer » — sans déverrouiller.
- Le cœur donne l'état tout prêt (`Entrainement.etatActivite`, `ActiviteSeance.swift`) et l'annonce à chaque changement
  de la séance (`Application.surSeance`, appelé par `suivreLaSeance`) ; les trois gestes sont ceux de l'app
  (`ModeleSeance.validerSerieAFaire`, `allongerRepos`, `passerRepos` : le +30 s est retenu pour l'exercice comme le + du
  minuteur).
- L'app (`ActiviteEnDirect.swift`) démarre l'activité avec la séance, la met à jour quand l'état change, l'arrête à la fin.
  À la fin d'un repos, l'état est « périmé » : l'écran verrouillé retire le repos tout seul, même app endormie.
- L'extension `AskesisActivite` (WidgetKit) ne dépend ni du cœur ni du thème : elle dessine l'état que l'app lui envoie.
  Ce qu'elles partagent (l'état, les boutons, la vue de l'écran verrouillé) est dans `Activite/Partage/`, compilé dans
  les deux. Les boutons sont des `LiveActivityIntent` : iOS les exécute dans l'app, relancée en arrière-plan s'il le faut
  (`ActionsSeance.faire`, branché dès `AskesisApp.init`).
- La carte porte le nombre de séries déjà faites : l'app endormie met du temps à répondre, et deux appuis rapprochés sur
  « Série faite » comptaient deux séries. Dépassée, elle ne compte rien pendant le repos de la dernière série et se
  redessine ; ce repos passé, l'appui compte (iOS tarde parfois à redessiner la carte : il était perdu).
- La série proposée suit la dernière cochée (`suiteDeLaDerniere`) : le même exercice, l'autre du superset, sinon le premier pas fini.
- Capture « verrou » : l'aperçu de l'écran verrouillé pendant un repos, puis à la fin du repos.

### Le widget « Ta journée » (`App/Activite/WidgetResume.swift`)

Sur l'écran d'accueil (petit, moyen) et l'écran verrouillé (rond, rectangle) : les calories qui restent dans leur anneau,
l'eau bue, les protéines. L'app écrit les chiffres d'aujourd'hui dans le groupe partagé `group.com.jambou.askesis`
(`ResumeWidget`, `Activite/Partage/`) à chaque changement de la journée et en quittant l'app ; après minuit, le widget
attend l'app (« Ouvre Askēsis pour ta journée »). Le bouton « + 250 ml » note un verre sans l'ouvrir (`EauWidget.swift`).

### Les raccourcis (`App/Sources/ActionsRapides.swift`)

« Me peser », « Ajouter un repas », « Scanner un produit », « Faire une séance », « Noter du cardio » : par l'appui long sur le + de la barre
(de n'importe quel onglet) et, sauf le cardio, par l'appui long sur l'icône de l'app. Siri et Raccourcis : noter de l'eau et « ce qu'il me reste à
manger » sans ouvrir l'app, se peser (avec le poids dit) et faire sa séance en l'ouvrant. L'action attend dans `ActionsRapides.partage` que les
onglets soient prêts : l'app peut être en train de se lancer.

### « Mon profil »

Il n'a pas d'onglet : le rond en haut à droite (`RondProfil` : ma photo, le halo de synchronisation) l'ouvre en feuille, par-dessus l'onglet où l'on est ; « Fermer » y revient. C'est le même rond pour Jour, Séance et Progrès, posé une seule fois par-dessus les onglets : même taille, même place. À sa gauche, le haut de Séance et de Progrès tient en une rangée, comme celui de Jour (`rangeeDuHaut`, `SalutDemarrage.swift`) : Musculation / Cardio et les réglages dans Séance ; la période, ses dates et sa comparaison dans Progrès. Pas de grand titre ni de barre du système : la rangée reste en place quand la page défile, et les cartes sont rapprochées (`EcartOnglet`).
Toi d'abord (vitrine, Administration — pour le compte administrateur seulement —, objectif, corps), puis une seule section « Réglages ». Les badges sont dans la fenêtre « Palier et badges » (toucher le palier de l'écran du jour), la grille de régularité dans Progrès › Résumé. Les réglages :
une page par sujet (les réglages de la musculation sont dans l'onglet Séance, le passe de saison s'ouvre par les défis de la semaine, en haut de Jour) ; dans Affichage et aide, « Signaler un problème » (une ligne « signalement » dans `erreurs_appli`, lue dans
Administration › Erreurs) ; dans Compte, « Exporter mes données » (un fichier JSON, `Application.exportDonnees`) (Rappels, Santé et appareils, Intelligence artificielle,
Affichage et aide, Compte — avec la synchronisation, la déconnexion, la suppression du compte et la version). Dans Affichage et aide (et au bas de « Ta journée »), « D'où viennent les
calculs » : les études derrière chaque conseil de santé (`EtudesSante.swift`, `SourcesVues.swift` ; l'App Store les demande, 1.4.1). Une règle qui change change sa source.

### Le style « Olive »

L'identité de l'app (`App/Sources/Olive.swift`, `Theme.swift`) : fond sable, cartes blanches à ombre pleine, police arrondie
partout (`.fontDesign(.rounded)` à la racine), et Hector, le coach : un hoplite dessiné à l'encre, au casque ouvert en T
comme l'icône (images `olive-cape`, `-haltere`, `-tete`, chacune en clair et en sombre ; les yeux sont tracés par
l'app, ils donnent l'humeur ; il cligne des yeux et respire, sauf mouvement réduit). Les dessins viennent de
`Dessins/olive/` : `node export.js` les refabrique.

L'icône de l'app est le même T, gravé à l'encre sur la couleur de fond de l'app, claire et sombre (iOS teinte la troisième lui-même) :
`Dessins/icone/`, `node export.js` (`trait` et `lavis` sont deux autres façons de la dessiner).

- `List` et `Form` de l'app sont ceux de SwiftUI posés sur le fond sable : les deux noms sont redéfinis dans
  `Olive.swift` (ils cachent ceux de SwiftUI dans le module), aucun écran n'a à y penser. `Section` aussi : ses titres
  sont à l'encre, en gras arrondi (un bouton posé dans un titre se recolore en `Theme.accent`, sinon il prend l'encre), ses
  pieds au gris de l'app.
- Peu de couleurs, un rôle chacune (la maquette « sobre » de décembre 2026) : le corail (`Theme.accent` pour le texte et les
  commandes, `Theme.corail` pour les gros boutons) est à Hector et à ce qu'on touche ; l'olive (`Theme.olive`, `.oliveTexte`,
  `Degrade.olive`) dit le progrès : anneaux, barres, courbes, coches, records ; le bleu (`Theme.eau`) est l'eau et rien d'autre.
  Tout le reste est neutre : encre, gris chaud, brun, sable. Les macros vont de l'encre au sable. Deux signaux rares : l'ocre
  (`Theme.attention`) et le rouge (`Theme.alerte`). Les icônes des listes sont neutres (`TuileIcone`, `ton:` pour l'eau ou un
  danger) ; les tuiles teintées ont trois fonds (`Pastel.sable`, `.hector`, `.olive`). Les textes gardent 4,5:1 au moins.
- Les muscles, eux, sont en couleurs (`TeintesZones`) : doré (trop peu), terre (entretien), olive claire (progression), olive (zone idéale), rouge
  (trop). Le doré se voit dès la première série : en gris, un muscle travaillé se confondait avec un muscle au repos. Les muscles visés
  d'un programme ou d'une séance sont corail (`CouleursCorps.cible`).
- Les lignes des listes ont la couleur des cartes : `FondDeLigne`, posé par la `List` et la `Form` de l'app, garde l'éclat d'une ligne qu'on appuie. Le
  fond d'iOS virait au gris froid en sombre, et au gris beige dans une feuille à mi-hauteur. Aucun écran n'a à y penser.
- Au lancement, iOS montre le fond et le logo (`LogoLancement`, `FondLancement`, faits par `Dessins/logo/lancement.py`), puis `EcranDeLancement` les reprend au même endroit : pas d'éclair blanc. Une page qui se prépare montre le même fond, sur toute sa place (`AttenteDePage`), jamais un rond d'attente seul : au premier passage sur un onglet, il laissait voir du blanc et la page grandissait à partir de lui (`testLePremierPassageSurUnOnglet`).
- Pas d'encre posée sur toute l'app : un `.foregroundStyle` à la racine éteint la teinte corail des boutons. Les textes
  gardent la couleur du système ; `Color.primary` et `Color.secondary` ne s'emploient plus (`Theme.encre`, `Theme.gris`).
- Les creux (pastilles, cases, pistes d'anneaux et de barres) sont `Theme.creux`, jamais un gris ; les couleurs vives
  viennent de `Theme`, jamais d'un hexadécimal écrit dans un écran.
- La barre d'onglets du système est cachée : `BarreOnglets` est posée par-dessus, la même pour tous (administrateur compris) : Jour · Séance ·
  Progrès, à largeur égale dans leur capsule, l'onglet ouvert sur une pastille sable, et le + à part, à droite. Chaque onglet garde sa place en
  bas (`avecBarreOlive()`). Le + ajoute ce qu'on regarde (`auPlusDeLaBarre`) : dans Jour, le repas du moment ; dans Séance ›
  Musculation, une séance déjà créée (un programme) ou une nouvelle (`FeuilleAjoutSeance`) ; dans Séance › Cardio, la fiche d'une
  séance cardio ; dans Progrès, la pesée, l'import de la balance Withings, les mensurations, ou l'analyse de la période par Hector
  (`FeuilleAjoutMesure`). Tenu, il ouvre les raccourcis.
- `.buttonStyle(BoutonOlive())` (et `BoutonOlive.blanc`) : le gros bouton corail en relief ; `.carteOlive()` et `.tuilePastel()` : les cartes ;
  `Pastilles` : un choix en pastilles (les segments du système en prennent l'allure).
- L'écran de la séance se dessine d'après `modele.ecran`, qui ne change que si la séance change ; les chiffres qui avancent
  chaque seconde (chrono, repos, tenue) se lisent dans `modele.vue`, chacun dans sa petite vue. Un menu posé là est un
  `MenuFixe` : un `Menu` ordinaire se refait une fois ouvert, et perd le toucher qui tombe à ce moment-là.
- On discute avec Hector (`OliveCoach.swift` dans le cœur, `ConversationOlive.swift` dans l'app) : « Discuter avec
  Hector » dans sa carte ouvre une conversation. Elle salue selon l'heure et la journée (sans IA), propose quelques
  questions, puis discute.
  - La même conversation dans toute l'app (`DiscussionHector`), gardée tant que l'app est ouverte sur ce compte. « Analyser ma
    période », dans le + de Progrès, l'ouvre avec la question déjà partie (`ModeleOlive.demander`) : la personne voit « Analyse ma
    période : 9 nov. → 8 déc. », l'IA reçoit la consigne et ses chiffres (`AnalysePeriode`), et on en reparle ensuite.
  - Avec Apple Intelligence sur l'iPhone (dès qu'elle est prête, quel que soit le moteur choisi pour les analyses) : une
    vraie conversation de potes (`OliveAgent.swift`, `ConversationApple` dans `MoteurApple.swift`). Une seule séance du
    modèle pour toute la discussion (elle se souvient), et quatre outils qu'elle appelle elle-même pour lire les données :
    une journée (repas, aliments, totaux, eau, pas, sport, pesée ; aujourd'hui, hier…), la semaine, les séances, l'objectif.
    Rien ne sort de l'iPhone, pas d'essai IA compté. Une séance qui déborde repart avec les derniers échanges.
    Elle peut aussi proposer d'ajouter un aliment (outil « proposerAjout ») : une carte s'affiche dans la conversation
    (aliment, quantité, repas, calories, macros ; les valeurs de ce qu'on a déjà mangé sous ce nom, sinon celles de CIQUAL si c'est
    sûrement le même aliment, sinon son estimation)
    et rien n'est noté sans « Ajouter ». Plusieurs aliments : une carte chacun, sous la conversation, validée ou annulée
    pour elle-même ; le même aliment au même repas corrige sa carte. Elle ne prétend jamais avoir ajouté ou modifié
    quelque chose.
  - Sinon, l'IA en ligne (avec l'accord) : le serveur n'accepte que ses tâches, chaque message part donc comme une
    analyse de la journée centrée sur la question (`OliveParle.consigne`) ; son nom, un salut ou un merci ont une réponse
    toute faite, sans essai IA.
  Les conseils du coach du jour restent ceux du site, mot pour mot, dans son analyse complète ; sa carte les dit en bref.
- L'histoire d'Hector (`OliveHistoire.swift`) : écrite une fois, en chapitres à la première personne (d'où elle vient, sa
  famille, son âge, ses accessoires, ses goûts, sa devise). L'IA de l'iPhone en a le résumé dans ses instructions et le
  récit par l'outil « monHistoire » ; sans elle, Hector répond avec le bon chapitre. Pour la changer, on ne touche qu'ici.
- Hector parle dans la carte du coach du jour, pose les questions de la première connexion, accueille à la connexion,
  fête la fin d'une séance et regarde l'assiette pendant l'analyse photo.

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
- `Calculs.swift` — l'objectif du jour et tout ce dont il dépend, opération pour opération comme l'appli web :
  totaux des repas, métabolisme de base, pas, dépense des séances, séance prévue d'après les habitudes, ajustement
  d'après la balance, reprise de la semaine.
- `Stockage.swift` — les données d'un compte sur l'appareil, dans un dossier à lui : une photo du compte entier
  (écrite d'un seul coup) et un journal où chaque enregistrement ajoute une ligne — seulement ce qui a changé. L'app
  tuée en pleine écriture retrouve l'état d'avant, entier ; une photo illisible est mise de côté, jamais effacée.
- `Trousseau.swift` — la session du compte dans le trousseau de l'appareil (jamais dans un fichier).
- `Repas.swift` — noter et retirer un aliment comme l'appli web (quantité en g ou en ml, densité des liquides, eau
  comptée pour une boisson), modifier la quantité ou l'unité d'un aliment noté, le dupliquer ; `Messages.swift` —
  les erreurs du compte dites en français, avec ses phrases.
- `SaisieRapide.swift` — l'eau bue (les boutons de la carte, le message des 6 litres), la pesée d'aujourd'hui et les
  pas du jour affiché : « − » et « + », ce qui est refusé (20 kg, 250 000 pas), ce qui demande confirmation (une
  pesée à plus de 3 kg de la précédente, plus de 2 l d'un coup), ce qui est noté ; la jauge des pas. Le besoin en
  eau du jour est dans `Calculs.swift`, les nombres écrits à la française dans `JSON.swift` (`nombreFr`).
- `CodeBarres.swift` — un produit cherché par son code-barres : nos deux tables interrogées ensemble (6 s au plus), puis
  OpenFoodFacts (8 s), puis l'historique ; l'unité d'un produit d'OpenFoodFacts (unité déclarée, catégories, « 33 cl »
  dans la portion), la fiche sans calories à compléter à la main, le produit ajouté au repas.
- `Profil.swift` — l'objectif (il vaut à partir d'aujourd'hui, l'historique n'est jamais réécrit), l'ajustement
  d'après la balance, le sexe, l'âge (10 à 110 ans) et la taille (100 à 250 cm), et l'écran Profil sans son dessin.
- `Habitudes.swift` — ce qu'on a l'habitude de manger, tiré des repas notés (jamais gardé à part) : « Déjà
  mangé », les habitués de chaque repas, les repas à reprendre, un aliment à une autre quantité.
  `ModeleAjout.swift` — la feuille « Ajouter » : « + » et sa coche, portion réglée, saisie détaillée remplie, repas
  repris, favoris, et le pied (où en est le repas, ce qu'il reste pour la journée). Le dernier aliment ajouté s'y ajuste
  (`dernier`, `pasDuDernier`, `reglerDernier`, propres à l'app) : chaque réglage part de l'aliment tel qu'il a été ajouté, dix
  « + » puis dix « − » le rendent au chiffre près ; une quantité tapée n'est jugée qu'une fois finie (`FenetreAjoutTests`).
- `RechercheAliments.swift` — les règles de la recherche : reconnaître les colonnes de la base d'aliments à leur
  nom (celles de la table CIQUAL comprises), lire ses lignes, celles des aliments d'utilisateurs et d'USDA, réunir
  le tout sans doublon, renommer dans les repas passés un produit que la base connaît sous un autre nom.
  `RechercheEnLigne.swift` — les trois demandes, en même temps, et ce qui est gardé pour ne pas redemander.
- `Exercices.swift`, `BibliothequeBase.swift` — la bibliothèque d'exercices de l'appli web, embarquée (le second
  fichier est écrit par `Tests/generer-seances.js`), et ce qu'on note pour une série selon l'exercice : charge, lest,
  tenue au temps ; durées, plages de répétitions, tempos, disques à charger sur la barre.
- `Carnet.swift`, `CarnetAffichage.swift` — ce qu'on lit des programmes et des séances passées : dernière
  performance, records, séries de travail, séance bâtie d'un programme, charge proposée ; cartes, aperçu d'un
  programme, détail d'une séance. `SeanceDuJour.swift` — le programme à proposer aujourd'hui.
- `Programmes.swift` — l'éditeur de programmes et les exercices qu'on crée soi-même. `ChoixExercices.swift` — la
  bibliothèque telle qu'on y choisit un exercice (ordre, recherche, exercices proches). L'app cherche aussi mot à mot, après les noms tapés tels quels :
  « presse à pec » montre « Presse pectorale à la machine ».
- `BibliothequeMachines.swift` — les 37 exercices des machines de salle que l'appli web n'a pas (convergentes, divergentes, V-squat, viking press…),
  d'après les machines de Basic-Fit et de Fitness Park (`ia-entrainement/videos/machines-salles.md`) ; dans l'app seulement (`Regles.natives`). Ses `retouches` : les exercices de
  l'appli web que l'app nomme, range ou explique autrement (tirage circulaire = la machine, « marteau » = la marque Hammer, pont KAS).
  `aDisques` : les machines qu'on charge avec des disques ; les autres sont guidées. L'app les nomme et les filtre à part (`Exercice.nomMateriel`,
  `Bibliotheque.choixDeMateriel`) ; dans les données le matériel reste « machine », un exercice personnalisé y ajoute `disques`.
- `TransfertHistorique.swift` — ranger l'historique d'un exercice sous un autre (fiche d'un exercice, onglet Historique) : seul l'exercice change,
  dans les séances passées et, si on le demande, dans les programmes et la séance en cours.
- `FicheExercice.swift`, `FichesBase.swift`, `Faisceaux.swift` — la fiche d'un exercice : les photos et les
  consignes que l'appli web montre (embarquées, le second fichier est écrit par `Tests/generer-seances.js` ; les
  images des sources que l'app n'affiche pas n'y sont pas, ni leurs consignes), d'où vient chaque photo, les
  faisceaux sollicités (choix fait à la main, sinon estimés d'après le nom du mouvement), le résumé (séances,
  séries, records), le niveau de force face aux repères publiés, l'historique et la courbe de progression.
- `Seance.swift` — la séance en cours (`Entrainement`), geste pour geste comme l'appli web, gardée sur l'appareil
  à chaque geste et reprise après fermeture de l'app ; la fin de séance (historique, sport du jour, bilan) ; les
  exercices fusionnés de la bibliothèque réécrits dans les données du compte. `VueSeance.swift` — ce que son
  écran montre. `ModeleSeance.swift` — l'onglet Séance sans son dessin. `Reordonnancement.swift` —
  un exercice déplacé au doigt : la place où il tombe, les voisins qui s'écartent, le défilement au bord de l'écran.
  `SceneSeance.swift` — la séance un exercice à la fois : celui à l'écran et ses voisins, la série à saisir, le repos en grand,
  toute la séance en une liste. Côté app : `SeanceSerie.swift` (la page d'un exercice), `ReglagesSerie.swift` (charge,
  répétitions, RIR, paliers), `ReposVues.swift`, `SeanceListe.swift` (toute la séance).
- `Cardio.swift` — le cardio : les séances hors musculation notées dans les journées (intensité, minutes qui
  comptent, allure dans l'unité de chaque sport, garde-fous), la semaine face à l'objectif, l'écran Séance › Cardio
  et la fenêtre « Séance cardio » (ouvrir, enregistrer, déplacer d'un jour à l'autre, supprimer, annuler). `FinCardio.swift` —
  la dernière sortie sur un sport et ce que la séance apporte (kcal, allure, minutes actives, la semaine) ; `SaisieCardioVues.swift` la dessine.
- `Progres.swift` — Progrès : les séries des 365 derniers jours (`SeriesProgres`, une valeur par jour), la période et ses bornes, le bilan
  d'une période, la composition et les mensurations. `ProgresRepas.swift`, `ProgresCardio.swift`, `ProgresMuscu.swift`, `ProgresZones.swift` —
  les chiffres de chaque sujet, vérifiés contre l'appli web ; `ProgresResume.swift` — la dépense réelle et la série de jours (le reste ne
  sert plus qu'à cette vérification). `Mesures.swift` — la fenêtre « Mesures », gardée dans le profil.
- La page Progrès (l'app seule ; l'appli web a gardé ses onglets) : `LecturePoids.swift` lit les pesées (tendance, rythme sur six semaines
  comptées depuis la dernière pesée, pesée qui ne ressemble pas aux autres) ; `LectureBut.swift` les met face au but, avec les phrases ;
  `Reperes.swift` — les règles de la page, sujet par sujet, et le conseil : ce qu'on ne sait pas ne se juge pas, la balance est le juge, une
  valeur impossible ne compte pas et se vérifie. `DetailsProgres.swift` — le détail de chaque ligne sur la période ; sur 30 jours il dit la
  même chose que la page. `Dessin.swift` — les dessins à l'encre (le chemin, les bâtons, la courbe), en traits et en textes placés sans
  se toucher ; l'app ne fait que les peindre (`DessinVue`). `ModeleProgres.swift` — la page et ses détails sans leur dessin.
  Les cas passés en revue et les maquettes : `Dessins/progres`.
- `Application.swift` — l'app sans ses écrans : le compte, ses données sur l'appareil, les envois (2,5 s après un
  geste, au retour au premier plan, tout de suite en arrière-plan). `ModeleRepas.swift` — l'écran Repas du jour.
- `Demonstration.swift`, `FauxSupabase.swift` — un compte de démonstration et son faux serveur, pour les tests et
  les captures d'écran ; absents de l'app distribuée.
- `Reseau.swift` — une demande au serveur et sa réponse, sans rien de plus ; le transport de l'app (URLSession,
  20 s de délai) et les adresses (chaque valeur codée sans caractère à double sens).
- `Compte.swift` — le compte connecté : connexion, jeton renouvelé avant d'expirer (une seule demande à la fois),
  session gardée même hors ligne, fermée seulement quand le serveur dit non, déconnexion de cet appareil seulement.
  Création de compte (`creerCompte` : le serveur dit si le compte est ouvert tout de suite, à confirmer, ou déjà pris),
  mot de passe oublié, changement de mot de passe, nom d'utilisateur libre ou non.
- `Pseudo.swift` — la forme d'un nom d'utilisateur (3 à 20 caractères) et la liste des noms refusés, la même que le
  serveur : mêmes mots, mêmes ruses (chiffres pour lettres, lettres répétées).
- `Recettes.swift` — les valeurs d'une recette par portion, l'aliment noté en en mangeant, le poids d'un ingrédient
  changé après coup, la fiche (portions, note, source) ; `Ressources/recettes-askesis.json` — les 1 723 recettes
  d'Askēsis (Wikilivres et Wikibooks sous CC BY-SA 4.0, valeurs CIQUAL 2020 de l'Anses). `RecettesBibliotheque.swift`
  — leur liste : catégorie, recherche, affinages, tri. `ModeleRecettes.swift` — la feuille « Choisir une recette »,
  la fiche, et l'éditeur d'une recette.
- `Sante.swift` — ce que l'app fait de ce que Santé répond (pas, pesées, masse grasse) et la façon dont elle le demande
  (`SourceSante`, que HealthKit remplit dans l'app : `SanteHealthKit.swift`).
- `AnalyseRepas.swift`, `ConsigneIA.swift` — l'analyse d'un repas par l'IA : la consigne (recopiée de l'appli web par
  `Tests/generer-consigne-ia.js`), la lecture de sa réponse (`parseJsonObject`), le poids d'une estimation (unités,
  volume, densité), la médiane des trois estimations, la marge d'erreur, le total que la personne annonce, la liste
  des aliments à valider, les quantités réglées, ce qui est noté au repas ou la recette créée. `AnalyseEntrees.swift` —
  ensuite, les entrées de ta base proposées pour chaque aliment (et, pour l'appli web, le choix de l'IA parmi elles),
  l'aliment ajouté par son nom, Open Food Facts cherché par nom. `LiaisonIA.swift` — ce que l'app native en fait
  depuis le 19 décembre 2026, réglé sur un banc d'essai (`ia-entrainement/liaison/`) : le poids estimé par l'IA (sans
  sa marge), ta base au même nom, sinon la table CIQUAL quand c'est sûrement le même aliment, sinon les
  valeurs de l'IA ; plus de second appel à l'IA pour choisir, ni de liste de tes aliments habituels dans la consigne
  des IA de l'iPhone (Gemma y recopiait des aliments absents de l'assiette). `ReferenceAliments.swift` — la table CIQUAL 2020 de
  l'Anses (licence ouverte Etalab, 3 166 aliments, `Ressources/ciqual.json`) et la recherche d'un nom dedans (mot
  principal, cuisson, morceau). Depuis le 26 décembre 2026, une entrée n'est prise d'office que si elle a tous les mots du nom et le nom
  tout ce qu'elle a de particulier ; avant, un « pain de viande » était compté comme du pain, une « patate douce » comme des
  pommes de terre et un « thé » comme des feuilles de thé (232 kcal pour 100 g). Les entrées seulement proches restent proposées : ton aliment
  au nom proche d'abord, puis celles de CIQUAL qui vont le mieux par le nom et par les calories que l'IA a vues. Un aliment
  ajouté par son nom et une carte d'Hector suivent la même règle. Depuis le 27 décembre 2026, des valeurs impossibles (« poulet rôti » à
  480 kcal et 64 g de glucides, une étiquette fausse apprise par Gemma) sont remplacées par celles de CIQUAL, même dans un aliment déjà
  créé avec elles, et le poids d'un plat entier qu'il récite (525 g) par une portion ordinaire. `ClientIA.swift` — le dialogue
  avec la fonction « ia » du serveur : l'analyse déposée et relancée par le serveur, les relances de l'appli quand le
  serveur n'a pas la table des analyses, l'annulation, les refus dits clairement, le retour dans l'appli d'une analyse
  restée au serveur. `ApplicationIA.swift` — l'accord de la personne (gardé dans son profil), l'analyse gardée sur
  l'appareil. `ModeleAnalyseIA.swift` — la fenêtre « Analyser un repas » sans son dessin. `PartageAliments.swift` —
  l'aliment nouveau qui rejoint la base des utilisateurs, après avoir vérifié qu'il n'y est pas déjà.
- `Rappels.swift` — ce que l'app programme comme notifications et quand : fin de chaque repos, séance en plan, rappels
  du jour (`ReglagesRappels`, `Calculs.rappelsPrevus`) ; `CentreDeRappels` est ce que l'iPhone remplit
  (`CentreNotifications.swift`). Dans l'app :
  - le centre est créé avec l'app (`AskesisApp.init`) : iOS donne la notification touchée au délégué en place à la fin du lancement ;
    un toucher qui ouvre l'app attend que le compte soit prêt. Les deux réponses à iOS se font sur le fil principal (leur version
    « async » fermait l'app au toucher) ;
  - la fin d'un repos ouvre la séance en grand ; elle passe tout de suite, même en mode Concentration (`timeSensitive`). App
    ouverte et active : la séance à l'écran sonne elle-même (`SonFinDeRepos`), ailleurs un bandeau s'affiche. Quand l'écran se
    verrouille au moment où le repos finit, iOS demande encore à l'app s'il faut montrer la notification : c'est oui, sinon
    personne ne sonne ;
  - ce qui est programmé, retiré, refusé ou tu s'écrit dans le journal de l'iPhone (`com.jambou.askesis`, catégorie
    « notifications », des numéros seulement) ; `scripts/gestes.sh … « gestes fois:3 journal … »` rejoue les tests sur une app
    réinstallée et garde ce journal ;
  - `SuiviNotifications` (`NotificationsVues.swift`) relit à chaque retour ce que les Réglages de l'iPhone laissent passer
    (`EtatNotifications`) : coupé, la séance le dit une fois, et Réglages musculation › Séance › « Écran verrouillé » le montre,
    avec un essai ; rallumé, tout se reprogramme sans rouvrir l'app ;
  - essayées pour de vrai au simulateur (`Gestes/NotificationsTests.swift`, écran de démonstration « notification »).
- `ServeurSupabase.swift` — les tables du compte telles que la synchronisation les demande : lecture par pages de
  1 000 lignes, « ce qui a changé OU ces journées-là », envois qui remplacent la ligne de même clé, jeton périmé
  renouvelé en route.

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

- `Tests/generer-calculs.js` fabrique près de 200 comptes au hasard (débutants, réguliers, en pause, programme
  changé en route, balance connectée, trois fuseaux), les donne à l'appli web et note ce que ses calculs rendent ;
  le cœur Swift doit rendre les mêmes nombres, jusqu'au dernier chiffre (`CalculsTests`).
- `Tests/generer-habitudes.js` donne 50 comptes au hasard aux fonctions de l'appli web (historique des aliments,
  habitués, repas à reprendre, quantités), puis ouvre SA feuille d'ajout et y fait près de 700 gestes, comme un
  doigt : « + », coche, portion réglée, repas repris puis annulé, favori, recherche… Le cœur Swift refait les mêmes
  gestes et doit arriver aux mêmes données et à la même feuille (`HabitudesTests`). `Tests/generer-saisies.js` fait
  de même pour la fenêtre « Ajouter à la main » et pour la fiche d'un aliment noté — 220 quantités modifiées,
  unités changées, copies, avec la question d'une quantité hors de l'ordinaire et ce que donne « Annuler » — et
  pour l'eau, la pesée et les pas : 444 comptes passés par la carte « Hydratation » et la feuille de saisie rapide
  de l'appli web ; pour le profil : 180 comptes passés par ses champs (`SaisiesTests`).
- `Tests/generer-programme-ia.js` remplit au hasard le questionnaire « Programme par IA » de l'appli web (120 cas sur les comptes de `calculs.json`), note le récapitulatif, la consigne envoyée à l'IA, ce que la page fait de réponses variées (JSON propre, entouré de phrases, identifiants hors liste, nombres absurdes, erreur), l'aperçu, les séries par semaine et le programme ajouté (`ProgrammeIATests`).
- `Tests/generer-saison.js` donne 360 situations (les comptes de `calculs.json`, l'horloge avancée de 0 à 150 jours pour
  que des saisons se terminent) au passe de saison de l'appli web : XP, palier, ce que chaque geste a rapporté, les
  trois défis de la semaine, les jours restants, les saisons passées (`SaisonTests`). `Tests/generer-icones.js`
  recopie la liste de mots-clés des icônes d'aliments de l'appli web dans `IconesAlimentsTable.swift` et note
  l'icône de 9 000 noms (`IconesAlimentsTests`). Les rappels du jour comptent désormais celui du défi de la semaine.
- `Tests/generer-recherches.js` fait chercher l'appli web (sa vraie bibliothèque) face au faux serveur de ses
  tests, garni d'une base aux colonnes de la table CIQUAL, d'aliments d'utilisateurs et d'un faux USDA : les
  demandes parties, les réponses reçues, la liste rendue, les repas renommés ; puis sa feuille d'ajout sur ces
  résultats (aliments trouvés réglés, « pesé cuit », saisie détaillée) ; puis 25 codes-barres lus dans sa fenêtre,
  face à un faux OpenFoodFacts (trouvé chez nous, chez lui, dans l'historique, introuvable, tables en panne ou trop
  lentes, hors ligne, fiche sans calories) et les produits ajoutés au repas. Le cœur Swift doit envoyer les mêmes
  demandes et, aux mêmes réponses, rendre la même chose (`RecherchesTests`).
- `Tests/generer-seances.js` relève la bibliothèque d'exercices de l'appli web, ses calculs d'une série, ce qu'elle
  lit de 60 comptes au hasard (dernières performances, records, séances bâties des programmes, charges proposées,
  cartes, détails), puis lui fait jouer 60 séances entières dans sa page — plus de 2 000 gestes, l'horloge avançant
  d'un geste à l'autre : séries réglées et validées, repos, records, questions, exercices ajoutés ou retirés,
  appli fermée puis rouverte, séance laissée en plan, fin de séance. Le cœur Swift rejoue les mêmes gestes et doit
  retrouver, après chacun, la même séance, les mêmes minuteurs, les mêmes questions et le même écran — et à la fin
  la même séance rangée, le même sport du jour et le même bilan (`SeancesTests`). Il fait de même pour l'éditeur
  de programmes (40 comptes, plus de 1 000 gestes), pour la fenêtre « Exercice personnalisé » et pour la fiche d'un
  exercice : plus de 300 fiches ouvertes dans la page de l'appli web (muscles, faisceaux, consignes, chiffres,
  records, jauge de force, historique, courbe sur chaque période), les faisceaux de toute la bibliothèque et 266
  niveaux de force (`FichesTests`). Et pour la bibliothèque partagée : 80 jeux de corrections au hasard (exercices
  renommés, retirés, fusionnés, restaurés, décisions qui se contredisent) passés par les deux lectures de l'appli
  web, avec les exercices de plusieurs comptes — la bibliothèque qui en sort, le compte réécrit, les exercices
  renommés à leur place dans la liste.
- `Tests/generer-cardio.js` relève le cardio de l'appli web : ses calculs sur une grille de valeurs (intensité,
  minutes comptées, allures, distances, garde-fous, semaines en dates), puis, sur des comptes au hasard et des
  comptes faits pour les seuils (150 et 300 minutes, 120 minutes dont 65 % en facile…), la liste des séances, le
  bilan de la semaine et l'écran Séance › Cardio tel qu'il s'affiche ; enfin sa fenêtre « Séance cardio » jouée
  geste par geste (plus de 1 500 gestes : champs remplis, activité changée, refus, question quand la vitesse
  étonne, séance déplacée, supprimée, remise) avec les journées qui en résultent (`CardioTests`).
- `Tests/generer-progres.js` donne 40 comptes au hasard (jusqu'à plus d'un an de repas, de pesées, de mesures, de
  sport et de séances de musculation, avec des exercices de la bibliothèque et d'autres qu'elle ne connaît pas) à
  l'appli web et relève ses séries jour par jour, puis, pour onze périodes par compte (les six nommées et cinq
  plages à la main), ses bornes, la phrase qui la résume, le bilan, et les onglets Résumé, Corps, Repas, Cardio et
  Muscu tels qu'ils s'affichent (`ProgresTests`) : l'objectif de chacun des 365 jours doit être le même des deux côtés.
  Le compte y entre comme au lancement de l'appli : l'objectif du jour est calculé d'abord. Dix-sept comptes
  dirigés y ajoutent les cas que le hasard ne donne presque jamais : seuils d'allure et de vitesse stables, records
  à égalité ou juste sous la distance minimale, plus de deux ans de séances, semaine à 109, 110, 149, 150 minutes.
- `Tests/generer-pseudos.js` donne près de 1 900 noms (listes, ruses, limites) à `pseudoInterdit` et
  `erreurFormatPseudo` de l'appli web ; `PseudosTests` rejoue les mêmes.
- `Tests/generer-sante.js` fait lire à l'appli web 300 mondes au hasard (journées et mesures déjà notées, réponses de
  Santé avec plusieurs pesées par jour, valeurs absurdes, masse grasse de 0 à 1 ou en pourcentage) ; `SanteTests`
  exige les mêmes journées, les mêmes mesures et le même nombre de journées complétées.
- `Tests/generer-rappels-seance.js` donne à l'appli web 300 séances en cours au hasard (repos finis, signalés, exercices
  connus ou non, dernière action récente ou ancienne) ; `Tests/generer-rappels-jour.js` reprend les comptes de
  `calculs.json`, leur donne des réglages de rappels et une heure du jour, sous trois fuseaux : `RappelsTests` exige les
  mêmes notifications, au même instant, avec le même texte.
- `Tests/generer-recettes.js` donne à l'appli web 90 recettes personnelles de toutes sortes (portions décimales ou
  absentes, ingrédients en texte ou sans valeurs), les fait manger à ½, 1, 2, 4 portions, change le poids de leurs
  ingrédients, ouvre 133 fiches à chaque nombre de portions, et fait afficher 600 listes de la bibliothèque (toutes
  catégories, recherches, affinages, tris, calories restantes) : `RecettesTests` exige les mêmes valeurs, le même
  ordre et les mêmes phrases.
- `Tests/generer-ia.js` fait analyser à l'appli web 260 repas au hasard (et 35 écrits à la main pour les bords : noms
  voisins d'une estimation à l'autre, écart de 5 g au total annoncé, douze aliments au plus, place 0 et 100 sur la photo,
  « + » et « − » aux limites des pas, huit entrées au plus, plus de 80 aliments habituels), l'IA en ligne étant remplacée par des
  réponses toutes faites (une à trois estimations, propres, entourées de phrases, en blocs de code, tronquées,
  vides ; poids en unités, en volume, directs ou absurdes ; marges de toutes sortes ; aliments en double, plus de
  douze) et la recherche dans la base par des listes toutes faites (valeurs incohérentes, noms sans lien, marques
  d'Open Food Facts) : la consigne envoyée, la liste des aliments, le choix de l'IA, les quantités réglées (« + »,
  « − », saisie), un aliment ajouté par son nom, un autre retiré, puis l'ajout au repas (avec la question quand la
  photo donne plus de 2 000 kcal) ou la création de la recette et les aliments nouveaux envoyés à la base ; ainsi que
  la lecture de 46 textes, 710 poids, 500 détails de calcul, 37 totaux annoncés et 80 recherches Open Food Facts
  (`AnalyseIATests`). `Tests/generer-ia-serveur.js` fait dialoguer l'appli web, avec sa vraie bibliothèque, face à un
  faux serveur aux réponses écrites d'avance : 77 scénarios (analyse déposée puis relue, relais du serveur, échec,
  annulation, arrêt par la personne, fenêtre refermée, réseau coupé, 402 / 401 / 429 / 503 / 504 / 400, sans analyse
  suivie, accord refusé, retour dans l'appli, aliment créé qui rejoint la base) ; le client Swift doit envoyer les
  mêmes demandes dans le même ordre et en tirer la même chose, jusqu'aux phrases dites pendant l'attente
  (`ClientIATests`, qui mesure aussi, à part, les attentes entre deux essais : 5 s, 10 s, 20 s, 30 s, 15 minutes au plus,
  et l'identifiant gardé d'un essai à l'autre).
- `Tests/generer-demandes.js` relève les demandes que l'appli web envoie vraiment au serveur (avec sa propre
  bibliothèque) : création de compte, mot de passe oublié, connexion, synchronisation d'un compte de plus de 1 000
  journées, envois, nom d'utilisateur, changement de mot de passe, suppression du compte (photos puis fonction du
  serveur), renouvellement du jeton, déconnexion. Le client Swift doit envoyer les mêmes — adresse, paramètres, en-têtes, corps
  (`DemandesTests`). C'est ce que le serveur de production comprend aujourd'hui.
- Les 170 scénarios sont aussi rejoués à travers le client du serveur, face à un faux serveur au niveau des
  demandes (`FauxSupabase`), un jeton périmé une synchro sur trois : mêmes états à l'arrivée. Et le transport est
  essayé sur de vraies connexions, contre un petit serveur local (`TransportTests`).

Quand une règle de l'appli web change, les vecteurs se régénèrent depuis elle, et les tests disent ce qui ne suit
plus :

```
node ios-natif/Coeur/Tests/generer-vecteurs.js  <dossier du dépôt mon-coach>
node ios-natif/Coeur/Tests/generer-scenarios.js <dossier du dépôt mon-coach>
node ios-natif/Coeur/Tests/generer-calculs.js   <dossier du dépôt mon-coach>
node ios-natif/Coeur/Tests/generer-demandes.js  <dossier du dépôt mon-coach>
node ios-natif/Coeur/Tests/generer-seances.js   <dossier du dépôt mon-coach>
node ios-natif/Coeur/Tests/generer-cardio.js    <dossier du dépôt mon-coach>
node ios-natif/Coeur/Tests/generer-progres.js   <dossier du dépôt mon-coach>
node ios-natif/Coeur/Tests/generer-saisies.js   <dossier du dépôt mon-coach>
node ios-natif/Coeur/Tests/generer-habitudes.js <dossier du dépôt mon-coach>
node ios-natif/Coeur/Tests/generer-recherches.js <dossier du dépôt mon-coach>
node ios-natif/Coeur/Tests/generer-ia.js        <dossier du dépôt mon-coach>
node ios-natif/Coeur/Tests/generer-ia-serveur.js <dossier du dépôt mon-coach>
node ios-natif/Coeur/Tests/generer-consigne-ia.js <dossier du dépôt mon-coach>
swift test --package-path ios-natif/Coeur
```

Le stockage est essayé de trois façons (`StockageTests`, `ScenariosTests`) : les 170 scénarios rejoués avec chaque
appareil sur le disque (après chaque synchro, réussie ou non, le disque rend exactement ce que l'appareil a en
mémoire) ; le journal coupé à tous les octets possibles ; l'écriture qui échoue faute de place.

Les différences voulues avec l'appli web :
- le nom d'utilisateur choisi à la création du compte est gardé avec l'adresse du compte : il n'est enregistré qu'à la
  connexion de ce compte-là (l'appli web le donnerait au premier compte qui se connecte sur l'appareil) ;
- se déconnecter de l'app iPhone ferme la session de cet appareil seulement (l'appli web ferme celle de tous les
  appareils du compte) ;
- dans la feuille « Ajouter », la coche d'un aliment dit toujours ce que fera un toucher (l'appli web ne remet à
  jour que le bouton touché : la ligne du même aliment sous un autre nom garde son « + » jusqu'au prochain dessin) ;
- une quantité hors de l'ordinaire tapée dans la fiche d'un aliment pose sa question sans fermer la fiche :
  « Annuler » remet la quantité d'avant (comme l'appli web) et laisse corriger sur place ;
- enregistrer le sexe, l'âge ou la taille ne touche pas à la clé Gemini du profil (l'appli web y recopie à chaque
  fois ce que contient son champ de réglage, vide le plus souvent) ;
- un âge ou une taille qui manque au profil se montre à la valeur que les calculs prennent (25 ans, 175 cm) ;
- un code-barres est cherché même quand l'iPhone se dit hors ligne (les demandes échouent aussitôt, et l'issue est
  la même : l'historique, sinon « Pas de réseau ») ; un produit en attente chez un autre utilisateur n'est jamais
  montré (l'appli web le montre au compte administrateur) ;
- un produit scanné, noté à la main ou repris de la recherche ne part pas encore vers la base des utilisateurs (à faire,
  avec le partage de l'aliment créé par l'IA, déjà fait) ;
- l'analyse d'un repas a deux moteurs, Apple Intelligence (sur l'iPhone) et l'IA en ligne (Gemini par le serveur d'Askēsis) ;
  le modèle libre téléchargé (Gemma) de l'app Capacitor n'est pas repris. Avec Apple Intelligence avant iOS 27, une photo seule
  est refusée (« Décris ton repas en quelques mots ») et une photo accompagnée d'une description n'envoie que la description,
  comme l'appli web ; les programmes par l'IA restent en ligne. L'aliment qui manque se cherche à ce moment-là dans la base
  (l'appli web fait de même, sans le réglage « Chercher les valeurs en ligne », toujours actif ici) ;
- l'annulation d'une ancienne analyse attend la réponse du serveur avant le nouveau dépôt (l'appli web les envoie en même
  temps) ; une réponse de l'IA qui contient un aliment « null » ne fait pas échouer toute l'analyse (l'appli web
  affiche alors une erreur technique) ;
- en séance, la demande « Reps en réserve ? » est oubliée avec la séance (l'appli web la garde d'une séance à la
  suivante : elle peut s'afficher sur une série de la nouvelle séance) ;
- les valeurs d'une série se tapent dans une petite feuille (un champ, « OK »), y compris hors du pavé : les mêmes
  règles de lecture que le pavé de l'appli web (virgule ou point, « 1:30 » pour une tenue) ;
- un exercice se retire ou se remplace par son menu « ⋯ » (l'appli web : glisser l'en-tête sur le côté) ; il se déplace par
  un appui long sur son en-tête, comme l'appli web, en séance et dans l'éditeur de programme (iOS 18 ; avant, « Monter » et
  « Descendre » du menu) ;
- « Annuler » après avoir retiré un exercice ou une série remet aussi les minuteurs de repos sur leur série (l'appli web les
  laisse décalés d'un cran, et un repos déjà sonné peut y sonner deux fois) ;
  une série se supprime par le menu de son numéro (l'appli web : glisser la ligne) ;
- les corrections de la bibliothèque repartent toujours de la bibliothèque de l'app (l'appli web, elle, les empile
  sur ce qu'elle a déjà corrigé depuis l'ouverture de la page : une correction retirée du serveur n'y disparaît
  qu'au rechargement) ; une vidéo ajoutée dans Administration n'est pas encore montrée ;
- une journée notée à l'ancienne (un seul sport, à plat) : son sport ne compte, pour l'eau à boire et pour
  l'ajustement d'après la balance, qu'une fois la journée rouverte — l'appli web rouvre d'elle-même celles de la
  semaine en cours à son lancement, et toutes celles de l'année dès qu'on passe par Progrès ; l'app, elle, ne
  réécrit rien en lisant (ce format n'est plus écrit depuis longtemps : sans effet sur un compte d'aujourd'hui) ;
- dans Progrès, une plage se choisit par ses deux dates (l'appli web : deux curseurs sur une barre) ; la fenêtre
  « Mesures » s'ouvre sur aujourd'hui ; les douze aliments les plus mangés, pas trois ; le détail par faisceau n'a pas la figure du corps, seulement ses
  barres ; dans l'onglet Cardio, la note « Ajoute-en depuis Activité › Cardio »
  dit « Séance › Cardio » (l'onglet s'appelle Séance dans l'app) ;
- en cardio, la pastille « Modérée » est un peu plus foncée en thème clair (le blanc s'y lit mieux), et la durée
  ne se tape qu'en chiffres ;
- la fiche d'un exercice montre ses photos (départ, arrivée) là où l'appli web montre une vidéo : l'app n'embarque
  pas ces vidéos ;
- sous une photo, l'app dit toujours d'où elle vient ; l'appli web ne reconnaît pas le dépôt free-exercise-db quand
  son adresse porte une version (« @main ») et n'écrit alors rien — à corriger dans l'appli web ;
- depuis la fiche d'un exercice, une séance passée s'ouvre par-dessus la fiche, et ne se supprime pas de là
  (l'appli web ferme la fiche et ouvre la séance).

Sur un Mac de GitHub : Actions → « App iOS » → cocher « Seulement tester le cœur de l'app iPhone pure ».

## Les règles propres à l'app

Depuis décembre 2026, l'app iPhone s'écarte du site là où ses calculs étaient faux ou trompeurs. Un seul interrupteur : `Regles.natives`, allumé dans
`AskesisApp.init`. Éteint (les tests d'origine), le cœur suit le site chiffre pour chiffre ; allumé, `ReglesTests.swift` vérifie ce qui suit. Une nouvelle
règle passe par là, jamais par la fonction que les vecteurs vérifient. **Le site n'a pas ces corrections** : un même compte y voit encore les anciens chiffres.

- **Objectif de calories** (`Regles.swift`) : la correction d'après la balance suit le poids et l'écart entre la vraie dépense et la formule jour après
  jour (un filtre) au lieu de comparer deux moyennes ; elle bouge d'une dizaine de kcal d'un lundi à l'autre, plus d'une centaine. Les pas ne rapportent
  plus de kcal au-delà de 10 000. Protéines : 2,6 g par kilo de masse maigre en sèche et recomposition, 2,2 sinon, mesurée ou estimée : plus de saut.
  Dépassé : plus de 5 % au-dessus (15 % en prise de masse), la même limite partout (`Cibles.etat`). En prise de masse, un jour trop mangé ne se reprend pas.
  Lipides : 0,8 g par kilo, sans sortir de 25 à 30 % des calories (au seul poids, un jour à 1 631 kcal ne laissait que 52 g de glucides). Le déficit de la sèche
  diminue sous un IMC de 20, il n'y en a plus à 18,5 ni avant 18 ans : la raison s'écrit dans « Ta journée », le profil et le bilan de la première connexion
  (`noteDeficit`), et le coach ne félicite plus ces personnes de maigrir (`perteDeconseillee`). Les pas habituels ne comptent aujourd'hui que chez qui ne note pas ses pas : sinon l'objectif tombait à la première synchro du matin.
- **Mesures** (`Depot.alerte(_: SaisieMesures…)`) : une valeur impossible est refusée (« 185 » pour 18,5 % donnait un métabolisme négatif), une pesée ou une
  masse grasse loin de la dernière demande confirmation ; déjà notée, elle ne compte pas dans les calculs (`Regles.poidsPossible`, `grassePossible`).
- **Conseil des repas** : ce qui reste aujourd'hui, partagé entre les repas encore vides. Un repas n'est tenu pour sauté que si son heure est
  passée et qu'un repas d'après est noté ; sinon il garde sa part : à 13 h, rien de noté, le déjeuner ne prend pas celle du petit-déjeuner.
- **Boissons** (`Boissons.swift`, `BoissonsTests`) : ce qui se note en ml et compte dans l'eau bue. Par le nom, seulement si l'aliment lui-même se
  boit (« Riz au lait », « Brocoli, cuit à l'eau » ou « Camembert au lait cru » se pèsent : 209 des 3 166 aliments de CIQUAL passaient pour des
  boissons) ; au scanner, l'unité de l'étiquette d'abord (« milk » est dans les catégories d'un skyr et d'un beurre).
- **Pesées** (`Pesees.swift`, `PeseesVues.swift`) : la première du matin (dès 4 h) ; à plus de 3 kg de l'habitude, une question ; une pesée effacée n'est
  jamais reprise de la balance ni de Santé (`profil.peseesRetirees`). La courbe : `Tendance.swift`, relue dans les deux sens, sans le retard d'une moyenne.
- **Séances** (`ReglesMuscu.swift`, `EditionSeance.swift`) : seules les séries cochées comptent ; les 7 derniers jours au lieu de la semaine du lundi, pour
  Hector aussi (le lundi ne dit plus que l'ordre dans Séance : rien depuis, la séance à faire passe devant « Ta semaine ») ; les étirements ne sont pas
  des séries ; la barre de chaque exercice (10, 15 ou 20 kg, 10 d'office pour une EZ, `profil.barres`) ; la progression d'un exercice en 1RM estimé. Une séance finie
  se corrige, une séance oubliée se note après coup ; supprimée, ses calories partent du jour avec elle.
- **Moyennes par semaine** : sur les semaines vécues, sans celle en cours.
- **Séances d'Apple Santé** (`SanteSeances.swift`) : la montre, Strava… rejoignent le cardio à leur jour, avec durée, distance et intensité (cœur moyen). Ni
  la marche (les pas la comptent), ni la musculation (l'app la note), ni une séance déjà notée à la main ; retirée, elle ne revient pas.
- **Hector** : l'heure et la journée lui sont redites à chaque message ; un nouveau jour, une nouvelle conversation.
- **Recettes** : ma part au poids (« 300 g sur 1 200 g »), le poids du plat retenu pour la prochaine fois. **Photo d'un repas** : ce qu'elle ne montre pas
  (huile, beurre, sauce, pain, fromage) s'ajoute d'un toucher (`OubliRepas`). **Code-barres** : la dernière quantité prise, sinon la portion du produit.
- **Gymbros** : pendant une séance, leurs messages passent en bandeau par-dessus l'écran.
- **Fiche d'un exercice** : les photos de free-exercise-db ne se montrent plus (son dépôt prévient qu'elles ne sont peut-être pas libres), ni celles de RepDB
  (sa licence demande une page de crédits, dont on ne veut pas) ; à la place, le corps avec ses muscles (`Bibliotheque.media`).

## Le corps de la musculation et les vidéos de démonstration

- **Mannequin** (`Mannequin.swift`, `CorpsMuscles.swift`, App : `CorpsMannequin.swift`) : les planches face et dos, homme et
  femme, de l'appli web (`Ressources/mannequin.json`, écrit par `Tests/generer-mannequin.js`). Un lecteur de tracés SVG (M L H V C S Q T A Z) les
  ramène à des segments ; chaque tracé a la longueur, la boîte et les extrémités que le navigateur lui mesure (325 tracés, `MannequinTests`), et
  le cadrage d'un corps (`cadrageCorps` : de face ou de dos, haut du corps ou jambes) est celui de l'appli web (1 600 cas). Utilisé dans « Ta semaine »
  et la séance en cours (la planche, plus bas), les cartes et l'aperçu des programmes, le détail d'une séance passée, la fiche d'un exercice.
  Les trapèzes du dos sont redessinés dans l'app (`Mannequin.trapezes`, `Tests/generer-trapezes.js`) — la planche du site en fait un
  cerf-volant à bords droits qui découpait les dorsaux en triangles ; ceux de l'app suivent le cou et l'épine de l'omoplate et recouvrent les
  rhomboïdes (symétrie, contour et recouvrement vérifiés par `MannequinTests`).
  Le dessin est celui de l'app (`RenduMannequin`) : la silhouette en papier, les cheveux châtains (noirs, ils se perdaient sur le fond sombre), la
  couleur de chaque muscle travaillé jusqu'à son trait, un peu décalée comme une couleur imprimée (`corps-aplats.json` : « papier », « cheveux », puis un
  tracé par muscle), puis l'encre, dans le style d'Hector : contour épais dans l'ombre, un seul trait entre deux muscles, hachures le long des fibres
  (images `corps-encre-homme-face`, `-homme-dos`, `-femme-face`, `-femme-dos`). Les mêmes couleurs en clair et en sombre (`Encre`), comme la chaussure et
  la gourde. Le corps est calculé d'après les tracés de la planche par `Dessins/corps/encre.py`, à relancer quand la planche, les trapèzes ou les têtes
  changent ; les têtes sont dessinées à la main dans `Dessins/corps/tetes.py` — lui, une frange courte et une barbe ; elle, un chignon haut, qui laisse
  voir la nuque et les trapèzes — et remplacent celles de la planche. Les cadres sont ceux de l'app (`Mannequin.cadreDessine`) : un buste montre toute la tête, les jambes partent de la taille, sans les mains.
- **La planche du corps** (`PlancheMuscles.swift`, App : `PlancheCorps.swift`) : face et dos à 150 points de large, posés sur le fond sans carte, et trois noms de
  chaque côté au plus, chacun relié à son muscle comme sur une planche d'anatomie : ses séries sur 7 jours et le début de sa zone idéale (« 8/16 »), la coche quand
  il y est, le rouge au-delà du maximum. À gauche ceux qui se voient de face, à droite ceux du dos ; un muscle visible des deux côtés prend la place libre ;
  « + 3 autres » pour le reste. De haut en bas, les noms suivent le corps, sauf si un trait passait sur le point d'un autre muscle : l'ordre qui l'évite est
  choisi (`PlancheMuscles.poser`), vérifié pour chaque trio de muscles, homme et femme, du petit iPhone au grand (`PlancheMusclesTests`). Le point de chaque muscle (`Mannequin.reperes`) est écrit par `Dessins/corps/reperes.js`, à relancer quand
  `corps-aplats.json` change. En séance, les noms sont les muscles principaux du programme, et un toucher ouvre la liste de tous ; dans « Ta semaine »
  (`SemaineMuscu.swift`), les plus travaillés ces 7 derniers jours, et un toucher ouvre Progrès › Force, où est le même corps. Une seule ligne au-dessus (« 58 séries · 2 séances ») : le reste
  (records, zones, progression) est dans Progrès.
- **Exercices en 3D** : ceux des programmes de l'utilisateur d'abord, faits dans `ia-entrainement/videos/corps3d` (un corps écorché en 3D, la pose
  calculée, la machine modelée d'après sa photo) ; même format de fichier et même dossier que les gestes à l'encre, qu'ils remplacent un par un.
- **Gestes à l'encre** (`App/GestesEncre`, `GestesDessines.swift`) : nos propres vidéos d'exercices, faites dans `ia-entrainement/videos` (le geste calculé,
  le personnage par une IA locale, le matériel dessiné). Un seul fichier par exercice, `<id>.geste`, où `<id>` est l'exercice de la bibliothèque (ou `sw-…`
  pour un exercice de la table des vidéos) : le poser suffit, il passe avant la vidéo SmartWorkout. Tout est dans l'app, rien ne se télécharge.
  Le fichier est complet et ne se refait pas : le bonhomme et sa machine ensemble, sans fond (le même en clair et en sombre), l'aller du geste seulement
  (l'app le rejoue à l'envers ; un pédalage est un tour complet, marqué `tour`, qui recommence dans le même sens), et la petite image des listes. C'est de l'AV1 en 10 bits, environ douze fois plus léger que les deux vidéos H.264 d'avant ;
  tous les iPhone ne le lisent pas d'eux-mêmes, alors le cœur porte son décodeur : la cible C `Gestes` (dav1d 1.6.0, licence BSD, avec son assembleur pour les puces ARM, et `geste.c`,
  qui remet les couleurs, sans calculer le vide autour du dessin, et lit la transparence sur un autre cœur), `LecteurGeste.swift` par-dessus, essayée aussi hors d'un Mac et sur des fichiers abîmés (`LecteurGesteTests`). À l'écran,
  `GesteEnBoucle.swift` : la première image tout de suite, les autres lues en tâche de fond et gardées serrées en mémoire (LZ4), aucune n'est sautée.
- **La musique continue** (`MusiqueDeFond`, `MediasExercice.swift`) : une vidéo, même muette, coupe ce qui joue dans une autre app, sauf si l'app a dit qu'elle se mélangeait aux autres. C'est dit au
  lancement, et `captures.sh` le vérifie à chaque écran photographié.
- **Vidéos SmartWorkout** (bêta, `VideosSW.swift`, `Tests/generer-videos-sw.js`) : la table `VIDEOS_SMARTWORKOUT` de l'appli web (1 057 exercices,
  `VideosSWTests`). Les fichiers (`assets/videos-sw` du dépôt mon-coach, 92 Mo) sont copiés par la chaîne de compilation dans `ios-natif/App/VideosSW`
  (jamais dans ce dépôt) ; sans eux, l'app compile et montre le corps de chaque exercice. `VideosSW.actif = false` avant toute sortie publique.

## Le haut de l'écran Repas

- **Cartes des repas** (App : `RepasDuJourVues.swift` ; règles dans `ModeleRepas.swift`, vérifiées contre l'appli web sur 160 journées, `generer-repas-cartes.js`) :
  la frise « Tes repas du jour » : un rond par repas, avec ses calories, reliés par un fil qui avance avec les repas notés. Un repas vide
  s'ajoute d'un toucher (la part de l'objectif qui lui revient est écrite dessous, « ≈ 580 ») ; un repas noté s'ouvre juste dessous —
  icône du moment, nom et nombre d'aliments, total, « + », barre d'équilibre (part des calories de chaque macro) et macros en grammes,
  puis ses aliments, l'icône teintée de leur macro dominante — et se replie de même. Tous sont repliés à l'ouverture de l'app et d'un
  jour à l'autre.
- **Tout tient sans défiler, repas repliés** (`DispositionJour.swift`, `DispositionJourTests`) : les cartes qui portent du texte (la semaine, le
  résumé, Hector) prennent leur hauteur, mesurée ; les écarts et les tuiles des pas et de l'eau se partagent le reste, de l'iPhone 844 au
  Pro Max. Un mini perd le titre « Tes repas du jour » les jours bavards, un SE se fait défiler. Rien d'autre ne fixe de hauteur : une carte qui grandit
  se paie ici. Pour voir l'écran à une autre taille : `ecrans="iphone:iPhone_17_Pro repas"` (captures) ou `gestes iphone:… tests…`.
- **Semaine en roulette, anneaux concentriques, « Il te reste »** (App : `HeroRepas.swift`) : un anneau par jour (calories face à l'objectif), les quatre anneaux du jour
  (calories, protéines, glucides, lipides) posés sur le fond sans carte (leur piste y est un peu plus foncée : `Theme.creuxSurFond`), le reste à manger, la séance prévue déjà comptée, le détail fibres / sucres / sel / gras saturés ; toucher une macro ouvre sa
  courbe dans Progrès. Pas de mois écrit : la roulette dit le jour. Au-dessus, un en-tête toujours là, même quand la page défile (App : `SalutDemarrage.swift`, texte dans `Salut.swift`, vérifié) : le logo et le palier de la saison ; un autre jour affiché, sa date (« Mer. 23 déc. ») et « Aujourd'hui », qui y ramène. Au lancement, les trois défis de la semaine se montrent, puis rentrent l'un après l'autre dans le palier (`DefisEnLigne`) ; « Bonjour » ou « Bonsoir » (de 18 h à 4 h) avec le nom d'utilisateur prend leur place, puis s'efface. Toucher le palier ressort les défis ou les range (`Application.defisSortis`) ; toucher un défi ouvre son détail en haut du passe de saison, d'où l'on va à ses badges. Les calculs des cartes (`CartesRepas.swift` : anneau d'un jour, carte « Pas du jour », carte « Poids ») sont vérifiés contre l'appli web sur
  240 cas (`CartesRepasTests`, `Tests/generer-cartes-repas.js`).
- **Gourde** (App : `Gourde.swift`) : la bouteille de l'appli web, à l'encre comme la chaussure (les images de la bouteille et du bouchon viennent de
  `Dessins/gourde/` : `node export.js`), animée image par image par-dessus le papier (eau en aplat à surface simulée par ressorts, vaguelettes, bulles,
  filet qui tombe, bouchon qui se dévisse, éclat à l'objectif), qui penche avec l'iPhone et clapote quand on le secoue (CoreMotion). Au calme depuis sept secondes, elle s'endort (plus d'image à calculer) ; un geste ou un appui la réveille. Les pas et l'eau sont côte à côte (`CartesRepasVues.swift`) : une chaussure à l'encre, comme Hector,
  qui verdit du talon vers la pointe à mesure qu'on approche des 7 500 pas (des ailes s'ouvrent alors à son talon, celles des sandales d'Hermès ; le
  dessin et ses deux images viennent de `Dessins/chaussure/` : `node export.js`), et la gourde, posées sur le fond ; à côté de chacune, une tuile avec seulement + au-dessus de − (500 pas ou 250 ml par touche, écrits entre les deux ; tenu, le
  bouton continue de plus en plus vite et le total s'écrit une seule fois au lâcher ; un appui annulé par le défilement n'écrit rien) et la valeur en petit
  dessous ; toucher le dessin ouvre la saisie exacte. Le poids se suit dans Progrès › Poids. Le versement lui-même est calculé dans le cœur (`VersementEau.swift`) : chaque
  appui ajoute sa montée à celles en route, l'eau ne s'arrête donc pas quand on appuie encore, et un appui à la fin d'un filet en lance un autre derrière lui (`VersementEauTests`).

## Séances prévues, corps de la séance en cours, première connexion

- **Jours de séance** (Réglages musculation, page « Jours » ; `SeancesPrevues.swift`, App : `JoursDeSeanceVues.swift`) : les jours repérés / choisis / aucun, « Pas de séance aujourd'hui » / « J'ai une séance
  aujourd'hui », et le programme de chaque jour. La liste des séances à venir, redondante avec l'onglet Séance, n'est plus affichée depuis décembre 2026 (le cœur la calcule toujours). Les textes et les réglages du profil après chaque geste sont
  ceux de l'appli web (360 cas, 397 gestes : `SeancesPrevuesTests`, `Tests/generer-seances-prevues.js`).
- **Corps de la séance en cours** (`CorpsSeance.swift`, App : `CorpsDeLaSeance`) : les muscles de la semaine — séance en cours comprise — dans la couleur de leur zone, la planche et la
  liste de tous les muscles avec ce qu'il manque à chacun, l'alerte au-delà de 10 séries d'un muscle dans une séance.
- **Pendant une séance** (`ModeleSeance.enSeance`), l'onglet Séance n'en propose aucune autre : ni celle du jour, ni la suivante, ni une séance vide ; Hector non plus.
- **Bilan initial** (`BilanInitial.swift`, App : `BilanInitialVues.swift`) : le profil d'un nouveau compte (le but, soi, la journée habituelle, ce qu'on veut suivre, puis l'objectif expliqué ligne par ligne ; chaque question dit à quoi elle sert),
  proposé quand le profil du compte n'a pas son marqueur `onboarding` et qu'il a été relu au serveur. Erreurs et objectif vérifiés sur 500 cas (`BilanInitialTests`).
- **Aides** (App : `AidesMuscu.swift`) : « Comment lire le tempo ? » (le « ? » à côté du tempo d'un exercice, dans la séance et dans un programme) et « Créer une bonne routine » (sous les programmes), comme dans l'appli web.
- **Vidéos SmartWorkout** : copiées au montage de l'app par le CI depuis `atlas-3d-main` du dépôt du site (`assets/videos-sw`, 1 057 exercices, bêta) ; sans elles l'app compile et montre le corps de l'exercice.
- **Coach du jour** (Repas ; `CoachJour.swift`, App : `CoachVue.swift`) : les quatorze règles de l'appli web (rien de noté et idée de petit-déjeuner, objectif dépassé, protéines en retard avec recette ou idée, fin de journée, eau, séance faite et records, prochaine séance / récupération / reprise / jour de repos, séance prévue pas faite, volume par muscle, cardio, pas, poids et rythme, lipides, bonnes nouvelles, série de jours), aux mots près : 480 situations tirées de l'appli web (`CoachTests`, `Tests/generer-coach.js`). La carte est basse exprès : elle écrit mot à mot le message principal en bref (`ConstatCoach.enBref`, propre à cette app : sans ce que l'écran montre déjà), avec un petit bouton quand l'écran n'a pas déjà le geste sous le doigt (`ActionCoach.raccourci` : ni « Ajouter un repas », ni le verre d'eau) ; toucher le message ouvre l'analyse complète, avec les textes entiers, et la bulle ronde la conversation avec Hector.
- **Présentation** (App : `PresentationVues.swift`) : avant le compte, quatre pages qu'on fait glisser (le but, manger, s'entraîner, progresser), avec les vrais écrans ; une seule fois, puis « À quoi sert Askēsis ? » à la connexion et « Revoir la présentation » dans Mon profil › Affichage et aide. Ses images et celles de l'aide viennent des captures : `App/scripts/images-presentation.py`. Captures : `presentation`, `presentation1` à `3`.
- **Première journée guidée** (Jour ; `PremiersPas.swift`, App : `PremiereJourneeVues.swift`) : une seule chose à faire à la fois, avec sa raison et un bouton qui y mène (premier repas, Santé ou pas, programme, cardio, selon ce qu'on a choisi de suivre) ; elle se coche toute seule, se range avec la croix, se reprend dans Mon profil ou depuis l'aide. Les étapes et leur état sont ceux du site (270 comptes : `PremiersPasTests`, `Tests/generer-premiers-pas.js`).
- **Comment marche cet écran** (App : `GuideEcransVues.swift`) : un petit bouton en bas de Jour, Séance et Progrès ; à quoi sert l'écran, ce qu'on y voit, ce qu'on peut toucher. Toutes les aides à la suite dans Mon profil › Affichage et aide. Captures : `guide-jour`, `guide-seance`, `guide-progres`, `guides`.
- **Analyse IA qui continue hors de l'app** (App : `AnalyseDeFond.swift`) : l'analyse d'un repas (photo ou description) continue quand on quitte l'app — sur iOS 26 et plus, une tâche « continuée » garde l'app éveillée jusqu'au résultat (progression affichée par l'iPhone) ; avant, l'iPhone laisse une trentaine de secondes. Fenêtre refermée pendant une analyse en ligne : la tâche suit le serveur jusqu'au résultat. Finie hors de l'écran, une notification le dit (« Ton analyse de repas est prête »). L'analyse en ligne continue de toute façon au serveur, même app fermée, et son résultat est annoncé au retour (`verifierSuiviIA`).
- **Administration** (une ligne de « Mon profil », en plein écran ; seulement pour le compte que le serveur reconnaît comme administrateur — fonction `est_admin` ; `Admin.swift`, `AdminServeur.swift`,
  `ModeleAdmin.swift`, `ModeleAdminFiche.swift`, `AdminAliments.swift`, `AdminContenu.swift`, `ApplicationAdmin.swift`, App : `AdminVues.swift`, `AdminCompteVues.swift`,
  `AdminVeilleVues.swift`, `AdminContenuVues.swift`, `AdminOutilsVues.swift`) : tout l'écran Administration du site. **À surveiller** : tableau de bord (actifs du jour, 30 jours
  d'activité, séances, repas, en séance, nouveaux comptes, Pro, usage sur 7 jours), signalements Gymbro (voir le compte, suspendre, classer), erreurs des appareils regroupées
  par message (24 h / 7 / 30 jours, copier le détail, marquer réglé), serveur et SQL (chaque script sondé sans rien modifier ; les scripts se copient depuis le site : ils
  portent l'adresse de l'administrateur, qui ne va pas dans l'app). **Comptes** : recherche (adresse ou @pseudo), filtres Tous / Actifs / Inactifs / Suspendus / Archivés et
  leurs chiffres, étiquettes (Toi, Signalé, Suspendu, Archivé, En séance, Nouveau, Inactif, depuis quand). **Fiche d'un compte** : faits, appareils et erreurs, statistiques
  (les pages de Progrès sur ses données, en lecture seule), aliments créés, historique, export JSON, import (remplace ses journées), Askēsis Pro (offrir / retirer),
  objectif adapté semaine par semaine, et la zone sensible : rattacher, suspendre / réactiver, archiver / désarchiver, effacer définitivement (30 s, adresse retapée, mot de
  passe de l'administrateur vérifié sans toucher à sa session) — chaque geste demande un motif et va au journal, chaque consultation aussi. **Contenu** : aliments à valider
  (valider vers la base commune, modifier, refuser, anciens validés à transférer ; doublons en attente fusionnés comme sur le site), base commune (chercher, modifier,
  supprimer) et USDA, recettes de tous les comptes (partager, modifier dans l'éditeur, supprimer), exercices (bibliothèque, personnalisés, anciens ; modifier nom, muscles,
  matériel, image, vidéo, faisceaux ; supprimer, restaurer, fusionner), message à tous (aperçu, ton, bouton, pour qui, jusqu'à quand ; publier, retirer). **Outils** : IA (la
  fonction serveur), journal des actions (tout / mes actions / utilisateurs, détail au toucher), maintenance (unités g/ml de tous les comptes, analyse des doublons de toute la
  base, copies d'aliments de la base). Le **message à tous** s'affiche aussi pour chacun en haut de Repas du jour (fermé une fois pour toutes sur l'appareil), et chaque
  appareil se note au serveur (`noter_appareil` : version, dernière synchro, journées en attente). Les règles (« il y a 5 min », noms, étiquettes, liste filtrée et triée,
  erreurs regroupées et leur résumé, détail du journal, doublons d'aliments, fichier importé) sont vérifiées contre celles du site (`AdminTests`, `Tests/generer-admin.js`).
- **Bulles d'Hector** (`Astuces.swift`, App : `AstucesVues.swift`) : trois explications seulement, au moment du geste, montrées une fois (la photo dans la fenêtre d'ajout, la première série d'une séance, « Où tu en es » dans Progrès). Les vues sont gardées dans le profil synchronisé, sous les identifiants du site ; elles s'activent pour un nouveau compte à la fin du profil et reviennent avec « Refaire la première journée ». Règles vérifiées sur 400 profils contre l'appli web (`AstucesTests`, `Tests/generer-astuces.js`). Captures : `astuces`, `astuces-encours`, `astuces-progres`.
- **Vitrine du profil** (Mon profil, Progrès › Repas › Ta régularité et la fenêtre « Palier et badges » de l'écran du jour ; `Vitrine.swift`, `ModeleVitrine.swift`, App : `VitrineVues.swift`) : les trois chiffres (séances, jours suivis, d'affilée), la grille de régularité sur 20 semaines et les badges (série, séances, pile poil, record, hydraté, marathon, explosif) avec leurs niveaux du bronze à la légende, comme l'appli web : 330 comptes, 46 200 cases (`VitrineTests`, `Tests/generer-vitrine.js`). Le badge « En équipe » compte tes gymbros.
- **Gymbro** (en haut de Séance, sous Musculation / Cardio ; `Gymbro.swift`, `ClientGymbro.swift`, `ModeleGymbro.swift`, App : `GymbroVues.swift`) : la rangée de Séance (`RangeeGymbros`, `Application.rondsGymbros`) montre mes amis en ronds — ceux qui s'entraînent d'abord, cerclés d'olive, puis le jour de la dernière séance de chacun — entre « Gymbros » (l'écran entier, les demandes reçues en pastille) et « Ajouter » ; toucher un ami ouvre sa séance en direct, sinon sa fiche (`OuvertureGymbro`). Dans l'écran : mes amis et leurs demandes (chercher un nom, ajouter, accepter, refuser, annuler, retirer), le fil des séances de mes amis sur 14 jours avec le respect (💪), le résumé de chaque séance et les records, le classement (volume, séances, régularité, saison) avec la phrase de défi, signaler et bloquer. Ma saison est publiée pour que mes amis me voient au classement (`profils.saison`). Les fonctions du serveur sont celles du site (`gymbro_*`) ; le résumé, la date relative, les semaines d'affilée et les records sont vérifiés contre l'appli web (270 séances, `GymbroTests`, `Tests/generer-gymbro.js`). La fiche d'un gymbro (toucher son nom dans le fil ou dans « Mes gymbros ») le met face à toi : qui mène cette semaine (séances, séries, volume, temps), la régularité sur 8 semaines, ses records des 30 derniers jours, ce qu'il travaille, le duel sur vos exercices communs (1RM estimé) et ses dernières séances, vérifiés contre l'appli web sur 150 comptes tirés au hasard (`FaceAFaceTests`, `Tests/generer-face.js`).
- **Défis entre amis** (Séance › Gymbros › Classement ; `Defis.swift`, `ClientDefis.swift`, `ApplicationDefis.swift`, `ModeleDefis.swift`, App : `DefisVues.swift`) : lancer un défi à ses gymbros sur un exercice (7, 14 ou 30 jours ; charge max, répétitions ou tonnage), relever ou refuser une invitation, quitter, classement en direct. Mon score est calculé d'après mes séances (celle en cours comprise) et publié à chaque geste de séance et à chaque retour dans l'app (`defi_score`) ; le serveur est celui du site (`mes_defis`, `defi_creer`, `defi_repondre`, `defi_quitter`). Dépassé dans un défi en cours : une alerte prévient ; premier à la fin : fête, badge « Vainqueur » dans la vitrine et +200 XP de saison (les victoires restent sur l'appareil, comme sur le site). Les médailles de saison (palier 10 et plus) rejoignent aussi la vitrine. Vérifié contre l'appli web sur 210 comptes tirés au hasard (571 défis, 6 victoires, 6 dépassements, XP de saison, badges : `DefisTests`, `Tests/generer-defis.js`).
- **Séances en direct et à deux** (`Direct.swift`, `ClientDirect.swift`, `ApplicationDirect.swift`, App : `DirectVues.swift`) : pendant ma séance, un résumé léger (exercices, séries faites, repos ; jamais les notes) part chez mes gymbros à chaque série cochée puis chaque minute (`direct_publier`), si je partage mes séances et n'ai pas coupé « Montrer ma séance en cours » (Profil › Modifier). Leurs séances en cours s'affichent en tête de l'activité (« En ce moment ») et se suivent en direct (exercice en cours, séries, repos, 💪 pour les encourager). À deux : inviter un gymbro depuis ma séance ; lui la reçoit en bandeau (« Rejoindre ») avec les mêmes exercices et ses propres charges ; chacun voit les séries de l'autre sous chaque exercice, les records du partenaire sont annoncés. Les fonctions du serveur sont celles du site (`gymbro_direct`, `direct_publier`, `direct_terminer`, `duo_inviter`, `duo_repondre`, `duo_quitter`, `gymbro_encourager`). Ce que publie ma séance, ce qu'on donne à l'invité et le nettoyage de ce que rendent les autres comptes sont vérifiés contre l'appli web sur 120 cas (`DirectTests`, `Tests/generer-direct.js`) ; le parcours invitation → séance rejointe → publication → fin est joué de bout en bout contre le faux serveur (`DirectAppTests`). Pas essayé à deux vrais iPhone.
- **Balance Withings** (Profil › Balance ; `Withings.swift`, `ApplicationWithings.swift`) : quand elle est reliée (ou ouverte à ce compte par le serveur), les pesées des 90 derniers jours complètent les jours qui n'en ont pas (poids, masse grasse, muscle, os, eau ; une pesée par jour, la plus récente ; ce qui est déjà noté ne change jamais), au plus toutes les 30 minutes, avec « Importer » et « Déconnecter la balance ». Tout passe par la fonction « withings » du serveur, qui garde les jetons : l'app n'en voit jamais. **Relier la balance se fait une fois depuis le site** : Withings ramène à l'adresse du site (c'est celle enregistrée dans leur tableau de bord développeur), pas à l'app. Les pesées rangées sont vérifiées contre l'appli web sur 250 mondes au hasard (1 308 jours complétés : `WithingsTests`, `Tests/generer-withings.js`).
- **Carte d'identité du profil** (haut de Profil › « Modifier » ; `ApplicationGymbro.swift`, `ClientGymbro.swift`, `Pseudo.texteInterdit`, App : `ProfilIdentite.swift`) : ma photo dans le cadre de ma saison, mon nom, mon palier, ma bio ; « Modifier » ouvre le nom d'utilisateur, la photo (choisie dans la galerie, recadrée en carré de 192 px et compressée en JPEG sous 38 000 signes comme sur le site), la bio (160 signes, les insultes sont refusées comme sur le site), le cadre de l'avatar (Aucun, Bronze, Argent, Or, Néon, Légende, débloqués par les paliers ; le choix suit le compte) et le partage de mes séances avec mes gymbros. Photo et bio ne sont visibles que par mes gymbros acceptés (table `profils`). Les refus de bio et la validité d'une photo sont vérifiés contre l'appli web (446 textes, 52 photos : `ProfilSocialTests`, `Tests/generer-bio.js`). Ma photo est aussi en haut de Repas (l'en-tête).

### Liens des emails du compte

Confirmer son adresse et choisir un nouveau mot de passe rouvrent l'app : `Application.ouvrirLien`, adresse `com.jambou.askesis://compte` (chaque app a la sienne, son identifiant). À faire une fois dans Supabase : Authentication → URL Configuration → Redirect URLs, ajouter `com.jambou.askesis://**` et `com.jambou.askesis.natif://**`. Sans cela, le serveur renvoie vers le site, comme avant.
