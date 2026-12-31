#!/usr/bin/env node
/* La feuille « Ajouter » du cœur Swift, vérifiée contre celle de l'appli web.
   Ce qu'on a l'habitude de manger est tiré des repas notés : « Déjà mangé » (le plus souvent d'abord), les habituels
   de chaque repas, les repas à reprendre, la portion de la dernière fois. Ce script fabrique des comptes au hasard
   (graine fixe) — mêmes aliments notés avec ou sans code-barres, sous plusieurs écritures, en g ou en ml, recettes,
   favoris, aliments retirés de la liste, noms retenus par code-barres — et les donne à l'appli web (dépôt mon-coach).
   Il note ce que ses fonctions rendent (historique, alimentsHabituels, repasAReprendre, itemALaQuantite…), puis ouvre
   SA feuille d'ajout et y fait des gestes au hasard, comme un doigt : « + », coche retouchée, portion réglée puis
   ajoutée, repas repris puis annulé, « Annuler le dernier », favori, retrait de la liste, recherche, autre repas.
   Après chaque geste : la journée, le profil, et ce que la feuille affiche.
   Le cœur Swift (Habitudes.swift, ModeleAjout.swift) doit rendre la même chose et, aux mêmes gestes, arriver aux
   mêmes données (HabitudesTests).

   À relancer quand ces règles changent dans l'appli web :
     node ios-natif/Coeur/Tests/generer-habitudes.js <dossier du dépôt mon-coach> [nombre de comptes]
   (le dépôt mon-coach doit avoir ses dépendances : npm ci). */
process.env.TZ = 'UTC';
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const COMPTES = Number(process.argv[3] || 50);
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const { lancerNavigateur, ouvrirAppli } = require(path.join(SOURCE, 'tests', 'outils.js'));

