#!/usr/bin/env node
/* Les saisies du cœur Swift, vérifiées contre celles de l'appli web.
   Noter un aliment à la main (quantité en grammes ou en millilitres, valeurs pour 100 g, détails facultatifs), puis le
   retirer : l'appli web (dépôt mon-coach) le fait dans sa propre fenêtre « Ajouter à la main », et ce script note
   l'aliment qu'elle range dans le repas, l'eau qu'elle compte pour une boisson, et ce qui reste après le retrait.
   Aussi : la lecture d'un nombre tapé (« 82,5 », « 1 000 »), la densité des liquides, ce qui compte comme alcool, et
   les messages d'erreur de connexion.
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
  console.log(`${sortie.manuels.length} saisies à la main (${notes.length} notées, dont ${notes.filter(c => c.rendu.aliment.eauMl).length} boissons comptées en eau), ${sortie.nombres.length} nombres, ${sortie.densites.length} noms, `
    + `${sortie.messages.length} messages (appli web ${commit}) → ${path.relative(process.cwd(), path.join(SORTIE, 'saisies.json'))} (${Math.round(fs.statSync(path.join(SORTIE, 'saisies.json')).size / 1024)} Ko)`);
})().catch(e => { console.error(e); process.exit(1); });
