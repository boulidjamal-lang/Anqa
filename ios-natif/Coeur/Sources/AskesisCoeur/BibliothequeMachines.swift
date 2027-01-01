import Foundation

/// Les exercices des machines qu'on trouve chez Basic-Fit et chez Fitness Park et que la bibliothèque de l'appli web n'a pas (relevé
/// du 31 décembre 2026 : `ia-entrainement/videos/machines-salles.md`). L'app iPhone seule les propose (`Regles.natives`) ; l'appli
/// web, qui ne les connaît pas, montre sans erreur les séances qui les utilisent.
enum BibliothequeMachines {
    /// Une ligne par exercice, champs séparés par une tabulation : identifiant, nom, nom anglais, groupe, groupes secondaires (séparés
    /// par des virgules), matériel, faisceaux du groupe principal quand son nom ne les dit pas (« quad_droit:2 » : 2 principal, 1 un
    /// peu), puis une consigne par champ. Sous « cardio », on note un temps. Le dernier est un exercice retiré de la bibliothèque
    /// de l'appli web que ces salles permettent, sans autre exercice à sa place : il y revient.
    static let exercices = #"""
m-presse-pectoraux-convergente	Presse à pectoraux convergente	Converging Chest Press	pectoraux	epaules,triceps	machine		Assis, dos calé contre le dossier, poignées à hauteur de poitrine.	Poussez vers l'avant : les poignées se rapprochent en fin de course.	Revenez lentement jusqu'à sentir l'étirement des pectoraux.
m-presse-assise-convergente	Presse à pectoraux assise convergente à disques	Plate-Loaded Converging Chest Press	pectoraux	epaules,triceps	machine		Assis, dos calé contre le dossier, poignées à hauteur de poitrine.	Poussez vers l'avant : les deux bras de la machine se rapprochent en fin de course.	Revenez lentement jusqu'à sentir l'étirement des pectoraux.
m-presse-pectoraux-large	Presse à pectoraux large à la machine	Wide Chest Press Machine	pectoraux	epaules,triceps	machine		Assis, dos calé contre le dossier, saisissez les poignées écartées, coudes ouverts.	Poussez vers l'avant jusqu'à extension presque complète des bras.	Revenez lentement, sans laisser les épaules partir vers l'avant.
m-developpe-decline-convergent	Développé décliné convergent à la machine	Converging Decline Chest Press	pectoraux	epaules,triceps	machine		Assis, dossier incliné vers l'arrière, poignées à hauteur du bas de la poitrine.	Poussez devant vous, mains plus basses que les épaules : les poignées se rapprochent en fin de course.	Revenez lentement jusqu'à sentir l'étirement du bas des pectoraux.
m-developpe-incline-convergent	Développé incliné convergent à la machine	Converging Incline Press	pectoraux	epaules,triceps	machine		Dos calé sur le dossier incliné, poignées à hauteur du haut de la poitrine.	Poussez vers le haut : les poignées se rapprochent au-dessus des épaules.	Redescendez avec contrôle jusqu'au haut de la poitrine.
m-developpe-couche-convergent	Développé couché convergent à la machine	Converging Bench Press Machine	pectoraux	epaules,triceps	machine		Allongé sur le banc, pieds à plat, poignées à hauteur de poitrine.	Poussez vers le haut : les poignées se rapprochent au-dessus de la poitrine.	Redescendez lentement jusqu'à sentir l'étirement des pectoraux.
m-developpe-debout	Développé debout à la machine	Standing Chest Press Machine	pectoraux	epaules,triceps,abdos	machine		Debout, dos contre l'appui, un pied devant l'autre, poignées à hauteur de poitrine.	Abdominaux serrés, poussez vers l'avant jusqu'à extension presque complète des bras.	Revenez lentement jusqu'à la poitrine, sans cambrer.
m-ecarte-decline	Écarté décliné à la machine	Decline Machine Fly	pectoraux	epaules	machine		Assis, dos calé contre le dossier, saisissez les poignées bras ouverts, coudes légèrement fléchis.	Rapprochez les mains vers le bas, devant le ventre, en serrant les pectoraux.	Rouvrez lentement les bras jusqu'à l'étirement.
m-ecarte-incline	Écarté incliné à la machine	Incline Machine Fly	pectoraux	epaules	machine		Dos calé sur le dossier incliné, saisissez les poignées bras ouverts, coudes légèrement fléchis.	Rapprochez les mains au-dessus du haut de la poitrine.	Rouvrez lentement les bras jusqu'à l'étirement.
m-tirage-divergent	Tirage vertical divergent à la machine	Diverging Lat Pulldown	dos	biceps,avant_bras,epaules	machine		Assis, cuisses bloquées sous les rouleaux, saisissez les poignées au-dessus de la tête.	Tirez vers le bas : les poignées s'écartent et les coudes descendent le long du corps.	Remontez lentement jusqu'à extension presque complète des bras.
m-rowing-divergent	Rowing assis divergent à la machine	Diverging Seated Row	dos	biceps,avant_bras,epaules	machine		Assis, poitrine contre le support, pieds à plat, saisissez les poignées bras tendus.	Tirez les coudes vers l'arrière : les poignées s'écartent en fin de course. Serrez les omoplates.	Revenez lentement, sans décoller la poitrine du support.
m-rowing-disques	Rowing assis à la machine à disques	Plate-Loaded Seated Row	dos	biceps,avant_bras,epaules	machine		Assis, poitrine contre le support, saisissez les poignées bras tendus.	Tirez les coudes vers l'arrière : chaque bras de la machine s'écarte un peu. Serrez les omoplates.	Revenez lentement jusqu'à extension presque complète des bras.
m-rowing-haut-du-dos	Rowing haut du dos à la machine	Upper Back Row Machine	dos	epaules,trapezes,biceps	machine		Assis, poitrine contre le support, saisissez les poignées hautes, coudes à hauteur d'épaules.	Tirez les coudes vers l'arrière et vers l'extérieur en serrant les omoplates.	Revenez lentement, sans hausser les épaules.
m-epaules-convergent	Développé épaules convergent à la machine	Converging Shoulder Press	epaules	triceps,pectoraux	machine		Assis, dos calé contre le dossier, poignées à hauteur d'épaules.	Poussez vers le haut : les poignées se rapprochent au-dessus de la tête.	Redescendez avec contrôle jusqu'aux épaules.
m-developpe-epaules-convergent-disques	Développé épaules convergent à disques	Plate-Loaded Converging Shoulder Press	epaules	triceps,pectoraux	machine		Assis, dos calé contre le dossier, poignées à hauteur d'épaules.	Poussez vers le haut : les poignées se rapprochent au-dessus de la tête.	Redescendez avec contrôle jusqu'aux épaules.
m-viking-press	Viking press à la machine	Viking Press Machine	epaules	triceps,pectoraux,abdos	machine		Debout, pieds largeur de hanches, poignées à hauteur d'épaules.	Abdominaux et fessiers serrés, poussez les poignées vers le haut, légèrement devant vous.	Redescendez avec contrôle jusqu'aux épaules, sans cambrer.
m-elevation-laterale-debout	Élévation latérale debout à la machine	Standing Machine Lateral Raise	epaules		machine		Debout sur la plateforme, bras le long du corps, saisissez les poignées.	Écartez les bras sur les côtés jusqu'à hauteur d'épaules, sans élan.	Redescendez lentement, sans laisser la charge se poser.
m-v-squat	V-squat à la machine	V-Squat Machine	quadriceps	fessiers,adducteurs,ischios	machine		Dos calé contre le dossier, épaules sous les coussins, pieds à largeur d'épaules sur la plateforme.	Descendez en fléchissant les hanches et les genoux, jusqu'aux cuisses à l'horizontale.	Remontez en poussant dans tout le pied, sans verrouiller les genoux.
m-squat-poignees	Squat à la machine à poignées	Squat-Lunge Machine Squat	quadriceps	fessiers,adducteurs,ischios	machine		Debout entre les bras de la machine, saisissez les poignées de chaque côté, dos droit.	Descendez en squat, hanches en arrière, bras tendus.	Remontez en poussant dans les pieds, sans tirer avec les bras.
m-fente-poignees	Fente à la machine à poignées	Squat-Lunge Machine Lunge	quadriceps	fessiers,ischios,adducteurs	machine		Debout entre les bras de la machine, poignées en main, un pied devant, l'autre derrière.	Descendez jusqu'à ce que le genou arrière frôle le sol, buste droit.	Remontez en poussant dans le talon avant. Finissez vos répétitions, puis changez de jambe.
m-extension-jambes-inclinee	Extension des jambes buste incliné	Reclining Leg Extension	quadriceps		machine	quad_droit:2,quad_ext:1,quad_int:1	Dossier incliné vers l'arrière, dos calé, tibias contre le rouleau.	Tendez les jambes jusqu'à extension presque complète, sans décoller le bassin.	Redescendez lentement en laissant le haut de la cuisse s'étirer.
m-souleve-de-terre	Soulevé de terre à la machine	Machine Deadlift	ischios	fessiers,quadriceps,dos,lombaires,avant_bras	machine		Debout sur la plateforme, pieds largeur de hanches, saisissez les poignées, dos droit.	Tendez les hanches et les genoux en même temps, bras tendus.	Redescendez avec contrôle, hanches en arrière, sans arrondir le dos.
m-leg-curl-genoux	Curl des ischio-jambiers à genoux à la machine	Kneeling Leg Curl	ischios	mollets	machine		À genoux sur le coussin, avant-bras sur les appuis, chevilles contre les rouleaux.	Fléchissez les genoux pour amener les talons vers les fessiers, une jambe après l'autre ou les deux.	Redescendez lentement, hanches contre le coussin.
m-hip-thrust-debout	Hip thrust debout à la machine	Standing Hip Thrust Machine	fessiers	ischios,quadriceps	machine		Debout, hanches contre les rouleaux, mains sur la poignée, genoux légèrement fléchis.	Poussez les hanches vers l'avant jusqu'à vous redresser, fessiers serrés.	Revenez lentement, hanches en arrière, dos droit.
m-abduction-debout	Abduction de la hanche debout à la machine	Standing Hip Abduction Machine	fessiers		machine		Debout sur les deux plateaux, genoux fléchis, mains sur la poignée, coussins contre l'extérieur des cuisses.	Écartez les deux cuisses en poussant sur les coussins, buste et bassin fixes.	Revenez lentement, sans laisser la charge se poser.
m-adduction-debout	Adduction de la hanche debout à la machine	Standing Hip Adduction Machine	adducteurs		machine		Debout face à la machine, mains sur les poignées, jambe écartée, rouleau contre l'intérieur de la cuisse.	Ramenez la jambe vers l'autre, buste droit et bassin fixe.	Revenez lentement. Finissez vos répétitions, puis changez de jambe.
m-flexion-hanche-debout	Flexion de la hanche debout à la machine	Standing Hip Flexion Machine	quadriceps	abdos	machine	quad_droit:2	Debout de profil à la machine, une main sur la poignée, rouleau contre le devant de la cuisse.	Montez le genou jusqu'à hauteur de hanche, buste droit.	Redescendez lentement. Finissez vos répétitions, puis changez de jambe.
m-developpe-tres-incline	Développé très incliné à la machine	Super Incline Press Machine	pectoraux	epaules,triceps	machine		Entre le développé incliné et le développé épaules : assis, dossier presque droit, dos calé, poignées au niveau du haut de la poitrine.	Poussez vers le haut et l'avant jusqu'à extension presque complète des bras.	Redescendez avec contrôle jusqu'au haut de la poitrine.
m-rowing-supination	Rowing prise supination à la machine	Underhand Machine Row	dos	biceps,avant_bras,epaules	machine		Assis, poitrine contre le support, saisissez les poignées paumes vers le haut, bras tendus.	Tirez les coudes vers l'arrière et vers le bas, près du corps.	Revenez lentement jusqu'à extension presque complète des bras.
m-crunch-oblique	Crunch oblique à la machine	Machine Oblique Crunch	abdos		machine		Assis de côté sur le siège, bassin calé, mains sur les poignées.	Enroulez le buste en amenant l'épaule vers la hanche opposée.	Revenez lentement sans relâcher les abdominaux. Finissez vos répétitions, puis changez de côté.
m-nordique-assiste	Curl nordique assisté à la machine	Assisted Nordic Curl Machine	ischios	fessiers,mollets	machine		À genoux, chevilles bloquées sous les rouleaux, buste droit, appui réglé devant vous.	Laissez-vous descendre vers l'avant, lentement, sans plier les hanches.	Remontez en tirant avec l'arrière des cuisses, aidé par la machine.
m-tibias	Flexion des pieds vers le haut à la machine	Tibialis Raise Machine	mollets		machine	mol_tibial:2	Assis, talons calés, dessus des pieds sous le rouleau.	Remontez la pointe des pieds vers les tibias.	Redescendez lentement jusqu'à l'étirement.
m-cou-avant	Flexion du cou à la machine	Machine Neck Flexion	trapezes		machine		Assis, buste droit, front contre le coussin, charge légère.	Amenez le menton vers la poitrine, sans bouger le buste.	Revenez lentement, sans à-coup.
m-cou-arriere	Extension du cou à la machine	Machine Neck Extension	trapezes		machine		Assis, buste droit, arrière de la tête contre le coussin, charge légère.	Poussez la tête vers l'arrière, sans cambrer le dos.	Revenez lentement, sans à-coup.
m-cou-cote	Flexion latérale du cou à la machine	Machine Lateral Neck Flexion	trapezes		machine		Assis, buste droit, côté de la tête contre le coussin, charge légère.	Inclinez la tête vers l'épaule, sans la lever.	Revenez lentement. Finissez vos répétitions, puis changez de côté.
m-velo-a-bras	Vélo à bras	Arm Ergometer	cardio	epaules,biceps,triceps	machine		Assis ou debout, axe des manivelles à hauteur d'épaules, dos droit.	Tournez les manivelles d'un mouvement rond et régulier, épaules basses.	Réglez la résistance pour tenir le rythme sans balancer le buste.
e189	Glute ham raise au banc	Glute-Ham Raise	ischios	fessiers,mollets,lombaires	poids_corps		Chevilles bloquées entre les rouleaux, genoux juste derrière le coussin, buste penché vers le bas, dos droit.	Tendez les hanches jusqu'à l'horizontale, puis fléchissez les genoux pour redresser tout le corps.	Redescendez lentement par le même chemin.
"""#

    /// L'autre version (guidée ou à disques) des machines ci-dessus, trouvée chez les fabricants : mêmes champs. Elles se montrent d'abord avec
    /// la photo de la machine (un `.geste` d'une seule image), puis avec leur vidéo quand elle est faite : `enPhoto` dit lesquelles attendent.
    static let autresVersions = #"""
m-rowing-guide	Rowing assis à la machine guidée	Selectorized Seated Row	dos	biceps,avant_bras,epaules	machine		Assis, poitrine contre le support, saisissez les poignées bras tendus.	Tirez les coudes vers l'arrière, le long du corps, en serrant les omoplates.	Revenez lentement, bras presque tendus.
m-presse-cuisses-guidee	Presse à cuisses assise à la machine guidée	Selectorized Seated Leg Press	quadriceps	fessiers,ischios,adducteurs	machine		Assis, dos et bassin calés, pieds à largeur d'épaules sur la plateforme.	Poussez avec les talons jusqu'à avoir les jambes presque tendues, sans verrouiller les genoux.	Revenez lentement, genoux dans l'axe des pieds.
m-abduction-debout-guidee	Abduction de la hanche debout à la machine guidée	Selectorized Standing Hip Abduction	fessiers		machine		Debout sur une jambe, tenez la poignée, le coussin contre l'extérieur de la cuisse.	Écartez la jambe sur le côté, buste droit.	Revenez lentement sans reposer la charge.
m-hip-thrust-guide	Hip thrust à la machine guidée	Selectorized Hip Thrust Machine	fessiers	ischios,quadriceps	machine		Haut du dos contre le dossier, rouleau sur les hanches, pieds à plat.	Poussez les hanches vers le haut jusqu'à l'alignement épaules, hanches, genoux.	Serrez les fessiers, puis redescendez lentement.
m-developpe-incline-guide	Développé incliné à la machine guidée	Selectorized Incline Chest Press	pectoraux	epaules,triceps	machine		Assis, dos calé contre le dossier incliné, poignées à hauteur du haut de la poitrine.	Poussez vers le haut et l'avant jusqu'à extension presque complète des bras.	Revenez avec contrôle.
m-developpe-decline-guide	Développé décliné à la machine guidée	Selectorized Decline Chest Press	pectoraux	epaules,triceps	machine		Assis, dos calé contre le dossier, poignées à hauteur du bas de la poitrine.	Poussez vers l'avant et le bas jusqu'à extension presque complète des bras.	Revenez avec contrôle.
m-developpe-couche-guide	Développé couché à la machine guidée	Selectorized Lying Chest Press	pectoraux	epaules,triceps	machine		Allongé sur le banc, pieds à plat, poignées à hauteur de poitrine.	Poussez vers le haut jusqu'à extension presque complète des bras.	Redescendez avec contrôle.
m-ecarte-debout-guide	Écarté debout à la machine guidée	Standing Multi Flight Machine	pectoraux	epaules	machine		Debout dos à la machine, un pied devant l'autre, saisissez les poignées bras ouverts.	Rapprochez les mains devant vous, coudes légèrement fléchis : vers le haut ou vers le bas selon le réglage.	Rouvrez les bras lentement.
m-tirage-circulaire-guide	Tirage circulaire à la machine guidée	Selectorized Circular Lat Pulldown	dos	biceps,avant_bras,epaules	machine		Assis, cuisses bloquées sous les rouleaux, saisissez les poignées au-dessus de la tête, bras tendus.	Tirez vers le bas en arc de cercle, les coudes vont vers les hanches.	Remontez lentement par le même chemin.
m-tirage-haut-guide	Tirage haut à la machine guidée	Selectorized High Row	dos	biceps,avant_bras,epaules	machine		Assis, poitrine contre le support, saisissez les poignées en hauteur, bras tendus.	Tirez les coudes vers le bas et l'arrière.	Revenez lentement, bras presque tendus.
m-rowing-circulaire-guide	Rowing circulaire à la machine guidée	Selectorized Circular Row	dos	biceps,avant_bras,epaules	machine		Assis, poitrine contre le support, saisissez les poignées bras tendus.	Tirez les coudes vers l'arrière : les mains suivent un arc de cercle.	Revenez lentement par le même chemin.
m-pull-over-guide	Pull-over à la machine guidée	Selectorized Pullover Machine	dos	pectoraux,triceps	machine		Assis, dos calé, coudes contre les coussins, bras au-dessus de la tête.	Descendez les coudes devant vous jusqu'aux hanches.	Remontez lentement jusqu'à l'étirement.
m-cou-guide-avant	Flexion du cou à la machine guidée	Selectorized Neck Flexion	trapezes		machine		Assis, buste calé, front contre le coussin, charge légère.	Baissez le menton vers la poitrine.	Revenez lentement.
m-cou-guide-arriere	Extension du cou à la machine guidée	Selectorized Neck Extension	trapezes		machine		Assis, buste calé, arrière de la tête contre le coussin, charge légère.	Poussez la tête vers l'arrière sans à-coup.	Revenez lentement.
m-cou-guide-cote	Flexion latérale du cou à la machine guidée	Selectorized Lateral Neck Flexion	trapezes		machine		Assis, buste calé, côté de la tête contre le coussin, charge légère.	Penchez la tête vers l'épaule.	Revenez lentement, puis changez de côté.
m-elevation-laterale-debout-guidee	Élévation latérale debout à la machine guidée	Selectorized Standing Lateral Raise	epaules		machine		Debout face à la machine, bras le long du corps, saisissez les poignées.	Écartez les bras sur les côtés jusqu'à hauteur d'épaules.	Redescendez lentement.
m-curl-un-bras-guide	Curl au pupitre à un bras à la machine guidée	Selectorized One-Arm Preacher Curl	biceps	avant_bras	machine		Assis, bras posé sur le pupitre, saisissez la poignée paume vers le haut.	Fléchissez le coude jusqu'en haut.	Redescendez lentement, puis changez de bras.
m-triceps-tete-guide	Extension triceps au-dessus de la tête à la machine guidée	Selectorized French Press Machine	triceps		machine		Assis, dos calé, saisissez la barre derrière la tête, coudes vers l'avant.	Tendez les bras au-dessus de la tête.	Redescendez lentement derrière la tête.
m-presse-45-guidee	Presse à cuisses à 45° à la machine guidée	Selectorized 45-Degree Leg Press	quadriceps	fessiers,ischios,adducteurs	machine		Dos et bassin calés, pieds à largeur d'épaules sur la plateforme.	Poussez jusqu'à avoir les jambes presque tendues, sans verrouiller les genoux.	Redescendez lentement sans décoller le bassin.
m-hack-squat-guide	Hack squat à la machine guidée	Selectorized Hack Squat	quadriceps	fessiers,mollets	machine		Dos calé contre le dossier, pieds à largeur d'épaules sur la plateforme.	Descendez en pliant les genoux.	Remontez en poussant dans les talons, sans verrouiller les genoux.
m-power-runner-guide	Poussée de sprint à la machine guidée	Selectorized Power Runner	quadriceps	fessiers,ischios,mollets	machine		Buste contre l'appui, mains sur les poignées, un pied sur la pédale.	Poussez la jambe vers l'arrière comme pour un sprint.	Revenez avec contrôle, puis changez de jambe.
m-leg-curl-genoux-guide	Curl des ischio-jambiers à genoux à la machine guidée	Selectorized Kneeling Leg Curl	ischios	mollets	machine		Genoux sur les coussins, avant-bras sur l'appui, chevilles sous le rouleau.	Ramenez le talon vers les fessiers.	Redescendez lentement.
m-hip-thrust-debout-guide	Hip thrust debout à la machine guidée	Selectorized Standing Hip Thrust	fessiers	ischios,quadriceps	machine		Debout, rouleau contre les hanches, pieds à plat, hanches en arrière.	Poussez les hanches vers l'avant jusqu'à vous redresser.	Serrez les fessiers, puis revenez lentement.
m-ecarte-assis-disques	Écarté assis à la machine à disques	Plate-Loaded Pec Fly	pectoraux	epaules	machine		Assis face au dossier, saisissez les poignées bras ouverts, coudes légèrement fléchis.	Rapprochez les mains devant la poitrine.	Rouvrez les bras lentement.
m-ecarte-allonge-disques	Écarté allongé à la machine à disques	Plate-Loaded Horizontal Fly	pectoraux	epaules	machine		Allongé sur le banc, bras ouverts contre les coussins.	Rapprochez les bras au-dessus de la poitrine.	Rouvrez les bras lentement.
m-rowing-circulaire-disques	Rowing circulaire à la machine à disques	Plate-Loaded Circular Row	dos	biceps,avant_bras,epaules	machine		Assis, poitrine contre le support, saisissez les poignées bras tendus.	Tirez les coudes vers l'arrière : les mains suivent un arc de cercle.	Revenez lentement par le même chemin.
m-elevation-laterale-assise-disques	Élévation latérale assise à la machine à disques	Plate-Loaded Seated Lateral Raise	epaules		machine		Assis, bras contre les coussins, coudes fléchis.	Écartez les coudes sur les côtés jusqu'à hauteur d'épaules.	Redescendez lentement.
m-arriere-epaules-disques	Arrière d'épaules à la machine à disques	Plate-Loaded Rear Delt Machine	epaules	dos,trapezes	machine	delt_post:2	Assis, poitrine contre le support, bras devant vous.	Ouvrez les bras vers l'arrière, coudes à hauteur d'épaules.	Revenez lentement.
m-curl-disques	Curl biceps à la machine à disques	Plate-Loaded Biceps Curl	biceps	avant_bras	machine		Assis, bras posés sur le pupitre, saisissez les poignées paumes vers le haut.	Fléchissez les coudes jusqu'en haut.	Redescendez lentement, bras presque tendus.
m-triceps-disques	Extension des triceps à la machine à disques	Plate-Loaded Triceps Extension	triceps		machine		Assis, bras posés sur le pupitre, saisissez les poignées, coudes fléchis.	Tendez les bras vers l'avant et le bas.	Revenez lentement.
m-triceps-tete-disques	Extension triceps au-dessus de la tête à la machine à disques	Plate-Loaded French Press Machine	triceps		machine		Assis, dos calé, saisissez la barre derrière la tête, coudes vers l'avant.	Tendez les bras au-dessus de la tête.	Redescendez lentement derrière la tête.
m-presse-triceps-disques	Presse à triceps à la machine à disques	Plate-Loaded Seated Dip	triceps	pectoraux,epaules	machine		Assis, poignées de chaque côté du corps, coudes fléchis vers l'arrière.	Poussez vers le bas jusqu'à tendre les bras.	Remontez lentement.
m-leg-curl-assis-disques	Curl des ischio-jambiers assis à la machine à disques	Plate-Loaded Seated Leg Curl	ischios	mollets	machine		Assis, dos calé, cuisses bloquées, chevilles sur le rouleau.	Fléchissez les genoux pour amener les talons sous le siège.	Remontez lentement.
m-leg-curl-allonge-disques	Curl des ischio-jambiers allongé à la machine à disques	Plate-Loaded Lying Leg Curl	ischios	mollets	machine		Allongé sur le ventre, chevilles sous le rouleau, hanches plaquées.	Ramenez les talons vers les fessiers.	Redescendez lentement.
m-leg-curl-debout-disques	Curl des ischio-jambiers debout à la machine à disques	Plate-Loaded Standing Leg Curl	ischios	mollets	machine		Debout, cuisse contre le coussin, cheville contre le rouleau.	Ramenez le talon vers le fessier.	Redescendez lentement, puis changez de jambe.
m-kickback-disques	Extension de hanche à la machine à disques	Plate-Loaded Glute Kickback	fessiers	ischios	machine		Buste calé, mains sur les poignées, un pied sur la plaque.	Poussez la jambe vers l'arrière sans cambrer le dos.	Revenez lentement, puis changez de jambe.
m-abduction-assise-disques	Abduction de la hanche assis à la machine à disques	Plate-Loaded Seated Hip Abduction	fessiers		machine		Assis, dos calé, genoux contre les coussins.	Écartez les genoux vers l'extérieur.	Revenez lentement.
m-adduction-assise-disques	Adduction de la hanche assis à la machine à disques	Plate-Loaded Seated Hip Adduction	adducteurs		machine		Assis, dos calé, jambes ouvertes, coussins à l'intérieur des genoux.	Rapprochez les genoux.	Rouvrez lentement.
m-glute-press	Glute press à la machine à disques	Plate-Loaded Glute Press	fessiers	quadriceps,ischios	machine		Assis, épaules sous les coussins, pieds sur la plateforme.	Poussez dans les talons pour ouvrir les hanches et reculer le siège.	Revenez lentement.
m-fessiers-a-genoux	Extension de hanche à genoux à la machine à disques	Kneeling Glute Isolator	fessiers	ischios	machine		À genoux, rouleau contre les hanches, mains sur les poignées, hanches en arrière.	Poussez les hanches vers l'avant jusqu'à l'alignement.	Serrez les fessiers, puis revenez lentement.
m-mollets-debout-disques	Élévation des mollets debout à la machine à disques	Plate-Loaded Standing Calf Raise	mollets		machine		Debout, épaules sous les coussins, avant des pieds sur la marche.	Montez sur la pointe des pieds.	Redescendez lentement, talons sous la marche.
m-mollets-penche-disques	Élévation des mollets buste penché à la machine à disques	Plate-Loaded Donkey Calf Raise	mollets		machine		Buste penché en avant, avant-bras sur l'appui, coussin sur le bas du dos.	Montez sur la pointe des pieds.	Redescendez lentement, talons sous la marche.
m-power-runner	Poussée de sprint à la machine à disques	Plate-Loaded Power Runner	quadriceps	fessiers,ischios,mollets	machine		Buste contre l'appui, mains sur les poignées, un pied sur la pédale.	Poussez la jambe vers l'arrière comme pour un sprint.	Revenez avec contrôle, puis changez de jambe.
m-tractions-assistees-disques	Tractions assistées à la machine à disques	Plate-Loaded Assisted Pull-Up	dos	biceps,avant_bras	machine		Genoux sur le support, saisissez les poignées hautes. Plus il y a de disques, plus la machine aide.	Tirez-vous vers le haut jusqu'au menton au niveau des mains.	Redescendez lentement, bras tendus.
m-dips-assistes-disques	Dips assistés à la machine à disques	Plate-Loaded Assisted Dips	triceps	pectoraux,epaules	machine		Genoux sur le support, mains sur les barres. Plus il y a de disques, plus la machine aide.	Descendez en pliant les coudes.	Poussez jusqu'à tendre les bras.
m-flexion-poignets-disques	Flexion des poignets à la machine à disques	Plate-Loaded Wrist Curl Machine	avant_bras		machine		Avant-bras posés sur le coussin, mains au bord, saisissez la barre.	Fléchissez les poignets vers le haut.	Redescendez lentement.
m-rotation-buste-disques	Rotation du buste debout à la machine à disques	Plate-Loaded Combo Twist	abdos	epaules	machine	:2	Debout entre les bras de la machine, saisissez les poignées, pieds écartés.	Tournez le buste et les hanches d'un côté.	Revenez avec contrôle, puis tournez de l'autre côté.
m-extension-hanche-45	Extension de hanche à 45° à la machine à disques	Plate-Loaded 45-Degree Hip Extension	fessiers	ischios,lombaires	machine		Hanches contre le coussin, pieds bloqués, saisissez les poignées, buste penché.	Redressez le buste en serrant les fessiers, dos droit.	Redescendez lentement.
"""#

    /// Encore la photo du fabricant : elle ne sort pas dans une version publique (comme `VideosSW.actif`).
    static let enPhoto = Set(#"""
        m-rowing-guide
        m-presse-cuisses-guidee
        m-abduction-debout-guidee
        m-hip-thrust-guide
        m-developpe-incline-guide
        m-developpe-decline-guide
        m-developpe-couche-guide
        m-ecarte-debout-guide
        m-tirage-circulaire-guide
        m-tirage-haut-guide
        m-rowing-circulaire-guide
        m-pull-over-guide
        m-cou-guide-avant
        m-cou-guide-arriere
        m-cou-guide-cote
        m-elevation-laterale-debout-guidee
        m-curl-un-bras-guide
        m-triceps-tete-guide
        m-presse-45-guidee
        m-hack-squat-guide
        m-power-runner-guide
        m-leg-curl-genoux-guide
        m-hip-thrust-debout-guide
        m-ecarte-assis-disques
        m-ecarte-allonge-disques
        m-rowing-circulaire-disques
        m-elevation-laterale-assise-disques
        m-arriere-epaules-disques
        m-curl-disques
        m-triceps-disques
        m-triceps-tete-disques
        m-presse-triceps-disques
        m-leg-curl-assis-disques
        m-leg-curl-allonge-disques
        m-leg-curl-debout-disques
        m-kickback-disques
        m-abduction-assise-disques
        m-adduction-assise-disques
        m-glute-press
        m-fessiers-a-genoux
        m-mollets-debout-disques
        m-mollets-penche-disques
        m-power-runner
        m-tractions-assistees-disques
        m-dips-assistes-disques
        m-flexion-poignets-disques
        m-rotation-buste-disques
        m-extension-hanche-45
        """#.split(whereSeparator: \.isWhitespace).map(String.init))

    /// Les machines qu'on charge avec des disques ; toutes les autres sont guidées (pile de poids, ou barre guidée de la Smith). Relevé sur la
    /// machine que montre la vidéo de chaque exercice. L'appli web n'a qu'une sorte de machine : le matériel reste « machine » dans les données.
    static let aDisques = Set(#"""
        e107 e108 e1122 e1123 e1124 e1151 e1266 e130 e159 e182 e192 e237 e241 e260 e313 e367 e368 e82 e88
        sw-crunch-allonge-a-la-machine sw-curl-au-pupitre-a-un-bras-a-la-machine sw-developpe-couche-decline sw-developpe-couche-prise-marteau sw-developpe-des-epaules-a-la-machine-a-disques
        sw-developpe-incline-marteau sw-elevation-des-mollets-a-une-jambe-sur-machine-assise sw-extension-des-mollets-a-la-machine-a-squat-hack
        sw-hand-gripper-poignee-de-musculation sw-hyperextension-inversee-a-la-machine sw-presse-a-cuisses-a-45-degres-avec-pieds-rapproches
        sw-presse-a-cuisses-avec-ceinture sw-presse-a-cuisses-en-position-large sw-presse-a-cuisses-horizontale sw-presse-a-cuisses-verticale
        sw-presse-a-pectoraux-a-prise-marteau-sur-machine sw-presse-pectorale-a-la-machine sw-pull-over-a-la-machine sw-releve-de-genoux-a-l-x27-ab-coaster
        sw-squat-a-la-machine-avec-ceinture sw-squat-hack-inverse-a-la-machine sw-squat-pendulaire sw-tirage-a-un-bras-sur-machine-avec-support-pour-la-poitrine
        sw-tirage-assis-a-un-bras sw-tirage-bas-avec-levier sw-tirage-circulaire sw-tirage-haut-a-la-machine sw-tirage-haut-a-un-bras-avec-levier sw-traineau-prowler
        m-abduction-debout m-cou-arriere m-cou-avant m-cou-cote m-crunch-oblique m-developpe-couche-convergent m-developpe-debout m-developpe-decline-convergent
        m-developpe-epaules-convergent-disques m-developpe-incline-convergent m-developpe-tres-incline m-ecarte-decline m-ecarte-incline m-elevation-laterale-debout
        m-extension-jambes-inclinee m-fente-poignees m-hip-thrust-debout m-leg-curl-genoux m-nordique-assiste m-presse-assise-convergente m-presse-pectoraux-large
        m-rowing-disques m-rowing-supination m-souleve-de-terre m-squat-poignees m-tibias m-v-squat m-viking-press
        m-ecarte-assis-disques m-ecarte-allonge-disques m-rowing-circulaire-disques m-elevation-laterale-assise-disques m-arriere-epaules-disques
        m-curl-disques m-triceps-disques m-triceps-tete-disques m-presse-triceps-disques m-leg-curl-assis-disques
        m-leg-curl-allonge-disques m-leg-curl-debout-disques m-kickback-disques m-abduction-assise-disques m-adduction-assise-disques
        m-glute-press m-fessiers-a-genoux m-mollets-debout-disques m-mollets-penche-disques m-power-runner
        m-tractions-assistees-disques m-dips-assistes-disques m-flexion-poignets-disques m-rotation-buste-disques m-extension-hanche-45
        """#.split(whereSeparator: \.isWhitespace).map(String.init))

    /// Ce que l'app dit autrement que l'appli web pour un exercice de sa bibliothèque : ce qui reste vide ne change pas.
    struct Retouche {
        var nom: String?
        var nomEn: String?
        var secondaires: [String]?
        var materiel: String?
        var consignes: [String]?
    }

    /// - Le squat pendulaire et le tirage circulaire sont des machines, l'appli web les range au poids du corps : on y note pourtant une charge.
    ///   Le tirage circulaire est celui des salles (bras croisés, les mains descendent sur un cercle), pas le « Pull Around » à la poulie.
    /// - « Marteau » traduisait mot à mot la marque de la machine (Hammer Strength) : ce n'est pas une prise marteau.
    /// - Le pont KAS est un hip thrust court : son nom seul ne le disait pas.
    static let retouches: [String: Retouche] = [
        "sw-squat-pendulaire": Retouche(materiel: "machine"),
        "sw-tirage-circulaire": Retouche(nom: "Tirage circulaire à la machine", nomEn: "Circular Lat Pulldown Machine", secondaires: ["biceps", "avant_bras", "epaules"], materiel: "machine", consignes: [
            "Assis face à la machine, cuisses bloquées sous les rouleaux, saisissez les poignées au-dessus de la tête, bras tendus.",
            "Tirez vers le bas : les mains descendent en arc de cercle en s'écartant, les coudes vont vers les hanches.",
            "Remontez lentement par le même chemin, jusqu'à retrouver les bras tendus.",
        ]),
        "sw-developpe-incline-marteau": Retouche(nom: "Développé incliné à la machine à disques", nomEn: "Plate-Loaded Incline Chest Press", consignes: [
            "Assis, dos calé sur le dossier incliné, poignées à hauteur du haut de la poitrine.",
            "Poussez vers le haut et l'avant jusqu'à extension presque complète des bras.",
            "Redescendez avec contrôle jusqu'au haut de la poitrine.",
        ]),
        "sw-pont-fessier-kas": Retouche(nom: "Pont fessier KAS (hip thrust court)", consignes: [
            "Comme pour un hip thrust : haut du dos contre le banc, pieds à plat, hanches déjà en haut, alignées avec les épaules et les genoux.",
            "Descendez les hanches de quelques centimètres seulement, sans relâcher les fessiers.",
            "Remontez jusqu'à l'alignement et serrez les fessiers, sans cambrer le dos.",
        ]),
    ]
}

extension Exercice {
    /// Une machine à disques (dans l'app seulement).
    public var aDisques: Bool { Regles.natives && materiel == "machine" && (disques || BibliothequeMachines.aDisques.contains(id)) }
    /// Le nom de son matériel : « Machine à disques » ou « Machine guidée » dans l'app.
    public var nomMateriel: String { aDisques ? Bibliotheque.machineADisques.nom : Bibliotheque.nomMateriel(materiel) }
    /// Ce matériel choisi dans un filtre est-il le sien ?
    func estAvec(_ choisi: String) -> Bool { choisi == Bibliotheque.machineADisques.cle ? aDisques : materiel == choisi && !(choisi == "machine" && aDisques) }
}

extension Bibliotheque {
    /// Le geste de cet exercice n'est encore que la photo d'un fabricant, à ne pas montrer dans une version publique.
    public static func photoACacher(_ id: String) -> Bool { !VideosSW.actif && BibliothequeMachines.enPhoto.contains(id) }

    /// La machine à disques, comme un matériel à part dans les listes où on choisit ; les données gardent « machine ».
    static let machineADisques = (cle: "machine_disques", nom: "Machine à disques")

    /// Le matériel à choisir (filtre, exercice personnalisé) : celui de l'appli web et, dans l'app, la machine à disques après la machine guidée.
    public static var choixDeMateriel: [(cle: String, nom: String)] {
        materiels.flatMap { m in Regles.natives && m.cle == "machine" ? [(cle: m.cle, nom: m.nom), machineADisques] : [(cle: m.cle, nom: m.nom)] }
    }

    /// Le nom d'un matériel là où les deux sortes de machines vont ensemble (pas de progression, programme par l'IA).
    public static func nomMaterielEntier(_ cle: String) -> String { Regles.natives && cle == "machine" ? "Machine (guidée ou à disques)" : nomMateriel(cle) }

    /// Les exercices des machines, tels que l'app les ajoute à la bibliothèque, chacun à sa place dans l'ordre alphabétique.
    public static let machines: [Exercice] = aLeurPlace.filter { BibliothequeMachines.retouches[$0.id] == nil }
    /// Les exercices de l'appli web que l'app nomme autrement, à la place de leur nouveau nom.
    private static let renommes: [String: Exercice] = aLeurPlace.reduce(into: [:]) { if BibliothequeMachines.retouches[$1.id] != nil { $0[$1.id] = $1 } }

    /// Les uns et les autres, rangés ensemble : deux noms voisins n'ont jamais le même rang.
    private static let aLeurPlace: [Exercice] = {
        let liste = (BibliothequeMachines.exercices + "\n" + BibliothequeMachines.autresVersions).split(separator: "\n", omittingEmptySubsequences: true).compactMap { ligne -> Exercice? in
            let c = ligne.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard c.count >= 8 else { return nil }
            let cardio = c[3] == "cardio"
            var e = Exercice(id: c[0], nom: c[1], nomEn: c[2], groupe: c[3], secondaires: c[4].split(separator: ",").map(String.init), materiel: c[5],
                             charge: cardio ? false : nil, temps: cardio)
            e.consignes = Array(c[7...])
            if !c[6].isEmpty {
                let niveaux = c[6].split(separator: ",").map { $0.split(separator: ":") }.reduce(into: [String: JSONValeur]()) { $0[String($1[0])] = .nombre(Double($1[1]) ?? 1) }
                e.faisceaux = .objet([c[3]: .objet(niveaux)])
            }
            return e
        } + base.filter { BibliothequeMachines.retouches[$0.id]?.nom != nil }.map(retouche)
        return liste.sorted { $0.cle.compare($1.cle, options: .numeric) == .orderedAscending }.enumerated().map { suite, e in
            var e = e
            e.ordre = Double(rang(e.cle)) - 0.5 + Double(suite) * 1e-6
            return e
        }
    }()

    private static func retouche(_ e: Exercice) -> Exercice {
        guard let r = BibliothequeMachines.retouches[e.id] else { return e }
        var s = Exercice(id: e.id, nom: r.nom ?? e.nom, nomEn: r.nomEn ?? e.nomEn, groupe: e.groupe, secondaires: r.secondaires ?? e.secondaires, materiel: r.materiel ?? e.materiel, charge: e.charge, temps: e.temps)
        s.ordre = e.ordre
        return s
    }

    /// La bibliothèque de départ : celle de l'appli web, et dans l'app les exercices des machines en plus.
    static var depart: [Exercice] {
        guard Regles.natives else { return base }
        return base.map { renommes[$0.id] ?? retouche($0) } + machines
    }

    /// Les exercices retirés, sans ceux que l'app propose de nouveau.
    static var retiresAuDepart: [Exercice] {
        guard Regles.natives else { return retires }
        let rendus = Set(machines.map(\.id))
        return retires.filter { !rendus.contains($0.id) }
    }
}
