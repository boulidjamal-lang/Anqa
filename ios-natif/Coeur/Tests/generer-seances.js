#!/usr/bin/env node
/* La musculation du cœur Swift, vérifiée contre celle de l'appli web.
   Ce script ouvre l'appli web (dépôt mon-coach) et relève, dans sa propre page :
   - sa bibliothèque d'exercices, telle qu'elle est une fois ses doublons fusionnés (écrite dans
     Sources/AskesisCoeur/BibliothequeBase.swift, que l'app embarque) ;
   - ce qu'elle note pour une série selon l'exercice (charge, lest, tenue), ses durées, plages et tempos ;
   - sur des comptes tirés au hasard : la dernière performance, les records, la séance bâtie d'un programme, les
     charges proposées, les cartes des programmes et des séances passées ;
   - des séances entières, geste par geste, jusqu'à la séance rangée dans l'historique et le sport noté dans la journée.
   Le cœur Swift (Exercices.swift, Series.swift, Seance.swift) doit rendre la même chose (SeancesTests).

   À relancer quand la musculation change dans l'appli web :
     node ios-natif/Coeur/Tests/generer-seances.js <dossier du dépôt mon-coach>
   (le dépôt mon-coach doit avoir ses dépendances : npm ci). */
process.env.TZ = 'UTC';
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const SWIFT = path.join(__dirname, '..', 'Sources', 'AskesisCoeur', 'BibliothequeBase.swift');
const SWIFT_FICHES = path.join(__dirname, '..', 'Sources', 'AskesisCoeur', 'FichesBase.swift');
const { lancerNavigateur, ouvrirAppli } = require(path.join(SOURCE, 'tests', 'outils.js'));
const T0 = Date.UTC(2026, 11, 8, 17, 30);
const NB_COMPTES = Number(process.env.NB_COMPTES || 60), NB_SCENARIOS = Number(process.env.NB_SCENARIOS || 60), NB_EDITIONS = Number(process.env.NB_EDITIONS || 40);
const NB_CORRECTIONS = Number(process.env.NB_CORRECTIONS || 80);

/* La bibliothèque, telle que l'appli web la tient une fois chargée (doublons fusionnés). */
function releverBibliotheque() {
  const fiche = e => ({ id: e.id, nom: e.nom, nomEn: e.nomEn || '', groupe: e.groupe || '', secondaires: e.secondaires || [], materiel: e.materiel || '',
    ...(e.charge === true ? { charge: true } : e.charge === false ? { charge: false } : {}), ...(e.temps === true ? { temps: true } : {}) });
  // L'ordre alphabétique de l'appli web (son collateur français : accents et majuscules ignorés, nombres lus comme
  // des nombres) : le rang de chaque exercice est noté, l'app n'a pas à refaire ce tri.
  const tries = EXERCICES_BASE.slice().sort((a, b) => COLLATEUR_FR.compare(libelleExercice(a), libelleExercice(b)));
  const rang = new Map(tries.map((e, i) => [e.id, i]));
  return {
    rangs: EXERCICES_BASE.map(e => rang.get(e.id)), phares: EXERCICES_PHARES.slice(),
    exercices: EXERCICES_BASE.map(fiche), retires: EXERCICES_RETIRES.map(fiche), redirections: Object.assign({}, REDIRECTIONS_EXERCICES),
    supprimes: [...EXERCICES_SUPPRIMES].sort(),
    groupes: ORDRE_GROUPES.map(g => [g, GROUPES_MUSCULAIRES[g]]), materiels: ORDRE_MATERIELS.map(m => [m, MATERIELS[m].label]),
    increments: Object.assign({}, INCREMENTS_DEFAUT),
    mesures: Object.fromEntries(EXERCICES_BASE.concat(EXERCICES_RETIRES).map(e => { const m = mesureExercice(e); return [e.id, [m.sansCharge, m.temps, m.lest, m.aPart].map(b => b ? '1' : '0').join('')]; })),
    techniques: Object.keys(TECHNIQUE_LABELS).map(t => [t, TECHNIQUE_LABELS[t], TECHNIQUE_LETTRES[t]])
  };
}

/* Les calculs d'une série, des durées, des plages et des tempos : chaque fonction de l'appli web sur une grille de valeurs. */
function releverCalculs() {
  let g = 20261208;
  const alea = () => { g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; return g / 4294967296; };
  const entier = (a, b) => a + Math.floor(alea() * (b - a + 1));
  const choix = l => l[entier(0, l.length - 1)];
  const sortie = {};
  const POIDS = [null, '', 0, 2.5, 20, 60, 62.5, 82.25, 100, 140, 400, 401, '50', '12,5', -5, 'abc', 0.1, 1000];
  const REPS = [null, '', 0, 1, 2, 5, 8, 10, 12, 15, 16, 20, 30, 45, 60, 90, 100, 101, 125, 3600, 7200, 7201, '8', '1:30', -2, 2.5];
  sortie.unRm = [];
  [0, 20, 60, 62.5, 100, 140.5, -5, 1000].forEach(p => [0, 1, 2, 5, 8, 15, 16, 30, -1, 2.5].forEach(r => sortie.unRm.push({ p, r, rendu: unRmEstime(p, r) })));
  sortie.durees = [0, 1, 30, 45, 59, 60, 61, 90, 119, 120, 600, 3599, 3600, 3660, 3725, 7200, 86400, -5, 12.4, 12.5, 59.5, '45', '90', '', null, 'abc', '1:30']
    .map(s => ({ s, rendu: texteDuree(s) }));
  sortie.lectures = ['90', ' 90 ', '1:30', '1 min 30', '2 min', '2min', "1'30", "1'30\"", '45s', '45 s', '45sec', '1m30', '1mn', '90.4', '90,6', '12:5', '120:00', '1000:00', '1:300', 'abc', '', null, '1 h', '3 min 5 s', ':30', '0',
    '0:00', '1:30s', '02:05', '2M', '1 MIN 30', '7.5s', '-5', '1e2', '１２', '999', '5:', '5 :', '10 sec']
    .map(t => ({ t, rendu: lireDuree(t) }));
  sortie.plages = ['8-12', '8–12', '8 — 12', '8 à 12', '8 a 12', '8 A 12', '8 12', '12-8', '10', ' 10 ', '', null, '0', '0-5', '5-0', '8-', '-8', 'abc', '8-12-15', '100-200', '1000', '8,5', '30-60', '8 -  12', '8/12', '08-012', '1-1', '999-1', '12 à 8']
    .map(v => ({ v, normale: normaliserPlage(v), lue: lirePlageReps(v), texte: textePlage(v) }));
  sortie.tempos = ['3010', '30x0', '3-0-1-0', '3 0 1 0', '3/0/1/0', '3.0.1.0', 'x0x0', '30100', '301', '', null, 'abcd', '30X0', '2 1 1 0 ', '99XX', '3010 ', '3  0-1/0', '30é0', '３０１０']
    .map(v => { const t = normaliserTempo(v); return { v, normal: t, resume: t ? resumeTempo(t) : null, duree: t ? dureeRepTempo(t) : null }; });
  sortie.disques = [0, 10, 19.9, 20, 20.5, 21, 22.5, 25, 40, 42.5, 60, 61, 62.5, 100, 102.5, 140, 187.5, 200, 220, 221.3, 300, 400, '60', null, -5, 'abc', 23.7]
    .map(v => { const d = document.createElement('div'); d.innerHTML = texteDisques(v); return { v, texte: d.textContent, disques: [...d.querySelectorAll('.disque')].map(x => x.textContent) }; });
  sortie.repos = [];
  [15, 60, 90, 120, 600].forEach(c => [0, 1, 14, 15, 59, 60, 89, 90, 91, 150, 210, 720, 3700].forEach(s => sortie.repos.push({ sec: s, cible: c, rendu: texteRepos(s, c) })));
  // Ce que vaut une série et comment elle se dit, sur des exercices de chaque sorte (y compris aucun, et un exercice perso).
  const sortes = {};
  EXERCICES_BASE.concat(EXERCICES_RETIRES).forEach(e => { const m = mesureExercice(e), k = [m.sansCharge, m.temps, m.lest].join('|') + '|' + e.materiel; if (!sortes[k]) sortes[k] = e; });
  const exos = Object.values(sortes).concat([null, { id: 'perso_1', nom: 'Maison', groupe: 'dos', materiel: 'poids_corps', temps: true, charge: true }, { id: 'perso_2', nom: 'Vide' }]);
  sortie.series = [];
  exos.forEach(e => {
    for (let i = 0; i < 46; i++) {
      const poids = choix(POIDS), reps = choix(REPS);
      sortie.series.push({ exo: e, poids, reps, texte: texteSerie(e, poids, reps), valeur: valeurSerie(e, poids, reps), mesure: mesureExercice(e) });
    }
  });
  // Le pas de charge d'un matériel, avec et sans réglage personnel.
  sortie.increments = [];
  const avant = userProfile.incrementsCharge;
  [undefined, {}, { barre: 5 }, { haltere: 0 }, { machine: '2.5' }, { poulie: '' }, { poids_corps: null }, { kettlebell: -1 }, { elastique: 1 }, { autre: 'abc' }, { barre: 1.25, haltere: 1, machine: 2.5, poulie: 1.25, poids_corps: 1, kettlebell: 2, elastique: 0.5, autre: 1 }]
    .forEach(perso => {
      if (perso === undefined) delete userProfile.incrementsCharge; else userProfile.incrementsCharge = perso;
      ORDRE_MATERIELS.concat(['inconnu', '', undefined]).forEach(m => sortie.increments.push({ perso: perso === undefined ? null : perso, materiel: m === undefined ? null : m, rendu: incrementCharge(m) }));
    });
  if (avant === undefined) delete userProfile.incrementsCharge; else userProfile.incrementsCharge = avant;
  return sortie;
}

/* Ce qui sert à la fiche d'un exercice et ne dépend pas du compte : les photos et les consignes que l'appli web
   montre, la provenance des photos, les repères de force, les faisceaux de chaque exercice. */
