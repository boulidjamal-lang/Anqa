#!/usr/bin/env node
/* Les calculs du cœur Swift, vérifiés contre ceux de l'appli web.
   L'objectif du jour dépend de beaucoup de choses : le métabolisme (poids, taille, âge, masse grasse mesurée), les
   pas, les séances faites, la séance PRÉVUE (repérée dans les habitudes des huit dernières semaines), l'ajustement
   d'après la balance (28 jours de repas et de pesées), la reprise de la semaine. Ce script fabrique des comptes au
   hasard (graine fixe) — débutants, réguliers, en pause, avec ou sans balance connectée, sous plusieurs fuseaux — les
   donne à l'appli web (dépôt mon-coach) par son propre chemin (ses fonctions de réparation), et note ce que ses
   fonctions rendent : computeTargets, sumMeals, prochainesSeances, correctionMaintenance…
   Le cœur Swift (Sources/AskesisCoeur/Calculs.swift) doit rendre les mêmes chiffres sur les mêmes comptes
   (Tests/AskesisCoeurTests/CalculsTests.swift) : les deux applis affichent le même objectif.

   À relancer quand les calculs de l'appli web changent :
     node ios-natif/Coeur/Tests/generer-calculs.js <dossier du dépôt mon-coach> [comptes par fuseau]
   (le dépôt mon-coach doit avoir ses dépendances : npm ci). */
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const PAR_FUSEAU = Number(process.argv[3] || 16), SEANCES_PAR_FUSEAU = Number(process.argv[4] || 50);
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const FUSEAUX = ['UTC', 'Europe/Paris', 'America/New_York'];

