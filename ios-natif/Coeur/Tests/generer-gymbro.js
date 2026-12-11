#!/usr/bin/env node
/* Ce que le cœur Swift (Gymbro.swift) dit d'une séance d'un gymbro, vérifié contre l'appli web : le résumé du fil
   (`resumeSeanceFil`), la date relative, les semaines d'affilée et le record (`recordSeanceGymbro`). Les séances des comptes
   tirés au hasard (`calculs.json`) servent de séances d'un ami.

   À relancer quand le fil change dans l'appli web, après generer-calculs.js :
     node ios-natif/Coeur/Tests/generer-gymbro.js <dossier du dépôt mon-coach> [cas par fuseau] */
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const PAR_FUSEAU = Number(process.argv[3] || 90);
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const FUSEAUX = ['UTC', 'Europe/Paris', 'America/New_York'];
const calculs = JSON.parse(fs.readFileSync(path.join(SORTIE, 'calculs.json'), 'utf8'));

async function dansLaPage([monde, k, decale, boost]) {
  const copie = v => v === undefined ? null : JSON.parse(JSON.stringify(v));
  userProfile = assainirProfil(copie(monde.profil)) || { height: 175, age: 25, gender: 'm', weight: 70 };
  musculationProgrammes = []; musculationSessionActive = null;
  const hist = copie(monde.seances).map(assainirSeance).filter(Boolean);
  musculationHistorique = hist;
  const auj = todayStr();
  const d = copie(hist[k % hist.length]);
  // Une séance plus lourde (de quoi battre un record), et des séries cochées.
  if (boost) (d.exercices || []).forEach(e => (e.series || []).forEach((x, i) => { x.fait = true; if (Number(x.poids) > 0) x.poids = Math.round(Number(x.poids) * boost * 2) / 2; }));
  seancesGymbros = { ami: { quand: Date.now(), seances: hist } };
  const r = resumeSeanceFil(d);
  const rec = recordSeanceGymbro('ami', d);
  const dateRel = [d.date, shiftDate(auj, -decale), shiftDate(auj, -1), auj].map(x => dateRelativeFil(x));
  return {
    aujourdHui: auj, indice: k % hist.length, seance: d,
    resume: { series: r.series, volume: r.volume, meilleure: r.meilleure, duree: r.duree, muscles: r.muscles, titre: r.titre },
    record: rec ? { nom: rec.nom, poids: rec.poids, reps: rec.reps } : null,
    dates: [d.date, shiftDate(auj, -decale), shiftDate(auj, -1), auj].map((x, i) => [x, dateRel[i]]),
    semaines: semainesDAffilee(hist)
  };
}

(async () => {
  const sorties = [];
  let g = 0x2f6e2b1;
  const alea = () => { g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; return g / 4294967296; };
  const entier = (a, b) => a + Math.floor(alea() * (b - a + 1));
  const decalage = (jour, n) => new Date(Date.UTC(...jour.split('-').map((x, i) => i === 1 ? Number(x) - 1 : Number(x))) + n * 864e5).toISOString().slice(0, 10);
  for (const fuseau of FUSEAUX) {
    process.env.TZ = fuseau;
    const { lancerNavigateur, ouvrirAppli } = require(path.join(SOURCE, 'tests', 'outils.js'));
    const navigateur = await lancerNavigateur();
    try {
      const { page, erreurs } = await ouvrirAppli(navigateur, { horloge: Date.UTC(2026, 11, 8, 11, 0) });
      const mondes = calculs.mondes.map((m, i) => [m, i]).filter(([m]) => m.fuseau === fuseau && m.seances.length);
      for (let k = 0; k < PAR_FUSEAU; k++) {
        const [monde, rang] = mondes[k % mondes.length];
        const auj = decalage(monde.aujourdHui, alea() < 0.6 ? 0 : entier(1, 30));
        const instant = await page.evaluate(d => new Date(d + 'T12:00:00').getTime(), auj);
        await page.clock.setFixedTime(instant);
        const r = await page.evaluate(dansLaPage, [monde, entier(0, 30), entier(0, 20), alea() < 0.5 ? 0 : 1 + alea()]);
        if (r.aujourdHui !== auj) throw new Error(`l'horloge de la page dit ${r.aujourdHui}, pas ${auj}`);
        sorties.push({ fuseau, monde: rang, ...r });
        if (erreurs.length) throw new Error(`cas ${sorties.length}, erreurs JavaScript dans la page : ` + erreurs.join(' | '));
      }
    } finally { await navigateur.close(); }
  }
  fs.mkdirSync(SORTIE, { recursive: true });
  fs.writeFileSync(path.join(SORTIE, 'gymbro.json'), JSON.stringify({ appli_calculs: calculs.appli_web, cas: sorties }) + '\n');
  console.log(`${sorties.length} cas, ${sorties.filter(s => s.record).length} records, ${sorties.filter(s => s.resume.meilleure).length} avec une meilleure série`);
})().catch(e => { console.error(e); process.exit(1); });