function releverFiches() {
  const tous = EXERCICES_BASE.concat(EXERCICES_RETIRES);
  const copie = v => v === undefined ? null : JSON.parse(JSON.stringify(v));
  const hote = document.createElement('div');
  const texte = el => el ? el.textContent.replace(/\s+/g, ' ').trim() : null;
  const medias = [];
  tous.forEach(e => {
    const m = mediaExercice(e);
    if (!m || !((m.img && m.img.length) || (m.ins && m.ins.length))) return;
    hote.innerHTML = m.img && m.img.length ? sourceImageExercice(m.img[0]) : '';
    const a = hote.querySelector('a');
    medias.push({ id: e.id, img: (m.img || []).slice(), ins: (m.ins || []).slice(), source: texte(hote.querySelector('p')), lien: a ? a.getAttribute('href') : null });
  });
  // Les faisceaux : ceux de chaque exercice de la bibliothèque, d'un exercice retiré sur quatre, et de quelques
  // exercices inventés (choix fait à la main dans Administration, groupes inconnus, noms pièges).
  const inventes = [
    { id: 'x1', nom: 'Essai', nomEn: '', groupe: 'pectoraux', secondaires: ['epaules', 'triceps', 'pectoraux'], faisceaux: { pectoraux: { pec_haut: 2, pec_bas: 1, inconnu: 2 }, epaules: { delt_ant: 3 }, triceps: 'abc' } },
    { id: 'x2', nom: 'Curl inversé maison', groupe: 'biceps', secondaires: ['avant_bras'], faisceaux: { biceps: { bic_long: '1', bic_court: 2, bic_brachial: 0 } } },
    { id: 'x3', nom: 'Tirage prise marteau', nomEn: 'Hammer row', groupe: 'dos', secondaires: ['biceps', 'epaules', 'trapezes'] },
    { id: 'x4', nom: 'Œuvre du dos', groupe: 'dos', secondaires: [] },
    { id: 'x5', nom: 'Pompes déclinées', groupe: 'pectoraux', secondaires: ['triceps', 'epaules', 'abdos'] },
    { id: 'x6', nom: 'Mollets assis', groupe: 'mollets' },
    { id: 'x7', nom: 'Fentes sautées', groupe: 'quadriceps', secondaires: ['fessiers', 'ischios', 'mollets'], faisceaux: null },
    { id: 'x8', nom: 'Rotation externe élastique', groupe: 'epaules', secondaires: ['dos'], faisceaux: { epaules: { delt_post: 2, delt_lat: 1 }, dos: {} } },
    { id: 'x9', nom: '', groupe: 'triceps', secondaires: ['pectoraux'], faisceaux: [] },
    { id: 'x10', nom: 'Gainage', groupe: 'abdos', secondaires: ['lombaires'] }
  ];
  const faisceauxDe = e => groupesAFaisceaux(e).map(g => {
    const manuels = niveauxFaisceauxManuels(e, g);
    return [g, copie(repartitionFaisceaux(e, g)), copie(manuels || niveauxDepuisPoids(repartitionFaisceauxEstimee(e, g))), !!manuels];
  });
  const coiffe = e => { const c = coiffeExercice(e); return c ? c.texte : null; };
  // Le niveau de force : chaque repère, pour des gabarits, des sexes et des meilleures séries de toutes tailles.
  const niveaux = [];
  const avecRepere = Object.keys(STANDARD_PAR_EXERCICE).filter(id => trouverExercice(id));
  const ids = avecRepere.filter((id, i) => i % 9 === 0).concat([EXERCICES_BASE.find(e => !STANDARD_PAR_EXERCICE[e.id]).id, 'inconnu-1']);
  const avantGenre = userProfile.gender, avantPoids = userProfile.weight, avantDonnees = appData;
  ids.forEach((id, k) => [52, 70, 83.5, 110].forEach((pc, a) => ['f', 'h', '', 'm'].forEach((genre, b) => {
    if ((k + a + b) % 3) return;
    [null, [20, 5], [40, 8], [60, 1], [82.5, 12], [100, 20], [140, 3], [250, 10], ['50', '8']].forEach((serie, c) => {
      if ((k + a + b + c) % 2) return;
      const historique = serie ? [{ id: 'h1', date: shiftDate(todayStr(), -(c % 4)), exercices: [{ exerciceId: id, series: [{ poids: serie[0], reps: serie[1], fait: true }, { poids: 500, reps: 5, fait: false }] }] }] : [];
      // Le sexe et le poids du corps viennent du compte (cas courant) ou sont donnés (statistiques d'un autre compte).
      const donne = (k + c) % 2 === 0;
      userProfile.gender = genre; userProfile.weight = pc; appData = {};
      const n = donne ? niveauForceExercice(id, historique, pc, genre) : niveauForceExercice(id, historique);
      hote.innerHTML = jaugeForceHTML(n);
      const jauge = hote.querySelector('.jauge-force'), m = hote.querySelector('.jauge-force-marqueur');
      niveaux.push({ id, pc, genre, historique, brut: copie(n), jauge: jauge ? { legende: [...jauge.querySelectorAll('.jauge-force-legende > div')].map(d => [texte(d.querySelector('b')), texte(d.querySelector('small'))]),
        marqueur: m ? m.style.left : null, titre: texte(jauge.querySelector('.jauge-force-texte')), note: texte(jauge.querySelector('p.note')) } : { sans: texte(hote.querySelector('p.note')) } });
    });
  })));
  userProfile.gender = avantGenre; userProfile.weight = avantPoids; appData = avantDonnees;
  // Un nombre écrit avec un nombre fixe de décimales (toFixed) : l'arrondi se fait sur la valeur exacte.
  const fixes = [0, -0, 0.5, 1.5, 2.5, 0.05, 0.15, 0.25, 0.35, 1.005, 1.45, 8.345, 0.000499, 0.0005, 123456.789, -1.005, -0.5, -0.04, 99.995, 1e-7, 0.615, 10.235, 52.25, 1 / 3, 2 / 3, 999999.9995, 0.045, 1.255, 73.94999999999999,
    4.35, 0.285, 1.0005, 1234.5675, 5e-324, 0.1 + 0.2, 100, 7.125, 2.675, 1.115, 64.485].map(x => [x, x.toFixed(0), x.toFixed(1), x.toFixed(2), x.toFixed(3)]);
  return {
    aujourdHui: todayStr(), fixes,
    medias,
    sources: SOURCES_IMAGES_EXERCICE.map(s => [s[0].source.replace(/\\(.)/g, '$1'), s[1], s[2], s[3], s[4]]),
    interdits: ['https://static.exercisedb.dev/media/x.gif', 'https://wger.de/media/a.png', 'https://smartworkout.app/a.jpg', 'https://smart-workout.com/a', 'https://exemple.fr/photo.jpg', '', null].map(u => [u, mediaTiersInterdit(u)]),
    standards: copie(STANDARDS_FORCE), standardParExercice: Object.assign({}, STANDARD_PAR_EXERCICE), nomsNiveaux: NIVEAUX_FORCE.slice(), centiles: CENTILES_FORCE.slice(),
    tableFaisceaux: copie(FAISCEAUX),
    faisceaux: EXERCICES_BASE.concat(EXERCICES_RETIRES.filter((e, i) => i % 4 === 0)).map(e => [e.id, faisceauxDe(e), coiffe(e)]),
    inventes: inventes.map(e => ({ exo: e, faisceaux: faisceauxDe(e), coiffe: coiffe(e) })),
    niveaux
  };
}

/* ----- Le banc : des comptes au hasard, et des séances jouées geste par geste -----
   Tout ce qui suit est installé une fois DANS la page de l'appli web (window.__banc). */
