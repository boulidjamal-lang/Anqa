#!/usr/bin/env node
/* Le dialogue de l'appli web avec le serveur pour l'IA (fonction « ia », table analyses_ia) et pour la base d'aliments
   partagés, noté tel qu'il se passe.
   L'appli web tourne avec la VRAIE bibliothèque du serveur (supabase-js, celle de la page) face à un faux serveur HTTP
   (dépôt mon-coach, tests/faux-supabase.js) dont les réponses sont écrites d'avance, scénario par scénario :
   - l'état de l'IA du compte (`verifierIAServeur`) ;
   - l'analyse d'un repas (`analyseIAEnLigne`) : dépôt suivi puis relecture de l'état, relances du serveur, résultat,
     échec, annulation, arrêt par la personne, fenêtre refermée, réseau coupé, refus (402, 401, 429, 503, 504, 400…),
     et sans analyse suivie (relances de l'appli) ; l'accord demandé avant le premier envoi ;
   - le choix de l'IA parmi les entrées de la base (`demanderChoixIA`) ;
   - le retour dans l'appli d'une analyse restée au serveur (`verifierSuiviIA`) ;
   - un aliment créé par l'IA qui rejoint la base d'aliments partagés (`enregistrerAlimentDansBase`).
   Pour chaque scénario : les demandes envoyées (méthode, chemin, paramètres, en-têtes qui comptent, corps), la réponse
   du faux serveur à chacune, et ce que l'appli en a fait.
   Le client Swift (ClientIA.swift, PartageAliments.swift) doit envoyer les mêmes demandes et en tirer la même chose
   (ClientIATests).

   À relancer quand l'IA change dans l'appli web :
     node ios-natif/Coeur/Tests/generer-ia-serveur.js <dossier du dépôt mon-coach>
   (le dépôt mon-coach doit avoir ses dépendances : npm ci). */
process.env.TZ = 'UTC';
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const { lancerNavigateur } = require(path.join(SOURCE, 'tests', 'outils.js'));
const { creerFauxSupabase, reponsesParDefaut } = require(path.join(SOURCE, 'tests', 'faux-supabase.js'));

const HTML = fs.readFileSync(path.join(SOURCE, 'index.html'), 'utf8');
const HOTE_SUPABASE = new URL(HTML.match(/const SUPA_URL_DEFAUT = '([^']+)'/)[1]).host;
const HOTE_APPLI = 'appli.test';
const CHART_JS = path.join(SOURCE, 'node_modules', 'chart.js', 'dist', 'chart.umd.min.js');
const SUPABASE_JS = path.join(SOURCE, 'node_modules', '@supabase', 'supabase-js', 'dist', 'umd', 'supabase.js');
const EMAIL = 'moi@exemple.test', MOT_DE_PASSE = 'un-mot-de-passe', ID = 'u-1-0000-4000-8000-000000000000';
const ID_SUIVI = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', ID_ANCIEN = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
const PARTS = [{ text: 'Analyse cette photo de repas. Consigne.' }, { inline_data: { mime_type: 'image/jpeg', data: 'QUJDREVGR0g=' } }];
const CONTEXTE = { desc: 'riz et poulet', repas: 'lunch', date: '2026-12-08' };

const cand = (...textes) => ({ candidates: textes.map(t => ({ content: { parts: [{ text: t }] } })) });
const OBJ = '{"type":"aliment","aliments":[{"name":"Riz","grams":100,"kcal100":130,"p100":2.7,"c100":28,"f100":0.3}]}';
const OBJ2 = '{"type":"aliment","aliments":[{"name":"Riz","grams":120,"kcal100":130,"p100":2.7,"c100":28,"f100":0.3}]}';
const PRETE = { suivi: ID_SUIVI, pro: false, restant: 2 };
const ATTENTE = (essais, restant = 2) => ({ __statut: 202, __corps: { suivi: ID_SUIVI, etat: 'attente', essais, pro: false, restant } });
const OK = (corps, extra) => Object.assign({}, corps, PRETE, extra || {});
const erreur = (statut, corps) => ({ __statut: statut, __corps: corps });
const LIBRE = '2000-01-01T00:00:00.000Z', OCCUPEE = '2100-01-01T00:00:00.000Z';
const ligne = (etat, o) => Object.assign({ id: ID_SUIVI, utilisateur: ID, etat, resultat: null, erreur: null, essais: 1, prise_le: OCCUPEE, maj_le: OCCUPEE }, o || {});
const ETAT_IA = { pret: true, pro: false, restant: 3, suivi: true };
const SANS_SUIVI = { pret: true, pro: false, restant: 3, suivi: false };