/* Tout ce qui suit tourne DANS la page de l'appli web. */
async function dansLaPage(graine) {
  let g = (Math.imul((graine ^ 0x9e3779b9) >>> 0, 0x85ebca6b) >>> 0) || 1;
  const alea = () => { g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; return g / 4294967296; };
  for (let i = 0; i < 5; i++) alea();
  const entier = (a, b) => a + Math.floor(alea() * (b - a + 1));
  const choix = l => l[entier(0, l.length - 1)];
  const chance = p => alea() < p;
  const copie = v => v === undefined ? null : JSON.parse(JSON.stringify(v));
  const auj = todayStr();
  const jour = k => shiftDate(auj, -k);

  // ----- Le compte -----
  const ALIMENTS = [
    { noms: ['Riz basmati', 'riz basmati', ' Riz Basmati '], kcal: 352, p: 7.2, c: 78, f: 0.9 },
    { noms: ['Skyr nature'], code: '3017620422003', kcal: 64, p: 11, c: 4, f: 0.2 },
    { noms: ['Lait demi-écrémé', 'Lait demi-ecreme'], ml: true, kcal: 46, p: 3.2, c: 4.8, f: 1.5 },
    { noms: ['Œufs', 'Oeufs'], kcal: 143, p: 12.6, c: 0.7, f: 9.9 },
    { noms: ['Crème fraîche'], kcal: 292, p: 2.4, c: 2.8, f: 30 },
    { noms: ['Poulet rôti', 'Poulet, rôti'], kcal: 165, p: 31, c: 0, f: 3.6 },
    { noms: ['Pâtes complètes'], code: '7613035974685', kcal: 348, p: 13, c: 64, f: 2.5 },
    { noms: ['Banane'], kcal: 89, p: 1.1, c: 20, f: 0.3 },
    { noms: ["Jus d'orange"], ml: true, code: '0049000042566', kcal: 45, p: 0.7, c: 10, f: 0.2 },
    { noms: ['Bière blonde'], ml: true, kcal: 43, p: 0.5, c: 3.6, f: 0 },
    { noms: ['Whey vanille', 'WHEY VANILLE'], code: '12345678', kcal: 380, p: 78, c: 6, f: 5 },
    { noms: ['Yaourt grec', 'Yaourt à la grecque'], code: '5000159407236', kcal: 97, p: 9, c: 3.9, f: 5 },
    { noms: ["Huile d'olive"], kcal: 884, p: 0, c: 0, f: 100 },
    { noms: ['Pain complet'], kcal: 247, p: 9, c: 41, f: 3.4 },
    { noms: ['Eau pétillante'], ml: true, code: '3274080005003', kcal: 0, p: 0, c: 0, f: 0 }
  ];
  // Chaque repas a ses habitués (sinon « Souvent au déjeuner » ne voudrait rien dire).
  const HABITUES = { breakfast: [1, 2, 7, 10, 13], lunch: [0, 5, 6, 12, 14], snack: [7, 10, 11, 8], dinner: [0, 3, 5, 13, 4, 14], brunch: [3, 13] };
  const dixieme = x => Math.round(x * 10) / 10;
  const aliment = m => {
    const a0 = ALIMENTS[chance(0.7) ? choix(HABITUES[m]) : entier(0, ALIMENTS.length - 1)];
    const quantite = chance(0.05) ? choix([0, null, '', -50, 'abc', undefined]) : chance(0.08) ? String(choix([150, 82.5, 250])) : choix([30, 50, 82.5, 100, 120, 150, 180, 200, 250, 330, 500, 33.33, 1600]);
    const q = Number(quantite) > 0 ? Number(quantite) : 100;
    const it = { name: choix(a0.noms) };
    if (quantite !== undefined) it.grams = quantite;
    const f = q / 100 * (0.9 + alea() * 0.2);
    it.kcal = chance(0.04) ? choix(['120', null, 'abc']) : a0.kcal * f;
    it.p = a0.p * f; it.c = a0.c * f;
    it.f = chance(0.03) ? null : a0.f * f;
    if (a0.ml ? chance(0.85) : chance(0.03)) it.unite = 'ml'; else if (chance(0.5)) it.unite = 'g';
    if (a0.code && chance(0.6)) it.code = chance(0.15) ? Number(a0.code) : chance(0.1) ? ' ' + a0.code + ' ' : a0.code;
    if (chance(0.015)) it.code = choix(['  ', 0, true]);
    if (it.unite === 'ml' && !estAlcool(it.name) && chance(0.8)) it.eauMl = Math.round(q);
    if (chance(0.25)) { it.fib = dixieme(alea() * 8); it.suc = chance(0.1) ? null : dixieme(alea() * 20); it.sel = Math.round(alea() * 150) / 100; it.ags = chance(0.1) ? '1.5' : dixieme(alea() * 9); }
    if (chance(0.06)) it.cuit = Math.round(q * 2.5);
    return it;
  };
  // Une portion de recette : ses ingrédients, et un poids et des valeurs qui en sont la somme.
  const recette = () => {
    const it = { name: choix(['Bowl maison', 'Salade composée']), recetteId: 'r' + entier(1, 2), ingredients: Array.from({ length: entier(2, 4) }, () => {
      const a0 = choix(ALIMENTS);
      return { nom: a0.noms[0], grammes: choix([50, 80, 120, '100', 0]), kcal100: a0.kcal, p100: a0.p, c100: a0.c, f100: chance(0.1) ? null : a0.f };
    }) };
    recalculerItemDepuisIngredients(it);
    return it;
  };
  const regulier = chance(0.7), nJours = choix([0, 1, 3, 10, 25, 45]);
  const journees = {};
  for (let k = nJours; k >= -1; k--) {
    if (k < 0 ? !chance(0.08) : k > 0 && !chance(regulier ? 0.85 : 0.5)) continue;
    const j = { meals: {} };
    ['breakfast', 'lunch', 'snack', 'dinner'].forEach(m => {
      j.meals[m] = Array.from({ length: k === 0 ? choix([0, 0, 0, 1, 2]) : choix([0, 0, 1, 1, 2, 3]) }, () => chance(0.07) ? recette() : aliment(m));
      if (chance(0.02)) j.meals[m].push({ name: '', grams: 100, kcal: 50 }, { grams: 80, kcal: 40 });
    });
    if (chance(0.04)) j.meals.brunch = [aliment('brunch')];
    if (chance(0.3)) j.eauMl = choix([0, 250, 1500, '500']);
    journees[jour(k)] = j;
  }
  const profil = { height: choix([165, 178, 186]), age: choix([24, 37, 52]), gender: choix(['m', 'f']), weight: choix([58, 72, 90]) };
  const cles = ALIMENTS.flatMap(a => a.noms.map(n => n.trim().toLowerCase()).concat(a.code ? ['code:' + a.code] : []));
  if (chance(0.5)) profil.alimentsFavoris = cles.filter(() => chance(0.15)).concat(chance(0.1) ? [42, null] : []);
  if (chance(0.4)) {
    profil.dejaMangeMasques = {};
    cles.filter(() => chance(0.12)).forEach(c => { profil.dejaMangeMasques[c] = choix([auj, jour(2), jour(10), jour(-1), true, 0, 20261208, '']); });
  }
  // Le nom actuel d'un produit par code-barres (gardé sur l'appareil) : posés dans un ordre quelconque.
  const noms = {};
  if (chance(0.35)) {
    const poses = [['3017620422003', 'Skyr nature 0 %'], ['12345678', choix(['Whey vanille', 'Whey goût vanille'])], ['7613035974685', 'Skyr nature 0 %'], ['5000159407236', ' Yaourt grec '], ['0049000042566', "Jus d'orange pressé"]]
      .filter(() => chance(0.45));
    while (poses.length) { const [c, n] = poses.splice(entier(0, poses.length - 1), 1)[0]; noms[c] = n; }
  }

  // ----- Le compte entre dans l'appli par son propre chemin -----
  appData = assainirJournees(copie(journees));
  userProfile = assainirProfil(copie(profil));
  musculationProgrammes = []; musculationHistorique = [];
  cacheHabitudesSeance = null; cacheHabitudesProgrammes = null;
  nomsParCode = noms;
  invaliderHistorique();
  currentDate = auj;
  if (typeof fermerFeuilles === 'function') fermerFeuilles();
  document.querySelectorAll('.modal.show').forEach(m => fermerModal(m.id));

  const monde = { graine, aujourdHui: auj, accesPro: accesPro(), journees: copie(appData), profil: copie(userProfile), nomsParCode: Object.keys(nomsParCode).map(c => [c, nomsParCode[c]]) };
  const net = e => {
    const o = { cle: e.cle, nom: e.nom, fois: e.fois, repas: e.repas, dernierJour: e.dernierJour, dernier: e.dernier, derniers: e.derniers, joursRepas: e.joursRepas,
      grammes: e.grammes, kcal100: e.kcal100, p100: e.p100, c100: e.c100, f100: e.f100 };
    if (e.unite !== undefined) o.unite = e.unite;
    if (e.code !== undefined) o.code = e.code;
    return copie(o);
  };

  // ----- Ce que rendent ses fonctions -----
  monde.historique = historique().map(net);
  monde.habituels = {}; monde.reprises = {};
  MEALS.concat(chance(0.2) ? ['brunch'] : []).forEach(m => {
    if (MEALS.includes(m)) {
      const h = alimentsHabituels(m, 12);
      monde.habituels[m] = { titre: h.titre, cles: h.liste.map(e => e.cle) };
    }
    // Les repas à reprendre, vus d'aujourd'hui — et parfois d'un autre jour, avec une autre limite.
    monde.reprises[m] = (chance(0.25) ? [[auj, 3], [jour(entier(1, 5)), choix([1, 2, 5])]] : [[auj, 3]]).map(([d, n]) => {
      currentDate = d;
      return { jour: d, n, rendu: repasAReprendre(m, n).map(r => ({ date: r.date, aliments: copie(r.items) })) };
    });
    currentDate = auj;
  });
  monde.quantites = [];
  const tout = historique();
  for (let i = 0; i < 6 && tout.length; i++) {
    const e = choix(tout), m = choix(MEALS), ref = portionHabituelle(e, m);
    const q = choix([0, -5, 37.5, 60, 100, 125, 250, 333.3, Number(ref.grams), Number(ref.grams) * 2]);
    monde.quantites.push({ ref: copie(ref), q, rendu: copie(itemALaQuantite(ref, q)) });
  }

  // La saisie détaillée telle que la feuille la remplit (« Modifier les valeurs ») pour quelques aliments : rien n'est noté.
  monde.saisies = [];
  for (let i = 0; i < 4 && tout.length; i++) {
    const e = choix(tout);
    repasFeuille = choix(MEALS);
    const spec = specHabituel(e), q = choix([spec.quantite, 0, 37.5, 120, 1250]);
    spec.modifier(q);
    const v = id => document.getElementById(id).value;
    monde.saisies.push({ cle: e.cle, repas: repasFeuille, q, nom: v('man-name'), quantite: v('man-grams'), unite: uniteCourante, kcal100: v('man-kcal100'), p100: v('man-p100'), c100: v('man-c100'), f100: v('man-f100'),
      fib100: v('man-fib100'), suc100: v('man-suc100'), sel100: v('man-sel100'), ags100: v('man-ags100'), code: String(codeCourant || '') });
    document.querySelectorAll('.modal.show').forEach(m => fermerModal(m.id));
  }
  repasFeuille = null;

  // ----- Sa feuille d'ajout, et des gestes au hasard -----
  const corps = () => document.getElementById('ajout-corps');
  const texte = el => el ? el.textContent : null;
  // Ce que la feuille affiche : les repas à reprendre, la liste (habituels, ou « Déjà mangé » pendant une recherche)
  // et le pied.
  const vue = () => {
    const v = { repas: repasFeuille, reprises: [], titre: null, lignes: [], gestion: modeGestionHabituels };
    Array.from(corps().children).forEach(el => {
      if (el.classList.contains('ajout-reprises')) {
        el.querySelectorAll('.ajout-reprise').forEach(b => v.reprises.push({ meta: texte(b.querySelector('small')), noms: texte(b.querySelector('.ajout-reprise-noms')) }));
      }
      if (el.classList.contains('ajout-section')) {
        const t = texte(el.querySelector('span'));
        const bloc = el.nextElementSibling;
        if (t === 'Reprendre un repas' || t === 'Recettes' || t === 'Mes recettes' || t === 'Recettes Askēsis' || !bloc || !bloc.classList.contains('ajout-liste')) return;
        v.titre = t;
        bloc.querySelectorAll(':scope > .ajout-ligne').forEach(l => {
          const plus = l.querySelector('.ajout-plus');
          v.lignes.push({ nom: texte(l.querySelector('.ajout-nom')), meta: texte(l.querySelector('.ajout-meta')), ajoute: plus ? plus.getAttribute('aria-pressed') === 'true' : null });
        });
      }
    });
    const pied = document.getElementById('ajout-pied');
    const t = pied.querySelector('.ajout-pied-texte');
    if (t) {
      const reste = t.querySelector('.ajout-reste'), barre = t.querySelector('.ajout-jauge i');
      v.pied = { titre: Array.from(t.childNodes).filter(n => n !== reste && !(n.classList && n.classList.contains('ajout-jauge'))).map(n => n.textContent).join(''), reste: texte(reste),
        jauge: barre ? barre.style.width : null, depasse: !!t.querySelector('.ajout-jauge.depasse'), annuler: !!pied.querySelector('.ajout-annuler') };
    }
    return v;
  };
  const etat = () => ({ journee: copie(appData[auj]), favoris: copie(userProfile.alimentsFavoris), masques: copie(userProfile.dejaMangeMasques), vue: vue() });
  const lignes = () => {
    const blocs = Array.from(corps().children).filter(el => el.classList.contains('ajout-section') && !['Reprendre un repas', 'Recettes', 'Mes recettes', 'Recettes Askēsis'].includes(texte(el.querySelector('span')))
      && el.nextElementSibling && el.nextElementSibling.classList.contains('ajout-liste'));
    return blocs.length ? Array.from(blocs[0].nextElementSibling.querySelectorAll(':scope > .ajout-ligne')) : [];
  };
  const panneau = () => {
    const p = corps().querySelector('.ajout-portion');
    if (!p) return null;
    return { champ: p.querySelector('input').value, unite: texte(p.querySelector('.ajout-qte span')), kcal: texte(p.querySelector('.ajout-portion-kcal b')), macros: texte(p.querySelector('.ajout-macros')),
      choix: Array.from(p.querySelectorAll('.ajout-choix button')).map(b => ({ q: Number(b.dataset.q), texte: b.textContent, actif: b.getAttribute('aria-pressed') === 'true' })),
      possible: !p.querySelector('.ajout-valider').disabled };
  };
  const RECHERCHES = ['riz', 'creme fraiche', 'yaourt grec', 'oeuf', 'œufs', 'poulet  rôti', 'zzz', 'lait 1', 'whey VANILLE', 'a', 'de', 'skyr', "jus d'or", 'pa', 'e e'];
  monde.ouvertures = [];
  for (let o = 0; o < 2; o++) {
    const repas = choix(MEALS);
    ouvrirFeuilleRepas(repas);
    const ouverture = { repas, depart: etat(), gestes: [] };
    let cherche = '';
    for (let n = 0; n < entier(5, 11); n++) {
      const l = lignes(), sorte = alea();
      let geste = null;
      if (sorte < 0.26 && l.length && !modeGestionHabituels) {
        // « + » (ou la coche, qui retire ce qu'on vient d'ajouter).
        const i = entier(0, l.length - 1);
        fermerPortions();
        l[i].querySelector('.ajout-plus').click();
        geste = { geste: 'plus', ligne: i };
      } else if (sorte < 0.5 && l.length && !modeGestionHabituels) {
        // La portion : ouverte sous la ligne, réglée, puis ajoutée (ou laissée).
        const i = entier(0, l.length - 1);
        fermerPortions();
        l[i].querySelector('.ajout-info').click();
        geste = { geste: 'portion', ligne: i, ouverte: panneau(), reglages: [] };
        const p = corps().querySelector('.ajout-portion');
        for (let r = 0; r < entier(0, 5); r++) {
          const quoi = alea();
          if (quoi < 0.6) {
            const sens = chance(0.5) ? -1 : 1;
            p.querySelector('.ajout-pas[data-pas="' + sens + '"]').click();
            geste.reglages.push({ pas: sens, rendu: panneau() });
          } else if (quoi < 0.8 && p.querySelectorAll('.ajout-choix button').length) {
            const boutons = p.querySelectorAll('.ajout-choix button'), k = entier(0, boutons.length - 1);
            boutons[k].click();
            geste.reglages.push({ choix: k, rendu: panneau() });
          } else {
            const champ = p.querySelector('input'), t = choix(['40', '82,5', '0', '', '1 250', 'abc', '12.5', '300']);
            champ.value = t;
            champ.dispatchEvent(new Event('input', { bubbles: true }));
            geste.reglages.push({ saisie: t, rendu: panneau() });
          }
        }
        const fin = alea();
        geste.valide = fin < 0.55;
        if (geste.valide) p.querySelector('.ajout-valider').click();
        else if (fin < 0.86 && p.querySelector('.ajout-modifier')) {
          // « Modifier les valeurs » : la saisie détaillée s'ouvre remplie ; validée telle quelle, ou la quantité retouchée.
          p.querySelector('.ajout-modifier').click();
          const v = id => document.getElementById(id).value;
          if (chance(0.3)) { document.getElementById('man-grams').value = choix(['75', '120,5', '200']); calculerApercuManuel(); }
          // Le nom retouché : l'aliment noté garde le code-barres du produit, sous un autre nom.
          if (chance(0.6)) { document.getElementById('man-name').value += choix([' bio', ' (maison)', ' 2']); calculerApercuManuel(); }
          geste.detail = { nom: v('man-name'), quantite: v('man-grams'), unite: uniteCourante, kcal100: v('man-kcal100'), p100: v('man-p100'), c100: v('man-c100'), f100: v('man-f100'),
            fib100: v('man-fib100'), suc100: v('man-suc100'), sel100: v('man-sel100'), ags100: v('man-ags100'), code: String(codeCourant || '') };
          await validerAjoutManuel();
          document.querySelectorAll('.modal.show').forEach(m => fermerModal(m.id));
          fermerPortions();
        } else fermerPortions();
      } else if (sorte < 0.58 && corps().querySelectorAll('.ajout-reprise').length) {
        // Reprendre un repas : la feuille se ferme, le bandeau permet d'annuler ; puis on la rouvre.
        const boutons = corps().querySelectorAll('.ajout-reprise'), k = entier(0, boutons.length - 1);
        boutons[k].click();
        geste = { geste: 'reprendre', rang: k, bandeau: texte(document.querySelector('#toast-annuler span')), apres: copie(appData[auj]) };
        geste.annule = chance(0.5);
        if (geste.annule) document.querySelector('#toast-annuler button').click();
        cherche = '';
        ouvrirFeuilleRepas(repasFeuille);
      } else if (sorte < 0.66 && document.querySelector('#ajout-pied .ajout-annuler')) {
        document.querySelector('#ajout-pied .ajout-annuler').click();
        geste = { geste: 'annulerDernier' };
      } else if (sorte < 0.76 && l.length && !cherche) {
        // « Modifier » : épingler un aliment, ou le retirer de la liste.
        // Le bouton « Modifier » / « OK » de la liste (pas « Toutes les recettes », plus bas) ; il disparaît avec la
        // liste quand son dernier aliment est retiré.
        const bouton = () => { const l0 = lignes()[0]; return l0 ? l0.parentElement.previousElementSibling.querySelector('button') : null; };
        if (!modeGestionHabituels) bouton().click();
        const l2 = lignes(), i = entier(0, l2.length - 1), favori = chance(0.6);
        l2[i].querySelector(favori ? '.off-favori' : '.off-retirer').click();
        geste = { geste: favori ? 'favori' : 'masquer', ligne: i };
        if (chance(0.7) && bouton()) { bouton().click(); geste.fini = true; }
      } else if (sorte < 0.86) {
        const m = choix(MEALS);
        choisirRepasFeuille(m);
        geste = { geste: 'repas', repas: m };
      } else {
        // La recherche (« Déjà mangé » d'abord ; la base d'aliments ne répond pas ici).
        cherche = chance(0.25) ? '' : choix(RECHERCHES);
        modeGestionHabituels = false;
        document.getElementById('ajout-q').value = cherche;
        if (cherche.trim().length >= 2) await afficherResultatsAjout(cherche.trim()); else dessinerCorpsAjout();
        majPiedAjout();
        geste = { geste: 'recherche', texte: cherche };
      }
      if (!geste) continue;
      geste.rendu = etat();
      ouverture.gestes.push(geste);
    }
    fermerFeuilleRepas();
    modeGestionHabituels = false;
    document.getElementById('ajout-q').value = '';
    monde.ouvertures.push(ouverture);
  }
  return monde;
}

