#!/usr/bin/env node
/* Les vecteurs de vérification du cœur Swift, tirés de l'appli web elle-même.
   L'app iPhone et l'appli web écrivent les mêmes lignes sur le même serveur : leurs règles doivent rendre exactement
   la même chose. Ce script ouvre l'appli web (dépôt mon-coach), appelle ses propres fonctions sur des centaines de
   cas tirés au hasard (graine fixe, donc toujours les mêmes) et écrit ce qu'elles rendent dans
   Tests/AskesisCoeurTests/Vecteurs/. Les tests Swift relisent ces fichiers et comparent.

   Les cas suivent le chemin réel des données : ce qui arrive du serveur ou de l'appareil passe d'abord par
   « assainirJournee » / « assainirProfil » (vérifiées ici sur des valeurs de toutes les formes), et les fusions ne
   reçoivent ensuite que des valeurs assainies — comme dans la synchronisation de l'appli web.

   À relancer quand les règles de l'appli web changent :
     node ios-natif/Coeur/Tests/generer-vecteurs.js <dossier du dépôt mon-coach>
   (le dépôt mon-coach doit avoir ses dépendances : npm ci). */
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const { lancerNavigateur, ouvrirAppli } = require(path.join(SOURCE, 'tests', 'outils.js'));

/* Tout ce qui suit tourne DANS la page de l'appli web. */
function dansLaPage() {
  // Tirage à graine fixe.
  let g = 20261208;
  const alea = () => { g = (g * 1103515245 + 12345) & 0x7fffffff; return g / 0x7fffffff; };
  const entier = (a, b) => a + Math.floor(alea() * (b - a + 1));
  const choix = l => l[entier(0, l.length - 1)];
  const chance = p => alea() < p;
  const copie = v => v === undefined ? undefined : JSON.parse(JSON.stringify(v));
  const NOMS = ['Riz basmati', 'Blanc de poulet', 'Œufs', 'Crème fraîche', 'Pâtes "al dente"', 'Skyr\\nature', 'Pain complet', 'Banane', 'Thé 🍵', 'ﬁlet de bœuf', 'Yaourt 0 %', 'Huile d\'olive'];
  // Ce que « Number(x) » doit lire comme l'appli web : textes, blancs, autres bases, listes, vrai/faux.
  const NOMBRES_TORDUS = ['750', ' 12 ', '\t8\n', '0x10', '0b101', '0o17', '1e3', '.5', '5.', '+7', '-3', '', '   ', 'abc', '12px', '1,5', '1_000', 'Infinity', '-Infinity', ' 9　', '﻿4',
    true, false, null, [], [5], ['6'], [[7]], [1, 2], [null], {}, { a: 1 }, 1e21, -0, 0.1 + 0.2];
  const aliment = () => {
    const a = { name: choix(NOMS), grams: choix([30, 50, 100, 120.5, 150, 200, 250]), kcal: entier(0, 600), p: entier(0, 400) / 10, c: entier(0, 800) / 10, f: entier(0, 300) / 10 };
    if (chance(0.25)) a.unite = choix(['g', 'ml']);
    if (chance(0.2)) a.code = String(entier(3000000000000, 3999999999999));
    if (chance(0.1)) a.portion = { nom: 'tranche', g: 30 };
    return a;
  };
  const sport = () => {
    const w = { type: choix(['musculation', 'course', 'natation', 'cyclisme', 'hiit', 'marche_rapide']), time: entier(10, 120) };
    if (chance(0.4)) w.distance = entier(1, 300) / 10;
    if (chance(0.3)) w.intensite = entier(1, 3);
    if (chance(0.3)) { w.source = 'seance'; w.seriesFaites = entier(1, 30); w.nom = 'Séance ' + entier(1, 9); }
    if (chance(0.15)) w.note = choix(['', 'dur', 'facile "ok"']);
    return w;
  };
  const liste = (f, max) => Array.from({ length: entier(0, max) }, f);
  const journee = () => {
    const j = { meals: {}, workouts: liste(sport, 3) };
    ['breakfast', 'lunch', 'snack', 'dinner'].forEach(m => { if (chance(0.85)) j.meals[m] = liste(aliment, 4); });
    if (chance(0.1)) j.meals.brunch = liste(aliment, 2);          // repas inconnu : gardé tel quel
    if (chance(0.7)) j.weight = choix([null, 61.5, 70, 82.3, '75']);
    if (chance(0.7)) j.steps = choix([0, 4200, 8000, 12345, '9000']);
    if (chance(0.6)) j.goal = choix([null, 'seche', 'maintien', 'masse', 'recomposition']);
    if (chance(0.6)) j.eauMl = chance(0.25) ? choix(NOMBRES_TORDUS) : choix([0, 250, 500, 1250, 2000]);
    if (chance(0.3)) j.note = choix(['', 'jour de repos', 'resto']);
    if (chance(0.2)) j.sommeil = { h: entier(4, 10), q: entier(1, 5) };
    if (chance(0.9)) j.maj = chance(0.1) ? choix(NOMBRES_TORDUS) : choix([1, 5000, 1796715049142, 1796715049142 + entier(-90000, 90000), '1796715000000']);
    if (chance(0.05)) delete j.workouts;
    if (chance(0.05)) j.workouts = null;
    return j;
  };
  // Une journée abîmée, telle qu'un stockage ou un serveur peut la rendre : c'est « assainirJournee » qui la répare.
  const abimer = j => {
    const v = copie(j);
    const coup = entier(0, 9);
    if (coup === 0) v.meals = choix(['pas un objet', null, [], 12, true]);
    else if (coup === 1) v.meals.lunch = choix(['x', null, 3, {}, [null, 'texte', 4, [], aliment()]]);
    else if (coup === 2) v.meals.dinner = [aliment(), null, aliment(), 'intrus', { name: 42, grams: 100 }, { name: null }, { name: ['a', null, 2, ['b']] }, { name: -0 }, { name: 1e21 }, { name: 0.000001 }];
    else if (coup === 3) v.workouts = choix(['x', {}, 5, [sport(), null, 'intrus', [], sport()]]);
    else if (coup === 4) delete v.meals;
    else if (coup === 5) { delete v.meals.breakfast; v.meals.snack = undefined; v.meals.autre = [null, aliment(), 7]; }
    else if (coup === 6) v.meals = { lunch: [{ name: 12.5 }, { name: true }, { name: false }, { name: { n: 1 } }, { name: '' }, { name: [] }, { name: [[]] }, { name: [1.50, 'x'] }] };
    return v;
  };
  // Une variante : ce qu'un appareil a pu faire de la journée (ajouts, retraits, corrections, champs changés).
  const variante = j => {
    const v = copie(j);
    if (!v.meals || typeof v.meals !== 'object' || Array.isArray(v.meals)) v.meals = {};
    const repas = Object.keys(v.meals);
    for (let k = entier(0, 3); k > 0; k--) {
      const m = repas.length && chance(0.8) ? choix(repas) : choix(['breakfast', 'lunch', 'snack', 'dinner']);
      v.meals[m] = Array.isArray(v.meals[m]) ? v.meals[m] : [];
      const action = entier(0, 3);
      if (action === 0) v.meals[m].push(aliment());
      else if (action === 1 && v.meals[m].length) v.meals[m].splice(entier(0, v.meals[m].length - 1), 1);
      else if (action === 2 && v.meals[m].length) { const x = v.meals[m][entier(0, v.meals[m].length - 1)]; if (x && typeof x === 'object') x.grams = entier(10, 400); }
      else if (action === 3 && v.meals[m].length) v.meals[m].push(copie(v.meals[m][0]));   // le même aliment une seconde fois
    }
    if (chance(0.3)) (v.workouts = Array.isArray(v.workouts) ? v.workouts : []).push(sport());
    if (chance(0.2) && Array.isArray(v.workouts) && v.workouts.length) v.workouts.splice(0, 1);
    if (chance(0.3)) v.weight = choix([null, 60, 71.2, 80]);
    if (chance(0.3)) v.steps = entier(0, 20000);
    if (chance(0.3)) v.eauMl = chance(0.2) ? choix(NOMBRES_TORDUS) : choix([0, 250, 750, 1500]);
    if (chance(0.2)) v.goal = choix(['seche', 'masse', null]);
    if (chance(0.15)) delete v.goal;
    if (chance(0.15)) v.note = 'modifiée';
    if (chance(0.5)) v.maj = (Number(v.maj) || 0) + entier(1, 100000);
    return v;
  };
  const bizarre = () => choix([null, [], 'texte', 12, true, false, 0, '', { meals: 'pas un objet' }, { meals: { lunch: 'x' }, workouts: {} }, {}, [{ meals: {} }]]);
  // undefined (argument absent) est noté par l'absence de la clé dans « args ».
  const cas = (args, rendu) => {
    const a = {};
    Object.keys(args).forEach(k => { if (args[k] !== undefined) a[k] = args[k]; });
    return { args: a, attendu: rendu };
  };
  // Une journée comme la synchronisation la reçoit : assainie (parfois abîmée avant), ou absente.
  const assainie = j => { const r = assainirJournee(copie(j)); return r === null ? undefined : r; };
  const trois = () => {
    const depart = journee();
    const base = chance(0.1) ? undefined : assainie(chance(0.15) ? abimer(depart) : depart);
    const local = chance(0.04) ? undefined : assainie(chance(0.1) ? abimer(variante(depart)) : variante(depart));
    const distant = chance(0.04) ? undefined : assainie(chance(0.1) ? abimer(variante(depart)) : variante(depart));
    return { base, local, distant };
  };

  const sortie = {};

  // 1) L'écriture canonique, et « Number(x) ».
  const valeurs = [null, true, false, 0, -0, 1, -1, 1.5, 0.1 + 0.2, 1e21, 1e-7, 123456789012345680000, 5e-324, 1.7976931348623157e308, 61.5, 1796715049142, 4.35, 0.000001234, 1e300, 123456.789e-10,
    '', 'a', 'é', 'guillemet " et \\ barre', 'ligne\nretour\ttab', '\u0001\u001f\u007f\u0080', '😀', 'ﬀ', '  ', [], {}, [1, [2, [3, {}]]],
    { b: 1, a: 2, 'é': 3, Z: 4, '10': 5, '9': 6, '': 7, '😀': 8, 'ﬀ': 9 }, { a: undefined, b: null, c: [undefined, null] }];
  for (let k = 0; k < 60; k++) valeurs.push(journee());
  for (let k = 0; k < 200; k++) valeurs.push(choix([alea() * 1000, alea() / 1000, Math.round(alea() * 1e6) / 100, alea() * 1e18, alea() * 1e-9, -alea() * 50, entier(-1000, 1000) / 8, alea() * 1e25, alea() * 1e-12]));
  sortie.canonique = valeurs.map(v => ({ json: JSON.stringify(v === undefined ? null : v), attendu: canonique(v) }));
  // Number(x) : rendu en texte (« NaN », « Infinity », « -0 » se distinguent), et « Number(x) || 0 » en JSON.
  sortie.nombre = NOMBRES_TORDUS.concat(['1e-7', '1E5', '1e+2', '0X1f', '0B11', '0O7', '-0x10', '+0x10', '0x', '1e', 'e5', '..5', '5..', '- 5', '+-5', 'infinity', '+Infinity', 'NaN', '00012', '-.5e1', '9007199254740993',
    ' \r\n 3.25  ', '\u00855', '５', [' 8 '], [true], [[]], [[], []], ['0x11'], 42, 3.75, -17, '-0', '0.0', '-', '+', '.', 'e', '1e400', '-1e400', '1e-400', '0x1p3', 'inf', 'nan', '1f', '1d', '0x1G', '0b12', '0o8'])
    .map(copie).map(v => { const n = Number(v); return { json: JSON.stringify(v), attendu: Object.is(n, -0) ? '-0' : String(n), ouZero: canonique(n || 0), texte: String(v) }; });

  // 2) Les valeurs mal formées, réparées à l'entrée.
  sortie.assainirJournee = [];
  for (let k = 0; k < 300; k++) {
    const j = chance(0.12) ? bizarre() : (chance(0.7) ? abimer(journee()) : journee());
    const r = assainirJournee(copie(j));
    sortie.assainirJournee.push(cas({ j }, r === null ? null : canonique(r)));
  }
  const profil = () => {
    const p = { height: choix([160, 175, 182]), age: entier(18, 70), gender: choix(['m', 'f']), weight: choix([60, 70, 85.5]) };
    if (chance(0.8)) p.onboarding = '2026-0' + entier(1, 9) + '-01T00:00:00.000Z';
    if (chance(0.6)) p.pasHabituels = choix([3000, 6000, 10000]);
    if (chance(0.6)) p.interets = choix([['nutrition'], ['nutrition', 'muscu'], ['muscu', 'cardio']]);
    if (chance(0.6)) { p.mesures = {}; for (let k = entier(0, 4); k > 0; k--) p.mesures['2026-1' + entier(0, 2) + '-' + String(entier(1, 28)).padStart(2, '0')] = { grasPct: entier(80, 300) / 10, taille: entier(600, 1100) / 10 }; }
    if (chance(0.5)) { p.reglagesExos = {}; for (let k = entier(0, 3); k > 0; k--) p.reglagesExos['e' + entier(1, 40)] = { repos: entier(30, 240), increment: choix([1, 2.5, 5]) }; }
    if (chance(0.4)) p.masques = { 'riz basmati': '2026-11-0' + entier(1, 9) };
    if (chance(0.3)) p.accordIA = '2026-10-01T10:00:00.000Z';
    if (chance(0.3)) p.rappels = [{ h: '08:00', actif: true }, { h: '20:30', actif: false }];
    if (chance(0.3)) p.ajustements = [{ l: '2026-11-0' + entier(1, 9), kcal: entier(-300, 300) }, { l: '2026-12-01', kcal: 50 }];
    if (chance(0.2)) p.resetLe = 0;
    if (chance(0.9)) p.maj = choix([1, 1796715049142, 1796715049142 + entier(-5000, 5000)]);
    return p;
  };
  sortie.assainirProfil = [];
  for (let k = 0; k < 150; k++) {
    const p = chance(0.15) ? bizarre() : profil();
    if (p && typeof p === 'object' && !Array.isArray(p) && chance(0.5)) {
      p.ajustements = choix([null, 'x', {}, 7, [], [null, 'intrus', { l: '2026-11-03', kcal: 10 }, { l: 'hier' }, { kcal: 5 }, { l: 20261103 }, { l: '2026-1-3' }, { l: ['2026-11-04'] }, [], { l: '2026-11-05x' }, { l: ' 2026-11-06' }, { l: null },
        { l: '2026-11-07\n' }, { l: '２０２６-11-08' }, { l: [['2026-11-09']] }, { l: { j: 1 } }, { l: true }]]);
    }
    const r = assainirProfil(copie(p));
    sortie.assainirProfil.push(cas({ p }, r === null ? null : canonique(r)));
  }

  // 3) Les listes (toute valeur est acceptée : ce qui n'est pas une liste vaut une liste vide).
  const listeLibre = () => chance(0.1) ? choix([undefined, null, 'x', {}, 3]) : liste(() => chance(0.1) ? choix([null, 4, 'texte', [1], {}]) : aliment(), 4);
  const varierListe = l => Array.isArray(l) ? variante({ meals: { lunch: l } }).meals.lunch : listeLibre();
  sortie.fusionnerListe = [];
  for (let k = 0; k < 300; k++) {
    const base = listeLibre();
    const l = chance(0.05) ? choix([undefined, null]) : varierListe(base);
    const d = chance(0.05) ? choix([undefined, null]) : varierListe(base);
    sortie.fusionnerListe.push(cas({ base, local: l, distant: d }, canonique(fusionnerListe(copie(base), copie(l), copie(d)))));
  }
  sortie.reunirListes = [];
  for (let k = 0; k < 200; k++) {
    const a = listeLibre();
    const b = chance(0.08) ? choix([undefined, null]) : (chance(0.5) ? varierListe(a) : listeLibre());
    sortie.reunirListes.push(cas({ a, b }, canonique(reunirListes(copie(a), copie(b)))));
  }

  // 4) Les journées (assainies, comme la synchronisation les passe).
  sortie.fusionnerJournee = [];
  for (let k = 0; k < 500; k++) {
    const t = trois();
    sortie.fusionnerJournee.push(cas(t, canonique(fusionnerJournee(copie(t.base), copie(t.local), copie(t.distant)))));
  }
  sortie.fusionnerSansBase = [];
  for (let k = 0; k < 400; k++) {
    const t = trois(), recent = chance(0.5);
    sortie.fusionnerSansBase.push(cas({ local: t.local, distant: t.distant, localPlusRecent: recent }, canonique(fusionnerSansBase(copie(t.local), copie(t.distant), recent))));
  }
  // Cas choisis : l'eau quand un côté porte l'infini (écrit en texte), les versions égales, les zéros.
  [[{ eauMl: 'Infinity' }, { eauMl: '-Infinity' }, {}], [{ eauMl: 500 }, { eauMl: 'Infinity' }, { eauMl: 250 }], [{ eauMl: '-Infinity' }, { eauMl: 250 }, {}], [{ eauMl: 'Infinity' }, { eauMl: 0 }, { eauMl: 'Infinity' }],
    [{ eauMl: 300, maj: 5 }, { eauMl: 200, maj: 5 }, { eauMl: 100 }], [{ eauMl: '-0' }, { eauMl: '-0' }, {}], [{ eauMl: 100 }, { eauMl: 100 }, { eauMl: 500 }], [{ weight: 70, maj: 7 }, { weight: 71, maj: '7' }, { weight: 69 }]]
    .forEach(([l, d, b]) => {
      const local = assainie(l), distant = assainie(d), base = assainie(b);
      sortie.fusionnerJournee.push(cas({ base, local, distant }, canonique(fusionnerJournee(copie(base), copie(local), copie(distant)))));
      [true, false].forEach(r => sortie.fusionnerSansBase.push(cas({ local, distant, localPlusRecent: r }, canonique(fusionnerSansBase(copie(local), copie(distant), r)))));
    });
  sortie.memeJournee = [];
  for (let k = 0; k < 250; k++) {
    const a = assainie(chance(0.2) ? abimer(journee()) : journee());
    let b = chance(0.5) ? copie(a) : assainie(variante(a));
    if (b && chance(0.5)) b.maj = entier(1, 9999999);
    if (b && chance(0.1)) delete b.maj;
    if (chance(0.04)) b = undefined;
    sortie.memeJournee.push(cas({ a, b }, memeJournee(copie(a), copie(b))));
  }

  // 5) Le profil (la base vient du stockage de l'appareil : toute forme ; les deux versions sont des objets).
  const varianteProfil = p => {
    const v = copie(p);
    if (chance(0.4)) v.weight = choix([62, 74, 90]);
    if (chance(0.3)) v.age = entier(18, 70);
    if (chance(0.3)) { v.mesures = v.mesures || {}; v.mesures['2026-12-' + String(entier(1, 28)).padStart(2, '0')] = { grasPct: entier(80, 300) / 10 }; }
    if (chance(0.2) && v.mesures && Object.keys(v.mesures).length) delete v.mesures[Object.keys(v.mesures)[0]];
    if (chance(0.1) && v.mesures && Object.keys(v.mesures).length) v.mesures[Object.keys(v.mesures)[0]] = null;
    if (chance(0.25)) { v.reglagesExos = v.reglagesExos || {}; v.reglagesExos['e' + entier(1, 40)] = { repos: entier(30, 240) }; }
    if (chance(0.2)) v.interets = ['cardio'];
    if (chance(0.15)) delete v.pasHabituels;
    if (chance(0.15)) v.pasHabituels = null;
    if (chance(0.15)) v.nouveau = { a: 1 };
    if (chance(0.1)) v.reglagesExos = choix(['cassé', null, [], 3]);
    if (chance(0.08)) v.mesures = choix(['cassé', null, [], 3]);
    if (chance(0.5)) v.maj = (Number(v.maj) || 0) + entier(1, 5000);
    return v;
  };
  sortie.fusionnerProfil = [];
  for (let k = 0; k < 500; k++) {
    const p = profil();
    const base = chance(0.25) ? choix([undefined, null, [], 'x', 0, true, [p]]) : (chance(0.3) ? varianteProfil(p) : p);
    const local = chance(0.04) ? undefined : varianteProfil(p), distant = chance(0.04) ? undefined : varianteProfil(p);
    const recent = chance(0.5);
    sortie.fusionnerProfil.push(cas({ base, local, distant, localPlusRecent: recent }, canonique(fusionnerProfil(copie(base), copie(local), copie(distant), recent))));
  }
  sortie.memeProfil = [];
  for (let k = 0; k < 200; k++) {
    const a = profil();
    const b = chance(0.5) ? Object.assign(copie(a), chance(0.5) ? { maj: entier(1, 99999) } : {}) : varianteProfil(a);
    if (chance(0.1)) delete b.maj;
    sortie.memeProfil.push(cas({ a, b }, memeProfil(copie(a), copie(b))));
  }
  return sortie;
}

(async () => {
  const navigateur = await lancerNavigateur();
  try {
    const appli = await ouvrirAppli(navigateur, {});
    const sortie = await appli.page.evaluate('(' + dansLaPage.toString() + ')()');
    await appli.ctx.close();
    fs.mkdirSync(SORTIE, { recursive: true });
    let total = 0;
    for (const [nom, cas] of Object.entries(sortie)) {
      fs.writeFileSync(path.join(SORTIE, nom + '.json'), JSON.stringify(cas) + '\n');
      total += cas.length;
      console.log(`${nom} : ${cas.length} cas`);
    }
    const commit = (() => { try { return require('child_process').execFileSync('git', ['-C', SOURCE, 'rev-parse', '--short', 'HEAD'], { encoding: 'utf8' }).trim(); } catch (e) { return 'inconnu'; } })();
    fs.writeFileSync(path.join(SORTIE, 'origine.json'), JSON.stringify({ appli_web: commit, cas: total }) + '\n');
    console.log(`${total} cas écrits dans ${path.relative(process.cwd(), SORTIE)} (appli web ${commit})`);
  } finally { await navigateur.close(); }
})().catch(e => { console.error(e); process.exit(1); });
