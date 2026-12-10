#!/usr/bin/env node
/* Progrès du cœur Swift, vérifié contre celui de l'appli web.
   L'onglet Progrès relit les 365 derniers jours : ce qui a été mangé face à l'objectif de chaque jour, les pesées et
   leur tendance, la composition du corps, les pas, le sport — puis résume une période (7 jours, 30 jours, 3 mois,
   6 mois, 1 an, tout, ou une plage choisie à la main). Ce script fabrique des comptes au hasard (graine fixe), les
   donne à l'appli web (dépôt mon-coach) par son propre chemin, et relève dans sa page :
   - ses séries jour par jour (buildMasterArrays) ;
   - pour chaque période : ses bornes, la phrase qui la résume, le bilan (bilanPeriode) ;
   - l'onglet Corps tel qu'il s'affiche : chiffres clés, note, courbe de poids (tendance et pesées), composition,
     projection vers le poids visé, mensurations ;
   - l'onglet Repas : chiffres clés et leur évolution face à la période d'avant, constat du week-end, courbes
     (calories, macros, eau) et week-ends grisés, répartition moyenne des macros, aliments les plus mangés ;
   - l'onglet Cardio : la semaine en cours, le total et la moyenne de la période, les minutes semaine par semaine,
     l'allure d'un sport (celui que l'appli propose, puis un sport demandé), les records, les pas ;
   - l'onglet Résumé : la phrase de la période et la courbe de poids avec sa projection, les quatre tuiles et leurs petits
     dessins, la maintenance réelle, ce qui a bougé, la régularité ;
   - l'onglet Muscu : les chiffres de la période, ta force exercice par exercice, les records, le niveau de force, les
     séances par mois et par groupe, les programmes, la progression d'un exercice (celui que l'appli propose, puis un autre).
   Le cœur Swift (Sources/AskesisCoeur/Progres.swift) doit rendre la même chose (ProgresTests).

   À relancer quand Progrès change dans l'appli web :
     node ios-natif/Coeur/Tests/generer-progres.js <dossier du dépôt mon-coach>
   (le dépôt mon-coach doit avoir ses dépendances : npm ci). */
process.env.TZ = 'UTC';
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const { lancerNavigateur, ouvrirAppli } = require(path.join(SOURCE, 'tests', 'outils.js'));
const T0 = Date.UTC(2026, 11, 8, 17, 30);
const NB_COMPTES = Number(process.env.NB_COMPTES || 40);

/* Des comptes dirigés, pour les cas que le hasard ne donne presque jamais (les seuils du cardio surtout). Leurs
   journées sont dites en jours avant aujourd'hui ; `sport` : le sport demandé pour l'allure. */
const seance = (type, time, distance, intensite) => Object.assign({ type, time }, distance == null ? {} : { distance }, intensite == null ? {} : { intensite });
const sorties = (...liste) => Object.fromEntries(liste.map(([k, ...w]) => [k, { workouts: [seance(...w)] }]));
const DIRIGES = [
  // Les zones de volume : un muscle pile à chaque seuil (semaine après semaine), des demi-séries (muscles secondaires), des séries qui ne comptent pas.
  { nom: 'zones : un muscle à chaque seuil', sport: 'course', jours: {}, seances: [
    [0, [['e1', 8, 60, 8]]], [7, [['e1', 22, 60, 8]]], [14, [['e1', 12, 60, 8]]], [21, [['e1', 4, 60, 8]]], [28, [['e1', 3, 60, 8]]], [35, [['e1', 15, 60, 8]]], [42, [['e1', 21, 60, 8]]], [49, [['e1', 2, 60, 8]]]] },
  // Des alertes sur les faisceaux : du rowing sans tirage vertical, du développé sans oiseau, des curls sans marteau, des squats sans leg extension.
  { nom: 'zones : des faisceaux déséquilibrés', sport: 'course', jours: {}, seances: [
    [0, [['e24', 6, 60, 8], ['e161', 6, 40, 8], ['e57', 6, 20, 10], ['e179', 6, 100, 5], ['e29', 4, 100, 5]]], [3, [['e1', 5, 60, 8]]], [9, [['e1', 9, 60, 8], ['e24', 8, 60, 8]]]] },
  // Ce qui ne compte pas : échauffements, séries trop légères d'après le 1RM récent, RIR noté, échec, dégressif ; deux séances le même jour.
  { nom: 'zones : séries qui ne comptent pas', sport: 'course', jours: {}, seances: [
    [0, [['e1', 3, 20, 8, { technique: 'echauffement' }], ['e1', 4, 40, 8], ['e1', 3, 60, 8], ['e1', 2, 30, 5, { rir: 2 }], ['e1', 2, 60, 8, { rir: 6 }], ['e1', 2, 30, 8, { technique: 'echec' }], ['e1', 1, 30, 8, { technique: 'degressif' }]]],
    [0, [['e22', 5, 50, 10, { rir: '' }], ['e22', 2, 20, 10, { rir: null }]]], [8, [['e29', 5, 100, 5]]]] },
  // Des zones personnalisées : seuils partiels, en texte, absents.
  { nom: 'zones : des seuils personnalisés', sport: 'course', jours: {}, profil: { height: 178, age: 30, gender: 'f', weight: 62, zonesPerso: { pectoraux: { mv: '3', mev: 5 }, dos: { mrv: 'abc' }, triceps: { mav: null }, epaules: {} } }, seances: [
    [0, [['e1', 10, 60, 8], ['e24', 12, 60, 8], ['e161', 7, 40, 8]]], [7, [['e1', 6, 60, 8], ['e24', 14, 60, 8]]]] },
  // À vélo, une vitesse stable sur 30 jours (moins de 0,3 km/h d'écart) ; sur 3 mois, une sortie rapide d'avant la fait baisser.
  { nom: 'vélo, vitesse stable', sport: 'cyclisme', jours: sorties([40, 'cyclisme', 60, 30], [25, 'cyclisme', 60, 24], [18, 'cyclisme', 30, 12], [10, 'cyclisme', 45, 18.1], [3, 'cyclisme', 60, 24.2]) },
  // À vélo, +0,4 km/h : au-dessus du seuil.
  { nom: 'vélo, un peu plus vite', sport: 'cyclisme', jours: sorties([20, 'cyclisme', 60, 24], [15, 'cyclisme', 60, 24], [8, 'cyclisme', 60, 24.4], [2, 'cyclisme', 60, 24.4]) },
  // En course, 2 secondes d'écart au kilomètre : stable.
  { nom: 'course, allure stable', sport: 'course', jours: sorties([22, 'course', 30, 5], [16, 'course', 30, 5], [9, 'course', 30.2, 5], [4, 'course', 30.2, 5]) },
  // En course, 3 secondes pile : ce n'est plus stable.
  { nom: 'course, 3 secondes de mieux', sport: 'course', jours: sorties([22, 'course', 30.25, 5], [16, 'course', 30.25, 5], [9, 'course', 30, 5], [4, 'course', 30, 5]) },
  // Des records à égalité : la sortie la plus récente garde le record ; deux semaines aux mêmes minutes.
  { nom: 'records à égalité', sport: 'course', jours: sorties([30, 'course', 50, 10], [16, 'course', 40, 7], [2, 'course', 50, 10]) },
  // Sous la distance d'un record : des sorties, mais aucune assez longue pour « meilleure allure ».
  { nom: 'sorties trop courtes pour un record', sport: 'natation', jours: sorties([12, 'natation', 10, 0.3], [5, 'natation', 12, 0.39], [1, 'course', 12, 2.9]) },
  // La distance d'un record, pile.
  { nom: 'un record à la distance minimale', sport: 'course', jours: sorties([12, 'course', 15, 3], [5, 'course', 13, 2.99], [9, 'rameur', 4, 1], [3, 'rameur', 3, 0.99], [2, 'marche_rapide', 20, 2], [1, 'cyclisme', 24, 10]) },
  // Sans aucune distance : la plus longue séance (à égalité, la plus récente), le nombre de séances ; une intensité qui n'en est pas une.
  { nom: 'sans distance', sport: 'course', jours: sorties([19, 'hiit', 40], [12, 'foot', 40, null, 2.5], [3, 'course', 40, 0], [1, 'yoga', 25, null, 1]) },
  // Plus de deux ans d'historique : sur « Tout », les 104 dernières semaines seulement ; des dates d'autres années.
  { nom: 'trois ans de course', sport: 'course', jours: sorties([1100, 'course', 62, 12], [800, 'course', 35, 6], [400, 'course', 30, 5.5], [364, 'course', 31, 5.5], [0, 'course', 28, 5]) },
  // La semaine en cours : il reste 40 minutes pile (une sortie suffit), 41 (deux sorties), rien, ou l'objectif dépassé.
  { nom: 'semaine à 110 minutes', sport: 'course', jours: sorties([0, 'marche_rapide', 110, null, 1]) },
  { nom: 'semaine à 109 minutes', sport: 'course', jours: sorties([0, 'marche_rapide', 109, null, 1]) },
  { nom: 'semaine à 150 minutes pile', sport: 'course', jours: sorties([0, 'hiit', 75, null, 3]) },
  { nom: 'semaine à 200 minutes', sport: 'course', jours: sorties([0, 'cyclisme', 200, 70, 2]) },
  { nom: 'semaine à 149,6 minutes', sport: 'course', jours: sorties([0, 'course', 149.6, 20, 2]) },
  { nom: 'semaine à 149 minutes', sport: 'course', jours: sorties([0, 'marche_rapide', 149, null, 1]) },
  // Une minute d'écart avec la période d'avant (ni stable ni rien) ; une moyenne de 149,8 minutes par semaine, qui s'arrondit à l'objectif.
  { nom: 'une minute de moins que la période d\'avant', sport: 'course', jours: sorties([5, 'course', 30], [40, 'course', 31]) },
  { nom: 'moyenne à 149,8 minutes', sport: 'course', jours: sorties([3, 'course', 300], [10, 'course', 342]) },
];