/* Tout ce qui suit tourne DANS la page de l'appli web : un compte tiré au hasard, puis les calculs de l'appli. */
function dansLaPage(graine) {
  let g = (Math.imul((graine ^ 0x9e3779b9) >>> 0, 0x85ebca6b) >>> 0) || 1;
  const alea = () => { g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; return g / 4294967296; };
  for (let i = 0; i < 5; i++) alea();
  const entier = (a, b) => a + Math.floor(alea() * (b - a + 1));
  const choix = l => l[entier(0, l.length - 1)];
  const chance = p => alea() < p;
  const dixieme = x => Math.round(x * 10) / 10;
  const copie = v => JSON.parse(JSON.stringify(v));
  const auj = todayStr();
  const jour = k => shiftDate(auj, -k);

  // ----- Le compte -----
  const regulier = chance(0.65), balance = chance(0.4), nJours = choix([0, 3, 12, 25, 40, 60, 90, 120]);
  const profil = {};
  if (chance(0.9)) profil.height = choix([158, 165, 172, 180, 191, '176']);
  if (chance(0.9)) profil.age = choix([19, 27, 34, 45, 58, '31']);
  if (chance(0.95)) profil.gender = choix(['m', 'f', 'm']);
  if (chance(0.8)) profil.weight = choix([52, 64.5, 78, 95, 121]);
  if (chance(0.5)) profil.pasHabituels = choix([0, 5000, 7500, 11000, '9000']);
  if (chance(0.25)) profil.ajustementBalance = choix([true, false]);
  const poidsDepart = choix([54, 63, 72, 84, 97, 118]), pente = (alea() - 0.55) * 0.1;
  const kcalHabituelles = choix([1500, 1900, 2300, 2800, 3300]);
  if (balance) {
    profil.mesures = {};
    const grasDepart = choix([12, 18, 24, 31]), penteGras = (alea() - 0.6) * 0.06;
    for (let k = nJours; k >= 0; k--) {
      if (!chance(0.45)) continue;
      const m = { grassePct: chance(0.05) ? choix([0, 1.5, 80, null, '']) : dixieme(grasDepart + penteGras * (nJours - k) + (alea() - 0.5) * 0.8) };
      if (chance(0.7)) m.poids = dixieme(poidsDepart + pente * (nJours - k) + (alea() - 0.5) * 0.6);
      profil.mesures[jour(k)] = m;
    }
  }

  // Les programmes et l'historique des séances (la plus récente d'abord, comme l'appli les garde).
  const idsChiffres = chance(0.12);   // des identifiants « 10 », « 2 » : l'ordre des clés d'un objet change
  const programmes = Array.from({ length: choix([0, 0, 1, 2, 3, 4]) }, (x, i) => ({
    id: idsChiffres ? String([10, 2, 33, 4][i]) : 'p' + 'ABCD'[i], nom: ['Haut du corps', 'Jambes', 'Push', 'Tirage — dos'][i],
    exercices: Array.from({ length: entier(2, 5) }, (y, e) => {
      const ex = { exerciceId: 'e' + (i * 3 + e) };
      if (chance(0.8)) ex.series = Array.from({ length: entier(2, 5) }, () => ({ poids: choix([null, 20, 60]), reps: 10 }));
      else if (chance(0.5)) ex.series = choix([3, 4, '5', 2.5, 0]);
      return ex;
    }),
    maj: 1
  }));
  const joursHabituels = [1, 2, 3, 4, 5, 6, 0].filter(() => chance(0.4));
  const semaines = choix([0, 1, 2, 4, 9, 14]), pauseJours = chance(0.2) ? entier(8, 16) : 0;
  const seances = [], joursDeSeance = {};
  for (let k = semaines * 7; k >= 1; k--) {
    const d = jour(k), w = dateLocale(d).getDay();
    if (k <= pauseJours || !joursHabituels.includes(w) || !chance(regulier ? 0.85 : 0.5)) continue;
    const p = programmes.length ? (chance(0.6) ? programmes[joursHabituels.indexOf(w) % programmes.length] : choix(programmes)) : null;
    const debut = new Date(d + 'T' + choix(['06:45', '12:10', '18:30', '20:05']) + ':00').getTime() + entier(0, 40) * 60000;
    const duree = entier(35, 95);
    const s = { id: 'h' + k, date: d, debut, fin: debut + duree * 60000, dureeMin: chance(0.9) ? duree : choix([0, null]), maj: debut };
    if (p && chance(0.7)) s.programmeId = p.id;
    if (p && chance(0.6)) s.programmeNom = chance(0.2) ? p.nom.toUpperCase() : p.nom;
    if (!p && chance(0.5)) s.programmeNom = 'Séance libre';
    const exos = p && chance(0.85) ? p.exercices.map(e => e.exerciceId) : Array.from({ length: entier(1, 5) }, () => 'e' + entier(0, 11));
    s.exercices = exos.map(id => ({ exerciceId: id, series: Array.from({ length: entier(1, 5) }, () => ({ poids: 40, reps: 8, fait: chance(0.92) })) }));
    if (chance(0.05)) s.exercices = [];
    seances.unshift(s);
    joursDeSeance[d] = s;
  }
  if (chance(0.1) && seances.length > 2) seances.push(seances.shift());   // un historique mal rangé
  if (chance(0.1)) seances.unshift({ id: 'futur', date: shiftDate(auj, 2), debut: Date.now() + 2 * 864e5, exercices: [{ exerciceId: 'e1', series: [{ fait: true }] }] });
  if (chance(0.5)) {
    const r = {};
    if (chance(0.8)) r.mode = choix(['auto', 'auto', 'jours', 'off', 'autre']);
    if (chance(0.6)) r.jours = [0, 1, 2, 3, 4, 5, 6].filter(() => chance(0.35)).concat(chance(0.1) ? ['2', 9, null] : []);
    if (chance(0.4)) { r.exceptions = {}; [0, 1, 2].forEach(k => { if (chance(0.4)) r.exceptions[shiftDate(auj, k)] = chance(0.5); }); }
    if (chance(0.3) && programmes.length) { r.programmes = {}; r.programmes[dateLocale(auj).getDay()] = chance(0.8) ? choix(programmes).id : 'inconnu'; }
    profil.seancesPrevues = r;
  }

  // Les journées : repas, pesées, pas, sport, changements d'objectif.
  const aliment = kcal => {
    const a = { name: choix(['Riz', 'Poulet', 'Œufs', 'Pâtes', 'Skyr']), kcal: chance(0.03) ? choix(['120', null, '', 'abc']) : kcal,
      p: dixieme(kcal * 0.06 * alea()), c: dixieme(kcal * 0.12 * alea()), f: dixieme(kcal * 0.04 * alea()) };
    if (chance(0.3)) { a.fib = dixieme(alea() * 8); a.suc = chance(0.1) ? '' : dixieme(alea() * 20); a.sel = Math.round(alea() * 150) / 100; a.ags = chance(0.1) ? null : dixieme(alea() * 9); }
    return a;
  };
  const sport = d => {
    if (joursDeSeance[d] && chance(0.8)) {
      const s = joursDeSeance[d], faites = s.exercices.reduce((n, e) => n + e.series.filter(x => x.fait).length, 0);
      return { type: 'musculation', time: s.dureeMin || 0, seriesFaites: faites, source: 'seance' };
    }
    const w = { type: choix(['course', 'natation', 'cyclisme', 'hiit', 'marche_rapide', 'rameur', 'foot', 'musculation', 'yoga']), time: choix([20, 35, 50, 75, '45', 0]) };
    if (chance(0.5)) w.distance = choix([3, 5.2, 8, 12.5, 30, 0.2, 400, '10']);
    if (chance(0.4)) w.intensite = choix([1, 2, 3, '3', 7]);
    return w;
  };
  const journees = {};
  for (let k = nJours; k >= -3; k--) {
    const d = jour(k);
    if (k < 0 && !chance(0.15)) continue;
    const j = {};
    if (chance(regulier ? 0.88 : 0.4)) {
      j.meals = {};
      const total = kcalHabituelles * (0.75 + alea() * 0.5) * (chance(0.12) ? 0.3 : 1);
      ['breakfast', 'lunch', 'snack', 'dinner'].forEach(m => { if (chance(0.8)) j.meals[m] = Array.from({ length: entier(1, 2) }, () => aliment(Math.round(total / 6))); });
      if (chance(0.05)) j.meals.brunch = [aliment(300)];
    }
    if (chance(regulier ? 0.45 : 0.12)) j.weight = chance(0.05) ? choix(['72.5', 0, null, -3]) : dixieme(poidsDepart + pente * (nJours - k) + (alea() - 0.5) * 1.2);
    if (chance(0.55)) j.steps = choix([0, 2500, 4000, 6800, 9500, 14000, '8000']);
    if (chance(0.04) || k === nJours && chance(0.5)) j.goal = choix(['seche', 'masse', 'maintien', 'recomposition', null]);
    if (joursDeSeance[d] ? chance(0.85) : chance(0.12)) j.workouts = Array.from({ length: entier(1, 2) }, () => sport(d));
    if (Object.keys(j).length || chance(0.3)) journees[d] = j;
  }

  // ----- Le compte entre dans l'appli par son propre chemin (les fonctions de réparation) -----
  appData = assainirJournees(copie(journees));
  userProfile = assainirProfil(copie(profil)) || { height: 175, age: 25, gender: 'm', weight: 70 };
  musculationProgrammes = copie(programmes).map(assainirProgramme).filter(Boolean);
  musculationHistorique = copie(seances).map(assainirSeance).filter(Boolean);
  cacheHabitudesSeance = null; cacheHabitudesProgrammes = null;
  if (typeof invaliderHistorique === 'function') invaliderHistorique(); else invaliderAjustement();
  // Une fois sur six, Pro est en place sur le serveur et ce compte ne l'a pas : pas d'ajustement d'après la balance.
  const sansPro = graine % 6 === 0;
  const etatAvant = etatPro, sessionAvant = sessionUtilisateur;
  if (sansPro) { sessionUtilisateur = sessionUtilisateur || { id: 'u1', email: 'moi@exemple.test' }; etatPro = { systeme: true, utilisateur: sessionUtilisateur.id, abonnement: null }; }

  const monde = { graine, aujourdHui: auj, accesPro: accesPro(), journees: copie(appData), profil: copie(userProfile), programmes: copie(musculationProgrammes), seances: copie(musculationHistorique), appels: [] };
  // Les nombres qui n'en sont pas (NaN, infini) sont écrits en toutes lettres : JSON ne sait pas les noter.
  const net = v => JSON.parse(JSON.stringify(v, (k, x) => typeof x === 'number' && !Number.isFinite(x) ? String(x) : x === undefined ? null : x));
  const noter = (f, donnees, rendu) => monde.appels.push(Object.assign({ f }, donnees, { rendu: net(rendu) }));

  // ----- Les calculs de l'appli -----
  noter('habitudes', {}, (h => ({ jours: h.jours, semaines: h.semaines, pause: h.pause }))(habitudesSeance()));
  noter('prochaines', { n: 7 }, prochainesSeances(7));
  // Ce que le Profil dit de l'ajustement d'après la balance, tel quel puis une fois désactivé.
  noter('texteAjustement', {}, texteAjustement());
  const reglage = userProfile.ajustementBalance;
  userProfile.ajustementBalance = false;
  invaliderAjustement();
  noter('texteAjustement', { coupe: true }, texteAjustement());
  if (reglage === undefined) delete userProfile.ajustementBalance; else userProfile.ajustementBalance = reglage;
  invaliderAjustement();
  const dates = [0, 1, 2, 6, 7, 13, 20, 33, -1, -3, nJours + 5].map(k => jour(k));
  dates.push(lundiDe(auj));
  // « Ta journée » : la dépense estimée ligne par ligne, telle que l'appli l'écrit dans sa fenêtre.
  const lireDetail = d => {
    const affiche = currentDate;
    currentDate = d;
    majDetailDepense(getDay(d), computeTargets(getDay(d), d));
    const el = document.getElementById('detail-depense'), note = document.getElementById('note-ajustement'), poids = document.getElementById('note-poids');
    const rangs = [...el.children].filter(x => x.tagName === 'DIV');
    const rendu = { lignes: rangs.map(r => [...r.children].map(x => x.textContent.trim())), gras: rangs.map(r => r.style.fontWeight === '700'),
      note: note && el.contains(note) ? note.textContent : null, poids: poids ? poids.textContent : '' };
    currentDate = affiche;
    return rendu;
  };
  [...new Set(dates)].forEach(d => {
    noter('poids', { jour: d }, dernierPoidsConnu(d));
    noter('grasse', { jour: d }, derniereGrassePctConnue(d));
    noter('objectif', { jour: d }, dernierObjectifConnu(d));
    noter('correction', { jour: d }, correctionMaintenance(d));
    noter('eau', { jour: d }, quotaEauSuggere(d));
    noter('detail', { jour: d }, lireDetail(d));
    // La journée gardée à cette date (créée vide si elle manque, comme quand on l'ouvre).
    noter('cibles', { jour: d }, computeTargets(getDay(d), d));
    if (chance(0.3)) noter('cibles', { jour: d, sansSemaine: true }, computeTargets(getDay(d), d, { sansSemaine: true }));
    if (chance(0.3)) noter('cibles', { jour: d, brut: true }, computeTargets(getDay(d), d, { brut: true }));
  });
  // Des journées fabriquées le temps d'un calcul (le bilan de départ, un aperçu) : pas celles qui sont gardées.
  for (let i = 0; i < 4; i++) {
    const j = { weight: choix([null, 58, 77.5, 104]), goal: choix([null, 'seche', 'masse', 'recomposition', 'maintien']), steps: choix([0, 3000, 12000]),
      workouts: chance(0.5) ? [sport('x')] : [], meals: { breakfast: [], lunch: [aliment(600)], snack: [], dinner: [] } };
    const d = choix([auj, jour(1), jour(9), shiftDate(auj, 2), null]);
    noter('cibles', { jour: d, journee: copie(j) }, computeTargets(j, d || undefined));
  }
  Object.keys(appData).sort().filter((d, i) => i % 5 === 0).forEach(d => {
    noter('totaux', { jour: d }, sumMeals(getDay(d)));
    noter('repas', { jour: d }, ['breakfast', 'lunch', 'snack', 'dinner'].map(m => mealKcal(getDay(d), m)));
  });
  etatPro = etatAvant; sessionUtilisateur = sessionAvant;
  return monde;
}