function installerBanc() {
  const B = window.__banc = { dit: null, reponse: true, annuler: null, bilan: null, g: 1 };
  const alea = () => { let g = B.g; g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; B.g = g; return g / 4294967296; };
  const entier = (a, b) => a + Math.floor(alea() * (b - a + 1));
  const choix = l => l[entier(0, l.length - 1)];
  const chance = p => alea() < p;
  const copie = v => v === undefined ? null : JSON.parse(JSON.stringify(v));
  const texte = el => el ? el.textContent.replace(/\s+/g, ' ').trim() : null;
  B.vider = () => { B.dit = { questions: [], annulations: [], fetes: [], alertes: [] }; };
  B.vider();
  // Les fenêtres de l'appli : notées, et répondues comme le scénario le décide.
  confirmer = (t, o) => { B.dit.questions.push({ texte: String(t), ok: (o && o.ok) || null, annuler: (o && o.annuler) || null }); return Promise.resolve(B.reponse); };
  informer = t => { B.dit.alertes.push(String(t)); return Promise.resolve(true); };
  window.alert = m => { B.dit.alertes.push(String(m)); };
  afficherAnnulation = (t, fn) => { B.dit.annulations.push(String(t)); B.annuler = fn; };
  // Seuls les records de la séance sont suivis ici (pas les badges ni les points de la saison).
  celebrer = (titre, sous) => { if (titre === 'Nouveau record !') B.dit.fetes.push([String(titre), String(sous)]); };
  vibrer = () => {};
  const recapReel = recapSeanceHTML;
  recapSeanceHTML = (e, d) => { const h = recapReel(e, d); B.bilan = h; return h; };
  donneesPretes = true;
  const profilDeBase = copie(userProfile);

  // Des exercices de chaque sorte : barre, haltères, machine, poulie, élastique (pas de charge nul), au poids du
  // corps, toujours lesté, sans rien à charger, tenues ; plus un exercice retiré, un inconnu, et des exercices perso.
  const sorte = (f, n) => EXERCICES_BASE.filter(f).slice(0, n).map(e => e.id);
  const libre = e => e.charge === undefined && !e.temps;
  const POOL = [].concat(
    sorte(e => e.materiel === 'barre' && libre(e), 3), sorte(e => e.materiel === 'haltere' && libre(e), 2), sorte(e => e.materiel === 'machine' && libre(e), 2),
    sorte(e => e.materiel === 'poulie' && libre(e), 1), sorte(e => e.materiel === 'kettlebell' && libre(e), 1), sorte(e => e.materiel === 'elastique' && libre(e), 1),
    sorte(e => e.materiel === 'poids_corps' && libre(e), 2), sorte(e => e.materiel === 'poids_corps' && e.temps === true && e.charge === undefined, 2),
    sorte(e => e.materiel === 'poids_corps' && e.charge === true, 1), sorte(e => e.charge === false && !e.temps, 1), sorte(e => e.charge === false && e.temps === true, 1),
    sorte(e => e.materiel !== 'poids_corps' && e.temps === true && e.charge === undefined, 1), [EXERCICES_RETIRES.find(e => !REDIRECTIONS_EXERCICES[e.id]).id, 'inconnu-1'],
    // Des grands mouvements, qui ont un repère de force.
    Object.keys(STANDARD_PAR_EXERCICE).filter(id => EXERCICES_BASE.some(e => e.id === id)).filter((id, i) => i % 13 === 0).slice(0, 4));
  B.pool = POOL;
  const PERSO = [{ id: 'perso_a1', nom: 'Tirage maison', groupe: 'dos', secondaires: ['biceps'], materiel: 'poulie', perso: true, maj: 5 },
    // Une photo d'une source que l'app ne montre pas (les consignes restent), et deux photos avec leurs consignes.
    { id: 'perso_b2', nom: 'Chaise au mur', groupe: 'quadriceps', secondaires: [], materiel: 'poids_corps', perso: true, maj: 6, temps: true, img: ['https://static.exercisedb.dev/media/abc.gif'], ins: ['Dos au mur, cuisses à l’horizontale.'] },
    { id: 'perso_c3', nom: 'Pompes lestées', groupe: 'pectoraux', secondaires: ['triceps'], materiel: 'poids_corps', perso: true, maj: 7, img: ['https://exemple.fr/pompes-1.jpg', 'https://exemple.fr/pompes-2.jpg'],
      ins: ['Mains sous les épaules, un disque sur le dos.', 'Descends la poitrine au sol, puis repousse.'] }];
  const POIDS = [null, 0, 20, 40, 60, 62.5, 80, 100, 12.5, '50', 140];
  const REPS = [null, 5, 8, 10, 12, 15, 30, 45, 60, '8', 6];
  const TECH = [null, null, null, null, 'echauffement', 'degressif', 'pyramidal', 'echec'];
  const serieAuHasard = faite => {
    const s = { poids: choix(POIDS), reps: choix(REPS), fait: faite, technique: choix(TECH) };
    if (chance(0.06)) delete s.poids;
    if (chance(0.04)) delete s.technique;
    if (chance(0.03)) delete s.fait;
    if (s.fait && chance(0.3)) s.rir = choix([0, 1, 2, 3, 4, 6, '', 2, 3]);
    if (s.technique === 'degressif' && chance(0.5)) s.paliers = Array.from({ length: entier(1, 3) }, () => ({ poids: choix(POIDS), reps: choix(REPS) }));
    if (s.fait && chance(0.05)) s.record = true;
    return s;
  };

  /* Un compte au hasard : ses programmes, ses séances passées (la plus récente en tête), ses exercices, ses réglages. */
  B.monde = graine => {
    B.g = graine;
    const auj = todayStr();
    const perso = PERSO.filter(() => chance(0.6));
    const ids = [];
    const candidats = POOL.concat(perso.map(e => e.id));
    for (let i = 0, n = entier(5, 10); i < n; i++) { const id = choix(candidats); if (!ids.includes(id)) ids.push(id); }
    const nom = id => { const e = trouverExercice(id); return e ? e.nom : 'Exercice disparu'; };
    const programmes = [];
    for (let i = 0, n = choix([0, 1, 2, 2, 3, 4]); i < n; i++) {
      const exercices = [];
      for (let j = 0, m = entier(1, 5); j < m; j++) {
        const pe = { exerciceId: choix(ids) };
        if (chance(0.2)) { pe.series = choix([3, 4, '3', 0, 2.5, null]); if (chance(0.7)) pe.reps = choix(['8-12', '10', 'max', '', 12]); }
        else pe.series = Array.from({ length: entier(0, 4) }, () => { const c = { poids: choix(POIDS), reps: choix(REPS) }; if (chance(0.3)) c.technique = choix(TECH); return c; });
        if (chance(0.5)) pe.plage = choix(['8-12', '10', '5-8', '12-15', '30-60', '45']);
        if (chance(0.25)) pe.tempo = choix(['3010', '20X0', '4020']);
        if (chance(0.3)) pe.repos = choix([60, 90, 120, 180, 15, 600]);
        if (chance(0.25) && j < m - 1) pe.supersetSuivant = true;
        exercices.push(pe);
      }
      programmes.push({ id: 'prog_' + graine + '_' + i, nom: choix(['Push', 'Pull', 'Jambes', 'Haut du corps - Jour A', 'Full body', 'Dos & biceps']), maj: 1000 + i, exercices });
    }
    const historique = [];
    for (let i = 0, n = choix([0, 0, 2, 5, 9, 14]); i < n; i++) {
      const jours = choix([0, 0, 1, 2, 3, 5, 7, 9, 14, 20, 30, 45, 55, 56, 57, 70, 100]);
      const date = shiftDate(auj, -jours);
      const debut = new Date(date + 'T00:00:00Z').getTime() + entier(6 * 60, 15 * 60) * 60000 + i * 1000;
      const dureeMin = entier(20, 95);
      const prog = programmes.length && chance(0.7) ? choix(programmes) : null;
      const h = { id: 'hist_' + graine + '_' + i, programmeId: prog ? prog.id : null, programmeNom: prog ? prog.nom : 'Séance libre', date, debut, fin: debut + dureeMin * 60000, dureeMin, notes: chance(0.2) ? 'Bonne séance' : '', maj: debut,
        exercices: [] };
      if (chance(0.1)) { delete h.debut; }
      if (chance(0.05)) delete h.dureeMin;
      const pris = prog && chance(0.8) ? prog.exercices.map(pe => pe.exerciceId) : Array.from({ length: entier(1, 5) }, () => choix(ids));
      pris.forEach((id, k) => {
        const e = { exerciceId: id, nom: nom(id), series: Array.from({ length: entier(1, 5) }, () => serieAuHasard(chance(0.85))), supersetSuivant: chance(0.15) && k < pris.length - 1 };
        if (chance(0.15)) e.notes = choix(['Siège cran 4', 'Épaule sensible', 'Monter la prochaine fois']);
        if (chance(0.15)) e.tempo = choix(['3010', '20X0']);
        if (chance(0.3)) e.plage = choix(['8-12', '10', '5-8', '12-15', '30-60']);
        h.exercices.push(e);
      });
      historique.push(h);
    }
    // Une séance récente où toutes les séries d'un exercice ont atteint le haut de sa plage (ou presque, avec de la
    // marge notée) : de quoi proposer une charge à la séance suivante.
    if (programmes.length && chance(0.55)) {
      const prog = choix(programmes), pe = choix(prog.exercices);
      if (!pe.plage) pe.plage = choix(['8-12', '5-8', '10', '30-60']);
      const haut = lirePlageReps(pe.plage).max, parRir = chance(0.35);
      const date = shiftDate(auj, -entier(1, 6)), debut = new Date(date + 'T00:00:00Z').getTime() + entier(16 * 60, 20 * 60) * 60000 + 777;
      historique.push({ id: 'hist_' + graine + '_haut', programmeId: prog.id, programmeNom: prog.nom, date, debut, fin: debut + 50 * 60000, dureeMin: 50, notes: '', maj: debut,
        exercices: [{ exerciceId: pe.exerciceId, nom: nom(pe.exerciceId), plage: pe.plage, supersetSuivant: false,
          series: [{ poids: 20, reps: 15, fait: true, technique: 'echauffement' }].concat(Array.from({ length: entier(1, 4) }, (x, k) => {
            const z = { poids: choix([0, 40, 60, 62.5, 80]), reps: parRir && k ? haut - choix([0, 1, 2, 2]) : haut + choix([0, 0, 1, 3]), fait: true, technique: null };
            if (parRir || chance(0.3)) z.rir = parRir ? choix([2, 3, 4, 6]) : choix([0, 1, 2, 3]);
            return z;
          })) }] });
    }
    // L'ordre de l'appli web après une synchronisation : par jour, puis par heure de fin, la plus récente en tête.
    historique.sort((a, b) => String(b.date || '').localeCompare(String(a.date || '')) || (Number(b.fin) || Number(b.maj) || 0) - (Number(a.fin) || Number(a.maj) || 0));
    const reglages = {};
    if (chance(0.5)) reglages.demanderRir = chance(0.5);
    if (chance(0.4)) reglages.reposDefaut = choix([60, 120, '75', 0]);
    if (chance(0.4)) reglages.incrementsCharge = choix([{ barre: 5 }, { haltere: 1, machine: 2.5 }, { poids_corps: 5, poulie: 0 }]);
    // Les jours de séance : appris des séances (rien de réglé), choisis à la main, ou désactivés.
    if (chance(0.35)) {
      reglages.seancesPrevues = choix([{ mode: 'jours', jours: [1, 3, 5] }, { mode: 'jours', jours: [0, 2, 4, 6] }, { mode: 'off' }, { mode: 'jours', jours: [] }, { mode: 'auto' }, { mode: 'jours', jours: [1, 2, 3, 4, 5, 6, 0] }]);
      if (programmes.length && chance(0.5)) reglages.seancesPrevues.programmes = { [String(entier(0, 6))]: choix(programmes).id, [String(entier(0, 6))]: 'programme-disparu' };
      if (chance(0.3)) reglages.seancesPrevues.exceptions = { [auj]: chance(0.5), [shiftDate(auj, 1)]: chance(0.5), [shiftDate(auj, 2)]: true };
    }
    // Le gabarit : le sexe et le poids du profil, des pesées les jours passés (le niveau de force s'y rapporte).
    if (chance(0.5)) reglages.gender = choix(['f', 'h', 'f', 'm']);
    if (chance(0.5)) reglages.weight = choix([55, 70, 82.5, '64', 0, 96]);
    const pesees = {};
    if (chance(0.45)) for (let i = 0, n = entier(1, 3); i < n; i++) pesees[shiftDate(auj, -choix([1, 5, 30, 200]))] = choix([61.5, 78, 84.2, 0, '70.5', 103]);
    return B.poser({ graine, aujourdHui: auj, programmes, historique, perso, reglages, ids, pesees });
  };
  B.poser = m => {
    document.querySelectorAll('.modal.show').forEach(x => fermerModal(x.id));
    musculationProgrammes = copie(m.programmes); musculationHistorique = copie(m.historique); musculationExosPerso = copie(m.perso);
    muscuContexteActuel = { historique: musculationHistorique, admin: false };
    appData = {}; Object.keys(m.pesees || {}).forEach(j => { appData[j] = { weight: m.pesees[j] }; });
    userProfile = Object.assign(copie(profilDeBase), copie(m.reglages));
    musculationSessionActive = null; reposActifs = {}; palierOuvert = {}; rirDemande = null; reposSignales = {}; seanceOublieeVue = 0; seanceLibreAProposer = null;
    sauvegarderSessionActive();
    B.annuler = null; B.bilan = null; B.vider();
    B.precedent = { exos: [], vues: [] };
    return m;
  };

  /* Ce que l'appli web lit d'un compte : dernières performances, records, séances bâties des programmes, cartes. */
  B.lectures = m => {
    const L = {};
    const ids = m.ids.concat(['jamais-fait']);
    L.dernieres = ids.map(id => [id, copie(dernierePerfExercice(id))]);
    L.meilleurs = ids.map(id => [id, copie(meilleur1RM(id))]);
    L.notes = ids.map(id => [id, copie(derniereNoteExercice(id))]);
    L.references = ids.map(id => [id, reference1RMExercice(id, m.aujourdHui, musculationHistorique, [])]);
    const hote = document.createElement('div');
    L.programmes = musculationProgrammes.map((p, i) => {
      hote.innerHTML = vignetteProgramme(p, i);
      const der = dernierePerfProgramme(p.id);
      apercuProgramme(p.id);
      const heros = document.getElementById('apercu-programme-heros');
      const apercu = { surtitre: texte(heros.querySelector('.fen-heros > small')), titre: texte(heros.querySelector('.fen-heros > b')), groupes: texte(heros.querySelector('.fen-heros > p')) || '',
        puces: [...heros.querySelectorAll('.prog-heros-puces span')].map(texte),
        lignes: [...document.querySelectorAll('#apercu-programme-container .apx-ligne')].map(l => [texte(l.querySelector('b')), texte(l.querySelector('.apx-txt > span'))]) };
      fermerModal('apercu-programme-modal');
      return { exercices: copie(construireExercicesSession(p)), groupes: Object.entries(groupesProgramme(p)), derniere: der ? der.id : null,
        series: p.exercices.map(e => normaliserSeriesProgramme(e).length), apercu,
        carte: { tag: texte(hote.querySelector('.tag')), nom: texte(hote.querySelector('b')), sous: texte(hote.querySelector('small')) } };
    });
    hote.id = 'banc-historique'; document.body.appendChild(hote);
    renderHistoriqueSeances(musculationHistorique, 'banc-historique', 400);
    const cartes = [...hote.querySelectorAll('.historique-carte')].map(c => [texte(c.querySelector('.historique-carte-nom')), texte(c.querySelector('.historique-carte-date')), texte(c.querySelector('.historique-carte-meta'))]);
    hote.remove();
    const racine = document.getElementById('historique-detail-container');
    L.seances = musculationHistorique.map((h, i) => {
      voirDetailHistorique(h.id);
      const lignes = {};
      racine.querySelectorAll('.hd-resume-ligne').forEach(l => { lignes[texte(l.querySelector('span'))] = texte(l.querySelector('b')); });
      const detail = { surtitre: texte(racine.querySelector('.hd-surtitre')), titre: texte(racine.querySelector('.hd-titre')), date: texte(racine.querySelector(':scope > .hd-date')), resume: lignes,
        note: texte(racine.querySelector(':scope > p.note')),
        blocs: [...racine.children].filter(x => x.matches('.hd-superset, .hd-exo')).map(x => x.matches('.hd-superset') ? 'SUPERSET' : {
          nom: texte(x.querySelector('.hd-exo-nom')), badges: [...x.querySelectorAll('.hd-badge')].map(texte), tempo: texte(x.querySelector('.hd-date')),
          entete: [...x.querySelectorAll('thead th')].map(texte), lignes: [...x.querySelectorAll('tbody tr')].map(tr => ({ cellules: [...tr.children].map(texte), fait: !tr.classList.contains('non-fait'), top: !!tr.querySelector('.top') })),
          note: texte(x.querySelector('.hd-note')) }) };
      fermerModal('historique-detail-modal');
      return { volume: volumeSeance(h), records: h.exercices.map(e => recordsExerciceSeance(musculationHistorique, h, e)), chiffres: h.exercices.map(mesuresExercice), carte: cartes[i] || null, detail };
    });
    // Séries de travail : chaque série de l'historique, face au repère de son exercice ce jour-là.
    L.travail = [];
    musculationHistorique.slice(0, 6).forEach((h, i) => h.exercices.forEach((e, j) => {
      const ref = reference1RMExercice(e.exerciceId, h.date, musculationHistorique, []);
      e.series.forEach((x, k) => L.travail.push({ seance: i, exercice: j, serie: k, repere: ref, rendu: estSerieDeTravail(x, ref) }));
    }));
    // Charges proposées : chaque exercice du compte, avec chaque plage.
    L.suggestions = [];
    ids.forEach(id => ['8-12', '10', '5-8', '30-60', '', '12-15'].forEach(plage => [false, true].forEach(vue => {
      if (vue && plage !== '8-12') return;
      const exo = { exerciceId: id, plage, ...(vue ? { suggestionVue: true } : {}) };
      L.suggestions.push({ exo, rendu: copie(suggestionChargeSession(exo)) });
    })));
    // La bibliothèque : ce que montre la fenêtre « Exercices » selon la recherche, le muscle, le matériel, l'onglet.
    initFiltresPickerSiBesoin();
    const lirePicker = () => {
      const c = document.getElementById('picker-liste-exercices'), enfants = [...c.children];
      const titres = enfants.map((x, i) => x.matches('.picker-titre-bloc') ? [enfants.slice(0, i).filter(y => y.matches('.exo-ligne')).length, texte(x)] : null).filter(Boolean);
      return { compte: texte(document.getElementById('picker-resultats-compte')), titres, vide: texte(c.querySelector('.vide')),
        // Les six premières lignes en entier ; pour les suivantes, l'exercice seul (l'ordre est ce qui compte).
        lignes: [...c.querySelectorAll('.exo-ligne')].map((l, i) => { const metas = l.querySelectorAll('.exo-ligne-meta'), id = /choisirExercicePicker\(["']([^"']*)["']\)/.exec(l.getAttribute('onclick'))[1];
          // Le niveau de force : à côté du nom (son rang se lit à sa couleur), ou la jauge de l'onglet « Niveau ».
          const badge = l.querySelector('.badge-niveau'), jauge = l.querySelector('.mini-jauge > span');
          return i < 6 || badge || jauge || metas[2] ? [id, l.querySelector('.exo-ligne-nom').firstChild.textContent, texte(metas[0]), texte(metas[1]),
            badge ? [texte(badge), COULEURS_NIVEAUX.indexOf(badge.style.getPropertyValue('--c').trim())] : null,
            jauge ? [parseFloat(jauge.style.width), couleursLues.indexOf(jauge.style.background), texte(metas[2])] : metas[2] ? [null, 0, texte(metas[2])] : null] : [id]; }) };
    };
    const temoin = document.createElement('i');
    const couleursLues = COULEURS_NIVEAUX.map(x => { temoin.style.background = x; return temoin.style.background; });
    L.choix = [];
    const recherches = ['', '', 'curl', 'developpe', 'Développé couché', 'press', 'squat', 'TIRAGE', 'e', 'pompe ', 'zzz', 'bench', 'élév', 'maison'];
    for (let k = 0; k < 7; k++) {
      const c = { q: choix(recherches), groupe: chance(0.45) ? choix(ORDRE_GROUPES) : '', materiel: chance(0.25) ? choix(ORDRE_MATERIELS) : '', onglet: chance(0.25) ? 'pratiques' : 'tous' };
      // L'onglet « Niveau » : les exercices pratiqués qui ont un repère de force, du plus fort au plus faible.
      if (k === 6) Object.assign(c, { q: '', groupe: chance(0.2) ? choix(ORDRE_GROUPES) : '', materiel: '', onglet: 'niveau' });
      pickerMode = 'bibliotheque'; pickerRemplacerIndex = null; pickerOnglet = c.onglet;
      document.getElementById('picker-recherche').value = c.q; document.getElementById('picker-filtre-groupe').value = c.groupe; document.getElementById('picker-filtre-materiel').value = c.materiel;
      rendrePickerExercices();
      L.choix.push(Object.assign(c, lirePicker()));
    }
    document.getElementById('picker-recherche').value = ''; document.getElementById('picker-filtre-groupe').value = ''; document.getElementById('picker-filtre-materiel').value = '';
    L.similaires = m.ids.slice(0, 6).map(id => [id, exercicesSimilaires(id, 6).map(e => e.id)]);
    L.fiches = m.ids.slice(0, 4).concat(m.perso.map(e => e.id), m.ids.filter(id => STANDARD_PAR_EXERCICE[id])).filter((id, i, t) => t.indexOf(id) === i).map(id => [id, B.fiche(id)]);
    const aFaire = seanceAAfficher();
    L.aAfficher = aFaire ? { id: aFaire.p.id, d: aFaire.d, titre: aFaire.titre } : null;
    L.dates = [0, -1, -2, -6, -7, -30, -40, -75, -200, -340].map(d => { const j = shiftDate(m.aujourdHui, d - (m.graine % 9)); return { j, proche: formatDateDisplay(j), longue: dateLongueSeance(j) }; });
    return L;
  };

  /* La fiche d'un exercice, telle que l'appli web l'affiche : ses trois onglets, et sa courbe pour chaque période. */
  B.fiche = id => {
    document.querySelectorAll('.modal.show').forEach(x => fermerModal(x.id));
    ficheHisto = null;
    if (!trouverExercice(id)) { afficherFicheExerciceBiblio(id, { onglet: 'resume' }); return document.querySelector('#fiche-exercice-modal.show') ? 'ouverte' : null; }
    afficherFicheExerciceBiblio(id, { onglet: 'resume' });
    const racine = document.getElementById('fiche-exercice-container');
    const tech = racine.querySelector('[data-onglet="technique"]'), res = racine.querySelector('[data-onglet="resume"]'), hist = document.getElementById('fiche-histo-liste');
    const F = { titre: texte(document.getElementById('titre-fiche-exercice')) };
    F.muscles = [...tech.querySelectorAll('.fiche-muscles span')].map(texte);
    F.coiffe = texte(tech.querySelector('.fiche-coiffe'));
    F.faisceaux = [...tech.querySelectorAll('.fiche-faisceaux')].map(l => [texte(l.querySelector('.fiche-faisceaux-groupe')), [...l.querySelectorAll('span:not(.fiche-faisceaux-groupe)')].map(x => (x.classList.contains('principal') ? '*' : '') + texte(x))]);
    F.estimes = !!tech.querySelector('.fiche-faisceaux-bloc .note');
    F.materiel = texte(tech.querySelector('.fiche-record b'));
    F.modifiable = !!tech.querySelector('button[onclick^="ouvrirEditionExercicePerso"]');
    F.consignes = [...tech.querySelectorAll('.fiche-exo-instructions li')].map(texte);
    // Les photos : celles de l'exercice (mediaExercice). L'appli web montre une vidéo à leur place quand elle en a une
    // (l'app n'a pas ces vidéos : elle montre les photos) ; sans vidéo, la fiche affiche bien ces photos-là.
    const media = mediaExercice(trouverExercice(id)), hote = document.createElement('div');
    F.images = media && media.img ? media.img.slice() : [];
    hote.innerHTML = F.images.length ? sourceImageExercice(F.images[0]) : '';
    F.source = texte(hote.querySelector('p'));
    F.video = !!tech.querySelector('.fiche-exo-video');
    if (!F.video) {
      const montrees = [...tech.querySelectorAll('#fiche-exo-image img')].map(i => i.getAttribute('src'));
      if (JSON.stringify(montrees) !== JSON.stringify(F.images) || (F.images.length ? texte(tech.querySelector('.fiche-exo-note-source')) : null) !== F.source) throw new Error('photos de la fiche ' + id);
    }
    F.kpis = [...res.querySelectorAll('.fiche-kpis > div')].map(d => [texte(d.querySelector('small')), texte(d.querySelector('b'))]);
    F.vide = texte(res.querySelector('.fiche-vide'));
    const blocs = [...res.querySelectorAll(':scope > .fiche-bloc:not(.fiche-vide)')];
    F.records = [...blocs[0].querySelectorAll('.fiche-record')].map(l => { const b = l.querySelector('b'), petit = b.querySelector('small');
      return [texte(l.querySelector('span')), b.firstChild ? b.firstChild.textContent.replace(/\s+/g, ' ').trim() : '', petit ? texte(petit) : null]; });
    const jauge = res.querySelector('.jauge-force'), marqueur = res.querySelector('.jauge-force-marqueur');
    F.niveau = !blocs[1] ? null : jauge ? { legende: [...jauge.querySelectorAll('.jauge-force-legende > div')].map(d => [texte(d.querySelector('b')), texte(d.querySelector('small'))]),
      marqueur: marqueur ? marqueur.style.left : null, titre: texte(jauge.querySelector('.jauge-force-texte')), note: texte(jauge.querySelector('p.note')), brut: copie(niveauForceExercice(id)) }
      : { sans: texte(blocs[1].querySelector(':scope > p.note:not(.note-repliee)')) };
    F.historique = [...hist.querySelectorAll('.hd-exo')].map(x => ({ id: /ouvrirSeanceDepuisFiche\(["']([^"']*)["']\)/.exec(x.querySelector('.hd-seance-lien').getAttribute('onclick'))[1],
      nom: texte(x.querySelector('.hd-exo-nom')), date: texte(x.querySelector('.hd-date')), entete: [...x.querySelectorAll('thead th')].map(texte),
      lignes: [...x.querySelectorAll('tbody tr')].map(tr => ({ cellules: [...tr.children].map(texte), fait: !tr.classList.contains('non-fait'), top: !!tr.querySelector('.top') })), note: texte(x.querySelector('.hd-note')) }));
    F.jamais = texte(hist.querySelector(':scope > p.note'));
    // La courbe : toutes les mesures cochées, pour chaque période ; une période qui montre la même chose qu'une autre
    // n'est pas réécrite.
    F.puces = [...res.querySelectorAll('.fh-chip')].map(b => [texte(b), b.getAttribute('aria-pressed') === 'true']);
    F.courbes = {};
    if (document.getElementById('fiche-resume-courbe')) {
      ficheHisto.metriques = ['1rm', 'vol', 'reps', 'poids'];
      const vues = {};
      PERIODES_FICHE.forEach(p => {
        ficheHisto.periode = p[0];
        rendreHistoriqueFiche();
        const mien = ficheHistoChart ? null : creerCourbeFiche(document.getElementById('fiche-histo-canvas'), false), c = ficheHistoChart || mien;
        const vue = { vide: !!res.querySelector('.fh-vide'), dates: c.data.labels.slice(), series: c.data.datasets.map(d => [d.label, d.data.slice()]) };
        if (mien) mien.destroy();
        const cle = JSON.stringify(vue);
        F.courbes[p[0]] = vues[cle] ? 'comme ' + vues[cle] : vue;
        if (!vues[cle]) vues[cle] = p[0];
      });
    }
    fermerModal('fiche-exercice-modal');
    ficheHisto = null;
    return F;
  };

  /* ----- Ce que l'écran de la séance montre ----- */
  const suiteDe = (el) => {
    const out = { record: null, rir: null, legere: false, repos: null, paliers: null, ouverts: null };
    let n = el.nextElementSibling;
    while (n && !n.matches('.serie-ligne-fenetre, .serie-pave')) {
      if (n.matches('.serie-record')) out.record = texte(n);
      else if (n.matches('.rir-bande')) out.rir = [...n.querySelectorAll('.rir-choix')].map(b => b.getAttribute('aria-pressed') === 'true' ? '[' + texte(b) + ']' : texte(b)).join(' ');
      else if (n.matches('.serie-legere')) out.legere = true;
      else if (n.matches('.repos-barre')) out.repos = [texte(n.querySelector('.repos-libelle')), texte(n.querySelector('.repos-chrono'))];
      else if (n.matches('.serie-paliers-toggle')) out.paliers = texte(n);
      else if (n.matches('.serie-paliers')) out.ouverts = [...n.querySelectorAll('.serie-palier-ligne')].map(l => [...l.querySelectorAll('input')].map(i => i.value));
      n = n.nextElementSibling;
    }
    return out;
  };
  // Dans le relevé de l'écran, ce qui est vide ou faux n'est pas écrit (le relevé reste léger).
  const leger = v => Array.isArray(v) ? v.map(leger) : v && typeof v === 'object'
    ? Object.fromEntries(Object.entries(v).filter(([, x]) => x !== null && x !== false && x !== undefined).map(([k, x]) => [k, leger(x)])) : v;
  B.vue = () => leger(B.vueEntiere());
  B.vueEntiere = () => {
    const s = musculationSessionActive;
    if (!s) return null;
    const racine = document.getElementById('session-exercices-container');
    // L'écran est redessiné avant d'être lu : certains gestes (un champ modifié) ne retouchent que leur champ.
    renderSessionModal();
    const v = { titre: texte(document.getElementById('titre-session-modal')), progression: null, chrono: null, notes: document.getElementById('session-notes').value, supersets: null };
    v.supersets = [...racine.children].filter(x => !x.matches('.vide')).map(x => x.matches('.session-superset-bloc') ? x.querySelectorAll('.exo-swipe').length : 1);
    v.progression = texte(document.getElementById('session-progression'));
    majChronoSession();
    v.chrono = texte(document.getElementById('session-chrono'));
    v.exercices = s.exercices.map((exo, ei) => {
      const bloc = racine.querySelector(`.exo-swipe[data-ei="${ei}"]`);
      const x = { nom: texte(bloc.querySelector('.session-exo-nom')), replie: !!bloc.querySelector('.session-exo-bloc--replie') };
      if (x.replie) { x.progression = texte(bloc.querySelector('.session-exo-progression')); x.fini = !!bloc.querySelector('.session-exo-progression--fini'); return x; }
      const bandeau = bloc.querySelector('.progression-bandeau');
      x.bandeau = bandeau ? [texte(bandeau.querySelector('span')), bandeau.classList.contains('progression-bandeau--fait'), !!bandeau.querySelector('.progression-ok')] : null;
      x.entete = [...bloc.querySelectorAll('.serie-entete span')].slice(0, -1).map(texte);
      const tempo = bloc.querySelector(`#tempo-seance-${ei}`), objectif = bloc.querySelector(`#objectif-seance-${ei}`), note = bloc.querySelector(`#note-exo-${ei}`);
      x.tempo = tempo ? [tempo.value, texte(bloc.querySelector(`#tempo-seance-resume-${ei}`))] : null;
      x.objectif = [objectif.value, objectif.placeholder];
      x.note = note ? [note.value, note.placeholder] : null;
      x.series = exo.series.map((set, si) => {
        const pave = document.getElementById(`pave-${ei}_${si}`);
        if (pave) {
          const cp = document.getElementById(`pave-poids-${ei}_${si}`);
          return { pave: true, titre: texte(pave.querySelector('.pave-titre')), prec: texte(pave.querySelector('.pave-prec')), poids: cp ? cp.value : null,
            reps: document.getElementById(`pave-reps-${ei}_${si}`).value, unite: texte(document.getElementById(`pave-unite-reps-${ei}_${si}`)),
            libelles: [...pave.querySelectorAll('.pave-champ > small')].map(texte), disques: texte(pave.querySelector('.pave-disques')), lest: !!pave.querySelector('.pave-lest'),
            chrono: texte(pave.querySelector('.pave-chrono span')), valider: texte(pave.querySelector('.pave-valider')), suite: suiteDe(pave) };
        }
        const cr = document.getElementById(`serie-reps-${ei}_${si}`), ligne = cr.closest('.serie-ligne'), cp = document.getElementById(`serie-poids-${ei}_${si}`);
        return { num: texte(ligne.querySelector('.serie-num-btn')), rir: texte(ligne.querySelector('.serie-rir')), prec: texte(ligne.querySelector('.serie-prec')), poids: cp ? cp.getAttribute('value') : null,
          reps: cr.getAttribute('value'), attente: cr.placeholder, faite: !!ligne.querySelector('.serie-check.faite'), suite: suiteDe(ligne.closest('.serie-ligne-fenetre')) };
      });
      return x;
    });
    return v;
  };
  /* L'état après un geste. Un exercice (ou sa vue) resté identique est noté par son rang d'avant : le relevé reste léger. */
  B.precedent = { exos: [], vues: [] };
  B.etat = () => {
    const s = copie(musculationSessionActive);
    const e = { repos: copie(reposActifs), rir: rirDemande ? [rirDemande.ei, rirDemande.si] : null, paliers: Object.keys(palierOuvert).filter(k => palierOuvert[k]).sort(), dit: B.dit };
    B.vider();
    if (!s) { e.s = null; B.precedent = { exos: [], vues: [] }; return e; }
    const exos = s.exercices.map(x => JSON.stringify(x));
    const vue = B.vue(), vues = vue.exercices.map(x => JSON.stringify(x));
    e.s = Object.assign({}, s, { exercices: exos.map((j, i) => { const k = B.precedent.exos.indexOf(j); return k >= 0 ? k : s.exercices[i]; }) });
    e.vue = Object.assign({}, vue, { exercices: vues.map((j, i) => { const k = B.precedent.vues.indexOf(j); return k >= 0 ? k : vue.exercices[i]; }) });
    B.precedent = { exos, vues };
    return e;
  };
  const microtaches = async () => { for (let k = 0; k < 8; k++) await Promise.resolve(); };

  /* Un geste au hasard, parmi ceux que l'écran permet à cet instant. Rend le geste joué (pour que le cœur Swift le rejoue). */
  B.pas = async () => {
    const avant = musculationSessionActive;
    const g = await B.geste();
    // L'appli web garde la demande de RIR d'une séance à la suivante (elle s'afficherait sur une série de la nouvelle
    // séance) : l'app iPhone l'oublie avec la séance. Le relevé suit l'app iPhone sur ce point.
    if (musculationSessionActive !== avant) rirDemande = null;
    return g;
  };
  B.geste = async () => {
    majReposActifs();   // le temps a passé : comme le minuteur de l'écran
    const s = musculationSessionActive;
    const g = {};
    const fin = (quoi) => { g.quoi = quoi; return g; };
    if (!s) {
      if (musculationProgrammes.length && chance(0.8)) { g.programme = choix(musculationProgrammes).id; await demarrerSeance(g.programme); return fin('demarrer'); }
      await demarrerSeanceLibre(); return fin('libre');
    }
    const n = s.exercices.length;
    const tirerExo = f => { const l = s.exercices.map((e, i) => i).filter(i => !f || f(s.exercices[i], i)); return l.length ? choix(l) : -1; };
    const complet = i => trouverExercice(s.exercices[i].exerciceId);
    const r = alea();
    // Une séance laissée en plan : la question du retour.
    const derniere = Number(s.derniereAction) || Number(s.debut) || 0;
    if (Date.now() - derniere > SEANCE_INACTIVITE_MS && seanceOublieeVue !== derniere && chance(0.7)) {
      g.reponse = B.reponse = chance(0.4);
      await proposerFinSeanceOubliee(); await microtaches();
      if (!musculationSessionActive && B.bilan) g.fin = B.fin();
      return fin('oubliee');
    }
    if (B.annuler && chance(0.35)) { const f = B.annuler; B.annuler = null; f(); return fin('annuler'); }
    // L'appli fermée puis rouverte : la séance et ses repos sont relus de l'appareil ; ce qui n'était qu'à l'écran
    // (demande de RIR, paliers dépliés) est oublié.
    if (chance(0.02)) {
      musculationSessionActive = assainirSessionActive(JSON.parse(localStorage.getItem(MUSCU_SESSION_KEY)));
      reposSignales = {}; palierOuvert = {}; rirDemande = null;
      reprendreRepos();
      majReposActifs();   // le minuteur de l'écran, une seconde plus tard : un repos fini depuis longtemps disparaît
      B.annuler = null;
      return fin('relancer');
    }
    {
      const ei = tirerExo(e => suggestionChargeSession(e));
      if (ei >= 0 && chance(0.3)) { g.ei = ei; if (chance(0.7)) { appliquerSuggestionCharge(ei); return fin('appliquerSuggestion'); } ignorerSuggestionCharge(ei); return fin('ignorerSuggestion'); }
    }
    if (Object.keys(reposActifs).length && chance(0.03)) { const [e, x] = choix(Object.keys(reposActifs)).split('_').map(Number); g.ei = e; g.si = x; arreterRepos(e, x); return fin('arreterRepos'); }
    {
      const ei = tirerExo(e => e.series.some(x => x.technique === 'degressif'));
      if (ei >= 0 && chance(0.12)) {
        g.ei = ei; g.si = s.exercices[ei].series.findIndex(x => x.technique === 'degressif');
        const paliers = s.exercices[ei].series[g.si].paliers || [];
        const q = alea();
        if (q < 0.35 || !paliers.length) { ajouterPalierSession(g.ei, g.si); return fin('ajouterPalier'); }
        g.pi = entier(0, paliers.length - 1);
        if (q < 0.65) { g.champ = choix(['poids', 'reps']); g.valeur = choix(['', '30', '6', '22.5']); modifierPalierSession(g.ei, g.si, g.pi, g.champ, g.valeur); return fin('modifierPalier'); }
        if (q < 0.8) { retirerPalierSession(g.ei, g.si, g.pi); return fin('retirerPalier'); }
        basculerPaliersSession(g.ei, g.si); return fin('basculerPaliers');
      }
    }
    if (r < 0.04 || !n) {
      const dispo = B.pool.concat(musculationExosPerso.map(e => e.id)).filter(id => trouverExercice(id));
      g.id = chance(0.05) ? 'inconnu-9' : choix(dispo);
      if (n && chance(0.4)) { g.ei = entier(0, n - 1); pickerRemplacerIndex = g.ei; remplacerExerciceSessionConfirme(g.id); return fin('remplacer'); }
      ajouterExerciceASession(g.id); return fin('ajouterExercice');
    }
    if (r < 0.34) {
      // Le geste le plus courant : valider la série à faire, souvent après avoir réglé la charge ou les répétitions.
      const ei = tirerExo(e => e.series.some(x => !x.fait));
      if (ei >= 0) {
        g.ei = ei; g.si = s.exercices[ei].series.findIndex(x => !x.fait);
        g.reponse = B.reponse = chance(0.5);
        validerPaveSerie(g.ei, g.si); await microtaches();
        return fin('valider');
      }
    }
    if (r < 0.46) {
      const ei = tirerExo(e => e.series.some(x => !x.fait));
      if (ei >= 0) {
        g.ei = ei; g.si = s.exercices[ei].series.findIndex(x => !x.fait); g.champ = choix(['poids', 'reps']);
        const m = mesureExercice(complet(ei));
        const pas = g.champ === 'poids' ? (incrementCharge(complet(ei) ? complet(ei).materiel : 'autre') || 1) : m.temps ? 5 : 1;
        g.delta = chance(0.6) ? pas : -pas;
        if (chance(0.08)) g.delta *= choix([40, 200]);   // un appui long : de quoi dépasser les garde-fous
        ajusterSerieSession(g.ei, g.si, g.champ, g.delta); return fin('ajuster');
      }
    }
    if (r < 0.54) {
      const ei = tirerExo();
      g.ei = ei; g.si = entier(0, Math.max(0, s.exercices[ei].series.length - 1)); g.champ = choix(['poids', 'reps']);
      if (s.exercices[ei].series.length) {
        g.texte = choix(['60', '62,5', '8', '12', '', '  ', 'abc', '1:30', '2 min', '45s', '-5', '0', '100', '7.25', '1 000', '450', '130', '12,5 kg', '90']);
        saisirPaveSerie(g.ei, g.si, g.champ, g.texte); return fin('saisir');
      }
    }
    if (r < 0.60) {
      const ei = tirerExo(e => e.series.length);
      if (ei >= 0) { g.ei = ei; g.si = entier(0, s.exercices[ei].series.length - 1); g.reponse = B.reponse = chance(0.5); basculerSerieSession(g.ei, g.si); await microtaches(); return fin('basculer'); }
    }
    if (r < 0.63) {
      const ei = tirerExo(e => e.series.length);
      if (ei >= 0) { g.ei = ei; g.si = entier(0, s.exercices[ei].series.length - 1); g.champ = choix(['poids', 'reps']); g.valeur = choix(['', '40', '8', '72.5', '0', '500', '150']); modifierSerieSession(g.ei, g.si, g.champ, g.valeur); return fin('modifier'); }
    }
    if (r < 0.67) { g.ei = tirerExo(); ajouterSerieSession(g.ei); return fin('ajouterSerie'); }
    if (r < 0.70) { g.ei = tirerExo(); g.si = entier(0, Math.max(0, s.exercices[g.ei].series.length - 1)); retirerSerieSession(g.ei, g.si); return fin('retirerSerie'); }
    if (r < 0.715) { g.ei = tirerExo(); retirerExerciceSession(g.ei); return fin('retirerExercice'); }
    if (r < 0.74) { g.ei = tirerExo(); basculerRepliExerciceSession(g.ei); return fin('repli'); }
    if (r < 0.75) { g.replier = chance(0.5); replierTousExercicesSession(g.replier); return fin('replierTous'); }
    if (r < 0.765) {
      g.ei = tirerExo();
      if (chance(0.4)) { basculerNoteExerciceSession(g.ei); return fin('basculerNote'); }
      g.texte = choix(['Siège cran 3', '  ', '', ' Coude gauche \n']); modifierNoteExerciceSession(g.ei, g.texte); return fin('noter');
    }
    if (r < 0.775) { g.texte = choix(['En forme', '', 'Fatigué, nuit courte']); modifierNotesSession(g.texte); return fin('noterSeance'); }
    if (r < 0.79) { g.ei = tirerExo(); g.si = entier(0, Math.max(0, s.exercices[g.ei].series.length)); reprendrePrecedenteSession(g.ei, g.si); return fin('reprendre'); }
    if (r < 0.82) {
      const ei = tirerExo(e => e.series.length);
      if (ei >= 0) { g.ei = ei; g.si = entier(0, s.exercices[ei].series.length - 1); g.technique = choix([null, 'echauffement', 'degressif', 'pyramidal', 'echec']);
        ouvrirMenuTechniqueSession(document.body, g.ei, g.si); choisirTechniqueMenu(g.technique); return fin('technique'); }
    }
    if (r < 0.845) {
      const ei = tirerExo(e => e.series.length);
      if (ei >= 0) {
        g.ei = ei; g.si = entier(0, s.exercices[ei].series.length - 1);
        const q = alea();
        if (q < 0.6) { g.valeur = choix([0, 1, 2, 3, 4, 6, null]); choisirRirSerie(g.ei, g.si, g.valeur); return fin('rir'); }
        if (q < 0.8) { ouvrirRirSerie(g.ei, g.si); return fin('ouvrirRir'); }
        fermerRirSerie(); return fin('fermerRir');
      }
    }
    if (r < 0.87) {
      const ei = tirerExo(e => e.series.some(x => x.technique === 'degressif'));
      if (ei >= 0) {
        g.ei = ei; g.si = s.exercices[ei].series.findIndex(x => x.technique === 'degressif');
        const paliers = s.exercices[ei].series[g.si].paliers || [];
        const q = alea();
        if (q < 0.4 || !paliers.length) { ajouterPalierSession(g.ei, g.si); return fin('ajouterPalier'); }
        g.pi = entier(0, paliers.length - 1);
        if (q < 0.7) { g.champ = choix(['poids', 'reps']); g.valeur = choix(['', '30', '6', '22.5']); modifierPalierSession(g.ei, g.si, g.pi, g.champ, g.valeur); return fin('modifierPalier'); }
        if (q < 0.85) { retirerPalierSession(g.ei, g.si, g.pi); return fin('retirerPalier'); }
        basculerPaliersSession(g.ei, g.si); return fin('basculerPaliers');
      }
    }
    if (r < 0.895) {
      const ei = tirerExo((e, i) => mesureExercice(complet(i)).temps && e.series.length);
      if (ei >= 0) { g.ei = ei; g.si = chance(0.7) ? Math.max(0, s.exercices[ei].series.findIndex(x => !x.fait)) : entier(0, s.exercices[ei].series.length - 1); basculerChronoTenue(g.ei, g.si); return fin('chrono'); }
    }
    if (r < 0.905) { g.ei = tirerExo(); ajouterLestSession(g.ei); return fin('lest'); }
    if (r < 0.92) {
      const cles = Object.keys(reposActifs);
      if (cles.length && chance(0.5)) { const [e, x] = choix(cles).split('_').map(Number); g.ei = e; g.si = x; arreterRepos(e, x); return fin('arreterRepos'); }
      g.ei = tirerExo(); g.delta = choix([15, -15, 15, -15, 300, -300]); ajusterReposExo(g.ei, g.delta); return fin('ajusterRepos');
    }
    if (r < 0.935) {
      const ei = tirerExo(e => suggestionChargeSession(e));
      if (ei >= 0) { g.ei = ei; if (chance(0.7)) { appliquerSuggestionCharge(ei); return fin('appliquerSuggestion'); } ignorerSuggestionCharge(ei); return fin('ignorerSuggestion'); }
    }
    if (r < 0.95) {
      g.ei = tirerExo();
      if (chance(0.5)) { g.texte = choix(['3010', '30x0', '3-0-1-0', '', 'abc', '20X0', '12']); modifierTempoSession(g.ei, g.texte, null); return fin('tempo'); }
      g.texte = choix(['8-12', '10', '12-8', '', 'abc', '5 à 8', '30-60', '0']); modifierPlageSession(g.ei, g.texte, null); return fin('plage');
    }
    if (r < 0.965 && n > 1) { g.ei = entier(0, n - 1); g.delta = choix([-1, 1, -2, 2, 1, -1]); deplacerExerciceSession(g.ei, g.delta); return fin('deplacer'); }
    if (r < 0.972) { return fin('tic'); }
    if (r < 0.977) { abandonnerSeanceMaintenant(); return fin('abandonner'); }
    if (r < 0.982) {
      // Démarrer une autre séance pendant celle-ci : la question, puis la réponse.
      g.reponse = B.reponse = chance(0.5);
      if (musculationProgrammes.length && chance(0.7)) { g.programme = choix(musculationProgrammes).id; await demarrerSeance(g.programme); } else { g.programme = null; await demarrerSeanceLibre(); }
      return fin('demarrerAutre');
    }
    g.reponse = B.reponse = chance(0.6);
    await terminerSeance(); await microtaches();
    if (!musculationSessionActive) g.fin = B.fin();
    return fin('terminer');
  };
  /* La séance rangée : son entrée dans l'historique, le sport du jour, le bilan affiché. */
  B.fin = () => {
    const entree = copie(musculationHistorique[0]);
    const hote = document.createElement('div'); hote.innerHTML = B.bilan || ''; B.bilan = null;
    const libre = !!seanceLibreAProposer; seanceLibreAProposer = null;
    document.querySelectorAll('.modal.show').forEach(x => fermerModal(x.id));
    return { entree, journee: copie(appData[entree.date]), libre, historique: musculationHistorique.length,
      bilan: { titre: texte(hote.querySelector('h4')), geant: texte(hote.querySelector('.bilan-geant b')), unite: texte(hote.querySelector('.bilan-geant span')),
        ecart: texte(hote.querySelector('.bilan-ecart')), hausse: !!hote.querySelector('.bilan-ecart.hausse'),
        tuiles: [...hote.querySelectorAll('.bilan-tuile')].map(t => [texte(t.querySelector('b')), texte(t.querySelector('small')), texte(t.querySelector('span'))]),
        records: [...hote.querySelectorAll('.bilan-records > div')].map(d => [texte(d.querySelector('b')), texte(d.querySelector('em'))]) } };
  };
  /* Les exercices fusionnés de la bibliothèque : l'appli web réécrit les programmes, les séances passées et la séance
     en cours de chaque compte sur l'exercice gardé. */
  B.redirections = graine => {
    B.g = graine;
    const sources = Object.keys(REDIRECTIONS_EXERCICES);
    const id = () => chance(0.45) ? choix(sources) : chance(0.1) ? undefined : choix(POOL);
    const exos = (n, avecNom) => Array.from({ length: n }, () => { const e = { exerciceId: id(), series: [{ poids: 40, reps: 8, fait: true }] }; if (e.exerciceId === undefined) delete e.exerciceId; if (avecNom && chance(0.85)) e.nom = 'Ancien nom'; return e; });
    const m = { programmes: Array.from({ length: entier(0, 3) }, (x, i) => ({ id: 'p' + i, nom: 'Programme ' + i, maj: 10 + i, exercices: exos(entier(0, 4), false) })),
      historique: Array.from({ length: entier(0, 4) }, (x, i) => ({ id: 'h' + i, programmeId: null, programmeNom: 'Séance libre', date: shiftDate(todayStr(), -i - 1), maj: 20 + i, exercices: exos(entier(1, 4), true) })),
      perso: [], reglages: {}, ids: [] };
    B.poser(m);
    if (chance(0.6)) { musculationSessionActive = { programmeId: null, programmeNom: null, debut: Date.now() - 600000, notes: '', exercices: exos(entier(1, 3), true) }; sauvegarderSessionActive(); }
    m.seance = copie(musculationSessionActive);
    appliquerRedirectionsExercices();
    m.apres = { programmes: copie(musculationProgrammes), historique: copie(musculationHistorique), seance: copie(musculationSessionActive) };
    musculationSessionActive = null; sauvegarderSessionActive();
    return m;
  };
  /* ----- Les corrections de la bibliothèque et les exercices des autres comptes -----
     L'administration renomme, retire, fusionne, restaure des exercices ; chaque compte lit ces corrections à sa
     synchronisation complète, ainsi que les exercices créés par les autres comptes. Les deux lectures de l'appli web
     sont jouées telles quelles, face à un faux serveur qui rend les lignes du cas. */
  const origine = { base: copie(EXERCICES_BASE), retires: copie(EXERCICES_RETIRES), redirections: Object.assign({}, REDIRECTIONS_EXERCICES), supprimes: [...EXERCICES_SUPPRIMES] };
  const remettreBibliotheque = () => {
    EXERCICES_BASE.length = 0; copie(origine.base).forEach(e => EXERCICES_BASE.push(e));
    EXERCICES_RETIRES.length = 0; copie(origine.retires).forEach(e => EXERCICES_RETIRES.push(e));
    Object.keys(REDIRECTIONS_EXERCICES).forEach(k => { delete REDIRECTIONS_EXERCICES[k]; });
    Object.assign(REDIRECTIONS_EXERCICES, origine.redirections);
    EXERCICES_SUPPRIMES.clear(); origine.supprimes.forEach(x => EXERCICES_SUPPRIMES.add(x));
    exercicesCommunaute = [];
  };
  B.corrections = async graine => {
    B.g = graine;
    remettreBibliotheque();
    const sources = Object.keys(FUSIONS_BIBLIOTHEQUE), cibles = Object.values(FUSIONS_BIBLIOTHEQUE);
    const connus = origine.base.filter((e, i) => i % 97 === 3).map(e => e.id).concat(POOL.filter(id => origine.base.some(e => e.id === id)).slice(0, 8));
    const retiresDOrigine = origine.retires.filter(e => !FUSIONS_BIBLIOTHEQUE[e.id]).slice(0, 3).map(e => e.id);
    const unId = () => { const r = alea(); return r < 0.42 ? choix(connus) : r < 0.6 ? choix(sources) : r < 0.74 ? choix(cibles) : r < 0.8 ? choix(retiresDOrigine) : r < 0.9 ? choix(PERSO).id : r < 0.96 ? 'autre_1' : 'inconnu-9'; };
    const retouche = k => {
      const r = alea();
      if (r < 0.3) return { nom: choix(['Nouveau nom ', 'Élévation corrigée ', 'nouveau nom ']) + choix([1, 2, 10, 'b', 'a']) };
      if (r < 0.4) return { groupe: choix(ORDRE_GROUPES), secondaires: ORDRE_GROUPES.filter(() => chance(0.15)) };
      if (r < 0.48) return { materiel: choix(ORDRE_MATERIELS) };
      if (r < 0.55) return chance(0.5) ? { temps: true } : { charge: choix([true, false]) };
      if (r < 0.63) return { img: ['https://exemple.fr/corrige-' + k + '.jpg'], ins: ['Première étape.', 'Seconde étape.'] };
      if (r < 0.7) return { faisceaux: { pectoraux: { pec_haut: 2, pec_bas: 1 }, epaules: { delt_ant: 1 } }, nomEn: 'Corrected name' };
      if (r < 0.76) return { video: 'https://exemple.fr/demo.mp4', videoPoster: 'https://exemple.fr/demo.jpg' };
      return {};
    };
    const lignes = [];
    for (let k = 0, n = choix([0, 1, 2, 4, 7, 12]); k < n; k++) {
      const id = unId(), r = alea();
      let donnees;
      if (r < 0.28) donnees = { supprime: true };
      else if (r < 0.5) { let vers = unId(); if (vers === id) vers = choix(connus); donnees = Object.assign({ fusionneVers: vers }, chance(0.2) ? { supprime: true } : {}); }
      else if (r < 0.55) donnees = choix([null, 'abc', 0, 5]);
      else donnees = retouche(k);
      lignes.push({ id, donnees, maj: 1000 + k });
      // Une décision annulée plus tard : l'exercice supprimé est restauré (une ligne plus bas, sans « supprime »).
      if (donnees && donnees.supprime && chance(0.35)) lignes.push({ id, donnees: retouche(k + 100), maj: 2000 + k });
    }
    // Les exercices de tous les comptes : les siens (à ne pas reprendre), ceux des autres, un supprimé, un illisible.
    const moi = 'moi-0000';
    const perso = PERSO.filter(() => chance(0.6));
    const tous = perso.map(e => ({ id: e.id, utilisateur: moi, donnees: copie(e) })).concat([
      { id: 'autre_1', utilisateur: 'u-2', donnees: { id: 'autre_1', nom: 'Tirage des autres', groupe: 'dos', secondaires: ['biceps'], materiel: 'poulie', perso: true, maj: 3 } },
      { id: 'autre_2', utilisateur: 'u-2', donnees: { id: 'autre_2', supprime: true, nom: '(supprimé)', groupe: 'autres', materiel: 'autre', perso: true } },
      { id: 'autre_3', utilisateur: 'u-3', donnees: 'abc' },
      { id: 'autre_4', utilisateur: 'u-3', donnees: { nom: 'Gainage des autres', groupe: 'abdos', materiel: 'poids_corps', perso: true, temps: true, img: ['https://exemple.fr/gainage.jpg'] } },
      { id: PERSO[0].id, utilisateur: 'u-4', donnees: { id: PERSO[0].id, nom: 'Même identifiant chez un autre', groupe: 'dos', materiel: 'barre', perso: true } }
    ].filter(() => chance(0.8)));
    const id = () => chance(0.1) ? undefined : unId();
    const exos = (n, avecNom) => Array.from({ length: n }, () => { const e = { exerciceId: id(), series: [{ poids: 40, reps: 8, fait: true }] }; if (e.exerciceId === undefined) delete e.exerciceId; if (avecNom && chance(0.85)) e.nom = 'Ancien nom'; return e; });
    const m = { programmes: Array.from({ length: entier(0, 3) }, (x, i) => ({ id: 'p' + i, nom: 'Programme ' + i, maj: 10 + i, exercices: exos(entier(0, 4), false) })),
      historique: Array.from({ length: entier(0, 4) }, (x, i) => ({ id: 'h' + i, programmeId: null, programmeNom: 'Séance libre', date: shiftDate(todayStr(), -i - 1), maj: 20 + i, exercices: exos(entier(1, 4), true) })),
      perso, reglages: {}, ids: [], lignes, tous, moi };
    B.poser(m);
    try { localStorage.removeItem(MUSCU_TOMBES_LS); } catch (e) {}
    if (chance(0.5)) { musculationSessionActive = { programmeId: null, programmeNom: null, debut: Date.now() - 600000, notes: '', exercices: exos(entier(1, 3), true) }; sauvegarderSessionActive(); }
    m.seance = copie(musculationSessionActive);
    // Le faux serveur : les deux tables, rendues telles quelles ; ce que l'appli web a demandé est noté.
    const avant = supa, demandes = [];
    supa = { from: table => ({ select: colonnes => { demandes.push([table, colonnes]); return Promise.resolve({ data: copie(table === 'exercices_base_overrides' ? lignes : tous), error: null }); } }) };
    try {
      await chargerBaseOverrides();
      await chargerExercicesCommunaute(moi);
    } finally { supa = avant; }
    const baseAvant = new Map(origine.base.map(e => [e.id, JSON.stringify(e)]));
    const fiche = e => ({ id: e.id, nom: e.nom, nomEn: e.nomEn || '', groupe: e.groupe || '', secondaires: e.secondaires || [], materiel: e.materiel || '',
      charge: e.charge === undefined ? null : e.charge, temps: e.temps === true, img: e.img || [], ins: e.ins || [], faisceaux: e.faisceaux === undefined ? null : e.faisceaux });
    const aVoir = [...new Set(lignes.map(l => l.id).concat(sources.slice(0, 4), cibles.slice(0, 2), tous.map(l => l.id), ['inconnu-9']))];
    // La bibliothèque montrée : les exercices renommés à leur place alphabétique, ceux des autres comptes compris.
    initFiltresPickerSiBesoin();
    pickerMode = 'bibliotheque'; pickerRemplacerIndex = null; pickerOnglet = 'tous';
    document.getElementById('picker-filtre-groupe').value = ''; document.getElementById('picker-filtre-materiel').value = '';
    const cherche = q => { document.getElementById('picker-recherche').value = q; rendrePickerExercices();
      return [...document.querySelectorAll('#picker-liste-exercices .exo-ligne')].map(l => /choisirExercicePicker\(["']([^"']*)["']\)/.exec(l.getAttribute('onclick'))[1]); };
    m.apres = { demandes,
      base: EXERCICES_BASE.length, sortis: origine.base.map(e => e.id).filter(x => !EXERCICES_BASE.some(e => e.id === x)), entres: EXERCICES_BASE.map(e => e.id).filter(x => !baseAvant.has(x)),
      corriges: EXERCICES_BASE.filter(e => baseAvant.get(e.id) !== JSON.stringify(e)).map(fiche),
      retires: EXERCICES_RETIRES.length, redirections: Object.assign({}, REDIRECTIONS_EXERCICES), supprimes: [...EXERCICES_SUPPRIMES].sort(),
      proposes: toutesLesExercices().length, autres: toutesLesExercices().filter(e => !baseAvant.has(e.id) || e.perso).map(e => e.id),
      trouves: aVoir.map(x => { const e = trouverExercice(x); return [x, e ? fiche(e) : null, !!toutesLesExercices().some(y => y.id === x), cibleFusion(x)]; }),
      communaute: copie(exercicesCommunaute), perso: copie(musculationExosPerso), tombes: Object.keys((tombesMuscu().exercices_perso_musculation) || {}).sort(),
      programmes: copie(musculationProgrammes), historique: copie(musculationHistorique), seance: copie(musculationSessionActive),
      choix: [cherche('nouveau nom'), cherche('des autres'), cherche('corrigee')],
      // La fiche de ses exercices et de ceux des autres : qui peut les modifier.
      fiches: tous.map(l => l.id).filter((x, i, t) => t.indexOf(x) === i && trouverExercice(x)).map(x => {
        afficherFicheExerciceBiblio(x, { onglet: 'technique' });
        const racine = document.getElementById('fiche-exercice-container');
        const f = [x, texte(document.getElementById('titre-fiche-exercice')), !!racine.querySelector('button[onclick^="ouvrirEditionExercicePerso"]'), texte(racine.querySelector('.note-explicative'))];
        fermerModal('fiche-exercice-modal'); ficheHisto = null;
        return f;
      }) };
    document.getElementById('picker-recherche').value = '';
    musculationSessionActive = null; sauvegarderSessionActive();
    try { localStorage.removeItem(MUSCU_TOMBES_LS); localStorage.removeItem(MUSCU_BASE_OVERRIDES_KEY); localStorage.removeItem(MUSCU_EXOS_COMMUNAUTE_KEY); } catch (e) {}
    remettreBibliotheque();
    return m;
  };

  /* ----- L'éditeur de programme ----- */
  B.vueEdition = () => {
    const p = programmeEnEdition;
    if (!p) return null;
    renderProgrammeExercicesEnEdition();
    const heros = document.getElementById('programme-heros'), racine = document.getElementById('programme-exercices-container');
    return leger({ surtitre: texte(heros.querySelector('small')), nom: texte(heros.querySelector('b')), groupes: texte(heros.querySelector('p')), puces: [...heros.querySelectorAll('.prog-heros-puces span')].map(texte),
      exercices: p.exercices.map((pe, i) => {
        const bloc = racine.querySelector(`.exo-swipe[data-ei="${i}"]`), sup = bloc.querySelector('.exo-en-programme-technique .filtre-chip');
        const tempo = bloc.querySelector(`#tempo-prog-${i}`), objectif = bloc.querySelector(`#objectif-prog-${i}`), meta = bloc.querySelector('.exo-en-programme-meta'), groupe = meta.querySelector('.exo-groupe');
        return { nom: texte(bloc.querySelector('.exo-en-programme-nom')), groupe: texte(groupe), materiel: groupe ? [...meta.childNodes].filter(n => n.nodeType === 3).map(n => n.textContent).join('').trim() : texte(meta),
          superset: sup ? sup.getAttribute('aria-pressed') === 'true' ? 'oui' : 'non' : null, tempo: tempo ? [tempo.value, texte(bloc.querySelector(`#tempo-resume-${i}`))] : null,
          objectif: [objectif.value, objectif.placeholder], entete: [...bloc.querySelectorAll('.serie-entete span')].map(texte),
          series: [...bloc.querySelectorAll('.serie-ligne')].map(l => [texte(l.querySelector('.serie-num-btn'))].concat([...l.querySelectorAll('input')].map(x => x.getAttribute('value')))),
          lest: !!bloc.querySelector('.btn-ajouter-lest') };
      }) });
  };
  // Comme pour la séance : un exercice (ou sa vue) resté identique est noté par son rang d'avant.
  B.etatEdition = () => {
    const e = { e: copie(programmeEnEdition), dit: B.dit, vue: B.vueEdition() };
    B.vider();
    if (!e.e) { B.precedent = { exos: [], vues: [] }; return e; }
    const exos = e.e.exercices.map(x => JSON.stringify(x)), vues = e.vue.exercices.map(x => JSON.stringify(x));
    e.e.exercices = exos.map((j, i) => { const k = B.precedent.exos.indexOf(j); return k >= 0 ? k : e.e.exercices[i]; });
    e.vue.exercices = vues.map((j, i) => { const k = B.precedent.vues.indexOf(j); return k >= 0 ? k : e.vue.exercices[i]; });
    B.precedent = { exos, vues };
    return e;
  };
  /* Un geste au hasard dans l'onglet des programmes : ouvrir l'éditeur, y travailler, enregistrer, dupliquer, supprimer. */
  B.pasEdition = async () => {
    const g = {};
    const fin = quoi => { g.quoi = quoi; return g; };
    const p = programmeEnEdition;
    const r = alea();
    if (!p) {
      if (musculationProgrammes.length && r < 0.5) { g.id = choix(musculationProgrammes).id; ouvrirEditionProgramme(g.id); return fin('ouvrir'); }
      if (musculationProgrammes.length && r < 0.6) { g.id = choix(musculationProgrammes).id; dupliquerProgramme(g.id); return fin('dupliquer'); }
      if (musculationProgrammes.length && r < 0.68) { g.id = choix(musculationProgrammes).id; g.reponse = B.reponse = chance(0.7); await supprimerProgramme(g.id); return fin('supprimer'); }
      if (musculationHistorique.length && r < 0.76) {
        // Une séance libre qu'on transforme en programme (la proposition qui suit le bilan).
        g.seance = entier(0, musculationHistorique.length - 1); g.reponse = B.reponse = chance(0.8);
        seanceLibreAProposer = musculationHistorique[g.seance]; await fermerBilanSeance(); return fin('depuisSeance');
      }
      ouvrirCreationProgramme(); return fin('creer');
    }
    const n = p.exercices.length;
    const tirer = f => { const l = p.exercices.map((e, i) => i).filter(i => !f || f(p.exercices[i], i)); return l.length ? choix(l) : -1; };
    if (B.annuler && chance(0.4)) { const f = B.annuler; B.annuler = null; f(); return fin('annuler'); }
    if (r < 0.2 || !n) {
      const dispo = B.pool.concat(musculationExosPerso.map(e => e.id)).filter(id => trouverExercice(id));
      g.id = chance(0.04) ? 'inconnu-9' : choix(dispo);
      if (n && chance(0.3)) { g.i = entier(0, n - 1); pickerRemplacerIndex = g.i; remplacerExerciceProgrammeConfirme(g.id); return fin('remplacer'); }
      pickerMode = 'programme'; choisirExercicePicker(g.id); return fin('ajouterExercice');
    }
    if (r < 0.3) { g.texte = choix(['Push', '  Pull  ', '', 'Jambes - Jour B', '   ']); document.getElementById('programme-nom-input').value = g.texte; onSaisieNomProgramme(g.texte); return fin('nom'); }
    if (r < 0.45) {
      const i = tirer(e => e.series.length);
      if (i >= 0) { g.i = i; g.si = entier(0, p.exercices[i].series.length - 1); g.champ = choix(['poids', 'reps']); g.valeur = choix(['', '40', '8', '72.5', '0', '12', '100']); modifierSerieProgramme(g.i, g.si, g.champ, g.valeur); return fin('modifierSerie'); }
    }
    if (r < 0.53) { g.i = tirer(); ajouterSerieProgramme(g.i); return fin('ajouterSerie'); }
    if (r < 0.59) { g.i = tirer(); g.si = entier(0, Math.max(0, p.exercices[g.i].series.length - 1)); retirerSerieProgramme(g.i, g.si); return fin('retirerSerie'); }
    if (r < 0.65) { g.i = tirer(); toggleSupersetProgramme(g.i); return fin('superset'); }
    if (r < 0.70) { g.i = tirer(); retirerExerciceProgramme(g.i); return fin('retirerExercice'); }
    if (r < 0.76 && n > 1) { g.i = entier(0, n - 1); g.delta = choix([-1, 1, -2, 2, 3, -3]); deplacerExerciceProgramme(g.i, g.delta); return fin('deplacer'); }
    if (r < 0.82) {
      const i = tirer(e => e.series.length);
      if (i >= 0) { g.i = i; g.si = entier(0, p.exercices[i].series.length - 1); g.technique = choix([null, 'echauffement', 'degressif', 'pyramidal', 'echec']);
        ouvrirMenuTechniqueProgramme(document.body, g.i, g.si); choisirTechniqueMenu(g.technique); return fin('technique'); }
    }
    if (r < 0.87) {
      g.i = tirer();
      if (chance(0.5)) { g.texte = choix(['3010', '30x0', '', 'abc', '20X0']); modifierTempoProgramme(g.i, g.texte, null); return fin('tempo'); }
      g.texte = choix(['8-12', '10', '12-8', '', 'abc', '30-60']); modifierPlageProgramme(g.i, g.texte, null); return fin('plage');
    }
    if (r < 0.90) { g.i = tirer(); ajouterLestProgramme(g.i); return fin('lest'); }
    if (r < 0.93) { fermerEditionProgramme(); B.annuler = null; return fin('fermer'); }
    validerProgramme(); if (!programmeEnEdition) B.annuler = null; return fin('enregistrer');
  };
  /* Un exercice personnalisé créé ou modifié dans la fenêtre de l'appli web. */
  B.exercicePerso = graine => {
    B.g = graine;
    const c = { avant: PERSO.filter(() => chance(0.5)), nom: choix(['Tirage maison', '  Curl élastique  ', '', '   ', 'Chaise au mur', 'Écarté câble bas']), groupe: choix(ORDRE_GROUPES),
      materiel: choix(ORDRE_MATERIELS), temps: chance(0.3), secondaires: ORDRE_GROUPES.filter(g => ZONES_VOLUME_DEFAUT[g] && chance(0.2)),
      // Le lien de la photo : laissé comme la fenêtre l'a rempli (null), vidé, ou tapé — bon ou non.
      photo: choix([null, null, '', '', 'https://exemple.fr/photo.jpg', '  https://exemple.fr/photo.png  ', 'ftp://exemple.fr/x.png', 'HTTP://EXEMPLE.FR/P.PNG', 'https://exemple.fr/a b.jpg', 'photo.jpg', 'https://', 'http://x']) };
    c.secondaires = c.secondaires.filter(g => g !== c.groupe);
    c.proposes = ORDRE_GROUPES.filter(g => ZONES_VOLUME_DEFAUT[g] && g !== c.groupe);
    musculationExosPerso = copie(c.avant);
    c.modifie = c.avant.length && chance(0.5) ? choix(c.avant).id : null;
    if (c.modifie) ouvrirEditionExercicePerso(c.modifie); else ouvrirCreationExercicePerso();
    document.getElementById('perso-nom').value = c.nom; document.getElementById('perso-groupe').value = c.groupe; document.getElementById('perso-materiel').value = c.materiel;
    document.getElementById('perso-mesure').value = c.temps ? 'temps' : 'reps';
    if (c.photo !== null) document.getElementById('perso-image').value = c.photo;
    c.photoAffichee = document.getElementById('perso-image').value;
    renderChoixSecondaires('perso-secondaires', c.groupe, c.secondaires);
    pickerMode = 'bibliotheque';
    validerExercicePerso();
    c.apres = copie(musculationExosPerso); c.dit = B.dit.alertes; B.vider();
    document.querySelectorAll('.modal.show').forEach(x => fermerModal(x.id));
    musculationExosPerso = [];
    return c;
  };
  B.tombes = () => Object.keys((tombesMuscu().programmes_musculation) || {}).sort();
  B.programmes = () => JSON.stringify(musculationProgrammes);
  return { pool: POOL };
}

