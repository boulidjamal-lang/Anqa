#!/usr/bin/env node
/* Les cartes du haut de l'écran Repas du cœur Swift (CartesRepas.swift), vérifiées contre celles de l'appli web : l'anneau de
   chaque jour de la semaine (`anneauJourHTML`), la carte « Pas du jour » (`cartePasHTML`) et la carte « Poids »
   (`carteStatsPoidsHTML`). Ce script reprend les comptes de `calculs.json` (ceux que `generer-calculs.js` a tirés au hasard),
   choisit un jour affiché et note ce que les fonctions de l'appli web rendent.

   À relancer quand ces cartes changent dans l'appli web, après generer-calculs.js :
     node ios-natif/Coeur/Tests/generer-cartes-repas.js <dossier du dépôt mon-coach> [cas par fuseau]
   (le dépôt mon-coach doit avoir ses dépendances : npm ci). */
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const PAR_FUSEAU = Number(process.argv[3] || 80);
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const FUSEAUX = ['UTC', 'Europe/Paris', 'America/New_York'];
const calculs = JSON.parse(fs.readFileSync(path.join(SORTIE, 'calculs.json'), 'utf8'));

async function dansLaPage([monde, decale, graine]) {
  const copie = v => v === undefined ? null : JSON.parse(JSON.stringify(v));
  appData = assainirJournees(copie(monde.journees));
  userProfile = assainirProfil(copie(monde.profil)) || { height: 175, age: 25, gender: 'm', weight: 70 };
  musculationProgrammes = copie(monde.programmes).map(assainirProgramme).filter(Boolean);
  musculationHistorique = copie(monde.seances).map(assainirSeance).filter(Boolean);
  musculationSessionActive = null;
  cacheHabitudesSeance = null; cacheHabitudesProgrammes = null;
  const etatAvant = etatPro, sessionAvant = sessionUtilisateur;
  if (!monde.accesPro) { sessionUtilisateur = sessionUtilisateur || { id: 'u1', email: 'moi@exemple.test' }; etatPro = { systeme: true, utilisateur: sessionUtilisateur.id, abonnement: null }; }
  if (typeof invaliderHistorique === 'function') invaliderHistorique(); else invaliderAjustement();
  const auj = todayStr();
  currentDate = shiftDate(auj, -decale);
  // Des pas posés sur des jours existants (les comptes tirés au hasard en ont peu) : notés pour que Swift les pose aussi.
  const pasInjectes = {};
  let g = graine >>> 0 || 1;
  const alea = () => { g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; return g / 4294967296; };
  if (graine) {
    Object.keys(appData).filter(d => d <= currentDate && d > shiftDate(currentDate, -35)).forEach(d => {
      if (alea() < 0.45) { const n = Math.floor(alea() * 15000); pasInjectes[d] = n; appData[d].steps = n; }
    });
  }
  const lire = html => { const d = document.createElement('div'); d.innerHTML = html; return d; };
  const texte = (d, s) => { const e = d.querySelector(s); return e ? e.textContent : null; };
  // Les anneaux des jours autour du jour affiché.
  const parts = [];
  for (let i = -14; i <= 3; i++) { const d = shiftDate(currentDate, i); parts.push([d, anneauJourHTML(d).part]); }
  // Les pas.
  const pas = lire(cartePasHTML());
  const pasDu = d => Math.max(0, Math.round(Number(appData[d] && appData[d].steps) || 0));
  const barres = []; for (let i = 29; i >= 0; i--) barres.push(pasDu(decalerJours(currentDate, -i)));
  // Le poids (toujours celui d'aujourd'hui).
  const poids = lire(carteStatsPoidsHTML());
  const pesees = Object.keys(appData).filter(d => d <= auj && Number(appData[d] && appData[d].weight) > 0).sort().map(d => [d, Number(appData[d].weight)]);
  const courbe = []; if (pesees.length) for (let i = 20; i >= 0; i--) courbe.push(tendancePoidsAu(pesees, decalerJours(auj, -i)));
  etatPro = etatAvant; sessionUtilisateur = sessionAvant;
  return {
    aujourdHui: auj, jour: currentDate, pasInjectes, parts,
    pas: { valeur: texte(pas, '.carte-stats-valeur b'), unite: texte(pas, '.carte-stats-valeur span'), ligne: texte(pas, '.carte-stats-ligne'), barres: barres.some(v => v > 0) ? barres : [], titre: texte(pas, '.tuile-tete') },
    poids: { titre: texte(poids, '.tuile-tete'), valeur: texte(poids, '.carte-stats-valeur b'), unite: texte(poids, '.carte-stats-valeur span'), ligne: texte(poids, '.carte-stats-ligne'), courbe }
  };
}

(async () => {
  const sorties = [];
  let g = 0x5bd1e995;
  const alea = () => { g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; return g / 4294967296; };
  const entier = (a, b) => a + Math.floor(alea() * (b - a + 1));
  const decalage = (jour, n) => new Date(Date.UTC(...jour.split('-').map((x, i) => i === 1 ? Number(x) - 1 : Number(x))) + n * 864e5).toISOString().slice(0, 10);
  for (const fuseau of FUSEAUX) {
    process.env.TZ = fuseau;
    const { lancerNavigateur, ouvrirAppli } = require(path.join(SOURCE, 'tests', 'outils.js'));
    const navigateur = await lancerNavigateur();
    try {
      const { page, erreurs } = await ouvrirAppli(navigateur, { horloge: Date.UTC(2026, 11, 8, 11, 0) });
      const mondes = calculs.mondes.map((m, i) => [m, i]).filter(([m]) => m.fuseau === fuseau);
      for (let k = 0; k < PAR_FUSEAU; k++) {
        const [monde, rang] = mondes[k % mondes.length];
        const avance = k < mondes.length ? 0 : entier(0, 60);
        const auj = decalage(monde.aujourdHui, avance);
        const instant = await page.evaluate(d => new Date(d + 'T10:00:00').getTime(), auj);
        await page.clock.setFixedTime(instant);
        const decale = k % 3 === 0 ? 0 : entier(0, 25);
        const r = await page.evaluate(dansLaPage, [monde, decale, k % 2 ? entier(1, 1e9) : 0]);
        if (r.aujourdHui !== auj) throw new Error(`l'horloge de la page dit ${r.aujourdHui}, pas ${auj}`);
        sorties.push({ fuseau, monde: rang, ...r });
        if (erreurs.length) throw new Error(`cas ${sorties.length}, erreurs JavaScript dans la page : ` + erreurs.join(' | '));
      }
    } finally { await navigateur.close(); }
  }
  fs.mkdirSync(SORTIE, { recursive: true });
  fs.writeFileSync(path.join(SORTIE, 'cartes-repas.json'), JSON.stringify({ appli_calculs: calculs.appli_web, cas: sorties }) + '\n');
  const avecPas = sorties.filter(s => s.pas.valeur !== '—').length, avecPoids = sorties.filter(s => s.poids.valeur !== '—').length;
  const avecPente = sorties.filter(s => /kg\/sem/.test(s.poids.ligne)).length, mangees = sorties.reduce((n, s) => n + s.parts.filter(p => p[1] > 0).length, 0);
  console.log(`${sorties.length} cas, ${avecPas} avec des pas, ${avecPoids} avec un poids dont ${avecPente} avec un rythme, ${mangees} anneaux de jour non vides`);
})().catch(e => { console.error(e); process.exit(1); });