/* Le banc, installé une fois DANS la page de l'appli web (window.__banc). */
function installerBanc() {
  const B = window.__banc = { g: 1 };
  const alea = () => { let g = B.g; g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; B.g = g; return g / 4294967296; };
  const entier = (a, b) => a + Math.floor(alea() * (b - a + 1));
  const choix = l => l[entier(0, l.length - 1)];
  const chance = p => alea() < p;
  const dixieme = x => Math.round(x * 10) / 10;
  const copie = v => JSON.parse(JSON.stringify(v));
  const texte = el => el ? el.textContent.replace(/\s+/g, ' ').trim() : null;
  // Les nombres qui n'en sont pas (NaN, infini) sont écrits en toutes lettres : JSON ne sait pas les noter.
  const net = v => JSON.parse(JSON.stringify(v, (k, x) => typeof x === 'number' && !Number.isFinite(x) ? String(x) : x === undefined ? null : x));
  celebrer = () => {}; vibrer = () => {}; verifierTrophees = () => {}; montrerBilanEnAttente = () => {}; animerComptes = () => {};
  donneesPretes = true;

  /* ----- Un compte entre dans l'appli, qui en tire ses séries ----- */
  const entrer = (graine, auj, journees, profil, programmes, seances) => {
    // Le compte entre dans l'appli par son propre chemin (les fonctions de réparation).
    document.querySelectorAll('.modal.show').forEach(x => fermerModal(x.id));
    appData = assainirJournees(copie(journees));
    userProfile = assainirProfil(copie(profil)) || { height: 175, age: 25, gender: 'm', weight: 70 };
    musculationProgrammes = copie(programmes).map(assainirProgramme).filter(Boolean);
    musculationHistorique = copie(seances).map(assainirSeance).filter(Boolean);
    musculationExosPerso = []; musculationSessionActive = null;
    cacheHabitudesSeance = null; cacheHabitudesProgrammes = null;
    if (typeof invaliderHistorique === 'function') invaliderHistorique(); else invaliderAjustement();
    const monde = { graine, aujourdHui: auj, journees: copie(appData), profil: copie(userProfile), programmes: copie(musculationProgrammes), seances: copie(musculationHistorique) };
    // Comme au lancement de l'appli : l'objectif d'aujourd'hui est calculé d'abord (Repas du jour), et avec lui
    // l'ajustement d'après la balance de toutes les semaines passées — sur les journées telles qu'elles sont gardées.
    // (Calculé après coup, il compterait en plus le sport des journées notées à l'ancienne que Progrès vient d'ouvrir.)
    computeTargets(getDay(auj), auj);
    // Les séries, telles que l'appli les construit à l'ouverture de Progrès.
    buildMasterArrays();
    const a = document.getElementById('slider-start'), b = document.getElementById('slider-end');
    a.max = b.max = globalMasterLabels.length - 1;
    const S = { consomme: globalMasterConsumed, cible: globalMasterTarget, cibleP: globalMasterCibleP, cibleC: globalMasterCibleC, cibleF: globalMasterCibleF,
      proteines: globalMasterProtein, glucides: globalMasterCarbs, lipides: globalMasterFat, pas: globalMasterSteps, eauBue: globalMasterEauBue,
      poids: globalMasterWeight, rempli: globalMasterRempli, sportMin: globalMasterSportMin, grasse: globalMasterGrasse, muscle: globalMasterMuscle, os: globalMasterOs, eau: globalMasterEau };
    Object.keys(globalMasterWorkoutData).forEach(k => { S['sport:' + k] = globalMasterWorkoutData[k]; });
    // Les premiers jours, où rien n'est noté, ne sont pas écrits : `premier` dit où les séries commencent.
    const n = globalMasterLabels.length, rien = v => v == null || v === false || v === 0;
    let premier = 0;
    while (premier < n && Object.keys(S).every(k => rien(S[k][premier]))) premier++;
    monde.series = net(Object.assign({ taille: n, premier, etiquettes: [globalMasterLabels[0], globalMasterLabels[n - 1]], eauObjectif: globalMasterEauObjectif },
      Object.fromEntries(Object.keys(S).map(k => [k, S[k].slice(premier)]))));
    monde.dernierPoids = dernierPoidsConnu(auj);
    return monde;
  };

  /* ----- Un compte donné : ses journées, dites en jours avant aujourd'hui ----- */
  B.dirige = (nom, jours, profil, seances) => {
    const auj = todayStr(), journees = {};
    Object.keys(jours).forEach(k => { journees[shiftDate(auj, -Number(k))] = jours[k]; });
    // Les séances : [jours avant aujourd'hui, [[exercice, nombre de séries, poids, répétitions, ce qu'on ajoute à chaque série], …]], la plus récente d'abord.
    const histo = (seances || []).map(([k, exos]) => ({ id: 'd' + k, date: shiftDate(auj, -k), debut: Date.now() - k * 86400000, fin: Date.now() - k * 86400000 + 3600000, dureeMin: 60, maj: 1,
      exercices: exos.map(([id, n, poids, reps, extra]) => ({ exerciceId: id, series: Array.from({ length: n }, () => Object.assign({ poids, reps, fait: true }, extra || {})) })) }));
    return entrer(nom, auj, journees, profil || { height: 178, age: 30, gender: 'm', weight: 75 }, [], histo);
  };

  // Des exercices de la bibliothèque (grands mouvements, poids du corps, tenues) et d'autres qu'elle ne connaît pas (leur
  // nom est celui noté dans la séance) : tout ce qui change ce que dit Progrès › Muscu.
  const REELS = ['e1', 'e179', 'e156', 'e29', 'e24', 'e22', 'e57', 'e161', 'e115', 'e226', 'e200', 'e123', 'e1101'];
  const PERSOS = { zz1: 'Écarté poulie', zz2: 'élévation frontale', zz3: 'Abdo roue', zz4: 'Curl marteau', zz5: 'Étirement 90/90', zz6: 'Zottman curl', zz7: 'Tractions (lestées)', zz8: 'Tirage 2' };

  /* ----- Un compte au hasard : des mois de repas, de pesées, de pas, de sport, de mesures ----- */
  B.compte = graine => {
    B.g = (Math.imul((graine ^ 0x9e3779b9) >>> 0, 0x85ebca6b) >>> 0) || 1;
    for (let i = 0; i < 5; i++) alea();
    const auj = todayStr(), jour = k => shiftDate(auj, -k);
    const regulier = chance(0.65), balance = chance(0.45), nJours = choix([0, 3, 12, 25, 40, 60, 90, 120, 200, 380]);
    const profil = {};
    if (chance(0.9)) profil.height = choix([158, 165, 172, 180, 191, '176']);
    if (chance(0.9)) profil.age = choix([19, 27, 34, 45, 58, '31']);
    if (chance(0.95)) profil.gender = choix(['m', 'f', 'm']);
    if (chance(0.8)) profil.weight = choix([52, 64.5, 78, 95, 121]);
    if (chance(0.5)) profil.pasHabituels = choix([0, 5000, 7500, 11000, '9000']);
    if (chance(0.25)) profil.ajustementBalance = choix([true, false]);
    // Des zones de volume personnalisées, pour quelques muscles (et pas toujours des nombres propres).
    if (chance(0.2)) profil.zonesPerso = choix([{ pectoraux: { mev: 6, mav: 10 }, dos: { mv: '5', mrv: 30 } }, { epaules: { mv: 3, mev: 5, mav: 9, mrv: 15 }, mollets: { mv: 2 }, biceps: {} }, { quadriceps: { mrv: null }, triceps: { mv: 'x' } }]);
    const poidsDepart = choix([54, 63, 72, 84, 97, 118]), pente = (alea() - 0.55) * 0.1;
    const kcalHabituelles = choix([1500, 1900, 2300, 2800, 3300]);
    // Le poids visé : près du poids de départ, déjà atteint, à l'opposé de la tendance, effacé.
    if (chance(0.6)) profil.poidsVise = choix([dixieme(poidsDepart - 6), dixieme(poidsDepart + 4), dixieme(poidsDepart + pente * nJours), dixieme(poidsDepart - 0.2), 0, null, '70', dixieme(poidsDepart - 40)]);
    if (balance || chance(0.3)) {
      profil.mesures = {};
      const grasDepart = choix([12, 18, 24, 31]), penteGras = (alea() - 0.6) * 0.06, tour = choix([74, 82, 96, 104]);
      for (let k = nJours; k >= -1; k--) {
        const m = {};
        if (balance && chance(0.45)) {
          m.grassePct = chance(0.05) ? choix([0, 1.5, 80, null, '', '21.5']) : dixieme(grasDepart + penteGras * (nJours - k) + (alea() - 0.5) * 0.8);
          if (chance(0.7)) m.poids = chance(0.05) ? choix([0, null, '71.2']) : dixieme(poidsDepart + pente * (nJours - k) + (alea() - 0.5) * 0.6);
          if (chance(0.6)) m.muscleKg = chance(0.05) ? choix([null, 0, '30']) : dixieme(poidsDepart * 0.42 + (alea() - 0.5));
          if (chance(0.3)) m.osKg = dixieme(3 + alea());
          if (chance(0.4)) m.eauPct = dixieme(52 + alea() * 8);
        }
        // Les mensurations : de temps en temps, pas toutes à la fois.
        if (chance(0.06)) {
          if (chance(0.8)) m.tailleCm = chance(0.08) ? choix([0, null, '81']) : dixieme(tour - (nJours - k) * 0.02 + (alea() - 0.5) * 1.5);
          if (chance(0.5)) m.hanchesCm = dixieme(tour + 12 + (alea() - 0.5) * 2);
          if (chance(0.4)) m.poitrineCm = dixieme(tour + 18 + (nJours - k) * 0.01);
          if (chance(0.4)) m.brasCm = choix([33, 34.5, 36, 36.05]);
          if (chance(0.3)) m.cuisseCm = dixieme(56 + alea() * 4);
        }
        if (Object.keys(m).length) profil.mesures[jour(k)] = m;
      }
      if (chance(0.05)) profil.mesures[jour(2)] = choix([null, 'abc', 0]);
    }

    // Les programmes et l'historique des séances (la plus récente d'abord, comme l'appli les garde).
    const programmes = Array.from({ length: choix([0, 0, 1, 2, 3, 4]) }, (x, i) => ({
      id: 'p' + 'ABCD'[i], nom: ['Haut du corps', 'Jambes', 'Push', 'Tirage — dos'][i],
      exercices: Array.from({ length: entier(2, 5) }, (y, e) => ({ exerciceId: 'e' + (i * 3 + e), series: Array.from({ length: entier(2, 5) }, () => ({ poids: choix([null, 20, 60]), reps: 10 })) })),
      maj: 1
    }));
    const joursHabituels = [1, 2, 3, 4, 5, 6, 0].filter(() => chance(0.4));
    const semaines = choix([0, 1, 2, 4, 9, 14, 30]), pauseJours = chance(0.2) ? entier(8, 16) : 0;
    const seances = [], joursDeSeance = {};
    for (let k = semaines * 7; k >= 1; k--) {
      const d = jour(k), w = dateLocale(d).getDay();
      if (k <= pauseJours || !joursHabituels.includes(w) || !chance(regulier ? 0.85 : 0.5)) continue;
      const p = programmes.length ? (chance(0.6) ? programmes[joursHabituels.indexOf(w) % programmes.length] : choix(programmes)) : null;
      const debut = new Date(d + 'T' + choix(['06:45', '12:10', '18:30', '20:05']) + ':00').getTime() + entier(0, 40) * 60000;
      const duree = entier(35, 95);
      const s = { id: 'h' + k, date: d, debut, fin: debut + duree * 60000, dureeMin: chance(0.9) ? duree : choix([0, null]), maj: debut };
      if (p && chance(0.7)) s.programmeId = p.id;
      if (p && chance(0.6)) s.programmeNom = p.nom;
      const exos = p && chance(0.85) ? p.exercices.map(e => e.exerciceId) : Array.from({ length: entier(1, 5) }, () => chance(0.5) ? choix(REELS) : chance(0.35) ? choix(Object.keys(PERSOS)) : 'e' + entier(0, 11));
      s.exercices = exos.map(id => {
        const x = { exerciceId: id, series: Array.from({ length: entier(1, 5) }, () => ({ poids: chance(0.05) ? choix([0, null, '55']) : choix([40, 42.5, 60, 80, 100]), reps: chance(0.04) ? choix([0, null, '8']) : entier(5, 12), fait: chance(0.92), ...(chance(0.1) ? { technique: choix(['echauffement', 'echec', 'degressif', 'normal']) } : {}), ...(chance(0.15) ? { rir: choix([0, 1, 2, 3, 5, 6, 8, '2', '', null]) } : {}) })) };
        // Un exercice que la bibliothèque ne connaît pas garde le nom noté dans la séance ; pour les autres, la bibliothèque l'emporte.
        if (PERSOS[id]) x.nom = PERSOS[id]; else if (!REELS.includes(id)) x.nom = 'Exercice ' + id; else if (chance(0.2)) x.nom = 'ancien nom';
        return x;
      });
      seances.unshift(s);
      joursDeSeance[d] = s;
    }
    if (chance(0.5)) {
      const r = {};
      if (chance(0.8)) r.mode = choix(['auto', 'auto', 'jours', 'off']);
      if (chance(0.6)) r.jours = [0, 1, 2, 3, 4, 5, 6].filter(() => chance(0.35));
      profil.seancesPrevues = r;
    }

    // Les journées : repas, eau, pesées, pas, sport, changements d'objectif.
    const NOMS = ['Riz basmati cuit', 'Blanc de poulet', 'Œufs', 'Pâtes complètes', 'Skyr nature', 'Banane', 'Flocons d\'avoine', 'Saumon', 'Huile d\'olive', 'Pain complet', 'Amandes', 'Yaourt grec'];
    const aliment = kcal => {
      const a = { name: choix(NOMS), kcal: chance(0.03) ? choix(['120', null, '', 'abc']) : kcal,
        p: dixieme(kcal * 0.06 * alea()), c: dixieme(kcal * 0.12 * alea()), f: dixieme(kcal * 0.04 * alea()) };
      if (chance(0.5)) a.grams = choix([50, 100, 150, 180, 250, '120']);
      if (chance(0.3)) { a.fib = dixieme(alea() * 8); a.suc = chance(0.1) ? '' : dixieme(alea() * 20); a.sel = Math.round(alea() * 150) / 100; a.ags = chance(0.1) ? null : dixieme(alea() * 9); }
      return a;
    };
    const sport = d => {
      if (joursDeSeance[d] && chance(0.8)) {
        const s = joursDeSeance[d], faites = s.exercices.reduce((n, e) => n + e.series.filter(x => x.fait).length, 0);
        return { type: 'musculation', time: s.dureeMin || 0, seriesFaites: faites, source: 'seance' };
      }
      const w = { type: choix(['course', 'natation', 'cyclisme', 'hiit', 'marche_rapide', 'rameur', 'foot', 'musculation', 'yoga', 'course', 'course']), time: choix([20, 35, 50, 75, '45', 0, 12.5]) };
      if (chance(0.6)) w.distance = choix([3, 5.2, 8, 12.5, 30, 0.2, 1.5, '10']);
      if (chance(0.5)) w.intensite = choix([1, 2, 3, '3', 7]);
      if (chance(0.03)) delete w.type;
      return w;
    };
    const journees = {};
    for (let k = nJours; k >= -3; k--) {
      const d = jour(k);
      if (k < 0 && !chance(0.15)) continue;
      const j = {};
      // Des semaines entières sans rien noter, parfois.
      const trou = chance(0.04);
      if (!trou && chance(regulier ? 0.88 : 0.4)) {
        j.meals = {};
        const we = [0, 6].includes(dateLocale(d).getDay());
        const total = kcalHabituelles * (0.75 + alea() * 0.5) * (chance(0.12) ? 0.3 : 1) * (we ? 1.18 : 1);
        ['breakfast', 'lunch', 'snack', 'dinner'].forEach(m => { if (chance(0.8)) j.meals[m] = Array.from({ length: entier(1, 2) }, () => aliment(Math.round(total / 6))); });
      }
      if (chance(regulier ? 0.45 : 0.12)) j.weight = chance(0.05) ? choix(['72.5', 0, null, -3]) : dixieme(poidsDepart + pente * (nJours - k) + (alea() - 0.5) * 1.2);
      if (chance(0.55)) j.steps = choix([0, 2500, 4000, 6800, 9500, 14000, '8000']);
      if (chance(0.5)) j.eauMl = choix([0, 500, 1250, 1750, 2500, 3200, '1500']);
      if (chance(0.04) || k === nJours && chance(0.5)) j.goal = choix(['seche', 'masse', 'maintien', 'recomposition', null]);
      if (joursDeSeance[d] ? chance(0.85) : chance(0.2)) j.workouts = Array.from({ length: entier(1, 2) }, () => sport(d));
      // Une journée notée à l'ancienne : un seul sport, à plat. Pas dans la semaine en cours : l'appli web ouvre ces
      // journées-là dès son lancement (la reprise de la semaine), ce qui les convertit avant tout calcul — ailleurs,
      // le sport d'une journée à l'ancienne ne compte, pour l'eau et pour l'ajustement, qu'une fois la journée ouverte.
      // Pas non plus au-delà des 365 jours : Progrès n'ouvre que les journées de l'année (et, selon ce qui est noté,
      // quelques-unes de la semaine d'avant) — celles-là resteraient à l'ancienne d'un côté et pas de l'autre.
      if (!j.workouts && k > 7 && chance(0.03)) { const type = choix(['course', 'cyclisme']), duree = choix([30, '45']); if (k < 365) { j.hasWorkout = 'oui'; j.workoutType = type; j.workoutTime = duree; } }
      if (Object.keys(j).length || chance(0.3)) journees[d] = j;
    }

    return entrer(graine, auj, journees, profil, programmes, seances);
  };

  /* ----- Une période : nommée, ou une plage choisie à la main ----- */
  B.periode = p => {
    const a = document.getElementById('slider-start'), b = document.getElementById('slider-end');
    if (Array.isArray(p)) { periodeStats = 'perso'; a.value = String(p[0]); b.value = String(p[1]); rendrePeriodesStats(); }
    else { periodeStats = p; appliquerPeriodeStats(); }
    majPeriodeAffichee();
    const { s, e } = bornesPlage();
    return { periode: p, s, e, resume: texte(document.getElementById('stats-periode-resume')), duree: texte(document.getElementById('plage-duree')),
      du: texte(document.getElementById('start-date-label')), au: texte(document.getElementById('end-date-label')), libelle: texte(document.getElementById('pg-periode-lib')),
      bilan: net(bilanPeriode(s, e)) };
  };

  /* ----- « Analyser ma période » : ce que l'IA reçoit, et ce que la page affiche ----- */
  B.analysePeriode = async () => {
    const generer = geminiGenerate, indisponible = iaIndisponible;
    let appel = null;
    geminiGenerate = async (parts, type) => { appel = { parts: JSON.parse(JSON.stringify(parts)), type }; return '  Une analyse de test.\n'; };
    iaIndisponible = () => false;
    const boite = document.getElementById('analysis-box-stats'), chargeur = document.getElementById('analysis-loader-stats');
    boite.textContent = ''; boite.classList.add('hidden'); chargeur.classList.add('hidden');
    try { await lancerAnalysePeriode(); } finally { geminiGenerate = generer; iaIndisponible = indisponible; }
    return { appel, boite: boite.classList.contains('hidden') ? null : boite.textContent, chargeur: !chargeur.classList.contains('hidden') };
  };

  /* ----- « Analyser ma journée » et « Idées de l'IA selon mes macros » : ce que l'IA reçoit, ce que la page affiche ----- */
  const sansIA = async (date, travail) => {
    const generer = geminiGenerate, indisponible = iaIndisponible, avant = currentDate;
    iaIndisponible = () => false;
    currentDate = date;
    try { return await travail(); } finally { geminiGenerate = generer; iaIndisponible = indisponible; currentDate = avant; }
  };
  B.analyseJour = date => sansIA(date, async () => {
    let appel = null;
    geminiGenerate = async (parts, type) => { appel = { parts: JSON.parse(JSON.stringify(parts)), type }; return '  Une analyse de test.\n'; };
    const boite = document.getElementById('analysis-box'), chargeur = document.getElementById('analysis-loader');
    boite.textContent = ''; boite.classList.add('hidden'); chargeur.classList.add('hidden');
    await lancerAnalyseJour();
    return { date, appel, boite: boite.classList.contains('hidden') ? null : boite.textContent, chargeur: !chargeur.classList.contains('hidden') };
  });
  B.idees = (date, repas, reponse) => sansIA(date, async () => {
    let appel = null;
    geminiGenerate = async (parts, type) => { appel = { parts: JSON.parse(JSON.stringify(parts)), type }; if (reponse === '__erreur__') throw new Error('panne'); return reponse; };
    const boite = document.getElementById('recette-box'), chargeur = document.getElementById('recette-loader');
    boite.innerHTML = ''; boite.classList.add('hidden'); chargeur.classList.add('hidden');
    dernieresIdeesRecettes = []; ideeRecetteDerouleeIndex = null;
    await chercherRecettesMacros(repas);
    const cartes = [...boite.querySelectorAll('.choix-recette-carte')].map(c => ({ nom: texte(c.querySelector('.off-nom')), meta: texte(c.querySelector('.off-meta')), bouton: texte(c.querySelector('.serie-paliers-toggle')) }));
    // Le premier détail déplié : ses ingrédients.
    if (cartes.length) { basculerIdeeRecette(0); cartes[0].ingredients = [...boite.querySelectorAll('.choix-recette-ingredients div')].map(d => d.textContent); }
    return { date, repas, reponse, appel, boite: cartes.length ? null : (boite.classList.contains('hidden') ? null : boite.textContent), cartes, chargeur: !chargeur.classList.contains('hidden') };
  });

  /* ----- L'onglet Corps, tel qu'il s'affiche ----- */
  // Un graphique ne redit que ce qui ne se retrouve pas dans les séries : le reste est contrôlé ici même.
  const pareil = (a, b) => JSON.stringify(net(a)) === JSON.stringify(net(b));
  const graphique = id => Chart.getChart(document.getElementById(id));
  B.corps = (s, e) => {
    afficherChiffresClesPoids(s, e);
    renderExtrasCorps(s, e);
    renderChartsPoids(s, e);
    const C = {};
    const g = document.getElementById('grille-cles');
    C.cles = [...g.querySelectorAll('.cle')].filter(c => c.querySelector('.cle-lbl')).map(c => ({ titre: texte(c.querySelector('.cle-lbl')), valeur: texte(c.querySelector('.cle-val')),
      ton: [...c.querySelector('.cle-val').classList].filter(x => x !== 'cle-val').join(' '), sous: texte(c.querySelector('.cle-sous')) || '' }));
    C.vide = (v => v && !v.querySelector('.cle-lbl') ? texte(v) : null)(g.querySelector('.cle.large'));
    const note = document.getElementById('note-tendance');
    C.note = texte(note); C.noteToujoursVisible = note.classList.contains('toujours-visible');
    C.sansGraphique = document.getElementById('poidsChart').parentElement.classList.contains('graph-vide');
    const poids = graphique('poidsChart');
    if (!pareil(poids.data.labels, globalMasterLabels.slice(s, e + 1)) || !pareil(poids.data.datasets[1].data, globalMasterWeight.slice(s, e + 1))) throw new Error('la courbe de poids ne suit pas les séries');
    C.tendance = net(poids.data.datasets[0].data);
    C.compo = [0, 1].map(k => { const v = document.getElementById('compo-val-' + k), vide = v.parentNode.parentNode.classList.contains('compo-case--vide'), c = graphique('compo-chart-' + k);
      if (!vide && !pareil(c.data.datasets[0].data, [globalMasterGrasse, globalMasterMuscle][k].slice(s, e + 1))) throw new Error('la courbe de composition ne suit pas les séries');
      return { nom: texte(v.previousElementSibling), texte: texte(v), vide }; });
    C.noteCompo = texte(document.getElementById('note-compo'));
    C.sansCompo = document.getElementById('compo-grille').classList.contains('hidden');
    C.projection = texte(document.getElementById('pg-projection-corps'));
    const m = document.getElementById('pg-mensurations');
    C.mensurations = [...m.querySelectorAll('.pg-mesure')].map(l => [texte(l.querySelector('b')), texte(l.querySelector('span')), texte(l.querySelector('em')), l.querySelector('em').className]);
    C.mensurationsVide = texte(m.querySelector('.pg-vide'));
    C.legendeMensurations = texte(m.querySelector('.pg-legende-note'));
    return C;
  };

  /* ----- L'onglet Repas, tel qu'il s'affiche ----- */
  B.repas = (s, e) => {
    afficherChiffresClesNutrition(s, e);
    renderExtrasNutrition(s, e);
    renderChartsNutrition(s, e);
    const R = {};
    const g = document.getElementById('grille-cles-nutrition');
    R.cles = [...g.querySelectorAll('.cle')].filter(c => c.querySelector('.cle-lbl')).map(c => { const ev = c.querySelector('.cle-evol');
      return { titre: texte(c.querySelector('.cle-lbl')), valeur: texte(c.querySelector('.cle-val')), ton: [...c.querySelector('.cle-val').classList].filter(x => x !== 'cle-val').join(' '),
        sous: texte(c.querySelector('.cle-sous')) || '', evolution: ev ? { texte: texte(ev), sens: [...ev.classList].filter(x => x !== 'cle-evol').join(' ') } : null, large: c.classList.contains('large') }; });
    R.vide = (v => v && !v.querySelector('.cle-lbl') ? texte(v) : null)(g.querySelector('.cle.large'));
    const cst = document.getElementById('pg-constat-nutrition').querySelector('.pg-constat');
    R.constat = cst ? { titre: texte(cst.querySelector('b')), texte: texte(cst.querySelector(':scope > div > span')) } : null;
    // Les courbes : ce qui a été mangé et l'objectif de chaque jour, tels qu'ils sont dans les séries.
    const tranche = a => a.slice(s, e + 1);
    const attendues = { caloriesChart: [globalMasterConsumed, globalMasterTarget], 'macroChart-p': [globalMasterProtein, globalMasterCibleP], 'macroChart-c': [globalMasterCarbs, globalMasterCibleC],
      'macroChart-f': [globalMasterFat, globalMasterCibleF], eauChart: [globalMasterEauBue, globalMasterEauObjectif] };
    R.courbes = Object.keys(attendues).map(id => { const c = graphique(id);
      if (!pareil(c.data.labels, tranche(globalMasterLabels)) || !pareil(c.data.datasets[0].data, tranche(attendues[id][0])) || !pareil(c.data.datasets[1].data, tranche(attendues[id][1]))) throw new Error('la courbe ' + id + ' ne suit pas les séries');
      return c.data.datasets.map(d => d.label); });
    // Les week-ends grisés : les jours donnés à l'extension qui les peint, selon sa règle (rien au-delà de 95 jours).
    const dates = graphique('caloriesChart').options.plugins.weekEnds.dates;
    R.weekEnds = dates.length > 95 ? [] : dates.map(d => { const j = new Date(d + 'T12:00:00').getDay(); return j === 0 || j === 6; });
    const rp = document.getElementById('pg-repartition'), barre = rp.querySelector('.pg-repart');
    R.repartitionVide = texte(rp.querySelector('.pg-vide'));
    R.repartition = barre ? { dit: barre.getAttribute('aria-label'), parts: [...barre.querySelectorAll('i')].map(i => i.style.flexGrow), legende: [...rp.querySelectorAll('.pg-legende span')].map(texte) } : null;
    const ta = document.getElementById('pg-top-aliments');
    R.alimentsVide = texte(ta.querySelector('.pg-vide'));
    R.aliments = [...ta.querySelectorAll('.pg-fait')].map(f => { const d = f.querySelector('div');
      return [texte(d.querySelector('b')), Number(/· (\d+) fois/.exec(texte(d))[1]), texte(d.querySelector('span'))]; });
    return R;
  };

  /* ----- L'onglet Muscu, tel qu'il s'affiche ; `choix` : 0 = l'exercice que l'appli propose, 1 = un autre de la liste ----- */
  B.muscu = (choix) => {
    const { debut, fin } = bornesMuscuIso();
    const sel = document.getElementById('muscu-exo-select');
    sel.innerHTML = ''; sel.value = '';
    renderStatsMuscu(debut, fin);
    if (choix) {
      const options = [...sel.options];
      if (options.length) { sel.value = options[(debut.length + fin.charCodeAt(9) + options.length) % options.length].value; renderStatsMuscu(debut, fin); }
    }
    const M = { debut, fin, choix };
    const q = (el, s) => el.querySelector(s);
    M.cles = [...document.querySelectorAll('#muscu-stats-totaux > div')].map(c => { const ev = q(c, '.cle-evol');
      return { titre: texte(q(c, 'small')), valeur: texte(q(c, '.stats-valeur')), evolution: ev ? texte(ev) : '', sens: ev ? [...ev.classList].filter(x => x !== 'cle-evol').join(' ') : '' }; });
    const f = document.getElementById('pg-force');
    M.forceVide = texte(q(f, '.pg-vide'));
    M.force = [...f.querySelectorAll('.pg-lift')].map(l => { const em = q(l, 'em'), i = q(em, 'i'), sp = q(l, 'svg.pg-mini');
      return { nom: texte(q(l, 'b')), serie: texte(q(l, ':scope > div > span')), valeur: [...em.childNodes].filter(n => n.nodeType === 3).map(n => n.textContent).join('').trim(),
        evolution: i ? texte(i) : '', sens: i ? i.className : '', spark: sp ? sp.querySelectorAll('path')[1].getAttribute('d') : null }; });
    M.legendeForce = texte(q(f, '.pg-legende-note'));
    const rc = document.getElementById('muscu-stats-records');
    M.recordsVide = texte(q(rc, '.vide'));
    M.records = [...rc.children].filter(d => q(d, 'strong')).map(d => [texte(q(d, 'span')), texte(q(d, 'strong'))]);
    const nf = document.getElementById('muscu-force-container');
    M.niveauxNotes = [...nf.querySelectorAll(':scope > .note')].map(texte);
    M.niveaux = [...nf.querySelectorAll('.force-carte')].map(c => ({ nom: texte(q(c, '.force-carte-titre')), titre: texte(q(c, '.jauge-force-texte')), notes: [...c.querySelectorAll('.note')].map(texte),
      paliers: [...c.querySelectorAll('.jauge-force-legende > div')].map(d => [texte(q(d, 'b')), texte(q(d, 'small'))]), position: q(c, '.jauge-force-marqueur') ? q(c, '.jauge-force-marqueur').style.left : null }));
    const inst = nom => window[nom] ? { etiquettes: window[nom].data.labels.slice(), valeurs: net(window[nom].data.datasets[0].data), nom: window[nom].data.datasets[0].label } : null;
    M.mois = inst('muscuParMoisChartInstance');
    M.groupes = inst('muscuGroupeChartInstance');
    const pr = document.getElementById('muscu-stats-programmes');
    M.programmesVide = texte(q(pr, '.vide'));
    M.programmes = [...pr.querySelectorAll('.historique-carte')].map(b => [JSON.parse(/voirDetailProgramme\((.*)\)/.exec(b.getAttribute('onclick'))[1]), texte(q(b, '.historique-carte-nom')), texte(q(b, '.historique-carte-date')), texte(q(b, '.historique-carte-meta'))]);
    M.exercices = [...sel.options].map(o => [o.value, o.text]);
    M.exercice = sel.value || null;
    M.progression = inst('muscuProgressionChartInstance');
    const pv = document.getElementById('muscu-progression-vide');
    M.progressionVide = pv.style.display === 'block' ? texte(pv) : null;
    return M;
  };

  /* ----- L'onglet Résumé, tel qu'il s'affiche ----- */
  /* ----- « Ta maintenance réelle » expliquée : la feuille qu'ouvre la carte ----- */
  B.maintenance = () => {
    const c = document.getElementById('maintenance-explication');
    c.innerHTML = '';
    ouvrirExplicationMaintenance();
    const tete = c.querySelector('.mx-tete');
    const R = { valeur: texte(tete.querySelector('b')), intro: texte(tete.querySelector('p')), sections: [] };
    c.querySelectorAll(':scope > section').forEach(sec => {
      const ech = sec.querySelector('.mx-echelle'), repere = ech && ech.querySelector('.mx-repere');
      R.sections.push({
        titre: texte(sec.querySelector('h4')),
        lignes: [...sec.querySelectorAll('ul.mx-calcul > li')].map(li => ({ libelle: texte(li.querySelector('span')), detail: li.querySelector('small') ? texte(li.querySelector('small')) : '',
          valeur: texte(li.querySelector('b')), total: li.classList.contains('mx-total'), fait: li.classList.contains('fait') })),
        echelle: ech ? { pct: texte(repere), zone: [...ech.querySelectorAll('.mx-barre i')].findIndex(i => i.classList.contains('ici')), position: repere.style.left,
          zones: [...ech.querySelectorAll('.mx-zones span')].map(z => [texte(z).replace(texte(z.querySelector('small')), '').trim(), texte(z.querySelector('small'))]) } : null,
        paragraphes: [...sec.querySelectorAll(':scope > p')].map(texte),
        conseils: [...sec.querySelectorAll('ul.mx-conseils > li')].map(texte)
      });
    });
    fermerFeuilles();
    return R;
  };

  B.resume = () => {
    renderResumeProgres();
    const c = document.getElementById('pg-resume'), q = (el, sel) => el.querySelector(sel), R = {};
    const h = q(c, '.pg-heros');
    R.titre = texte(q(h, 'small')); R.phrase = texte(q(h, 'h3'));
    const p = q(h, ':scope > p'), bouton = q(p, 'button');
    R.sous = texte(p); R.bouton = bouton ? [texte(bouton), bouton.getAttribute('onclick')] : null;
    const svg = q(h, 'svg.pg-h-courbe');
    const xy = el => el ? [el.getAttribute('cx'), el.getAttribute('cy')] : null;
    R.courbe = svg ? { aria: svg.getAttribute('aria-label'), pesees: [...svg.querySelectorAll('circle.pg-h-pt')].map(xy), tendance: q(svg, 'path.pg-h-tend').getAttribute('d'),
      projection: q(svg, 'path.pg-h-proj') ? q(svg, 'path.pg-h-proj').getAttribute('d') : null, cible: xy(q(svg, 'circle.pg-h-cible')), derniere: xy(q(svg, 'circle.pg-h-der')),
      textes: [...svg.querySelectorAll('text')].map(t => [t.getAttribute('x'), t.getAttribute('y'), t.getAttribute('text-anchor'), t.textContent]) } : null;
    R.puces = [...h.querySelectorAll('.pg-heros-puces > div')].map(d => [texte(q(d, 'b')), texte(q(d, 'span'))]);
    R.tuiles = [...c.querySelectorAll('.pg-grille2 .pg-tuile')].map(t => { const b = q(t, 'b'), i = q(b, 'i'), ev = q(t, '.pg-ev'), sv = q(t, 'svg.pg-mini'), ja = q(t, '.pg-jauge i');
      return { titre: texte(q(t, 'small')), valeur: b.firstChild.textContent.trim(), unite: i ? texte(i) : '', evolution: ev ? texte(ev) : '', sens: ev ? [...ev.classList].filter(x => x !== 'pg-ev').join(' ') : '',
        onglet: /choisirOngletStats\('(\w+)'\)/.exec(t.getAttribute('onclick'))[1],
        spark: sv && !sv.querySelector('rect') ? q(sv, 'path:nth-of-type(2)').getAttribute('d') : null,
        barres: sv && sv.querySelector('rect') ? [...sv.querySelectorAll('rect')].map(r => ['x', 'y', 'width', 'height', 'opacity'].map(a => r.getAttribute(a))) : null,
        ligne: sv && sv.querySelector('line') ? sv.querySelector('line').getAttribute('y1') : null, jauge: ja ? ja.style.width : null }; });
    const m = q(c, '.pg-maint');
    R.maintenance = { vide: m.classList.contains('pg-maint--vide'), titre: texte(q(m, 'small')), valeur: texte(q(m, 'b')), texte: texte(q(m, 'p')), anneau: texte(q(m, 'svg text')),
      arc: q(m, 'svg').querySelectorAll('circle')[1].getAttribute('stroke-dasharray').split(' ')[0] };
    const faits = c.querySelector('h3.pg-h');
    R.titreFaits = faits && /bougé/.test(faits.textContent) ? texte(faits) : null;
    R.faits = [...c.querySelectorAll('.pg-fait')].map(f => { const d = q(f, ':scope > div'), sp = q(d, ':scope > span'), g = q(d, 'b');
      return { icone: texte(q(f, '.pg-fait-ic')), teinte: [...q(f, '.pg-fait-ic').classList].filter(x => x.startsWith('pg-f-'))[0].slice(5), gras: texte(g),
        suite: [...d.childNodes].filter(n => n.nodeType === 3).map(n => n.textContent).join(''), sous: texte(sp) }; });
    const reg = [...c.querySelectorAll('h3.pg-h')].find(x => x.textContent.trim() === 'Régularité').nextElementSibling;
    const serie = q(reg, '.pg-serie');
    R.serie = { flamme: serie.querySelector('.pg-flamme') ? texte(serie.querySelector('.pg-flamme')) : null, texte: texte(serie.querySelector('.pg-flamme') ? serie.querySelector('.pg-flamme').nextElementSibling : serie.querySelector('span')) };
    R.calendrier = [...reg.querySelectorAll('.pg-cal i')].map(i => [i.className, i.getAttribute('aria-label')]);
    R.legende = [...reg.querySelectorAll('.pg-legende span')].map(texte);
    R.noteCalendrier = texte(q(reg, '.pg-legende-note'));
    return R;
  };

  /* ----- Séries par muscle (8 semaines) et semaine en cours, telles qu'elles s'affichent ----- */
  B.zones = () => {
    const q = (el, s) => el.querySelector(s);
    const lireGrille = () => { const g = document.getElementById('pg-grille-muscu');
      return { vide: texte(q(g, '.pg-vide')), tete: [...g.querySelectorAll('.zones-grille-tete [role=columnheader]')].map(texte), encours: [...g.querySelectorAll('.zones-grille-tete .zones-grille-encours')].length,
        lignes: [...g.querySelectorAll('.zones-grille-ligne')].filter(l => !l.classList.contains('zones-grille-tete')).map(l => ({ nom: texte(q(l, '[role=rowheader]')),
          cases: [...l.querySelectorAll('.zones-case')].map(c => ({ texte: texte(c), zone: [...c.classList].filter(x => x.startsWith('zones-case--')).map(x => x.slice(12))[0] || 'vide', aria: c.getAttribute('aria-label') })) })),
        bouton: texte(q(g, '.zones-grille-plus')), legende: [...g.querySelectorAll('.zones-grille-legende span')].map(texte), note: texte(q(g, '.pg-legende-note')) }; };
    const Z = {};
    grilleMuscuComplete = false; renderGrilleMuscu('pg-grille-muscu'); Z.grille = lireGrille();
    grilleMuscuComplete = true; renderGrilleMuscu('pg-grille-muscu'); Z.grilleComplete = lireGrille();
    grilleMuscuComplete = false;
    renderZonesMuscu('muscu-zones-container');
    const z = document.getElementById('muscu-zones-container');
    const ligne = l => ({ nom: texte(q(l, '.zone-ligne-tete span')), resume: texte(q(l, '.zone-ligne-tete span:nth-child(2)')), phrase: texte(q(l, '.zone-ligne-note')),
      segs: [...l.querySelectorAll('.zone-seg')].map(sg => [sg.style.flexGrow, q(sg, 'b').style.width]) });
    const detail = d => ({ titre: texte(q(d, 'summary')), lignes: [...d.querySelectorAll('.faisceau-ligne')].map(f => [texte(q(f, '.faisceau-tete span:nth-child(1)')), texte(q(f, '.faisceau-tete span:nth-child(2)')), q(f, '.faisceau-barre b').style.width]),
      alertes: [...d.querySelectorAll('.alerte-volume-seance span')].map(texte), notes: [...d.querySelectorAll('.faisceaux-note')].map(texte) });
    Z.titre = texte(q(z, '.titre-section')); Z.note = texte(q(z, 'p.note'));
    Z.actifs = []; Z.inactifs = null; Z.aucun = null;
    for (const e of z.children) {
      if (e.classList.contains('zone-ligne')) Z.actifs.push({ ligne: ligne(e), detail: null });
      else if (e.classList.contains('faisceaux')) Z.actifs[Z.actifs.length - 1].detail = detail(e);
      else if (e.tagName === 'DETAILS') Z.inactifs = { titre: texte(q(e, 'summary')), lignes: [...e.querySelectorAll('.zone-ligne')].map(ligne) };
      else if (e.tagName === 'P' && /Aucune série faite/.test(e.textContent)) Z.aucun = texte(e);
    }
    Z.titres = [...z.querySelectorAll(':scope > .titre-section')].map(texte);
    Z.legendeZones = [...z.querySelectorAll('.zones-legende-item')].map(i => [texte(q(i, 'b')), texte(q(i, '.zones-sigle')), texte(q(i, 'small'))]);
    return Z;
  };

  /* ----- L'onglet Cardio, tel qu'il s'affiche, pour le sport choisi (rien : celui que l'appli propose) ----- */
  B.cardio = (s, e, sport) => {
    cardioAllureType = sport == null ? null : sport;
    renderExtrasCardio();
    renderStatsCardio();
    renderPasProgres();
    const C = { voulu: sport == null ? null : sport, sport: cardioAllureType };
    const sem = document.getElementById('pg-cardio-semaine');
    C.semaine = { pourcent: texte(sem.querySelector('svg text')), arc: sem.querySelectorAll('circle')[1].getAttribute('stroke-dasharray').split(' ')[0], titre: texte(sem.querySelector('small')),
      minutes: sem.querySelector('b').firstChild.textContent.replace(/\s+/g, ' ').trim(), sur: texte(sem.querySelector('.pg-sur')), conseil: texte(sem.querySelector('p')) };
    C.tuiles = [...document.querySelectorAll('#pg-cardio-tuiles .pg-tuile')].map(t => { const b = t.querySelector('b'), i = b.querySelector('i'), ev = t.querySelector('.pg-ev');
      return { titre: texte(t.querySelector('small')), valeur: b.firstChild.textContent.replace(/\s+/g, ' ').trim(), unite: i ? texte(i) : '', evolution: ev ? texte(ev) : '',
        sens: ev ? [...ev.classList].filter(x => x !== 'pg-ev').join(' ') : '' }; });
    // Les minutes par semaine : trois piles (facile, modérée, intense comptée double) et la ligne d'objectif.
    const sm = graphique('cardioSemainesChart');
    C.semaines = { etiquettes: sm.data.labels.slice(), noms: sm.data.datasets.map(d => d.label), piles: net(sm.data.datasets.slice(0, 3).map(d => d.data)), objectif: net(sm.data.datasets[3].data) };
    C.noteSemaines = texte(document.getElementById('note-cardio-semaines'));
    // L'allure : les sports proposés, la courbe, ce que dit un point touché, l'écriture de l'axe.
    const nav = document.getElementById('cardio-allure-nav');
    C.sports = [...nav.querySelectorAll('button')].map(b => [/choisirAllureCardio\("(.*)"\)/.exec(b.getAttribute('onclick'))[1], texte(b), b.getAttribute('aria-pressed') === 'true']);
    C.choixCache = nav.classList.contains('hidden');
    const al = graphique('cardioAllureChart'), jeu = al.data.datasets[0];
    C.allure = { etiquettes: al.data.labels.slice(), nom: jeu.label, valeurs: net(jeu.data), aLEnvers: al.options.scales.y.reverse === true,
      bulles: jeu.data.map((v, i) => al.options.plugins.tooltip.callbacks.label({ dataIndex: i }).trim()), axe: jeu.data.map(v => al.options.scales.y.ticks.callback(v)),
      repliee: document.getElementById('cardioAllureChart').parentElement.classList.contains('pg-replie') };
    const na = document.getElementById('note-cardio-allure');
    C.noteAllure = texte(na); C.noteAllureVide = na.classList.contains('pg-vide');
    C.records = [...document.querySelectorAll('#cardio-records .cardio-record')].map(r => [texte(r.querySelector('b')), texte(r.querySelector('span')), texte(r.querySelector('small')) || '']);
    // Les pas : la courbe ne redit que les séries.
    const pt = document.getElementById('pg-pas-tete'), em = pt.querySelector('em');
    C.pas = { valeur: texte(pt.querySelector('b')), legende: texte(pt.querySelector('span')), evolution: em ? texte(em) : '', sens: em ? em.className : '' };
    const pc = graphique('stepsChart');
    if (!pareil(pc.data.labels, globalMasterLabels.slice(s, e + 1)) || !pareil(pc.data.datasets[0].data, globalMasterSteps.slice(s, e + 1))) throw new Error('la courbe des pas ne suit pas les séries');
    return C;
  };
}