/* ----- Écriture de la bibliothèque pour l'app ----- */
function ecrireBibliotheque(b, commit) {
  const ligne = (e, i, liste) => {
    const champs = [e.id, e.nom, e.nomEn, e.groupe, e.secondaires.join(','), e.materiel, (e.charge === true ? 'C' : e.charge === false ? 'c' : '') + (e.temps ? 'T' : ''),
      liste === b.exercices ? String(b.rangs[i]) : ''];
    champs.forEach(c => { if (/[\t\n\r]/.test(c) || c.includes('"""')) throw new Error('caractère interdit dans la fiche ' + e.id); });
    return champs.join('\t');
  };
  const bloc = lignes => '#"""\n' + lignes.join('\n') + '\n"""#';
  const texte = `// Fichier écrit par Tests/generer-seances.js : ne pas le modifier à la main.
// La bibliothèque d'exercices de l'appli web (mon-coach ${commit}), une fois ses doublons fusionnés : ${b.exercices.length} exercices,
// ${b.retires.length} exercices retirés (encore connus pour afficher les séances qui les utilisent) et ${Object.keys(b.redirections).length} fusions.
// Une ligne par exercice, champs séparés par une tabulation : identifiant, nom, nom anglais, groupe, groupes secondaires
// (séparés par des virgules), matériel, indications (C : toujours chargé, c : rien à charger, T : au temps), rang dans
// l'ordre alphabétique de l'appli web.

enum BibliothequeBase {
    static let exercices = ${bloc(b.exercices.map(ligne))}

    static let retires = ${bloc(b.retires.map(ligne))}

    /// Exercice fusionné → exercice gardé, dans l'ordre où l'appli web passe ces fusions en revue.
    static let fusions = ${bloc(Object.keys(b.redirections).map(k => k + '\t' + b.redirections[k]))}

    static let groupes = ${bloc(b.groupes.map(x => x.join('\t')))}

    static let materiels = ${bloc(b.materiels.map(x => x.join('\t') + '\t' + b.increments[x[0]]))}

    /// Les grands classiques, en tête de la bibliothèque quand on ne cherche rien.
    static let phares = ${bloc(b.phares)}
}
`;
  fs.writeFileSync(SWIFT, texte);
}