/* Les scénarios. `ia` : les réponses de la fonction (dans l'ordre des demandes) ; `lectures` : l'état de la ligne de
   analyses_ia à chaque lecture (null : pas de ligne ; { coupure: true } : réseau coupé). */
const ANALYSES = [
  { nom: 'réponse directe', ia: [OK(cand(OBJ, OBJ2, OBJ))] },
  { nom: 'une seule réponse', ia: [OK(cand(OBJ))] },
  { nom: 'en attente puis prête', ia: [ATTENTE(1)], lectures: [ligne('attente'), ligne('attente', { essais: 2 }), ligne('prete', { resultat: cand(OBJ, OBJ2, OBJ) })] },
  { nom: 'en attente, personne ne s\'en occupe : le relais', ia: [ATTENTE(1), { __statut: 202, __corps: { suivi: ID_SUIVI, repris: true } }, { __statut: 202, __corps: { suivi: ID_SUIVI, repris: true } }],
    lectures: [ligne('attente', { prise_le: null, maj_le: LIBRE }), ligne('attente', { prise_le: LIBRE, maj_le: LIBRE, essais: 2 }), ligne('prete', { resultat: cand(OBJ) })] },
  { nom: 'échec du serveur', ia: [ATTENTE(1)], lectures: [ligne('attente'), ligne('echec', { erreur: "L'IA n'a pas pu répondre." })] },
  { nom: 'échec sans message', ia: [ATTENTE(1)], lectures: [ligne('echec', { erreur: null })] },
  { nom: 'annulée', ia: [ATTENTE(1)], lectures: [ligne('annulee')] },
  { nom: 'pas de ligne puis une autre tentative', ia: [ATTENTE(1), OK(cand(OBJ))], lectures: [null, null, null, null, null] },
  { nom: 'lecture en erreur puis prête', ia: [ATTENTE(1)], lectures: [{ coupure: true }, ligne('prete', { resultat: cand(OBJ) })] },
  { nom: 'essais gratuits épuisés', ia: [erreur(402, { erreur: 'Tes 3 essais IA du mois sont utilisés. Passe à Pro pour continuer.', code: 'pro_requis', restant: 0 })] },
  { nom: 'plafond du mois', ia: [erreur(402, { erreur: 'Plafond de sécurité atteint pour ce mois. Réessaie le mois prochain.', code: 'plafond' })], etatIA: { pret: true, pro: true, restant: null, suivi: true } },
  { nom: 'non connecté', ia: [erreur(401, { erreur: "Connecte-toi pour utiliser l'IA." })] },
  { nom: 'quota puis réponse', ia: [erreur(429, { erreur: 'x' }), OK(cand(OBJ))] },
  { nom: 'surcharge puis réponse', ia: [erreur(503, { erreur: 'Gemini est surchargé pour le moment.' }), erreur(503, { erreur: 'Gemini est surchargé pour le moment.' }), OK(cand(OBJ))] },
  { nom: 'IA pas configurée', ia: [erreur(503, { erreur: "L'IA n'est pas encore configurée sur le serveur." })] },
  { nom: 'délai dépassé puis réponse', ia: [erreur(504, { erreur: "L'IA n'a pas répondu à temps." }), OK(cand(OBJ))] },
  { nom: 'erreur du serveur puis réponse', ia: [erreur(500, { erreur: 'x' }), OK(cand(OBJ))] },
  { nom: 'demande trop lourde', ia: [erreur(413, { erreur: 'Demande trop lourde (photo trop grande ?).' })] },
  { nom: 'plusieurs réponses refusées', ia: [erreur(400, { erreur: 'Plusieurs candidats refusés par le modèle.', error: { code: 400, message: 'Plusieurs candidats refusés par le modèle.' } })] },
  { nom: 'lieu refusé', ia: [erreur(400, { error: { code: 400, message: 'User location is not supported for the API use.' } })] },
  { nom: 'réseau coupé puis réponse', ia: [{ coupure: true }, OK(cand(OBJ))], lectures: [null] },
  { nom: 'réseau coupé mais demande reçue', ia: [{ coupure: true }], lectures: [ligne('attente'), ligne('prete', { resultat: cand(OBJ) })] },
  { nom: 'une ancienne analyse arrêtée', suiviLocal: { id: ID_ANCIEN, ilYa: 600000, desc: 'avant', repas: 'dinner', date: '2026-12-07' }, ia: [{ __statut: 200, __corps: { suivi: ID_ANCIEN, etat: 'annulee', pro: false, restant: 3 } }, OK(cand(OBJ))] },
  { nom: 'arrêtée par la personne', ia: [ATTENTE(1), { __statut: 200, __corps: { suivi: ID_SUIVI, etat: 'annulee', pro: false, restant: 3 } }], lectures: [ligne('attente')], arretApres: 500 },
  { nom: 'fenêtre refermée', ia: [ATTENTE(1)], lectures: [ligne('attente')], fermeApres: 500 },
  { nom: 'accord refusé', accord: false, reponseAccord: false, ia: [OK(cand(OBJ))] },
  { nom: 'accord accepté', accord: false, reponseAccord: true, ia: [OK(cand(OBJ))] },
  // Sans analyse suivie (la table n'est pas là) : l'appli relance elle-même.
  { nom: 'sans suivi : réponse', etatIA: SANS_SUIVI, ia: [OK(cand(OBJ, OBJ2, OBJ), { suivi: undefined })] },
  { nom: 'sans suivi : 402', etatIA: SANS_SUIVI, ia: [erreur(402, { erreur: 'Tes 3 essais IA du mois sont utilisés.', code: 'pro_requis', restant: 0 })] },
  { nom: 'sans suivi : surchargé trois fois', etatIA: SANS_SUIVI, ia: [erreur(503, { erreur: 'surchargé' }), erreur(503, { erreur: 'surchargé' }), erreur(503, { erreur: 'surchargé' })], delaisCourts: true },
  { nom: 'sans suivi : surchargé puis réponse', etatIA: SANS_SUIVI, ia: [erreur(503, { erreur: 'surchargé' }), OK(cand(OBJ), { suivi: undefined })] },
  { nom: 'sans suivi : plusieurs réponses refusées puis une', etatIA: SANS_SUIVI, ia: [erreur(400, { error: { code: 400, message: 'Multiple candidates is not enabled for this model' } }), OK(cand(OBJ), { suivi: undefined })] },
  { nom: 'sans suivi : plusieurs réponses refusées, déjà su', etatIA: SANS_SUIVI, uneReponse: true, ia: [OK(cand(OBJ), { suivi: undefined })] },
  { nom: 'sans suivi : quota puis réponse', etatIA: SANS_SUIVI, ia: [erreur(429, { erreur: 'x' }), OK(cand(OBJ), { suivi: undefined })] },
  { nom: 'sans suivi : réseau coupé puis réponse', etatIA: SANS_SUIVI, ia: [{ coupure: true }, OK(cand(OBJ), { suivi: undefined })] },
  { nom: 'sans suivi : réponse vide', etatIA: SANS_SUIVI, ia: [{ candidates: [] }] },
  { nom: 'sans suivi : accord refusé', etatIA: SANS_SUIVI, accord: false, reponseAccord: false, ia: [OK(cand(OBJ))] },
  { nom: 'sans suivi : IA pas configurée', etatIA: SANS_SUIVI, ia: [erreur(503, { erreur: "L'IA n'est pas encore configurée sur le serveur." })] },
  { nom: 'sans suivi : délai dépassé puis réponse', etatIA: SANS_SUIVI, ia: [erreur(504, { erreur: "L'IA n'a pas répondu à temps." }), OK(cand(OBJ), { suivi: undefined })] },
  { nom: 'sans suivi : erreur 499', etatIA: SANS_SUIVI, ia: [erreur(499, { erreur: 'client fermé' })] },
  { nom: 'sans suivi : erreur 500 puis réponse', etatIA: SANS_SUIVI, ia: [erreur(500, { erreur: 'x' }), OK(cand(OBJ), { suivi: undefined })] },
  { nom: 'sans suivi : plusieurs réponses refusées, et une seule aussi', etatIA: SANS_SUIVI, ia: [erreur(400, { error: { code: 400, message: 'Multiple candidates is not enabled for this model' } }), erreur(400, { error: { code: 400, message: 'Multiple candidates is not enabled for this model' } })] }
];

