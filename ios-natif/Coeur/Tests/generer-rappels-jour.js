#!/usr/bin/env node
/* Les rappels du téléphone du cœur Swift, vérifiés contre ceux de l'appli web.
   Pour les 7 prochains jours, l'appli programme des notifications : protéines en retard, hydratation sous la moitié,
   séance prévue (une heure avant, puis si elle n'est pas faite), pesée après une semaine, série de jours notés en danger.
   Leur texte vient de ce qui est noté au moment du calcul. Ce script reprend les comptes de `calculs.json` (ceux que
   `generer-calculs.js` a tirés au hasard : repas, pesées, programmes, séances passées, sous trois fuseaux), leur donne des
   réglages de rappels et une heure du jour au hasard, et note ce que `rappelsPrevus` de l'appli web programme.
   Le cœur Swift (Rappels.swift) doit en programmer exactement les mêmes (RappelsTests).

   (Le rappel du défi de la semaine suit le passe de saison : Saison.swift, vérifié par generer-saison.js.)

   À relancer quand ces rappels changent dans l'appli web, après generer-calculs.js :
     node ios-natif/Coeur/Tests/generer-rappels-jour.js <dossier du dépôt mon-coach> [rappels par fuseau]
   (le dépôt mon-coach doit avoir ses dépendances : npm ci). */
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const PAR_FUSEAU = Number(process.argv[3] || 90);
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const FUSEAUX = ['UTC', 'Europe/Paris', 'America/New_York'];
const calculs = JSON.parse(fs.readFileSync(path.join(SORTIE, 'calculs.json'), 'utf8'));

async function dansLaPage([monde, reglages, ancre]) {
  const copie = v => v === undefined ? null : JSON.parse(JSON.stringify(v));
  appData = assainirJournees(copie(monde.journees));
  userProfile = assainirProfil(copie(monde.profil)) || { height: 175, age: 25, gender: 'm', weight: 70 };
  musculationProgrammes = copie(monde.programmes).map(assainirProgramme).filter(Boolean);
  musculationHistorique = copie(monde.seances).map(assainirSeance).filter(Boolean);
  musculationSessionActive = null;
  cacheHabitudesSeance = null; cacheHabitudesProgrammes = null;
  if (typeof invaliderHistorique === 'function') invaliderHistorique(); else invaliderAjustement();
  localStorage.setItem(RAPPELS_LS, JSON.stringify(reglages));
  if (ancre) localStorage.setItem(RAPPEL_PESEE_LS, ancre); else localStorage.removeItem(RAPPEL_PESEE_LS);
  // Un compte sans Pro (Pro est en place sur le serveur et ce compte ne l'a pas) : pas d'ajustement d'après la balance, donc
  // un autre seuil de « journée notée » dans le passe de saison.
  const etatAvant = etatPro, sessionAvant = sessionUtilisateur;
  PRO_EN_VENTE_APP = true;
  if (!monde.accesPro) { sessionUtilisateur = sessionUtilisateur || { id: 'u1', email: 'moi@exemple.test' }; etatPro = { systeme: true, utilisateur: sessionUtilisateur.id, abonnement: null }; }
  if (accesPro() !== monde.accesPro) throw new Error('accès Pro : ' + accesPro() + ' au lieu de ' + monde.accesPro);
  memoSaisonsPassees = null; localStorage.removeItem(DEFIS_GAGNES_LS);
  if (typeof invaliderHistorique === 'function') invaliderHistorique(); else invaliderAjustement();
  const prevus = rappelsPrevus().map(p => ({ id: p.id, at: p.at.getTime(), titre: p.titre, texte: p.texte, type: p.type, date: p.date }));
  etatPro = etatAvant; sessionUtilisateur = sessionAvant; PRO_EN_VENTE_APP = false;
  return { prevus, ancreApres: localStorage.getItem(RAPPEL_PESEE_LS) };
}

