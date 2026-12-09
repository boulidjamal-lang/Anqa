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
     (calories, macros, eau) et week-ends grisés, répartition moyenne des macros, aliments les plus mangés.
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
      const exos = p && chance(0.85) ? p.exercices.map(e => e.exerciceId) : Array.from({ length: entier(1, 5) }, () => 'e' + entier(0, 11));
      s.exercices = exos.map(id => ({ exerciceId: id, series: Array.from({ length: entier(1, 5) }, () => ({ poids: choix([40, 42.5, 60, 80]), reps: entier(5, 12), fait: chance(0.92) })) }));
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
      if (!j.workouts && k > 7 && chance(0.03)) { j.hasWorkout = 'oui'; j.workoutType = choix(['course', 'cyclisme']); j.workoutTime = choix([30, '45']); }
      if (Object.keys(j).length || chance(0.3)) journees[d] = j;
    }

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
    for (let k = 0; k < NB_COMPTES; k++) {
      const t = T0 + k * 86400000 * 3 + entier(0, 20000) * 1000;
      await page.clock.setFixedTime(t);
      const compte = await page.evaluate(graine => __banc.compte(graine), 83000 + k * 104729);
      compte.t = t;
      // Toutes les périodes nommées, puis des plages choisies à la main (un seul jour, à cheval sur le début des données, tout au
      // bout) ; la dernière est celle dont la période d'avant commence pile au premier des 365 jours.
      const bord = 3 + (k * 7) % 120;
      const plages = ['7', '30', '90', '180', '365', 'tout', [364, 364], [entier(0, 300), entier(301, 364)], [entier(200, 350), entier(351, 364)], [0, entier(0, 40)], [bord, 2 * bord - 1]];
      compte.periodes = [];
      for (const p of plages) {
        compte.periodes.push(await page.evaluate(p => { const r = __banc.periode(p); r.corps = __banc.corps(r.s, r.e); r.repas = __banc.repas(r.s, r.e); return r; }, p));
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
  console.log(`${sortie.comptes.length} comptes : ${sortie.comptes.reduce((n, c) => n + Object.keys(c.journees).length, 0)} journées, ${sortie.comptes.filter(c => c.series.poids.some(x => x != null)).length} avec des pesées, `
    + `${sortie.comptes.filter(c => c.series.grasse.some(x => x != null)).length} avec une composition`);
  console.log(`${P.length} périodes : ${P.filter(p => p.corps.cles.length).length} avec des pesées, ${P.filter(p => p.bilan.rythmeSemaine != null).length} avec un rythme, `
    + `${P.filter(p => p.corps.projection && !/^Fixer/.test(p.corps.projection)).length} projections, ${P.filter(p => p.corps.mensurations.length).length} avec des mensurations, ${P.filter(p => !p.corps.sansCompo).length} avec une composition`);
  console.log(`Repas : ${P.filter(p => p.repas.cles.length).length} périodes renseignées, ${P.filter(p => p.repas.cles.some(c => c.evolution)).length} comparées à la période d'avant, `
    + `${P.filter(p => p.repas.constat).length} constats du week-end, ${P.filter(p => p.repas.cles.length === 5).length} avec « Jours notés », ${P.filter(p => p.repas.aliments.length).length} avec des aliments`);
  const sortes = {};
  P.forEach(p => { const t = (p.corps.projection || '(rien)').replace(/[\d,. ]+ kg/g, 'N kg').replace(/vers le .*\./, 'vers le J.').replace(/ Modifier$/, ''); sortes[t] = (sortes[t] || 0) + 1; });
  Object.keys(sortes).sort((a, b) => sortes[b] - sortes[a]).forEach(t => console.log(`  ${sortes[t]} × ${t}`));
  console.log(`(appli web ${commit}) → ${path.relative(process.cwd(), path.join(SORTIE, 'progres.json'))} (${Math.round(fs.statSync(path.join(SORTIE, 'progres.json')).size / 1024)} Ko)`);
})().catch(e => { console.error(e); process.exit(1); });