const CHOIX = [
  { nom: 'choix : réponse', ia: [OK(cand('{"choix": [{"aliment": 1, "entree": 2}]}'), { suivi: undefined })] },
  { nom: 'choix : texte autour', ia: [OK(cand('Voici : {"choix": [{"aliment": 1, "entree": 0}]} voilà'), { suivi: undefined })] },
  { nom: 'choix : illisible', ia: [OK(cand('Je ne sais pas'), { suivi: undefined })] },
  { nom: 'choix : surchargé trois fois', ia: [erreur(503, { erreur: 'surchargé' }), erreur(503, { erreur: 'surchargé' }), erreur(503, { erreur: 'surchargé' })] },
  { nom: 'choix : 402', ia: [erreur(402, { erreur: 'Tes 3 essais IA du mois sont utilisés.', code: 'pro_requis', restant: 0 })] },
  { nom: 'choix : accord refusé', accord: false, reponseAccord: false, ia: [OK(cand('{"choix": []}'), { suivi: undefined })] },
  { nom: 'choix : réseau coupé', ia: [{ coupure: true }] }
];

const ETATS = [
  { nom: 'état : prête', ia: [{ pret: true, pro: false, restant: 3, suivi: true }] },
  { nom: 'état : Pro, sans suivi', ia: [{ pret: true, pro: true, restant: null, suivi: false }] },
  { nom: 'état : pas configurée', ia: [{ pret: false, pro: false, restant: 3, suivi: true }] },
  { nom: 'état : non connecté', ia: [erreur(401, { erreur: 'x' })] },
  { nom: 'état : réseau coupé', ia: [{ coupure: true }] },
  { nom: 'état : réponse sans pret', ia: [{ pro: false }] }
];

