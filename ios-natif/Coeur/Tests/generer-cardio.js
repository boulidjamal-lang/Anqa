#!/usr/bin/env node
/* Le cardio du cœur Swift, vérifié contre celui de l'appli web.
   Les séances hors musculation (course, vélo, natation…) sont les sports notés dans les journées. Ce script ouvre
   l'appli web (dépôt mon-coach) et relève, dans sa propre page :
   - ses calculs : intensité d'une séance, minutes comptées (une minute intense compte double), allure, distance,
     semaine en dates, garde-fous (durée très longue, vitesse impossible) ;
   - sur des comptes tirés au hasard : la liste des séances cardio, le bilan de la semaine, et l'écran Séance › Cardio
     tel qu'il s'affiche (minutes actives, phrase, séances par mois, plus longue sortie, meilleure allure, minutes par
     jour) ;
   - sa fenêtre « Séance cardio » jouée geste par geste : séance ouverte (neuve ou à modifier), champs remplis,
     activité et intensité changées, enregistrement (refus, question, déplacement d'un jour à l'autre), suppression
     et annulation — et les journées qui en résultent.
   Le cœur Swift (Sources/AskesisCoeur/Cardio.swift) doit rendre la même chose (CardioTests).

   À relancer quand le cardio change dans l'appli web :
     node ios-natif/Coeur/Tests/generer-cardio.js <dossier du dépôt mon-coach>
   (le dépôt mon-coach doit avoir ses dépendances : npm ci). */
process.env.TZ = 'UTC';
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const { lancerNavigateur, ouvrirAppli } = require(path.join(SOURCE, 'tests', 'outils.js'));
const T0 = Date.UTC(2026, 11, 8, 17, 30);
const NB_COMPTES = Number(process.env.NB_COMPTES || 50), NB_GESTES = Number(process.env.NB_GESTES || 30);