/* Des comptes où tout se joue dans l'historique des séances : programme changé en cours de route, séances libres
   qui reprennent (ou pas) la moitié d'un programme, deux séances le même jour, séance déjà faite aujourd'hui,
   programme jamais fait, identifiants en chiffres, jours choisis, exceptions. Tourne DANS la page. */
function dansLaPageSeances(graine) {
  let g = (Math.imul((graine ^ 0x51ed270b) >>> 0, 0xc2b2ae35) >>> 0) || 1;
  const alea = () => { g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; return g / 4294967296; };
  for (let i = 0; i < 5; i++) alea();
  const entier = (a, b) => a + Math.floor(alea() * (b - a + 1));
  const choix = l => l[entier(0, l.length - 1)];
  const chance = p => alea() < p;
  const copie = v => JSON.parse(JSON.stringify(v));
  const auj = todayStr(), jourAuj = dateLocale(auj).getDay();
  const jour = k => shiftDate(auj, -k);

  const idsChiffres = chance(0.3);
  const nProg = choix([1, 2, 2, 3, 3, 4]);
  const programmes = Array.from({ length: nProg }, (x, i) => ({
    id: idsChiffres ? String([10, 2, 33, 4][i]) : 'p' + 'ABCD'[i], nom: ['Haut du corps', 'Jambes', 'Push', 'Tirage — dos'][i],
    exercices: Array.from({ length: entier(2, 6) }, (y, e) => {
      const ex = { exerciceId: 'e' + i + '-' + e };
      const forme = alea();
      if (forme < 0.6) ex.series = Array.from({ length: entier(1, 5) }, () => ({ poids: null, reps: 10 }));
      else if (forme < 0.9) ex.series = choix([3, 4, '5', 2.5, 0, 1]);   // ancien format : un nombre de séries
      return ex;
    })
  }));
  // Un programme que la personne a elle-même appelé « Séance libre » : une séance libre ne le désigne pas pour autant.
  if (chance(0.1)) choix(programmes).nom = 'Séance libre';
  // Un programme de plus, jamais fait : son coût vient de ce qu'il prévoit, pas de l'historique.
  const jamaisFait = chance(0.5) ? { id: idsChiffres ? '7' : 'pNeuf', nom: 'Nouveau programme', exercices: Array.from({ length: entier(0, 5) }, (y, e) => ({ exerciceId: 'n' + e, series: choix([3, [{}, {}], '4', undefined]) })) } : null;
  const faits = programmes.slice();
  if (jamaisFait) programmes.splice(entier(0, programmes.length), 0, jamaisFait);

  const habituels = [1, 2, 3, 4, 5, 6, 0].filter(() => chance(0.45));
  if (chance(0.5) && !habituels.includes(jourAuj)) habituels.push(jourAuj);
  const semaines = choix([1, 2, 3, 5, 8, 9, 10]), pause = chance(0.15) ? entier(9, 14) : 0;
  // Le programme de chaque jour : le même toutes les semaines, changé il y a deux ou trois semaines, une rotation, ou
  // une alternance (le dernier programme, puis tantôt l'un tantôt l'autre : deux suites aussi fréquentes).
  const mode = choix(['fixe', 'change', 'rotation', 'hasard', 'alterne']);
  const duJour = {}, apres = {};
  habituels.forEach(w => { duJour[w] = choix(faits); apres[w] = choix(faits); });
  const bascule = entier(2, 3) * 7;
  let tour = entier(0, 3);
  const seances = [];
  const seance = (k, n, p, sansId) => {
    const d = jour(k);
    const debut = new Date(d + 'T' + choix(['06:45', '12:10', '18:30', '20:05']) + ':00').getTime() + n * 3 * 3600000 + entier(0, 30) * 60000;
    const duree = entier(30, 100);
    const s = { id: 'h' + k + '-' + n, date: d, debut, fin: chance(0.9) ? debut + duree * 60000 : choix([0, null]), dureeMin: chance(0.85) ? duree : 0 };
    if (sansId || chance(0.06)) delete s.id;
    const sorte = alea();
    let exos;
    if (sorte < 0.4) { s.programmeId = p.id; if (chance(0.5)) s.programmeNom = p.nom; exos = p.exercices.map(e => e.exerciceId); }
    else if (sorte < 0.6) {
      // Reconnue par son nom seulement : ses exercices sont ceux du programme, ceux d'un autre, ou d'autres encore.
      s.programmeNom = choix([p.nom, p.nom.toUpperCase(), ' ' + p.nom.replace('é', 'e') + ' ']);
      const autre = alea();
      exos = autre < 0.45 ? p.exercices.map(e => e.exerciceId) : autre < 0.8 ? choix(faits).exercices.map(e => e.exerciceId) : Array.from({ length: entier(0, 4) }, () => 'x' + entier(0, 9));
      if (chance(0.3)) s.programmeId = 'supprime';
    }
    else if (sorte < 0.9) {
      // Séance libre : une partie des exercices du programme, et d'autres à côté.
      if (chance(0.5)) s.programmeNom = 'Séance libre';
      exos = p.exercices.map(e => e.exerciceId).filter(() => chance(0.65)).concat(Array.from({ length: entier(0, 3) }, () => 'x' + entier(0, 5)));
    } else exos = Array.from({ length: entier(0, 4) }, () => 'x' + entier(0, 9));
    s.exercices = exos.map(id => ({ exerciceId: id, series: Array.from({ length: entier(1, 4) }, () => ({ fait: chance(0.9) })) }));
    return s;
  };
  let rang = 0;
  for (let k = semaines * 7; k >= -1; k--) {
    const w = dateLocale(jour(k)).getDay();
    if (k === 0 ? !chance(0.3) : k < 0 ? !chance(0.12) : (k <= pause || !habituels.includes(w) || !chance(0.85))) continue;
    // « alterne » : le dernier de la liste une fois sur deux, et entre-temps le premier puis le deuxième, tour à tour.
    const alterne = () => { const r = rang++; return r % 2 === 0 ? faits[faits.length - 1] : faits[(r >> 1) % Math.max(1, faits.length - 1)]; };
    const p = mode === 'rotation' ? faits[tour++ % faits.length] : mode === 'hasard' ? choix(faits) : mode === 'alterne' ? alterne()
      : mode === 'change' && k < bascule ? (apres[w] || choix(faits)) : (duJour[w] || choix(faits));
    const deux = chance(0.18), sansId = deux && chance(0.5);
    const duJourMeme = [seance(k, 0, p, sansId)];
    if (deux) duJourMeme.push(seance(k, 1, choix(faits), sansId));
    if (chance(0.5)) duJourMeme.reverse();
    duJourMeme.forEach(s => seances.unshift(s));
  }
  if (chance(0.12) && seances.length > 3) { const i = entier(1, seances.length - 1); seances.push(seances.splice(i, 1)[0]); }

  const profil = { height: choix([165, 180]), age: 30, gender: choix(['m', 'f']), weight: choix([60, 82]) };
  if (chance(0.7)) {
    const r = {};
    if (chance(0.85)) r.mode = choix(['auto', 'auto', 'jours', 'jours', 'off']);
    if (chance(0.7)) r.jours = [0, 1, 2, 3, 4, 5, 6].filter(() => chance(0.4));
    if (chance(0.5)) { r.exceptions = {}; [0, 1, 2, 3, 5].forEach(k => { if (chance(0.35)) r.exceptions[shiftDate(auj, k)] = chance(0.55); }); }
    if (chance(0.45)) { r.programmes = {}; [0, 1, 2, 3, 4, 5, 6].forEach(w => { if (chance(0.3)) r.programmes[w] = chance(0.85) ? choix(programmes).id : 'inconnu'; }); }
    profil.seancesPrevues = r;
  }
  const journees = {};
  for (let k = 20; k >= 0; k--) {
    const j = {};
    if (chance(0.2)) j.weight = choix([59.5, 70, 81.2]);
    // Une séance notée à la main dans Activité, sans passer par l'historique.
    if (chance(k === 0 ? 0.15 : 0.08)) j.workouts = [{ type: choix(['musculation', 'course']), time: 45 }];
    if (Object.keys(j).length) journees[jour(k)] = j;
  }

  appData = assainirJournees(copie(journees));
  userProfile = assainirProfil(copie(profil));
  musculationProgrammes = copie(programmes).map(assainirProgramme).filter(Boolean);
  musculationHistorique = copie(seances).map(assainirSeance).filter(Boolean);
  cacheHabitudesSeance = null; cacheHabitudesProgrammes = null;
  if (typeof invaliderHistorique === 'function') invaliderHistorique(); else invaliderAjustement();

  const monde = { graine, aujourdHui: auj, accesPro: accesPro(), journees: copie(appData), profil: copie(userProfile), programmes: copie(musculationProgrammes), seances: copie(musculationHistorique), appels: [] };
  const net = v => JSON.parse(JSON.stringify(v, (k, x) => typeof x === 'number' && !Number.isFinite(x) ? String(x) : x === undefined ? null : x));
  const noter = (f, donnees, rendu) => monde.appels.push(Object.assign({ f }, donnees, { rendu: net(rendu) }));
  noter('habitudes', {}, (h => ({ jours: h.jours, semaines: h.semaines, pause: h.pause }))(habitudesSeance()));
  noter('prochaines', { n: 7 }, prochainesSeances(7));
  noter('cibles', { jour: auj }, computeTargets(getDay(auj), auj));
  // « Ta journée » d'aujourd'hui : la séance prévue et les séances faites s'y disent en une ligne.
  const lireDetail = () => {
    const affiche = currentDate;
    currentDate = auj;
    majDetailDepense(getDay(auj), computeTargets(getDay(auj), auj));
    currentDate = affiche;
    const el = document.getElementById('detail-depense');
    const rangs = [...el.children].filter(x => x.tagName === 'DIV'), note = document.getElementById('note-ajustement'), poids = document.getElementById('note-poids');
    return { lignes: rangs.map(r => [...r.children].map(x => x.textContent.trim())), gras: rangs.map(r => r.style.fontWeight === '700'),
      note: note && el.contains(note) ? note.textContent : null, poids: poids ? poids.textContent : '' };
  };
  noter('detail', { jour: auj }, lireDetail());
  // … et la même journée avec une course déjà faite : la séance prévue, s'il y en a une, se dit « dont … prévue ».
  const course = { type: 'course', time: 30 };
  getDay(auj).workouts.push(course);
  if (typeof invaliderHistorique === 'function') invaliderHistorique(); else invaliderAjustement();
  noter('detail', { jour: auj, avec: course }, lireDetail());
  getDay(auj).workouts.pop();
  if (typeof invaliderHistorique === 'function') invaliderHistorique(); else invaliderAjustement();
  return monde;
}

