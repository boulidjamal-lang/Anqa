#!/usr/bin/env node
/* Le passe de saison du cœur Swift (Saison.swift), vérifié contre celui de l'appli web : l'XP de la saison, le palier, ce
   que chaque geste a rapporté, les trois défis de la semaine, les jours qui restent, les saisons passées et leurs paliers.
   Ce script reprend les comptes de `calculs.json` (ceux que `generer-calculs.js` a tirés au hasard : repas, pesées,
   séances de muscu et de cardio, sous trois fuseaux), avance l'horloge de la page de 0 à 150 jours après leur « aujourd'hui »
   (pour que des saisons se terminent, que des semaines passent d'une saison à l'autre) et note ce que `passeSaison`,
   `saisonsPassees` et `palierMax` de l'appli web rendent.

   À relancer quand le passe de saison change dans l'appli web, après generer-calculs.js :
     node ios-natif/Coeur/Tests/generer-saison.js <dossier du dépôt mon-coach> [cas par fuseau]
   (le dépôt mon-coach doit avoir ses dépendances : npm ci). */
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const PAR_FUSEAU = Number(process.argv[3] || 120);
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const FUSEAUX = ['UTC', 'Europe/Paris', 'America/New_York'];
const calculs = JSON.parse(fs.readFileSync(path.join(SORTIE, 'calculs.json'), 'utf8'));

async function dansLaPage([monde]) {
  const copie = v => v === undefined ? null : JSON.parse(JSON.stringify(v));
  appData = assainirJournees(copie(monde.journees));
  userProfile = assainirProfil(copie(monde.profil)) || { height: 175, age: 25, gender: 'm', weight: 70 };
  musculationProgrammes = copie(monde.programmes).map(assainirProgramme).filter(Boolean);
  musculationHistorique = copie(monde.seances).map(assainirSeance).filter(Boolean);
  musculationSessionActive = null;
  cacheHabitudesSeance = null; cacheHabitudesProgrammes = null;
  localStorage.removeItem(DEFIS_GAGNES_LS);
  memoSaisonsPassees = null;
  // Un compte sans Pro (Pro est en place sur le serveur et ce compte ne l'a pas) : pas d'ajustement d'après la balance.
  const etatAvant = etatPro, sessionAvant = sessionUtilisateur;
  if (!monde.accesPro) { sessionUtilisateur = sessionUtilisateur || { id: 'u1', email: 'moi@exemple.test' }; etatPro = { systeme: true, utilisateur: sessionUtilisateur.id, abonnement: null }; }
  if (accesPro() !== monde.accesPro) throw new Error('accès Pro : ' + accesPro() + ' au lieu de ' + monde.accesPro);
  if (typeof invaliderHistorique === 'function') invaliderHistorique(); else invaliderAjustement();
  const p = passeSaison();
  const passees = saisonsPassees().map(x => ({ id: x.id, palier: x.palier, xp: x.xp }));
  const palierMaxi = palierMax(p);
  etatPro = etatAvant; sessionUtilisateur = sessionAvant;
  return {
    aujourdHui: todayStr(),
    saison: p.saison.id, debut: p.saison.debut, fin: p.saison.fin, nom: p.saison.nom,
    xp: p.xp, palier: p.palier, detail: p.detail, reste: p.reste,
    semaine: p.semaine ? p.semaine.map(d => ({ cle: d.cle, nom: d.nom, but: d.but, fait: d.fait, ok: d.ok })) : null,
    passees, palierMax: palierMaxi
  };
}

(async () => {
  const sorties = [];
  let commit = 'inconnu';
  let g = 0x2b7e1516;
  const alea = () => { g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; return g / 4294967296; };
  const entier = (a, b) => a + Math.floor(alea() * (b - a + 1));
  const decalage = (jour, n) => new Date(Date.UTC(...jour.split('-').map((x, i) => i === 1 ? Number(x) - 1 : Number(x))) + n * 864e5).toISOString().slice(0, 10);
  for (const fuseau of FUSEAUX) {
    process.env.TZ = fuseau;
    const { lancerNavigateur, ouvrirAppli } = require(path.join(SOURCE, 'tests', 'outils.js'));
    const navigateur = await lancerNavigateur();
    try {
      const { page, erreurs } = await ouvrirAppli(navigateur, { horloge: Date.UTC(2026, 11, 8, 11, 0) });
      const fuseauVu = await page.evaluate(() => Intl.DateTimeFormat().resolvedOptions().timeZone);
      if (fuseauVu !== fuseau) throw new Error(`le navigateur est à l'heure de ${fuseauVu}, pas de ${fuseau}`);
      const mondes = calculs.mondes.map((m, i) => [m, i]).filter(([m]) => m.fuseau === fuseau);
      for (let k = 0; k < PAR_FUSEAU; k++) {
        const [monde, rang] = mondes[k % mondes.length];
        // Les premiers cas à l'« aujourd'hui » du compte, les autres plus tard dans l'année.
        const avance = k < mondes.length ? 0 : [0, 1, 6, 7, 13, 14, 25, 40, 55, 56, 61, 62, 70, 90, 118, 119, 150][entier(0, 16)];
        const auj = decalage(monde.aujourdHui, avance);
        const instant = await page.evaluate(d => new Date(d + 'T10:00:00').getTime(), auj);
        await page.clock.setFixedTime(instant);
        const r = await page.evaluate(dansLaPage, [monde]);
        if (r.aujourdHui !== auj) throw new Error(`l'horloge de la page dit ${r.aujourdHui}, pas ${auj}`);
        sorties.push({ fuseau, monde: rang, aujourdHui: auj, ...r });
        if (erreurs.length) throw new Error(`cas ${sorties.length}, erreurs JavaScript dans la page : ` + erreurs.join(' | '));
      }
    } finally { await navigateur.close(); }
  }
  try { commit = require('child_process').execFileSync('git', ['-C', SOURCE, 'rev-parse', '--short', 'HEAD'], { encoding: 'utf8' }).trim(); } catch (e) {}
  fs.mkdirSync(SORTIE, { recursive: true });
  const fichier = path.join(SORTIE, 'saison.json');
  fs.writeFileSync(fichier, JSON.stringify({ appli_web: commit, appli_calculs: calculs.appli_web, cas: sorties }) + '\n');
  const palier = sorties.filter(s => s.palier > 0).length, defis = sorties.reduce((n, s) => n + (s.semaine || []).filter(d => d.ok).length, 0);
  const avecPassees = sorties.filter(s => s.passees.length).length;
  console.log(`${sorties.length} cas, ${palier} avec un palier, ${defis} défis réussis, ${avecPassees} avec des saisons passées (appli web ${commit}) → `
    + `${path.relative(process.cwd(), fichier)} (${Math.round(fs.statSync(fichier).size / 1024)} Ko)`);
})().catch(e => { console.error(e); process.exit(1); });
