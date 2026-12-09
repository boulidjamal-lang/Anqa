#!/usr/bin/env node
/* Les recettes du cœur Swift, vérifiées contre celles de l'appli web.
   Ce script donne à l'appli web (dépôt mon-coach) :
   - des recettes personnelles de toutes sortes (portions entières, décimales, absentes, ingrédients en texte ou vides,
     valeurs manquantes) : leurs valeurs par portion (`totauxRecettePerso`), l'aliment qu'on note en en mangeant ½, 1,
     2, 4 portions (`loguerPortionRecettePerso`), puis le poids d'un ingrédient changé après coup
     (`modifierPoidsIngredientAliment`) ;
   - la fiche d'une recette (Askēsis ou personnelle) à chaque nombre de portions : valeurs, note, bouton ;
   - la bibliothèque d'Askēsis (1 723 recettes) sous toutes ses coutures : catégorie, recherche, affinages, reste de la
     journée, tri — ce que la liste montre, dans l'ordre.
   Le cœur Swift (Recettes.swift, RecettesBibliotheque.swift) doit rendre exactement la même chose (RecettesTests).

   À relancer quand les recettes changent dans l'appli web :
     node ios-natif/Coeur/Tests/generer-recettes.js <dossier du dépôt mon-coach>
   (le dépôt mon-coach doit avoir ses dépendances : npm ci). */
process.env.TZ = 'UTC';
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const { lancerNavigateur, ouvrirAppli } = require(path.join(SOURCE, 'tests', 'outils.js'));

