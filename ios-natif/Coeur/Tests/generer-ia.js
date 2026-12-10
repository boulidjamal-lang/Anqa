#!/usr/bin/env node
/* L'analyse d'un repas par l'IA, vérifiée contre celle de l'appli web.
   Ce script donne à l'appli web (dépôt mon-coach) :
   - des textes de toutes sortes (JSON propre, entouré de phrases, en blocs de code, tronqué, vide…) : ce que
     `parseJsonObject` en tire ;
   - des estimations de poids de toutes sortes (unités, volume, densité, poids direct, valeurs absentes, en texte,
     hors des limites) : `poidsEstimeIA` ;
   - des descriptions (« 400 g au total », « total de 1,2 kg »…) : `totalAnnonceIA` ;
   - des analyses entières, de la demande envoyée à l'IA (les trois formes de consigne, les aliments habituels, la
     photo) jusqu'à la liste des aliments à valider, puis l'ajout au repas ou la création de la recette : l'IA en ligne
     est remplacée par des réponses toutes faites (une à trois estimations, bonnes ou mauvaises), et la recherche des
     entrées de la base par des listes toutes faites.
   Le cœur Swift (AnalyseRepas.swift) doit rendre exactement la même chose (AnalyseIATests).

   À relancer quand l'analyse change dans l'appli web :
     node ios-natif/Coeur/Tests/generer-ia.js <dossier du dépôt mon-coach>
   (le dépôt mon-coach doit avoir ses dépendances : npm ci). */
process.env.TZ = 'UTC';
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const { lancerNavigateur, ouvrirAppli } = require(path.join(SOURCE, 'tests', 'outils.js'));

