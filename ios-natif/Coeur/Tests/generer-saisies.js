#!/usr/bin/env node
/* Les saisies du cœur Swift, vérifiées contre celles de l'appli web.
   Noter un aliment à la main (quantité en grammes ou en millilitres, valeurs pour 100 g, détails facultatifs), puis le
   retirer : l'appli web (dépôt mon-coach) le fait dans sa propre fenêtre « Ajouter à la main », et ce script note
   l'aliment qu'elle range dans le repas, l'eau qu'elle compte pour une boisson, et ce qui reste après le retrait.
   Aussi : la fiche d'un aliment noté (quantité, unité, copie), l'eau bue, la pesée et les pas du jour (la carte « Eau »
   et la feuille de saisie rapide), la lecture d'un nombre tapé (« 82,5 », « 1 000 »), les nombres écrits à la
   française, la densité des liquides, ce qui compte comme alcool, et les messages d'erreur de connexion.
   Le cœur Swift (Sources/AskesisCoeur/Repas.swift, Messages.swift) doit rendre la même chose (SaisiesTests).

   À relancer quand ces règles changent dans l'appli web :
     node ios-natif/Coeur/Tests/generer-saisies.js <dossier du dépôt mon-coach>
   (le dépôt mon-coach doit avoir ses dépendances : npm ci). */
process.env.TZ = 'UTC';
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const { lancerNavigateur, ouvrirAppli } = require(path.join(SOURCE, 'tests', 'outils.js'));