/* ----- Écriture des photos, des consignes et des repères de force pour l'app ----- */
function ecrireFiches(f, commit) {
  const sur = c => { if (/[\t\n\r]/.test(c) || c.includes('"""')) throw new Error('caractère interdit : ' + c); return c; };
  const bloc = lignes => '#"""\n' + lignes.join('\n') + '\n"""#';
  const photos = f.medias.filter(m => m.img.length), consignes = f.medias.filter(m => m.ins.length);
  const texte = `// Fichier écrit par Tests/generer-seances.js : ne pas le modifier à la main.
// Ce que la fiche d'un exercice montre dans l'appli web (mon-coach ${commit}) : ${photos.length} exercices avec photos, ${consignes.length} avec
// consignes — sans les images des sources que l'app n'affiche pas, ni leurs consignes — et les repères de force.

enum FichesBase {
    /// Photos (départ, arrivée) : identifiant de l'exercice, puis une ou deux adresses, séparés par une tabulation.
    static let photos = ${bloc(photos.map(m => [m.id].concat(m.img).map(sur).join('\t')))}

    /// Consignes : identifiant de l'exercice, puis une étape par champ.
    static let consignes = ${bloc(consignes.map(m => [m.id].concat(m.ins).map(sur).join('\t')))}

    /// D'où viennent les photos : ce que l'adresse contient, puis ce qu'on en dit (libellé, nom, lien, mention).
    static let sources = ${bloc(f.sources.map(x => x.map(sur).join('\t')))}

    /// Repères de force, en multiples du poids du corps : clé, cinq seuils pour un homme, cinq pour une femme.
    static let standards = ${bloc(Object.keys(f.standards).map(k => [k, f.standards[k].h.join(','), f.standards[k].f.join(',')].join('\t')))}

    /// Exercice → repère de force.
    static let standardParExercice = ${bloc(Object.keys(f.standardParExercice).sort().map(k => k + '\t' + f.standardParExercice[k]))}
}
`;
  fs.writeFileSync(SWIFT_FICHES, texte);
}