const REPRISES = [
  { nom: 'reprise : prête', suivi: { ilYa: 60000 }, lectures: [ligne('prete', { resultat: cand(OBJ) })] },
  { nom: 'reprise : échec', suivi: { ilYa: 60000 }, lectures: [ligne('echec', { erreur: 'Plus de réponse.' })] },
  { nom: 'reprise : échec sans message', suivi: { ilYa: 60000 }, lectures: [ligne('echec', { erreur: null })] },
  { nom: 'reprise : annulée', suivi: { ilYa: 60000 }, lectures: [ligne('annulee')] },
  { nom: 'reprise : en attente, libre', suivi: { ilYa: 60000 }, ia: [{ __statut: 202, __corps: { suivi: ID_SUIVI, repris: true } }], lectures: [ligne('attente', { prise_le: null, maj_le: LIBRE })] },
  { nom: 'reprise : en attente, occupée', suivi: { ilYa: 60000 }, lectures: [ligne('attente')] },
  { nom: 'reprise : pas de ligne, récent', suivi: { ilYa: 60000 }, lectures: [null] },
  { nom: 'reprise : pas de ligne, ancien', suivi: { ilYa: 11 * 60000 }, lectures: [null] },
  { nom: 'reprise : trop vieille', suivi: { ilYa: 25 * 3600000 }, lectures: [] },
  { nom: 'reprise : lecture en erreur', suivi: { ilYa: 60000 }, lectures: [{ coupure: true }] },
  { nom: 'reprise : rien à reprendre', suivi: null, lectures: [] }
];

