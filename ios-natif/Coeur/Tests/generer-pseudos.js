#!/usr/bin/env node
/* Les noms d'utilisateur du cœur Swift, vérifiés contre ceux de l'appli web.
   Un nom se normalise (espaces, minuscules, arobase), doit avoir une forme (3 à 20 caractères : lettres minuscules,
   chiffres, point, tiret bas) et ne doit pas figurer parmi les mots refusés — comparés sans accents, avec les chiffres
   façon leet (0→o, 1→i, 3→e, 4→a, 5→s, 7→t, 8→b, @→a, $→s), sans ponctuation, lettres répétées réduites. Ce script
   donne à l'appli web (dépôt mon-coach) des noms choisis (mots refusés déguisés de toutes les façons, mots innocents
   qui en contiennent un, noms réservés) et d'autres au hasard, et note ce qu'elle en dit : sa forme normalisée, son
   verdict, sa phrase d'erreur.
   Le cœur Swift (Sources/AskesisCoeur/Pseudo.swift) doit dire la même chose (PseudosTests).

   À relancer quand ces règles changent dans l'appli web :
     node ios-natif/Coeur/Tests/generer-pseudos.js <dossier du dépôt mon-coach>
   (le dépôt mon-coach doit avoir ses dépendances : npm ci). */
process.env.TZ = 'UTC';
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const { lancerNavigateur, ouvrirAppli } = require(path.join(SOURCE, 'tests', 'outils.js'));

/* Tout ce qui suit tourne DANS la page de l'appli web. */
async function dansLaPage() {
  let g = 20260101;
  const alea = () => { g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; return g / 4294967296; };
  const entier = (a, b) => a + Math.floor(alea() * (b - a + 1));
  const choix = l => l[entier(0, l.length - 1)];
  const chance = p => alea() < p;
  const mots = [...PSEUDOS_INTERDITS_PARTIEL, ...PSEUDOS_INTERDITS_EXACT];
  const leet = { o: ['0', 'o', 'O'], i: ['1', 'i', '!', 'I'], e: ['3', 'e', 'é', 'è', 'E', 'ê'], a: ['4', 'a', '@', 'à', 'A', 'â'], s: ['5', 's', '$', 'S'], t: ['7', 't'], b: ['8', 'b'], u: ['u', 'ü', 'ù'], c: ['c', 'ç', 'C'] };
  const deguise = mot => [...mot].map(c => {
    let r = (leet[c.toLowerCase()] ? choix(leet[c.toLowerCase()]) : c);
    if (chance(0.15)) r += r;                           // lettre répétée
    if (chance(0.1)) r += choix(['.', '_', '-', ' ', '·']);   // ponctuation au milieu
    return r;
  }).join('');
  const innocents = ['constant', 'computer', 'unique', 'classe', 'bitcoin', 'passion', 'assassin', 'scunthorpe', 'penistone', 'analyse', 'cumberland', 'basket', 'dickens', 'titan', 'compute', 'sextant', 'viole', 'violet',
    'mongolie', 'parachute', 'cocktail', 'rapide', 'retardataire', 'cultiver', 'cul-de-sac', 'conclusion', 'racine', 'systemd', 'teamwork', 'supporter', 'rootbeer', 'administration', 'nazareth', 'bicolore', 'rapport',
    'attardement', 'chiers', 'bitume', 'chatterton', 'zizanie', 'cretinism', 'fuckup', 'kkkk', 'sexy', 'sexe2'];
  const prefixes = ['', '', '', 'x', 'the_', 'mr.', 'big', '__', 'le', 'xX'], suffixes = ['', '', '', '1', '69', '_fit', '.fit', '2024', 'x', '88', '_', '123', 'xX'];
  const brut = [
    ...mots, ...innocents, 'Admin', 'ADMIN', '@admin', '@@moderateur', ' root ', 'Askesis', 'askēsis', 'anqa', 'Anqa_Coach', 'a.d.m.i.n', 'adm1n', 'ad_min', 'a d m i n', 'team.fit', 'support_fit', 'officiel',
    '', ' ', '@', '@@', 'ab', 'abc', 'a'.repeat(20), 'a'.repeat(21), 'abcdefghijklmnopqrst', 'abcdefghijklmnopqrstu', 'jean.dupont', 'jean_dupont', 'jean-dupont', 'Jean Dupont', 'jeandupont ', '\tjean\n', 'élodie', 'zoé42',
    'ça_va', 'ünïcödé', 'noḿ', 'école', '😀😀😀', '日本語の名前', 'ＡＢＣ', 'ａｂｃ', 'İstanbul', 'ǅ', 'tǆ', 'user.name_1', 'u.s.e.r', '___', '...', '_._', '123', '1234567890', '0123456789012345678901', 'nom$', 'n@me', 'n0m', 'nom\n', 'nom nom',
    'ﬁt', 'ß', 'straße', 'ǰ', 'Å', ' abc ', '﻿abc', ' abc', 'abc​', 'àb',
  ];
  for (let k = 0; k < 900; k++) {
    const mot = choix(mots), forme = chance(0.5) ? deguise(mot) : mot;
    brut.push(choix(prefixes) + (chance(0.15) ? choix(innocents) : '') + forme + choix(suffixes));
  }
  for (let k = 0; k < 500; k++) {
    // Des noms au hasard : lettres, chiffres, séparateurs, majuscules, accents, symboles.
    const n = entier(0, 24), alphabet = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-@$ éèàçüñœ';
    brut.push(Array.from({ length: n }, () => alphabet[entier(0, alphabet.length - 1)]).join(''));
  }
  for (let k = 0; k < 300; k++) {
    // Des noms plausibles, faits de mots innocents et de chiffres.
    brut.push(choix(innocents) + choix(['', '.', '_', '']) + choix(innocents) + choix(suffixes));
  }
  const vus = new Set(), sortie = { noms: [] };
  for (const b of brut) {
    if (vus.has(b)) continue;
    vus.add(b);
    const n = normaliserPseudo(b);
    sortie.noms.push({ brut: b, normalise: n, forme: formeNormaliseePseudo(b), interdit: pseudoInterdit(n), erreur: erreurFormatPseudo(n) });
  }
  sortie.longueurs = { partiel: PSEUDOS_INTERDITS_PARTIEL.length, exact: PSEUDOS_INTERDITS_EXACT.length };
  return sortie;
}