/* Tout ce qui suit tourne DANS la page de l'appli web. */
async function dansLaPage() {
  let g = 0x2545f491;
  const alea = () => { g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; return g / 4294967296; };
  for (let i = 0; i < 5; i++) alea();
  const entier = (a, b) => a + Math.floor(alea() * (b - a + 1));
  const choix = l => l[entier(0, l.length - 1)];
  const chance = p => alea() < p;
  const copie = v => v === undefined ? null : JSON.parse(JSON.stringify(v));
  await chargerRecettesAskesis();
  const askesis = recettesAskesis();

  // ----- Les recettes personnelles -----
  const NOMS = ['Riz basmati', 'Poulet rôti', 'Œufs', 'Crème fraîche', 'Huile d\'olive', 'Flocons d\'avoine', 'Banane', 'Skyr', 'Pâtes complètes', 'Tomate'];
  const nombreOuAutre = (v, pAutre) => chance(pAutre) ? choix([null, '', 'abc', '12', ' 7 ', true, -3]) : v;
  const ingredient = () => {
    const ing = { nom: choix(NOMS) };
    if (chance(0.95)) ing.grammes = nombreOuAutre(choix([20, 50, 80, 100, 120, 150, 200, 250, 33.3, 0]), 0.1);
    if (chance(0.95)) ing.kcal100 = nombreOuAutre(choix([0, 30, 89, 130, 352, 884, 143.5]), 0.05);
    if (chance(0.95)) ing.p100 = nombreOuAutre(choix([0, 1.1, 2.7, 7.2, 12.6, 31]), 0.05);
    if (chance(0.95)) ing.c100 = nombreOuAutre(choix([0, 0.7, 4.8, 20, 28, 78]), 0.05);
    if (chance(0.95)) ing.f100 = nombreOuAutre(choix([0, 0.3, 0.9, 3.6, 9.9, 30, 100]), 0.05);
    return ing;
  };
  const recettePerso = k => {
    const r = { id: 'perso-' + k, nom: choix(['Bowl maison', 'Porridge protéiné', 'Poulet riz', 'Gratin', 'Salade composée']) + ' ' + k };
    if (chance(0.95)) r.portions = choix([1, 1, 2, 2, 3, 4, 6, 2.5, 0, -1, '2', 'abc', null, 0.5]);
    r.ingredients = chance(0.06) ? [] : Array.from({ length: entier(1, 6) }, ingredient);
    if (chance(0.1)) delete r.ingredients;
    if (chance(0.15)) r.estime = true;
    if (chance(0.3)) r.lignes = r.ingredients ? r.ingredients.map(i => `${i.grammes} g de ${i.nom}`) : [];
    if (chance(0.2)) r.etapes = ['Mélanger.', 'Cuire dix minutes.'];
    return r;
  };
  const NB = [undefined, 0.5, 1, 1.5, 2, 3, 3.5, 4, 0, -1, 'abc', null, '2'];
  const perso = [];
  const jourCourant = currentDate;
  for (let k = 1; k <= 90; k++) {
    const r = recettePerso(k);
    recettesPerso = [copie(r)];
    const t = totauxRecettePerso(recettesPerso[0]);
    const portions = [];
    for (const nb of NB) {
      const day = getDay(jourCourant);
      day.meals.lunch = [];
      loguerPortionRecettePerso(r.id, 'lunch', nb);
      portions.push({ nb: nb === undefined ? '__absent__' : nb, item: copie(day.meals.lunch[0]) });
    }
    // Le poids d'un ingrédient changé après coup, sur la portion « 1 ».
    const editions = [];
    const day = getDay(jourCourant);
    day.meals.lunch = [];
    loguerPortionRecettePerso(r.id, 'lunch', 1);
    const n = day.meals.lunch[0] && day.meals.lunch[0].ingredients ? day.meals.lunch[0].ingredients.length : 0;
    for (let e = 0; e < 8 && n; e++) {
      const j = entier(-1, n);   // -1 et n : un ingrédient qui n'existe pas
      const valeur = choix([0, 50, 75, '75', 'abc', -5, 12.5, '', '12,5', 200, null, 1e3]);
      modifierPoidsIngredientAliment('lunch', 0, j, valeur);
      editions.push({ j, valeur, item: copie(getDay(jourCourant).meals.lunch[0]) });
    }
    perso.push({ recette: r, totaux: t, portions, editions });
    day.meals.lunch = [];
  }
  recettesPerso = [];

  // ----- La fiche d'une recette, à chaque nombre de portions -----
  const lireFiche = () => {
    const macros = [...document.querySelectorAll('#fiche-recette-macros > div')].map(d => [d.querySelector('b').textContent, d.querySelector('small').textContent]);
    return {
      macros,
      note: document.getElementById('fiche-recette-portions-note').textContent,
      nb: document.getElementById('fiche-recette-nb').textContent,
      bouton: document.querySelector('#fiche-recette .recette-ajouter').textContent,
      moinsDesactive: document.querySelector('#fiche-recette .recette-portions button').disabled
    };
  };
  const fiches = [];
  const REPAS = ['breakfast', 'lunch', 'snack', 'dinner'];
  const uneFiche = (r, source) => {
    const repas = choix(REPAS);
    ouvrirFicheRecette(r.id, repas);
    const f = { id: r.id, source, repas, titre: document.getElementById('fiche-recette-titre').textContent,
      lignes: [...document.querySelectorAll('#fiche-recette .recette-liste li')].map(l => l.textContent),
      etapes: [...document.querySelectorAll('#fiche-recette .recette-etapes li')].map(l => l.textContent),
      source_texte: (document.querySelector('#fiche-recette .recette-source') || { textContent: '' }).textContent,
      lien: (document.querySelector('#fiche-recette .recette-source a[href*="wikibooks"]') || { getAttribute: () => null }).getAttribute('href'),
      etats: [lireFiche()] };
    for (const pas of [0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, -0.5, -0.5, -0.5, -0.5, -0.5, -0.5, -0.5, -0.5, -0.5, -0.5, 0.5, -0.5]) {
      changerPortionsFiche(pas);
      f.etats.push(Object.assign({ pas }, lireFiche()));
    }
    fiches.push(f);
  };
  // Chaque sorte de recette d'Askēsis (écrite, traduite, maison ; estimée ou non), et des recettes personnelles.
  const echantillon = [];
  const parSorte = {};
  askesis.forEach(r => { const s = String(r.id).slice(0, 3) + (r.estime ? '-e' : '') + '-' + r.categorie; (parSorte[s] = parSorte[s] || []).push(r); });
  Object.values(parSorte).forEach(l => { echantillon.push(l[0]); if (l.length > 1) echantillon.push(l[l.length - 1]); });
  for (let i = 0; i < 40; i++) echantillon.push(choix(askesis));
  echantillon.forEach(r => uneFiche(r, 'askesis'));
  for (let k = 0; k < 25; k++) {
    const p = perso[k].recette;
    recettesPerso = [copie(p)];
    uneFiche(p, 'perso');
  }
  recettesPerso = [];
  fermerFeuilles();

  // ----- La bibliothèque d'Askēsis -----
  const hash = chaine => { let h = 2166136261; for (let i = 0; i < chaine.length; i++) h = Math.imul(h ^ chaine.charCodeAt(i), 16777619) >>> 0; return h; };
  const CATS = CATEGORIES_RECETTES.map(c => c[0]);
  const RECHERCHES = ['', '', '', 'poulet', 'riz', 'crème', 'œuf', 'oeufs', 'tarte aux pommes', 'saumon citron', 'xyz', 'p', 'boeuf carottes', 'tomate basilic', 'chocolat', 'pomme de terre', 'lentilles', 'tofu', 'fromage', 'à la', 'Soupe  de  légumes', 'café', 'sans gluten', 'pâtes', 'pates thon', '  ', 'a', 'poisson', 'agneau', 'courgette'];
  const RESTES = [0, -50, 150, 300, 450, 600, 800, 1200, 2500];
  const TRIS = ['nom', 'proteines', 'kcal'];
  repasFeuille = 'lunch';
  const champ = document.getElementById('choix-recette-recherche');
  const bibliotheque = [];
  const combo = (categorie, recherche, aff, reste, tri) => {
    window.resteKcalRecettes = () => reste;
    categorieRecettes = categorie;
    affinagesRecettes = { proteinees: aff[0], reste: aff[1], vege: aff[2] };
    triRecettes = tri;
    champ.value = recherche;
    renderBibliothequeRecettes();
    const boutons = [...document.querySelectorAll('#choix-recette-askesis button.off-suggestion')];
    const entrees = boutons.map(b => [b.querySelector('.off-nom').textContent, b.querySelector('.off-meta').textContent]);
    bibliotheque.push({
      categorie, recherche, affinages: aff, reste, tri,
      compte: document.getElementById('choix-recette-compte').textContent,
      chips: [...document.querySelectorAll('#choix-recette-categories button')].map(b => [b.textContent, b.getAttribute('aria-pressed')]),
      aff: [...document.querySelectorAll('#choix-recette-affinages button')].map(b => [b.textContent, b.getAttribute('aria-pressed'), b.disabled]),
      tris: [...document.querySelectorAll('#choix-recette-tri button')].map(b => b.getAttribute('aria-pressed')),
      vide: boutons.length ? '' : document.getElementById('choix-recette-askesis').textContent.trim(),
      total: entrees.length,
      premiers: entrees.slice(0, 25),
      hash: hash(entrees.map(e => e[0]).join('\n')),
      hashMetas: hash(entrees.map(e => e[1]).join('\n'))
    });
  };
  // Chaque catégorie, sans recherche, avec chaque tri et chaque combinaison d'affinages.
  for (const c of CATS) for (const tri of TRIS) for (let a = 0; a < 8; a++) combo(c, '', [!!(a & 1), !!(a & 2), !!(a & 4)], choix(RESTES), tri);
  // Des recherches, avec ou sans affinages.
  for (let i = 0; i < 360; i++) combo(choix(CATS), choix(RECHERCHES), [chance(0.3), chance(0.3), chance(0.3)], choix(RESTES), choix(TRIS));
  return { nbAskesis: askesis.length, perso, fiches, bibliotheque };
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
  const fichier = path.join(SORTIE, 'recettes.json');
  fs.writeFileSync(fichier, JSON.stringify(Object.assign({ appli_web: commit }, sortie)) + '\n');
  const lots = sortie.bibliotheque;
  console.log(`${sortie.nbAskesis} recettes d'Askēsis, ${sortie.perso.length} recettes personnelles (${sortie.perso.reduce((n, p) => n + p.portions.length, 0)} portions, `
    + `${sortie.perso.reduce((n, p) => n + p.editions.length, 0)} poids changés), ${sortie.fiches.length} fiches, ${lots.length} listes (${lots.filter(l => l.recherche.trim()).length} recherches, `
    + `${lots.filter(l => l.total === 0).length} vides) (appli web ${commit}) → ${path.relative(process.cwd(), fichier)} (${Math.round(fs.statSync(fichier).size / 1024)} Ko)`);
})().catch(e => { console.error(e); process.exit(1); });