const ITEMS_PARTAGE = [
  { nom: 'partage : nouvel aliment', item: { name: 'Riz au curry maison', grams: 150, kcal: 195, p: 4.05, c: 42, f: 0.45 }, base: [], partages: [] },
  { nom: 'partage : même nom déjà partagé', item: { name: 'Riz au curry maison', grams: 150, kcal: 195, p: 4.05, c: 42, f: 0.45 }, base: [], partages: [{ id: 'p1', nom: 'riz au curry maison', code_barre: '' }] },
  { nom: 'partage : même nom dans la base', item: { name: 'Riz basmati', grams: 200, kcal: 260, p: 5.4, c: 56, f: 0.6 }, base: [{ code: 'A1', nom_fr: 'Riz basmati', energie_kcal: 130, proteines: 2.7, glucides: 28, lipides: 0.3 }], partages: [] },
  { nom: 'partage : même code-barres', item: { name: 'Skyr', grams: 100, kcal: 64, p: 11, c: 4, f: 0.2, code: '3017620422003' }, base: [], partages: [{ id: 'p2', nom: 'Skyr nature', code_barre: '3017620422003' }] },
  { nom: 'partage : code-barres, nouveau', item: { name: 'Skyr', grams: 100, kcal: 64, p: 11, c: 4, f: 0.2, code: '3017620422003' }, base: [{ code: 'A1', nom_fr: 'Riz basmati', code_barre: '999', energie_kcal: 130, proteines: 2.7, glucides: 28, lipides: 0.3 }], partages: [] },
  { nom: 'partage : nom avec % et _', item: { name: '100% jus_pur', grams: 250, kcal: 112.5, p: 1.75, c: 25, f: 0.5 }, base: [], partages: [] },
  { nom: 'partage : base en erreur', item: { name: 'Pomme', grams: 100, kcal: 52, p: 0.3, c: 14, f: 0.2 }, base: [], partages: [], erreurBase: true },
  { nom: 'partage : poids nul', item: { name: 'Pomme', grams: 0, kcal: 52, p: 0.3, c: 14, f: 0.2 }, base: [], partages: [] },
  { nom: 'partage : sans nom', item: { name: '', grams: 100, kcal: 52, p: 0.3, c: 14, f: 0.2 }, base: [], partages: [] },
  { nom: 'partage : recette (ingrédients)', item: { name: 'Gratin', grams: 300, kcal: 500, p: 20, c: 40, f: 25, ingredients: [{ nom: 'Pomme de terre', grammes: 200 }] }, base: [], partages: [] },
  { nom: 'partage : doublon (23505)', item: { name: 'Riz au curry maison', grams: 150, kcal: 195, p: 4.05, c: 42, f: 0.45 }, base: [], partages: [], doublon: true }
];