(async () => {
  const navigateur = await lancerNavigateur();
  let sortie;
  try {
    const { page, erreurs } = await ouvrirAppli(navigateur, { horloge: Date.UTC(2026, 11, 8, 11, 0) });
    sortie = await page.evaluate(dansLaPage);
    if (erreurs.length) throw new Error('erreurs JavaScript dans la page : ' + erreurs.join(' | '));
  } finally { await navigateur.close(); }
  let commit = 'inconnu';
  try { commit = require('child_process').execFileSync('git', ['-C', SOURCE, 'rev-parse', '--short', 'HEAD'], { encoding: 'utf8' }).trim(); } catch (e) {}
  fs.mkdirSync(SORTIE, { recursive: true });
  fs.writeFileSync(path.join(SORTIE, 'pseudos.json'), JSON.stringify(Object.assign({ appli_web: commit }, sortie)) + '\n');
  const N = sortie.noms;
  console.log(`${N.length} noms : ${N.filter(n => n.interdit).length} refusés comme offensants ou réservés, ${N.filter(n => n.erreur && !n.interdit && n.normalise).length} de mauvaise forme, `
    + `${N.filter(n => !n.erreur).length} acceptés (appli web ${commit}) → ${path.relative(process.cwd(), path.join(SORTIE, 'pseudos.json'))} (${Math.round(fs.statSync(path.join(SORTIE, 'pseudos.json')).size / 1024)} Ko)`);
})().catch(e => { console.error(e); process.exit(1); });