/* Le banc, installé une fois DANS la page de l'appli web (window.__banc). */
function installerBanc() {
  const B = window.__banc = { dit: null, reponse: true, annuler: null, g: 1 };
  const alea = () => { let g = B.g; g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; B.g = g; return g / 4294967296; };
  const entier = (a, b) => a + Math.floor(alea() * (b - a + 1));
  const choix = l => l[entier(0, l.length - 1)];
  const chance = p => alea() < p;
  const copie = v => v === undefined ? null : JSON.parse(JSON.stringify(v));
  const texte = el => el ? el.textContent.replace(/\s+/g, ' ').trim() : null;
  B.vider = () => { B.dit = { questions: [], alertes: [], annulations: [] }; };
  B.vider();
  confirmer = (t, o) => { B.dit.questions.push({ texte: String(t), ok: (o && o.ok) || null, annuler: (o && o.annuler) || null }); return Promise.resolve(B.reponse); };
  informer = t => { B.dit.alertes.push(String(t)); return Promise.resolve(true); };
  window.alert = m => { B.dit.alertes.push(String(m)); };
  afficherAnnulation = (t, fn) => { B.dit.annulations.push(String(t)); B.annuler = fn; };
  // Les badges, les points de la saison et les bilans en attente ne sont pas suivis ici.
  celebrer = () => {}; vibrer = () => {}; verifierTrophees = () => {}; montrerBilanEnAttente = () => {}; animerComptes = () => {};
  donneesPretes = true;
  const profilDeBase = copie(userProfile);

  /* ----- Les calculs, sur une grille de valeurs ----- */
  B.calculs = () => {
    const s = {};
    const seances = [null, {}, { type: 'course' }, { type: 'course', intensite: 1 }, { type: 'hiit' }, { type: 'hiit', intensite: 1 }, { type: 'hiit', intensite: '2' }, { type: 'foot', intensite: 3 },
      { type: 'course', intensite: 0 }, { type: 'course', intensite: 4 }, { type: 'course', intensite: 2.5 }, { type: 'natation', intensite: '3' }, { type: 'course', intensite: 'abc' }, { type: 'musculation' },
      { type: 'musculation', source: 'seance', seriesFaites: 12 }, { type: 'course', source: 'seance' }, { type: 'yoga' }, { time: 30 }, { type: '', time: 30 }];
    s.seances = seances.map(w => { const avecTemps = w ? Object.assign({ time: choix([30, 45, '60', 0, null, 12.5]) }, w) : w;
      return { w: avecTemps === undefined ? null : avecTemps, cardio: estSeanceCardio(avecTemps), intensite: intensiteCardio(avecTemps), equiv: avecTemps ? minutesEquivCardio(avecTemps) : null }; });
    s.allures = [];
    CARDIO_TYPES.concat(['musculation', 'yoga', '']).forEach(type => [0, 30, 45.5, '60', null, 25, 90].forEach(minutes => [0, 5, 10.5, 0.75, 1.5, '8', null, 21.1, 0.4].forEach(km => {
      if (alea() < 0.45) return;
      const a = allureCardio(type, minutes, km);
      s.allures.push({ type, minutes, km, rendu: a ? copie(a) : null, distance: texteDistanceCardio(type, km) });
    })));
    s.minSec = [0, 4.5, 5.999, 5.9999, 4.991666, 4.9917, 10, 0.016, 59.99, 12.3456, 3.25, 6, 7.5083333, 0.999, 120.5].map(v => [v, texteMinSec(v)]);
    s.resumes = [];
    [{ type: 'course', time: 30, distance: 5 }, { type: 'course', time: 30 }, { type: 'natation', time: 40, distance: 1.5 }, { type: 'cyclisme', time: '90', distance: '32.5' }, { type: 'hiit', time: 20, distance: 3 },
      { type: 'rameur', time: 0, distance: 2 }, { type: 'marche_rapide', time: 62, distance: 5.25 }, { type: 'foot' }, { type: 'course', time: 'abc', distance: 0 }]
      .forEach(w => [[false, false], [true, false], [false, true], [true, true]].forEach(([sansAllure, sansDistance]) => s.resumes.push({ w, sansAllure, sansDistance, rendu: resumeSeanceCardio(w, sansAllure, sansDistance) })));
    s.alertes = [];
    CARDIO_TYPES.forEach(type => [1, 30, 45, 360, 361, 400, 1440, 125].forEach(minutes => [null, 0, 5, 12.5, 30, 60, 100, 2, 0.5].forEach(km => {
      if (alea() < 0.5) return;
      s.alertes.push({ type, minutes, km, rendu: alerteCardio(type, minutes, km) });
    })));
    s.semaines = ['2026-12-08', '2026-12-07', '2026-12-13', '2026-12-01', '2026-11-30', '2027-01-01', '2026-12-31', '2026-03-01', '2026-02-28', '2024-02-29', '2026-08-31', '2026-06-15']
      .map(j => [j, libelleSemaine(j), lundiDe(j)]);
    return s;
  };

  /* ----- Un compte au hasard : des journées avec leurs sports ----- */
  const NOTES = ['Sortie longue', 'Fractionné 6 × 400 m', 'Récup', 'Avec Léa — « tranquille »', ''];
  const sport = () => {
    const r = alea();
    if (r < 0.12) return { type: 'musculation', time: entier(40, 90), seriesFaites: entier(8, 20), source: 'seance', nom: 'Haut du corps' };
    if (r < 0.16) return { type: 'musculation', time: choix([45, 60]) };
    if (r < 0.19) return { type: choix(['yoga', '', 'escalade']), time: 40 };
    const type = choix(CARDIO_TYPES);
    const w = { type, time: choix([20, 30, 45, 60, 75, 90, 25, 38, '50', 0, 12.5]) };
    if (chance(0.7)) w.intensite = choix([1, 2, 3, 1, 2, '3', 0, 5]);
    if (CARDIO_UNITE_DISTANCE[type] && chance(0.75)) w.distance = type === 'natation' ? choix([0.75, 1, 1.5, 2, '1.2']) : type === 'rameur' ? choix([2, 5, 7.5]) : type === 'cyclisme' ? choix([15, 32.5, 60, 101.3])
      : choix([3, 5, 8.2, 10, 12.25, 21.1, 0.8, 0, '6']);
    if (chance(0.3)) w.note = choix(NOTES);
    if (chance(0.04)) delete w.type;
    return w;
  };
  B.monde = graine => {
    B.g = graine;
    const auj = todayStr();
    const journees = {};
    const profil = {};
    if (chance(0.6)) profil.weight = choix([55, 70, 82.5, '64', 96]);
    if (chance(0.5)) profil.gender = choix(['f', 'm']);
    for (let i = 0, n = choix([0, 0, 2, 6, 12, 25, 40]); i < n; i++) {
      // Surtout des jours récents (la semaine en cours compte), quelques anciens, parfois un jour à venir.
      const ecart = chance(0.5) ? entier(0, 9) : chance(0.9) ? entier(10, 120) : chance(0.5) ? entier(300, 420) : -entier(1, 3);
      const jour = shiftDate(auj, -ecart);
      const j = journees[jour] || (journees[jour] = { weight: null, goal: null, steps: 0, workouts: [], meals: { breakfast: [], lunch: [], snack: [], dinner: [] } });
      if (chance(0.15)) j.weight = choix([61.5, 78, 84.2, '70.5']);
      // Une journée notée à l'ancienne (un seul sport, à plat) : sans liste de sports tant qu'on ne l'ouvre pas.
      if (chance(0.06) && !j.workouts.length) { delete j.workouts; j.hasWorkout = 'oui'; j.workoutType = choix(CARDIO_TYPES); j.workoutTime = 35; continue; }
      if (!j.workouts) continue;
      for (let k = 0, m = choix([1, 1, 1, 2, 3]); k < m; k++) j.workouts.push(sport());
    }
    return B.poser({ graine, aujourdHui: auj, journees, profil });
  };
  B.poser = m => {
    document.querySelectorAll('.modal.show').forEach(x => fermerModal(x.id));
    appData = copie(m.journees);
    userProfile = Object.assign(copie(profilDeBase), copie(m.profil));
    musculationProgrammes = []; musculationHistorique = []; musculationExosPerso = []; musculationSessionActive = null;
    cardioEdition = null; cardioBrouillon = null;
    B.annuler = null; B.vider();
    B.avant = copie(appData);
    return m;
  };

  /* ----- Ce que l'appli web lit d'un compte, et son écran Séance › Cardio ----- */
  B.lectures = () => {
    const L = {};
    L.seances = seancesCardio().map(s => [s.date, s.index]);
    L.bilan = copie(bilanSemaineCardio(lundiDe(todayStr())));
    L.semainePassee = copie(bilanSemaineCardio(shiftDate(lundiDe(todayStr()), -7)));
    renderCardio();
    const zone = document.getElementById('seance-cardio');
    const hero = zone.querySelector('.hx--cardio'), gros = hero.querySelector('.cardio-gros');
    L.ecran = { surtitre: texte(hero.querySelector('.hx-k')), titre: texte(hero.querySelector('.hx-titre')), minutes: Number(gros.dataset.compte), conseil: texte(hero.querySelector('.arc-c > small')),
      // La part de l'arc qui est remplie : ce qui reste à tracer, rapporté à sa longueur.
      part: (v => 1 - parseFloat(v.style.strokeDashoffset) / parseFloat(v.style.strokeDasharray))(hero.querySelector('.arc-val')),
      puces: [...hero.querySelectorAll('.hx-puce')].map(texte), phrase: texte(hero.querySelector('.hx-phrase')),
      vide: texte(zone.querySelector('.cardio-liste > p.note')),
      liste: [...zone.querySelectorAll('.cardio-liste > *')].filter(x => x.matches('.cardio-mois, .cardio-seance')).map(x => x.matches('.cardio-mois')
        ? { mois: texte(x.querySelector('b')), total: texte(x.querySelector('span')) }
        : { ou: /ouvrirCardio\(["']([^"']*)["'],\s*(\d+)\)/.exec(x.getAttribute('onclick')).slice(1, 3).map((v, i) => i ? Number(v) : v), titre: texte(x.querySelector('.cardio-seance-txt b')),
          lignes: [...x.querySelectorAll('.cardio-seance-txt small')].map(texte), valeur: texte(x.querySelector('.cardio-seance-val')), intensite: texte(x.querySelector('.cardio-pastille')),
          couleur: x.style.getPropertyValue('--c').trim() }),
      tuiles: [...zone.querySelectorAll('.bento .bt:not(.large)')].map(t => [texte(t.querySelector('.bt-k')), texte(t.querySelector('.bt-n')), texte(t.querySelector('.bt-s'))]),
      barres: [...zone.querySelectorAll('.semaine-barres--cardio > div')].map(d => [texte(d), parseFloat(d.querySelector('i').style.height), d.querySelector('i').classList.contains('vide')]) };
    return L;
  };

  /* ----- La fenêtre « Séance cardio », geste par geste ----- */
  const champ = id => document.getElementById(id);
  B.fenetre = () => {
    if (!champ('modal-cardio').classList.contains('show')) return null;
    const h = champ('cardio-heros');
    return { titre: texte(champ('titre-cardio')), heros: { surtitre: texte(h.querySelector('small')), titre: texte(h.querySelector('b')), geant: texte(h.querySelector('.fen-geant')), sous: texte(h.querySelector('p')),
        puces: [...h.querySelectorAll('.prog-heros-puces span')].map(texte) },
      type: cardioBrouillon.type, intensite: cardioBrouillon.intensite, duree: champ('cardio-duree').value, distance: champ('cardio-distance').value,
      unite: champ('cardio-distance-groupe').classList.contains('hidden') ? null : texte(champ('cardio-distance-unite')), jour: champ('cardio-date').value, note: champ('cardio-note').value,
      supprimable: !champ('btn-suppr-cardio').classList.contains('hidden'), aides: [...document.querySelectorAll('#cardio-intensites .cardio-int')].map(b => [texte(b.querySelector('b')), texte(b.querySelector('small'))]) };
  };
  /* Ce qui a changé dans les journées depuis le geste d'avant (une journée créée vide par un simple affichage compte aussi). */
  B.etat = () => {
    const e = { fenetre: B.fenetre(), dit: B.dit, jours: {} };
    B.vider();
    const apres = copie(appData);
    new Set(Object.keys(apres).concat(Object.keys(B.avant))).forEach(j => { if (JSON.stringify(apres[j]) !== JSON.stringify(B.avant[j])) e.jours[j] = apres[j] === undefined ? null : apres[j]; });
    B.avant = apres;
    return e;
  };
  const micro = () => new Promise(ok => setTimeout(ok, 0));
  B.geste = async () => {
    const g = {};
    const ouverte = champ('modal-cardio').classList.contains('show');
    const r = alea();
    if (B.annuler && chance(0.5)) { const f = B.annuler; B.annuler = null; f(); g.quoi = 'annuler'; return g; }
    if (!ouverte) {
      B.annuler = chance(0.5) ? B.annuler : null;
      const toutes = [];
      Object.keys(appData).forEach(j => ((appData[j] && appData[j].workouts) || []).forEach((w, i) => toutes.push([j, i])));
      if (toutes.length && r < 0.55) {
        // Une séance de la liste — ou, parfois, n'importe quel sport d'une journée (la musculation, un sport inconnu), ou un rang qui n'existe pas.
        const liste = seancesCardio();
        const [jour, index] = liste.length && chance(0.8) ? (s => [s.date, s.index])(choix(liste)) : chance(0.85) ? choix(toutes) : [choix(toutes)[0], 9];
        g.quoi = 'ouvrir'; g.jour = jour; g.index = index;
        ouvrirCardio(jour, index);
      } else { g.quoi = 'nouvelle'; ouvrirCardio(); }
      return g;
    }
    if (r < 0.2) { g.quoi = 'duree'; g.valeur = choix(['30', '45', '', '0', '400', '12.6', '90', '61', '1', '-5', '1500']); champ('cardio-duree').value = g.valeur; majCalculsCardio(); return g; }
    if (r < 0.38) { g.quoi = 'distance'; g.valeur = choix(['', '5', '10,5', '2500', 'abc', '0', '8.2', ' 12 ', '1,5,2', '42,195', '750', '300', '-3']); champ('cardio-distance').value = g.valeur; majCalculsCardio(); return g; }
    if (r < 0.52) { g.quoi = 'type'; g.type = choix(CARDIO_TYPES); choisirTypeCardio(g.type); return g; }
    if (r < 0.62) { g.quoi = 'intensite'; g.n = choix([1, 2, 3]); choisirIntensiteCardio(g.n); return g; }
    if (r < 0.72) { g.quoi = 'jour'; g.valeur = choix([todayStr(), shiftDate(todayStr(), -1), shiftDate(todayStr(), -3), shiftDate(todayStr(), 2), '', shiftDate(todayStr(), -40)]);
      champ('cardio-date').value = g.valeur; majCalculsCardio(); return g; }
    if (r < 0.78) { g.quoi = 'note'; g.valeur = choix(['', 'Sortie longue', '  fractionné  ', 'x'.repeat(78) + 'éàü', 'Avec Léa — « tranquille »']); champ('cardio-note').value = g.valeur; return g; }
    if (r < 0.83) { g.quoi = 'fermer'; fermerModal('modal-cardio'); return g; }
    if (r < 0.9 && cardioEdition) { g.quoi = 'supprimer'; supprimerCardio(); return g; }
    g.quoi = 'enregistrer'; g.reponse = B.reponse = chance(0.6);
    enregistrerCardio(); await micro(); await micro();
    return g;
  };
}

