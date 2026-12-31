#!/usr/bin/env node
/* La carte « Premiers pas » du cœur Swift (PremiersPas.swift), vérifiée contre celle de l'appli web (`renderPremiersPas`) :
   pour des comptes tirés au hasard (ceux de `calculs.json`), avec des centres d'intérêt, un état masqué ou non, un bilan
   fait ou non, on note le titre, le sous-titre, le bouton et chaque étape.

   À relancer quand la carte change dans l'appli web, après generer-calculs.js :
     node ios-natif/Coeur/Tests/generer-premiers-pas.js <dossier du dépôt mon-coach> [cas par fuseau] */
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const PAR_FUSEAU = Number(process.argv[3] || 90);
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const FUSEAUX = ['UTC', 'Europe/Paris', 'America/New_York'];
const calculs = JSON.parse(fs.readFileSync(path.join(SORTIE, 'calculs.json'), 'utf8'));

async function dansLaPage([monde, etat]) {
  const copie = v => v === undefined ? null : JSON.parse(JSON.stringify(v));
  appData = assainirJournees(copie(monde.journees));
  userProfile = assainirProfil(copie(monde.profil)) || { height: 175, age: 25, gender: 'm', weight: 70 };
  if (etat.onboarding) userProfile.onboarding = '2026-11-01T09:00:00.000Z'; else delete userProfile.onboarding;
  if (etat.premiersPas) userProfile.premiersPas = copie(etat.premiersPas); else delete userProfile.premiersPas;
  musculationProgrammes = etat.sansProgramme ? [] : copie(monde.programmes).map(assainirProgramme).filter(Boolean);
  musculationHistorique = etat.sansSeance ? [] : copie(monde.seances).map(assainirSeance).filter(Boolean);
  renderPremiersPas.faites = undefined;
  renderPremiersPas();
  const zone = document.getElementById('premiers-pas');
  const texte = (s, r) => { const e = (r || zone).querySelector(s); return e ? e.textContent.replace(/\s+/g, ' ').trim() : null; };
  const affichee = !!zone.querySelector('.pp-carte');
  const etapes = [...zone.querySelectorAll('.pp-etape')].map(e => ({ titre: texte('.pp-texte b', e), sous: texte('.pp-texte small', e), fait: e.classList.contains('pp-fait') }));
  return { affichee, titre: texte('h3'), sousTitre: texte('.pp-tete p'), bouton: texte('.pp-masquer'), etapes };
}

(async () => {
  const sorties = [];
  let g = 0x7f4a7c15;
  const alea = () => { g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; return g / 4294967296; };
  const choix = l => l[Math.floor(alea() * l.length)];
  for (const fuseau of FUSEAUX) {
    process.env.TZ = fuseau;
    const { lancerNavigateur, ouvrirAppli } = require(path.join(SOURCE, 'tests', 'outils.js'));
    const navigateur = await lancerNavigateur();
    try {
      const { page, erreurs } = await ouvrirAppli(navigateur, { horloge: Date.UTC(2026, 11, 8, 11, 0) });
      const mondes = calculs.mondes.map((m, i) => [m, i]).filter(([m]) => m.fuseau === fuseau);
      for (let k = 0; k < PAR_FUSEAU; k++) {
        const [monde, rang] = mondes[k % mondes.length];
        const interets = choix([null, [], ['nutrition'], ['muscu'], ['cardio'], ['nutrition', 'muscu'], ['muscu', 'cardio'], ['nutrition', 'cardio'], ['nutrition', 'muscu', 'cardio'], 'autre']);
        const premiersPas = alea() < 0.12 ? null : (() => { const pp = {}; if (interets !== null) pp.interets = interets; if (alea() < 0.2) pp.masque = true; else if (alea() < 0.5) pp.masque = false; return pp; })();
        const etat = { premiersPas, onboarding: alea() < 0.75, sansProgramme: alea() < 0.3, sansSeance: alea() < 0.3 };
        const r = await page.evaluate(dansLaPage, [monde, etat]);
        sorties.push({ fuseau, monde: rang, etat, ...r });
        if (erreurs.length) throw new Error(`cas ${sorties.length}, erreurs JavaScript dans la page : ` + erreurs.join(' | '));
      }
    } finally { await navigateur.close(); }
  }
  fs.mkdirSync(SORTIE, { recursive: true });
  fs.writeFileSync(path.join(SORTIE, 'premiers-pas.json'), JSON.stringify({ appli_calculs: calculs.appli_web, cas: sorties }) + '\n');
  console.log(`${sorties.length} cas, ${sorties.filter(s => s.affichee).length} cartes affichées, ${sorties.filter(s => s.affichee && !s.etapes.some(e => !e.fait)).length} toutes faites`);
})().catch(e => { console.error(e); process.exit(1); });