(async () => {
  const navigateur = await lancerNavigateur();
  const sortie = { analyses: [], choix: [], etats: [], reprises: [], partages: [] };
  let courant = null;   // le scénario en cours : { ia, lectures, demandes }
  try {
    const srv = reponsesParDefaut(creerFauxSupabase());
    srv.ajouterCompte(EMAIL, MOT_DE_PASSE, { id: ID, meta: { consentement: { conditions: 1, sante: true, le: '2026-01-01T00:00:00.000Z' } } });
    srv.fonctions.ia = () => {
      const r = courant && courant.ia.length ? courant.ia.shift() : undefined;
      if (r === undefined) return { __statut: 418, __corps: { erreur: 'scénario : plus de réponse prévue' } };
      return r;
    };
    const ctx = await navigateur.newContext({ viewport: { width: 393, height: 852 }, reducedMotion: 'reduce', serviceWorkers: 'block' });
    await ctx.route(/^https?:/, async r => {
      const req = r.request(), url = new URL(req.url());
      if (url.host === HOTE_APPLI) {
        const f = path.join(SOURCE, decodeURIComponent(url.pathname === '/' ? '/index.html' : url.pathname));
        if (f.startsWith(SOURCE + path.sep) && fs.existsSync(f)) return r.fulfill({ path: f });
        return r.fulfill({ status: 404, body: '' });
      }
      if (/\/npm\/chart\.js@/.test(url.href)) return r.fulfill({ path: CHART_JS, contentType: 'application/javascript', headers: { 'access-control-allow-origin': '*' } });
      if (/\/npm\/@supabase\/supabase-js@/.test(url.href)) return r.fulfill({ path: SUPABASE_JS, contentType: 'application/javascript', headers: { 'access-control-allow-origin': '*' } });
      if (url.host !== HOTE_SUPABASE) return r.abort();
      if (req.method() === 'OPTIONS') return srv.route(r);
      const chemin = url.pathname;
      const suivie = courant && (/^\/functions\/v1\/ia$/.test(chemin) || /^\/rest\/v1\/(analyses_ia|aliments_partages|aliments_base)$/.test(chemin));
      if (!suivie) return srv.route(r);
      let corps = null;
      try { corps = req.postDataJSON(); } catch (e) { corps = null; }
      const h = req.headers();
      const rec = { methode: req.method(), chemin, parametres: [...url.searchParams.entries()], corps,
        entetes: { authorization: /^Bearer \S+/.test(h.authorization || '') ? 'Bearer' : (h.authorization || null), apikey: h.apikey ? 'oui' : null, contentType: h['content-type'] || null, accept: h.accept || null, prefer: h.prefer || null, range: h.range || null } };
      courant.demandes.push(rec);
      // Les réponses prévues : la fonction « ia » par son script, la table par l'état voulu pour cette lecture.
      if (/analyses_ia$/.test(chemin) && req.method() === 'GET') {
        const etat = courant.lectures.length ? courant.lectures.shift() : courant.derniereLecture;
        courant.derniereLecture = etat;
        if (etat && etat.coupure) { rec.reponse = { coupure: true }; return r.abort('internetdisconnected'); }
        srv.table('analyses_ia').splice(0, Infinity, ...(etat ? [JSON.parse(JSON.stringify(etat))] : []));
      }
      if (courant.doublon && req.method() === 'POST' && /aliments_partages$/.test(chemin)) {
        const refus = { code: '23505', details: null, hint: null, message: 'duplicate key value violates unique constraint "aliments_partages_createur_nom_key"' };
        rec.reponse = { statut: 409, corps: refus };
        return r.fulfill({ status: 409, headers: { 'access-control-allow-origin': '*', 'content-type': 'application/json' }, body: JSON.stringify(refus) });
      }
      if (/functions\/v1\/ia$/.test(chemin)) {
        const prochaine = courant.ia[0];
        if (prochaine && prochaine.coupure) { courant.ia.shift(); rec.reponse = { coupure: true }; return r.abort('internetdisconnected'); }
      }
      return srv.route({
        request: () => req,
        fulfill: async rep => { rec.reponse = { statut: rep.status, corps: rep.body ? JSON.parse(rep.body) : null }; return r.fulfill(rep); },
        abort: async e => { rec.reponse = { coupure: true }; return r.abort(e); }
      });
    });
    await ctx.addInitScript(() => {
      try { if (!localStorage.getItem('installPopupVu')) localStorage.setItem('installPopupVu', String(Date.now())); } catch (e) {}
      // Comme dans l'app iPhone : Pro n'y est pas vendu.
      const module = nom => new Proxy({}, { get: (cible, methode) => (options) => Promise.resolve(window.__reponsesNatives && window.__reponsesNatives[nom + '.' + methode] !== undefined ? window.__reponsesNatives[nom + '.' + methode] : {}) });
      const natif = { plateforme: 'ios', version: 'test', disponible: () => true };
      ['App', 'Browser', 'Filesystem', 'Haptics', 'Keyboard', 'LocalNotifications', 'ScreenOrientation', 'Share', 'SplashScreen', 'StatusBar', 'KeepAwake', 'CapacitorBarcodeScanner',
        'Health', 'NativePurchases', 'Onglets', 'Scanner', 'ActiviteSeance', 'Resume', 'Entrainements', 'ConnexionWeb', 'IAApple', 'IALocale'].forEach(n => { natif[n] = module(n); });
      window.AppNatif = natif;
      window.__reponsesNatives = {};
    });
    const page = await ctx.newPage();
    const erreursPage = [];
    page.on('pageerror', e => erreursPage.push(e.message));
    await page.goto(`https://${HOTE_APPLI}/index.html`, { waitUntil: 'load' });
    await page.waitForFunction(() => typeof allerA === 'function' && typeof Chart !== 'undefined' && typeof ecranDemarrageAffiche === 'function' && !ecranDemarrageAffiche(), null, { timeout: 15000 });
    await page.evaluate(() => { connexionObligatoire = false; });
    await page.evaluate(async ([email, mdp]) => { const r = await supa.auth.signInWithPassword({ email, password: mdp }); if (r.error) throw r.error; }, [EMAIL, MOT_DE_PASSE]);
    await page.waitForFunction(e => sessionUtilisateur && sessionUtilisateur.email === e, EMAIL, { timeout: 15000 });
    // Sans bruit : les fenêtres et le décompte de la page ne gênent pas.
    await page.evaluate(([idSuivi]) => {
      document.querySelectorAll('.modal.show').forEach(m => m.classList.remove('show'));
      crypto.randomUUID = () => idSuivi;
      // La bibliothèque redemande d'elle-même une lecture après une coupure de réseau (trois fois, d'attentes de 1, 2 et 4 s) :
      // ce n'est pas l'affaire de l'appli, qui relit de toute façon un peu plus tard. Ici, une lecture = une demande.
      supa.rest.retry = false;
      window.informer = t => { (window.__infos = window.__infos || []).push(String(t)); return Promise.resolve(true); };
      window.afficherInfo = t => { (window.__infos = window.__infos || []).push(String(t)); };
    }, [ID_SUIVI]);

    const limite = (promesse, nom) => Promise.race([promesse, new Promise((ok, ko) => setTimeout(() => ko(new Error('scénario sans fin : ' + nom)), 25000))]);
    const preparer = async s => {
      process.stderr.write(s.nom + '\n');
      courant = { ia: (s.ia || []).slice(), lectures: (s.lectures || []).slice(), derniereLecture: null, demandes: [], doublon: !!s.doublon };
      srv.table('analyses_ia').splice(0, Infinity);
      await page.evaluate(([s, ID_SUIVI, MAINTENANT]) => {
        window.__infos = []; window.__relances = []; window.__confirmations = [];
        userProfile.accordIA = s.accord === false ? undefined : '2026-01-01T00:00:00.000Z';
        if (s.accord === false) delete userProfile.accordIA;
        window.confirmer = async m => { window.__confirmations.push(String(m)); return s.reponseAccord !== false; };
        iaServeur = s.etatIA ? Object.assign({}, s.etatIA) : { pret: true, pro: false, restant: 3, suivi: true };
        try { localStorage.removeItem('mc_ia_suivi'); localStorage.removeItem('mc_ia_une_reponse'); } catch (e) {}
        if (s.uneReponse) localStorage.setItem('mc_ia_une_reponse', GEMINI_MODEL);
        if (s.suiviLocal) localStorage.setItem('mc_ia_suivi', JSON.stringify({ id: s.suiviLocal.id, quand: Date.now() - s.suiviLocal.ilYa, desc: s.suiviLocal.desc, repas: s.suiviLocal.repas, date: s.suiviLocal.date }));
        if (s.suivi) localStorage.setItem('mc_ia_suivi', JSON.stringify({ id: ID_SUIVI, quand: Date.now() - s.suivi.ilYa, desc: 'riz', repas: 'lunch', date: '2026-12-08' }));
        analysePrete = null; analyseIA = null; clearTimeout(veilleSuiviIA);
        IA_DELAIS_RELANCE_MS = [20, 40, 60, 80]; IA_SUIVI_SONDAGE_MS = 30; IA_RELANCES_MAX_MS = 2500;
        const norm = t => String(t).replace(/dans \d+ s/, 'dans N s');
        window.direRelanceIA = (texte, note) => { const m = [texte == null ? null : norm(texte), note == null ? null : note]; const d = window.__relances[window.__relances.length - 1]; if (!d || d[0] !== m[0] || d[1] !== m[1]) window.__relances.push(m); };
        window.veillerSuiviIA = d => { (window.__veilles = window.__veilles || []).push(d === undefined ? 600 : d); };
        window.__veilles = [];
        window.invaliderHistorique && invaliderHistorique();
        void MAINTENANT;
      }, [s, ID_SUIVI, Date.now()]);
    };
    const bilan = s => ({ nom: s.nom, config: { etatIA: s.etatIA || null, accord: s.accord !== false, uneReponse: !!s.uneReponse, suiviLocal: s.suiviLocal || null, suivi: s.suivi || null, arretApres: s.arretApres || null, fermeApres: s.fermeApres || null },
      ia: s.ia || [], lectures: s.lectures || [], demandes: courant.demandes });

    // 1. L'état de l'IA du compte.
    for (const s of ETATS) {
      await preparer(s);
      const sans = await limite(page.evaluate(async () => { iaServeur = null; await verifierIAServeur(); return JSON.parse(JSON.stringify(iaServeur)); }), s.nom);
      sortie.etats.push(Object.assign(bilan(s), { resultat: sans }));
    }

    // 2. L'analyse d'un repas.
    for (const s of ANALYSES) {
      await preparer(s);
      const r = await limite(page.evaluate(async ([s, parts, contexte]) => {
        ouvrirModal('ai-modal', true);
        if (s.arretApres) setTimeout(() => arreterAnalyseIA(), s.arretApres);
        if (s.fermeApres) setTimeout(() => fermerModal('ai-modal'), s.fermeApres);
        const sortie = {};
        try { sortie.textes = await analyseIAEnLigne(parts, contexte); }
        catch (e) { sortie.erreur = { message: e.message, lisible: !!e.lisible, passagere: !!e.passagere, raisonCourte: e.raisonCourte || null, arret: !!e.arret, detachee: !!e.detachee, attenteMs: e.attenteMs || null, candidatsRefuses: !!e.candidatsRefuses, affiche: messageIA(e) }; }
        sortie.restant = iaServeur ? iaServeur.restant : null;
        const v = lireSuiviIA();
        sortie.suiviLocal = v ? { id: v.id, desc: v.desc, repas: v.repas, date: v.date } : null;
        sortie.relances = window.__relances; sortie.confirmations = window.__confirmations;
        sortie.accord = !!userProfile.accordIA;
        sortie.detachee = !!(analyseIA && analyseIA.detachee);
        sortie.veilles = window.__veilles;
        sortie.uneReponse = !!localStorage.getItem('mc_ia_une_reponse');
        fermerModal('ai-modal');
        return JSON.parse(JSON.stringify(sortie));
      }, [s, PARTS, CONTEXTE]), s.nom);
      await page.waitForTimeout(150);
      sortie.analyses.push(Object.assign(bilan(s), { resultat: r }));
    }

    // 3. Le choix de l'IA parmi les entrées de la base.
    for (const s of CHOIX) {
      await preparer(s);
      const r = await limite(page.evaluate(async () => {
        const sortie = {};
        try { sortie.reponse = await demanderChoixIA('Consigne du choix.', 'gemini'); } catch (e) { sortie.erreur = { message: e.message, lisible: !!e.lisible, passagere: !!e.passagere }; }
        sortie.restant = iaServeur ? iaServeur.restant : null; sortie.confirmations = window.__confirmations; sortie.accord = !!userProfile.accordIA;
        return JSON.parse(JSON.stringify(sortie));
      }), s.nom);
      sortie.choix.push(Object.assign(bilan(s), { resultat: r }));
    }

    // 4. Le retour dans l'appli d'une analyse restée au serveur.
    for (const s of REPRISES) {
      await preparer(s);
      const r = await limite(page.evaluate(async () => {
        await verifierSuiviIA();
        await new Promise(ok => setTimeout(ok, 120));
        const v = lireSuiviIA();
        return JSON.parse(JSON.stringify({ prete: analysePrete ? { id: analysePrete.suivi.id, desc: analysePrete.suivi.desc, resultat: analysePrete.resultat } : null,
          suiviLocal: v ? { id: v.id } : null, infos: window.__infos, veilles: window.__veilles }));
      }), s.nom);
      sortie.reprises.push(Object.assign(bilan(s), { resultat: r }));
    }

    // 5. Un aliment créé par l'IA rejoint la base d'aliments partagés.
    for (const s of ITEMS_PARTAGE) {
      await preparer(s);
      srv.table('aliments_base').splice(0, Infinity, ...s.base);
      srv.table('aliments_partages').splice(0, Infinity, ...s.partages);
      srv.etat.erreur500 = s.erreurBase ? /\/rest\/v1\/aliments_base/ : null;
      if (s.doublon) srv.etat.doublon = true; else srv.etat.doublon = false;
      const r = await limite(page.evaluate(async item => { alimentsDejaVerifies.clear(); schemaAliments = null; await enregistrerAlimentDansBase(item, 'ia'); return true; }, s.item), s.nom);
      srv.etat.erreur500 = null;
      sortie.partages.push(Object.assign(bilan(s), { item: s.item, resultat: r, creees: JSON.parse(JSON.stringify(srv.table('aliments_partages').filter(x => !s.partages.includes(x)))) }));
    }
    if (erreursPage.length) throw new Error('erreurs JavaScript dans la page : ' + erreursPage.join(' | '));
  } finally { await navigateur.close(); }
  let commit = 'inconnu';
  try { commit = require('child_process').execFileSync('git', ['-C', SOURCE, 'rev-parse', '--short', 'HEAD'], { encoding: 'utf8' }).trim(); } catch (e) {}
  fs.mkdirSync(SORTIE, { recursive: true });
  const fichier = path.join(SORTIE, 'ia-serveur.json');
  fs.writeFileSync(fichier, JSON.stringify(Object.assign({ appli_web: commit, idSuivi: ID_SUIVI }, sortie)) + '\n');
  const n = sortie.analyses.length + sortie.choix.length + sortie.etats.length + sortie.reprises.length + sortie.partages.length;
  const dem = [].concat(sortie.analyses, sortie.choix, sortie.etats, sortie.reprises, sortie.partages).reduce((t, s) => t + s.demandes.length, 0);
  console.log(`${n} scénarios (${sortie.analyses.length} analyses, ${sortie.choix.length} choix, ${sortie.etats.length} états, ${sortie.reprises.length} reprises, ${sortie.partages.length} partages), ${dem} demandes `
    + `(appli web ${commit}) → ${path.relative(process.cwd(), fichier)} (${Math.round(fs.statSync(fichier).size / 1024)} Ko)`);
})().catch(e => { console.error(e); process.exit(1); });