/* Tout ce qui suit tourne DANS la page de l'appli web. */
async function dansLaPage() {
  let g = 0x1b873593;
  const alea = () => { g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; return g / 4294967296; };
  for (let i = 0; i < 5; i++) alea();
  const entier = (a, b) => a + Math.floor(alea() * (b - a + 1));
  const choix = l => l[entier(0, l.length - 1)];
  const chance = p => alea() < p;
  const copie = v => v === undefined ? null : JSON.parse(JSON.stringify(v));
  const auj = todayStr();

  // ----- 1. La lecture d'un texte -----
  const OBJET = '{"type": "aliment", "aliments": [{"name": "Pomme", "grams": 150}]}';
  const TEXTES = [
    OBJET, ' ' + OBJET + '\n', 'Voici : ' + OBJET + ' Bon appétit.', '```json\n' + OBJET + '\n```', '```\n' + OBJET + '\n```',
    OBJET.slice(0, 40), '', '   ', 'null', 'true', '12', '"texte"', '[1, 2, 3]', '[{"a": 1}]', '{}', '{"a": {"b": {"c": 1}}}',
    '{"a": 1} puis {"b": 2}', '{"a": 1,}', "{'a': 1}", '{"a": NaN}', '{"a": 1e3, "b": -0, "c": 1.5E-2, "d": 12345678901234567890}',
    '{"a": "x\\u00e9\\n\\"q\\"", "b": "\\ud83d\\ude00"}', '{"a": [1, 2,]}', 'avant {"a": 1', 'a } b { c', '}{', '{"a": "}"}', 'Texte sans accolades',
    '{"type": "recette", "nom": "Gratin", "aliments": [{"name": "Pommes de terre", "grams": 300, "marge": 25}]}',
    '{"a": 1}\n{"b": 2}', '﻿{"a": 1}', '{"a":\t1,\r\n"b":\n2}', '{"a": 1} {', '{ "a" : [ ] , "b" : { } }', '{"a": tru}', '{"a": 01}', '{"a": .5}', '{"a": 1.}',
    '{"a": +1}', '{"a": "ligne\ncoupée"}', '{"a": 1, "a": 2}', '{"é": "ü"}', '{"a": -}', '{"a": 1e}', '{"a": 0.1e+2}', '{"a": -0.0}'
  ];
  const lectures = TEXTES.map(t => ({ texte: t, resultat: copie(parseJsonObject(t)) }));

  // ----- 2. Le poids d'une estimation -----
  const VALEURS = [undefined, null, '', 0, -1, 1, 2, 3, 12.5, 60, 61, 100, 150, 200, 1200, 1201, 2000, 2001, 5000, 5001, '150', ' 80 ', '1,5', 'abc', true, false, 0.05, 0.04, 1.6, 1.61, 0.9, 250, 500, 4999, 8, 33.3];
  const poids = [];
  const estimation = () => {
    const a = {};
    ['unites', 'poids_unite', 'volume_ml', 'densite', 'grams'].forEach(c => { if (chance(0.6)) a[c] = choix(VALEURS); });
    return a;
  };
  for (let i = 0; i < 700; i++) { const a = estimation(); poids.push({ a: copie(a), m: copie(poidsEstimeIA(a)) }); }
  [{ unites: 3, poids_unite: 50 }, { unites: 10, poids_unite: 150 }, { unites: 60, poids_unite: 20 }, { unites: 61, poids_unite: 1, grams: 80 },
    { volume_ml: 240, densite: 0.85 }, { volume_ml: 5001, densite: 1, grams: 90 }, { grams: 120 }, {}, null, { unites: '2', poids_unite: '40' }]
    .forEach(a => poids.push({ a: copie(a), m: copie(poidsEstimeIA(a)) }));

  // ----- 2 bis. Le détail d'un poids, en clair (arrondis à la française) -----
  const calculs = [];
  const decimal = (max, d) => Math.round(alea() * max * Math.pow(10, d)) / Math.pow(10, d);
  for (let i = 0; i < 500; i++) {
    const m = chance(0.5)
      ? { grams: 1, calcul: 'unites', unites: choix([entier(1, 60), decimal(60, 1), decimal(60, 2), decimal(60, 3), 0.5, 1.5, 2.25, 0.05, 59.95]), poidsUnite: choix([entier(1, 2000), decimal(2000, 1), 33.3, 0.5, 1234.5, 1999.99, 1000]) }
      : { grams: 1, calcul: 'volume', volume: choix([entier(1, 5000), decimal(5000, 1), 123.456, 1000, 1234.5, 4999.99]), densite: choix([decimal(1.6, 2), decimal(1.6, 3), decimal(1.6, 4), 0.855, 1.005, 0.85, 1, 0.05, 1.6, 0.125, 0.375]) };
    calculs.push({ m, texte: texteCalculIA(m) });
  }
  calculs.push({ m: { grams: 120, calcul: 'direct' }, texte: texteCalculIA({ grams: 120, calcul: 'direct' }) }, { m: null, texte: texteCalculIA(null) });

  // ----- 2 ter. Open Food Facts, cherché par son nom -----
  const offVecteurs = [];
  {
    const offReel0 = chercherOpenFoodFactsNom;
    const produitOFF = () => {
      const p = {};
      if (chance(0.9)) p.product_name = choix(['Poulet rôti', ' Skyr nature ', 'Yaourt grec', 'Œufs durs', 'Crème fraîche épaisse', 'Pâtes complètes bio', 'Café soluble', 12, '', null]);
      if (chance(0.4)) p.product_name_fr = choix(['Poulet fumé', '  ', 'Skyr', null, 'Boisson "zéro"']);
      if (chance(0.7)) p.brands = choix(['Danone', 'Bonduelle, Auchan', ' Marque Test ,Autre', '', null, ',vide', 5]);
      const n = {};
      if (chance(0.9)) n['energy-kcal_100g'] = choix([120, 95, '95', 352.5, 200, 41, 120, 64, '88', 0, 'abc', null, -5, '0', undefined]);
      if (chance(0.8)) n.proteins_100g = choix([12, '3.5', 0, null, 'x']);
      if (chance(0.8)) n.carbohydrates_100g = choix([20, '4', 0]);
      if (chance(0.8)) n.fat_100g = choix([5, '1.5', 0]);
      if (chance(0.9)) p.nutriments = n; else p.nutriments = choix([null, 'x', 0, []]);
      return p;
    };
    const NOMS_OFF = ['Poulet rôti', 'crème fraîche', "Jus d'orange", 'a&b=c', 'été', 'Pâtes à la bolognaise', ' espace ', '100% pur jus', 'Œufs', 'a+b/c?d#e', 'ñ ü ß'];
    const reponses = () => choix([
      () => ({ products: Array.from({ length: entier(1, 8) }, produitOFF) }), () => ({ products: Array.from({ length: entier(1, 8) }, produitOFF) }), () => ({ products: Array.from({ length: entier(1, 8) }, produitOFF) }), () => ({ products: Array.from({ length: entier(1, 8) }, produitOFF) }), () => ({}), () => ({ products: null }), () => ({ products: 'x' }), () => ({ products: [] }),
      () => ({ products: [produitOFF(), null, produitOFF()] }), () => ({ products: [produitOFF(), 'x', 5, []] }), () => null, () => ({ products: { 0: produitOFF() } })])();
    for (let i = 0; i < 80; i++) {
      const nom = choix(NOMS_OFF), reponse = reponses(), mode = choix(['ok', 'ok', 'ok', 'ok', 'http', 'reseau', 'json']);
      const urls = [];
      window.fetch = async url => {
        urls.push(String(url));
        if (mode === 'reseau') throw new Error('réseau coupé');
        return { ok: mode !== 'http', status: mode === 'http' ? 500 : 200, json: async () => { if (mode === 'json') throw new Error('JSON illisible'); return JSON.parse(JSON.stringify(reponse)); } };
      };
      const resultat = await offReel0(nom);
      offVecteurs.push({ nom, mode, url: urls[0], reponse: copie(reponse), resultat: copie(resultat) });
    }
  }

  // ----- 3. Le total annoncé -----
  const DESCRIPTIONS = [
    '', 'un yaourt et une pomme', '400 g au total', '400g au total', '400 g en tout', '1,2 kg au total', '1.2kg en tout', 'total de 350 g', 'total 350g', 'totale de 500 g',
    'total de 19 g', 'total de 20 g', '5000 g au total', '5001 g au total', '5 kg au total', '6 kg en tout', 'riz et poulet : 450 g au total, sauce comprise',
    '450 g de riz et poulet au total', 'plat de 300 g. Au total 400 g', '2 poires, 300 g au total', '300 gr au total', '0 g au total', '1 000 g au total',
    '100 G AU TOTAL', 'TOTAL DE 2 KG', 'au total 400 g', 'en tout 400 g', '400 g au total ; 500 g en tout', 'repas total de 250,5 g', 'salade, 12 g au total', 'poids total 420 g',
    'sandwich (total 300 g)', 'total 1,5kg', 'total de   200   g', '250 g   au total', '250 g de pâtes cuites, au total', 'environ 250 g au total'
  ];
  // Des espaces insécables (que `\s` accepte), un écart de 17 à 28 caractères avant « au total » (20 au plus), des virgules
  // avant et dans l'écart (seule la première devient un point).
  DESCRIPTIONS.push('400\u00a0g au total', '400\u202fg au total', '400 g\u00a0au total', '400 g\u202fen tout', 'total de\u00a0350\u00a0g', '1\u00a0000 g au total', '1\u202f200 g au total');
  [17, 18, 19, 20, 21, 25, 28].forEach(k => DESCRIPTIONS.push('400 g ' + 'a'.repeat(k) + ' au total'));
  DESCRIPTIONS.push('riz, 400 g de poulet, au total', 'riz, poulet, 400 g au total, merci', '1,2 kg, soit tout au total', 'a, b, c : 300 g au total', '400 g de riz, au total');
  const totaux = DESCRIPTIONS.map(d => ({ desc: d, total: totalAnnonceIA(d) }));

  // ----- 4. Des analyses entières -----
  const NOMS = ['Saumon', 'Riz basmati cuit', 'Pomme', 'Œuf dur', 'Pain complet', 'Poulet grillé', 'Salade verte', 'Pâtes cuites', 'Yaourt nature', 'Huile d\'olive', 'Avocat', 'Brocoli',
    'Thon', 'Surimi', 'Banane', 'Jus d\'orange', 'Fromage blanc', 'Pommes de terre', 'Steak haché', 'Café', 'Tomate cerise', 'Crème fraîche', 'Beurre', 'Chocolat noir', 'Lentilles cuites'];
  const FICHES = {
    'Saumon': [208, 20, 0, 13], 'Riz basmati cuit': [130, 2.7, 28, 0.3], 'Pomme': [52, 0.3, 14, 0.2], 'Œuf dur': [155, 13, 1.1, 11], 'Pain complet': [247, 9, 41, 3.4],
    'Poulet grillé': [165, 31, 0, 3.6], 'Salade verte': [15, 1.4, 2.9, 0.2], 'Pâtes cuites': [158, 5.8, 31, 0.9], 'Yaourt nature': [59, 3.5, 4.7, 3.3], "Huile d'olive": [884, 0, 0, 100],
    'Avocat': [160, 2, 9, 15], 'Brocoli': [34, 2.8, 7, 0.4], 'Thon': [132, 28, 0, 1.3], 'Surimi': [95, 8, 12, 0.5], 'Banane': [89, 1.1, 20, 0.3], "Jus d'orange": [45, 0.7, 10, 0.2],
    'Fromage blanc': [75, 8, 4, 3], 'Pommes de terre': [77, 2, 17, 0.1], 'Steak haché': [250, 26, 0, 15], 'Café': [2, 0.1, 0, 0], 'Tomate cerise': [18, 0.9, 3.9, 0.2],
    'Crème fraîche': [292, 2.4, 2.8, 30], 'Beurre': [717, 0.9, 0.1, 81], 'Chocolat noir': [546, 5, 61, 31], 'Lentilles cuites': [116, 9, 20, 0.4]
  };
  const nombreOuAutre = (v, pAutre) => chance(pAutre) ? choix([null, '', 'abc', '12', ' 7 ', true, -3, 0, 1e9, 'quarante']) : v;
  const alimentIA = nom => {
    const f = FICHES[nom] || [100, 5, 10, 3];
    const a = { name: nom };
    // Le poids : en unités, en volume, ou direct (comme le demande la consigne), parfois un peu de tout.
    const mode = choix(['unites', 'volume', 'direct', 'direct', 'tout', 'rien']);
    if (mode === 'unites' || mode === 'tout') { a.unites = nombreOuAutre(choix([1, 2, 3, 4, 6, 8, 12, 0.5, 70]), 0.05); a.poids_unite = nombreOuAutre(choix([25, 50, 60, 80, 120, 180, 1500, 3000]), 0.05); }
    if (mode === 'volume' || mode === 'tout') { a.volume_ml = nombreOuAutre(choix([100, 150, 240, 330, 500, 1200, 6000]), 0.05); a.densite = nombreOuAutre(choix([0.2, 0.6, 0.85, 1, 1.05, 2]), 0.05); }
    if (mode === 'direct' || mode === 'tout') a.grams = nombreOuAutre(choix([20, 45, 80, 100, 125, 150, 180, 220, 300, 450, 900, 5000, 6000]), 0.06);
    if (chance(0.6)) a.surface_cm2 = choix([null, 120, 300]);
    if (chance(0.6)) a.hauteur_cm = choix([null, 1, 3.5]);
    if (chance(0.85)) a.marge = nombreOuAutre(choix([5, 10, 15, 20, 25, 30, 40, 50, 60, 80, 2, 0]), 0.08);
    const k = 0.9 + alea() * 0.2;
    a.kcal100 = chance(0.06) ? nombreOuAutre(0, 0.5) : Math.round(f[0] * k);
    a.p100 = chance(0.05) ? nombreOuAutre(f[1], 1) : Math.round(f[1] * k * 10) / 10;
    a.c100 = chance(0.05) ? nombreOuAutre(f[2], 1) : Math.round(f[2] * k * 10) / 10;
    a.f100 = chance(0.05) ? nombreOuAutre(f[3], 1) : Math.round(f[3] * k * 10) / 10;
    if (chance(0.08)) { delete a.kcal100; }
    if (chance(0.05)) { a.x = choix([10, 50, 95, -5, 120, '40', null]); a.y = choix([10, 50, 95, -5, 120, '40', null]); }
    return a;
  };
  const reponseIA = () => {
    const n = choix([1, 1, 2, 2, 3, 3, 4, 5, 6, 8, 13, 14]);
    const noms = [];
    for (let i = 0; i < n; i++) noms.push(chance(0.08) && noms.length ? choix(noms) : choix(NOMS));
    // Un nom écrit autrement (casse, accents, mot de plus ou de moins) : la fusion des estimations le reconnaît.
    const ecrit = nom => chance(0.15) ? choix([nom.toUpperCase(), nom.toLowerCase(), nom + ' ', nom.normalize('NFD').replace(/[̀-ͯ]/g, ''), nom + ' cuit', 'du ' + nom.toLowerCase()]) : nom;
    const o = { type: chance(0.3) ? 'recette' : choix(['aliment', 'aliment', 'autre', null]), echelle: chance(0.5) ? 'assiette ~26 cm' : undefined, aliments: noms.map(nom => { const a = alimentIA(nom); a.name = ecrit(nom); if (chance(0.03)) delete a.name; return a; }) };
    if (o.type === 'recette' || chance(0.1)) o.nom = choix(['Gratin dauphinois', 'Bowl de saumon', '  Salade composée  ', '', null, 'Curry de poulet']);
    if (chance(0.04)) delete o.aliments;
    if (chance(0.03)) o.aliments = [];
    if (chance(0.02)) o.aliments = 'rien';
    return o;
  };
  const enveloppe = o => {
    const t = JSON.stringify(o);
    return choix([t, t, t, '```json\n' + t + '\n```', 'Voici mon analyse : ' + t + '\nJ\'espère que ça aide.', t.slice(0, Math.floor(t.length * 0.7)), 'Désolé, je ne peux pas analyser ça.', '']);
  };
  const MEMES_NOMS = n => n;
  // Ce que l'appli propose pour un aliment : des entrées de la base, ou rien.
  const analyses = [];
  const reperes = {};
  // Les aliments déjà mangés (pour « aliments que l'utilisateur mange souvent »).
  const nomsHistorique = ['Riz basmati', 'riz basmati', 'Skyr nature', 'Œufs', 'Pain complet', 'Poulet rôti', 'Banane', ' Yaourt grec ', 'Huile d\'olive', 'Saumon fumé', 'Pâtes complètes', 'Lait demi-écrémé'];
  const jourDe = k => shiftDate(auj, -k);
  const confirmations = [];
  const accorder = () => { userProfile.accordIA = '2026-01-01T00:00:00.000Z'; };
  accorder();
  iaServeur = { pret: true, pro: false, restant: 3 };
  localStorage.setItem('askesis-ia-reglages', JSON.stringify({ moteur: 'gemini', web: false, coach: true }));
  window.confirmer = async m => { confirmations.push(m); return window.__reponseConfirmation !== false; };
  const appelsBase = [];
  window.enregistrerAlimentDansBase = (item, source) => { appelsBase.push({ item: copie(item), source }); };
  window.enregistrerRecettePersoDistant = async () => true;
  window.garderPhotoRepas = async () => {};
  // La recherche des entrées de la base et le choix de l'IA, remplacés par des réponses toutes faites, notées.
  const offReel = chercherOpenFoodFactsNom;
  let recherches = [], choixIA = null;
  const NUTR = nom => FICHES[nom] || [100, 5, 10, 3];
  const nutriments = nom => {
    const f = NUTR(nom), k = 0.9 + alea() * 0.2;
    const n = { 'energy-kcal_100g': Math.round(f[0] * k), 'proteins_100g': Math.round(f[1] * k * 10) / 10, 'carbohydrates_100g': Math.round(f[2] * k * 10) / 10, 'fat_100g': Math.round(f[3] * k * 10) / 10 };
    if (chance(0.15)) { const c = choix(Object.keys(n)); n[c] = choix([n[c] * 3, 0, 950, -2, null, 'abc', String(n[c]), 12.3456]); }
    if (chance(0.2)) n['energy-kcal_100g'] = choix([132.4, 99.5, 250.5, 49.95, 0.4]);
    if (chance(0.04)) delete n[choix(Object.keys(n))];
    if (chance(0.03)) return choix([{}, { 'energy-kcal_100g': 0, 'proteins_100g': 0, 'carbohydrates_100g': 0, 'fat_100g': 0 }]);
    return n;
  };
  const NOMS_RECHERCHE = ['Eau', 'Thé vert', 'The noir', 'Café noir', 'Cafe', 'Tisane menthe', 'Eaux minérales', 'Thés'];
  const variante = nom => choix([() => nom, () => nom, () => nom.toLowerCase(), () => nom + ' cuit', () => 'Autre ' + nom.toLowerCase(), () => nom.split(' ').reverse().join(' '),
    () => nom + 's', () => nom.split(' ')[0] + ' bio', () => choix(NOMS), () => 'Plat de ' + nom.toLowerCase() + ' maison', () => '', () => choix(NOMS_RECHERCHE), () => nom.toUpperCase()])();
  let fabrication = null;
  const fabriquer = nom => {
    // Des entrées toutes différentes, en nombre (huit au plus sont gardées), aux noms de 58 à 80 caractères.
    if (fabrication === 'distincts') {
      const deja = [0, 1, 2].map(k => ({ name: nom + ' habituel ' + k, source: 'historique', nutriments: nutriments(nom) }));
      const suite = Array.from({ length: 12 }, (_, k) => {
        const source = choix(['perso', 'base', 'partage']);
        const e = { name: (nom + ' base ' + k + ' ' + 'lorem ipsum '.repeat(8)).slice(0, 58 + 2 * k), source, nutriments: nutriments(nom), code: '' };
        if (source === 'partage') { e.est_mien = false; e.valide = true; }
        return e;
      });
      const off = Array.from({ length: 4 }, (_, k) => ({ name: nom + ' off ' + k, marque: '', source: 'off', nutriments: nutriments(nom) }));
      return { nom, tous: { deja, suite }, off };
    }
    // Une marque qui reprend le nom cherché : elle compte dans la ressemblance des produits OpenFoodFacts.
    if (fabrication === 'marque') {
      const off = [['Autre produit', ''], ['Divers', ''], ['Spécial', nom], ['Plat', '']].map(([name, marque]) => ({ name, marque, source: 'off', nutriments: nutriments(nom) }));
      return { nom, tous: { deja: [], suite: [] }, off };
    }
    const deja = Array.from({ length: entier(0, 3) }, () => { const n = variante(nom); return { name: n, source: 'historique', nutriments: nutriments(n) }; });
    const suite = Array.from({ length: choix([0, 1, 3, 5, 8, 12]) }, () => {
      const n = variante(nom), source = choix(['perso', 'base', 'base', 'partage', 'partage', 'usda']);
      const e = { name: n, source, nutriments: nutriments(n), code: '' };
      if (source === 'partage') { e.est_mien = chance(0.3); e.valide = chance(0.8); }
      return e;
    });
    const off = chance(0.3) ? null : Array.from({ length: entier(0, 4) }, () => { const n = variante(nom); return { name: n, marque: choix(['', '', 'Danone', 'Bonduelle', 'Marque Test']), source: 'off', nutriments: nutriments(n) }; });
    return { nom, tous: { deja, suite }, off };
  };
  window.rechercherTousAliments = async nom => { const r = fabriquer(nom); recherches.push(copie(r)); return copie(r.tous); };
  window.chercherAlimentsSupabase = async () => ({ aliments: [], probleme: '' });
  window.chercherAlimentsPartages = async () => [];
  window.chercherOpenFoodFactsNom = async nom => { const r = recherches.find(x => x.nom === nom); return r ? copie(r.off) : []; };
  window.demanderChoixIA = async consigne => {
    const nb = (consigne.match(/^Aliment \d+ :/gm) || []).length;
    const compte = k => (consigne.split(new RegExp('^Aliment ' + k + ' :', 'm'))[1] || '').split(/^Aliment \d+ :/m)[0].split('\n').filter(l => /^\s+\d+\) /.test(l)).length;
    const mode = choix(['bon', 'bon', 'bon', 'partiel', 'zero', 'hors', 'texte', 'vide', 'erreur', 'null']);
    let reponse;
    if (mode === 'erreur') { choixIA = { consigne, reponse: '__erreur__' }; throw new Error('IA muette'); }
    if (mode === 'null') reponse = null;
    else if (mode === 'vide') reponse = {};
    else if (mode === 'texte') reponse = { choix: 'x' };
    else {
      const l = [];
      for (let k = 1; k <= nb; k++) {
        if (mode === 'partiel' && chance(0.5)) continue;
        const n = compte(k);
        const entree = mode === 'zero' ? 0 : mode === 'hors' ? choix([n + 1, 99, -1, 'x', null, 1.5]) : choix([0, 1, 1, 2, 3, n, String(1), 2.4, 2.5]);
        l.push({ aliment: chance(0.05) ? String(k) : k, entree });
      }
      reponse = { choix: l };
    }
    choixIA = { consigne, reponse: copie(reponse) };
    return copie(reponse);
  };
  // Des analyses écrites à la main, pour les bords : les noms voisins d'une estimation à l'autre (mots de deux lettres,
  // ressemblance de 40 %, 50 % pile, 60 %), douze aliments au plus, la place sur la photo (0 et 100 compris), l'écart de 5 g
  // au total annoncé.
  const al = (name, grams, extra) => Object.assign({ name, grams, marge: 10, kcal100: 120, p100: 6, c100: 15, f100: 4 }, extra || {});
  const jeu = (...listes) => listes.map(l => JSON.stringify({ type: 'aliment', aliments: l }));
  const DIRIGES = [];
  [false, true].forEach(web => {
    DIRIGES.push({ web, photo: false, desc: 'un repas', textes: jeu([al('Riz au lait', 100)], [al('Pain au lait', 200)], [al('Riz au lait', 120)]) });
    DIRIGES.push({ web, photo: false, desc: 'un repas', textes: jeu([al('Riz basmati cuit', 100)], [al('Riz basmati nature', 140)], [al('Riz basmati cuit', 120)]) });
    DIRIGES.push({ web, photo: false, desc: 'un repas', textes: jeu([al('Riz basmati cuit', 100)], [al('Riz basmati nature bio', 140)], [al('Riz basmati cuit', 120)]) });
    DIRIGES.push({ web, photo: false, desc: 'un repas', textes: jeu([al('Riz basmati cuit', 100), al('Saumon', 150)], [al('RIZ BASMATI nature', 140), al('Saumon grillé', 160), al('Salade', 50)], [al('Saumon', 130), al('riz basmati cuit', 110)]) });
    DIRIGES.push({ web, photo: true, desc: '', textes: jeu(NOMS.slice(0, 14).map((n, k) => al(n, 100 + 10 * k, { x: 5 + k, y: 90 - k }))) });
    DIRIGES.push({ web, photo: true, desc: '', textes: jeu([al('Riz', 100, { x: 100, y: 100 }), al('Poulet', 100, { x: 0, y: 0 }), al('Pomme', 100, { x: 101, y: 50 }), al('Banane', 100, { x: 50.5, y: 100.01 }), al('Thon', 100, { x: '40', y: null })]) });
    [405, 395, 406, 394, 404, 400, 396, 4999, 20].forEach(somme => {
      const lourd = Math.round(somme * 0.6);
      DIRIGES.push({ web, photo: false, desc: '400 g au total', textes: jeu([al('Riz', lourd), al('Poulet', somme - lourd)], [al('Riz', lourd), al('Poulet', somme - lourd)], [al('Riz', lourd), al('Poulet', somme - lourd)]) });
    });
  });
  // Le « + » et le « − » au bord de chaque pas (5, 10, 25 g), une entrée en nombre, une marque proche du nom cherché, plus de
  // 80 aliments habituels.
  DIRIGES.push({ web: false, photo: false, desc: 'un repas', textes: jeu(NOMS.slice(0, 8).map(n => al(n, 100))),
    gestes: [[200, 1], [200, -1], [199, 1], [50, 1], [50, -1], [49, 1], [5, -1], [225, 1]].flatMap(([valeur, pas], i) => [{ i, valeur }, { i, pas }]) });
  DIRIGES.push({ web: true, photo: false, desc: 'un repas', fabrication: 'distincts', textes: jeu([al('Saumon', 150), al('Pomme', 120)]) });
  DIRIGES.push({ web: true, photo: false, desc: 'un repas', fabrication: 'distincts', textes: jeu([al('Riz basmati cuit', 200)], [al('Riz basmati cuit', 180)], [al('Riz basmati cuit', 220)]) });
  DIRIGES.push({ web: true, photo: false, desc: 'un repas', fabrication: 'marque', textes: jeu([al('Yaourt nature', 125), al('Banane', 100)]) });
  DIRIGES.push({ web: false, photo: false, desc: 'un repas', historique: Array.from({ length: 96 }, (_, k) => (k === 7 ? 'ALIMENT numéro 3' : 'Aliment numéro ' + k)), textes: jeu([al('Riz', 100)]) });
  const pris = [];
  for (let i = 0; i < 260 + DIRIGES.length; i++) {
    const dirige = i >= 260 ? DIRIGES[i - 260] : null;
    fabrication = dirige ? dirige.fabrication || null : null;
    // L'état du compte : un historique plus ou moins fourni.
    Object.keys(appData).forEach(k => delete appData[k]);
    const nbJours = choix([0, 0, 1, 3, 8]);
    const noms = nomsHistorique.slice().sort(() => alea() - 0.5);
    for (let j = 0; j < nbJours; j++) {
      const d = getDay(jourDe(j + 1));
      ['breakfast', 'lunch', 'snack', 'dinner'].forEach(m => {
        d.meals[m] = Array.from({ length: entier(0, 4) }, () => ({ name: choix(noms), kcal: 100, p: 5, c: 10, f: 3, grams: choix([50, 100, 150]) }));
      });
    }
    // Un long historique : les 80 premiers noms (distincts) seulement vont à l'IA.
    if (dirige && dirige.historique) {
      const d = getDay(jourDe(1));
      ['breakfast', 'lunch', 'snack', 'dinner'].forEach((m, k) => { d.meals[m] = dirige.historique.filter((_, j) => j % 4 === k).map(n => ({ name: n, kcal: 100, p: 5, c: 10, f: 3, grams: 100 })); });
    }
    invaliderHistorique();
    const web = dirige ? dirige.web : chance(0.6);
    localStorage.setItem('askesis-ia-reglages', JSON.stringify({ moteur: 'gemini', web, coach: true }));
    recherches = []; choixIA = null;
    const desc = dirige ? dirige.desc : chance(0.45) ? '' : choix(['un yaourt et une pomme', 'Sandwich jambon-beurre, une compote', 'riz, poulet et brocoli, 450 g au total', 'Salade césar "maison" avec croûtons', '  une barre protéinée  ', 'pâtes à la bolognaise (total de 1,2 kg)', "j'ai mangé de l'avocat"]);
    const avecPhoto = dirige ? dirige.photo : chance(0.55);
    // La fenêtre : une description, une photo (une image de 4 pixels suffit : la photo réduite est remplacée plus bas).
    document.getElementById('ai-description').value = desc;
    photoIA = avecPhoto ? new File(['x'], 'repas.jpg', { type: 'image/jpeg' }) : null;
    window.photoPourIA = async () => ({ mime_type: 'image/jpeg', data: 'QUJDREVGR0g=' });
    activeMealId = choix(['breakfast', 'lunch', 'snack', 'dinner']);
    const nbTextes = choix([1, 2, 3, 3, 3]);
    const textes = dirige ? dirige.textes.slice() : Array.from({ length: nbTextes }, () => enveloppe(reponseIA()));
    // Parfois une même liste pour les trois : l'écart se joue alors sur les poids.
    if (!dirige && chance(0.3) && nbTextes > 1) {
      const base = reponseIA();
      for (let k = 0; k < nbTextes; k++) {
        const o = JSON.parse(JSON.stringify(base));
        (Array.isArray(o.aliments) ? o.aliments : []).forEach(a => { if (typeof a.grams === 'number') a.grams = Math.round(a.grams * (0.8 + alea() * 0.5)); if (typeof a.marge === 'number' && chance(0.5)) a.marge += entier(-5, 10); });
        textes[k] = enveloppe(o);
      }
    }
    let envoye = null;
    window.analyseIAEnLigne = async (parts, contexte) => { envoye = { parts: copie(parts), contexte: copie(contexte) }; return textes; };
    document.getElementById('error-display').classList.add('hidden');
    document.getElementById('error-display').textContent = '';
    detectedBufferGemini = [];
    await analyserRepasGemini();
    const erreur = document.getElementById('error-display').classList.contains('hidden') ? '' : document.getElementById('error-display').textContent;
    const liste = copie(detectedBufferGemini);
    const sortie = { web, desc, photo: avecPhoto, repas: activeMealId, jour: currentDate, historique: Object.keys(appData).length ? copie(Object.fromEntries(Object.entries(appData).map(([k, v]) => [k, { meals: v.meals }]))) : {},
      textes, envoye, type: typeDetectionGemini, nom: nomRecetteGemini, liste, erreur, recherches: copie(recherches), choix: copie(choixIA) };
    // Puis l'ajout (parfois la quantité d'un aliment réglée avant, ou un aliment retiré).
    if (liste.length) {
      const reglages = [];
      for (const g of (dirige && dirige.gestes) || []) {
        if (!detectedBufferGemini[g.i]) continue;
        if ('valeur' in g) { reglerQuantiteIA(g.i, g.valeur); reglages.push({ i: g.i, valeur: g.valeur }); }
        else { pasQuantiteIA(g.i, g.pas); reglages.push({ i: g.i, pas: g.pas }); }
      }
      for (let k = 0; k < (dirige ? 0 : entier(0, 4)); k++) {
        const j = entier(0, liste.length - 1);
        if (!detectedBufferGemini[j]) continue;
        const t = alea();
        if (t < 0.35) { const v = choix([0, 25, 80, 120, 333, 1500, 3000, '95', 'abc', -4, 12.5, '7,5', '', null]); reglerQuantiteIA(j, v); reglages.push({ i: j, valeur: v }); }
        else if (t < 0.6) { const sens = choix([1, -1]); pasQuantiteIA(j, sens); reglages.push({ i: j, pas: sens }); }
        else if (t < 0.85 && web) { const k = choix([-1, 0, 1, 2, 5, 9]); choisirPropositionIA(j, k); reglages.push({ i: j, proposition: k }); }
        else if (web) {
          const nom = choix(['Pomme', ' Riz basmati ', 'Fromage', 'Œuf', '']);
          document.getElementById('ia-ajout-nom').value = nom;
          await ajouterAlimentIA();
          reglages.push({ ajout: nom, message: document.getElementById('ia-ajout-msg').textContent });
        }
      }
      const retire = !dirige && chance(0.2) ? entier(0, detectedBufferGemini.length - 1) : -1;
      if (retire >= 0 && detectedBufferGemini[retire]) retirerAlimentIA(retire); else sortie.retire = -1;
      if (retire >= 0) sortie.retire = retire;
      sortie.reglages = reglages;
      sortie.avant = copie(detectedBufferGemini);
      sortie.recherchesApres = copie(recherches);
      const day = getDay(currentDate);
      ['breakfast', 'lunch', 'snack', 'dinner'].forEach(m => { day.meals[m] = []; });
      recettesPerso = [];
      appelsBase.length = 0; confirmations.length = 0;
      window.__reponseConfirmation = chance(0.6);
      sortie.confirmation = window.__reponseConfirmation;
      if (typeDetectionGemini === 'recette') document.getElementById('ai-recette-nom').value = chance(0.3) ? '' : choix(['Mon gratin', '  Bowl du soir ']);
      sortie.nomSaisi = document.getElementById('ai-recette-nom').value;
      const loguees = [];
      window.loguerPortionRecettePerso = (id, repas) => { loguees.push({ id, repas }); };
      await confirmerDetectionGemini();
      await new Promise(ok => setTimeout(ok, 30));
      sortie.apres = {
        repas: copie(day.meals[sortie.repas]), recettes: copie(recettesPerso), partages: copie(appelsBase), questions: copie(confirmations), loguees: copie(loguees),
        autres: ['breakfast', 'lunch', 'snack', 'dinner'].filter(m => m !== sortie.repas).reduce((n, m) => n + day.meals[m].length, 0)
      };
      delete window.loguerPortionRecettePerso;
    }
    pris.push(sortie);
    // Une fenêtre propre pour la suivante.
    fermerModal('ai-modal');
  }
  return { lectures, poids, calculs, off: offVecteurs, totaux, consigne: PROMPT_JSON_ALIMENTS, analyses: pris };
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
  const fichier = path.join(SORTIE, 'ia.json');
  fs.writeFileSync(fichier, JSON.stringify(Object.assign({ appli_web: commit }, sortie)) + '\n');
  const a = sortie.analyses;
  console.log(`${sortie.lectures.length} lectures, ${sortie.poids.length} poids, ${sortie.totaux.length} totaux annoncés, ${a.length} analyses (`
    + `${a.filter(x => x.liste.length).length} avec des aliments, ${a.filter(x => x.erreur).length} en erreur, ${a.filter(x => x.type === 'recette').length} recettes) `
    + `(appli web ${commit}) → ${path.relative(process.cwd(), fichier)} (${Math.round(fs.statSync(fichier).size / 1024)} Ko)`);
})().catch(e => { console.error(e); process.exit(1); });