/* Les fonctions sans compte : une dépense de séance, un texte normalisé, des repères. */
function fonctionsSeules() {
  let g = 987654321;
  const alea = () => { g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; return g / 4294967296; };
  const entier = (a, b) => a + Math.floor(alea() * (b - a + 1));
  const choix = l => l[entier(0, l.length - 1)];
  const net = v => JSON.parse(JSON.stringify(v, (k, x) => typeof x === 'number' && !Number.isFinite(x) ? String(x) : x === undefined ? null : x));
  const sortie = { kcalSeance: [], normaliser: [], reperes: [], partGrasMaigre: [] };
  const TYPES = ['musculation', 'course', 'natation', 'cyclisme', 'hiit', 'foot', 'marche_rapide', 'rameur', 'yoga', '', null, 5];
  for (let i = 0; i < 400; i++) {
    const a = { type: choix(TYPES), minutes: choix([0, 12, 30, 45, 61.5, 90, 180, '40', null, -5, 'abc']), poids: choix([48, 62.5, 70, 83, 110]),
      seriesFaites: choix([null, 0, 1, 8, 18, 30, '12', -2]), intensite: choix([null, 1, 2, 3, '2', 4]),
      distance: choix([null, 0, 0.5, 3, 5, 8.4, 10, 12.9, 21.1, 40, 90, 500, '7']), bmr: choix([null, 0, 1350, 1720, 2100, -100, '1600']) };
    const options = {};
    if (a.distance !== null) options.distance = a.distance;
    if (a.bmr !== null) options.bmr = a.bmr;
    sortie.kcalSeance.push(Object.assign(a, { rendu: net(kcalSeance(a.type === null ? undefined : a.type, a.minutes === null ? undefined : a.minutes, a.poids,
      a.seriesFaites === null ? undefined : a.seriesFaites, a.intensite === null ? undefined : a.intensite, options)) }));
  }
  ['Séance libre', 'Haut du corps', '  Crème   fraîche !', 'Œufs brouillés', 'ÉPAULES — tirage (dos)', 'ǅ İstanbul ẞ', 'filet de bœuf 5 %', 'pâtes "al dente"\n2x', 'ｆｕｌｌ ｗｉｄｔｈ', 'été́', '', null, 0, 42, 'a'.repeat(3) + ' ' + 'b',
    'ﬁlet', 'Ångström', '日本語 sushi', '100% whey', 'l\'huile d\'olive', 'ß', 'ÆON', '--', 'DŽ'].forEach(t => sortie.normaliser.push({ texte: t, rendu: normaliserRecherche(t) }));
  [0, 1500, 1999, 2350.4, 3200, -50, NaN, null, '2100', 'x'].forEach(k => sortie.reperes.push({ kcal: net(k), rendu: reperesDetailsNutri(k) }));
  for (let i = 0; i < 120; i++) {
    const n = entier(0, 20), fenetre = choix([28, 28, 30, 90]);
    const gras0 = choix([10, 18, 25, 33]), poids0 = choix([60, 75, 90]), pg = (alea() - 0.5) * choix([0.02, 0.08, 0.4]), bruit = choix([0.1, 0.5, 2, 6]);
    const points = [];
    let jourPoint = 0;
    for (let k = 0; k < n; k++) {
      jourPoint += entier(0, 3) + (k ? 0 : entier(0, 4));
      points.push([jourPoint, choix([poids0 + (alea() - 0.5), poids0, 0, null]), Math.round((gras0 + pg * jourPoint + (alea() - 0.5) * bruit) * 10) / 10]);
    }
    const pente = (alea() - 0.5) * choix([0.02, 0.1, 0.3]);
    sortie.partGrasMaigre.push({ pente, points: net(points), fenetre, rendu: net(partGrasMaigre(pente, points, fenetre)) });
  }
  return sortie;
}