(async () => {
  const navigateur = await lancerNavigateur();
  const sortie = {};
  let g = 90211;
  const alea = () => { g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; return g / 4294967296; };
  const entier = (a, b) => a + Math.floor(alea() * (b - a + 1));
  try {
    const { page, erreurs } = await ouvrirAppli(navigateur, { horloge: T0 });
    await page.evaluate(() => { allerA('seance'); choisirModeSeance('cardio', true); });
    await page.evaluate(installerBanc);
    sortie.tables = await page.evaluate(() => ({ types: CARDIO_TYPES, noms: SPORT_LABELS, unites: CARDIO_UNITE_DISTANCE, intensites: NOMS_INTENSITE, aides: AIDE_INTENSITE, objectif: OBJECTIF_CARDIO,
      dureeMax: GARDE_FOUS.dureeCardio, vitesses: GARDE_FOUS.vitesseCardio, couleurs: COULEURS_SPORT }));
    sortie.calculs = await page.evaluate(() => __banc.calculs());
    // Des comptes au hasard : ce que l'appli web y lit, puis sa fenêtre jouée geste par geste, l'horloge avançant.
    sortie.comptes = [];
    for (let k = 0; k < NB_COMPTES; k++) {
      let t = T0 + k * 86400000 * 2 + entier(0, 20000) * 1000;
      await page.clock.setFixedTime(t);
      // Le profil entier (celui de départ, plus le poids et le sexe tirés) : il entre dans la dépense estimée d'une séance.
      const compte = await page.evaluate(graine => { const m = __banc.monde(graine);
        return Object.assign({}, m, { profil: JSON.parse(JSON.stringify(userProfile)), lectures: __banc.lectures(), depart: __banc.etat() }); }, 61000 + k * 7919);
      compte.t = t;
      compte.etapes = [];
      for (let i = 0; i < NB_GESTES; i++) {
        t += entier(2, 400) * 1000 + (alea() < 0.04 ? 86400000 : 0);
        await page.clock.setFixedTime(t);
        const etape = await page.evaluate(async () => { const geste = await __banc.geste(); return { geste, etat: __banc.etat(), aujourdHui: todayStr() }; });
        etape.t = t;
        compte.etapes.push(etape);
      }
      // L'écran après tous ces gestes.
      compte.fin = await page.evaluate(() => { document.querySelectorAll('.modal.show').forEach(x => fermerModal(x.id)); return __banc.lectures(); });
      sortie.comptes.push(compte);
    }
    if (erreurs.length) throw new Error('erreurs JavaScript dans la page : ' + erreurs.join(' | '));
  } finally { await navigateur.close(); }
  let commit = 'inconnu';
  try { commit = require('child_process').execFileSync('git', ['-C', SOURCE, 'rev-parse', '--short', 'HEAD'], { encoding: 'utf8' }).trim(); } catch (e) {}
  fs.mkdirSync(SORTIE, { recursive: true });
  fs.writeFileSync(path.join(SORTIE, 'cardio.json'), JSON.stringify(Object.assign({ appli_web: commit }, sortie)) + '\n');
  const c = sortie.calculs, E = sortie.comptes.flatMap(x => x.etapes), par = {};
  E.forEach(e => { par[e.geste.quoi] = (par[e.geste.quoi] || 0) + 1; });
  console.log(`calculs : ${c.seances.length} séances jugées, ${c.allures.length} allures, ${c.minSec.length} durées, ${c.resumes.length} résumés, ${c.alertes.length} garde-fous (${c.alertes.filter(a => a.rendu).length} alertes), ${c.semaines.length} semaines`);
  console.log(`${sortie.comptes.length} comptes : ${sortie.comptes.reduce((n, x) => n + x.lectures.seances.length, 0)} séances cardio, ${sortie.comptes.filter(x => x.lectures.ecran.tuiles.length).length} écrans garnis, `
    + `${sortie.comptes.filter(x => x.lectures.bilan.total > 0).length} semaines en cours actives`);
  console.log(`${E.length} gestes : ` + Object.keys(par).sort((a, b) => par[b] - par[a]).map(k => k + ' ' + par[k]).join(', '));
  console.log(`  ${E.reduce((n, e) => n + e.etat.dit.alertes.length, 0)} refus, ${E.reduce((n, e) => n + e.etat.dit.questions.length, 0)} questions, ${E.reduce((n, e) => n + e.etat.dit.annulations.length, 0)} suppressions annulables, `
    + `${E.filter(e => Object.keys(e.etat.jours).length).length} gestes qui changent une journée, ${E.filter(e => Object.keys(e.etat.jours).length > 1).length} qui en changent deux`);
  console.log(`(appli web ${commit}) → ${path.relative(process.cwd(), path.join(SORTIE, 'cardio.json'))} (${Math.round(fs.statSync(path.join(SORTIE, 'cardio.json')).size / 1024)} Ko)`);
})().catch(e => { console.error(e); process.exit(1); });
