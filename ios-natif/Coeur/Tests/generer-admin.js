#!/usr/bin/env node
/* L'Administration du cœur Swift (Admin.swift, AdminAliments.swift), vérifiée contre celle de l'appli web : « il y a
   5 min » (`depuisAdmin`), le nom d'un compte, son étiquette, la liste des comptes filtrée et triée
   (`rafraichirListeComptes`), les erreurs regroupées (`groupesErreursAdmin`) et leur résumé, le détail d'une entrée du
   journal (`lignesDetailJournal`), l'analyse des doublons d'aliments (`analyserDoublons`, `doublonsARetirer`), un
   fichier importé (`structureValide`, `assainirJourneeImport`), le libellé d'une version.

   À relancer quand l'Administration change dans l'appli web :
     node ios-natif/Coeur/Tests/generer-admin.js <dossier du dépôt mon-coach> [cas] */
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const CAS = Number(process.argv[3] || 300);
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const MAINTENANT = Date.UTC(2026, 11, 8, 10, 30, 15);

(async () => {
  let g = 0x6d2b79f5;
  const alea = () => { g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; return g / 4294967296; };
  const choix = l => l[Math.floor(alea() * l.length)];
  const entier = (a, b) => a + Math.floor(alea() * (b - a + 1));
  const { lancerNavigateur, ouvrirAppli } = require(path.join(SOURCE, 'tests', 'outils.js'));
  const navigateur = await lancerNavigateur();
  const sortie = {};
  try {
    const { page, erreurs } = await ouvrirAppli(navigateur, { horloge: MAINTENANT });
    sortie.fuseau = await page.evaluate(() => Intl.DateTimeFormat().resolvedOptions().timeZone);
    sortie.maintenant = MAINTENANT;

    // « il y a … » : des instants autour de maintenant, en nombre, en chiffres, en date ISO.
    const ecarts = [0, 30e3, 59e3, 61e3, 5.4 * 60e3, 29.6 * 60e3, 59 * 60e3, 61 * 60e3, 3.2 * 3600e3, 9.9 * 3600e3, 10.6 * 3600e3, 11 * 3600e3, 26 * 3600e3,
      2 * 864e5, 6.5 * 864e5, 29 * 864e5, 31 * 864e5, 46 * 864e5, 200 * 864e5, 364 * 864e5, 366 * 864e5, 800 * 864e5, -5 * 60e3];
    const instants = [];
    for (const e of ecarts) {
      const ms = MAINTENANT - e;
      instants.push(ms, String(ms), new Date(ms).toISOString(), new Date(ms).toISOString().replace('Z', '+00:00').replace(/\.\d+/, '.123456'));
    }
    instants.push(null, '', 0, 'pas une date');
    sortie.depuis = await page.evaluate(l => l.map(t => ({ t, attendu: depuisAdmin(t) })), instants);

    sortie.versions = await page.evaluate(() => ['2026-12-07', '2026-01-31T10:00', 'v3', '2025-06-15'].map(v => ({ v, court: libelleVersion(v, true), long: libelleVersion(v, false) })));

    // Des comptes : nom, étiquette, liste filtrée et triée.
    const ids = Array.from({ length: 14 }, (_, i) => `c${i}-0000-4000-8000-0000000000${String(i).padStart(2, '0')}`);
    const pseudos = ['lea.muscu', 'tom_fit', 'Sam.Run', 'zoé', 'max', null, null, 'alexfit'];
    const listes = [];
    for (let k = 0; k < 40; k++) {
      const comptes = ids.slice(0, entier(0, ids.length)).map((id, i) => {
        const c = { utilisateur: id };
        if (alea() < 0.85) c.email = choix(['lea', 'tom', 'sam', 'zoe', 'max', 'ines', 'noe']) + i + '@exemple.fr';
        const p = choix(pseudos);
        if (p) c.pseudo = p + (alea() < 0.3 ? i : '');
        if (alea() < 0.15) c.statut = 'suspendu'; else if (alea() < 0.12) c.statut = 'supprime';
        if (alea() < 0.85) c.maj = MAINTENANT - Math.floor(alea() * 80 * 864e5);
        if (alea() < 0.1) c.maj = choix([0, null]);
        c.cree_le = new Date(MAINTENANT - Math.floor(alea() * 30 * 864e5)).toISOString();
        c.derniere_connexion = new Date(MAINTENANT - Math.floor(alea() * 10 * 864e5)).toISOString();
        c.nb_journees = entier(0, 300);
        return c;
      });
      const moi = comptes.length && alea() < 0.7 ? choix(comptes).utilisateur : 'personne';
      const signales = {};
      comptes.forEach(c => { if (alea() < 0.15) signales[c.utilisateur] = entier(1, 3); });
      const enSeance = comptes.filter(c => c.pseudo && alea() < 0.2).map(c => c.pseudo.toLowerCase());
      const recherche = alea() < 0.5 ? '' : choix(['lea', '@tom', 'TOM', '@@sam', 'exemple', ' zo ', '@', 'c3-', 'xyz', 'fit']);
      const filtre = choix(['tous', 'tous', 'actif', 'inactif', 'suspendu', 'supprime']);
      const complete = alea() < 0.3;
      listes.push({ comptes, moi, signales, enSeance, recherche, filtre, complete });
    }
    sortie.comptes = await page.evaluate(listes => listes.map(cas => {
      adminComptes = {};
      cas.comptes.forEach(c => { adminComptes[c.utilisateur] = JSON.parse(JSON.stringify(c)); });
      sessionUtilisateur = { id: cas.moi, email: 'admin@exemple.fr' };
      signalementsParCompte = cas.signales;
      comptesEnSeanceAdmin = new Set(cas.enSeance);
      filtreStatutAdmin = cas.filtre;
      adminListeComplete = cas.complete;
      document.getElementById('admin-recherche').value = cas.recherche;
      rafraichirListeComptes();
      const liste = document.getElementById('admin-liste-comptes');
      const montres = [...liste.querySelectorAll('[data-compte]')].map(b => b.dataset.compte);
      const voir = liste.querySelector('.adm-voir');
      const etiquettes = cas.comptes.map(c => {
        const d = document.createElement('div');
        d.innerHTML = etiquetteCompteAdmin(c, c.utilisateur === cas.moi);
        const el = d.firstElementChild;
        const sorte = el.classList.contains('adm-droite') ? 'droite' : ([...el.classList].find(x => x.startsWith('adm-chip--')) || '').replace('adm-chip--', '');
        return { texte: el.textContent, sorte };
      });
      return { ...cas, montres, voir: voir ? voir.textContent : null, etat: document.getElementById('admin-etat').textContent,
        noms: cas.comptes.map(nomCompteAdmin), inactifs: cas.comptes.map(estInactif), etiquettes };
    }), listes);

    // Les erreurs des appareils, regroupées, et leur résumé.
    const messages = ['pas de réponse du serveur', 'Cannot read properties of undefined', 'Quota dépassé', ''];
    const casErreurs = [];
    for (let k = 0; k < 40; k++) {
      const lignes = Array.from({ length: entier(0, 14) }, (_, i) => {
        const e = { id: i, cree_le: new Date(MAINTENANT - Math.floor(alea() * 7 * 864e5)).toISOString(), utilisateur: choix(ids.slice(0, 5)) };
        if (alea() < 0.9) e.type = choix(['synchro', 'js', 'ia', 'photo']);
        if (alea() < 0.95) e.message = choix(messages);
        if (alea() < 0.3) e.regle_le = new Date(MAINTENANT - 3600e3).toISOString();
        if (alea() < 0.7) e.appareil = choix(['iPhone · Safari', 'Mac · Chrome', 'iPhone · app native']);
        if (alea() < 0.6) e.ecran = choix(['repas', 'seance', 'stats', 'autre']);
        if (alea() < 0.6) e.version = choix(['2026-12-07', '2026-11-20', '2026-12-11']);
        if (alea() < 0.2) e.detail = 'trace ' + i;
        return e;
      }).sort((a, b) => String(b.cree_le).localeCompare(String(a.cree_le)));
      casErreurs.push({ lignes });
    }
    sortie.erreurs = await page.evaluate(({ cas, ids }) => {
      adminComptes = {};
      ids.slice(0, 3).forEach((id, i) => { adminComptes[id] = { utilisateur: id, email: 'compte' + i + '@exemple.fr', pseudo: i === 1 ? 'tom_fit' : undefined }; });
      return cas.map(c => {
        const groupes = groupesErreursAdmin(JSON.parse(JSON.stringify(c.lignes)));
        erreursLignes = JSON.parse(JSON.stringify(c.lignes));
        rendreErreursAdmin();
        let copie = null;
        const avant = copierTexteAdmin;
        copierTexteAdmin = t => { copie = t; };
        if (groupes.length) copierDetailErreurAdmin(groupes[0]);
        copierTexteAdmin = avant;
        return { lignes: c.lignes, groupes: groupes.map(x => ({ type: x.type, message: x.message, ouvertes: x.ouvertes.map(e => e.id) })),
          resume: document.getElementById('erreurs-resume').textContent, detail: copie };
      });
    }, { cas: casErreurs, ids });

    // Le détail d'une entrée du journal. Il passe par une colonne jsonb du serveur, qui range les clés à sa façon
    // (les plus courtes d'abord, puis octet par octet) : le site les affiche dans cet ordre.
    const jsonb = v => Array.isArray(v) ? v.map(jsonb) : v && typeof v === 'object'
      ? Object.fromEntries(Object.keys(v).sort((a, b) => Buffer.byteLength(a) - Buffer.byteLength(b) || Buffer.compare(Buffer.from(a), Buffer.from(b))).map(k => [k, jsonb(v[k])])) : v;
    const actions = ['suspendre', 'aliment_modifie', 'u_recette_creee', 'inconnue', 'effacer'];
    const entrees = [];
    for (let k = 0; k < 40; k++) {
      const e = { id: k, action: choix(actions), fait_le: new Date(MAINTENANT - Math.floor(alea() * 40 * 864e5)).toISOString(), origine: choix(['admin', 'utilisateur']) };
      if (alea() < 0.7) e.fait_par = 'admin@exemple.fr';
      if (e.origine === 'utilisateur' && alea() < 0.8) e.email = 'lea@exemple.fr';
      if (alea() < 0.7) e.cible_libelle = choix(['lea@exemple.fr', 'Skyr', '']);
      if (alea() < 0.6) e.cible_id = choix([ids[0], ids[1], '41']);
      if (alea() < 0.4) e.motif = choix(['Spam', '']);
      const d = alea();
      if (d < 0.3) e.detail = jsonb({ createur: 'lea@exemple.fr', avant: { nom: 'Skyr', kcal100: 64, code_barre: '' }, apres: { nom: 'Skyr nature', kcal100: 64, code_barre: '301' } });
      else if (d < 0.45) e.detail = JSON.stringify(jsonb({ resultat: choix(['ajoute', 'existe']), ingredients: [{ nom: 'Avoine', grammes: 80 }, 'sel'] }));
      else if (d < 0.55) e.detail = '3 journées';
      else if (d < 0.6) e.detail = jsonb({ avant: { a: 1 }, apres: { a: 1 } });
      if (alea() < 0.2) e.extra = choix(['valeur', 12, { x: 1 }]);
      entrees.push(e);
    }
    sortie.journal = await page.evaluate(({ entrees, ids }) => {
      adminComptes = {};
      adminComptes[ids[0]] = { utilisateur: ids[0], email: 'lea@exemple.fr' };
      return entrees.map(e => ({ entree: e, lignes: lignesDetailJournal(e),
        date: new Date(e.fait_le).toLocaleString('fr-FR', { day: '2-digit', month: '2-digit', year: '2-digit', hour: '2-digit', minute: '2-digit' }),
        titre: LIBELLES_ACTION[e.action] || e.action }));
    }, { entrees, ids });

    // Les doublons d'aliments.
    const noms = ['Poulet blanc', 'Blanc de poulet', 'Poulets blancs', 'Skyr', 'skyr', 'Skyr nature', 'Riz basmati', 'Riz  basmati', 'Pain de mie', 'Mie de pain', 'Pâtes', 'Pates', 'Lait', 'Le lait'];
    const casDoublons = [];
    for (let k = 0; k < CAS; k++) {
      const lignes = Array.from({ length: entier(0, 12) }, (_, i) => {
        const base = alea() < 0.45;
        const kcal = choix([100, 102, 130, 64, 0, 380]);
        const l = { table: base ? 'base' : 'partage', id: base ? (alea() < 0.5 ? 'b' + i : 1000 + i) : 500 + i, nom: choix(noms), code: alea() < 0.35 ? choix(['301', '302', '3017', '']) : '',
          kcal, p: choix([2.7, 3, 23, 11]), c: choix([28, 28.5, 0, 4]), f: choix([0.3, 1.8, 0.2, 2]) };
        if (!base) { l.valide = alea() < 0.6; l.cree_le = choix(['2026-11-01T10:00:00Z', '2026-12-01T10:00:00Z', '']); }
        return l;
      });
      casDoublons.push(lignes);
    }
    sortie.doublons = await page.evaluate(cas => cas.map(lignes => {
      const groupes = analyserDoublons(JSON.parse(JSON.stringify(lignes)));
      const cle = l => l.table + ':' + l.id;
      return { lignes, groupes: groupes.map(gr => ({ type: gr.type, identiques: gr.identiques, lignes: gr.lignes.map(cle) })), aRetirer: doublonsARetirer(groupes).map(cle),
        cles: lignes.map(l => cleProcheAliment(l.nom)) };
    }), casDoublons);

    // Un fichier importé.
    const casImport = [];
    for (let k = 0; k < 60; k++) {
      const forme = alea();
      let appData;
      if (forme < 0.1) appData = choix([null, [], 'texte', 3]);
      else {
        appData = {};
        for (let j = 0; j < entier(0, 4); j++) {
          const jour = choix(['2026-12-01', '2026-12-02', '2026-1-3', 'demain', '2026-11-30']);
          const d = alea();
          if (d < 0.08) { appData[jour] = choix([null, [], 'x']); continue; }
          const journee = { weight: choix([72.4, null, '71']) };
          if (alea() < 0.85) journee.meals = alea() < 0.08 ? choix([[], 'x']) : { breakfast: alea() < 0.1 ? 'x' : [{ name: choix(['Skyr', '', null, 12]), grams: choix([150, '200', -5, 1e9, 'abc']), kcal: 96, p: 16, c: 6, f: 0.3,
            unite: choix(['ml', 'g', 'kg', undefined]), code: choix([undefined, null, '3017', 3017, 'x'.repeat(80)]), extra: 'jeté' }], lunch: [] };
          if (alea() < 0.5) journee.workouts = alea() < 0.1 ? 'x' : [{ type: choix(['Course', null, 7]), time: choix([30, 2000, '45', -1]), source: choix([undefined, 'sante', null]), nom: choix([undefined, 'Footing']), seriesFaites: choix([undefined, 12, 'x']) }];
          appData[jour] = journee;
        }
      }
      casImport.push(appData);
    }
    sortie.import = await page.evaluate(cas => cas.map(appData => ({ appData, valide: structureValide(appData),
      assainies: appData && typeof appData === 'object' && !Array.isArray(appData) && structureValide(appData)
        ? Object.fromEntries(Object.keys(appData).map(j => [j, JSON.parse(JSON.stringify(assainirJourneeImport(appData[j])))])) : null })), casImport);

    if (erreurs.length) throw new Error('erreurs JavaScript dans la page : ' + erreurs.join(' | '));
  } finally { await navigateur.close(); }
  fs.mkdirSync(SORTIE, { recursive: true });
  fs.writeFileSync(path.join(SORTIE, 'admin.json'), JSON.stringify(sortie) + '\n');
  console.log(`${sortie.depuis.length} instants, ${sortie.comptes.length} listes de comptes, ${sortie.erreurs.length} lots d'erreurs, ${sortie.journal.length} entrées, ${sortie.doublons.length} analyses de doublons, ${sortie.import.length} imports`);
})().catch(e => { console.error(e); process.exit(1); });