(async () => {
  const navigateur = await lancerNavigateur();
  const sortie = {};
  let fiches = null;
  let g = 77003;
  const alea = () => { g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; return g / 4294967296; };
  const entier = (a, b) => a + Math.floor(alea() * (b - a + 1));
  try {
    const { page, erreurs } = await ouvrirAppli(navigateur, { horloge: T0 });
    sortie.bibliotheque = await page.evaluate(releverBibliotheque);
    sortie.calculs = await page.evaluate(releverCalculs);
    fiches = await page.evaluate(releverFiches);
    await page.evaluate(() => { allerA('seance'); });
    await page.evaluate(installerBanc);
    // Des comptes au hasard, et ce que l'appli web y lit.
    sortie.comptes = [];
    for (let k = 0; k < NB_COMPTES; k++) {
      await page.clock.setFixedTime(T0 + k * 86400000 * 3);
      sortie.comptes.push(await page.evaluate(graine => { const m = __banc.monde(graine); return Object.assign({}, m, { lectures: __banc.lectures(m) }); }, 5000 + k * 7919));
    }
    sortie.redirections = [];
    for (let k = 0; k < 40; k++) sortie.redirections.push(await page.evaluate(graine => __banc.redirections(graine), 31000 + k * 613));
    // Des séances entières, geste par geste, l'horloge avançant d'un geste à l'autre.
    sortie.scenarios = [];
    for (let k = 0; k < NB_SCENARIOS; k++) {
      let t = T0 + k * 3600000 * 7 + entier(0, 3000) * 1000;
      await page.clock.setFixedTime(t);
      const monde = await page.evaluate(graine => __banc.monde(graine), 900000 + k * 104729);
      const scenario = Object.assign({}, monde, { depart: t, etapes: [] });
      let programmes = await page.evaluate(() => __banc.programmes());
      let seances = 0;
      for (let i = 0, n = entier(18, 70); i < n; i++) {
        const r = alea();
        t += (r < 0.86 ? entier(4, 110) : r < 0.94 ? entier(150, 420) : r < 0.985 ? entier(31 * 60, 95 * 60) : entier(9 * 3600, 30 * 3600)) * 1000;
        await page.clock.setFixedTime(t);
        const etape = await page.evaluate(async () => { const geste = await __banc.pas(); return { geste, etat: __banc.etat(), aujourdHui: todayStr() }; });
        etape.t = t;
        const p = await page.evaluate(() => __banc.programmes());
        if (p !== programmes) { programmes = p; etape.programmes = JSON.parse(p); }
        scenario.etapes.push(etape);
        if (etape.geste.fin) seances++;
        if (seances >= 2) break;
      }
      sortie.scenarios.push(scenario);
    }
    await page.clock.setFixedTime(T0 + 4242);
    sortie.persos = [];
    for (let k = 0; k < 60; k++) sortie.persos.push(await page.evaluate(graine => __banc.exercicePerso(graine), 88000 + k * 331));
    // Des programmes créés, modifiés, dupliqués, supprimés, geste par geste.
    sortie.editions = [];
    for (let k = 0; k < NB_EDITIONS; k++) {
      let t = T0 + k * 3600000 * 5 + entier(0, 3000) * 1000;
      await page.clock.setFixedTime(t);
      const monde = await page.evaluate(graine => { const m = __banc.monde(graine); programmeEnEdition = null; try { localStorage.removeItem(MUSCU_TOMBES_LS); } catch (e) {} return m; }, 700000 + k * 7919);
      const scenario = Object.assign({}, monde, { depart: t, etapes: [] });
      let programmes = await page.evaluate(() => __banc.programmes());
      for (let i = 0, n = entier(15, 45); i < n; i++) {
        t += entier(2, 90) * 1000;
        await page.clock.setFixedTime(t);
        const etape = await page.evaluate(async () => { const geste = await __banc.pasEdition(); return { geste, etat: __banc.etatEdition(), tombes: __banc.tombes() }; });
        etape.t = t;
        const p = await page.evaluate(() => __banc.programmes());
        if (p !== programmes) { programmes = p; etape.programmes = JSON.parse(p); }
        scenario.etapes.push(etape);
      }
      await page.evaluate(() => { programmeEnEdition = null; sauvegarderProgrammeEnEdition(); afficherVueSeance(); });
      sortie.editions.push(scenario);
    }
    // La bibliothèque corrigée par l'administration, les exercices des autres comptes : en dernier (le banc remet la
    // bibliothèque comme elle était après chaque cas).
    await page.clock.setFixedTime(T0 + 777000);
    sortie.corrections = [];
    for (let k = 0; k < NB_CORRECTIONS; k++) sortie.corrections.push(await page.evaluate(graine => __banc.corrections(graine), 430000 + k * 2029));
    if (erreurs.length) throw new Error('erreurs JavaScript dans la page : ' + erreurs.join(' | '));
  } finally { await navigateur.close(); }
  let commit = 'inconnu';
  try { commit = require('child_process').execFileSync('git', ['-C', SOURCE, 'rev-parse', '--short', 'HEAD'], { encoding: 'utf8' }).trim(); } catch (e) {}
  ecrireBibliotheque(sortie.bibliotheque, commit);
  const b = sortie.bibliotheque;
  // Dans les vecteurs : ce qui sert à vérifier la bibliothèque embarquée, pas la bibliothèque une seconde fois.
  sortie.bibliotheque = { phares: b.phares, n: b.exercices.length, retires: b.retires.length, redirections: b.redirections, supprimes: b.supprimes, groupes: b.groupes, materiels: b.materiels, increments: b.increments,
    mesures: b.mesures, techniques: b.techniques, noms: Object.fromEntries(b.exercices.filter((e, i) => i % 9 === 0).map(e => [e.id, e.nom + '|' + e.nomEn + '|' + e.groupe + '|' + e.secondaires.join(',') + '|' + e.materiel])) };
  fs.mkdirSync(SORTIE, { recursive: true });
  fs.writeFileSync(path.join(SORTIE, 'seances.json'), JSON.stringify(Object.assign({ appli_web: commit }, sortie)) + '\n');
  ecrireFiches(fiches, commit);
  // Dans les vecteurs : un exercice sur sept en entier (photos, consignes, provenance), et le compte de tous.
  const medias = fiches.medias;
  fs.writeFileSync(path.join(SORTIE, 'fiches.json'), JSON.stringify(Object.assign({ appli_web: commit }, fiches, {
    medias: { n: medias.length, photos: medias.filter(m => m.img.length).length, consignes: medias.filter(m => m.ins.length).length, etapes: medias.reduce((n, m) => n + m.ins.length, 0),
      exemples: medias.filter((m, i) => i % 7 === 0), provenances: [...new Set(medias.map(m => m.source + '|' + m.lien))].sort() } })) + '\n');
  const c = sortie.calculs;
  console.log(`bibliothèque : ${b.exercices.length} exercices, ${b.retires.length} retirés, ${Object.keys(b.redirections).length} fusions → ${path.relative(process.cwd(), SWIFT)} (${Math.round(fs.statSync(SWIFT).size / 1024)} Ko)`);
  console.log(`calculs : ${c.unRm.length} 1RM, ${c.durees.length} durées, ${c.lectures.length} durées tapées, ${c.plages.length} plages, ${c.tempos.length} tempos, ${c.disques.length} barres, ${c.repos.length} repos, `
    + `${c.series.length} séries, ${c.increments.length} pas de charge`);
  const L = sortie.comptes.map(x => x.lectures);
  console.log(`${sortie.comptes.length} comptes : ${L.reduce((n, l) => n + l.programmes.length, 0)} programmes, ${L.reduce((n, l) => n + l.seances.length, 0)} séances passées `
    + `(${L.reduce((n, l) => n + l.seances.reduce((m, x) => m + x.records.reduce((q, r) => q + r.length, 0), 0), 0)} records), ${L.reduce((n, l) => n + l.suggestions.filter(x => x.rendu).length, 0)} charges proposées, `
    + `${L.reduce((n, l) => n + l.travail.length, 0)} séries jugées (${L.reduce((n, l) => n + l.travail.filter(x => !x.rendu).length, 0)} hors travail)`);
  const E = sortie.scenarios.flatMap(x => x.etapes), par = {};
  E.forEach(e => { par[e.geste.quoi] = (par[e.geste.quoi] || 0) + 1; });
  console.log(`${sortie.scenarios.length} scénarios, ${E.length} gestes : ` + Object.keys(par).sort((a, b) => par[b] - par[a]).map(k => k + ' ' + par[k]).join(', '));
  console.log(`  ${E.filter(e => e.geste.fin).length} séances terminées (${E.filter(e => e.geste.fin && e.geste.fin.bilan.records.length).length} avec record au bilan), ${E.reduce((n, e) => n + e.etat.dit.fetes.length, 0)} records fêtés, `
    + `${E.reduce((n, e) => n + e.etat.dit.questions.length, 0)} questions, ${E.reduce((n, e) => n + e.etat.dit.annulations.length, 0)} retraits annulables, ${E.filter(e => e.geste.quoi === 'annuler').length} annulés, `
    + `${E.reduce((n, e) => n + e.etat.dit.alertes.length, 0)} refus, ${E.filter(e => e.programmes).length} programmes retouchés`);
  const V = E.filter(e => e.etat.vue).flatMap(e => e.etat.vue.exercices.filter(x => typeof x === 'object' && x.series)), VS = V.flatMap(x => x.series);
  console.log(`  à l'écran : ${V.filter(x => x.bandeau && x.bandeau[2]).length} charges proposées, ${V.filter(x => x.bandeau && x.bandeau[1]).length} hauts de plage atteints, ${VS.filter(x => x.suite.record).length} records, `
    + `${VS.filter(x => x.suite.legere).length} séries trop légères, ${VS.filter(x => x.suite.repos).length} repos (${VS.filter(x => x.suite.repos && x.suite.repos[0] === 'Go !').length} finis), ${VS.filter(x => x.suite.rir).length} demandes de RIR, `
    + `${VS.filter(x => x.suite.ouverts).length} paliers dépliés, ${VS.filter(x => x.pave && x.disques).length} barres, ${VS.filter(x => x.pave && x.lest).length} lests proposés, ${VS.filter(x => x.pave && x.chrono && x.chrono !== 'Chronomètre').length} chronos en marche`);
  const ED = sortie.editions.flatMap(x => x.etapes), parEd = {};
  ED.forEach(e => { parEd[e.geste.quoi] = (parEd[e.geste.quoi] || 0) + 1; });
  console.log(`${sortie.editions.length} comptes à l'éditeur de programmes, ${ED.length} gestes : ` + Object.keys(parEd).sort((a, b) => parEd[b] - parEd[a]).map(k => k + ' ' + parEd[k]).join(', '));
  console.log(`  ${ED.filter(e => e.programmes).length} fois les programmes ont changé, ${ED.reduce((n, e) => n + e.etat.dit.alertes.length, 0)} refus, ${ED.reduce((n, e) => n + e.etat.dit.questions.length, 0)} questions`);
  const FI = L.flatMap(l => l.fiches).filter(x => x[1] && typeof x[1] === 'object').map(x => x[1]);
  console.log(`fiches : ${FI.length} dans les comptes (${FI.filter(x => x.historique.length).length} avec des séances, ${FI.filter(x => x.niveau && x.niveau.brut).length} avec un niveau de force, `
    + `${FI.filter(x => x.images.length).length} avec photos, ${FI.filter(x => x.video).length} avec une vidéo dans l'appli web, ${FI.filter(x => x.faisceaux.length).length} avec faisceaux, ${FI.reduce((n, x) => n + Object.values(x.courbes).filter(c => typeof c === 'object').length, 0)} courbes) ; `
    + `${medias.length} exercices illustrés ou expliqués, ${fiches.faisceaux.length + fiches.inventes.length} exercices à faisceaux, ${fiches.niveaux.length} niveaux de force `
    + `→ ${path.relative(process.cwd(), SWIFT_FICHES)} (${Math.round(fs.statSync(SWIFT_FICHES).size / 1024)} Ko), fiches.json (${Math.round(fs.statSync(path.join(SORTIE, 'fiches.json')).size / 1024)} Ko)`);
  const CO = sortie.corrections;
  console.log(`${CO.length} bibliothèques corrigées : ${CO.reduce((n, c) => n + c.lignes.length, 0)} corrections, ${CO.reduce((n, c) => n + c.apres.sortis.length, 0)} exercices sortis, ${CO.reduce((n, c) => n + c.apres.entres.length, 0)} revenus, `
    + `${CO.reduce((n, c) => n + c.apres.corriges.length, 0)} retouchés, ${CO.filter(c => c.apres.tombes.length).length} comptes dont un exercice personnel est retiré, `
    + `${CO.filter(c => JSON.stringify(c.apres.programmes) !== JSON.stringify(c.programmes) || JSON.stringify(c.apres.historique) !== JSON.stringify(c.historique)).length} comptes réécrits, `
    + `${CO.filter(c => c.apres.choix[0].length > 1).length} listes à plusieurs exercices renommés`);
  console.log(`${sortie.redirections.length} comptes aux exercices fusionnés (${sortie.redirections.filter(m => JSON.stringify(m.apres.historique) !== JSON.stringify(m.historique)).length} avec des séances réécrites)`);
  console.log(`(appli web ${commit}) → ${path.relative(process.cwd(), path.join(SORTIE, 'seances.json'))} (${Math.round(fs.statSync(path.join(SORTIE, 'seances.json')).size / 1024)} Ko)`);
})().catch(e => { console.error(e); process.exit(1); });