(async () => {
  const navigateur = await lancerNavigateur();
  const sortie = {};
  let g = 4242;
  const alea = () => { g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; return g / 4294967296; };
  const entier = (a, b) => a + Math.floor(alea() * (b - a + 1));
  try {
    const { page, erreurs } = await ouvrirAppli(navigateur, { horloge: T0 });
    await page.evaluate(() => { allerA('stats'); choisirOngletStats('poids'); });
    await page.evaluate(installerBanc);
    if (!await page.evaluate(() => typeof Chart !== 'undefined')) throw new Error('Chart.js manque dans la page');
    sortie.tables = await page.evaluate(() => ({ periodes: PERIODES_STATS, libelles: LIBELLES_PERIODE, pro: PERIODES_STATS.map(p => periodePro(p[0])), profondeur: JOURS_STATS, mensurations: MENSURATIONS.map(m => [m[0], m[2]]) }));
    sortie.comptes = [];
    for (let k = 0; k < NB_COMPTES + DIRIGES.length; k++) {
      const t = T0 + k * 86400000 * 3 + entier(0, 20000) * 1000, dirige = DIRIGES[k - NB_COMPTES];
      await page.clock.setFixedTime(t);
      const compte = dirige ? await page.evaluate(d => __banc.dirige(d.nom, d.jours, d.profil, d.seances), dirige) : await page.evaluate(graine => __banc.compte(graine), 83000 + k * 104729);
      compte.t = t;
      compte.zones = await page.evaluate(() => __banc.zones());
      // Les analyses de la journée et les idées de repas, en quelques jours : aujourd'hui, les derniers jours notés, ceux d'une séance.
      const notes = Object.keys(compte.journees).sort().reverse(), dates = [compte.aujourdHui];
      [0, 1, 2, 5, 11, 25].forEach(i => { if (notes[i] && !dates.includes(notes[i])) dates.push(notes[i]); });
      (compte.seances || []).map(x => x.date).filter(d => typeof d === 'string').slice(0, 3).forEach(d => { if (!dates.includes(d)) dates.push(d); });
      compte.analysesJour = [];
      for (const d of dates) compte.analysesJour.push(await page.evaluate(d => __banc.analyseJour(d), d));
      const REPONSES = ['[{"nom":"Skyr aux fruits rouges","kcal":230.4,"p":24.6,"c":18.2,"f":4.4,"ingredients":["200 g de skyr","80 g de fruits rouges"]},{"nom":"Omelette aux légumes","kcal":360,"p":22,"c":4,"f":28,"ingredients":["3 œufs"]}]',
        'Voici mes idées : [{"nom":"","kcal":"abc","p":null,"ingredients":"x"},{"nom":"Soupe <b>chaude</b>","kcal":120.5,"c":9.5,"ingredients":[1,2,3]}] Bon appétit.', 'Je ne sais pas quoi proposer.', '[]', '__erreur__'];
      compte.idees = [];
      let v = 0;
      for (const d of dates.slice(0, 3)) for (const repas of [null, 'breakfast', 'lunch', 'snack', 'dinner']) compte.idees.push(await page.evaluate(([d, repas, rep]) => __banc.idees(d, repas, rep), [d, repas, REPONSES[v++ % REPONSES.length]]));
      // Toutes les périodes nommées, puis des plages choisies à la main (un seul jour, à cheval sur le début des données, tout au
      // bout) ; la dernière est celle dont la période d'avant commence pile au premier des 365 jours.
      const bord = 3 + (k * 7) % 120;
      const plages = ['7', '30', '90', '180', '365', 'tout', [364, 364], [entier(0, 300), entier(301, 364)], [entier(200, 350), entier(351, 364)], [0, entier(0, 40)], [bord, 2 * bord - 1]];
      compte.periodes = [];
      for (const p of plages) {
        // L'onglet Cardio : avec le sport que l'appli propose, puis avec un sport demandé (qu'il ait ou non des sorties).
        const autre = dirige && dirige.sport || ['course', 'cyclisme', 'natation', 'marche_rapide', 'rameur', 'yoga'][(k + compte.periodes.length) % 6];
        compte.periodes.push(await page.evaluate(async ([p, autre]) => { const r = __banc.periode(p); r.corps = __banc.corps(r.s, r.e); r.repas = __banc.repas(r.s, r.e);
          r.cardio = [__banc.cardio(r.s, r.e, null), __banc.cardio(r.s, r.e, autre)]; r.muscu = [__banc.muscu(0), __banc.muscu(1)]; r.synthese = __banc.resume(); r.maintenance = __banc.maintenance(); r.analyse = await __banc.analysePeriode(); return r; }, [p, autre]));
      }
      sortie.comptes.push(compte);
    }
    if (erreurs.length) throw new Error('erreurs JavaScript dans la page : ' + erreurs.join(' | '));
  } finally { await navigateur.close(); }
  let commit = 'inconnu';
  try { commit = require('child_process').execFileSync('git', ['-C', SOURCE, 'rev-parse', '--short', 'HEAD'], { encoding: 'utf8' }).trim(); } catch (e) {}
  fs.mkdirSync(SORTIE, { recursive: true });
  fs.writeFileSync(path.join(SORTIE, 'progres.json'), JSON.stringify(Object.assign({ appli_web: commit }, sortie)) + '\n');
  const P = sortie.comptes.flatMap(c => c.periodes);
  console.log(`${sortie.comptes.length} comptes (dont ${DIRIGES.length} dirigés) : ${sortie.comptes.reduce((n, c) => n + Object.keys(c.journees).length, 0)} journées, ${sortie.comptes.filter(c => c.series.poids.some(x => x != null)).length} avec des pesées, `
    + `${sortie.comptes.filter(c => c.series.grasse.some(x => x != null)).length} avec une composition`);
  console.log(`${P.length} périodes : ${P.filter(p => p.corps.cles.length).length} avec des pesées, ${P.filter(p => p.bilan.rythmeSemaine != null).length} avec un rythme, `
    + `${P.filter(p => p.corps.projection && !/^Fixer/.test(p.corps.projection)).length} projections, ${P.filter(p => p.corps.mensurations.length).length} avec des mensurations, ${P.filter(p => !p.corps.sansCompo).length} avec une composition`);
  console.log(`Repas : ${P.filter(p => p.repas.cles.length).length} périodes renseignées, ${P.filter(p => p.repas.cles.some(c => c.evolution)).length} comparées à la période d'avant, `
    + `${P.filter(p => p.repas.constat).length} constats du week-end, ${P.filter(p => p.repas.cles.length === 5).length} avec « Jours notés », ${P.filter(p => p.repas.aliments.length).length} avec des aliments`);
  const K = P.flatMap(p => p.cardio);
  console.log(`Cardio : ${P.filter(p => p.cardio[0].semaines.piles.some(l => l.some(v => v > 0))).length} périodes avec des séances, ${K.filter(c => c.allure.valeurs.length >= 3).length} courbes d'allure `
    + `(${K.filter(c => c.allure.aLEnvers && c.allure.valeurs.length).length} en minutes, ${K.filter(c => !c.allure.aLEnvers && c.allure.valeurs.length).length} en km/h), `
    + `${K.filter(c => c.voulu && c.sport === c.voulu).length} sports demandés et trouvés, ${K.filter(c => c.voulu && c.sport !== c.voulu).length} remplacés, ${P.filter(p => p.cardio[0].pas.valeur).length} périodes avec des pas, `
    + `${P.filter(p => p.cardio[0].pas.evolution).length} comparées`);
  const sortes = {};
  P.forEach(p => { const t = (p.corps.projection || '(rien)').replace(/[\d,. ]+ kg/g, 'N kg').replace(/vers le .*\./, 'vers le J.').replace(/ Modifier$/, ''); sortes[t] = (sortes[t] || 0) + 1; });
  Object.keys(sortes).sort((a, b) => sortes[b] - sortes[a]).forEach(t => console.log(`  ${sortes[t]} × ${t}`));
  console.log(`(appli web ${commit}) → ${path.relative(process.cwd(), path.join(SORTIE, 'progres.json'))} (${Math.round(fs.statSync(path.join(SORTIE, 'progres.json')).size / 1024)} Ko)`);
})().catch(e => { console.error(e); process.exit(1); });