(async () => {
  const sorties = [];
  let commit = 'inconnu';
  let g = 0x1f123bb5;
  const alea = () => { g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; return g / 4294967296; };
  const entier = (a, b) => a + Math.floor(alea() * (b - a + 1));
  const choix = l => l[entier(0, l.length - 1)];
  const chance = p => alea() < p;
  const HEURES = ['06:00', '07:30', '08:00', '12:00', '16:00', '18:00', '20:30', '21:45', '23:59', 'abc', '7:00', null];
  const decalage = (jour, n) => new Date(Date.UTC(...jour.split('-').map((x, i) => i === 1 ? Number(x) - 1 : Number(x))) + n * 864e5).toISOString().slice(0, 10);
  for (const fuseau of FUSEAUX) {
    process.env.TZ = fuseau;
    const { lancerNavigateur, ouvrirAppli } = require(path.join(SOURCE, 'tests', 'outils.js'));
    const navigateur = await lancerNavigateur();
    try {
      const { page, erreurs } = await ouvrirAppli(navigateur, { natif: true, horloge: Date.UTC(2026, 11, 8, 11, 0) });
      const fuseauVu = await page.evaluate(() => Intl.DateTimeFormat().resolvedOptions().timeZone);
      if (fuseauVu !== fuseau) throw new Error(`le navigateur est à l'heure de ${fuseauVu}, pas de ${fuseau}`);
      const mondes = calculs.mondes.map((m, i) => [m, i]).filter(([m]) => m.fuseau === fuseau);
      for (let k = 0; k < PAR_FUSEAU; k++) {
        const [monde, rang] = mondes[k % mondes.length];
        const reglages = {};
        ['proteines', 'seance', 'pesee', 'eau', 'avant', 'serie', 'defi'].forEach(t => { reglages[t] = { on: chance(0.65), heure: choix(HEURES) }; if (reglages[t].heure === null) delete reglages[t].heure; });
        if (chance(0.1)) Object.keys(reglages).forEach(t => { reglages[t].on = true; });
        const auj = monde.aujourdHui;
        const heure = choix(['05:00', '07:00', '07:59', '08:00', '08:01', '09:30', '12:00', '15:59', '16:00', '17:30', '19:00', '20:29', '20:30', '21:00', '23:30']);
        const instant = await page.evaluate(([d, h]) => new Date(d + 'T' + h + ':00').getTime(), [auj, heure]);
        await page.clock.setFixedTime(instant);
        const ancre = chance(0.5) ? null : decalage(auj, choix([-10, -3, -1, 0, 1, 3, 6, 7, 12]));
        const r = await page.evaluate(dansLaPage, [monde, reglages, ancre]);
        sorties.push({ fuseau, monde: rang, maintenant: instant, reglages, ancre, prevus: r.prevus, ancreApres: r.ancreApres });
        if (erreurs.length) throw new Error(`rappel ${sorties.length}, erreurs JavaScript dans la page : ` + erreurs.join(' | '));
      }
    } finally { await navigateur.close(); }
  }
  try { commit = require('child_process').execFileSync('git', ['-C', SOURCE, 'rev-parse', '--short', 'HEAD'], { encoding: 'utf8' }).trim(); } catch (e) {}
  fs.mkdirSync(SORTIE, { recursive: true });
  const fichier = path.join(SORTIE, 'rappels-jour.json');
  fs.writeFileSync(fichier, JSON.stringify({ appli_web: commit, appli_calculs: calculs.appli_web, rappels: sorties }) + '\n');
  const par = {};
  sorties.forEach(s => s.prevus.forEach(p => { par[p.type] = (par[p.type] || 0) + 1; }));
  console.log(`${sorties.length} jeux de réglages, ${sorties.reduce((n, s) => n + s.prevus.length, 0)} rappels programmés (${Object.entries(par).map(([t, n]) => t + ' × ' + n).join(', ')}) (appli web ${commit}) → `
    + `${path.relative(process.cwd(), fichier)} (${Math.round(fs.statSync(fichier).size / 1024)} Ko)`);
})().catch(e => { console.error(e); process.exit(1); });
