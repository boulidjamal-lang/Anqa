// Fichier écrit par Tests/generer-seances.js : ne pas le modifier à la main.
// La bibliothèque d'exercices de l'appli web (mon-coach ee86bb55), une fois ses doublons fusionnés : 1043 exercices,
// 497 exercices retirés (encore connus pour afficher les séances qui les utilisent) et 26 fusions.
// Une ligne par exercice, champs séparés par une tabulation : identifiant, nom, nom anglais, groupe, groupes secondaires
// (séparés par des virgules), matériel, indications (C : toujours chargé, c : rien à charger, T : au temps).

enum BibliothequeBase {
    static let exercices = #"""
sw-crunch-avec-ramene-de-genoux	Crunch avec ramené de genoux	Knee Tuck Crunch	abdos		poids_corps	
sw-moulinet-au-poids-du-corps	Moulinet au poids du corps	Bodyweight Windmill	abdos	ischios,fessiers	poids_corps	
e1101	L-sit	L-Sit	abdos	avant_bras	poids_corps	T
sw-flexion-laterale-debout-avec-bande-elastique	Flexion latérale debout avec bande élastique	Band Standing Side Bend	abdos		elastique	
sw-rotation-assise	Rotation assise	Sitting Twist	abdos		poids_corps	
sw-rotation-avec-cable-horizontale	Rotation avec câble (horizontale)	Cable Twist (horizontal)	abdos		poulie	
sw-flexion-et-extension-des-jambes	Flexion et extension des jambes	Leg In and Out	abdos		poids_corps	
sw-crunch-decline-avec-poids	Crunch décliné avec poids	Weighted Decline Crunch	abdos		autre	
sw-ciseaux-suspendus	Ciseaux suspendus	Hanging Scissors Kicks	abdos	avant_bras,quadriceps	poids_corps	
e119	Roulade avec roue abdominale	Ab Wheel Rollout	abdos		autre	c
sw-pont-lateral-avec-halteres	Planche latérale avec haltère	Dumbbell Side Bridge	abdos	adducteurs,quadriceps	haltere	
sw-crunchs-abdominaux	Crunch abdominal	Abdominal Crunches	abdos		poids_corps	
sw-crunchs-debout-avec-rotation-et-elastique	Crunch debout avec rotation et élastique	Band Standing Twisting Crunches	abdos		elastique	
e200	Gainage en position creuse	Hollow Body Hold	abdos	quadriceps	poids_corps	T
sw-crunch-avec-bras-tendus-et-poids	Crunch avec bras tendus et poids	Weighted Straight Arm Crunch	abdos		autre	
sw-elevation-des-jambes-tendues-sur-barres-paralleles	Élévation des jambes tendues sur barres parallèles	Straight Leg Raise on Dip Bars	abdos	pectoraux	poids_corps	
sw-rotation-avec-cable-haut-bas	Rotation avec câble (haut-bas)	Cable Twist (up down)	abdos	adducteurs,fessiers	poulie	
sw-crunchs-alternes-assis	Crunch alterné assis	Seated Alternate Crunches	abdos		poids_corps	
sw-elevation-des-genoux-a-la-poitrine-en-suspension	Élévation des genoux à la poitrine en suspension	Hanging Knee To Chest	abdos	adducteurs,avant_bras,quadriceps	poids_corps	
e204	Élévations de jambes sur banc incliné	Incline Bench Leg Raises	abdos		poids_corps	
e123	Drapeau du dragon	Dragon Flag	abdos	quadriceps	poids_corps	
e201	Relevé de buste avec poids	Weighted Sit Up	abdos		haltere	
e226	Dead bug	Dead Bug	abdos	adducteurs,quadriceps	poids_corps	
sw-rotation-russe-avec-medecine-ball	Rotation russe avec médecine-ball	Medicine Ball Russian Twist	abdos		autre	
sw-rotation-du-tronc-a-la-poulie-en-position-a-genoux	Rotation du tronc à la poulie en position à genoux	Kneeling Cable Woodchop	abdos		poulie	
sw-press-pallof-avec-bande	Pallof press avec élastique	Band Pallof Press	abdos	adducteurs,pectoraux	elastique	
sw-rotation-russe-avec-elastique	Rotation russe avec élastique	Band Russian Twist	abdos		elastique	
sw-crunchs-debout-avec-elastique	Crunch debout avec élastique	Band Standing Crunches	abdos		elastique	
sw-crunch-lateral-a-genoux-avec-cable	Crunch latéral à genoux avec câble	Cable Kneeling Side Crunch	abdos		poulie	
sw-crunchs-abdominaux-a-la-machine	Crunch abdominal à la machine	Machine Abdominal Crunches	abdos		machine	
sw-ciseaux	Ciseaux	Scissors	abdos	quadriceps	poids_corps	
sw-pallof-press-horizontal-a-la-poulie-basse	Pallof press horizontal à la poulie basse	Low Cable Horizontal Pallof Press	abdos	adducteurs,pectoraux,epaules	poulie	
sw-genoux-aux-coudes-suspendus	Genoux aux coudes suspendus	Hanging Knees to Elbows	abdos	avant_bras	poids_corps	
sw-insecte-mort-leste	Dead bug lesté	Weighted Dead Bug	abdos		autre	
sw-crunch-sur-ballon-de-stabilite	Crunch sur ballon de stabilité	Stability Ball Crunch	abdos		autre	c
sw-crunchs-abdominaux-a-genoux-avec-bande	Crunch abdominal à genoux avec élastique	Kneeling Band Abs Crunches	abdos		elastique	
sw-rotation-debout-avec-barre	Rotation debout avec barre	Barbell Standing Twist	abdos		barre	
e205	Relevé de buste	Sit Up	abdos	quadriceps	poids_corps	
e114	Élévation des jambes tendues allongé	Lying Stright Leg Raise	abdos	adducteurs,quadriceps	poids_corps	
sw-crunch-allonge-a-la-machine	Crunch allongé à la machine	Machine Lying Crunch	abdos		machine	
sw-elevation-suspendue-des-jambes-en-prise-garhammer	Élévation suspendue des jambes en prise Garhammer	Hanging Garhammer Raise	abdos		poids_corps	
sw-pike-sur-anneaux	Pike sur anneaux	Ring Pike	abdos	adducteurs,dos,quadriceps	autre	c
sw-dead-bug-avec-ballon	Dead bug avec ballon	Dead Bug with Ball	abdos	adducteurs,quadriceps	autre	c
e115	Planche	Plank	abdos	mollets,fessiers,quadriceps,epaules,triceps	poids_corps	T
sw-crunchs-inverses-en-cercle-assis	Crunch inversé en cercle assis	Seated Reverse Circle Crunches	abdos	adducteurs	poids_corps	
e122	V-up : relevé en V	V-Up	abdos		poids_corps	
sw-rotation-horizontale-avec-bande-elastique	Rotation horizontale avec bande élastique	Band Twist (horizontal)	abdos		elastique	
sw-crunch-en-v	Crunch en V	V-Sit Crunch	abdos	quadriceps	poids_corps	
e202	Relevé de jambes à la barre	Toes To Bar	abdos	avant_bras	poids_corps	
sw-velo-air-debout	Vélo Air debout	Standing Air Bike	abdos		poids_corps	
sw-planche-avec-poids	Planche avec poids	Weighted Plank	abdos	mollets,fessiers,quadriceps,epaules,triceps	autre	T
e244	Crunch vélo	Bicycle Crunch	abdos		poids_corps	
e120	Grimpeur	Mountain climber	abdos	ischios,lombaires,fessiers,quadriceps	poids_corps	
sw-elevations-de-jambes-droites-a-la-chaise-romaine	Élévations de jambes droites à la chaise romaine	Captain's Chair Straight Leg Raises	abdos	quadriceps	poids_corps	
sw-redressement-assis-incline-avec-rotation	Relevé de buste incliné avec rotation	Incline Twisting Sit Up	abdos		poids_corps	
sw-posture-de-la-chandelle	Posture de la chandelle	Shoulderstand Pose	abdos		poids_corps	T
sw-cercles-de-genoux-en-suspension	Cercles de genoux en suspension	Hanging Knee Circles	abdos	avant_bras	poids_corps	
sw-crunch-grenouille	Crunch grenouille	Frog Crunch	abdos		poids_corps	
sw-elevation-des-jambes-suspendues	Élévation des jambes suspendues	Hanging Straight Leg Raise	abdos	avant_bras	poids_corps	
sw-coup-de-hache-de-haut-en-bas-avec-bande-elastique	Coup de hache de haut en bas avec bande élastique	High To Low Band Woodchopper	abdos	adducteurs	elastique	
sw-posture-du-crabe	Posture du crabe	Crab Pose	abdos		poids_corps	T
sw-rotation-a-genou-avec-elastique	Rotation à genou avec élastique	Band Half Kneeling Chop	abdos	dos,epaules	elastique	
sw-maintien-en-position-creuse-lestee	Gainage en position creuse lesté	Weighted Hollow Body Hold	abdos		autre	T
sw-releve-de-genoux-a-l-x27-ab-coaster	Relevé de genoux à l'Ab Coaster	Knee Raise Ab Coaster	abdos		machine	
sw-rotation-du-tronc-a-la-machine-assise	Rotation du tronc à la machine assise	Seated Machine Trunk Rotation	abdos		machine	
sw-elevation-des-jambes-assis	Élévation des jambes assis	Seated Leg Raise	abdos		poids_corps	
sw-crunch-lateral	Crunch latéral	Side Crunch	abdos		poids_corps	
sw-v-ups-en-suspension	V-ups en suspension	Suspension V-Ups	abdos	quadriceps	autre	c
e1130	Crunch inversé	Reverse Crunches	abdos		poids_corps	
sw-inclinaison-laterale-debout-avec-halteres	Flexion latérale debout avec haltères	Dumbbell Standing Side Bend	abdos		haltere	
sw-toucher-des-orteils	Planche avec toucher des orteils	Toe Touches	abdos	fessiers,quadriceps,epaules	poids_corps	
sw-rotation-russe-avec-halteres	Rotation russe avec haltères	Dumbbell Russian Twist	abdos		haltere	
sw-demi-moulinet-suspendu	Demi-moulinet suspendu	Hanging Half Windmill	abdos	avant_bras	poids_corps	
sw-chien-tete-en-haut	Chien tête en haut	Upward Dog	abdos		poids_corps	T
sw-rotation-russe-avec-poids	Rotation russe avec poids	Weighted Russian Twist	abdos		autre	
sw-battement-de-jambes-assis	Battement de jambes assis	Seated Flutter Kick	abdos		poids_corps	
e116	Planche latérale	Side Plank	abdos		poids_corps	T
sw-planche-sur-ballon-suisse	Planche sur ballon suisse	Swiss Ball Plank	abdos		autre	cT
sw-planche-scie	Planche scie	Saw Plank	abdos	mollets,fessiers,quadriceps,epaules,triceps	poids_corps	
sw-crunch-debout-a-la-poulie	Crunch debout à la poulie	Standing Cable Ab Crunch	abdos		poulie	
sw-deroule-a-la-barre-a-genoux	Déroulé à la barre - à genoux	Barbell Rollout - Kneeling	abdos	quadriceps	barre	
sw-rotation-ascendante	Rotation ascendante	Bottom up rotation	abdos		poids_corps	
sw-crunch-torsion-a-genoux-avec-bande	Crunch torsion à genoux avec bande	Band Kneeling Twisting Crunch	abdos		elastique	
sw-planche-de-l-x27-ours	Planche de l'ours	Bear Plank	abdos		poids_corps	T
sw-torsion-vertebrale-couchee	Torsion vertébrale couchée	Lying Spinal Twist	abdos	fessiers	poids_corps	T
sw-releve-de-buste-janda	Relevé de buste Janda	Janda Sit Up	abdos		poids_corps	
sw-rotation-du-tronc-debout	Rotation du tronc debout	Standing Russian Twist	abdos		poids_corps	
sw-bird-dog-unilateral-avec-trx	Bird dog unilatéral avec TRX	TRX Single Leg Bird Dog	abdos	dos,ischios,pectoraux,mollets,fessiers,epaules,triceps,quadriceps	autre	c
sw-aspiration-abdominale	Aspiration abdominale	Abdominal Vacuum	abdos		poids_corps	T
sw-crunch-abdominal-assis-a-la-cable	Crunch assis à la poulie	Seated Ab Cable Crunch	abdos		poulie	
sw-elevation-des-jambes-suspendues-avec-poids	Élévation des jambes suspendues avec poids	Weighted Hanging Leg Raise	abdos		haltere	
sw-crunchs-abdominaux-ponderes	Crunch abdominal lesté	Weighted Ab Crunches	abdos		haltere	
sw-coudes-opposes-au-genou	Coudes opposés au genou	Opposite side elbow to knee	abdos	fessiers,quadriceps	poids_corps	
sw-pallof-press-horizontal-a-la-poulie	Pallof press horizontal à la poulie	Cable Horizontal Pallof Press	abdos	adducteurs,pectoraux,epaules	poulie	
sw-rotation-avec-barre-en-t	Rotation landmine	Landmine Twist	abdos	avant_bras,epaules	barre	
sw-crunchs-velos-avec-elastique	Crunch vélo avec élastique	Band Bicycle Crunches	abdos	quadriceps	elastique	
sw-elevation-des-genoux-obliques-en-suspension	Élévation des genoux obliques en suspension	Hanging Oblique Knee Raise	abdos		poids_corps	
sw-taps-de-cheville	Taps de cheville	Ankle Taps	abdos		poids_corps	
e1213	Chat-vache	Cat Cow	dos	abdos	poids_corps	
e199	Crunch à la poulie à genoux	Kneeling Cable Abs Crunches	abdos		poulie	
sw-crunchs-sur-banc-decline	Crunch sur banc décliné	Decline Crunch	abdos		poids_corps	
sw-rotation-russe-avec-barre	Rotation du buste assis avec barre	Seated Barbell Twist	abdos		barre	
e1026	Élévations des genoux sur chaise romaine	Captains Chair Knee Raises	abdos		poids_corps	
e341	Pronation couchée avec haltères	Dumbbell Lying Pronation	avant_bras		haltere	
sw-curl-haltere-a-un-bras-en-prise-neutre	Flexion du poignet à un bras en prise neutre	One-Arm Neutral Wrist Dumbbell Curl	avant_bras		haltere	
sw-flexion-du-poignet-a-un-bras-avec-haltere	Flexion du poignet à un bras avec haltère	One-Arm Wrist Curl Dumbbell	avant_bras		haltere	
sw-curl-inverse-des-poignets-assis-avec-barre-ez	Curl inversé des poignets assis avec barre EZ	EZ-Bar Seated Reverse Wrist Curl	avant_bras		barre	
sw-supination-couchee-avec-halteres	Supination couchée avec haltères	One-Arm Dumbbell Supination	avant_bras		haltere	
sw-curl-poignet-debout-avec-barre	Curl poignet debout avec barre	Barbell Standing Wrist Curl	avant_bras		barre	
sw-flexion-des-poignets-debout-avec-halteres	Flexion des poignets debout avec haltères	Dumbbell Standing Wrist Curl	avant_bras		haltere	
sw-pompes-sur-les-poignets	Pompes sur les poignets	Wrist Push-Up	avant_bras		poids_corps	
sw-curl-des-poignets-debout-avec-barre	Flexion des poignets derrière le dos avec barre	Barbell Standing Back Wrist Curl	avant_bras		barre	
e1190	Rouleau pour poignets	Wrist Roller	avant_bras	biceps,pectoraux,epaules	autre	
sw-flexion-des-poignets-assis-avec-barre-ez	Flexion des poignets assis avec barre EZ	EZ-Bar Seated Wrist Curl	avant_bras		barre	
e67	Curl inversé des avant-bras avec barre	Barbell Reverse Grip Forearm Curl	avant_bras	biceps	barre	
sw-marche-du-fermier-unilaterale	Marche du fermier unilatérale	Unilateral Farmer Walk	avant_bras	abdos,mollets,quadriceps	kettlebell	
sw-curl-araignee-inverse-a-la-barre-ez	Curl araignée inversé à la barre EZ	EZ-Bar Reverse Spider Curl	avant_bras	biceps	barre	
sw-porte-de-fermier-avec-halteres	Marche du fermier avec haltères	Dumbbell Farmer Carry	avant_bras	abdos,mollets,quadriceps	haltere	
sw-curl-inverse-des-biceps-avec-barre-ez	Curl inversé à la barre EZ	EZ-Bar Reverse Grip Biceps Curl	avant_bras	biceps	barre	
e206	Flexion inversée des poignets debout avec haltères	Dumbbell Standing Reverse Wrist Curls	avant_bras		haltere	
e127	Suspension passive	Dead Hang	avant_bras	dos	poids_corps	T
e125	Flexion inversée des poignets avec barre	Barbell Reverse Wrist Curl	avant_bras		barre	
sw-curl-inverse-a-la-poulie	Curl inversé à la poulie	Reverse Grip Cable Curl	avant_bras	biceps	poulie	
sw-curl-inverse-des-biceps-avec-halteres	Curl inversé avec haltères	Dumbbell Reverse Curl	avant_bras	biceps	haltere	
e312	Flexion des poignets à la poulie	Cable Wrist Curl	avant_bras		poulie	
sw-flexion-des-poignets-a-la-poulie-assis	Flexion des poignets à la poulie assis	Seated Cable Wrist Curl	avant_bras		poulie	
sw-retractions-scapulaires-suspendues	Rétractions scapulaires suspendues	Hanging Scapular Retractions	dos	avant_bras	poids_corps	
e124	Flexion des poignets à la barre	Barbell Wrist Curl	avant_bras		barre	
sw-hand-gripper-poignee-de-musculation	Hand grip à la machine	Machine Hand Grip	avant_bras		machine	
sw-curl-inverse-du-poignet-avec-haltere-a-un-bras	Curl inversé du poignet avec haltère à un bras	One-Arm Dumbbell Reverse Wrist Curl	avant_bras		haltere	
sw-enroulement-de-poignet-debout-a-la-cable	Enroulement de poignet debout au câble	Cable Standing Wrist Roll	avant_bras	biceps,epaules	poulie	
sw-machine-de-flexion-des-poignets	Machine de flexion des poignets	Wrist Curl on Machine	avant_bras		machine	
sw-band-biceps-curl	Curl biceps avec élastique	Band Biceps Curl	biceps	avant_bras	elastique	
e170	Curl Zottman	Zottman Curl	biceps	avant_bras	haltere	
e323	Curl à prise serrée avec barre EZ	Close-grip EZ Bar Curl	biceps		barre	
sw-curl-bayesien-a-la-poulie	Curl bayésien à la poulie	Bayesian Cable Curl	biceps		poulie	
sw-curl-biceps-a-la-barre-avec-cable	Curl biceps à la barre avec câble	Bar Cable Biceps Curl	biceps		poulie	
sw-curl-araignee-avec-halteres	Curl araignée avec haltères	Dumbbell Spider Curl	biceps	avant_bras	haltere	
sw-curl-assis-avec-halteres	Curl assis avec haltères	Seated Dumbbell Curl	biceps	avant_bras	haltere	
sw-curl-marteau-araignee	Curl marteau araignée	Spider Hammer Curl	biceps	avant_bras	haltere	
sw-muscle-up-aux-anneaux	Muscle-up aux anneaux	Ring Muscle Up	dos	abdos,biceps,avant_bras,pectoraux,epaules,triceps	autre	c
sw-curl-avec-haltere-unique	Curl avec haltère unique	Single Dumbbell Curl	biceps		haltere	
sw-curl-au-pupitre-a-un-bras-a-la-machine	Curl au pupitre à un bras à la machine	One-Arm Machine Preacher Curl	biceps	avant_bras	machine	
sw-curl-au-pupitre-avec-barre-ez	Curl au pupitre avec barre EZ	EZ-Bar Preacher Curl	biceps	avant_bras	barre	
sw-curl-des-biceps-a-la-poulie-en-position-allongee	Curl des biceps à la poulie en position allongée	Lying Cable Biceps Curl	biceps	avant_bras	poulie	
sw-curl-au-pupitre-avec-halteres	Curl au pupitre avec haltères	Double Dumbbell Preacher Curl	biceps	avant_bras	haltere	
sw-curl-marteau-incline-avec-halteres	Curl marteau incliné avec haltères	Dumbbell Incline Hammer Curl	biceps	avant_bras	haltere	
sw-curl-a-genoux-avec-cable	Curl accroupi à la poulie	Cable Squatting Curl	biceps		poulie	
sw-curl-biceps-unilateral-a-la-cable	Curl biceps unilatéral au câble	One-Arm Cable Biceps Curl	biceps	avant_bras,triceps	poulie	
sw-curl-biceps-avec-trx	Curl biceps avec TRX	TRX Biceps Curl	biceps	avant_bras	autre	c
e56	Curl biceps à la barre EZ	EZ-Bar Biceps Curl	biceps	avant_bras	barre	
sw-curl-marteau-avec-bande	Curl marteau avec bande	Band Hammer Curl	biceps	avant_bras	elastique	
sw-curl-incline-avec-barre-en-pronation	Curl incliné avec barre en pronation	Barbell Prone Incline Curl	biceps		barre	
sw-curl-biceps-avec-halteres-et-support-de-bras	Curl biceps avec haltères et support de bras	Arm Blaster Biceps Dumbbell Curl	biceps	avant_bras	haltere	
e58	Curl prise marteau	Dumbbell Hammer Curl	biceps	avant_bras	haltere	
sw-curl-a-la-barre	Curl à la barre	Barbell Biceps Curl	biceps	avant_bras	barre	
sw-curl-biceps-assis-avec-cable	Curl biceps assis avec câble	Bayesian Cable Curl Seated	biceps	avant_bras	poulie	
sw-curl-marteau-assis	Curl marteau assis	Seated Hammer Curl	biceps	avant_bras	haltere	
sw-curl-marteau-sur-pupitre-avec-un-bras	Curl marteau sur pupitre avec un bras	One-Arm Preacher Hammer Curl	biceps	avant_bras	haltere	
sw-traction-avec-charge	Traction en supination lestée	Weighted Chin Up	dos	biceps,epaules,triceps	poids_corps	C
e215	Corde ondulatoire	Battle Ropes	cardio		autre	cT
sw-curl-debout-a-la-barre-avec-prise-large	Curl debout à la barre avec prise large	Wide Grip Standing Barbell Curl	biceps		barre	
sw-curl-en-traction-avec-halteres	Curl en drag avec haltères	Dumbbell Drag Curl	biceps		haltere	
e338	Curl biceps avec haltères	Dumbbell Biceps Curl	biceps	avant_bras	haltere	
e247	Curl alterné incliné avec haltères en supination	Dumbbell Incline Alternate Supinated Curl	biceps	avant_bras	haltere	
sw-curl-biceps-a-la-machine	Curl biceps à la machine	Machine Biceps Curl	biceps		machine	
sw-curl-heracles	Curl Héraclès	Hercules Curl	biceps		poulie	
e61	Curl au pupitre avec barre	Barbell Preacher Curl	biceps		barre	
sw-curl-araignee-avec-barre-ez	Curl araignée avec barre EZ	EZ-Bar Spider Curl	biceps	avant_bras	barre	
e173	Curl incliné à la poulie	Incline Cable Curl	biceps		poulie	
e328	Curl marteau croisé avec haltères	Dumbbell Cross Body Hammer Curl	biceps	avant_bras	haltere	
sw-curl-biceps-prise-serree	Curl biceps prise serrée	Close Grip Biceps Curl	biceps	avant_bras	barre	
sw-one-arm-hammer-cable-curl-flexion-du-bras-a-la-corde-en-prise-marteau	Curl marteau à un bras à la poulie	One-Arm Hammer Cable Curl	biceps	avant_bras	poulie	
e172	Curl en drag avec barre	Barbell Drag Curl	biceps	avant_bras	barre	
sw-curl-marteau-de-concentration	Curl marteau de concentration	Concentration Hammer Curl	biceps	avant_bras	haltere	
sw-curl-biceps-avec-kettlebell	Curl biceps avec kettlebell	Kettlebell Biceps Curl	biceps	avant_bras	kettlebell	
sw-curl-marteau-au-pupitre	Curl marteau au pupitre	Preacher Hammer Curl	biceps	avant_bras	haltere	
e60	Curl concentré	Dumbbell Concentration Curl	biceps		haltere	
e245	Curl marteau alterné avec haltères	Alternate Dumbbell Hammer Curl	biceps	avant_bras	haltere	
sw-curl-incline-assis-pour-biceps	Curl incliné assis pour biceps	Seated Incline Biceps Curl	biceps		haltere	
sw-curl-au-pupitre-avec-haltere-a-un-bras	Curl au pupitre avec haltère à un bras	One-Arm Dumbbell Preacher Curl	biceps	avant_bras	haltere	
sw-curl-marteau-alterne-assis-avec-halteres	Curl marteau alterné assis avec haltères	Dumbbell Seated Alternate Hammer Curl	biceps	avant_bras	haltere	
sw-curl-mural-avec-barre	Curl mural avec barre	Barbell Wall Curl	biceps	avant_bras	barre	
e295	Curl marteau à la corde	Rope Cable Hammer Curl	biceps	avant_bras	poulie	
e417	Curl au pupitre à la machine	Machine Preacher Curl	biceps	avant_bras	machine	
e303	Curl au pupitre avec câble	Cable Preacher Curl	biceps	avant_bras	poulie	
e336	Curl alterné des biceps	Alternate Biceps Curl	biceps		haltere	
sw-curl-biceps-a-la-barre-ez-sur-la-moitie-basse-du-mouvement	Curl biceps à la barre EZ sur la moitié basse du mouvement	EZ-Bar Bottom-Half Biceps Curl	biceps	avant_bras	barre	
sw-etirement-des-biceps-en-position-debout	Étirement des biceps en position debout	Standing Biceps Stretch	biceps	pectoraux,epaules	poids_corps	T
sw-tirage-vertical-a-un-bras	Tirage vertical à un bras	One-Arm Lat Pulldown	dos	epaules,triceps,biceps	poulie	
e20	Traction	Pull-Up	dos	biceps,avant_bras,epaules,triceps	poids_corps	
sw-traction-a-la-barre-fixe-avec-prise-neutre-et-charge-additionnelle	Traction à la barre fixe avec prise neutre et charge additionnelle	Neutral Grip Weighted Pull-Up	dos	biceps,avant_bras,epaules,triceps	poids_corps	C
e153	Tractions lestées	Weighted Pull-Up	dos	epaules,triceps,biceps	poids_corps	C
sw-rowing-unilateral-avec-haltere-en-appui-sur-scapula-en-flexion-du-tronc	Rowing scapulaire à un bras avec haltère	One-Arm Dumbbell Bent Over Scapula Row	trapezes		haltere	
sw-traction-en-prise-serree	Traction en prise serrée	Close Grip Pull Up	dos	biceps,avant_bras,epaules,triceps	poids_corps	
e24	Rowing barre buste penché	Barbell Bent Over Row	dos	avant_bras,epaules,triceps,biceps	barre	
sw-tirage-bas-a-un-bras-a-la-poulie	Tirage bas à un bras à la poulie	One-Arm Cable Low Row	dos	biceps	poulie	
e151	Rowing assis à la poulie prise large	Seated Cable Wide Grip Row	dos	avant_bras,epaules,biceps	poulie	
e27	Rowing assis à la poulie	Seated Cable Row	dos	biceps,avant_bras,epaules	poulie	
sw-tirage-a-la-corde-bras-tendus	Tirage à la corde bras tendus	Rope Straight-Arm Lat Pulldown	dos	epaules,triceps	poulie	
sw-tirage-a-la-cable-prise-large-derriere-la-nuque	Tirage au câble prise large derrière la nuque	Cable Wide Grip Behind Neck Pulldown	dos	biceps,avant_bras	poulie	
sw-traction-arriere-prise-large	Traction derrière la nuque prise large	Wide Grip Rear Pull-Up	dos	biceps,avant_bras,epaules,triceps	poids_corps	
e21	Traction en supination	Chin-Up	dos	biceps,avant_bras,epaules	poids_corps	
sw-tractions-prise-large	Tractions prise large	Pull-Up Wide Grip	dos	biceps,avant_bras,triceps	poids_corps	
sw-rangee-en-suspension	Rowing en suspension	Suspension Row	dos	biceps,avant_bras,epaules	autre	c
sw-rowing-barre-penche-depuis-pin	Rowing barre penché depuis pin	Barbell Bent Over Row From Pin	dos	biceps	barre	
sw-tirage-vertical-unilateral-a-la-poulie	Tirage vertical unilatéral bras tendu	One-Arm Straight-Arm Cable Lat Pulldown	dos	epaules,triceps	poulie	
sw-haussements-d-x27-epaules-kelso-avec-halteres	Haussements d'épaules Kelso avec haltères	Dumbbell Kelso Shrugs	trapezes		haltere	
sw-tirage-a-un-bras-sur-machine-avec-support-pour-la-poitrine	Tirage à un bras sur machine avec support pour la poitrine	One-Arm Chest Supported Row Machine	dos	biceps	machine	
e22	Tirage vertical à la poulie avec prise neutre large	Cable Wide Neutral Grip Lat Pulldown	dos	biceps,avant_bras,epaules	poulie	
sw-rowing-assis-a-un-bras-avec-poulie-basse	Rowing assis à un bras avec poulie basse	One-Arm Low Cable Seated Row	dos	biceps,epaules	poulie	
sw-traction-en-levier-avant	Traction en levier avant	Front Lever Pull-Up	dos	abdos,biceps,avant_bras,quadriceps,epaules,triceps	poids_corps	
e1239	Étirement latéral du cou	Neck Side Stretch	trapezes		poids_corps	T
sw-tirage-vertical-a-la-poulie	Tirage vertical à la poulie	Cable Lat Pulldown	dos	biceps,avant_bras	poulie	
sw-rowing-penche-avec-kettlebell	Rowing penché avec kettlebell	Bent Over Kettlebell Row	dos	biceps,avant_bras,epaules,triceps	kettlebell	
e130	Haussements d'épaules à la machine	Machine Shrugs	trapezes		machine	
sw-rowing-a-prise-large-sur-banc-incline	Rowing poitrine appuyée à prise large	Wide Grip Chest Supported Row	dos	epaules,biceps	machine	
sw-rowing-gorilla	Rowing gorilla	Gorilla Row	dos	biceps,avant_bras,epaules	kettlebell	
sw-tirage-lateral-avec-bande-en-position-penchee	Tirage vertical penché avec élastique	Band Bent Over Lat Pulldown	dos	epaules,biceps	elastique	
sw-rangee-inversee-en-suspension	Rowing inversé en suspension	Suspension Inverted Row	dos	epaules,biceps	autre	c
sw-rameur-a-la-barre-en-t-penche	Rowing barre en T buste penché	T-Bar Bent Over Row	dos	biceps,avant_bras,epaules	barre	
sw-rowing-large-incline-avec-halteres	Rowing large incliné avec haltères	Incline Bench Dumbbell Wide Row	dos	epaules,biceps	haltere	
e262	Haussement d'épaules avec barre derrière le dos	Barbell Shrug Behind The Back	trapezes	avant_bras,dos	barre	
e275	Rowing unilatéral avec haltère	Dumbbell Bent Over Row	dos	avant_bras,epaules,triceps,biceps	haltere	
sw-pull-over-a-la-machine	Pull-over à la machine	Machine Pullover	dos	pectoraux,epaules,triceps	machine	
sw-rowing-t-bar-avec-appui-poitrine	Rowing barre en T poitrine appuyée	Chest Supported T-Bar Row	dos	epaules,biceps	barre	
sw-rowing-halteres-sur-banc-incline	Rowing seal avec haltères	Dumbbell Seal Row	dos	epaules,biceps	haltere	
sw-haussements-d-x27-epaules-avec-halteres	Haussements d'épaules avec haltères	Dumbbell Shoulder Shrugs	trapezes		haltere	
sw-haussements-d-x27-epaules-avec-halteres-en-position-assise	Haussements d'épaules avec haltères en position assise	Seated Dumbbell Shrugs	trapezes		haltere	
sw-etirement-lateral-debout	Étirement latéral debout	Standing Side Lat Stretch	dos	abdos	poids_corps	T
sw-tirage-circulaire	Tirage circulaire	Pull Around	dos		poids_corps	
sw-rameur-kayak-thibaudeau-a-cable	Rowing kayak Thibaudeau à la poulie	Cable Thibaudeau Kayak Row	dos	abdos,pectoraux,epaules,triceps	poulie	
sw-rowing-a-un-bras-avec-barre-fixee-au-sol-en-position-penchee	Rowing landmine à un bras, buste penché	One-Arm Landmine Bent Over Row	dos	avant_bras,epaules,biceps	barre	
sw-tirage-a-la-poulie-unilateral-en-demi-genou	Tirage à la poulie unilatéral en demi-genou	One-Arm Cable Half-Kneeling Lat Pulldown	dos	avant_bras,epaules,biceps	poulie	
sw-tirage-vertical-a-un-bras-avec-bande-elastique	Tirage vertical à un bras avec bande élastique	One-Arm Band Kneeling Lat Pulldown	dos	epaules,biceps	elastique	
sw-traction-australienne-prise-supination	Traction australienne prise supination	Australian Pull-Up Underhand Grip	dos	biceps,avant_bras,epaules	poids_corps	
sw-tirage-bas-avec-levier	Tirage bas avec levier	Lever Low Row	dos	biceps,epaules	machine	
sw-traction-en-prise-neutre	Traction en prise neutre	Neutral-Grip Pull-Up	dos	biceps,avant_bras	poids_corps	
sw-nageur-en-decubitus-ventral	Nageur en décubitus ventral	Prone Swimmer	dos	epaules	poids_corps	
sw-haussement-d-x27-epaules-a-la-smith-machine	Haussement d'épaules à la Smith machine	Smith Shoulder Shrug	trapezes		machine	
sw-haussements-d-x27-epaules-en-dips	Haussements d'épaules en dips	Dip Shrugs	trapezes		poids_corps	
e159	Rowing poitrine appuyée à la machine	Chest Supported Machine Row	dos	biceps,avant_bras,epaules	machine	
sw-tirage-a-la-bande-derriere-la-nuque	Tirage à la bande derrière la nuque	Band Pulldown Behind Neck	dos	biceps	elastique	
sw-traction-aux-anneaux	Traction aux anneaux	Rings Pull-Up	dos	abdos,biceps,avant_bras,epaules,triceps	autre	c
e131	Rameur	Rowing Machine	cardio		machine	cT
e150	Rowing seal avec barre	Seal Row	dos	biceps,avant_bras,epaules	barre	
sw-rangee-alternee-en-position-de-planche	Rowing renégat alterné avec haltères	Alternate Renegade Row	dos	abdos,biceps,avant_bras,pectoraux,fessiers,quadriceps,epaules	haltere	
sw-tirage-haut-unilateral-a-la-cable	Tirage haut unilatéral au câble	One-Arm High Row Cable	dos	biceps	poulie	
sw-flexion-du-cou	Flexion du cou	Neck Curl	trapezes		poids_corps	
e37	Rowing Yates	Yates Row	dos	epaules,biceps	barre	
sw-ergometre-de-ski	Ergomètre de ski	Ski Ergometer	cardio		machine	cT
sw-rowing-incline-avec-halteres-prise-neutre	Rowing incliné avec haltères prise neutre	Dumbbell Neutral Grip Incline Bench Row	dos	epaules,biceps	haltere	
e23	Tirage vertical à la poulie avec prise serrée	Cable Close Grip Lat Pulldown	dos	biceps,avant_bras	poulie	
sw-haussement-d-x27-epaules-avec-barre	Haussement d'épaules avec barre	Barbell Shoulder Shrug	trapezes		barre	
sw-drapeau	Drapeau	Flag	dos	abdos,adducteurs,biceps,avant_bras,pectoraux,fessiers,quadriceps,epaules,triceps	poids_corps	T
sw-rowing-a-la-barre-en-pronation-inversee-penche-en-avant	Rowing barre buste penché prise supination	Barbell Reverse Grip Bent Over Row	dos	biceps,epaules,triceps	barre	
e1266	Tirage vertical à la machine	Lat Pulldown Machine	dos	biceps,avant_bras,epaules,triceps	machine	
sw-tirage-large-avec-bande-ancree-en-hauteur	Tirage large avec bande ancrée en hauteur	Band High Anchor Wide Row	dos	epaules,biceps	elastique	
sw-tirage-a-la-poulie-haute-prise-inversee	Tirage à la poulie haute prise inversée	Cable Reverse Grip Pulldown	dos	biceps,avant_bras,epaules	poulie	
sw-rowing-incline-avec-barre-poitrine-soutenue	Rowing poitrine appuyée à la barre	Incline Chest Supported Barbell Row	dos	avant_bras,epaules,triceps,biceps	barre	
sw-rameur-renegat-avec-kettlebell	Rowing renégat avec kettlebells	Kettlebell Renegade Row	dos	abdos,pectoraux,fessiers,triceps,biceps	kettlebell	
e154	Tractions assistées	Assisted Pull-Up	dos	biceps,avant_bras	machine	
e258	Rowing barre arrière épaules	Barbell Rear Delt Row	epaules	biceps,dos	barre	
sw-tirage-assis-a-la-poulie-avec-prise-neutre	Rowing assis à la poulie prise neutre	Cable Seated Row Neutral Grip	dos	avant_bras,epaules,biceps	poulie	
sw-tirage-haut-a-la-machine	Tirage haut à la machine	Lever High Row	dos	epaules,biceps	machine	
sw-haussements-d-x27-epaules-avec-barre-hexagonale	Haussements d'épaules avec barre hexagonale	Trap Bar Shrugs	trapezes		barre	
e155	Traction australienne	Inverted Row	dos	biceps,avant_bras,epaules	poids_corps	
e149	Rowing Pendlay	Pendlay Row	dos	biceps,avant_bras,epaules	barre	
sw-extension-dorsale-sur-machine	Extension dorsale sur machine	Lever Back Extension	lombaires	fessiers	machine	
sw-pull-over-avec-halteres-et-jambes-elevees	Pull-over avec haltères et jambes élevées	Dumbbell Pullover with Legs Raised	dos	pectoraux,triceps	haltere	
sw-tirage-assis-a-la-poulie-avec-prise-supine	Rowing assis à la poulie prise supination	Cable Seated Supine Grip Row	dos	biceps,avant_bras,epaules	poulie	
sw-tirage-vertical-bras-tendus	Tirage vertical bras tendus	Straight-Arm Lat Pulldown	dos	epaules,triceps	poulie	
sw-tirage-vertical-a-la-poulie-prise-neutre	Tirage vertical à la poulie prise neutre	Cable Neutral Grip Lat Pulldown	dos	biceps,avant_bras,epaules,triceps	poulie	
sw-tirage-vertical-a-genoux-a-la-poulie	Tirage vertical à genoux à la poulie	Kneeling Cable Lat Pulldown	dos	avant_bras,biceps	poulie	
sw-traction-australienne-a-prise-etroite-avec-anneaux	Traction australienne à prise étroite avec anneaux	Narrow Grip Australian Pull-Up With Rings	dos	biceps,epaules	autre	c
sw-rameur-a-prise-serree-avec-barre-au-sol	Rowing landmine prise serrée	Close Grip Landmine Row	dos	biceps	barre	
e1005	Planche arrière	Back Lever	dos	abdos,ischios,pectoraux,fessiers,epaules	poids_corps	T
sw-tirage-assis-a-un-bras	Rowing assis à un bras à la machine	One-Arm Seated Row	dos	epaules,biceps	machine	
e311	Haussement d'épaules à la poulie	Cable Shrug	trapezes		poulie	
sw-rowing-barre-incline-prise-large	Rowing barre incliné prise large	Barbell Incline Wide Grip Row	dos	epaules,biceps	barre	
sw-traction-assistee-par-bande-elastique	Traction assistée par bande élastique	Band Assisted Pull Up	dos	biceps,avant_bras	elastique	
sw-haussement-d-x27-epaules-inverse	Haussement d'épaules inversé	Inverted Shrug	trapezes		poids_corps	
e9	Pull-over avec haltère	Dumbbell Pullover	dos	pectoraux,triceps	haltere	
sw-rameur-assis-a-la-poulie-en-flexion	Rowing assis à la poulie en flexion	Seated Cable Flexion Row	dos	biceps,avant_bras,epaules	poulie	
sw-elevations-laterales-incline-avec-support-pour-la-poitrine-et-halteres	Élévations latérales incliné avec support pour la poitrine et haltères	Dumbbell Incline Chest Supported Lateral Raises	epaules	dos	haltere	
e1074	Lever avant	Front Lever	dos	abdos,biceps,quadriceps,epaules	poids_corps	T
sw-tirage-haut-a-un-bras-avec-levier	Tirage haut à un bras avec levier	One-Arm Lever High Row	dos	epaules,biceps	machine	
e160	Tractions négatives	Negative Pull-Up	dos	biceps,epaules	poids_corps	
sw-rowing-penche-a-la-barre-guidee	Rowing penché à la Smith machine	Smith Machine Bent Over Row	dos	biceps,avant_bras,epaules	machine	
sw-rowing-buste-penche-avec-halteres	Rowing buste penché avec haltères	Double Dumbbell Bent Over Row	dos	biceps,avant_bras	haltere	
e162	Développé épaules derrière la nuque avec barre	Barbell Behind Neck Shoulder Press	epaules	triceps	barre	
sw-developpe-pousse-avec-halteres	Développé poussé avec haltères	Dumbbell Push Press	epaules	abdos,fessiers,quadriceps,triceps	haltere	
sw-developpe-epaules-avec-bande-elastique	Développé épaules avec bande élastique	Band Shoulder Press	epaules	triceps	elastique	
sw-elevations-frontales-avec-rotation	Élévations frontales avec rotation	Plate Front Raise Drive	epaules		autre	
sw-cercles-d-x27-epaules	Cercles d'épaules	Arm Circles	epaules		poids_corps	
e44	Élévation frontale debout avec haltères	Dumbbell Front Raise	epaules	pectoraux	haltere	
sw-elevation-frontale-a-la-poulie	Élévation frontale à la poulie	Cable Front Raise	epaules	pectoraux	poulie	
sw-elevation-laterale-a-un-bras-avec-cable	Élévation latérale à un bras avec câble	One-Arm Cable Lateral Raise	epaules		poulie	
sw-elevation-laterale-assise-avec-halteres	Élévation latérale assise avec haltères	Seated Dumbbell Lateral Raise	epaules		haltere	
e1129	Développé poussé avec barre	Barbell Push Press	epaules	abdos,pectoraux,mollets,fessiers,triceps,quadriceps	barre	
sw-planche-ecartee	Planche écartée	Straddle Planche	epaules	abdos,ischios,biceps,avant_bras,pectoraux,fessiers,triceps,dos	poids_corps	T
sw-press-cubain-assis	Développé cubain assis	Seated Cuban Press	epaules	trapezes,triceps	haltere	
sw-developpe-epaules-a-un-bras-avec-haltere	Développé épaules à un bras avec haltère	One-Arm Shoulder Press Dumbbell	epaules	triceps	haltere	
sw-rotation-externe-en-decubitus-lateral	Rotation externe en décubitus latéral	Side Lying External Rotation	epaules		haltere	
sw-elevation-frontale-a-la-corde-avec-un-bras	Élévation frontale à un bras à la poulie	One-Arm Cable Front Raise	epaules		poulie	
e163	Oiseau penché avec haltères	Bent Over Dumbbell Lateral Raise	epaules	dos	haltere	
e39	Développé militaire	Barbell Overhead Press	epaules	pectoraux,triceps	barre	
sw-presse-epaules-assis-prise-marteau-a-levier	Presse épaules assis prise marteau à levier	Lever Seated Hammer Grip Shoulder Press	epaules	triceps	machine	
sw-pompe-en-pike-entre-bancs	Pompe en pike entre bancs	Pike Push-Up Between Benches	epaules	pectoraux,triceps	poids_corps	
e49	Rowing menton à la poulie	Cable Upright Row	epaules	trapezes	poulie	
sw-elevation-laterale-a-frontale	Élévation latérale à frontale	Lateral to Front Raise	epaules		haltere	
sw-elevation-en-t-incline-avec-halteres	Élévation en T incliné avec haltères	Dumbbell Incline T Raise	epaules	dos	haltere	
sw-tirage-visage-a-la-poulie-en-supination	Face pull à la poulie en supination	Cable Supinated Face Pull	epaules	dos,biceps	poulie	
sw-rotation-cubaine-avec-halteres	Rotation cubaine avec haltères	Dumbbell Cuban Rotation	epaules	dos	haltere	
sw-tirage-visage-assis	Face pull assis	Seated Face Pull	epaules	dos	poulie	
sw-rotation-autour-de-la-tete-avec-kettlebell	Rotation autour de la tête avec kettlebell	Kettlebell Around the Head Rotation	epaules	trapezes,pectoraux	kettlebell	
sw-developpe-epaules-debout-avec-halteres	Développé épaules debout avec haltères	Standing Dumbbell Shoulder Press	epaules	triceps	haltere	
sw-tirage-visage-couche-a-la-poulie	Face pull couché à la poulie	Lying Cable Face Pull	epaules	dos	poulie	
sw-planche-complete	Planche complète	Full Planche	epaules	abdos,dos,ischios,biceps,avant_bras,pectoraux,fessiers,triceps	poids_corps	T
e1104	Slam avec médecine-ball	Medicine Ball Slam	abdos	dos,epaules	autre	
sw-pompe-en-pike-entre-des-chaises	Pompe en pike entre des chaises	Pike Push-Up Between Chairs	epaules	pectoraux,triceps	poids_corps	
e33	Face pull à la poulie	Cable Face Pull	epaules	dos	poulie	
sw-tirage-vertical-a-la-barre-avec-prise-large	Rowing menton à la barre prise large	Barbell Wide Grip Upright Row	epaules		barre	
e40	Développé épaules avec haltères	Seated Dumbbell Shoulder Press	epaules	triceps	haltere	
sw-butterfly-inverse	Butterfly inversé	Machine Reverse Flyes	epaules	dos	machine	
sw-developpe-epaules-a-un-bras-avec-landmine-en-position-debout	Développé épaules à un bras avec landmine en position debout	One-Arm Landmine Standing Shoulder Press	epaules	pectoraux,triceps	barre	
sw-developpe-epaules-avec-halteres-en-position-demi-genouillee	Développé épaules avec haltères en position demi-genouillée	Dumbbell Half Kneeling Shoulder Press	epaules	triceps	haltere	
sw-rowing-vertical-a-la-barre-avec-prise-serree	Rowing menton à la barre prise serrée	Barbell Narrow Grip Upright Row	epaules		barre	
e47	Presse à épaules à la machine	Machine Shoulder Press	epaules	pectoraux,triceps	machine	
sw-passage-de-bande-au-dessus-des-epaules	Passage de bande au-dessus des épaules	Band Pass Through Shoulders	epaules	pectoraux	elastique	
sw-coup-de-hache-avec-charge	Coup de hache avec charge	Weighted Woodchopper	abdos	epaules	haltere	
e394	Rowing menton avec haltères	Dumbbell Upright Row	epaules	trapezes	haltere	
sw-elevation-laterale-arriere-avec-halteres-allonge	Élévation arrière croisée à la poulie, allongé	Lying Cross Lateral Cable Fly	epaules		poulie	
sw-gainage-frontal-statique	Maintien frontal statique avec disque	Static Front Hold	epaules	pectoraux,triceps	autre	T
sw-epaule-jete-avec-kettlebell	Épaulé-jeté avec kettlebell	Kettlebell Clean and Jerk	quadriceps	abdos,dos,ischios,biceps,avant_bras,pectoraux,mollets,fessiers,epaules	kettlebell	
sw-dumbbell-alternate-hammer-front-raise-elevation-frontale-alternee-avec-halteres-en-prise-marteau	Élévation frontale alternée avec haltères en prise marteau	Dumbbell Alternate Hammer Front Raise	epaules	pectoraux	haltere	
sw-rotation-externe-de-l-x27-epaule-en-position-assise	Rotation externe de l'épaule en position assise	Seated Shoulder External Rotation	epaules		haltere	
e1267	Rotation interne à 90° à la poulie	Cable 90° Internal Rotation	epaules	pectoraux,dos	poulie	
e1268	Rotation externe à 90° à la poulie	Cable 90° External Rotation	epaules		poulie	
e1269	Rotation externe à la poulie, coude au corps	Cable Standing External Rotation	epaules		poulie	
sw-conducteur-de-volant-avec-disque	Conducteur de volant avec disque	Plate Bus Driver	epaules		autre	
e53	Pompe en pike	Pike Push-Up	epaules	pectoraux,triceps	poids_corps	
sw-tirage-facial-aux-anneaux	Face pull aux anneaux	Ring Face Pull	epaules	dos	autre	c
sw-developpe-derriere-la-nuque-a-la-machine-smith-en-position-assise	Développé derrière la nuque assis à la Smith machine	Smith Seated Behind Neck Press	epaules	pectoraux,triceps	machine	
sw-elevation-de-powell-inclinee	Élévation de Powell inclinée	Incline Powell Raise	epaules	dos	haltere	
sw-presse-cubaine-debout	Développé cubain debout	Standing Cuban Press	epaules	trapezes,biceps,avant_bras,triceps	haltere	
sw-rowing-menton-a-la-barre-prise-largeur-d-epaules	Rowing menton à la barre prise largeur d'épaules	Barbell Shoulder Grip Upright Row	epaules	biceps,avant_bras	barre	
sw-elevation-posterieure-a-un-bras	Élévation postérieure à un bras	One-Arm Rear Delt Fly	epaules	trapezes	machine	
e304	Oiseau à la poulie	Cable Rear Delt Fly	epaules	dos	poulie	
sw-tirage-haut-assis-penche-avec-halteres	Tirage haut assis penché avec haltères	Dumbbell Seated Bent Over High Row	epaules	dos	haltere	
sw-elevation-laterale-penchee-a-un-bras-avec-cable	Élévation latérale penchée à un bras avec câble	One-Arm Cable Bent Over Lateral Raise	epaules	dos	poulie	
e45	Élévation frontale avec barre	Barbell Front Raise	epaules		barre	
e41	Presse Arnold assise avec haltères	Seated Arnold Dumbbell Press	epaules	triceps	haltere	
sw-elevation-laterale-avec-bande	Élévation latérale avec bande	Band Lateral Raise	epaules		elastique	
sw-developpe-alterne-debout-avec-halteres	Développé alterné debout avec haltères	Dumbbell Standing Alternate Press	epaules	triceps	haltere	
e165	Élévation latérale avec barre à pivot	Landmine Lateral Raise	epaules	dos,pectoraux	barre	
sw-tirage-visage-avec-bande-elastique	Face pull avec élastique	Banded Face Pull	epaules	trapezes	elastique	
e52	Pompe en équilibre sur les mains	Handstand Push-Up	epaules	abdos,dos,pectoraux,triceps	poids_corps	
sw-elevation-laterale-inversee-avec-halteres-en-position-penchee	Oiseau alterné avec haltères	Alternate Bent Over Dumbbell Reverse Fly	epaules	trapezes	haltere	
sw-elevation-laterale-avec-haltere-a-un-bras-en-appui-penche	Élévation latérale avec haltère à un bras en appui penché	One-Arm Dumbbell Supported Bent Over Lateral Raise	epaules	dos	haltere	
sw-elevation-en-y-sur-banc-incline-avec-support-dorsal	Élévation en Y sur banc incliné avec support dorsal	Cable Incline Y Raise Back Supported	epaules	dos	poulie	
sw-elevation-frontale-avec-disque	Élévation frontale avec disque	Plate Front Raise	epaules		autre	
sw-elevation-laterale-inclinee-avec-haltere-a-un-bras	Élévation latérale inclinée avec haltère à un bras	One-Arm Dumbbell Incline Lateral Raise	epaules		haltere	
e43	Élévation latérale à la poulie	Cable Lateral Raise	epaules		poulie	
sw-elevation-en-y-pour-trapezes	Élévation en Y pour trapèzes	Trap Y Raise	trapezes	epaules,dos	haltere	
e404	Rowing menton avec bande élastique	Band Upright Row	epaules		elastique	
e42	Élévation latérale avec haltères	Dumbbell Lateral Raise	epaules		haltere	
sw-elevations-laterales-avec-halteres	Élévation latérale Lu	Lu Raises	epaules	trapezes	haltere	
sw-elevation-laterale-poliquin-avec-halteres	Élévation latérale Poliquin avec haltères	Dumbbell Poliquin Lateral Raise	epaules	biceps,avant_bras,triceps	haltere	
sw-elevation-laterale-arriere-assise-a-la-cable	Élévation latérale arrière assise au câble	Cable Seated Rear Lateral Raise	epaules	dos	poulie	
sw-elevation-laterale-inclinee-a-la-poulie	Élévation latérale inclinée à la poulie	Lean-Away Cable Lateral Raise	epaules	pectoraux	poulie	
e1066	Arraché avec haltère	Dumbbell Snatch	dos	abdos,adducteurs,ischios,avant_bras,pectoraux,mollets,fessiers,quadriceps,epaules	haltere	
e391	Rowing menton à la Smith machine	Smith Machine Upright Row	epaules	avant_bras	machine	
sw-elevation-laterale-a-un-bras-avec-haltere	Élévation latérale à un bras avec haltère	One-Arm Dumbbell Lateral Raise	epaules	trapezes,avant_bras	haltere	
sw-driver-debout-avec-halteres	Driver debout avec haltères	Dumbbell Standing Driver	epaules		haltere	
sw-developpe-avec-kettlebell-a-un-bras-au-dessus-de-la-tete	Développé avec kettlebell à un bras au-dessus de la tête	One-Arm Kettlebell Overhead Press	epaules	triceps	kettlebell	
e140	Relevé turc	Turkish Get Up	abdos	adducteurs,trapezes,ischios,avant_bras,pectoraux,fessiers,epaules,triceps,quadriceps	kettlebell	
sw-developpe-epaules-assis-prise-neutre	Développé épaules assis prise neutre	Seated Shoulder Press Neutral Grip	epaules	triceps	haltere	
e148	Développé landmine à un bras à genoux	Landmine Press	epaules	pectoraux,triceps	barre	
sw-elevation-frontale-alternee-avec-halteres	Élévation frontale alternée avec haltères	Dumbbell Alternate Front Raise	epaules		haltere	
sw-elevation-de-powell	Élévation de Powell	Powell Raise	epaules	dos	haltere	
sw-elevation-arriere-des-deltoides-a-un-bras-avec-cable	Élévation arrière des deltoïdes à un bras avec câble	One-Arm Cable Rear Delt Fly	epaules	trapezes	poulie	
sw-pompe-en-pike-sur-banc	Pompe en pike sur banc	Pike Push-Up On Bench	epaules	pectoraux,triceps	poids_corps	
sw-etirement-du-deltoide-posterieur	Étirement du deltoïde postérieur	Rear Deltoid Stretch	epaules		poids_corps	T
e51	Élévation latérale à la machine	Machine Lateral Raise	epaules		machine	
sw-rowing-arriere-avec-halteres-pour-deltoides-posterieurs	Rowing arrière d'épaule avec haltère	Dumbbell Rear Delt Row	epaules	trapezes	haltere	
sw-developpe-epaules-assis-a-la-smith-machine	Développé épaules assis à la Smith machine	Smith Shoulder Press	epaules	pectoraux,triceps	machine	
e1099	Moulinet avec kettlebell	Kettlebell Windmill	abdos	ischios,lombaires,fessiers,triceps,epaules	kettlebell	
sw-elevation-en-y-a-la-poulie	Élévation en Y à la poulie	Cable Y Raise	epaules	dos	poulie	
sw-developpe-epaules-tsunami	Développé épaules tsunami	Tsunami Overhead Press	epaules	pectoraux,triceps	barre	
sw-posture-sur-la-tete-avec-appui-sirsasana	Posture sur la tête avec appui	Supported Headstand	epaules	abdos,adducteurs,dos,ischios,fessiers,quadriceps,triceps	poids_corps	T
sw-elevation-arriere-des-deltoides-avec-barre	Élévation arrière des deltoïdes avec barre	Barbell Rear Delt Raise	epaules	trapezes	barre	
sw-planche-avec-extension-bras-et-jambe-opposes	Planche avec extension bras et jambe opposés	Bird Dog Plank	abdos	ischios,pectoraux,fessiers,quadriceps,epaules,triceps,dos	poids_corps	
e261	Développé épaules assis avec barre	Seated Barbell Shoulder Press	epaules	abdos,pectoraux,triceps	barre	
sw-ange-mural	Ange mural	Wall Angel	epaules	trapezes,pectoraux	poids_corps	
sw-maintien-en-equilibre-sur-les-mains	Maintien en équilibre sur les mains	Handstand Hold	epaules	abdos,trapezes,biceps,fessiers,triceps	poids_corps	T
sw-releve-de-bassin-unilateral-avec-haltere	Hip thrust unilatéral avec haltère	Dumbbell Single Leg Hip Thrust	fessiers	abdos,ischios,lombaires,quadriceps	haltere	
sw-extension-de-jambe-avec-bande-elastique	Extension de hanche à quatre pattes avec élastique	Kneeling Resistance Band Glute Kickback	fessiers	ischios	elastique	
sw-fente-arriere-avec-halteres-sur-marche	Fente arrière avec haltères sur step	Dumbbell Reverse Lunge off Step	quadriceps	ischios,mollets,fessiers	haltere	
sw-abduction-de-la-hanche-a-la-poulie	Abduction de la hanche à la poulie	Cable Hip Abduction	fessiers		poulie	
e36	Good morning avec barre	Barbell Good Morning	ischios	lombaires,fessiers	barre	
sw-pont-fessier-avec-mini-bande	Pont fessier avec mini bande	Mini Band Glute Bridge	fessiers	ischios,quadriceps	elastique	
e1157	Good morning à la Smith machine	Smith Machine Good Morning	ischios	lombaires,fessiers	machine	
e1013	Abduction de la hanche avec bande en position assise	Seated Band Hip Abduction	fessiers		elastique	
sw-coup-de-pied-de-mule	Coup de pied de mule	Donkey Kick	fessiers		poids_corps	
sw-fente-avec-pied-avant-sureleve	Fente avec pied avant surélevé	Split Squat Front Foot Elevated	quadriceps	adducteurs,ischios,fessiers	barre	
sw-extension-de-la-hanche-a-la-machine-smith	Hip thrust à la Smith machine	Hip Thrust Smith Machine	fessiers	abdos,ischios,lombaires,quadriceps	machine	
e190	Soulevé de terre roumain sur une jambe	Single Leg Romanian Deadlift	ischios	abdos,avant_bras,lombaires,fessiers	haltere	
sw-extension-du-dos	Extension du dos	Weighted Back Extension	lombaires	fessiers,ischios	poids_corps	C
sw-etirement-en-position-assise-en-figure-4	Étirement en position assise en figure 4	Seated Figure 4 Stretch	fessiers		poids_corps	T
sw-extension-de-la-hanche-en-equilibre-avec-bande	Extension de la hanche en équilibre avec bande	Band Standing Balance Glute Kickback	fessiers		elastique	
sw-fente-arriere-avec-barre-sur-step	Fente arrière avec barre sur step	Barbell Rear Lunge On Step	quadriceps	fessiers	barre	
sw-etirement-en-figure-4-sur-chaise	Étirement en figure 4 sur chaise	Figure 4 Stretch on Chair	fessiers		poids_corps	T
e99	Hip thrust à la barre	Barbell Hip Thrust	fessiers	abdos,lombaires,quadriceps,ischios	barre	
sw-presse-a-cuisses-avec-ceinture	Soulevé de terre roumain à la machine à ceinture	Belt Squat Machine Romanian Deadlift with V-Grip	ischios	abdos,dos,fessiers,quadriceps,avant_bras	machine	
sw-planche-laterale-avec-abduction-de-la-hanche	Planche latérale avec abduction de la hanche	Side Plank Hip Abduction	fessiers	abdos	poids_corps	
e101	Pont fessier	Glute Bridge	fessiers	ischios,quadriceps	poids_corps	
sw-extension-de-la-hanche-a-la-poulie	Extension de la hanche à la poulie	Glute Cable Kickback	fessiers	ischios	poulie	
sw-pont-fessier-avec-poids	Pont fessier avec poids	Weighted Glute Bridge	fessiers	ischios,quadriceps	autre	
e1144	Abduction de hanche allongée sur le côté	Side Lying Hip Abduction	fessiers		poids_corps	
e255	Pont fessier avec barre	Barbell Glute Bridge	fessiers	quadriceps	barre	
sw-releve-de-bassin	Hip thrust au poids du corps	Hip Thrust	fessiers	abdos,ischios,lombaires,quadriceps	poids_corps	
e31	Soulevé de terre sumo	Sumo Deadlift	fessiers	abdos,dos,ischios,avant_bras,quadriceps,adducteurs	barre	
sw-posture-du-pigeon	Posture du pigeon	Pigeon Pose	fessiers	quadriceps	poids_corps	T
sw-roulement-des-fessiers	Roulement des fessiers	Glutes Roll	fessiers		autre	cT
e1015	Abduction de la hanche en position debout	Standing Hip Abduction	fessiers		elastique	
sw-fente-arriere-avec-halteres	Fente arrière avec haltères	Dumbbell Rear Lunge	quadriceps	fessiers	haltere	
e195	Tirage à la corde entre les jambes	Cable Pull Through	ischios	lombaires,fessiers	poulie	
sw-extension-des-hanches-a-la-machine	Extension de hanche à la machine	Glute Machine Kickback	fessiers		machine	
sw-pont-fessier-kas	Pont fessier KAS	KAS Glute Bridge	fessiers	ischios,quadriceps	poids_corps	
e105	Squat sumo avec haltères	Dumbbell Sumo Squat	quadriceps	abdos,adducteurs,dos,ischios,mollets,avant_bras,fessiers	haltere	
sw-pont-fessier-sur-banc	Pont fessier sur banc	Glute Bridge on Bench	fessiers	ischios,quadriceps	poids_corps	
sw-pont-fessier-unilateral-avec-charge	Pont fessier unilatéral avec charge	Single Leg Weighted Glute Bridge	fessiers	ischios,quadriceps	autre	
sw-charniere-de-hanche	Charnière de hanche	Hip Hinge	fessiers		poids_corps	
sw-extension-du-dos-avec-haltere	Extension du dos avec haltère	Back Extension With Dumbbell	lombaires	ischios,fessiers	haltere	
e30	Soulevé de terre roumain	Romanian Deadlift	ischios	abdos,dos,fessiers,quadriceps,avant_bras	barre	
sw-squat-gobelet-avec-kettlebell	Squat gobelet avec kettlebell	Kettlebell Goblet Squat	quadriceps	fessiers,ischios	kettlebell	
sw-abduction-de-la-hanche-assis	Abduction de la hanche assis	Seated Hip Abduction	fessiers		machine	
e104	Abduction de la hanche avec élastique	Band Hip Abduction	fessiers		elastique	
sw-hyperextension-inversee-avec-bande	Hyperextension inversée avec bande	Band Reverse Hyperextension	fessiers	ischios	elastique	
sw-marche-laterale-avec-bande	Marche latérale avec bande	Lateral Monster Walk	fessiers	adducteurs,quadriceps	elastique	
e193	Pont fessier grenouille	Frog Pump	fessiers	ischios,quadriceps	poids_corps	
sw-fente-bulgare	Fente bulgare	Bulgarian Squat	quadriceps	fessiers	poids_corps	
e192	Hip thrust à la machine	Machine Hip Thrust	fessiers	abdos,ischios,lombaires,quadriceps	machine	
sw-planche-laterale-avec-coquille	Planche latérale avec coquille	Side Plank Clamshell	fessiers	abdos,lombaires	poids_corps	
e1215	Posture de l'enfant	Child’s Pose	dos	lombaires,trapezes	poids_corps	T
sw-souleve-de-terre-a-partir-de-blocs	Soulevé de terre à partir de blocs	Deadlift from Blocks	ischios	abdos,adducteurs,dos,mollets,avant_bras,fessiers,epaules,quadriceps	barre	
sw-coquilles-avec-bande-elastique-en-position-allongee	Coquilles avec bande élastique en position allongée	Band Lying Clamshells	fessiers		elastique	
sw-souleve-de-terre-roumain-a-la-smith-machine	Soulevé de terre roumain à la Smith machine	Smith Machine Romanian Deadlift	ischios	abdos,lombaires,fessiers,avant_bras	machine	
e384	Good morning assis	Seated Good Morning	ischios	lombaires,fessiers	barre	
e225	Bird dog	Bird Dog	abdos	ischios,fessiers,epaules,triceps,dos	poids_corps	
e100	Hip thrust avec haltère	Dumbbell Hip Thrust	fessiers	abdos,ischios,lombaires,quadriceps	haltere	
e388	Pont fessier sur une jambe	Glute Bridge Single Leg	fessiers	ischios,quadriceps	poids_corps	
sw-curl-des-ischio-jambiers-en-glissement	Curl des ischio-jambiers en glissement	Sliding Leg Curl	ischios	abdos,mollets,lombaires,fessiers	autre	c
sw-etirement-de-la-demi-grenouille-en-mouvement	Étirement de la demi-grenouille en mouvement	Rocking Half Frog Stretch	adducteurs	ischios,fessiers,quadriceps	poids_corps	
sw-elevation-du-tibial-anterieur-en-position-debout	Élévation du tibial antérieur en position debout	Standing Tibialis Raise	mollets		poids_corps	
sw-squat-anderson	Squat Anderson	Anderson Squat	quadriceps	abdos,adducteurs,ischios,mollets,lombaires,fessiers	barre	
e185	Squat pistolet	Pistol Squat	quadriceps	adducteurs,ischios,mollets,fessiers	poids_corps	
sw-squat-sissy-avec-poids	Squat sissy avec poids	Weighted Sissy Squat	quadriceps	abdos,adducteurs,mollets,fessiers	autre	
sw-presse-a-cuisses-a-45-degres-avec-pieds-rapproches	Presse à cuisses à 45 degrés avec pieds rapprochés	Narrow Stance 45 Degree Leg Press	quadriceps	ischios,fessiers	machine	
sw-elevation-des-mollets-avec-barre	Élévation des mollets avec barre	Barbell Calf Raise	mollets		barre	
sw-etirement-ischio-jambiers-unilateral-assis	Étirement ischio-jambiers unilatéral assis	Seated Single Leg Hamstring Stretch	ischios		poids_corps	T
sw-demi-squat	Demi-squat	Half Squat	quadriceps	abdos,adducteurs,ischios,lombaires,fessiers	barre	
e334	Soulevé de terre avec déficit	Deficit Deadlift	ischios	abdos,adducteurs,dos,mollets,avant_bras,fessiers,epaules,quadriceps	barre	
sw-elevation-des-mollets-assis-avec-poids	Élévation des mollets assis avec poids	Weighted Seated Calf Raise	mollets		haltere	
sw-squat-chaise-sur-smith-machine	Squat chaise à la Smith machine	Smith Chair Squat	quadriceps	abdos,adducteurs,ischios,lombaires,fessiers	machine	
sw-adduction-des-hanches-assis	Adduction des hanches assis	Seated Hip Adduction	adducteurs		machine	
e265	Squat avec barre	Barbell Squat	quadriceps	abdos,adducteurs,ischios,mollets,lombaires,fessiers	barre	
sw-squat-partiel	Squat partiel	Pin Squat	quadriceps	abdos,adducteurs,ischios,mollets,lombaires,fessiers	barre	
sw-flexion-avant-debout	Flexion avant debout	Standing Forward Bend	ischios		poids_corps	T
e108	Presse à mollets	Calf Leg Press	mollets		machine	
sw-snatch-arrache	Arraché avec barre	Snatch	dos	abdos,adducteurs,ischios,avant_bras,pectoraux,mollets,fessiers,quadriceps,epaules	barre	
e211	Vélo	Stationary Bike	cardio		machine	cT
sw-posture-du-papillon-couche	Posture du papillon couché	Lying Butterfly Pose	adducteurs	quadriceps	poids_corps	T
e29	Soulevé de terre	Deadlift	ischios	abdos,adducteurs,dos,avant_bras,mollets,fessiers,epaules,quadriceps	barre	
sw-montee-sur-banc-avec-barre	Montée sur banc avec barre	Barbell Step-up	quadriceps	fessiers	barre	
sw-elevations-unilaterales-avec-haltere	Élévations unilatérales avec haltère	Single-Leg Calf Raise with Dumbbell	mollets		haltere	
sw-squat-avec-barre-basse	Squat avec barre basse	Lowbar Squat	quadriceps	abdos,adducteurs,ischios,mollets,lombaires,fessiers	barre	
sw-squat-a-la-machine-avec-ceinture	Squat à la machine avec ceinture	Machine Belt Squat	quadriceps	fessiers	machine	
e1229	Étirement genou à la poitrine	Knee To Chest Stretch	ischios	fessiers	poids_corps	T
e375	Épaulé de force	Power Clean	quadriceps	abdos,adducteurs,dos,ischios,biceps,avant_bras,mollets,fessiers	barre	
sw-montee-sur-boite	Montée sur boîte	Box step-up	quadriceps	mollets,fessiers,adducteurs	poids_corps	
sw-etirement-des-quadriceps-en-position-allongee	Étirement des quadriceps en position allongée	Lying Quadriceps Stretch	quadriceps		poids_corps	T
sw-squat-profond-avec-flexion-large-et-maintien-du-pied	Squat profond avec flexion large et maintien du pied	Deep Squat to Wide Fold with Foot Hold	ischios	mollets,fessiers	poids_corps	
e212	Escalier	Stair Climber	cardio		machine	cT
sw-etirement-des-quadriceps-en-position-debout	Étirement des quadriceps en position debout	Standing Quadriceps Stretch	quadriceps		poids_corps	T
e377	Arraché de puissance	Power Snatch	dos	abdos,ischios,avant_bras,fessiers,quadriceps,epaules	barre	
sw-balancements-de-jambes	Balancements de jambes	Leg Swings	ischios	fessiers,abdos	poids_corps	
sw-fente-avec-halteres	Fente statique avec haltères	Dumbbell Split Squat	quadriceps	fessiers	haltere	
sw-squat-sumo-avec-barre	Squat sumo avec barre	Barbell Sumo Squat	quadriceps	adducteurs,mollets,fessiers	barre	
sw-bulgarian-bag-walking-lunges-fentes-marchees-avec-sac-bulgare	Fentes marchées avec sac bulgare	Bulgarian Bag Walking Lunges	quadriceps	adducteurs,ischios,fessiers	autre	
sw-presse-a-cuisses-en-position-large	Presse à cuisses en position large	Leg Press Wide Stance	quadriceps	fessiers	machine	
sw-roulement-du-pied	Roulement du pied	Roll Foot	mollets		poids_corps	T
e94	Curl des ischio-jambiers assis à la machine	Seated Leg Curl	ischios	mollets	machine	
e97	Curl nordique des ischio-jambiers	Nordic Hamstring Curl	ischios	mollets	poids_corps	
sw-extension-de-la-hanche-a-la-machine-smith-2	Kickback fessier à la Smith machine	Smith Machine Glute Kickback	fessiers	ischios	machine	
e243	Adduction de la hanche avec bande de résistance	Resistance Band Hip Adduction	adducteurs	quadriceps	elastique	
e260	Élévation des mollets assis	Seated Calf Raise	mollets		machine	
sw-squat-avec-halteres	Squat avec haltères	Dumbbell Squat	quadriceps	fessiers	haltere	
sw-curl-des-ischio-jambiers-debout	Curl des ischio-jambiers debout	Standing Leg Curl	ischios		machine	
e1018	Extension terminale du genou	Terminal Knee Extension	quadriceps		elastique	
sw-fente-bulgare-a-la-smith-machine	Fente bulgare à la Smith machine	Bulgarian Squat Smith	quadriceps	fessiers	machine	
e182	Presse à cuisses à une jambe	Single Leg Press	quadriceps	ischios,fessiers	machine	
e134	Corde à sauter	Jump Rope	mollets	abdos,ischios,fessiers,quadriceps	autre	cT
sw-montee-sur-tapis-roulant	Montée sur tapis roulant	Treadmill Climbing	cardio		machine	cT
e80	Squat avant	Front Squat	quadriceps	abdos,adducteurs,ischios,lombaires,fessiers	barre	
sw-etirement-en-fente	Étirement en fente	Lunge Stretch	ischios	quadriceps	poids_corps	T
sw-squat-au-smith-machine	Squat à la Smith machine	Smith Squat	quadriceps	fessiers	machine	
sw-etirement-90-a-90	Étirement 90 à 90	90 To 90 Stretch	adducteurs	fessiers,quadriceps	poids_corps	T
sw-chien-tete-en-bas	Chien tête en bas	Downward Dog	ischios	mollets,fessiers	poids_corps	T
sw-montee-sur-banc-poliquin	Montée sur banc Poliquin	Poliquin Step-Up	quadriceps		poids_corps	
sw-tapping-genou-haut-en-sautant	Tapping genou haut en sautant	Hopping High Knee Tap	mollets	abdos,quadriceps	poids_corps	
sw-balancement-a-un-bras-avec-kettlebell	Balancement à un bras avec kettlebell	One-Arm Kettlebell Swing	fessiers	abdos,trapezes,ischios,mollets,epaules,quadriceps	kettlebell	
sw-souleve-de-terre-unilateral	Soulevé de terre unilatéral	Single-Leg Deadlift	ischios	lombaires,fessiers	barre	
e1153	Élévation unilatérale sur la pointe des pieds	Single-Leg Calf Raise	mollets		poids_corps	
sw-etirement-du-quadriceps-en-demi-agenouillement	Étirement du quadriceps en demi-agenouillement	Half Kneeling Quad Stretch	quadriceps		poids_corps	T
sw-elevation-des-mollets-a-la-machine	Élévation des mollets à la machine	Rotary Calf Raise	mollets		machine	
sw-fentes	Fentes marchées avec barre	Barbell Walking Lunges	quadriceps	mollets,fessiers	barre	
sw-saut-avec-halteres	Saut avec haltères	Dumbbell Jump	quadriceps	abdos,adducteurs,ischios,mollets,fessiers	haltere	
e216	Sauts sur boîte	Box Jumps	quadriceps	fessiers,adducteurs	poids_corps	
sw-fente-avant-avec-barre	Fente avant avec barre	Barbell Forward Lunge	quadriceps	fessiers	barre	
sw-squat-hack-a-la-machine-smith	Squat hack à la Smith machine	Smith Hack Squat	quadriceps	fessiers	machine	
sw-elevation-des-mollets-a-une-jambe-sur-machine-assise	Élévation des mollets à une jambe sur machine assise	Single Leg Seated Calf Machine Raise	mollets		machine	
sw-hang-power-clean	Épaulé de force depuis la suspension	Hang Power Clean	ischios	abdos,dos,biceps,avant_bras,fessiers,quadriceps,epaules	barre	
sw-fentes-marchees	Fentes marchées	Walking Lunges	quadriceps	adducteurs,ischios,fessiers	poids_corps	
sw-squat-hack-a-la-barre	Squat hack à la barre	Barbell Hack Squat	quadriceps	fessiers	barre	
sw-fente-sur-machine-smith	Fente statique à la Smith machine	Smith Split Squat	quadriceps	mollets,fessiers	machine	
sw-tirage-d-x27-arrache	Tirage d'arraché	Snatch Pull	ischios	fessiers,quadriceps	barre	
sw-squat	Squat	Squat	quadriceps	mollets,fessiers	poids_corps	
sw-squat-cosaque-avec-halteres	Squat cosaque avec haltères	Dumbbell Cossack Squat	quadriceps	adducteurs,ischios,mollets,fessiers	haltere	
sw-curl-des-ischio-jambiers-allonge-avec-bande-elastique	Curl des ischio-jambiers allongé avec bande élastique	Band Lying Leg Curl	ischios		elastique	
e85	Fentes marchées avec haltères	Dumbbell Walking Lunges	quadriceps	adducteurs,ischios,fessiers	haltere	
e157	Soulevé partiel à la barre	Barbell Rack Pull	dos	ischios,fessiers	barre	
sw-souleve-de-terre-jambes-tendues-avec-barre	Soulevé de terre jambes tendues avec barre	Barbell Straight Leg Deadlift	ischios	abdos,adducteurs,avant_bras,lombaires,fessiers	barre	
sw-thruster-avec-barre	Thruster avec barre	Barbell Thruster	quadriceps	abdos,adducteurs,ischios,avant_bras,pectoraux,mollets,lombaires,fessiers,epaules,triceps	barre	
e393	Élévation des mollets debout	Standing Calf Raise	mollets		poids_corps	
sw-traineau-prowler	Traîneau Prowler	Prowler Sled	quadriceps	abdos,ischios,mollets,fessiers	machine	
sw-elevations-des-mollets-a-la-machine-smith	Élévation des mollets à la Smith machine	Smith Calf Raises	mollets		machine	
e156	Soulevé de terre avec barre hexagonale	Trap Bar Deadlift	quadriceps	ischios,avant_bras,lombaires,fessiers	barre	
e1182	Chaise contre le mur	Wall Sit	quadriceps	ischios,fessiers	poids_corps	T
e1143	Fentes latérales	Side Lunges	quadriceps	mollets,fessiers	poids_corps	
sw-fente-avec-barre	Fente statique avec barre	Barbell Split Squat	quadriceps	adducteurs,ischios,fessiers	barre	
sw-fente-bulgare-2	Fente statique	Split Squat	quadriceps	adducteurs,ischios,fessiers	poids_corps	
sw-fente-arriere-avec-kettlebell	Fente arrière avec kettlebell	Kettlebell Rear Lunge	quadriceps	fessiers	kettlebell	
e81	Squat gobelet avec haltère	Dumbbell Goblet Squat	quadriceps	fessiers	haltere	
sw-souleve-de-terre-jambes-tendues-avec-halteres	Soulevé de terre jambes tendues avec haltères	Dumbbell Straight Leg Deadlift	ischios	abdos,dos,avant_bras,mollets,fessiers	haltere	
sw-fentes-laterales-avec-halteres	Fentes latérales avec haltères	Dumbbell Side Lunges	quadriceps	adducteurs,fessiers	haltere	
sw-squat-cosaque	Squat cosaque	Cossack Squat	adducteurs	ischios,fessiers,quadriceps	poids_corps	
sw-cercles-de-hanches	Cercles de hanches	Hip Circles	adducteurs	fessiers,quadriceps	poids_corps	
sw-fentes-arriere-avec-barre	Fentes arrière avec barre	Barbell Reverse Lunges	quadriceps	mollets,fessiers	barre	
e88	Squat hack à la machine	Machine Hack Squat	quadriceps	abdos,ischios,mollets,lombaires,fessiers	machine	
sw-squat-sumo	Squat sumo	Sumo Squat	quadriceps	adducteurs,mollets,fessiers	poids_corps	
sw-elevation-ischio-jambiers-gluteaux-1-2	Élévation ischio-jambiers-glutéaux 1/2	Glute-Ham Raise 1/2	ischios	abdos,mollets,lombaires,fessiers	poids_corps	
e87	Extension des jambes	Seated Leg Extension Machine	quadriceps		machine	
sw-fente-laterale-plyometrique	Fente latérale plyométrique	Plyo side lunge	quadriceps	abdos,adducteurs,fessiers	poids_corps	
sw-arrache-avec-kettlebell	Épaulé avec kettlebell	Kettlebell Clean	dos	abdos,adducteurs,ischios,biceps,avant_bras,mollets,fessiers,quadriceps,epaules	kettlebell	
sw-curl-ischio-jambiers-assis-a-une-jambe	Curl des ischio-jambiers assis à une jambe	Seated Single Leg Curl	ischios		machine	
sw-marche-monstre-avant-avec-bande	Marche monstre avant avec bande	Forward Band Monster Walk	fessiers	quadriceps	elastique	
sw-squat-au-banc-avec-smith-machine	Squat au banc à la Smith machine	Smith Squat To Bench	quadriceps	fessiers	machine	
e239	Adduction de la hanche à la poulie	Cable Hip Adduction	adducteurs	quadriceps	poulie	
sw-souleve-de-terre-avec-kettlebell	Soulevé de terre avec kettlebell	Kettlebell Deadlift	ischios	abdos,dos,avant_bras,mollets,fessiers	kettlebell	
e109	Élévations des mollets debout avec haltères	Dumbbell Standing Calf Raises	mollets		haltere	
e353	Arraché suspendu	Hang Snatch	dos	abdos,adducteurs,ischios,avant_bras,pectoraux,fessiers,quadriceps,epaules	barre	
sw-squat-avec-barre-pivotante	Squat landmine	Landmine Squat	quadriceps	abdos,adducteurs,ischios,fessiers	barre	
sw-curl-ischio-jambier-unilateral-a-la-poulie	Curl des ischio-jambiers unilatéral à la poulie	Single-Leg Cable Leg Curl	ischios	mollets	poulie	
e136	Balancement avec kettlebell	Kettlebell Swing	fessiers	trapezes,mollets,epaules,quadriceps	kettlebell	
sw-entraineur-elliptique	Vélo elliptique	Elliptical Trainer	cardio		machine	cT
sw-elevation-des-mollets-assis-a-la-machine-smith	Élévation des mollets assis à la Smith machine	Smith Seated Calf Raise	mollets		machine	
sw-squat-hack-inverse-a-la-machine	Hack squat inversé à la machine	Machine Reverse Hack Squat	quadriceps	fessiers	machine	
sw-squat-pistolet-assiste	Squat pistolet assisté	Assisted Pistol Squat	quadriceps	adducteurs,ischios,mollets,fessiers	poids_corps	
sw-squat-avant-avec-arret	Squat avant avec arrêt	Pin Front Squat	quadriceps	abdos,adducteurs,ischios,lombaires,fessiers	barre	
e91	Montée sur banc avec haltères	Dumbbell Step-Up	quadriceps	fessiers	haltere	
sw-releve-de-bassin-a-genoux-a-la-smith-machine	Hip thrust à genoux à la Smith machine	Smith Kneeling Hip Thrust	fessiers	quadriceps	machine	
sw-fente-arriere	Fente arrière	Rear Lunge	quadriceps	fessiers	poids_corps	
sw-saut-en-longueur	Saut en longueur	Broad Jump	quadriceps	abdos,ischios,mollets,fessiers	poids_corps	
sw-squat-avec-epaule	Épaulé en squat	Clean Squat	quadriceps	abdos,adducteurs,dos,ischios,biceps,avant_bras,mollets,fessiers	barre	
sw-etirement-des-quadriceps-en-position-laterale-couche	Étirement des quadriceps en position latérale couché	Side Lying Quadriceps Stretch	quadriceps		poids_corps	T
sw-posture-du-lezard	Posture du lézard	Lizard Pose	quadriceps	ischios,fessiers,abdos,adducteurs	poids_corps	T
sw-squat-saute-bulgare	Fente bulgare sautée	Bulgarian Jump Squat	quadriceps	fessiers	poids_corps	
sw-grenouille-balancante	Grenouille balançante	Rocking Frog	adducteurs	fessiers,quadriceps	poids_corps	
sw-squat-avant-a-la-smith-machine	Squat avant à la Smith machine	Smith Front Squat	quadriceps	abdos,adducteurs,ischios,lombaires,fessiers	machine	
e180	Squat Zercher	Zercher Squat	quadriceps	fessiers	barre	
e135	Burpee	Burpee	cardio		poids_corps	
sw-squat-zercher-a-la-smith-machine	Squat Zercher à la Smith machine	Smith Zercher Squat	quadriceps	fessiers	machine	
e35	Superman	Superman	lombaires	ischios,fessiers,epaules,dos	poids_corps	
sw-etirement-papillon	Étirement papillon	Butterfly Stretch	adducteurs	quadriceps	poids_corps	T
sw-curl-des-ischio-jambiers-en-position-couchee	Curl des ischio-jambiers en position couchée	Prone Lying Leg Curl	ischios	mollets	machine	
sw-sauts-sur-place	Sauts sur place	Pogo Jumps	mollets	quadriceps	poids_corps	
e1086	Jumping jacks (sauts écartés)	Jumping Jacks	cardio		poids_corps	
sw-squat-cosaque-avec-barre-olympique	Squat cosaque avec barre olympique	Barbell Cossack Squat	quadriceps	adducteurs,ischios,fessiers	barre	
sw-squat-sur-boite-en-pistolet	Squat sur boîte en pistolet	Pistol Box Squat	quadriceps	adducteurs,ischios,mollets,fessiers	poids_corps	
sw-fente-arriere-a-la-smith-machine	Fente arrière à la Smith machine	Smith Rear Lunge	quadriceps	fessiers	machine	
sw-squat-contre-le-mur-avec-ballon-de-stabilite	Squat contre le mur avec ballon de stabilité	Stabillity Ball Wall Squat	quadriceps	mollets,fessiers	autre	c
sw-presse-a-jambes-verticale-sur-machine-smith	Presse à jambes verticale à la Smith machine	Vertical Leg Press Smith Machine	quadriceps	fessiers	machine	
sw-curl-ischio-jambier-unilateral-couche	Curl des ischio-jambiers unilatéral couché	Single-Leg Lying Curl	ischios	fessiers	machine	
sw-squat-sissy-pondere-en-position-agenouillee	Squat sissy pondéré en position agenouillée	Weighted Reverse Nordic Curl	quadriceps		poids_corps	C
sw-squat-sumo-avec-smith-machine	Squat sumo à la Smith machine	Sumo Squat With Smith	quadriceps	adducteurs,ischios,lombaires,fessiers	machine	
sw-presse-a-cuisses-horizontale	Presse à cuisses horizontale	Lever Horizontal Leg Press	quadriceps	fessiers	machine	
sw-marche-cardio	Marche cardio	Walking Cardio	cardio		poids_corps	T
sw-saut-sur-boite-a-une-jambe	Saut sur boîte à une jambe	Single-Leg Box Jump	quadriceps	abdos,ischios,mollets,fessiers	poids_corps	
sw-squat-bulgare-avec-halteres	Fente bulgare avec haltères	Dumbbell Bulgarian Squat	quadriceps	fessiers	haltere	
sw-squat-pistole-avec-poids	Squat pistolet avec kettlebell	Weighted Pistol Squat	quadriceps	adducteurs,ischios,mollets,fessiers	kettlebell	
sw-curl-des-jambes-sur-swiss-ball	Curl des ischio-jambiers sur swiss ball	Swiss Ball Leg Curl	ischios	fessiers	autre	c
sw-squat-sur-boite	Squat sur boîte	Box Squat	quadriceps	adducteurs,ischios,mollets,fessiers	barre	
e89	Squat sauté	Jump Squat	quadriceps	ischios,mollets,fessiers,epaules	poids_corps	
sw-velo-d-x27-assaut-air	Air bike	Assault Air Bike	cardio		machine	cT
sw-elevation-du-mollet-assis-sur-une-jambe-avec-haltere	Élévation du mollet assis sur une jambe avec haltère	Single-Leg Seated Calf Raise with Dumbbell	mollets		haltere	
e92	Squat sissy	Sissy Squat	quadriceps	abdos,adducteurs,mollets,fessiers	poids_corps	
sw-squat-sissy-a-genoux	Squat sissy à genoux	Reverse Nordic Curl	quadriceps	fessiers	poids_corps	
sw-etirement-des-ischio-jambiers-a-genoux	Étirement des ischio-jambiers à genoux	Kneeling Hamstring Stretch	ischios	mollets	poids_corps	T
sw-squat-avant-avec-barre-sur-banc	Squat avant avec barre sur banc	Bench Front Squat	quadriceps	abdos,adducteurs,ischios,lombaires,fessiers	barre	
sw-souleve-de-terre-roumain-a-la-poulie	Soulevé de terre roumain à la poulie	Cable Romanian Deadlift	ischios	lombaires,fessiers	poulie	
e1250	Flexion avant assise	Seated Forward Fold	ischios	mollets	poids_corps	T
e1085	Curl Jefferson	Jefferson Curl	ischios	lombaires,fessiers	haltere	
sw-balancements-lateraux-de-jambe	Balancements latéraux de jambe	Side Leg Swings	adducteurs	fessiers	poids_corps	
e82	Presse à cuisses	Leg Press	quadriceps	fessiers	machine	
sw-squat-cycliste	Squat cycliste	Cyclist Squat	quadriceps	abdos,adducteurs,ischios,mollets,lombaires,fessiers	barre	
sw-souleve-de-terre-roumain-en-position-b	Soulevé de terre roumain en position B	B Stance Romanian Deadlift	ischios	abdos,lombaires,fessiers,quadriceps	kettlebell	
sw-curl-des-ischio-jambiers-couche-avec-halteres	Curl des ischio-jambiers couché avec haltères	Dumbbell Lying Leg Curl	ischios	mollets	haltere	
sw-course-sur-tapis-roulant	Course sur tapis roulant	Treadmill Run	cardio		machine	cT
sw-souleve-de-terre-roumain-avec-halteres	Soulevé de terre roumain avec haltères	Dumbbell Romanian Deadlift	ischios	abdos,avant_bras,lombaires,fessiers,quadriceps	haltere	
sw-squat-sumo-sur-stepbox	Squat sumo sur step	Sumo Squat off Stepbox	adducteurs	ischios,fessiers,quadriceps	kettlebell	
e84	Fentes avec haltères	Dumbbell Lunges	quadriceps	fessiers	haltere	
sw-montee-sur-banc-avec-cable	Montée sur banc avec câble	Cable Step Up	quadriceps	adducteurs,fessiers	poulie	
sw-roulement-des-mollets	Roulement des mollets	Roll Calves	mollets		poids_corps	T
sw-souleve-de-terre-avec-halteres	Soulevé de terre avec haltères	Dumbbell Deadlift	ischios	lombaires,fessiers	haltere	
sw-extension-unilaterale-de-la-jambe	Extension unilatérale de la jambe	Single-Leg Extension	quadriceps		machine	
e1226	Posture du bébé heureux	Happy Baby Pose	ischios	fessiers	poids_corps	T
sw-curl-des-ischio-jambiers-avec-anneaux	Curl des ischio-jambiers avec anneaux	Ring Leg Curl	ischios	fessiers	autre	c
sw-extension-de-hanches-inversee-sur-banc	Extension de hanches inversée sur banc	Bench Reverse Hyperextension	ischios	adducteurs,dos,fessiers	autre	
sw-extension-inversee-a-45-degres	Extension inversée à 45 degrés	45-Degree Reverse Hyperextension	ischios	adducteurs,dos,fessiers	poids_corps	
sw-hyperextension-inversee-a-la-machine	Hyperextension inversée à la machine	Machine Reverse Hyperextension	ischios	adducteurs,dos,fessiers	machine	
sw-souleve-de-terre-roumain-avec-barre-landmine	Soulevé de terre roumain avec barre landmine	Landmine Romanian Deadlift	ischios	abdos,adducteurs,dos	barre	
sw-souleve-de-terre-roumain-en-position-sumo	Soulevé de terre roumain en position sumo	Sumo Romanian Deadlift	ischios	abdos,adducteurs,dos	poids_corps	
sw-balancement-americain-avec-kettlebell	Balancement américain avec kettlebell	American Kettlebell Swing	ischios	abdos,adducteurs,dos	kettlebell	
sw-balancement-avec-haltere	Balancement avec haltère	Dumbbell Swing	ischios	abdos,adducteurs,dos	haltere	
sw-curl-des-ischio-jambiers-assis-avec-bande-elastique	Curl des ischio-jambiers assis avec bande élastique	Band Seated Leg Curl	ischios	mollets	elastique	
sw-curl-des-ischio-jambiers-debout-avec-bande-fixee-au-rack	Curl des ischio-jambiers debout avec bande fixée au rack	Band Standing Leg Curl (Low Anchor)	ischios	mollets	elastique	
sw-curl-des-ischio-jambiers-debout-avec-bande-sous-le-pied	Curl des ischio-jambiers debout avec bande sous le pied	Band Standing Leg Curl (Under Foot)	ischios	mollets,fessiers	elastique	
sw-curl-des-ischio-jambiers-en-suspension	Curl des ischio-jambiers en suspension	Suspension Leg Curl	ischios	abdos,mollets,dos	poids_corps	
sw-etirement-des-ischio-jambiers-en-position-debout	Étirement des ischio-jambiers en position debout	Standing Hamstring Stretch	ischios	mollets,dos,fessiers	poids_corps	T
sw-glute-ham-raise-avec-elastique	Glute ham raise avec élastique	Banded Glute-Ham Raise	ischios	abdos,mollets,dos	elastique	
sw-good-morning-au-poids-du-corps	Good Morning au poids du corps	Bodyweight Good Morning	ischios	abdos,adducteurs,dos	poids_corps	
sw-good-morning-avec-elastique	Good Morning avec élastique	Band Good Morning	ischios	abdos,adducteurs,dos	elastique	
sw-good-morning-avec-haltere	Good Morning avec haltère	Dumbbell Good Morning	ischios	abdos,adducteurs,dos	haltere	
sw-planche-inversee	Planche inversée	Reverse Plank	ischios	abdos,dos,fessiers	poids_corps	T
sw-pont-fessier-avec-pas-vers-l-avant	Pont fessier avec pas vers l'avant	Glute Bridge Walkout	ischios	abdos,mollets,dos	poids_corps	
sw-salutation-au-soleil-a	Salutation au soleil A	Sun Salutation A	ischios	abdos,dos,pectoraux	poids_corps	T
sw-souleve-de-terre-roumain-avec-deux-kettlebells	Soulevé de terre roumain avec deux kettlebells	Double Kettlebell Romanian Deadlift	ischios	abdos,adducteurs,dos	kettlebell	
sw-souleve-de-terre-roumain-avec-elastique	Soulevé de terre roumain avec élastique	Band Romanian Deadlift	ischios	abdos,adducteurs,dos	elastique	
sw-souleve-de-terre-roumain-sur-une-jambe-au-poids-du-corps	Soulevé de terre roumain sur une jambe au poids du corps	Bodyweight Single-Leg Romanian Deadlift	ischios	abdos,adducteurs,mollets	poids_corps	
sw-extension-du-genou-a-la-poulie	Extension du genou à la poulie	Cable Terminal Knee Extension	quadriceps	fessiers	poulie	
sw-elevation-des-mollets-unilaterale-a-la-smith-machine	Élévation des mollets unilatérale à la Smith machine	Single Leg Smith Calf Raise	mollets		machine	
sw-elevation-des-mollets-debout-a-la-machine	Élévation des mollets debout à la machine	Machine Calf Raises	mollets		machine	
sw-elevation-des-mollets-debout-a-la-poulie	Élévation des mollets debout à la poulie	Cable Standing Calf Raise	mollets		poulie	
sw-elevations-des-mollets-a-la-smith-machine	Élévations des Mollets à la Smith Machine (barre en mains)	Smith Calf Raises (Bar in Hands)	mollets	dos	machine	
sw-etirement-du-mollet-contre-le-mur	Étirement du mollet contre le mur	Wall Calf Stretch	mollets		poids_corps	T
sw-extension-des-mollets-a-la-machine-a-squat-hack	Extension des mollets à la machine à squat hack	Hack Squat Machine Calf Raise	mollets		machine	
sw-extension-des-mollets-a-la-machine-buste-penche-en-avant	Extension des mollets à la machine, buste penché en avant	Machine Donkey Calf Raise	mollets		machine	
sw-etirement-papillon-incline-vers-l-x27-avant	Étirement papillon incliné vers l'avant	Butterfly Lean Forward Stretch	adducteurs	quadriceps	poids_corps	T
sw-rotation-des-hanches-90-a-90-avec-appui-des-mains	Rotation des hanches 90 à 90 avec appui des mains	90/90 Hip Switch with Hand Support	adducteurs	abdos,fessiers,quadriceps	poids_corps	
sw-rotation-des-hanches-90-a-90	Rotation des hanches 90 à 90	90/90 Hip Switch	adducteurs	abdos,dos,fessiers	poids_corps	
sw-rotation-interne-de-la-hanche-en-position-assise	Rotation interne de la hanche en position assise	Seated Hip Internal Rotation	adducteurs	fessiers,ischios	poids_corps	
sw-souleve-de-terre-sumo-avec-deux-halteres	Soulevé de terre sumo avec deux haltères	Dumbbell Sumo Deadlift	adducteurs	abdos,dos,ischios	haltere	
sw-adduction-de-copenhague	Adduction de Copenhague	Copenhagen Adduction	adducteurs	abdos,dos,fessiers	poids_corps	
sw-adduction-de-la-hanche-en-decubitus-lateral	Adduction de la hanche en décubitus latéral	Side Lying Hip Adduction	adducteurs	abdos,quadriceps	poids_corps	
sw-etirement-des-adducteurs-en-position-allongee	Étirement des adducteurs en position allongée	Lying Adductor Stretch	adducteurs	ischios	poids_corps	T
sw-posture-du-lotus	Posture du lotus	Lotus Pose	adducteurs	dos,fessiers,quadriceps	poids_corps	T
e1139	Course à pied	Running	cardio		poids_corps	T
e1116	Squat avec barre au-dessus de la tête	Barbell Overhead Squat	quadriceps	fessiers	barre	
e1014	Squat avec bande élastique	Band Squat	quadriceps	adducteurs,ischios,mollets,fessiers	elastique	
sw-squat-bulgare-avec-barre	Fente bulgare avec barre	Barbell Bulgarian Squat	quadriceps	abdos,adducteurs,ischios,lombaires,fessiers	barre	
sw-etirement-des-flechisseurs-de-la-hanche-a-genoux	Étirement des fléchisseurs de la hanche à genoux	Kneeling Hip Flexor Stretch	quadriceps	adducteurs,fessiers,abdos	poids_corps	T
sw-squat-avec-disque-en-prise-pincee	Squat avec disque en prise pincée	Plate Pinch Squat	quadriceps	dos,avant_bras,fessiers	autre	T
sw-epaule-et-developpe-au-log	Épaulé et développé au log	Log Clean and Press	quadriceps	abdos,dos,ischios	poids_corps	
sw-epaule-et-developpe-avec-halteres	Épaulé et développé avec haltères	Dumbbell Clean and Press	quadriceps	abdos,adducteurs,dos	haltere	
sw-jete-en-puissance	Jeté en puissance	Power Jerk	quadriceps	abdos,dos,pectoraux	poids_corps	
sw-extension-de-hanche-a-genoux	Extension de hanche à genoux	Kneeling Hip Thrust	quadriceps	abdos,adducteurs,ischios	poids_corps	
sw-fente-croisee-arriere-avec-halteres	Fente croisée arrière avec haltères	Dumbbell Curtsy Lunge	quadriceps	abdos,adducteurs,ischios	haltere	
sw-fente-croisee-arriere	Fente croisée arrière	Curtsy Lunge	quadriceps	adducteurs,ischios,mollets	poids_corps	
sw-retournement-de-pneu	Retournement de pneu	Tire Flip	quadriceps	abdos,adducteurs,dos	poids_corps	
sw-souleve-de-terre-avec-elastique	Soulevé de terre avec élastique	Band Deadlift	quadriceps	abdos,adducteurs,dos	elastique	
sw-souleve-de-terre-avec-un-haltere-sur-le-cote	Soulevé de terre avec un haltère sur le côté	Dumbbell Suitcase Deadlift	quadriceps	abdos,adducteurs,dos	haltere	
sw-tirage-haut-en-position-sumo-avec-kettlebell	Tirage haut en position sumo avec kettlebell	Kettlebell Sumo High Pull	quadriceps	abdos,adducteurs,dos	kettlebell	
sw-assis-debout-sur-chaise	Assis-debout sur chaise	Chair Sit-to-Stand	quadriceps	adducteurs,ischios,mollets	poids_corps	T
sw-chargement-de-la-pierre-d-atlas-sur-plateforme	Chargement de la pierre d'Atlas sur plateforme	Atlas Stone Load	quadriceps	abdos,adducteurs,dos	poids_corps	
sw-devil-press-avec-halteres	Devil press avec haltères	Dumbbell Devil Press	quadriceps	abdos,adducteurs,dos	haltere	
sw-epaule-avec-halteres	Épaulé avec haltères	Dumbbell Clean	quadriceps	abdos,adducteurs,dos	haltere	
sw-epaule-en-puissance-suspendu-avec-halteres	Épaulé en puissance suspendu avec haltères	Dumbbell Hang Power Clean	quadriceps	abdos,adducteurs,dos	haltere	
sw-epaule-et-thruster-avec-deux-kettlebells	Épaulé et thruster avec deux kettlebells	Double Kettlebell Clean and Thruster	quadriceps	abdos,adducteurs,dos	kettlebell	
sw-epaule-jete-2	Épaulé-jeté	Clean and Jerk	quadriceps	abdos,adducteurs,dos	poids_corps	
sw-epaule-suspendu	Épaulé suspendu	Hang Clean	quadriceps	abdos,adducteurs,dos	poids_corps	
sw-etirement-du-quadriceps-avec-le-pied-arriere-sur-un-banc	Étirement du quadriceps avec le pied arrière sur un banc	Couch Stretch	quadriceps	abdos,pectoraux,epaules	autre	T
sw-extension-des-jambes-assis-avec-un-haltere	Extension des jambes assis avec un haltère	Dumbbell Seated Leg Extension	quadriceps		haltere	
sw-fente-avant-pied-sureleve	Fente avant pied surélevé	Split Squat Front Foot Elevated	quadriceps	fessiers	poids_corps	
sw-fente-avec-halteres-au-dessus-de-la-tete	Fente avec haltères au-dessus de la tête	Dumbbell Overhead Lunge	quadriceps	abdos,adducteurs,dos	haltere	
sw-fente-avec-rotation-du-buste	Fente avec rotation du buste	Lunge with Twist	quadriceps	abdos,adducteurs,ischios	poids_corps	
sw-fente-gobelet-avec-haltere	Fente gobelet avec haltère	Dumbbell Goblet Lunge	quadriceps	abdos,adducteurs,ischios	haltere	
sw-fente-statique-avec-barre-au-dessus-de-la-tete	Fente statique avec barre au-dessus de la tête	Barbell Overhead Split Squat	quadriceps	abdos,adducteurs,dos	barre	
sw-fentes-2	Fentes	Lunges	quadriceps	adducteurs,ischios,mollets	poids_corps	
sw-fentes-avant-avec-sac-de-sable	Fentes avant avec sac de sable	Sandbag Forward Lunge	quadriceps	adducteurs,dos,ischios	autre	
sw-jete-en-fente	Jeté en fente	Split Jerk	quadriceps	abdos,adducteurs,dos	poids_corps	
sw-montee-sur-banc-avec-saut	Montée sur banc avec saut	Jump Step-Up	quadriceps	abdos,ischios,mollets	autre	
sw-passage-sous-barre-en-arrache	Passage sous barre en arraché	Snatch Balance	quadriceps	abdos,adducteurs,dos	barre	
sw-presse-a-cuisses-verticale	Presse à cuisses verticale	Vertical Leg Press	quadriceps	adducteurs,ischios,fessiers	machine	
sw-saut-avec-contre-mouvement	Saut avec contre-mouvement	Countermovement Jump	quadriceps	abdos,adducteurs,ischios	poids_corps	
sw-saut-en-contrebas-avec-rebond	Saut en contrebas avec rebond	Depth Jump	quadriceps	abdos,ischios,mollets	poids_corps	
sw-souleve-de-terre-avec-prise-d-arrache	Soulevé de terre avec prise d’arraché	Snatch Grip Deadlift	quadriceps	abdos,adducteurs,dos	poids_corps	
sw-souleve-de-terre-d-epaule	Soulevé de terre d'épaulé	Clean Deadlift	quadriceps	abdos,adducteurs,dos	poids_corps	
sw-squat-a-genoux-avec-barre-d-halterophilie	Squat à genoux avec barre d’haltérophilie	Barbell Kneeling Squat	quadriceps	abdos,adducteurs,dos	barre	
sw-squat-a-la-poulie	Squat à la poulie	Cable Squat	quadriceps	abdos,adducteurs,ischios	poulie	
sw-squat-avant-avec-deux-kettlebells	Squat avant avec deux kettlebells	Double Kettlebell Front Squat	quadriceps	abdos,adducteurs,dos	kettlebell	
sw-squat-avant-avec-halteres	Squat avant avec haltères	Dumbbell Front Squat	quadriceps	abdos,adducteurs,ischios	haltere	
sw-squat-avec-barre-de-securite	Squat avec barre de sécurité	Safety Bar Squat	quadriceps	abdos,adducteurs,dos	barre	
sw-squat-avec-barre-et-pause	Squat avec barre et pause	Paused Squat	quadriceps	abdos,adducteurs,ischios	barre	
sw-squat-avec-halteres-au-dessus-de-la-tete	Squat avec haltères au-dessus de la tête	Dumbbell Overhead Squat	quadriceps	abdos,adducteurs,dos	haltere	
sw-squat-avec-sangles-de-suspension	Squat avec sangles de suspension	Suspension Squat	quadriceps	adducteurs,dos,mollets	poids_corps	
sw-squat-du-patineur	Squat du patineur	Skater Squat	quadriceps	adducteurs,ischios,mollets	poids_corps	
sw-squat-hindou	Squat hindou	Hindu Squat	quadriceps	adducteurs,ischios,mollets	poids_corps	
sw-squat-jefferson-avec-barre	Squat Jefferson avec barre	Barbell Jefferson Squat	quadriceps	abdos,adducteurs,dos	barre	
sw-squat-pendulaire	Squat pendulaire	Pendulum Squat	quadriceps	abdos,adducteurs,ischios	poids_corps	
sw-squat-saute-avec-barre-hexagonale	Squat sauté avec barre hexagonale	Trap Bar Jump Squat	quadriceps	abdos,adducteurs,dos	barre	
sw-squat-sur-une-jambe-avec-pied-arriere-tenu	Squat sur une jambe avec pied arrière tenu	Shrimp Squat	quadriceps	adducteurs,ischios,mollets	poids_corps	
sw-squat-zercher-isometrique	Squat Zercher isométrique	Zercher Squat Hold	quadriceps	abdos,adducteurs,dos	poids_corps	T
sw-step-de-patrick	Step de Patrick	Patrick Step	quadriceps	abdos,adducteurs,mollets	autre	
sw-thruster-avec-deux-kettlebells	Thruster avec deux kettlebells	Double Kettlebell Thruster	quadriceps	abdos,adducteurs,dos	kettlebell	
sw-thruster-avec-halteres	Thruster avec haltères	Dumbbell Thruster	quadriceps	abdos,adducteurs,dos	haltere	
sw-tirage-d-epaule-depuis-le-sol	Tirage d’épaulé depuis le sol	Clean Pull	quadriceps	abdos,adducteurs,dos	poids_corps	
sw-traction-de-traineau-en-marche-avant-avec-harnais	Traction de traîneau en marche avant avec harnais	Sled Drag	quadriceps	abdos,dos,ischios	autre	T
sw-ecartes-a-la-poulie	Écartés à la poulie	High Low Cable Chest Fly	pectoraux		poulie	
sw-pompes-completes-sur-les-poignets	Pompes complètes sur les poignets	Reverse Wrist Push-Up	avant_bras	pectoraux,abdos,epaules,triceps	poids_corps	
sw-curl-au-pupitre-a-la-barre-ez-en-prise-pronation	Curl au pupitre à la barre EZ en prise pronation	EZ-Bar Reverse Grip Preacher Curl	avant_bras	biceps	barre	
sw-flexion-inversee-des-poignets-a-la-poulie	Flexion inversée des poignets à la poulie	Cable Reverse Wrist Curl	avant_bras		poulie	
sw-marche-avec-cadre-en-bois	Marche avec cadre en bois	Timber Frame Carry	avant_bras	abdos,dos,mollets	poids_corps	T
e1073	Développé couché au sol avec barre	Barbell Floor Press	pectoraux	avant_bras,triceps,epaules	barre	
sw-presse-a-la-poitrine-basse-avec-cable-en-position-debout	Presse à la poitrine basse avec câble en position debout	Standing Cable Low Chest Press	pectoraux	epaules,triceps	poulie	
e2	Développé couché incliné	Incline Barbell Bench Press	pectoraux	epaules,triceps	barre	
sw-pompe-superman	Pompe Superman	Superman Push-Up	pectoraux	abdos,dos,epaules,triceps	poids_corps	
sw-dips-coreens	Dips coréens	Korean Dip	pectoraux	epaules,triceps	poids_corps	
sw-developpe-incline-a-la-poulie-basse	Développé incliné à la poulie basse	Low Cable Incline Bench Press	pectoraux	avant_bras,triceps,epaules	poulie	
sw-developpe-debout-a-la-poulie-pour-les-pectoraux	Développé debout à la poulie pour les pectoraux	Standing Cable Chest Press	pectoraux	epaules,triceps	poulie	
sw-pompe-sur-les-jointures	Pompe sur les jointures	Knuckle Push-Up	pectoraux	abdos,epaules,triceps	poids_corps	
sw-ecarte-a-la-poulie-haute-a-basse-a-genoux	Écarté à la poulie haute à basse à genoux	Cable Kneeling High To Low Fly	pectoraux	epaules,triceps	poulie	
sw-ecarte-a-un-bras-a-la-poulie	Écarté à un bras à la poulie	One-Arm Cable Fly	pectoraux	epaules	poulie	
sw-pompes-jack	Pompes jack	Jack Push-Up	pectoraux	abdos,mollets,fessiers,epaules,triceps	poids_corps	
sw-boxe-avec-sac-de-frappe	Boxe avec sac de frappe	Punching Bag Boxing	cardio		poids_corps	T
sw-montees-de-genoux	Montées de genoux	High Knees	cardio		poids_corps	T
sw-deplacement-lateral-en-pas-chasses	Déplacement latéral en pas chassés	Lateral Shuffle	cardio		poids_corps	T
sw-sauts-de-patineur	Sauts de patineur	Skater Jumps	cardio		poids_corps	T
sw-course-sur-place	Course sur place	Jogging in Place	cardio		poids_corps	T
sw-cyclisme	Cyclisme	Cycling	cardio		poids_corps	T
sw-double-passage-a-la-corde	Double passage à la corde	Double Under	cardio		autre	cT
sw-fente-sautee	Fente sautée	Jumping Lunge	cardio		poids_corps	T
sw-lancer-de-medecine-ball-contre-le-mur	Lancer de médecine-ball contre le mur	Wall Ball Shot	cardio		autre	cT
sw-marche-avec-sac-leste	Marche avec sac lesté	Rucking	cardio		autre	cT
sw-marche-sur-tapis-roulant	Marche sur tapis roulant	Treadmill Walk	cardio		machine	cT
sw-saut-avec-ecart-des-jambes-et-des-bras	Saut avec écart des jambes et des bras	Star Jump	cardio		poids_corps	T
sw-saut-de-grenouille	Saut de grenouille	Frog Jump	cardio		poids_corps	T
sw-saut-groupe	Saut groupé	Tuck Jump	cardio		poids_corps	T
sw-sauts-lateraux	Sauts latéraux	Lateral Hops	cardio		poids_corps	T
sw-sprint	Sprint	Sprint	cardio		poids_corps	T
sw-squat-avec-saut-ecarte	Squat avec saut écarté	Squat Jack	cardio		poids_corps	T
sw-talons-fesses	Talons-fesses	Butt Kicks	cardio		poids_corps	T
sw-velo-ergometrique-semi-allonge	Vélo ergométrique semi-allongé	Recumbent Bike	cardio		machine	cT
sw-chien-tete-en-bas-debout	Chien tête en bas debout	Standing Downward Dog	pectoraux	dos,triceps	poids_corps	T
sw-dips-en-planche	Dips en planche	Planche Dips	pectoraux	abdos,dos,ischios,biceps,avant_bras,fessiers,epaules,triceps	poids_corps	
sw-pompe-profonde-sur-barres-paralleles	Pompe profonde sur barres parallèles	Deep Push Up On Parallel Bars	pectoraux	epaules,triceps	poids_corps	
sw-pompe-a-un-bras	Pompe à un bras	One-Arm Push-Up	pectoraux	abdos,epaules,triceps	poids_corps	
e1165	Dips à la barre	Straight Bar Dips	pectoraux	epaules,triceps	poids_corps	
sw-pompes-scapulaires	Pompes scapulaires	Scapula Push-Up	pectoraux	trapezes	poids_corps	
sw-ecarte-a-un-bras-avec-haltere-en-position-basse	Écarté à un bras avec haltère en position basse	One-Arm Low Fly Dumbbell	pectoraux	biceps,epaules	haltere	
e322	Développé couché avec haltères prise serrée	Close Grip Dumbbell Press	pectoraux	triceps,epaules	haltere	
sw-ecarte-a-la-corde-pour-le-milieu-de-la-poitrine	Écarté à la poulie pour le milieu de la poitrine	Cable Middle Chest Fly	pectoraux	epaules	poulie	
e1169	Développé Svend	Svend Press	pectoraux	epaules,triceps	autre	
sw-developpe-couche-au-sol-avec-halteres	Développé couché au sol avec haltères	Floor Dumbbell Press	pectoraux	epaules,triceps	haltere	
e15	Pompes en déclinaison	Decline Push-Up	pectoraux	epaules,triceps	poids_corps	
sw-developpe-couche-a-la-smith-machine	Développé couché à la Smith machine	Smith Bench Press	pectoraux	triceps,epaules	machine	
sw-developpe-larsen-avec-halteres	Développé Larsen avec haltères	Dumbbell Larsen Press	pectoraux	epaules,triceps	haltere	
sw-pompe-negative	Pompe négative	Negative Push-Up	pectoraux	triceps,epaules	poids_corps	
e5	Développé incliné avec haltères	Incline Dumbbell Bench Press	pectoraux	epaules,triceps	haltere	
sw-ecarte-couche-au-sol-avec-halteres	Écarté couché au sol avec haltères	Dumbbell Floor Chest Fly	pectoraux	biceps,epaules	haltere	
sw-pullover-avec-barre	Pull-over avec barre	Barbell Pullover	dos	pectoraux,triceps	barre	
sw-ecarte-a-la-machine-pec-deck	Écarté à la machine pec deck	Pec Deck Chest Fly	pectoraux	epaules	machine	
sw-developpe-couche-avec-halteres-en-prise-marteau	Développé couché avec haltères en prise marteau	Hammer Grip Dumbbell Bench Press	pectoraux	triceps,epaules	haltere	
sw-developpe-poliquin-avec-halteres	Développé Poliquin avec haltères	Dumbbell Poliquin Press	pectoraux	epaules,triceps	haltere	
e3	Développé couché décliné avec barre	Decline Barbell Bench Press	pectoraux	triceps,epaules	barre	
e13	Pompe	Push-Up	pectoraux	epaules,triceps	poids_corps	
sw-ecarte-a-la-poulie-assis	Écarté à la poulie assis	Seated Cable Fly	pectoraux	epaules	poulie	
sw-developpe-couche-avec-bande	Développé couché avec bande	Band Bench Chest Press	pectoraux	epaules,triceps	elastique	
sw-developpe-incline-avec-halteres-en-prise-neutre	Développé incliné avec haltères en prise neutre	Incline Neutral Grip Dumbbell Press	pectoraux	triceps,epaules	haltere	
sw-pompes-aux-anneaux-a-genoux	Pompes aux anneaux à genoux	Kneeling Ring Push-Up	pectoraux	epaules,triceps	autre	c
sw-ecarte-avec-bande-elastique	Écarté avec bande élastique	Band Chest Fly	pectoraux		elastique	
sw-developpe-couche-decline-a-la-poulie	Développé couché décliné à la poulie	Decline Cable Chest Press	pectoraux	epaules,triceps	poulie	
sw-echauffement-dynamique-des-epaules-avec-bande-elastique	Échauffement dynamique des épaules avec bande élastique	Band Warm-Up Dynamic Shoulder Stretch	epaules		elastique	
sw-ecarte-couche-en-suspension	Écarté en suspension	Suspension Chest Fly	pectoraux	epaules,triceps	autre	c
e1160	Spoto press	Spoto Press	pectoraux	epaules,triceps	barre	
e270	Développé couché avec barre et chaînes	Barbell Bench Press with Chains	pectoraux	epaules,triceps	barre	
sw-etirement-en-rotation-du-dos-a-genoux	Étirement en rotation du dos à genoux	Kneeling Back Rotation Stretch	dos	pectoraux	poids_corps	
sw-developpe-incline-avec-haltere-a-un-bras	Développé incliné avec haltère à un bras	One-Arm Dumbbell Incline Bench Press	pectoraux	epaules,triceps	haltere	
sw-developpe-couche-larsen-avec-barre	Développé couché Larsen avec barre	Barbell Larsen Press	pectoraux	epaules,triceps	barre	
sw-ecarte-couche-incline-avec-halteres	Écarté couché incliné avec haltères	Incline Dumbbell Chest Fly	pectoraux	epaules	haltere	
e10	Presse à pectoraux à la machine	Machine Chest Press	pectoraux	epaules,triceps	machine	
sw-developpe-couche-decline	Développé décliné à la machine	Decline Chest Press	pectoraux	epaules,triceps	machine	
sw-etirement-complet-du-corps	Étirement complet du corps	World’s Greatest Stretch	fessiers	dos	poids_corps	
sw-abduction-de-la-hanche-a-quatre-pattes-avec-extension-du-genou	Abduction de la hanche à quatre pattes avec extension du genou	Fire Hydrant Kick	fessiers	abdos,quadriceps	poids_corps	
sw-coquille-en-decubitus-lateral	Coquille en décubitus latéral	Clamshell	fessiers		poids_corps	
sw-etirement-en-figure-quatre-en-position-allongee	Étirement en figure quatre en position allongée	Lying Figure 4 Stretch	fessiers		poids_corps	T
sw-extension-de-la-hanche-debout-a-la-poulie	Extension de la hanche debout à la poulie	Standing Cable Hip Extension	fessiers	adducteurs,ischios,dos	poulie	
sw-extension-diagonale-de-la-hanche-a-la-poulie-jambe-tendue	Extension diagonale de la hanche à la poulie, jambe tendue	Cable Diagonal Kickback	fessiers	abdos,ischios,dos	poulie	
sw-hip-thrust-avec-kettlebell	Hip thrust avec kettlebell	Kettlebell Hip Thrust	fessiers	abdos,ischios,dos	kettlebell	
sw-hip-thrust-avec-mini-bande	Hip thrust avec mini bande	Mini Band Hip Thrust	fessiers	abdos,ischios,dos	elastique	
sw-pont-fessier-avec-elevation-alternee-des-genoux	Pont fessier avec élévation alternée des genoux	Glute Bridge March	fessiers	abdos,ischios,dos	poids_corps	
sw-releve-de-bassin-unilateral-avec-halteres	Relevé de bassin unilatéral	Single Leg Hip Thrust	fessiers	abdos,ischios,dos	poids_corps	
sw-rotation-du-rachis-en-position-assise	Rotation du rachis en position assise	Seated Spinal Twist	fessiers	abdos,dos	poids_corps	T
sw-rotation-externe-de-la-hanche-en-position-assise	Rotation externe de la hanche en position assise	Seated Hip External Rotation	fessiers	abdos,quadriceps	poids_corps	
sw-ecarte-couche-a-la-poulie	Écarté couché à la poulie	Lying Cable Fly	pectoraux	epaules	poulie	
sw-pompes-avec-bande-de-resistance	Pompes avec bande de résistance	Resistance Band Push-Up	pectoraux	epaules,triceps	elastique	
sw-pompes-avec-claquement	Pompes avec claquement	Clap Push-Up	pectoraux	abdos,epaules,triceps	poids_corps	
sw-ecarte-incline-debout-avec-bande-elastique	Écarté incliné debout avec bande élastique	Standing Incline Band Chest Fly	pectoraux		elastique	
sw-ecarte-a-la-poulie-haute-vers-basse-a-un-bras	Écarté à la poulie haute vers basse à un bras	One-Arm High-to-Low Cable Fly	pectoraux		poulie	
sw-pompes-archer	Pompes archer	Archer Push-Up	pectoraux	abdos,biceps,epaules,triceps	poids_corps	
e1219	Étirement de la poitrine dans l'encadrement de la porte	Doorway Chest Stretch	pectoraux	epaules	poids_corps	T
e4	Développé couché avec haltères	Dumbbell Bench Press	pectoraux	abdos,epaules,triceps	haltere	
sw-developpe-incline-marteau	Développé incliné marteau	Incline Hammer Chest Press	pectoraux	epaules,triceps	machine	
sw-planche-inclinee	Planche inclinée	Lean Planche	epaules	abdos,dos,biceps,avant_bras,triceps,pectoraux	poids_corps	T
sw-developpe-unilateral-en-travers-du-corps	Développé unilatéral en travers du corps	Cross Body One-Arm Strength Press	pectoraux	triceps,epaules	machine	
e16	Dips pour les pectoraux	Chest Dips	pectoraux	epaules,triceps	poids_corps	
e1111	Développé couché au sol à un bras avec kettlebell	Kettlebell One Arm Floor Press	pectoraux	triceps,epaules	kettlebell	
sw-pression-debout-circulaire	Press around à la poulie	Cable Press Around	pectoraux	triceps	poulie	
sw-etirement-de-la-poitrine-avec-les-coudes-ecartes	Étirement de la poitrine avec les coudes écartés	Elbow Out Chest Stretch	pectoraux		poids_corps	T
sw-developpe-couche-prise-marteau	Développé couché à la machine	Lying Chest Press	pectoraux	epaules,triceps	machine	
sw-touche-d-x27-epaule	Touche d'épaule	Shoulder Tap	abdos	triceps,epaules,pectoraux	poids_corps	
sw-atomic-sit-up	Atomic sit-up	Atomic Sit-Up	abdos	quadriceps	poids_corps	
sw-bascule-en-position-creuse	Bascule en position creuse	Hollow Rock	abdos	quadriceps,epaules	poids_corps	T
sw-ciseaux-horizontaux	Ciseaux horizontaux	Horizontal Scissor Kicks	abdos	adducteurs,fessiers,quadriceps	poids_corps	
sw-crunch-avec-rotation	Crunch avec rotation	Twisting Crunch	abdos		poids_corps	
sw-crunch-avec-toucher-des-orteils	Crunch avec toucher des orteils	Toe Touch Crunch	abdos	quadriceps	poids_corps	
sw-elevation-des-jambes-allonge-sur-banc-plat	Élévation des jambes allongé sur banc plat	Flat Bench Lying Leg Raise	abdos	adducteurs,quadriceps	autre	
sw-flexion-laterale-debout-avec-montee-de-genou	Flexion latérale debout avec montée de genou	Standing Oblique Crunch	abdos	fessiers,quadriceps	poids_corps	
sw-flexion-laterale-du-tronc-a-45-degres	Flexion latérale du tronc à 45 degrés	45-Degree Side Bend	abdos	dos,fessiers	poids_corps	
sw-hundred-en-v-pilates	Hundred en V (pilates)	Pilates Hundred in V Position	abdos	adducteurs,dos,quadriceps	poids_corps	T
sw-lancer-rotatif-avec-medecine-ball	Lancer rotatif avec médecine-ball	Medicine Ball Rotational Throw	abdos	adducteurs,pectoraux,dos	autre	
sw-maintien-des-jambes-relevees-sur-banc	Maintien des jambes relevées sur banc	Six-Inch Hold	abdos	quadriceps	autre	T
sw-maintien-pallof-contre-un-mur	Maintien Pallof contre un mur	Wall Pallof Hold	abdos	adducteurs,pectoraux,dos	poids_corps	T
sw-marche-de-l-ours	Marche de l'ours	Bear Crawl	abdos	ischios,pectoraux,mollets	poids_corps	T
sw-planche-a-genoux	Planche à genoux	Kneeling Plank	abdos	pectoraux,fessiers,quadriceps	poids_corps	T
sw-planche-avec-ouverture-et-fermeture-des-jambes-en-saut	Planche avec ouverture et fermeture des jambes en saut	Plank Jack	abdos	adducteurs,pectoraux,mollets	poids_corps	T
sw-planche-avec-passage-des-avant-bras-aux-mains	Planche avec passage des avant-bras aux mains	Plank Up-Down	abdos	pectoraux,fessiers,quadriceps	poids_corps	T
sw-planche-bras-tendus	Planche bras tendus	High Plank	abdos	pectoraux,mollets,fessiers	poids_corps	T
sw-planche-haute-avec-elevation-alternee-des-jambes	Planche haute avec élévation alternée des jambes	Plank Alternating Leg Lift	abdos	ischios,pectoraux,mollets	poids_corps	T
sw-planche-laterale-avec-elevation-de-la-hanche	Planche latérale avec élévation de la hanche	Side Plank Hip Raise	abdos	dos,fessiers,epaules	poids_corps	T
sw-redressement-assis-au-ghd	Redressement assis au GHD	GHD Sit-Up	abdos	quadriceps	poids_corps	
sw-releve-de-buste-avec-developpe-de-disque	Relevé de buste avec développé de disque	Otis-Up	abdos	dos,pectoraux,quadriceps	autre	
sw-releve-de-buste-sur-banc-decline	Relevé de buste sur banc décliné	Decline Sit-Up	abdos	mollets,quadriceps	autre	
sw-releve-du-buste-avec-genoux-ramenes-a-la-poitrine	Relevé du buste avec genoux ramenés à la poitrine	Tuck-Up	abdos	quadriceps	poids_corps	
sw-releve-en-v	Relevé en V	V-Up	abdos		poids_corps	
sw-rotation-du-buste-assis-avec-elastique	Rotation du buste assis avec élastique	Band Seated Twist	abdos	pectoraux,epaules	elastique	
sw-rotations-des-hanches-en-planche	Rotations des hanches en planche	Plank Hip Dips	abdos	dos,fessiers,quadriceps	poids_corps	T
sw-rotations-des-jambes-tendues-en-position-allongee	Rotations des jambes tendues en position allongée	Lying Windshield Wipers	abdos	dos,quadriceps	poids_corps	
sw-squat-thrust	Squat thrust	Squat Thrust	abdos	pectoraux,mollets,fessiers	poids_corps	
sw-transfert-d-haltere-en-position-de-planche	Transfert d’haltère en position de planche	Dumbbell Plank Pull-Through	abdos	dos,pectoraux,fessiers	haltere	T
e292	Presse pectorale assise à la poulie	Seated Cable Chest Press	pectoraux	epaules,triceps	poulie	
e145	Pompes aux anneaux	Ring Push-Up	pectoraux	abdos,epaules,triceps	poids_corps	
sw-developpe-couche-a-un-bras-avec-haltere	Développé couché à un bras avec haltère	One-Arm Dumbbell Bench Press	pectoraux	epaules,triceps	haltere	
sw-pompes-larges-a-genoux	Pompes larges à genoux	Kneeling Wide Push-Up	pectoraux	epaules,triceps	poids_corps	
e6	Développé couché décliné avec haltères	Decline Dumbbell Bench Press	pectoraux	triceps,epaules	haltere	
sw-pompes-mains-larges	Pompes mains larges	Wide Push-Up	pectoraux	abdos,epaules,triceps	poids_corps	
sw-pompes-sur-poignees	Pompes sur poignées	Push-Up on Parallel Bars	pectoraux	epaules,triceps	poids_corps	
sw-developpe-couche-avec-bande-de-resistance	Développé couché avec bande de résistance	Bench Press With Resistance Band	pectoraux	epaules,triceps	barre	
sw-developpe-couche-avec-arret	Développé couché avec arrêt	Pin Bench Press	pectoraux	epaules,triceps	barre	
sw-presse-a-pectoraux-a-prise-marteau-sur-machine	Presse à pectoraux à prise marteau sur machine	Machine Chest Press Hammer Grip	pectoraux	triceps,epaules	machine	
e333	Développé couché décliné à la Smith machine	Decline Smith Bench Press	pectoraux	epaules,triceps	machine	
sw-ouverture-de-la-poitrine-en-position-debout	Ouverture de la poitrine en position debout	Standing Chest Opener	pectoraux		poids_corps	T
sw-coquille-thoracique-assise	Coquille thoracique assise	Seated Chest Clam	pectoraux		poids_corps	T
sw-ecarte-a-la-machine-pour-pectoraux	Écarté à la machine pour pectoraux	Machine Chest Fly	pectoraux	epaules	machine	
sw-presse-pectorale-a-la-machine	Presse pectorale à la machine	Plate-Loaded Chest Press	pectoraux	epaules,triceps	machine	
e1	Développé couché avec barre	Barbell Bench Press	pectoraux	triceps,epaules	barre	
sw-ecarte-avec-halteres-de-bas-en-haut	Écarté avec haltères de bas en haut	Dumbbell Low to High Fly	pectoraux	epaules	haltere	
sw-etirement-de-la-poitrine-avec-bras-flechis	Étirement de la poitrine avec bras fléchis	Bent Arm Chest Stretch	pectoraux		poids_corps	T
sw-pompes-sur-les-genoux	Pompes sur les genoux	Knee Push-Up	pectoraux	triceps,epaules	poids_corps	
sw-ecarte-couche-a-la-poulie-basse-haute	Écarté à la poulie basse	Low-to-High Cable Fly	pectoraux	epaules	poulie	
sw-pompe-sur-les-doigts	Pompe sur les doigts	Finger Push-Up	pectoraux	abdos,epaules,triceps	poids_corps	
e332	Écarté couché décliné avec haltères	Decline Dumbbell Fly	pectoraux	epaules	haltere	
sw-developpe-incline-a-la-machine-smith	Développé incliné à la Smith machine	Smith Incline Chest Press	pectoraux	epaules,triceps	machine	
e14	Pompes inclinées	Incline Push-Up	pectoraux	abdos,epaules,triceps	poids_corps	
sw-developpe-couche-a-la-cable	Développé couché au câble	Cable Bench Press	pectoraux	epaules,triceps	poulie	
e144	Pompes pondérées	Weighted Push-Up	pectoraux	triceps,epaules	poids_corps	C
sw-ecarte-couche-avec-halteres	Écarté couché avec haltères	Dumbbell Chest Fly	pectoraux		haltere	
sw-ecartes-poliquin	Écartés Poliquin	Poliquin Flyes	pectoraux	epaules	haltere	
sw-pompes-profondes-avec-halteres	Pompes profondes avec haltères	Dumbbell Deep Push Up	pectoraux	epaules,triceps	haltere	
sw-ecarte-couche-incline-a-la-poulie	Écarté couché incliné à la poulie	Incline Bench Cable Fly	pectoraux	epaules	poulie	
e77	Pompe diamant	Diamond Push-Up	triceps	pectoraux,epaules	poids_corps	
e143	Dips avec poids	Weighted Dips	triceps	pectoraux,epaules	poids_corps	C
sw-extension-des-triceps-a-la-poulie-inclinee	Extension des triceps à la poulie inclinée	Cable Incline Skull Crusher	triceps		poulie	
sw-extension-des-triceps-a-la-poulie-croisee	Extension des triceps à la poulie croisée	Cable Cross Triceps Extension	triceps		poulie	
sw-extension-des-triceps-a-la-poulie-prise-inversee	Extension des triceps à la poulie, prise inversée	Reverse Grip Cable Triceps Pushdown	triceps		poulie	
e17	Développé couché prise serrée	Close Grip Bench Press	triceps	pectoraux,epaules	barre	
sw-pompes-bras-croises	Pompes bras croisés	Cross Arms Push-Up	triceps	pectoraux,epaules	poids_corps	
sw-extension-triceps-a-un-haltere-debout	Extension triceps à un haltère debout	Standing One Dumbbell French Press	triceps		haltere	
sw-pompes-serrees-sur-les-genoux	Pompes serrées sur les genoux	Knee Close Grip Push-Up	triceps	abdos,pectoraux,epaules	poids_corps	
sw-extension-des-triceps-allonge-a-la-barre-ez	Extension des triceps allongé à la barre EZ	Lying EZ-Bar Triceps Extension	triceps		barre	
sw-developpe-couche-jm-smith	Développé couché prise serrée à la Smith machine	Close Grip Smith Bench Press	triceps	pectoraux,epaules	machine	
sw-pompe-inclinee-prise-serree	Pompe inclinée prise serrée	Incline Close Grip Push-Up	triceps	pectoraux,abdos,lombaires,epaules	poids_corps	
sw-extension-des-triceps-assis-a-la-barre-ez	Extension des triceps assis à la barre EZ	EZ-Bar Seated Triceps Extension	triceps		barre	
sw-pompe-cobra	Pompe cobra	Cobra Push-Up	pectoraux	abdos,trapezes,epaules,triceps	poids_corps	
sw-presse-tate	Presse Tate	Tate Press	triceps		haltere	
e1240	Étirement des triceps au-dessus de la tête	Overhead Triceps Stretch	triceps		poids_corps	T
sw-dips-sur-banc-avec-poids	Dips sur banc avec poids	Weighted Bench Dips	triceps	abdos,pectoraux,lombaires,epaules	poids_corps	C
sw-developpe-couche-incline-avec-halteres-prise-serree	Développé couché incliné avec haltères prise serrée	Close Grip Incline Dumbbell Bench Press	triceps	pectoraux,epaules	haltere	
sw-extensions-triceps	Barre au front	Lying Barbell Triceps Extension	triceps		barre	
sw-extension-des-triceps-a-la-poulie-en-position-couchee	Extension des triceps à la poulie en position couchée	Lying Cable Skull Crusher	triceps		poulie	
sw-pompes-pseudo-planche	Pompes pseudo-planche	Planche Push-Up	pectoraux	abdos,dos,epaules,triceps	poids_corps	
sw-extension-horizontale-du-triceps-debout-a-un-bras-avec-cable	Extension horizontale du triceps debout à un bras avec câble	One-Arm Cable Cross Body Triceps Extension	triceps		poulie	
sw-pompe-avec-extension-bras-jambe-opposes	Pompe avec extension bras-jambe opposés	Bird Dog Push-Up	pectoraux	abdos,dos,ischios,fessiers,epaules,triceps	poids_corps	
sw-pompes-prise-serree	Pompes prise serrée	Close Grip Push-Up	triceps	pectoraux,abdos,epaules	poids_corps	
sw-planche-grenouille	Planche grenouille	Frog Planche	epaules	abdos,dos,biceps,pectoraux,avant_bras,fessiers,triceps	poids_corps	T
sw-dips	Dips	Dips	triceps	pectoraux,epaules	poids_corps	
sw-pompes-triceps	Pompes triceps	Triceps Push-Up	triceps	pectoraux,epaules	poids_corps	
sw-extension-triceps-unilaterale-en-prise-inversee-a-la-poulie	Extension triceps unilatérale en prise inversée à la poulie	One-Arm Reverse Grip Triceps Cable Pushdown	triceps		poulie	
sw-extension-des-triceps-a-un-bras-a-la-poulie	Extension des triceps à un bras à la poulie	One-Arm Triceps Cable Pushdown	triceps		poulie	
sw-extension-des-triceps-a-la-poulie-haute	Extension triceps au-dessus de la tête à la poulie haute	High Pulley Overhead Triceps Extension	triceps		poulie	
e306	Extension des triceps au-dessus de la tête à la poulie basse	Cable Overhead Triceps Extension	triceps		poulie	
sw-kickback-assis-avec-haltere-a-un-bras	Kickback assis avec haltère à un bras	One-Arm Dumbbell Seated Kickback	triceps		haltere	
sw-extension-des-triceps-a-la-barre-ez	Extension des triceps à la poulie, barre EZ	EZ-Bar Tricep Pushdown	triceps		poulie	
sw-dips-triceps-assis-sur-banc	Dips triceps assis sur banc	Seated Triceps Bench Dip	triceps	abdos,pectoraux,lombaires,epaules	poids_corps	
e1136	Dips aux anneaux	Ring Dips	pectoraux	epaules,triceps	poids_corps	
sw-developpe-landmine-a-deux-mains	Développé landmine à deux mains	Two-Arm Landmine Press	pectoraux	abdos,epaules,triceps	barre	
sw-around-the-world-couche-avec-halteres	Around the world couché avec haltères	Dumbbell Around the World	pectoraux	dos,biceps,epaules	haltere	
sw-coups-de-poing-alternes	Coups de poing alternés	Alternating Punches	pectoraux	abdos,dos,epaules	poids_corps	
sw-developpe-couche-a-la-barre-avec-prise-large	Développé couché à la barre avec prise large	Barbell Wide Grip Bench Press	pectoraux	epaules,triceps	barre	
sw-developpe-couche-a-la-barre-en-prise-supination	Développé couché à la barre en prise supination	Barbell Reverse Grip Bench Press	pectoraux	biceps,avant_bras,epaules	barre	
sw-developpe-couche-a-la-barre-vers-le-cou	Développé couché à la barre vers le cou	Barbell Guillotine Bench Press	pectoraux	epaules,triceps	barre	
sw-developpe-couche-avec-pause	Développé couché avec pause	Paused Bench Press	pectoraux	epaules,triceps	poids_corps	
sw-developpe-debout-avec-bande-elastique	Développé debout avec bande élastique	Band Standing Chest Press	pectoraux	abdos,epaules,triceps	elastique	
sw-developpe-pectoral-en-suspension	Développé pectoral en suspension	Suspension Chest Press	pectoraux	abdos,epaules,triceps	poids_corps	
sw-ecarte-a-un-bras-de-bas-en-haut-avec-cable	Écarté à un bras de bas en haut avec câble	One-Arm Low-to-High Cable Fly	pectoraux	epaules	poulie	
sw-etirement-en-ouverture-de-livre	Étirement en ouverture de livre	Open Book Stretch	pectoraux	abdos,dos,epaules	poids_corps	T
sw-marche-des-mains-avec-pompe	Marche des mains avec pompe	Inchworm Push-Up	pectoraux	abdos,ischios,mollets	poids_corps	T
sw-pompe-avec-protraction-des-omoplates	Pompe avec protraction des omoplates	Push-Up Plus	pectoraux	abdos,dos,epaules	poids_corps	
sw-pompe-hindoue-modifiee	Pompe hindoue modifiée	Modified Hindu Push-Up	pectoraux	abdos,dos,ischios	poids_corps	
sw-pompe-pliometrique	Pompe pliométrique	Plyometric Push-Up	pectoraux	abdos,epaules,triceps	poids_corps	
sw-pompe-suivie-d-une-planche-laterale	Pompe suivie d’une planche latérale	Push-Up to Side Plank	pectoraux	abdos,fessiers,epaules	poids_corps	T
sw-pompes-avec-decollement-des-mains	Pompes avec décollement des mains	Hand-Release Push-Up	pectoraux	abdos,dos,epaules	poids_corps	
sw-pompes-contre-le-mur	Pompes contre le mur	Wall Push-Up	pectoraux	abdos,epaules,triceps	poids_corps	
sw-rotation-interne-de-l-epaule-a-la-poulie	Rotation interne de l'épaule à la poulie	Cable Internal Rotation	pectoraux	dos,epaules	poulie	
sw-planche-groupee-aux-anneaux	Planche groupée aux anneaux	Ring Tuck Planche	pectoraux	abdos,dos,biceps	autre	T
e1103	Extension des triceps avec haltères allongé	Dumbbell Lying Triceps Extension	triceps		haltere	
sw-extension-des-triceps-en-suspension	Extension des triceps en suspension	Suspension Triceps Extension	triceps		autre	c
sw-extension-des-triceps-a-la-barre-droite-en-position-couchee	Extension des triceps à la barre droite en position couchée	Barbell Triceps Pullover	triceps	dos,pectoraux	barre	
e1142	Extension des triceps assis avec haltères	Dumbbell Seated Triceps Extension	triceps		haltere	
e76	Extension des triceps à la machine	Machine Triceps Extension	triceps		machine	
e1178	Extension des triceps à la poulie avec barre en V	Triceps Pushdown V-Bar	triceps		poulie	
e1003	Dips assistés à la machine	Assisted Machine Dips	triceps	pectoraux,epaules	machine	
sw-developpe-couche-prise-serree-a-la-machine-smith	Développé JM à la Smith machine	JM Press on Smith	triceps	pectoraux,epaules	machine	
sw-extension-des-triceps-a-la-poulie-haute-barre	Extension triceps au-dessus de la tête à la poulie (barre)	Overhead Cable Triceps Extension (Bar)	triceps		poulie	
sw-extensions-a-la-poulie	Extension des triceps à la poulie, barre droite	Cable Triceps Pushdown	triceps		poulie	
sw-extension-des-triceps-a-la-barre-au-dessus-de-la-tete-en-position-debout	Extension des triceps à la barre au-dessus de la tête en position debout	Standing Overhead Barbell Triceps Extension	triceps		barre	
sw-extension-triceps-katana	Extension triceps katana	Katana Triceps Extension	triceps		poulie	
sw-developpe-couche-decline-a-la-barre	Barre au front sur banc décliné	Decline Barbell French Press	triceps		barre	
e177	Kickback triceps à la poulie	Triceps Cable Kickback	triceps		poulie	
sw-muscle-up-avec-charge	Muscle-up avec charge	Weighted Muscle-Up	dos	biceps,pectoraux,epaules,triceps	poids_corps	C
sw-muscle-up	Muscle-up	Muscle-up	dos	biceps,pectoraux,epaules,triceps	poids_corps	
sw-marche-avec-sac-de-sable-en-etreinte	Marche avec sac de sable en étreinte	Sandbag Bear Hug Carry	dos	abdos,biceps,avant_bras	autre	T
sw-montee-a-la-corde	Montée à la corde	Rope Climb	dos	abdos,adducteurs,biceps	autre	
sw-traction-a-un-bras	Traction à un bras	One-Arm Pull-Up	dos	abdos,biceps,avant_bras	poids_corps	
sw-traction-en-supination-avec-elastique	Traction en supination avec élastique	Band-Assisted Chin-Up	dos	biceps,avant_bras,epaules	elastique	
sw-ange-des-neiges-inverse	Ange des neiges inversé	Reverse Snow Angel	dos	ischios,fessiers,epaules	poids_corps	
sw-elevation-en-w-en-decubitus-ventral	Élévation en W en décubitus ventral	Prone W Raise	dos	epaules	poids_corps	
sw-etirement-des-rotateurs-externes-de-l-epaule-sur-le-cote	Étirement des rotateurs externes de l’épaule sur le côté	Sleeper Stretch	dos	epaules	poids_corps	T
sw-etirement-du-grand-dorsal-a-genoux-un-bras-tendu	Étirement du grand dorsal à genoux, un bras tendu	Kneeling Lat Stretch	dos	abdos,triceps	poids_corps	T
sw-extension-cervicale-avec-harnais-de-tete	Extension cervicale avec harnais de tête	Head Harness Neck Extension	dos		poids_corps	
sw-extension-cervicale-en-decubitus-ventral-avec-charge	Extension cervicale en décubitus ventral avec charge	Weighted Lying Neck Extension	dos		poids_corps	
sw-kroc-row-avec-haltere	Kroc row avec haltère	Dumbbell Kroc Row	dos	abdos,biceps,avant_bras	haltere	
sw-levier-avant-groupe	Levier avant groupé	Tuck Front Lever	dos	abdos,biceps,pectoraux	poids_corps	T
sw-rotation-externe-de-l-epaule-a-la-poulie	Rotation externe de l'épaule à la poulie	Cable External Rotation	dos	epaules	poulie	
sw-rotation-externe-debout-avec-bande-elastique	Rotation externe debout avec bande élastique	Band Standing External Rotation	dos	epaules	elastique	
sw-rowing-arriere-d-epaules-a-la-poulie	Rowing arrière d'épaules à la poulie	Cable Rear Delt Row	dos	biceps,avant_bras,epaules	poulie	
sw-rowing-avec-haltere-sur-banc-jambe-opposee-tendue	Rowing avec haltère sur banc, jambe opposée tendue	Dumbbell Bird Dog Row	dos	abdos,ischios,biceps	haltere	
sw-rowing-gorille-avec-kettlebells	Rowing gorille avec kettlebells	Kettlebell Gorilla Row	dos	abdos,ischios,biceps	kettlebell	
sw-rowing-inverse-sous-une-table	Rowing inversé sous une table	Table Inverted Row	dos	biceps,avant_bras,fessiers	poids_corps	
sw-rowing-penche-avec-elastique	Rowing penché avec élastique	Band Bent Over Row	dos	biceps,avant_bras,epaules	elastique	
sw-tirage-de-traineau-a-la-corde	Tirage de traîneau à la corde	Sled Rope Pull	dos	abdos,ischios,biceps	autre	
sw-tirage-haut-a-la-poulie	Tirage haut à la poulie	Cable High Row	dos	biceps,avant_bras,epaules	poulie	
sw-tirage-unilateral-a-la-poulie-en-demi-genou	Tirage unilatéral à la poulie en demi-genou	One-Arm Cable Half-Kneeling Lat Pulldown	dos	epaules	poulie	
sw-tirage-vertical-en-decubitus-ventral	Tirage vertical en décubitus ventral	Prone Lat Pulldown	dos	epaules	poids_corps	
sw-traction-archer	Traction archer	Archer Pull-Up	dos	abdos,biceps,avant_bras	poids_corps	
sw-traction-avec-saut	Traction avec saut	Jumping Pull-Up	dos	ischios,biceps,avant_bras	poids_corps	
sw-traction-en-l	Traction en L	L Pull-Up	dos	biceps,avant_bras,epaules	poids_corps	
sw-traction-en-supination-assistee	Traction en supination assistée	Assisted Chin-Up	dos	biceps,avant_bras,epaules	poids_corps	
sw-ecarte-arriere-avec-bande-elastique	Écarté arrière avec bande élastique	Band Pull-Apart	dos	epaules	elastique	
sw-elevation-en-t-en-decubitus-ventral	Élévation en T en décubitus ventral	Prone T Raise	dos	epaules	poids_corps	
sw-elevation-en-y-en-decubitus-ventral	Élévation en Y en décubitus ventral	Prone Y Raise	dos	epaules	poids_corps	
sw-face-pull-penche-avec-halteres	Face pull penché avec haltères	Dumbbell Bent Over Face Pull	dos	biceps,avant_bras,epaules	haltere	
sw-marche-avec-haltere-au-dessus-de-la-tete-a-un-bras	Marche avec haltère au-dessus de la tête à un bras	Dumbbell Single-Arm Overhead Carry	dos	abdos,pectoraux,mollets	haltere	T
sw-natation-en-crawl	Natation en crawl	Front Crawl Swimming	dos	abdos,ischios,biceps	poids_corps	T
sw-rotations-controlees-des-epaules-en-decubitus-ventral	Rotations contrôlées des épaules en décubitus ventral	Prone Shoulder CARs	dos	epaules,triceps	poids_corps	
sw-tirage-facial-aux-sangles-de-suspension	Tirage facial aux sangles de suspension	Suspension Face Pull	dos	biceps,avant_bras,epaules	poids_corps	
sw-tirage-haut-a-la-barre-depuis-la-suspension	Tirage haut à la barre depuis la suspension	Barbell Hang High Pull	dos	abdos,ischios,biceps	barre	
sw-nageurs-superman	Nageurs Superman	Superman Swimmers	dos	abdos,ischios,fessiers	poids_corps	
sw-souleve-de-terre-sumo-avec-tirage-court	Soulevé de terre sumo avec tirage court	Sumo Deadlift with Short Pull	dos	abdos,adducteurs,ischios	poids_corps	
sw-arrache-a-un-bras-avec-kettlebell	Arraché à un bras avec kettlebell	Kettlebell Snatch	dos	abdos,adducteurs,ischios	kettlebell	
sw-epaule-musculaire	Épaulé musclé	Muscle Clean	dos	abdos,adducteurs,ischios	poids_corps	
sw-muscle-up-avec-assistance-par-bande-elastique	Muscle-up avec assistance par bande élastique	Band Assisted Muscle-Up	dos	biceps,avant_bras,pectoraux	elastique	
sw-developpe-californien	Développé californien	California Press	triceps	dos,pectoraux	barre	
sw-extension-des-triceps-au-dessus-de-la-tete-avec-bande-elastique	Extension des triceps au-dessus de la tête avec bande élastique	Overhead Band Triceps Extension	triceps		elastique	
sw-extension-des-triceps-a-la-barre-sur-banc-incline	Extension des triceps à la barre sur banc incliné	Incline Barbell Triceps Extension	triceps		barre	
sw-pompe-diamant-en-declinaison	Pompe diamant en déclinaison	Decline Diamond Push-Up	triceps	pectoraux,epaules	poids_corps	
sw-extension-des-triceps-a-la-poulie-horizontale-assis	Extension triceps assis à la poulie haute	Seated Cable Horizontal French Press	triceps		poulie	
sw-pompe-en-planche-complete	Pompe en planche complète	Full Planche Push-Up	epaules	abdos,dos,ischios,biceps,avant_bras,pectoraux,fessiers,triceps	poids_corps	
sw-curl-marteau-et-developpe-avec-halteres	Curl marteau et développé avec haltères	Dumbbell Hammer Curl to Press	epaules	abdos,dos,biceps	haltere	
sw-cercle-de-bras	Cercle de bras	Arm Circle	epaules		poids_corps	
sw-developpe-bradford-avec-barre	Développé Bradford avec barre	Barbell Bradford Press	epaules	dos,pectoraux,triceps	barre	
sw-developpe-des-epaules-a-la-machine-a-disques	Développé des épaules à la machine à disques	Plate-Loaded Shoulder Press	epaules	dos,pectoraux,triceps	machine	
sw-developpe-en-y-avec-bande-elastique	Développé en Y avec bande élastique	Resistance Band Y Press	epaules	abdos,dos,triceps	elastique	
sw-developpe-epaules-debout-aux-poulies	Développé épaules debout aux poulies	Standing Cable Shoulder Press	epaules	abdos,dos,pectoraux	poulie	
sw-developpe-pousse-a-un-bras-avec-kettlebell	Développé poussé à un bras avec kettlebell	One-Arm Kettlebell Push Press	epaules	abdos,dos,pectoraux	kettlebell	
sw-developpe-viking-a-la-barre-landmine	Développé Viking à la barre landmine	Landmine Viking Press	epaules	abdos,dos,pectoraux	barre	
sw-developpe-z-avec-barre	Développé Z avec barre	Barbell Z Press	epaules	abdos,dos,pectoraux	barre	
sw-developpe-z-avec-halteres	Développé Z avec haltères	Dumbbell Z Press	epaules	abdos,dos,pectoraux	haltere	
sw-elevation-frontale-avec-kettlebells	Élévation frontale avec kettlebells	Kettlebell Front Raise	epaules	dos,pectoraux,avant_bras	kettlebell	
sw-elevation-laterale-avec-haltere-en-inclinaison-laterale	Élévation latérale avec haltère en inclinaison latérale	Dumbbell Lean-Away Lateral Raise	epaules	dos,pectoraux	haltere	
sw-elevation-laterale-unilaterale-a-la-poulie	Élévation latérale unilatérale à la poulie	One-Arm Cable Lateral Raise	epaules		poulie	
sw-equilibre-sur-les-mains-sans-appui	Équilibre sur les mains sans appui	Freestanding Handstand	epaules	abdos,dos,pectoraux	poids_corps	T
sw-marche-au-mur	Marche au mur	Wall Walk	epaules	abdos,dos,pectoraux	poids_corps	T
sw-marche-en-equilibre-sur-les-mains	Marche en équilibre sur les mains	Handstand Walk	epaules	abdos,dos,pectoraux	poids_corps	T
sw-oiseau-assis-avec-halteres	Oiseau assis avec haltères	Seated Bent Over Dumbbell Lateral Raise	epaules	dos	haltere	
sw-pompe-en-equilibre-sur-les-mains-en-kipping	Pompe en équilibre sur les mains en kipping	Kipping Handstand Push-Up	epaules	abdos,dos,pectoraux	poids_corps	
sw-rowing-menton-avec-kettlebell	Rowing menton avec kettlebell	Kettlebell Upright Row	epaules	dos,biceps,avant_bras	kettlebell	
sw-extension-des-triceps-avec-halteres-sur-banc-incline	Extension des triceps avec haltères sur banc incliné	Incline Dumbbell Triceps Extension	triceps		haltere	
sw-extension-des-triceps-a-deux-bras-a-la-poulie	Kickback triceps à deux bras à la poulie	Cable Double-Arm Tricep Kickback	triceps		poulie	
sw-pompes-diamant-sur-les-genoux	Pompes diamant sur les genoux	Knee Diamond Push-Up	triceps	pectoraux,epaules	poids_corps	
sw-extension-des-triceps-avec-bande-elastique	Extension des triceps avec bande élastique	Band Triceps Pushdown	triceps		elastique	
sw-presse-a-triceps-a-la-machine	Presse à triceps à la machine	Seated Dip Machine	triceps	pectoraux,epaules	machine	
sw-extension-triceps-unilaterale-au-dessus-de-la-tete	Extension triceps unilatérale au-dessus de la tête	One-Arm Overhead Triceps Extension	triceps		haltere	
sw-pompe-inversee	Pompe inversée	Reverse Hand Push-Up	triceps	abdos,biceps,avant_bras,pectoraux,epaules	poids_corps	
e69	Extension des triceps à la corde	Rope Triceps Pushdown	triceps		poulie	
sw-developpe-couche-jm	Développé couché JM	JM Press	triceps	pectoraux,epaules	poids_corps	
sw-dips-assistes-avec-elastique	Dips assistés avec élastique	Band-Assisted Dip	triceps	pectoraux,epaules	elastique	
sw-dips-entre-deux-bancs-pieds-sureleves	Dips entre deux bancs, pieds surélevés	Feet-Elevated Bench Dip	triceps	abdos,pectoraux,epaules	autre	
sw-dips-sur-chaise	Dips sur chaise	Chair Dip	triceps	abdos,pectoraux,dos	poids_corps	T
sw-equilibre-sur-les-coudes	Équilibre sur les coudes	Elbow Lever	triceps	abdos,dos,ischios	poids_corps	T
sw-extension-triceps-a-un-bras-a-la-poulie	Extension triceps à un bras à la poulie	One-Arm Cable Triceps Pushdown	triceps		poulie	
sw-maintien-en-appui-sur-anneaux	Maintien en appui sur anneaux	Ring Support Hold	triceps	abdos,dos,biceps	autre	T
"""#

    static let retires = #"""
e1001	Tractions archer	Archer Pull Ups	dos	biceps,avant_bras,epaules	poids_corps	
e1002	Pompes archer	Archer Push Ups	pectoraux	epaules,abdos,triceps	poids_corps	
e1006	Pike sur ballon de stabilité	Ball Pike	abdos	epaules	autre	
e1007	Tractions assistées avec élastique	Band Assisted Pull Ups	dos	biceps,avant_bras,epaules	elastique	
e1008	Écarté arrière élastique	Band Pull Apart	epaules	dos,trapezes	elastique	
e1009	Clamshell élastique	Banded Clamshell	fessiers		elastique	
e1010	Fire hydrant élastique	Banded Fire Hydrant	fessiers		elastique	
e1011	Hip thrust à genoux élastique	Banded Kneeling Hip Thrust	fessiers	ischios	elastique	
e1016	Adduction de hanche debout élastique	Banded Standing Hip Adduction	adducteurs		elastique	
e1017	Marche sumo élastique	Banded Sumo Walk	fessiers	quadriceps	elastique	
e1019	Slam à deux bras à la corde ondulatoire	Battle Rope Double Slam	cardio	epaules,dos,abdos	autre	
e1020	Tirage nuque à la poulie	Behind-the-Neck Lat Pulldown	dos	epaules,trapezes	poulie	
e1022	Relevé de genoux sur banc	Bench Leg Pull-In	abdos		poids_corps	
e1023	Posture du bateau (yoga)	Boat Pose	abdos	lombaires,quadriceps	poids_corps	
e1024	Posture de l'arc (yoga)	Bow Pose	lombaires	fessiers,ischios,pectoraux	poids_corps	
e1027	Relevé de jambes à la chaise romaine	Captain's Chair Leg Raise	abdos		poids_corps	
e1028	Posture de la chaise (yoga)	Chair Pose	quadriceps	fessiers,epaules,lombaires	poids_corps	
e1029	Curl barre en triche	Cheat Curl	biceps	avant_bras,lombaires	barre	
e1030	Rétraction cervicale (chin tuck)	Chin Tuck Hold	trapezes	dos	poids_corps	
e1032	Clamshell	Clamshells	fessiers		poids_corps	
e1033	Clamshell isométrique	Clamshell Hold	fessiers		poids_corps	
e1034	Pompes claquées	Clap Push-Ups	pectoraux	triceps	poids_corps	
e1035	Épaulé-jeté	Clean and Jerk	epaules	fessiers,quadriceps,trapezes	barre	
e1036	Tractions prise serrée	Close-Grip Pull-Ups	dos	biceps	poids_corps	
e1037	Pompes prise serrée	Close Grip Push Ups	triceps	pectoraux,epaules	poids_corps	
e1038	Cocoon	Cocoons	abdos		poids_corps	
e1039	Squat cosaque	Cossack Squat	quadriceps	fessiers,adducteurs,ischios	poids_corps	
e1040	Dips position crabe	Crab Dips	triceps	epaules,fessiers,pectoraux	poids_corps	
e1041	Fente croissant (yoga)	Crescent Lunge	quadriceps	fessiers,lombaires	poids_corps	
e1042	Crunch croisé	Cross-Body Crunch	abdos		poids_corps	
e1043	Posture du corbeau (yoga)	Crow Pose	epaules	triceps,abdos	poids_corps	
e1045	Posture du danseur (yoga)	Dancer Pose	quadriceps	fessiers,lombaires	poids_corps	
e1047	Soulevé de terre roumain kickstand haltère	Dumbbell Kickstand Deadlift	ischios	fessiers,adducteurs,lombaires	haltere	
e1048	Pompes en déficit	Deficit Push Ups	pectoraux	epaules,triceps	poids_corps	
e1050	Posture du dauphin	Dolphin Pose	epaules	ischios,dos	poids_corps	
e1051	Soulevé de terre kickstand haltères	Double Dumbbell Kickstand Deadlift	ischios	adducteurs,lombaires	haltere	
e1052	Marche overhead double haltères	Double Dumbbell Overhead Carry	epaules	triceps,trapezes,abdos	haltere	
e1053	Curl biceps kettlebell (double)	Double Kettlebell Bicep Curl	biceps	avant_bras	kettlebell	
e1054	Clean kettlebell (double)	Double Kettlebell Clean	ischios	trapezes,lombaires,epaules	kettlebell	
e1055	Clean kettlebell départ arrêté (double)	Double Kettlebell Dead Clean	ischios	lombaires,quadriceps,trapezes	kettlebell	
e1056	Snatch fractionné départ arrêté kettlebell (double)	Double Kettlebell Dead Split Snatch	epaules	trapezes,ischios,quadriceps	kettlebell	
e1057	Jerk kettlebell (double)	Double Kettlebell Jerk	epaules	fessiers,trapezes,triceps	kettlebell	
e1058	Développé militaire kettlebell (double)	Double Kettlebell Overhead Press	epaules	abdos,dos,trapezes	kettlebell	
e1059	Push press kettlebell (double)	Double Kettlebell Push Press	epaules	fessiers,quadriceps,triceps	kettlebell	
e1060	Rowing kettlebell buste penché (double)	Double Kettlebell Row	dos	biceps,lombaires,trapezes	kettlebell	
e1061	Jerk fractionné kettlebell (double)	Double Kettlebell Split Jerk	epaules	fessiers,trapezes,triceps	kettlebell	
e1062	Chien tête en bas, genou à la poitrine	Downward Dog Knee Tuck	abdos	epaules,dos	poids_corps	
e1063	Chien tête en bas, montée de genou	Downward Dog to Knee Drive	abdos	epaules,fessiers,dos	poids_corps	
e1064	Chien tête en bas vers planche	Downward Dog to Plank	epaules	ischios,dos,trapezes	poids_corps	
e1065	Chien tête en bas vers chien tête en haut	Downward Dog to Upward Dog	epaules	pectoraux,dos,triceps	poids_corps	
e1067	Moulin à vent haltère (windmill)	Dumbbell Windmill	abdos	epaules,fessiers,ischios	haltere	
e1068	Posture de l'aigle	Eagle Pose	fessiers	epaules,trapezes	poids_corps	
e1069	Posture de l'angle latéral étendu	Extended Side Angle Pose	abdos	adducteurs,fessiers	poids_corps	
e1070	Élévation frontale barre EZ	EZ-Bar Front Raise	epaules	dos	barre	
e1071	Rowing menton barre EZ	EZ-Bar Upright Row	epaules	biceps	barre	
e1072	Pull-over kettlebell au sol	Floor Kettlebell Pullover	dos	triceps	kettlebell	
e1075	Posture de la demi-lune	Half Moon Pose	fessiers	lombaires,quadriceps	poids_corps	
e1076	Hang clean barre (clean suspendu)	Hang Clean	trapezes	epaules,lombaires,ischios	barre	
e1077	Pike suspendu à la barre	Hanging Pike	abdos	avant_bras,dos,quadriceps	poids_corps	
e1078	Squat talons surélevés barre	Heel-Elevated Squat	quadriceps	adducteurs,lombaires,ischios	barre	
e1079	Talons-fesses (heel flicks)	Heel Flicks	cardio	mollets,fessiers,quadriceps	poids_corps	
e1080	Marche talon-pointe (équilibre)	Heel-to-Toe Walk	mollets	quadriceps,abdos	poids_corps	
e1081	Montées de genoux (high knees)	High Knees	cardio	mollets,abdos	poids_corps	
e1082	Human flag (drapeau humain)	Human Flag	dos	epaules,abdos,triceps	poids_corps	
e1083	Marche inclinée sur tapis de course	Incline Treadmill Walk	cardio	mollets,ischios	machine	
e1084	Flexion latérale isométrique de la nuque	Isometric Neck Lateral Flexion	trapezes		poids_corps	
e1087	Développé kettlebell au sol	Kettlebell Floor Press	pectoraux	epaules,triceps	kettlebell	
e1088	Fente gobelet kettlebell	Kettlebell Goblet Lunge	quadriceps	fessiers,ischios	kettlebell	
e1089	Halo kettlebell	Kettlebell Halo	epaules	trapezes	kettlebell	
e1090	Soulevé de terre kickstand kettlebell	Kettlebell Kickstand Deadlift	ischios	adducteurs,lombaires	kettlebell	
e1091	Fente avec développé kettlebell	Kettlebell Lunge Press	quadriceps	ischios,abdos,triceps	kettlebell	
e1092	Fente arrière déportée avec développé kettlebell	Kettlebell Offset Reverse Lunge and Press	quadriceps	ischios,abdos,triceps	kettlebell	
e1093	Extension triceps kettlebell au-dessus de la tête	Kettlebell Overhead Tricep Extension	triceps		kettlebell	
e1094	Pull-over kettlebell	Kettlebell Pullover	dos	triceps	kettlebell	
e1095	Fente latérale rotative kettlebell	Kettlebell Rotational Lunge	quadriceps	fessiers,ischios,abdos	kettlebell	
e1096	Shrug kettlebell	Kettlebell Shrug	trapezes	avant_bras	kettlebell	
e1097	Svend press kettlebell	Kettlebell Svend Press	pectoraux	epaules,triceps	kettlebell	
e1098	Turkish get-up kettlebell	Kettlebell Turkish Get Ups	epaules	abdos,quadriceps,triceps	kettlebell	
e1100	Pompes sur les genoux	Knee Push Ups	pectoraux	epaules,abdos,triceps	poids_corps	
e1102	Posture de la sauterelle (Locust Pose)	Locust Pose	lombaires	ischios,epaules	poids_corps	
e1106	Muscle-up	Muscle Ups	dos	epaules,biceps,pectoraux	poids_corps	
e1107	Tractions prise neutre	Neutral Grip Pull Ups	dos	biceps,avant_bras	poids_corps	
e1108	Curl biceps kettlebell à un bras	One Arm Kettlebell Bicep Curl	biceps	avant_bras	kettlebell	
e1109	Développé kettlebell bottoms-up à un bras	One-Arm Kettlebell Bottoms-Up Press	epaules	avant_bras,pectoraux,triceps	kettlebell	
e1110	Développé kettlebell au sol en pont fessier à un bras	One Arm Kettlebell Floor Glute Bridge Press	pectoraux	epaules,ischios,triceps	kettlebell	
e1112	Squat avant kettlebell à un bras	One Arm Kettlebell Front Squat	quadriceps	lombaires,ischios,abdos	kettlebell	
e1113	Push press kettlebell à un bras	One Arm Kettlebell Push Press	epaules	fessiers,quadriceps,triceps	kettlebell	
e1114	Développé militaire kettlebell à un bras	One Arm Kettlebell Shoulder Press	epaules	abdos,trapezes,triceps	kettlebell	
e1115	Kickback triceps kettlebell à un bras	One-Arm Kettlebell Tricep Kickback	triceps	epaules	kettlebell	
e1117	Pilates - coup de pied latéral à genoux	Pilates Kneeling Side Kick	fessiers	abdos	poids_corps	
e1118	Pilates - leg pull back (planche inversée jambe levée)	Pilates Leg Pull Back	fessiers	ischios,epaules,triceps	poids_corps	
e1119	Pilates - leg pull front (planche jambe levée)	Pilates Leg Pull Front	abdos	epaules,lombaires	poids_corps	
e1120	Pilates - roll over	Pilates Roll Over	abdos	lombaires	poids_corps	
e1121	Planche (gymnastique)	Planche	pectoraux	triceps	poids_corps	
e1122	Hip thrust à la machine (glute drive)	Plate-Loaded Glute Drive	fessiers	ischios,quadriceps	machine	
e1123	Élévation latérale à la machine	Plate-Loaded Lateral Raise	epaules	trapezes	machine	
e1124	Shrug à la machine	Plate-Loaded Shrug	trapezes	avant_bras	machine	
e1125	Pull-over à la plaque	Plate Pullover	pectoraux	triceps	autre	
e1126	Fente sautée (plyométrique)	Plyo Lunge	quadriceps	fessiers,ischios	poids_corps	
e1127	Pompes pseudo planche	Pseudo Planche Push Ups	pectoraux	triceps	poids_corps	
e1128	Push jerk barre	Push Jerk	epaules	fessiers,quadriceps,trapezes	barre	
e1131	Dips en planche inversée	Reverse Plank Dips	triceps	lombaires,fessiers,epaules	poids_corps	
e1132	Pulsations de hanches en table basse inversée	Reverse Tabletop Hip Pulses	fessiers	lombaires,ischios	poids_corps	
e1133	Maintien en table basse inversée	Reverse Tabletop Hold	fessiers	ischios,epaules,triceps	poids_corps	
e1134	Chaise torsadée (Revolved Chair Pose)	Revolved Chair Pose	abdos	lombaires,fessiers	poids_corps	
e1135	Fente croissant torsadée (Revolved Crescent Lunge)	Revolved Crescent Lunge	abdos	lombaires	poids_corps	
e1137	Rowing aux anneaux	Ring Row	dos	biceps,epaules,trapezes	poids_corps	
e1138	Grimper de corde	Rope Climb	dos	biceps,avant_bras,abdos	poids_corps	
e1140	Tractions scapulaires	Scapular Pull Ups	dos	avant_bras	poids_corps	
e1141	Ciseaux (abdos)	Scissor Kicks	abdos		poids_corps	
e1145	Abduction de hanche allongé sur le côté (maintien)	Side-Lying Hip Abduction Hold	fessiers		poids_corps	
e1146	Adduction de hanche allongé sur le côté	Side Lying Hip Adduction	adducteurs		poids_corps	
e1147	Adduction de hanche allongé sur le côté (maintien)	Side-Lying Hip Adduction Hold	adducteurs		poids_corps	
e1148	Élévation latérale allongé sur le côté	Side-Lying Lateral Raise	epaules	trapezes	haltere	
e1149	Gainage latéral avec lever de jambe (maintien)	Side Plank Leg Lift Hold	abdos	fessiers	poids_corps	
e1150	Rowing buste supporté unilatéral haltère	Single-Arm Chest-Supported Dumbbell Row	dos	biceps,epaules	haltere	
e1151	Élévation latérale machine unilatérale	Single-Arm Plate-Loaded Lateral Raise	epaules	trapezes	machine	
e1152	Extension triceps à la poulie un bras	Single Arm Tricep Pushdown	triceps	avant_bras	poulie	
e1154	Redressement assis (sit-up)	Sit-Ups	abdos		poids_corps	
e1156	Rowing au traîneau	Sled Row	dos	biceps,epaules,trapezes	autre	
e1158	Rowing buste penché prise supination Smith machine	Smith Machine Reverse Grip Bent Over Row	dos	biceps,lombaires,trapezes	machine	
e1159	Jerk fendu	Split Jerk	epaules	quadriceps,triceps,trapezes	barre	
e1161	Pont fessier sur ballon de stabilité	Stability Ball Hip Bridge	fessiers	ischios,abdos	autre	
e1162	Relevé de genoux en planche sur ballon de stabilité	Stability Ball Knee Tuck	abdos	epaules	autre	
e1163	Pompes mains sur ballon de stabilité	Stability Ball Push-Up (Hands on Ball)	pectoraux	epaules,abdos,triceps	autre	
e1164	Élévation frontale à la poulie (barre droite)	Straight-Bar Cable Front Raise	epaules	pectoraux	poulie	
e1166	Curl biceps strict haltères	Strict Curl	biceps	avant_bras	haltere	
e1167	Essuie-glace allongé (windshield wipers)	Supine Windshield Wipers	abdos		poids_corps	
e1168	Chandelle avec appui des mains (yoga)	Supported Shoulderstand	abdos	lombaires,fessiers,trapezes	poids_corps	
e1170	Pont thoracique	Thoracic Bridge	lombaires	fessiers,epaules,triceps	poids_corps	
e1171	Chien tête en bas à trois pattes (yoga)	Three-Legged Downward Dog	epaules	fessiers,ischios,trapezes	poids_corps	
e1172	Posture de l'arbre (yoga)	Tree Pose	quadriceps	fessiers,lombaires,mollets	poids_corps	
e1173	Fente TRX	TRX Lunge	quadriceps	fessiers,ischios	poids_corps	
e1174	Rowing TRX	TRX Row	dos	biceps,epaules,trapezes	poids_corps	
e1175	Squat TRX	TRX Squat	quadriceps	fessiers,ischios	poids_corps	
e1176	Y-fly TRX	TRX Y-Fly	epaules	trapezes,dos	poids_corps	
e1177	Tirage vertical à la poignée V	V-Bar Lat Pulldown	dos	biceps,trapezes	poulie	
e1179	V-sit (maintien en V)	V-Sit	abdos	quadriceps	poids_corps	
e1180	V-up (pliage en V)	V Ups	abdos		poids_corps	
e1181	Pompes au mur	Wall Push Ups	pectoraux	epaules,triceps	poids_corps	
e1183	Guerrier I (yoga)	Warrior I	quadriceps	fessiers,epaules,lombaires	poids_corps	
e1184	Guerrier III (yoga)	Warrior III	ischios	fessiers,lombaires	poids_corps	
e1185	Guerrier II (yoga)	Warrior II	quadriceps	fessiers,adducteurs,epaules	poids_corps	
e1187	Crunch lesté au mur	Weighted Wall Crunch	abdos		autre	
e1188	Tractions prise large	Wide Grip Pull Ups	dos	biceps,epaules,trapezes	poids_corps	
e1189	Pompes prise large	Wide Grip Push Ups	pectoraux	epaules,triceps	poids_corps	
e1191	Étirement des adducteurs à la bande élastique	Banded Adductor Stretch	adducteurs	ischios	elastique	
e1192	Étirement de la cheville à la bande élastique	Banded Ankle Stretch	mollets		elastique	
e1193	Étirement du mollet à la bande élastique	Banded Calf Stretch	mollets		elastique	
e1194	Étirement des pectoraux à la bande élastique	Banded Chest Stretch	pectoraux	epaules	elastique	
e1195	Étirement fessier figure 4 à la bande élastique	Banded Figure-4 Stretch	fessiers		elastique	
e1196	Étirement des ischio-jambiers à la bande élastique	Banded Hamstring Stretch	ischios	mollets	elastique	
e1197	Étirement de la bandelette ilio-tibiale à la bande élastique	Banded IT-Band Stretch	fessiers		elastique	
e1198	Étirement du grand dorsal à la bande élastique	Banded Lat Stretch	dos	epaules	elastique	
e1199	Étirement des deltoïdes postérieurs à la bande élastique	Banded Rear Delt Stretch	epaules	dos,trapezes	elastique	
e1200	Étirement de l'épaule à la bande élastique	Banded Shoulder Stretch	epaules	pectoraux	elastique	
e1201	Étirement du triceps à la bande élastique	Banded Triceps Stretch	triceps	dos	elastique	
e1202	Étirement des adducteurs sur banc	Bench Adductor Stretch	adducteurs	ischios	autre	
e1203	Étirement de la cheville sur banc	Bench Ankle Stretch	mollets		autre	
e1204	Étirement du fléchisseur de hanche en fente bulgare sur banc	Bench Bulgarian Split Stretch	quadriceps	fessiers	autre	
e1205	Étirement du mollet sur banc	Bench Calf Stretch	mollets		autre	
e1206	Étirement des pectoraux sur banc	Bench Chest Stretch	pectoraux	epaules	autre	
e1207	Posture de l'enfant sur banc	Bench Child's Pose	dos	lombaires	autre	
e1208	Couch stretch : étirement du quadriceps sur banc	Bench Couch Stretch	quadriceps		autre	
e1209	Étirement fessier figure 4 sur banc	Bench Figure-4 Glute Stretch	fessiers		autre	
e1210	Étirement des ischio-jambiers sur banc	Bench Hamstring Stretch	ischios	lombaires	autre	
e1211	Étirement du grand dorsal sur banc	Bench Lat Stretch	dos	epaules	autre	
e1212	Posture du chameau	Camel Pose	lombaires	pectoraux,quadriceps	poids_corps	
e1214	Étirement du chat (dos rond)	Cat Stretch	dos	trapezes	poids_corps	
e1216	Posture du cobra	Cobra Stretch	abdos	quadriceps	poids_corps	
e1217	Posture de la tête de vache (Gomukhasana)	Cow Face Pose	fessiers	epaules,triceps	poids_corps	
e1218	Étirement de l'épaule en croix	Cross-Body Shoulder Stretch	epaules	dos	poids_corps	
e1220	Chien tête en bas, pédalage des mollets	Downward Dog Pedal	mollets	ischios	poids_corps	
e1221	Chien tête en bas vers fente basse	Downward Dog to Low Lunge	quadriceps	fessiers	poids_corps	
e1222	Posture facile (Sukhasana)	Easy Pose	lombaires	adducteurs,fessiers	poids_corps	
e1223	Posture du poisson	Fish Pose	pectoraux	epaules,quadriceps	poids_corps	
e1224	Posture de la guirlande (Malasana)	Garland Pose	adducteurs	quadriceps,mollets	poids_corps	
e1225	Bascule du fléchisseur de hanche à genou	Half-Kneeling Hip Flexor Rock	quadriceps	fessiers	poids_corps	
e1227	Posture de la tête au genou (Janu Sirsasana)	Head-to-Knee Pose	ischios	adducteurs,fessiers	poids_corps	
e1228	Posture du héros (Virasana)	Hero Pose	quadriceps	lombaires	poids_corps	
e1230	Étirement du psoas en fente	Kneeling Hip Flexor Stretch	quadriceps	adducteurs	poids_corps	
e1231	Étirement du poignet à genoux	Kneeling Wrist Stretch	avant_bras		poids_corps	
e1232	Balancier de jambe latéral	Lateral Leg Swing	fessiers	adducteurs,quadriceps	poids_corps	
e1233	Balancier de jambe avant-arrière	Front-to-Back Leg Swing	fessiers	ischios,abdos	poids_corps	
e1234	Posture des jambes contre le mur	Legs-Up-the-Wall Pose	ischios	lombaires	poids_corps	
e1235	Posture du lézard	Lizard Stretch	adducteurs	fessiers,ischios	poids_corps	
e1236	Fente basse	Low Lunge	quadriceps	lombaires,fessiers	poids_corps	
e1237	Fente basse vers demi-grand écart	Low Lunge to Half Split	ischios	mollets,quadriceps	poids_corps	
e1238	Posture de la montagne	Mountain Pose	dos	mollets,quadriceps	poids_corps	
e1241	Posture du pigeon	Pigeon Stretch	fessiers	quadriceps	poids_corps	
e1242	Roulement de colonne (Pilates)	Pilates Roll Down	lombaires	ischios,abdos	poids_corps	
e1243	La scie (Pilates)	Pilates Saw	abdos	lombaires,ischios	poids_corps	
e1244	Étirement de la colonne vers l'avant (Pilates)	Pilates Spine Stretch Forward	lombaires	abdos,ischios	poids_corps	
e1245	Torsion de la colonne (Pilates)	Pilates Spine Twist	abdos	lombaires	poids_corps	
e1246	Posture de la charrue	Plow Pose	lombaires	ischios,trapezes	poids_corps	
e1247	Posture du chiot	Puppy Pose	epaules	dos,trapezes	poids_corps	
e1248	Posture de la pyramide	Pyramid Pose	ischios	lombaires,mollets	poids_corps	
e1249	Posture du cadavre (Savasana)	Corpse Pose	dos		poids_corps	
e1251	Torsion vertébrale assise	Seated Spinal Twist	lombaires	abdos,fessiers	poids_corps	
e1252	Étirement assis en grand écart facial	Seated Straddle Stretch	adducteurs	ischios,lombaires	poids_corps	
e1253	Posture du sphinx	Sphinx Pose	lombaires	quadriceps,pectoraux	poids_corps	
e1254	Flexion avant debout	Standing Forward Fold	ischios	lombaires,mollets	poids_corps	
e1255	Flexion avant debout vers demi-redressement	Standing Forward Fold to Half Lift	ischios	lombaires,fessiers	poids_corps	
e1256	Étirement du quadriceps debout	Standing Quad Stretch	quadriceps		poids_corps	
e1257	Flexion latérale debout	Standing Side Bend Flow	abdos	dos,lombaires	poids_corps	
e1258	Grand écart debout	Standing Split	ischios	fessiers,lombaires	poids_corps	
e1259	Torsion vertébrale allongée	Supine Spinal Twist	lombaires	abdos,fessiers	poids_corps	
e1260	Posture de l'aiguille enfilée	Thread the Needle	epaules	trapezes,lombaires	poids_corps	
e1261	Enchaînement de l'aiguille enfilée	Thread the Needle Flow	trapezes	abdos,epaules	poids_corps	
e1262	Torsions du buste	Torso Twists	abdos	lombaires	poids_corps	
e1263	Posture du triangle	Triangle Pose	ischios	abdos,adducteurs	poids_corps	
e1264	Posture du chien tête en haut	Upward-Facing Dog	lombaires	triceps,pectoraux	poids_corps	
e1265	Flexion avant jambes écartées	Wide-Legged Forward Fold	adducteurs	ischios,mollets	poids_corps	
e7	Écarté couché haltères	Dumbbell Flye	pectoraux		haltere	
e8	Écarté incliné haltères	Incline Dumbbell Flye	pectoraux		haltere	
e11	Écarté à la poulie vis-à-vis	Cable Flye	pectoraux		poulie	
e12	Peck-deck (butterfly) machine	Pec Deck Machine	pectoraux		machine	
e18	Crossover à la poulie basse	Low Cable Crossover	pectoraux		poulie	
e19	Crossover à la poulie haute	High Cable Crossover	pectoraux		poulie	
e141	Développé couché Smith machine	Smith Machine Bench Press	pectoraux	triceps	machine	
e142	Développé incliné Smith machine	Smith Machine Incline Press	pectoraux	triceps	machine	
e146	Écarté à la poulie unilatéral	Single-Arm Cable Flye	pectoraux		poulie	
e147	Développé couché prise large	Wide-Grip Bench Press	pectoraux	epaules	barre	
e25	Rowing haltère unilatéral	One-Arm Dumbbell Row	dos	biceps	haltere	
e26	Rowing T-bar	T-Bar Row	dos	biceps	barre	
e28	Rowing machine assis	Machine Row	dos	biceps	machine	
e32	Rowing prise inversée barre	Reverse-Grip Barbell Row	dos	biceps	barre	
e34	Extension lombaire (banc à lombaires)	Back Extension	lombaires		autre	
e38	Tirage bras tendus à la poulie	Straight-Arm Pulldown	dos		poulie	
e152	Tirage vertical unilatéral	Single-Arm Lat Pulldown	dos	biceps	poulie	
e158	Meadows row	Meadows Row	dos	biceps	barre	
e46	Oiseau (élévations arrière buste penché)	Bent-Over Reverse Flye	epaules	dos	haltere	
e48	Rowing menton barre	Barbell Upright Row	epaules	trapezes	barre	
e50	Presse épaules machine assise	Seated Shoulder Press Machine	epaules	triceps	machine	
e54	Élévations arrière à la poulie vis-à-vis	Cable Reverse Flye	epaules	dos	poulie	
e161	Développé militaire Smith machine	Smith Machine Overhead Press	epaules	triceps	machine	
e164	Cuban press	Cuban Press	epaules		haltere	
e166	Y-raise haltères	Y-Raise	epaules	trapezes	haltere	
e167	Z press	Z Press	epaules	triceps	barre	
e168	Développé épaules unilatéral assis	Single-Arm Seated Dumbbell Press	epaules	triceps	haltere	
e55	Curl barre droite	Barbell Curl	biceps		barre	
e57	Curl haltères alterné	Alternating Dumbbell Curl	biceps		haltere	
e59	Curl incliné haltères	Incline Dumbbell Curl	biceps		haltere	
e62	Curl pupitre haltère	Dumbbell Preacher Curl	biceps		haltere	
e63	Curl à la poulie basse	Cable Curl	biceps		poulie	
e64	Curl corde à la poulie	Rope Cable Curl	biceps	avant_bras	poulie	
e65	Curl machine	Curl Machine	biceps		machine	
e66	Curl 21 barre	21s Curl	biceps		barre	
e169	Curl câble unilatéral	Single-Arm Cable Curl	biceps		poulie	
e171	Curl araignée barre	Spider Curl	biceps		barre	
e233	Curl araignée à la poulie	Cable Spider Curl	biceps		poulie	
e68	Extension triceps à la poulie haute (barre)	Triceps Pushdown (Bar)	triceps		poulie	
e70	Barre au front	Skull Crusher	triceps		barre	
e71	Extension triceps haltère au-dessus de la tête	Overhead Dumbbell Extension	triceps		haltere	
e72	Extension triceps unilatérale haltère	Single-Arm Overhead Extension	triceps		haltere	
e73	Kickback triceps haltère	Dumbbell Triceps Kickback	triceps		haltere	
e74	Dips triceps sur banc	Bench Dip	triceps	pectoraux	poids_corps	
e75	Dips aux barres parallèles	Parallel Bar Dip	triceps	pectoraux	poids_corps	
e78	Extension triceps unilatérale à la poulie	Single-Arm Cable Extension	triceps		poulie	
e174	JM press	JM Press	triceps		barre	
e175	Extension triceps assis haltère	Seated Dumbbell French Press	triceps		haltere	
e176	Extension triceps Smith machine	Smith Machine Triceps Extension	triceps		machine	
e178	Extension triceps barre EZ debout	Standing EZ-Bar Extension	triceps		barre	
e79	Squat barre	Barbell Back Squat	quadriceps	fessiers	barre	
e83	Fentes barre	Barbell Lunge	quadriceps	fessiers	barre	
e86	Fentes bulgares haltères	Bulgarian Split Squat	quadriceps	fessiers	haltere	
e90	Squat au poids du corps	Bodyweight Squat	quadriceps	fessiers	poids_corps	
e179	Squat Smith machine	Smith Machine Squat	quadriceps	fessiers	machine	
e181	Squat pause	Pause Squat	quadriceps	fessiers	barre	
e183	Fente arrière haltères	Dumbbell Reverse Lunge	quadriceps	fessiers	haltere	
e184	Fente latérale haltère	Dumbbell Lateral Lunge	quadriceps	fessiers	haltere	
e186	Box squat barre	Barbell Box Squat	quadriceps	fessiers	barre	
e187	Squat kettlebell	Kettlebell Squat	quadriceps	fessiers	kettlebell	
e241	Presse à cuisses inclinée 45°	45-Degree Leg Press	quadriceps	fessiers	machine	
e93	Leg curl allongé	Lying Leg Curl	ischios		machine	
e95	Soulevé de terre jambes tendues barre	Stiff-Leg Deadlift	ischios	fessiers	barre	
e96	Soulevé de terre jambes tendues haltères	Dumbbell Stiff-Leg Deadlift	ischios	fessiers	haltere	
e98	Leg curl à la poulie (au sol)	Cable Leg Curl	ischios		poulie	
e188	Leg curl debout unilatéral	Standing Single-Leg Curl	ischios		machine	
e189	Glute-ham raise (GHR)	Glute-Ham Raise	ischios	fessiers	autre	
e191	Leg curl swiss ball	Stability Ball Hamstring Curl	ischios		autre	
e102	Extension de hanche à la poulie	Cable Kickback	fessiers		poulie	
e103	Abduction de hanche	Hip Abduction Machine	fessiers		machine	
e194	Fente bulgare kettlebell	Kettlebell Bulgarian Split Squat	fessiers	quadriceps	kettlebell	
e196	Step-up latéral	Lateral Step-Up	fessiers	quadriceps	haltere	
e106	Extension mollets debout	Standing Calf Raise	mollets		machine	
e107	Extension mollets assis	Seated Calf Raise	mollets		machine	
e110	Extension mollets au poids du corps	Bodyweight Calf Raise	mollets		poids_corps	
e197	Extension mollets Smith machine	Smith Machine Calf Raise	mollets		machine	
e198	Donkey calf raise	Donkey Calf Raise	mollets		machine	
e111	Crunch au sol	Crunch	abdos		poids_corps	
e112	Crunch à la poulie haute	Cable Crunch	abdos		poulie	
e113	Relevé de jambes suspendu	Hanging Leg Raise	abdos		poids_corps	
e117	Russian twist	Russian Twist	abdos		poids_corps	
e118	Crunch machine	Ab Crunch Machine	abdos		machine	
e121	Rotation du tronc à la poulie	Cable Woodchopper	abdos		poulie	
e203	Pallof press	Pallof Press	abdos		poulie	
e126	Marche du fermier	Farmer's Walk	avant_bras	trapezes	haltere	
e207	Pince à disque	Plate Pinch	avant_bras		autre	
e208	Torsion de poignet au disque	Plate Wrist Twist	avant_bras		autre	
e235	Suitcase carry	Suitcase Carry	avant_bras	abdos	haltere	
e128	Shrug barre (haussement d'épaules)	Barbell Shrug	trapezes		barre	
e129	Shrug haltères	Dumbbell Shrug	trapezes		haltere	
e209	Shrug landmine	Landmine Shrug	trapezes		barre	
e210	Shrug à la poulie basse	Low-Cable Shrug	trapezes		poulie	
e228	Clean barre	Barbell Clean	trapezes	dos,quadriceps	barre	
e229	High pull barre	Barbell High Pull	trapezes	epaules	barre	
e238	Adduction de hanche	Hip Adduction Machine	adducteurs		machine	
e240	Copenhagen plank	Copenhagen Plank	adducteurs	abdos	poids_corps	
e132	Vélo elliptique	Elliptical	cardio		machine	
e133	Tapis de course	Treadmill	cardio		machine	
e137	Thruster haltères	Dumbbell Thruster	epaules	quadriceps	haltere	
e138	Clean and press barre	Barbell Clean and Press	epaules	dos,quadriceps	barre	
e139	Snatch kettlebell	Kettlebell Snatch	epaules	dos	kettlebell	
e213	Sled push (poussée de traîneau)	Sled Push	cardio	quadriceps	autre	
e214	Sled pull (traction de traîneau)	Sled Pull	cardio	dos	autre	
e217	Wall ball	Wall Ball	cardio	quadriceps,epaules	autre	
e218	Devil press	Devil Press	cardio	epaules	haltere	
e219	Man maker	Man Maker	cardio	dos,epaules	haltere	
e220	Bear crawl	Bear Crawl	abdos	epaules	poids_corps	
e221	Assault bike	Assault Bike	cardio		machine	
e222	Tire flip	Tire Flip	cardio	dos,quadriceps	autre	
e223	Ski erg	Ski Erg	cardio	dos	machine	
e224	Vélo assis	Recumbent Bike	cardio		machine	
e227	Renegade row	Renegade Row	dos	abdos	haltere	
e230	Jerk barre (épaulé-jeté)	Barbell Jerk	epaules	quadriceps	barre	
e231	Arraché barre	Barbell Snatch	epaules	dos,quadriceps	barre	
e234	Marche overhead kettlebell	Overhead Kettlebell Carry	epaules	abdos	kettlebell	
e242	Extension du dos	Back Extension Machine	lombaires		machine	
e232	Good morning haltère	Dumbbell Good Morning	lombaires	ischios	haltere	
e236	Good morning à la poulie	Cable Good Morning	lombaires	ischios	poulie	
e237	Reverse hyperextension	Reverse Hyperextension	lombaires	fessiers	machine	
e246	Touche-talons alternés	Alternate Heel Touchers	abdos		poids_corps	
e248	Développé épaules alterné à la poulie	Alternating Cable Shoulder Press	epaules	triceps	poulie	
e249	Élévation deltoïde alternée	Alternating Deltoid Raise	epaules		haltere	
e250	Développé anti-gravité	Anti-Gravity Press	epaules	dos,trapezes,triceps	barre	
e251	Moulinets bras (Around the World)	Around The Worlds	pectoraux	epaules	haltere	
e252	Roulette abdominale à genoux barre	Barbell Ab Rollout - On Knees	abdos	lombaires,epaules	barre	
e253	Curl barre allongé sur banc incliné	Barbell Curls Lying Against An Incline	biceps		barre	
e254	Squat complet barre	Barbell Full Squat	quadriceps	mollets,fessiers,ischios,lombaires	barre	
e256	Développé couché guillotine barre	Barbell Guillotine Bench Press	pectoraux	epaules,triceps	barre	
e257	Élévation épaules inclinée barre	Barbell Incline Shoulder Raise	epaules	pectoraux	barre	
e259	Roulette abdominale depuis un banc	Barbell Rollout from Bench	abdos	fessiers,ischios,dos,epaules	barre	
e263	Flexion latérale barre	Barbell Side Bend	abdos	lombaires	barre	
e264	Fente latérale barre	Barbell Side Split Squat	quadriceps	mollets,ischios,lombaires	barre	
e266	Squat barre jusqu'au banc	Barbell Squat To A Bench	quadriceps	mollets,fessiers,ischios,lombaires	barre	
e267	Step-up barre	Barbell Step Ups	quadriceps	mollets,fessiers,ischios,quadriceps	barre	
e268	Saut sur banc	Bench Jump	quadriceps	mollets,fessiers,ischios	poids_corps	
e269	Développé couché powerlifting	Bench Press - Powerlifting	triceps	pectoraux,avant_bras,dos,epaules	barre	
e271	Élévation deltoïdes postérieurs buste penché, front sur banc	Bent Over Dumbbell Rear Delt Raise With Head On Bench	epaules		haltere	
e272	Élévation latérale buste penché à la poulie basse	Bent Over Low-Pulley Side Lateral	epaules	lombaires,dos,trapezes	poulie	
e273	Rowing un bras buste penché barre longue	Bent Over One-Arm Long Bar Row	dos	biceps,dos,lombaires,trapezes	barre	
e274	Rowing deux bras buste penché barre longue	Bent Over Two-Arm Long Bar Row	dos	biceps,dos	barre	
e276	Rowing buste penché deux haltères, paumes vers l'intérieur	Bent Over Two-Dumbbell Row With Palms In	dos	biceps,dos	haltere	
e277	Pull-over barre bras fléchis	Bent-Arm Barbell Pullover	dos	pectoraux,dos,epaules,triceps	barre	
e278	Pull-over haltère bras fléchis	Bent-Arm Dumbbell Pullover	pectoraux	dos,epaules,triceps	haltere	
e279	Relevé de bassin jambes fléchies	Bent-Knee Hip Raise	abdos		poids_corps	
e280	Développé couché aux planches	Board Press	triceps	pectoraux,avant_bras,dos,epaules	barre	
e281	Pompe triceps au poids du corps	Body Tricep Press	triceps		poids_corps	
e282	Pompe explosive (Body-Up)	Body-Up	triceps	abdos,avant_bras	poids_corps	
e283	Écarté au poids du corps	Bodyweight Flyes	pectoraux	abdos,epaules,triceps	barre	
e284	Crunch à la poulie sur Bosu avec flexion latérale	Bosu Ball Cable Crunch With Side Bends	abdos		poulie	
e285	Relevé de bassin jambes tendues (Bottoms Up)	Bottoms Up	abdos		poids_corps	
e286	Box squat aux élastiques	Box Squat with Bands	quadriceps	adducteurs,adducteurs,mollets,fessiers,ischios,lombaires	barre	
e287	Box squat aux chaînes	Box Squat with Chains	quadriceps	adducteurs,adducteurs,mollets,fessiers,ischios,lombaires	barre	
e288	Développé Bradford/Rocky	Bradford/Rocky Presses	epaules	triceps	barre	
e289	Pont fessier (Butt Lift)	Butt Lift (Bridge)	fessiers	ischios	poids_corps	
e290	Relevé de bassin (Butt-Ups)	Butt-Ups	abdos		poids_corps	
e291	Pec deck (Butterfly)	Butterfly	pectoraux		machine	
e293	Crossover à la poulie	Cable Crossover	pectoraux	epaules	poulie	
e294	Soulevé de terre à la poulie	Cable Deadlifts	quadriceps	avant_bras,fessiers,ischios,lombaires	poulie	
e296	Tirage incliné à la poulie	Cable Incline Pushdown	dos		poulie	
e297	Extension triceps inclinée à la poulie	Cable Incline Triceps Extension	triceps		poulie	
e298	Rotation interne d'épaule à la poulie	Cable Internal Rotation	epaules		poulie	
e299	Croix de fer à la poulie	Cable Iron Cross	pectoraux		poulie	
e300	Rotation judo à la poulie	Cable Judo Flip	abdos		poulie	
e301	Extension triceps allongé à la poulie	Cable Lying Triceps Extension	triceps		poulie	
e302	Extension triceps un bras à la poulie	Cable One Arm Tricep Extension	triceps		poulie	
e305	Crunch inversé à la poulie	Cable Reverse Crunch	abdos		poulie	
e307	Rowing deltoïdes postérieurs à la corde	Cable Rope Rear-Delt Rows	epaules	biceps,dos	poulie	
e308	Rotation russe à la poulie	Cable Russian Twists	abdos		poulie	
e309	Crunch assis à la poulie	Cable Seated Crunch	abdos		poulie	
e310	Développé épaules à la poulie	Cable Shoulder Press	epaules	triceps	poulie	
e313	Presse mollets	Calf Press	mollets		machine	
e314	Extension mollets sur haltère	Calf Raise On A Dumbbell	mollets		haltere	
e315	Shrug sur machine à mollets	Calf-Machine Shoulder Shrug	trapezes		machine	
e316	Squat sur chaise	Chair Squat	quadriceps	mollets,fessiers,ischios	machine	
e317	Soulevé de terre clean	Clean Deadlift	ischios	avant_bras,fessiers,lombaires,dos,quadriceps,trapezes	barre	
e318	Tirage clean	Clean Pull	quadriceps	avant_bras,fessiers,ischios,lombaires,trapezes	barre	
e319	Shrug clean	Clean Shrug	trapezes	avant_bras,epaules	barre	
e320	Clean depuis blocs	Clean from Blocks	quadriceps	mollets,fessiers,ischios,epaules,trapezes	barre	
e321	Pompe horloge	Clock Push-Up	pectoraux	epaules,triceps	poids_corps	
e324	Curl barre EZ prise serrée à l'élastique	Close-Grip EZ-Bar Curl with Band	biceps	avant_bras	barre	
e325	Développé prise serrée barre EZ	Close-Grip EZ-Bar Press	triceps	pectoraux,epaules	barre	
e326	Pompe prise serrée sur haltère	Close-Grip Push-Up off of a Dumbbell	triceps	abdos,pectoraux,epaules	poids_corps	
e327	Curl barre debout prise serrée	Close-Grip Standing Barbell Curl	biceps	avant_bras	barre	
e329	Soulevé de terre aux élastiques	Deadlift with Bands	lombaires	avant_bras,fessiers,ischios,dos,quadriceps,trapezes	barre	
e330	Soulevé de terre aux chaînes	Deadlift with Chains	lombaires	avant_bras,fessiers,ischios,dos,quadriceps,trapezes	barre	
e331	Développé décliné prise serrée vers barre au front	Decline Close-Grip Bench To Skull Crusher	triceps	pectoraux,epaules	barre	
e335	Talons-fesses deux jambes	Double Leg Butt Kick	quadriceps	adducteurs,adducteurs,mollets,fessiers,ischios	poids_corps	
e337	Développé couché haltères prise neutre	Dumbbell Bench Press with Neutral Grip	pectoraux	epaules,triceps	haltere	
e339	Clean haltères	Dumbbell Clean	ischios	mollets,avant_bras,fessiers,lombaires,quadriceps,epaules,trapezes	haltere	
e340	Rowing incliné haltères	Dumbbell Incline Row	dos	biceps,avant_bras,dos,epaules	haltere	
e342	Supination allongé haltère	Dumbbell Lying Supination	avant_bras		haltere	
e343	Curl incliné à plat ventre haltères	Dumbbell Prone Incline Curl	biceps		haltere	
e344	Extension mollet assis unilatéral haltère	Dumbbell Seated One-Leg Calf Raise	mollets		haltere	
e345	Rowing surélevé à la poulie	Elevated Cable Rows	dos	dos,trapezes	poulie	
e346	Curl des doigts	Finger Curls	avant_bras		barre	
e347	Écarté à plat à la poulie	Flat Bench Cable Flyes	pectoraux		poulie	
e348	Curl fléchisseur incliné haltères	Flexor Incline Dumbbell Curls	biceps		haltere	
e349	Battements de jambes	Flutter Kicks	fessiers	ischios	poids_corps	
e350	Tirage vertical amplitude complète	Full Range-Of-Motion Lat Pulldown	dos	biceps,dos,epaules	poulie	
e351	Kickback fessier	Glute Kickback	fessiers	ischios	poids_corps	
e352	Good morning depuis supports	Good Morning off Pins	ischios	abdos,fessiers,lombaires	barre	
e354	Arraché suspendu sous les genoux	Hang Snatch - Below Knees	ischios	abdos,mollets,avant_bras,fessiers,lombaires,quadriceps,epaules,trapezes	barre	
e355	Good morning barre suspendue	Hanging Bar Good Morning	ischios	abdos,fessiers,lombaires	barre	
e356	Extensions lombaires sans banc	Hyperextensions With No Hyperextension Bench	lombaires	fessiers,ischios	poids_corps	
e357	Rowing sur banc incliné	Incline Bench Pull	dos	dos,epaules	barre	
e358	Exercice isométrique nuque avant/arrière	Isometric Neck Exercise - Front And Back	trapezes		poids_corps	
e359	Exercice isométrique nuque latéral	Isometric Neck Exercise - Sides	trapezes		poids_corps	
e360	Saut genoux à la poitrine	Knee Tuck Jump	ischios	adducteurs,adducteurs,mollets,fessiers,quadriceps	poids_corps	
e361	Rowing à genoux à la poulie haute	Kneeling High Pulley Row	dos	biceps,dos	poulie	
e362	Squat sauté à genoux	Kneeling Jump Squat	fessiers	mollets,ischios,quadriceps	barre	
e363	Rowing un bras à genoux poulie haute	Kneeling Single-Arm High Pulley Row	dos	biceps,dos	poulie	
e364	Squat à genoux	Kneeling Squat	fessiers	abdos,ischios,lombaires	barre	
e365	Bond latéral	Lateral Bound	adducteurs	adducteurs,mollets,fessiers,ischios,quadriceps	poids_corps	
e366	Relevé de jambes	Leg Lift	fessiers	ischios	poids_corps	
e367	Rowing haut machine à levier	Leverage High Row	dos	dos	machine	
e368	Shrug machine à levier	Leverage Shrug	trapezes	avant_bras	machine	
e369	Arraché musclé (Muscle Snatch)	Muscle Snatch	ischios	fessiers,lombaires,quadriceps,epaules,triceps	barre	
e370	Kickback fessier une jambe à la poulie	One-Legged Cable Kickback	fessiers	ischios	poulie	
e371	Curl poignet haltères pronation sur banc	Palms-Down Dumbbell Wrist Curl Over A Bench	avant_bras		haltere	
e372	Curl poignet barre pronation sur banc	Palms-Down Wrist Curl Over A Bench	avant_bras		barre	
e373	Curl poignet barre supination sur banc	Palms-Up Barbell Wrist Curl Over A Bench	avant_bras		barre	
e374	Curl poignet haltères supination sur banc	Palms-Up Dumbbell Wrist Curl Over A Bench	avant_bras		haltere	
e376	Power clean depuis blocs	Power Clean from Blocks	ischios	quadriceps	barre	
e378	Soulevé de terre élastiques inversés	Reverse Band Deadlift	lombaires	adducteurs,adducteurs,mollets,fessiers,ischios,quadriceps	barre	
e379	Soulevé de terre sumo élastiques inversés	Reverse Band Sumo Deadlift	ischios	adducteurs,adducteurs,mollets,avant_bras,fessiers,lombaires,quadriceps,trapezes	barre	
e380	Extension mollets debout balancée	Rocking Standing Calf Raise	mollets		barre	
e381	Soulevé de terre roumain en déficit	Romanian Deadlift from Deficit	ischios	avant_bras,fessiers,lombaires,trapezes	barre	
e382	Curl poignet assis haltères pronation	Seated Dumbbell Palms-Down Wrist Curl	avant_bras		haltere	
e383	Curl poignet assis haltères supination	Seated Dumbbell Palms-Up Wrist Curl	avant_bras		haltere	
e385	Curl poignet assis un bras haltère pronation	Seated One-Arm Dumbbell Palms-Down Wrist Curl	avant_bras		haltere	
e386	Curl poignet assis un bras haltère supination	Seated One-Arm Dumbbell Palms-Up Wrist Curl	avant_bras		haltere	
e387	Curl poignet assis barre supination	Seated Palm-Up Barbell Wrist Curl	avant_bras		barre	
e389	Shrug Smith machine dans le dos	Smith Machine Behind the Back Shrug	trapezes	epaules	machine	
e390	Extension mollets inversée Smith machine	Smith Machine Reverse Calf Raises	mollets		machine	
e392	Shrug arraché (Snatch Shrug)	Snatch Shrug	trapezes	avant_bras,epaules	barre	
e395	Step-up avec montée de genou	Step-up with Knee Raise	fessiers	ischios,quadriceps	poids_corps	
e396	Good morning jambes tendues barre	Stiff Leg Barbell Good Morning	lombaires	fessiers,ischios	barre	
e397	Abduction de hanche (machine)	Thigh Abductor	adducteurs	fessiers	machine	
e398	Adduction de hanche (machine)	Thigh Adductor	adducteurs	fessiers,ischios	machine	
e399	Extension mollets aux élastiques	Calf Raises - With Bands	mollets		elastique	
e400	Extension de hanche aux élastiques	Hip Extension with Bands	fessiers	ischios	elastique	
e401	Relevé de bassin à l'élastique	Hip Lift with Band	fessiers	mollets,ischios	elastique	
e402	Tirage sumo kettlebell	Kettlebell Sumo High Pull	trapezes	adducteurs,fessiers,ischios,quadriceps,epaules	kettlebell	
e403	Marche latérale élastique (Monster Walk)	Monster Walk	adducteurs		elastique	
e405	Entraîneur pierre d'Atlas	Atlas Stone Trainer	lombaires	biceps,avant_bras,fessiers,ischios,quadriceps	autre	
e406	Pierres d'Atlas	Atlas Stones	lombaires	abdos,adducteurs,biceps,mollets,avant_bras,fessiers,ischios,dos,quadriceps,trapezes	autre	
e407	Soulevé de terre à l'essieu (Axle)	Axle Deadlift	lombaires	avant_bras,fessiers,ischios,dos,quadriceps,trapezes	autre	
e408	Planche d'équilibre	Balance Board	mollets	ischios,quadriceps	autre	
e409	Pas chassés croisés (Carioca)	Carioca Quick Step	adducteurs	abdos,adducteurs,mollets,fessiers,ischios,quadriceps	autre	
e410	Extension mollets penché (Donkey)	Donkey Calf Raises	mollets		autre	
e411	Équilibre face au sol	Downward Facing Balance	fessiers	abdos,ischios	autre	
e412	Extensions lombaires (Back Extension)	Hyperextensions (Back Extensions)	lombaires	fessiers,ischios	autre	
e413	Chargement de fût (Keg Load)	Keg Load	lombaires	abdos,biceps,mollets,avant_bras,fessiers,ischios,dos,quadriceps,epaules,trapezes	autre	
e414	Sauts latéraux par-dessus plots	Lateral Cone Hops	adducteurs	adducteurs,mollets,fessiers,ischios,quadriceps	autre	
e415	Extension lombaire lestée (ballon)	Weighted Ball Hyperextension	lombaires	fessiers,ischios,dos	autre	
e418	Dips machine (triceps)	Dip Machine	triceps	pectoraux,epaules	machine	
e419	Développé couché prise serrée Smith machine	Smith Machine Close-Grip Bench Press	triceps	pectoraux,epaules	machine	
e420	Élévation de hanches Smith machine	Smith Machine Hip Raise	abdos		machine	
sw-presse-epaule-a-un-bras-en-demi-genou-avec-landmine	Développé landmine à un bras en demi-genou	One-Arm Landmine Half Kneeling Shoulder Press	epaules	pectoraux,triceps	barre	
sw-elevation-laterale-arriere-en-t-incline-avec-halteres	Élévation latérale arrière en T incliné avec haltères	Dumbbell Incline Rear Lateral T Raise	epaules	dos	haltere	
sw-elevation-laterale-en-t-avec-support-poitrine	Élévation latérale en T avec support poitrine	Chest Supported Lateral T Raise	epaules	trapezes	poids_corps	
sw-extension-des-triceps-en-prise-supine	Extension des triceps en prise supine	Underhand Triceps Extension	triceps		poids_corps	
sw-extension-des-triceps-aux-anneaux	Extension des triceps aux anneaux	Ring Triceps Extension	triceps		autre	c
sw-extension-triceps-au-dessus-de-la-tete-a-un-bras	Extension triceps katana à un bras	One-Arm Katana Triceps Overhead Extension	triceps		poids_corps	C
sw-extension-unilaterale-a-la-poulie	Extension unilatérale à la poulie	One-Arm Cable Pushdown	triceps		poulie	
sw-curl-alterne-avec-halteres-en-supination	Curl alterné avec haltères en supination	Dumbbell Alternate Supinated Curl	biceps	avant_bras	haltere	
sw-curl-avec-halteres-en-supination	Curl avec haltères en supination	Dumbbell Supinated Curl	biceps		haltere	
sw-curl-a-la-poulie-en-position-inversee	Curl bayésien dos à la poulie	Bayesian Cable Curl (Face Away)	biceps	avant_bras	poulie	
sw-curl-predicateur-supination-avec-halteres	Curl prédicateur supination avec haltères	Dumbbell Supinated Preacher Curl	biceps	avant_bras	haltere	
sw-marche-du-fermier	Marche du fermier	Farmer Walk	avant_bras	abdos,mollets,quadriceps	poids_corps	C
sw-tirage-bas-assis-a-la-poulie-avec-prise-neutre	Rowing assis à la poulie basse prise neutre	Seated Cable Low Row Neutral Grip	dos	avant_bras,epaules,biceps	poulie	
sw-tirage-poitrine-verticale-barre	Tirage poitrine verticale barre	Wide Grip Lat Pulldown	dos	biceps,avant_bras,epaules,triceps	poulie	
sw-tirage-unilateral-a-la-poulie	Tirage unilatéral à la poulie	One-Arm Cable Row	dos	biceps,epaules	poulie	
sw-elevation-des-jambes-suspendues-a-la-barre	Élévation des jambes suspendues à la barre	Hanging Leg Raise To Bar	abdos		poids_corps	
sw-rotation-du-tronc-a-la-machine	Rotation du tronc à la machine	Rotary Torso	abdos		poids_corps	C
sw-crunchs-en-bicyclette	Crunchs en bicyclette	Bicycle Crunches	abdos		poids_corps	
sw-squat-cosaque-avec-poids	Squat cosaque avec poids	Weighted Cossack Squat	quadriceps	adducteurs,ischios,fessiers	poids_corps	C
sw-souleve-de-terre-sur-une-jambe-avec-haltere	Soulevé de terre sur une jambe avec haltère	Single Leg Dumbbell Deadlift	ischios	lombaires,fessiers	haltere	
sw-ecarte-incline-avec-halteres	Écarté incliné avec haltères	Low Incline Dumbbell Fly	pectoraux	epaules	haltere	
sw-elevations-de-genoux-suspendues	Élévations de genoux suspendues	Hanging Knee Raises	abdos		poids_corps	
sw-squat-avec-barre-haute	Squat avec barre haute	High-Bar Squat	quadriceps	abdos,adducteurs,ischios,mollets,lombaires,fessiers	barre	
sw-squat-gobelet	Squat gobelet	Goblet Squat	quadriceps	adducteurs,ischios,mollets,fessiers	poids_corps	C
sw-etirement-couche-genou-poitrine	Étirement couché genou-poitrine	Lying Knee To Chest Stretch	fessiers		poids_corps	T
sw-kickboxing	Kickboxing	Kickboxing	cardio		poids_corps	T
"""#

    /// Exercice fusionné → exercice gardé.
    static let fusions = #"""
sw-crunchs-en-bicyclette	e244
sw-curl-a-la-poulie-en-position-inversee	sw-curl-bayesien-a-la-poulie
sw-curl-alterne-avec-halteres-en-supination	e336
sw-curl-avec-halteres-en-supination	e338
sw-curl-predicateur-supination-avec-halteres	sw-curl-au-pupitre-avec-halteres
sw-ecarte-incline-avec-halteres	sw-ecarte-couche-incline-avec-halteres
sw-elevation-des-jambes-suspendues-a-la-barre	e202
sw-elevation-laterale-arriere-en-t-incline-avec-halteres	sw-elevation-en-t-incline-avec-halteres
sw-elevation-laterale-en-t-avec-support-poitrine	sw-elevation-en-t-incline-avec-halteres
sw-elevations-de-genoux-suspendues	sw-elevation-des-genoux-a-la-poitrine-en-suspension
sw-etirement-couche-genou-poitrine	e1229
sw-extension-des-triceps-aux-anneaux	sw-extension-des-triceps-en-suspension
sw-extension-des-triceps-en-prise-supine	sw-extension-des-triceps-a-la-poulie-prise-inversee
sw-extension-triceps-au-dessus-de-la-tete-a-un-bras	sw-extension-triceps-katana
sw-extension-unilaterale-a-la-poulie	sw-extension-des-triceps-a-un-bras-a-la-poulie
sw-kickboxing	sw-boxe-avec-sac-de-frappe
sw-marche-du-fermier	sw-porte-de-fermier-avec-halteres
sw-presse-epaule-a-un-bras-en-demi-genou-avec-landmine	e148
sw-rotation-du-tronc-a-la-machine	sw-rotation-du-tronc-a-la-machine-assise
sw-souleve-de-terre-sur-une-jambe-avec-haltere	e190
sw-squat-avec-barre-haute	e265
sw-squat-cosaque-avec-poids	sw-squat-cosaque-avec-halteres
sw-squat-gobelet	sw-squat
sw-tirage-bas-assis-a-la-poulie-avec-prise-neutre	sw-tirage-assis-a-la-poulie-avec-prise-neutre
sw-tirage-poitrine-verticale-barre	sw-tirage-vertical-a-la-poulie
sw-tirage-unilateral-a-la-poulie	sw-rowing-assis-a-un-bras-avec-poulie-basse
"""#

    static let groupes = #"""
pectoraux	Pectoraux
dos	Dos
epaules	Épaules
biceps	Biceps
triceps	Triceps
quadriceps	Quadriceps
ischios	Ischio-jambiers
fessiers	Fessiers
adducteurs	Adducteurs
mollets	Mollets
abdos	Abdominaux
lombaires	Lombaires
avant_bras	Avant-bras
trapezes	Trapèzes
cardio	Cardio
autres	Autres
"""#

    static let materiels = #"""
barre	Barre	2.5
haltere	Haltères	2
machine	Machine guidée	5
poulie	Poulie / Câble	2.5
poids_corps	Poids du corps	2.5
kettlebell	Kettlebell	4
elastique	Élastique	0
autre	Autre / Accessoire	2.5
"""#
}
