#!/usr/bin/env node
/* Les demandes que l'appli web envoie au serveur, notées telles qu'elles partent.
   L'appli web tourne avec la VRAIE bibliothèque du serveur (supabase-js, celle de la page) face au faux serveur
   HTTP de ses propres tests (dépôt mon-coach, tests/faux-supabase.js) : connexion, première synchronisation d'un
   compte de plus de 1 000 journées (lecture par pages), gestes puis envois, synchronisation suivante (« ce qui a
   changé OU ces journées-là »), renouvellement du jeton, déconnexion ; et, avant, la création d'un compte, le mot
   de passe oublié, puis le nom d'utilisateur et le changement de mot de passe.
   Le client Swift doit envoyer les mêmes (Tests/AskesisCoeurTests/DemandesTests.swift) : c'est ce que le vrai
   serveur comprend aujourd'hui, en production.

   À relancer quand la synchronisation de l'appli web ou sa bibliothèque changent :
     node ios-natif/Coeur/Tests/generer-demandes.js <dossier du dépôt mon-coach>
   (le dépôt mon-coach doit avoir ses dépendances : npm ci). */
process.env.TZ = 'UTC';
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const { lancerNavigateur } = require(path.join(SOURCE, 'tests', 'outils.js'));
const { creerFauxSupabase, reponsesParDefaut } = require(path.join(SOURCE, 'tests', 'faux-supabase.js'));
const S = require(path.join(SOURCE, 'tests', 'scenarios-synchro.js'));

const HTML = fs.readFileSync(path.join(SOURCE, 'index.html'), 'utf8');
const HOTE_SUPABASE = new URL(HTML.match(/const SUPA_URL_DEFAUT = '([^']+)'/)[1]).host;
const HOTE_APPLI = 'appli.test';
const CHART_JS = path.join(SOURCE, 'node_modules', 'chart.js', 'dist', 'chart.umd.min.js');
const SUPABASE_JS = path.join(SOURCE, 'node_modules', '@supabase', 'supabase-js', 'dist', 'umd', 'supabase.js');
const EMAIL = 'moi@exemple.test', MOT_DE_PASSE = 'un-mot-de-passe', ID = 'u-1-0000-4000-8000-000000000000';
const TABLES = ['profil', 'journees', 'programmes_musculation', 'seances_musculation', 'exercices_perso_musculation', 'exercices_base_overrides'];
// Les lectures de la synchronisation, et celle des exercices de tous les comptes (la bibliothèque partagée).
const SELECTIONS = ['donnees,maj', 'jour,donnees,maj', 'id,donnees,maj', 'id,utilisateur,donnees'];
const JOURS_SERVEUR = 1005;   // plus d'une page

const jourMoins = k => new Date(Date.now() - k * 86400000).toISOString().slice(0, 10);