(async () => {
  const mondes = [];
  let seules = null, commit = 'inconnu';
  for (const fuseau of FUSEAUX) {
    process.env.TZ = fuseau;   // le navigateur est lancé à l'heure de ce fuseau
    const { lancerNavigateur, ouvrirAppli } = require(path.join(SOURCE, 'tests', 'outils.js'));
    const navigateur = await lancerNavigateur();
    try {
      const { page, erreurs } = await ouvrirAppli(navigateur, { horloge: Date.UTC(2026, 11, 8, 11, 0) });
      const fuseauVu = await page.evaluate(() => Intl.DateTimeFormat().resolvedOptions().timeZone);
      if (fuseauVu !== fuseau) throw new Error(`le navigateur est à l'heure de ${fuseauVu}, pas de ${fuseau}`);
      if (!seules) seules = await page.evaluate(fonctionsSeules);
      for (let k = 0; k < PAR_FUSEAU; k++) {
        const graine = FUSEAUX.indexOf(fuseau) * 1000 + k + 1;
        // Un jour différent pour chaque compte (tous les jours de la semaine, les deux heures de l'année), à 11 h UTC :
        // le même jour du calendrier sous les trois fuseaux.
        const instant = Date.UTC(2026, 4, 3, 11, 0) + ((graine * 37) % 330) * 864e5;
        await page.clock.setFixedTime(instant);
        const monde = await page.evaluate(dansLaPage, graine);
        monde.fuseau = fuseau;
        mondes.push(monde);
      }
      for (let k = 0; k < SEANCES_PAR_FUSEAU; k++) {
        const graine = 5000 + FUSEAUX.indexOf(fuseau) * 1000 + k + 1;
        await page.clock.setFixedTime(Date.UTC(2026, 4, 3, 11, 0) + ((graine * 53) % 330) * 864e5);
        const monde = await page.evaluate(dansLaPageSeances, graine);
        monde.fuseau = fuseau;
        mondes.push(monde);
      }
      if (erreurs.length) throw new Error('erreurs JavaScript dans la page : ' + erreurs.join(' | '));
    } finally { await navigateur.close(); }
  }
  try { commit = require('child_process').execFileSync('git', ['-C', SOURCE, 'rev-parse', '--short', 'HEAD'], { encoding: 'utf8' }).trim(); } catch (e) {}
  fs.mkdirSync(SORTIE, { recursive: true });
  fs.writeFileSync(path.join(SORTIE, 'calculs.json'), JSON.stringify({ appli_web: commit, mondes, seules }) + '\n');
  const appels = mondes.reduce((n, m) => n + m.appels.length, 0);
  const compter = (f, test) => mondes.reduce((n, m) => n + m.appels.filter(a => a.f === f && test(a.rendu)).length, 0);
  console.log(`${mondes.length} comptes, ${appels} calculs (appli web ${commit}) → ${path.relative(process.cwd(), path.join(SORTIE, 'calculs.json'))} (${Math.round(fs.statSync(path.join(SORTIE, 'calculs.json')).size / 1024)} Ko)`);
  console.log(`  objectifs avec séance prévue : ${compter('cibles', r => r.seancePrevue)} ; avec ajustement : ${compter('cibles', r => r.ajustement)} (dont masse grasse suivie : ${compter('cibles', r => r.ajustement && r.ajustement.gras)}) ;`
    + ` avec reprise de la semaine : ${compter('cibles', r => r.reprise > 0)} ; sous le plancher : ${compter('cibles', r => r.sousPlancher)}`);
  const prevues = mondes.reduce((l, m) => l.concat(m.appels.filter(x => x.f === 'prochaines').flatMap(x => x.rendu)), []);
  const parCle = cle => Object.entries(prevues.reduce((o, x) => { o[x[cle]] = (o[x[cle]] || 0) + 1; return o; }, {})).map(([k, n]) => k + ' × ' + n).join(', ');
  console.log(`  séances prévues sur 7 jours : ${prevues.length} (${parCle('source')} ; coût d'après ${parCle('origine')} ; programme du jour : ${prevues.filter(x => x.programmeDuJour).length}, fixé : ${prevues.filter(x => x.programmeFixe).length})`);
  console.log(`  comptes avec jours d'entraînement repérés : ${mondes.filter(m => m.appels[0].rendu.jours.length).length} ; en pause : ${mondes.filter(m => m.appels[0].rendu.pause).length} ; sans accès Pro : ${mondes.filter(m => !m.accesPro).length}`);
})().catch(e => { console.error(e); process.exit(1); });