/* Tout ce qui suit tourne DANS la page de l'appli web. */
async function dansLaPage() {
  let g = 424242;
  const alea = () => { g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; return g / 4294967296; };
  const entier = (a, b) => a + Math.floor(alea() * (b - a + 1));
  const choix = l => l[entier(0, l.length - 1)];
  const chance = p => alea() < p;
  const copie = v => v === undefined ? null : JSON.parse(JSON.stringify(v));
  const sortie = { nombres: [], densites: [], alcools: [], manuels: [], messages: [] };

  // La lecture d'un nombre tapé dans un champ (nombreChamp).
  const champ = document.createElement('input');
  champ.type = 'text'; champ.id = 'essai-nombre';
  document.body.appendChild(champ);
  ['150', '82,5', '82.5', ' 1 000 ', '1 000,5', '1 250', '0', '', '   ', '-3', '+7', 'abc', '12g', '1,5,2', '1e3', '0x10', '.5', '5.', ',5', '1 2 3', 'Infinity', '٣', '１２', '\t40\n', '3,', '--2', '1.2.3']
    .forEach(t => { champ.value = t; sortie.nombres.push({ texte: t, rendu: nombreChamp('essai-nombre') }); });
  champ.remove();

  const NOMS = ['Riz basmati', "Huile d'olive", 'Lait demi-écrémé', "Jus d'orange", 'Bière blonde', 'Bière sans alcool', 'Vin rouge', 'Miel', "Sirop d'érable", 'Crème fraîche épaisse', 'Eau',
    'Soda zéro', 'Whisky', 'Whiskey', 'Yaourt à boire', 'Rosé', 'Café', 'Smoothie', 'Kéfir', 'Cidre 0,0 %', 'Bière 0.0%', 'Panaché', 'Thé glacé', 'Vinaigre', 'Crème liquide 30 %', 'Mélasse', 'Caramel liquide',
    'Boisson lactée', 'Nectar de pêche', 'Cola', 'Limonade', 'Vodka', 'Rhum', 'Gin', 'Ginger ale', 'Tequila', 'Pastis', 'Cognac', 'Liqueur de cassis', 'Champagne', 'Porto', 'Apéritif', 'Kir', 'Kiri', 'Mojito',
    'Raisin', 'Vinaigrette', 'Poisson pané', 'ROSÉ', 'Les vins', 'Bières', 'Gingembre', 'Coca-Cola', 'Lait de coco', 'Laitue', 'Jus', 'Verjus', 'Sauce soja', 'Calvados', 'Martini', 'Spritz', 'Sangria', 'Cocktail'];
  NOMS.concat(['', null, 42]).forEach(n => { sortie.densites.push({ nom: n, rendu: densiteLiquide(n) }); sortie.alcools.push({ nom: n, rendu: estAlcool(n) }); });

  // Noter à la main, puis retirer : la fenêtre de l'appli elle-même.
  const poser = (id, v) => { const el = document.getElementById(id); el.value = v; delete el.dataset.brut; };
  const jour = currentDate;
  for (let i = 0; i < 160; i++) {
    const cas = { nom: chance(0.04) ? choix(['', '   ']) : (chance(0.2) ? '  ' : '') + choix(NOMS) + (chance(0.2) ? ' ' : ''), unite: chance(0.4) ? 'ml' : 'g',
      quantite: choix(['150', '82.5', '250', '33', '1000', '0.5', '500', '120', '0', '-20', '']), kcal100: choix(['352', '89.5', '0', '12.25', '', '900', '41']),
      p100: choix(['7.2', '0', '', '21', '3.4']), c100: choix(['78', '0', '', '4.8', '55.5']), f100: choix(['0.9', '0', '', '100', '12.5']),
      fib100: choix(['', '', '2.4', '0']), suc100: choix(['', '', '5.5', '0']), sel100: choix(['', '', '0.03', '1.2']), ags100: choix(['', '', '0.4', '14']),
      repas: choix(['breakfast', 'lunch', 'snack', 'dinner']), eauAvant: choix([null, 0, 250, 1500, '500']),
      // Le code-barres du produit choisi dans la recherche ou scanné : il suit l'aliment noté.
      code: choix(['', '', '', '3017620422003', '12345678']) };
    // Une journée neuve, avec l'eau déjà bue.
    appData[jour] = { weight: null, goal: null, steps: 0, workouts: [], meals: { breakfast: [], lunch: [], snack: [], dinner: [] } };
    if (cas.eauAvant !== null) appData[jour].eauMl = cas.eauAvant;
    poser('man-name', cas.nom); poser('man-grams', cas.quantite); poser('man-kcal100', cas.kcal100); poser('man-p100', cas.p100); poser('man-c100', cas.c100); poser('man-f100', cas.f100);
    poser('man-fib100', cas.fib100); poser('man-suc100', cas.suc100); poser('man-sel100', cas.sel100); poser('man-ags100', cas.ags100);
    uniteCourante = cas.unite; activeMealId = cas.repas; codeCourant = cas.code; sourceCourante = ''; nomSourceCourant = ''; manConversionCuit = null;
    await validerAjoutManuel();
    const apres = copie(appData[jour]);
    const note = (apres.meals[cas.repas] || [])[0];
    cas.rendu = { aliment: note === undefined ? null : note, journee: apres };
    if (note !== undefined) {
      supprimerAliment(cas.repas, 0);
      cas.rendu.retire = copie(appData[jour]);
    }
    sortie.manuels.push(cas);
    document.querySelectorAll('.modal.show').forEach(m => fermerModal(m.id));
  }

  // Modifier la quantité d'un aliment noté, changer son unité, le dupliquer : la fiche de l'appli elle-même.
  sortie.quantites = [];
  const dixieme = x => Math.round(x * 10) / 10;
  // Une quantité hors de l'ordinaire pose une question (« Garder » / « Annuler ») : le script la note, et y répond.
  const tic = () => new Promise(r => setTimeout(r, 0));
  let posee = null, reponse = true;
  const confirmerDuBanc = confirmer;
  confirmer = (texte, opts) => { posee = { texte: String(texte), boutons: [(opts && opts.ok) || 'Confirmer', (opts && opts.annuler) || 'Annuler'] }; return Promise.resolve(reponse); };
  for (let i = 0; i < 220; i++) {
    const nom = choix(NOMS.slice(0, 40)), q0 = choix([100, 150, 82.5, 250, 330, 33.33, 500, '120', 0, null, -5]);
    const g = Number(q0) > 0 ? Number(q0) : 100;
    const item = { name: chance(0.03) ? '' : nom, grams: q0, kcal: chance(0.04) ? choix(['120', null, 'abc']) : dixieme(g * (0.3 + alea() * 4)), p: dixieme(g * alea() * 0.3), c: dixieme(g * alea() * 0.7), f: chance(0.05) ? null : dixieme(g * alea() * 0.3) };
    if (chance(0.5)) item.unite = choix(['g', 'ml', 'ml']);
    if (item.unite === 'ml' && !estAlcool(item.name) && chance(0.8)) item.eauMl = Math.round(g);
    if (chance(0.45)) { item.fib = dixieme(alea() * 9); item.suc = choix([dixieme(alea() * 30), '', null, '4.5']); item.sel = Math.round(alea() * 200) / 100; item.ags = chance(0.15) ? undefined : dixieme(alea() * 12); }
    if (chance(0.12)) item.cuit = Math.round(g * 2.6);
    if (chance(0.25)) item.code = '3017620422003';
    const autres = Array.from({ length: entier(0, 2) }, (x, k) => ({ name: 'Autre ' + k, grams: 50, kcal: 80, p: 2, c: 10, f: 3 }));
    const rang = entier(0, autres.length), liste = autres.slice(0, rang).concat([JSON.parse(JSON.stringify(item))], autres.slice(rang));
    appData[jour] = { weight: null, goal: null, steps: 0, workouts: [], meals: { breakfast: [], lunch: liste, snack: [], dinner: [] } };
    const eauAvant = choix([null, 0, 250, 1500, '500', 100]);
    if (eauAvant !== null) appData[jour].eauMl = eauAvant;
    // Les changements d'unité (aucun, un, ou un aller-retour), puis la quantité tapée.
    const bascules = choix([[], [], ['ml'], ['g'], ['ml', 'g'], ['g', 'ml'], ['ml', 'g', 'ml']]), saisie = choix([200, 82.5, 1, 5000, 6000, 1600, 333.3, 0, '', -4, g, 1500, 3000, 3200]);
    const cas = { depart: copie(appData[jour]), repas: 'lunch', rang, bascules, saisie };
    posee = null; reponse = chance(0.45);
    ouvrirPoidsAliment({ dataset: { meal: 'lunch', index: String(rang) } });
    cas.ouverte = { champ: document.getElementById('macros-popup-poids').value, unite: poidsEdition.unite, nom: document.getElementById('macros-popup-nom').textContent };
    bascules.forEach(u => choisirUnitePoids(u));
    document.getElementById('macros-popup-poids').value = saisie;
    recalculerApercuPoids();
    cas.apercu = ['macros-popup-kcal', 'macros-popup-p', 'macros-popup-c', 'macros-popup-f'].map(id => document.getElementById(id).textContent);
    cas.unite = poidsEdition.unite;
    validerPoidsAliment();
    cas.rendu = copie(appData[jour]);
    await tic();
    if (posee) {
      cas.question = posee.texte; cas.boutons = posee.boutons; cas.garde = reponse;
      if (!reponse) cas.annule = copie(appData[jour]);
    }
    poidsEdition = null;
    document.querySelectorAll('.modal.show').forEach(m => fermerModal(m.id));
    if (chance(0.5)) { dupliquerAliment('lunch', rang); cas.duplique = copie(appData[jour]); }
    sortie.quantites.push(cas);
  }
  confirmer = confirmerDuBanc;

  // Les nombres écrits à la française (nombreFr) et les litres de la jauge d'eau (texteLitres).
  sortie.nombresFr = [];
  [0, 0.04, 0.05, 0.25, 0.35, 0.949, 0.95, 1, 1.005, 2.5, 3.45, 6.25, 6.35, 9.95, 9.99, 10.05, 74.1, 74.15, 74.25, 74.35, 74.449, 99.95, 999.95, 1000, 1234.5, 12345.678, 59999.5, 100000, 1234567.891,
    3.0000000001, 0.1 + 0.2, 1 / 3, 2 / 3, 4.1000000000000085, 123456789.25, 0.5, 1.5, 0.45, 0.445, 8.345, 1.15, 2.675, 70, 300.1, 29.9, 6.1, 6.05, 12.345, 0.001, 0.0004, 4.35, 4.45, 3.9499999999999993]
    .forEach(v => [null, 0, 1, 2].forEach(dec => sortie.nombresFr.push({ v, dec, rendu: nombreFr(v, dec === null ? undefined : dec) })));
  sortie.litres = [0, 4, 5, 14, 15, 250, 330, 1250, 1254, 1255, 1994, 1995, 2000, 2500, 5996, 12345, 100000, 333.3].map(ml => ({ ml, rendu: texteLitres(ml) }));

  // La jauge des pas : sa phrase et sa zone (renderJaugePas).
  sortie.jaugesPas = [0, 1, 0.4, 2499.6, 4999, 4999.5, 5000, 7499, 7499.5, 7500, 9999, 10000, 12000, 25000, '8000', null, -5].map(v => {
    renderJaugePas(v);
    const z = document.getElementById('jauge-pas');
    return { v, phrase: z.querySelector('.jauge-pas-tete span').textContent, zone: z.querySelector('.jauge-pas-tete b').textContent };
  });

  // L'eau bue, la pesée et les pas du jour : la carte « Eau » de l'appli (+250 ml, +500 ml, +1 L, −) et sa feuille
  // de saisie rapide (« − », « + », un nombre tapé, « Enregistrer »), sur des comptes au hasard.
  sortie.rapides = [];
  const auj = todayStr(), gardes = { appData, userProfile, currentDate };
  let dit = null;
  const informerDuBanc = informer;
  confirmer = (texte, opts) => { dit = { texte: String(texte), boutons: [(opts && opts.ok) || 'Confirmer', (opts && opts.annuler) || 'Annuler'] }; return Promise.resolve(reponse); };
  informer = texte => { dit = { texte: String(texte) }; return Promise.resolve(true); };
  const feuilleR = document.getElementById('feuille-saisie-rapide'), champR = document.getElementById('saisie-rapide-champ');
  // Le jour affiché est posé directement (currentDate), sans faire tourner la roulette des jours : on ne rend donc
  // jamais la main à la page (ni minuteur ni défilement, qui ramèneraient l'appli au jour de la roulette) — seules les
  // suites des questions passent.
  const suites = async () => { for (let k = 0; k < 6; k++) await Promise.resolve(); };
  const TAPES = { poids: [74.3, 80, 29.9, 30, 300, 300.1, 0, '', 66.6, 77.2, 71.05, 250, 12, 68.35], pas: [0, 8000, 60000, 60001, 100000, 100001, 12345.6, '', 250000, 7499.5], eau: [0, 200, 2000, 2001, 330.4, 4500, '', 750, 0.4],
    poidsVise: [70, 55.5, 49.9, 29.9, 30, 300, 300.1, 0, '', 61.25, 250, 12, 68.35, 56, 57.9, 47, 66.5, 0] };
  // Les valeurs tout juste à la limite (300 kg, 3 kg d'écart avec la veille à 77 kg, 60 000 pas, 2 l, 6 l pile), sur un
  // compte simple ; puis les comptes au hasard.
  const BORNES = [{ mode: 'poids', tape: 300 }, { mode: 'poids', tape: 300.1 }, { mode: 'poids', tape: 30 }, { mode: 'poids', tape: 29.9 }, { mode: 'poids', tape: 80 }, { mode: 'poids', tape: 80.1 },
    { mode: 'poids', tape: 74 }, { mode: 'poids', tape: 73.9 }, { mode: 'poids', tape: 0 }, { mode: 'pas', tape: 60000 }, { mode: 'pas', tape: 60001 }, { mode: 'pas', tape: 100000 }, { mode: 'pas', tape: 100001 },
    // Le poids visé : les mêmes bornes que la pesée, et l'IMC de 18,5 tout juste (74 kg pour 2 m).
    { mode: 'poidsVise', tape: 300 }, { mode: 'poidsVise', tape: 300.1 }, { mode: 'poidsVise', tape: 30, taille: 120 }, { mode: 'poidsVise', tape: 29.9 }, { mode: 'poidsVise', tape: 0, vise: 68 },
    { mode: 'poidsVise', tape: 74, taille: 200 }, { mode: 'poidsVise', tape: 73.9, taille: 200 }, { mode: 'poidsVise', tape: 45, taille: 100 }, { mode: 'poidsVise', tape: 45, taille: null },
    { mode: 'eau', tape: 2000, eau: 4000 }, { mode: 'eau', tape: 2000, eau: 4001 }, { mode: 'eau', tape: 2001, eau: 0 }, { mode: 'eau', tape: 1000, eau: 5000 }, { mode: 'eau', tape: 1000, eau: 5001 },
    { boutons: [1000], eau: 5000 }, { boutons: [1000, 250], eau: 5000 }, { boutons: [500, 500, -250, 250], eau: 5500 }, { boutons: [1000], eau: 6000 }, { boutons: [250], eau: 5750 }, { boutons: [250, 250], eau: 5750 }];
  for (let i = 0; i < 420 + BORNES.length; i++) {
    const borne = BORNES[i];
    const profil = { height: choix([160, 175, 190]), age: choix([19, 29, 30, 42, 54, 55, 64, 65, 80, '33', null]), gender: choix(['m', 'f', 'f']), weight: choix([70, 58.4, 91, '66', null, 0]) };
    if (chance(0.3)) profil.mesures = chance(0.5) ? { [auj]: { tour: 80, poids: 71 } } : { [shiftDate(auj, -3)]: { poids: 70, grasse: 18 } };
    if (chance(0.25)) profil.poidsVise = choix([68, 72.5, 0, null, '65', 81.3]);
    if (borne && borne.taille !== undefined) profil.height = borne.taille;
    if (borne && borne.vise !== undefined) profil.poidsVise = borne.vise;
    const journees = {};
    for (let k = entier(0, 4); k > 0; k--) journees[shiftDate(auj, -choix([1, 1, 2, 3, 7, 13, 14, 15, 30, 200]))] = { weight: choix([70, 74.1, 68.35, 80.25, 77, null, 0, '72.5']), steps: choix([0, 4000]) };
    if (borne) { Object.keys(journees).forEach(d => { delete journees[d]; }); journees[shiftDate(auj, -1)] = { weight: 77, steps: 0 }; }
    const affiche = borne || chance(0.7) ? auj : shiftDate(auj, -entier(1, 3));
    const j = Object.assign({}, journees[affiche]);
    const eau = choix([undefined, 0, 250, 1500, 3050, 5800, 6000, 6100, '500', -100]);
    if (eau !== undefined) j.eauMl = eau;
    j.steps = choix([0, 0, 3500, 8200, 12000, '9000', null]);
    if (chance(0.4)) j.workouts = choix([[{ type: 'muscu', time: 45 }], [{ type: 'course', time: '30' }, { type: 'velo', time: 60 }], [{ type: 'muscu' }]]);
    if (chance(0.3)) j.weight = choix([73.4, 69, '75']);
    if (borne) { delete j.weight; delete j.eauMl; if (borne.eau !== undefined) j.eauMl = borne.eau; }
    journees[affiche] = j;
    if (affiche !== auj && chance(0.5)) journees[auj] = { weight: choix([null, 72.2, 0]), steps: 0 };
    appData = assainirJournees(copie(journees));
    userProfile = assainirProfil(copie(profil)) || { height: 175, age: 25, gender: 'm', weight: 70 };
    currentDate = affiche;
    const etat = () => { const bu = Math.max(0, Number((appData[currentDate] || {}).eauMl) || 0), q = quotaEauSuggere(currentDate); return { quota: q, litres: [texteLitres(bu), texteLitres(q)], atteint: bu >= q }; };
    const cas = { aujourdHui: auj, jour: affiche, journees: copie(appData), profil: copie(userProfile), avant: etat() };
    dit = null; reponse = chance(0.6);
    if (borne ? !!borne.boutons : chance(0.35)) {
      cas.boutons = [];
      for (let k = borne ? borne.boutons.length : entier(1, 7); k > 0; k--) {
        const g = borne ? borne.boutons[borne.boutons.length - k] : choix([250, 500, 1000, 1000, -250]);
        dit = null;
        if (g > 0) ajouterEau(g); else retirerEau();
        await suites();
        cas.boutons.push({ geste: g, eau: appData[currentDate].eauMl, dit });
      }
    } else {
      const mode = borne ? borne.mode : choix(['poids', 'poids', 'pas', 'eau', 'eau', 'poidsVise', 'poidsVise']);
      ouvrirSaisieRapide(mode);
      const sr = { mode, ouverte: { titre: document.getElementById('saisie-rapide-titre').textContent, unite: document.getElementById('saisie-rapide-unite').textContent,
        note: document.getElementById('saisie-rapide-note').textContent, champ: champR.value }, gestes: [] };
      for (let k = borne ? 1 : entier(0, 4); k > 0; k--) {
        const q = borne ? 'tape' : choix(['+', '+', '-', 'tape', 'tape']);
        if (q === '+') document.getElementById('saisie-rapide-plus').click();
        else if (q === '-') document.getElementById('saisie-rapide-moins').click();
        else champR.value = borne ? borne.tape : choix(TAPES[mode]);
        sr.gestes.push({ quoi: q, champ: champR.value });
      }
      dit = null;
      validerSaisieRapide();
      await suites();
      sr.dit = dit; sr.garde = reponse; sr.fermee = !feuilleR.classList.contains('show');
      cas.saisie = sr;
      fermerFeuilles();
    }
    if (currentDate !== affiche) throw new Error("le jour affiché a changé en route : " + currentDate + ' au lieu de ' + affiche);
    cas.rendu = { journees: copie(appData), profil: copie(userProfile) };
    cas.apres = etat();
    sortie.rapides.push(cas);
  }
  confirmer = confirmerDuBanc; informer = informerDuBanc;

  // La fenêtre « Mesures » : le poids, la composition du corps et les mensurations d'un jour — ouverte sur le jour
  // affiché, quelques champs changés, vidés ou mis à zéro, puis enregistrée.
  sortie.mesures = [];
  const CHAMPS_MESURES = { poids: 'mes-poids', grassePct: 'mes-grasse-pct', muscleKg: 'mes-muscle-kg', osKg: 'mes-os-kg', eauPct: 'mes-eau-pct', tailleCm: 'mes-taille-cm', hanchesCm: 'mes-hanches-cm',
    poitrineCm: 'mes-poitrine-cm', brasCm: 'mes-bras-cm', cuisseCm: 'mes-cuisse-cm' };
  const lireMesures = () => Object.fromEntries(Object.keys(CHAMPS_MESURES).map(k => [k, document.getElementById(CHAMPS_MESURES[k]).value]));
  for (let i = 0; i < 180; i++) {
    const affiche = chance(0.6) ? auj : shiftDate(auj, -entier(1, 5));
    const profil = { height: 175, age: 30, gender: choix(['m', 'f']), weight: 70 };
    if (chance(0.75)) {
      profil.mesures = {};
      [affiche, shiftDate(affiche, -7)].forEach(d => {
        if (!chance(0.65)) return;
        const m = {};
        if (chance(0.7)) m.poids = choix([71.2, 80, null, '69.5', 0]);
        if (chance(0.7)) m.grassePct = choix([18.4, 22, null, '19.5', 0]);
        if (chance(0.5)) m.muscleKg = choix([31.5, 28]);
        if (chance(0.3)) m.osKg = 3.2;
        if (chance(0.4)) m.eauPct = choix([55.5, 60]);
        if (chance(0.5)) m.tailleCm = choix([82, 91.5, '80']);
        if (chance(0.3)) m.hanchesCm = 98;
        if (chance(0.3)) m.brasCm = 35.5;
        // Une clé venue d'ailleurs : elle ne survit pas à l'enregistrement (les mesures du jour sont remplacées).
        if (chance(0.2)) m.tour = 80;
        profil.mesures[d] = m;
      });
      if (chance(0.08)) profil.mesures = null;
    }
    const journees = {};
    if (chance(0.7)) journees[affiche] = { weight: choix([null, 72.4, '71', 0, 68.35]), steps: choix([0, 4000]) };
    if (chance(0.3)) journees[shiftDate(affiche, -1)] = { weight: 73, steps: 0 };
    appData = assainirJournees(copie(journees));
    userProfile = assainirProfil(copie(profil)) || { height: 175, age: 25, gender: 'm', weight: 70 };
    currentDate = affiche;
    const cas = { aujourdHui: auj, jour: affiche, journees: copie(appData), profil: copie(userProfile) };
    ouvrirMesuresModal();
    cas.ouverte = { titre: document.getElementById('titre-mesures').textContent.replace(/\s+/g, ' ').trim(), champs: lireMesures(), journees: copie(appData) };
    Object.keys(CHAMPS_MESURES).forEach(k => { if (chance(0.45)) document.getElementById(CHAMPS_MESURES[k]).value = choix(['', '', '72.4', '18.5', '0', '-2', '33', '81.5', '3.1', '56']); });
    cas.tape = lireMesures();
    enregistrerMesures();
    if (document.getElementById('mesures-modal').classList.contains('show')) throw new Error('la fenêtre des mesures est restée ouverte');
    cas.rendu = { journees: copie(appData), profil: copie(userProfile) };
    sortie.mesures.push(cas);
  }

  // Le profil : l'objectif (il vaut à partir d'aujourd'hui), l'ajustement d'après la balance, le sexe, l'âge et la
  // taille — les champs et les fonctions de l'appli elle-même.
  sortie.profils = [];
  const champP = id => document.getElementById(id);
  for (let i = 0; i < 180; i++) {
    const profil = { height: choix([160, 175, '182', null]), age: choix([19, 42, '33', null]), gender: choix(['m', 'f']), weight: choix([70, 58.4]) };
    if (chance(0.3)) profil.ajustementBalance = false;
    const journees = {};
    if (chance(0.6)) journees[shiftDate(auj, -entier(1, 40))] = { goal: choix(['seche', 'masse', 'maintien', 'recomposition', null]), steps: 0 };
    if (chance(0.5)) journees[auj] = { goal: choix([null, 'seche', 'masse']), steps: 3000 };
    appData = assainirJournees(copie(journees));
    userProfile = assainirProfil(copie(profil)) || { height: 175, age: 25, gender: 'm', weight: 70 };
    currentDate = auj;
    remplirInfosPersonnelles();
    const lus = () => ({ objectif: dernierObjectifConnu(auj), champs: [champP('base-gender').value, champP('base-age').value, champP('base-height').value], balance: ajustementActif() });
    const cas = { aujourdHui: auj, journees: copie(appData), profil: copie(userProfile), avant: lus(), gestes: [] };
    for (let k = entier(1, 4); k > 0; k--) {
      const g = { quoi: choix(['objectif', 'balance', 'corps', 'corps']) };
      if (g.quoi === 'objectif') { g.valeur = choix(['maintien', 'recomposition', 'seche', 'masse']); champP('objectif-select').value = g.valeur; changerObjectif(); }
      else if (g.quoi === 'balance') { g.valeur = chance(0.5); basculerAjustementBalance(g.valeur); }
      else {
        g.sexe = choix(['m', 'f']);
        champP('base-gender').value = g.sexe;
        champP('base-age').value = choix([25, 9, 10, 110, 111, '', 33.5, 0, -4, 61]);
        champP('base-height').value = choix([175, 99, 100, 250, 251, '', 168.5, 0, 181]);
        // Ce que les champs gardent de ce qui est tapé.
        g.age = champP('base-age').value; g.taille = champP('base-height').value;
        sauvegarderParametresGlobaux();
      }
      await suites();
      Object.assign(g, lus(), { journees: copie(appData), profil: copie(userProfile) });
      cas.gestes.push(g);
    }
    sortie.profils.push(cas);
  }
  appData = gardes.appData; userProfile = gardes.userProfile; currentDate = gardes.currentDate;
  remplirInfosPersonnelles();

  // Ce que le serveur de connexion répond, dit en français (messageAuth).
  [{ code: 'invalid_credentials', message: 'Invalid login credentials' }, { code: '', message: 'Invalid login credentials' }, { code: 'email_not_confirmed', message: 'Email not confirmed' },
    { code: 'user_already_exists', message: 'User already registered' }, { code: 'email_exists', message: 'x' }, { code: '', message: 'Password should be at least 6 characters.' },
    { code: 'weak_password', message: 'Password is too weak' }, { code: 'same_password', message: 'New password should be different from the old password.' },
    { code: 'email_address_invalid', message: 'Email address "a@b" is invalid' }, { code: 'validation_failed', message: 'Unable to validate email address: invalid format' },
    { code: 'over_email_send_rate_limit', message: 'For security purposes, you can only request this after 43 seconds.' }, { code: 'over_email_send_rate_limit', message: 'email rate limit exceeded' },
    { code: 'over_request_rate_limit', message: 'Request rate limit reached' }, { code: '', message: 'boom', status: 429 }, { code: 'otp_expired', message: 'Email link is invalid or has expired' },
    { code: 'session_not_found', message: 'Auth session missing!' }, { code: 'signup_disabled', message: 'Signups not allowed for this instance' }, { code: 'user_banned', message: 'User is banned' },
    { code: 'unexpected_failure', message: 'Database error saving new user' }, { code: '', message: '' }, { code: 'refresh_token_not_found', message: 'Invalid Refresh Token: Refresh Token Not Found' },
    { code: '', message: 'Failed to fetch' }, { code: '', message: 'pas de réponse du serveur (réseau lent ou coupé). Réessaie dans un instant.' }, { code: '', message: 'Load failed' }]
    .forEach(e => sortie.messages.push({ code: e.code, message: e.message, statut: e.status || 0, rendu: messageAuth(e) }));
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
  fs.writeFileSync(path.join(SORTIE, 'saisies.json'), JSON.stringify(Object.assign({ appli_web: commit }, sortie)) + '\n');
  const notes = sortie.manuels.filter(c => c.rendu.aliment);
  console.log(`${sortie.quantites.length} quantités modifiées (${sortie.quantites.filter(c => c.bascules.length).length} avec changement d'unité, ${sortie.quantites.filter(c => c.duplique).length} dupliquées, `
    + `${sortie.quantites.filter(c => c.question).length} questions dont ${sortie.quantites.filter(c => c.annule).length} annulées)`);
  const gp = sortie.profils.flatMap(c => c.gestes);
  console.log(`${sortie.profils.length} profils : ${gp.filter(g => g.quoi === 'objectif').length} objectifs choisis, ${gp.filter(g => g.quoi === 'balance').length} réglages de l'ajustement, ${gp.filter(g => g.quoi === 'corps').length} saisies du sexe, de l'âge et de la taille`);
  const sr = sortie.rapides.filter(c => c.saisie);
  console.log(`${sortie.mesures.length} fenêtres de mesures : ${sortie.mesures.filter(c => c.tape.poids !== '').length} avec un poids, ${sortie.mesures.filter(c => Object.keys(c.tape).some(k => /Cm$/.test(k) && c.tape[k] !== '')).length} avec des mensurations`);
  console.log(`${sortie.rapides.length} comptes pour l'eau, la pesée et les pas : ${sortie.rapides.length - sr.length} aux boutons de la carte Eau, ${sr.filter(c => c.saisie.mode === 'poids').length} pesées, `
    + `${sr.filter(c => c.saisie.mode === 'pas').length} saisies de pas, ${sr.filter(c => c.saisie.mode === 'eau').length} quantités d'eau, ${sr.filter(c => c.saisie.mode === 'poidsVise').length} poids visés ; ${sr.filter(c => c.saisie.dit && c.saisie.dit.boutons).length} questions, `
    + `${sr.filter(c => c.saisie.dit && !c.saisie.dit.boutons).length} refus, ${sortie.rapides.filter(c => c.boutons && c.boutons.some(b => b.dit)).length} messages des 6 L ; ${sortie.nombresFr.length} nombres à la française`);
  console.log(`${sortie.manuels.length} saisies à la main (${notes.length} notées, dont ${notes.filter(c => c.rendu.aliment.eauMl).length} boissons comptées en eau), ${sortie.nombres.length} nombres, ${sortie.densites.length} noms, `
    + `${sortie.messages.length} messages (appli web ${commit}) → ${path.relative(process.cwd(), path.join(SORTIE, 'saisies.json'))} (${Math.round(fs.statSync(path.join(SORTIE, 'saisies.json')).size / 1024)} Ko)`);
})().catch(e => { console.error(e); process.exit(1); });