(async () => {
  const navigateur = await lancerNavigateur();
  const demandes = [];
  let etape = 'ouverture';
  try {
    const srv = reponsesParDefaut(creerFauxSupabase());
    srv.ajouterCompte(EMAIL, MOT_DE_PASSE, { id: ID, meta: { consentement: { conditions: 1, sante: true, le: '2026-01-01T00:00:00.000Z' } } });
    const maj = Date.now() - 40 * 86400000;
    srv.table('profil').push({ utilisateur: ID, donnees: { height: 180, age: 30, gender: 'm', weight: 75, maj }, maj });
    for (let k = JOURS_SERVEUR; k >= 1; k--) {
      srv.table('journees').push({ utilisateur: ID, jour: jourMoins(k), donnees: { meals: { breakfast: [], lunch: [{ name: 'Riz ' + k, kcal: 130, p: 3, c: 28, f: 0, grams: 100 }], snack: [], dinner: [] }, weight: 0 }, maj: maj + k });
    }
    srv.table('programmes_musculation').push({ utilisateur: ID, id: 'prog-serveur', donnees: { id: 'prog-serveur', nom: 'Haut du corps', exercices: [], maj }, maj });

    const ctx = await navigateur.newContext({ viewport: { width: 393, height: 852 }, reducedMotion: 'reduce', serviceWorkers: 'block' });
    await ctx.route(/^https?:/, r => {
      const req = r.request(), url = new URL(req.url());
      if (url.host === HOTE_APPLI) {
        const f = path.join(SOURCE, decodeURIComponent(url.pathname === '/' ? '/index.html' : url.pathname));
        if (f.startsWith(SOURCE + path.sep) && fs.existsSync(f)) return r.fulfill({ path: f });
        return r.fulfill({ status: 404, body: '' });
      }
      if (/\/npm\/chart\.js@/.test(url.href)) return r.fulfill({ path: CHART_JS, contentType: 'application/javascript', headers: { 'access-control-allow-origin': '*' } });
      if (/\/npm\/@supabase\/supabase-js@/.test(url.href)) return r.fulfill({ path: SUPABASE_JS, contentType: 'application/javascript', headers: { 'access-control-allow-origin': '*' } });
      if (url.host === HOTE_SUPABASE) {
        if (req.method() !== 'OPTIONS') {
          let corps = null;
          try { corps = req.postDataJSON(); } catch (e) { corps = null; }
          demandes.push({ etape, methode: req.method(), chemin: url.pathname, parametres: [...url.searchParams.entries()], entetes: req.headers(), corps });
        }
        // Une photo de progression dans le stockage du compte (le faux serveur n'en a jamais) : sa suppression est demandée aussi.
        if (/^\/storage\/v1\/object\/list\//.test(url.pathname)) return r.fulfill({ status: 200, contentType: 'application/json', headers: { 'access-control-allow-origin': '*' }, body: JSON.stringify([{ name: 'avant.jpg' }]) });
        return srv.route(r);
      }
      return r.abort();
    });
    await ctx.addInitScript(() => { try { if (!localStorage.getItem('installPopupVu')) localStorage.setItem('installPopupVu', String(Date.now())); } catch (e) {} });
    const page = await ctx.newPage();
    const erreurs = [];
    page.on('pageerror', e => erreurs.push(e.message));
    await page.goto(`https://${HOTE_APPLI}/index.html`, { waitUntil: 'load' });
    await page.waitForFunction(() => typeof allerA === 'function' && typeof Chart !== 'undefined' && typeof ecranDemarrageAffiche === 'function' && !ecranDemarrageAffiche(), null, { timeout: 15000 });
    const synchroFinie = () => page.waitForFunction(() => !syncEnCours && !syncRedemander && document.getElementById('puce-sync').getAttribute('data-etat') === 'ok', null, { timeout: 30000 });
    const jusqua = async (condition, quoi) => {
      const fin = Date.now() + 20000;
      while (!condition()) { if (Date.now() > fin) throw new Error('jamais arrivé : ' + quoi); await new Promise(ok => setTimeout(ok, 50)); }
    };

    // 0. Un compte à créer (l'adresse est à confirmer : le serveur ne rend pas de session), puis un mot de passe oublié.
    //    Le nom choisi attend la première connexion (il est enregistré alors, sous le compte qui se connecte).
    etape = 'création';
    srv.etat.confirmationEmail = true;
    await page.evaluate(() => choisirModeCompte('creation'));
    await page.fill('#compte-email-input', 'nouveau@exemple.test');
    await page.fill('#compte-mdp-input', 'mot-de-passe-neuf');
    await page.fill('#compte-pseudo-input', 'Nouveau.Compte');
    await page.check('#compte-accord-conditions');
    await page.check('#compte-accord-sante');
    await page.click('#compte-bouton');
    await page.waitForFunction(() => /Compte créé/.test(document.getElementById('note-compte').textContent), null, { timeout: 15000 });
    etape = 'oubli';
    await page.fill('#compte-email-input', EMAIL);
    await page.evaluate(() => { motDePasseOublie(); });
    await page.waitForFunction(() => document.getElementById('modal-creer-compte').classList.contains('show'));
    await page.evaluate(() => validerConfirmationCompte());
    await page.waitForFunction(() => /Email envoyé/.test(document.getElementById('note-compte').textContent), null, { timeout: 15000 });
    srv.etat.confirmationEmail = false;

    // 1. Connexion, puis la première synchronisation (complète : toutes les journées, par pages).
    etape = 'connexion';
    await page.fill('#compte-email-input', EMAIL);
    await page.fill('#compte-mdp-input', MOT_DE_PASSE);
    await page.click('#compte-bouton');
    await page.waitForFunction(e => sessionUtilisateur && sessionUtilisateur.email === e && !document.getElementById('compte-modal').classList.contains('show'), EMAIL, { timeout: 15000 });
    await synchroFinie();
    const recues = await page.evaluate(() => Object.keys(appData).length);
    if (recues < JOURS_SERVEUR) throw new Error(`l'appli web n'a reçu que ${recues} journées sur ${JOURS_SERVEUR}`);

    // 2. Des gestes, puis leur envoi : une journée, le profil, un programme, une séance, un exercice.
    etape = 'envois';
    const aujourdHui = await page.evaluate(() => todayStr());
    for (const g of [
      { t: 'noter', jour: aujourdHui, repas: 'lunch', aliment: { name: 'Pâtes « al dente » + sauce', kcal: 352.5, p: 12.25, c: 70, f: 1.5, grams: 250 } },
      { t: 'eau', jour: jourMoins(1), ml: 250 },
      { t: 'profil', cle: 'weight', valeur: 74.5 },
      { t: 'programme', id: 'prog-tel', nom: 'Jambes' },
      { t: 'seance', id: 'seance-tel', jour: aujourdHui, fin: Date.now() },
      { t: 'exo', id: 'exo-tel', nom: 'Curl incliné' },
    ]) await page.evaluate(S.gesteDansLaPage, g);
    await jusqua(() => srv.table('journees').some(l => l.jour === aujourdHui) && srv.table('seances_musculation').length && srv.table('exercices_perso_musculation').length
      && srv.table('programmes_musculation').length === 2 && srv.table('profil')[0].donnees.weight === 74.5, 'l\'envoi des gestes');
    await synchroFinie();

    // 3. La synchronisation suivante, sans rien à envoyer (seulement ce qui a changé), puis avec une journée en
    //    attente (ce qui a changé OU cette journée-là).
    etape = 'suivante';
    await page.evaluate(() => synchroniser('auto'));
    await synchroFinie();
    etape = 'en attente';
    await page.evaluate(S.gesteDansLaPage, { t: 'eau', jour: jourMoins(2), ml: 500 });
    await page.evaluate(() => synchroniser('auto'));
    await jusqua(() => (srv.table('journees').find(l => l.jour === jourMoins(2)) || { donnees: {} }).donnees.eauMl === 500, 'l\'envoi de la journée en attente');
    await synchroFinie();

    // 3 bis. Le nom d'utilisateur (enregistré à la connexion, puis changé), et le mot de passe changé.
    etape = 'nom';
    await page.evaluate(async () => { const err = await enregistrerPseudo('Autre.Nom'); if (err) throw new Error(err); });
    etape = 'mot de passe';
    await page.evaluate(async () => { const { error } = await supa.auth.updateUser({ password: 'un-autre-mot-de-passe' }); if (error) throw error; });

    // 3 ter. Supprimer son compte : les photos du compte sont listées puis effacées, puis la fonction du serveur est
    // appelée. Le serveur refuse ici (un abonnement est en cours) : la session reste ouverte pour la suite du relevé.
    etape = 'suppression';
    srv.rpc.supprimer_mon_compte = () => ({ __erreur: { code: 'P0001', message: 'abonnement_actif' }, __statut: 400 });
    await page.evaluate(async () => { window.confirmer = async () => true; window.informer = async () => {}; await supprimerMonCompte(); });

    // 3 quater. Les recettes du compte : enregistrer, relire les siennes et celles que l'administration a partagées,
    // supprimer.
    etape = 'recettes';
    await page.evaluate(async () => {
      const r = { id: 'recette-1', nom: 'Bol de riz', portions: 2, ingredients: [{ nom: 'Riz', grammes: 200, kcal100: 130, p100: 2.7, c100: 28, f100: 0.3 }] };
      if (!(await enregistrerRecettePersoDistant(r))) throw new Error('enregistrement de la recette');
      await chargerRecettesPerso();
      await chargerRecettesPartagees();
      if (!(await supprimerRecettePersoDistant('recette-1'))) throw new Error('suppression de la recette');
    });

    // 4. Le jeton est renouvelé, puis la personne se déconnecte.
    etape = 'renouvellement';
    await page.evaluate(async () => { const { error } = await supa.auth.refreshSession(); if (error) throw error; });
    etape = 'déconnexion';
    await page.evaluate(async () => { const { error } = await supa.auth.signOut(); if (error) throw error; });
    if (erreurs.length) throw new Error('erreurs JavaScript dans la page : ' + erreurs.join(' | '));
    await ctx.close();
  } finally { await navigateur.close(); }

  // Ce qui est gardé : les demandes de comptes et celles de la synchronisation. La clé du projet et les jetons
  // sont remplacés par leur rôle (« CLE », « JETON ») : seule la forme compte.
  const cle = (demandes.find(d => d.entetes.apikey) || { entetes: {} }).entetes.apikey;
  const role = v => v === 'Bearer ' + cle ? 'Bearer CLE' : /^Bearer /.test(v || '') ? 'Bearer JETON' : v;
  const gardees = demandes.filter(d => {
    if (['/auth/v1/token', '/auth/v1/logout', '/auth/v1/signup', '/auth/v1/recover', '/auth/v1/user', '/rest/v1/rpc/pseudo_disponible', '/rest/v1/rpc/supprimer_mon_compte', '/storage/v1/object/list/photos-progression', '/storage/v1/object/photos-progression'].includes(d.chemin) || d.chemin === '/rest/v1/recettes_perso') return true;
    const m = /^\/rest\/v1\/(\w+)$/.exec(d.chemin);
    if (!m || ![...TABLES, 'pseudos'].includes(m[1])) return false;
    if (m[1] === 'pseudos') return d.methode === 'POST' || (d.methode === 'GET' && (d.parametres.find(p => p[0] === 'select') || [])[1] === 'pseudo,partage_seances');
    if (d.methode === 'POST') return true;
    return d.methode === 'GET' && SELECTIONS.includes((d.parametres.find(p => p[0] === 'select') || [])[1]);
  }).map(d => ({
    etape: d.etape, methode: d.methode, chemin: d.chemin, parametres: d.parametres,
    entetes: Object.fromEntries(Object.entries(d.entetes).filter(([n]) => ['apikey', 'authorization', 'accept', 'content-type', 'prefer', 'accept-profile', 'content-profile', 'x-supabase-api-version'].includes(n))
      .map(([n, v]) => [n, n === 'apikey' ? 'CLE' : n === 'authorization' ? role(v) : v])),
    corps: d.corps,
  }));
  const sortes = {};
  gardees.forEach(d => { const k = d.methode + ' ' + d.chemin + (d.parametres.some(p => p[0] === 'or') ? ' (ou)' : '') + (d.parametres.some(p => /^(jour|id)$/.test(p[0]) && /^gt\./.test(p[1])) ? ' (page suivante)' : ''); sortes[k] = (sortes[k] || 0) + 1; });
  const commit = (() => { try { return require('child_process').execFileSync('git', ['-C', SOURCE, 'rev-parse', '--short', 'HEAD'], { encoding: 'utf8' }).trim(); } catch (e) { return 'inconnu'; } })();
  const version = JSON.parse(fs.readFileSync(path.join(SOURCE, 'node_modules', '@supabase', 'supabase-js', 'package.json'), 'utf8')).version;
  fs.mkdirSync(SORTIE, { recursive: true });
  fs.writeFileSync(path.join(SORTIE, 'demandes.json'), JSON.stringify({ appli_web: commit, bibliotheque: 'supabase-js ' + version, utilisateur: ID, email: EMAIL, demandes: gardees }) + '\n');
  console.log(`${gardees.length} demandes (appli web ${commit}, supabase-js ${version}) → ${path.relative(process.cwd(), path.join(SORTIE, 'demandes.json'))}`);
  Object.keys(sortes).sort().forEach(k => console.log('  ' + String(sortes[k]).padStart(3) + ' × ' + k));
})().catch(e => { console.error(e); process.exit(1); });