/* Les règles qui ne dépendent d'aucun compte : les quantités proposées autour d'une portion, et le pas de « − » et « + ». */
function fonctionsSeules() {
  const sortie = { autour: [], pas: [] };
  [1, 4, 5, 12, 29, 30, 82.5, 99, 100, 104, 105, 250, 299, 300, 310, 495, 500, 520, 1000, 1600, 0.4, 7.5, 2.5, 149.9, 150].forEach(q => {
    sortie.autour.push({ q, rendu: quantitesAutour(q, 'g') });
    ['g', 'ml'].forEach(u => sortie.pas.push({ q, unite: u, rendu: pasQuantite(q, u) }));
  });
  return sortie;
}

(async () => {
  const navigateur = await lancerNavigateur();
  const mondes = [];
  let seules = null;
  try {
    const { page, erreurs } = await ouvrirAppli(navigateur, { horloge: Date.UTC(2026, 11, 8, 11, 0) });
    seules = await page.evaluate(fonctionsSeules);
    for (let k = 0; k < COMPTES; k++) {
      // Un jour différent pour chaque compte, à 11 h UTC.
      await page.clock.setFixedTime(Date.UTC(2026, 4, 3, 11, 0) + ((k * 37) % 330) * 864e5);
      mondes.push(await page.evaluate(dansLaPage, k + 1));
      if (erreurs.length) throw new Error(`compte ${k + 1}, erreurs JavaScript dans la page : ` + erreurs.join(' | '));
    }
  } finally { await navigateur.close(); }
  let commit = 'inconnu';
  try { commit = require('child_process').execFileSync('git', ['-C', SOURCE, 'rev-parse', '--short', 'HEAD'], { encoding: 'utf8' }).trim(); } catch (e) {}
  fs.mkdirSync(SORTIE, { recursive: true });
  const fichier = path.join(SORTIE, 'habitudes.json');
  fs.writeFileSync(fichier, JSON.stringify({ appli_web: commit, mondes, seules }) + '\n');
  const gestes = mondes.flatMap(m => m.ouvertures.flatMap(o => o.gestes));
  const parSorte = Object.entries(gestes.reduce((o, x) => { o[x.geste] = (o[x.geste] || 0) + 1; return o; }, {})).map(([k, n]) => k + ' × ' + n).join(', ');
  console.log(`${mondes.length} comptes, ${mondes.reduce((n, m) => n + m.historique.length, 0)} aliments connus, ${gestes.length} gestes dans la feuille (${parSorte}) (appli web ${commit}) → `
    + `${path.relative(process.cwd(), fichier)} (${Math.round(fs.statSync(fichier).size / 1024)} Ko)`);
  const egalites = mondes.filter(m => m.historique.some((e, i) => i && e.fois === m.historique[i - 1].fois && e.dernierJour === m.historique[i - 1].dernierJour)).length;
  console.log(`  comptes où deux aliments sont à égalité parfaite (même fréquence, même dernier jour) : ${egalites} ; avec favoris : ${mondes.filter(m => (m.profil.alimentsFavoris || []).length).length} ;`
    + ` avec aliments retirés : ${mondes.filter(m => m.profil.dejaMangeMasques).length} ; avec noms par code-barres : ${mondes.filter(m => m.nomsParCode.length).length}`);
})().catch(e => { console.error(e); process.exit(1); });
