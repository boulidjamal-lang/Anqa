#!/usr/bin/env node
/* Apple Santé du cœur Swift, vérifié contre celui de l'appli web.
   Les pas des 7 derniers jours, les pesées et les % de masse grasse des 90 derniers jours arrivent de Santé ; l'appli les
   fusionne dans les journées (`lireSante`) : la plus grande des deux valeurs pour les pas, une pesée seulement dans un
   jour encore sans pesée, un % de masse grasse seulement dans un jour sans mesure.
   Ce script fait lire à l'appli web (dépôt mon-coach, faux iPhone de ses tests) des centaines de mondes au hasard :
   journées déjà notées, mesures déjà prises, et ce que Santé répond (plusieurs pesées par jour, valeurs absurdes, masse
   grasse de 0 à 1 ou en pourcentage, textes…). Il note ce qu'elle en fait. Le cœur Swift (Sante.swift) doit arriver aux
   mêmes journées, aux mêmes mesures et au même nombre de journées complétées (SanteTests).

   À relancer quand Apple Santé change dans l'appli web :
     node ios-natif/Coeur/Tests/generer-sante.js <dossier du dépôt mon-coach> [nombre de mondes]
   (le dépôt mon-coach doit avoir ses dépendances : npm ci). */
process.env.TZ = 'UTC';
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const MONDES = Number(process.argv[3] || 300);
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const { lancerNavigateur, ouvrirAppli } = require(path.join(SOURCE, 'tests', 'outils.js'));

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
  const a = (d, h) => new Date(d + 'T' + h).toISOString();

  // ----- Le compte, avant -----
  data = {};   // les journées de l'appareil
  const sonde = new Set();
  const journees = {};
  for (let k = 0; k <= 95; k++) {
    if (!chance(0.35)) continue;
    const d = jour(k), j = getDay(d);
    if (chance(0.7)) j.steps = choix([0, 3000, 5000, 8000, 12000, '4500', null, 'abc', 15000.5]);
    if (chance(0.5)) j.weight = choix([0, 70, 82.5, '81', null, -3, 'abc']);
    sonde.add(d);
  }
  userProfile.mesures = chance(0.15) ? undefined : {};
  if (userProfile.mesures) for (let k = 0; k <= 95; k++) {
    if (!chance(0.25)) continue;
    const d = jour(k);
    userProfile.mesures[d] = choix([{ grassePct: 20.5 }, { poids: 80 }, { grassePct: null, poids: 79 }, { grassePct: 0 }, { tour: 90, grassePct: 18 }, {}, null, 0]);
    sonde.add(d);
  }
  const avant = { mesures: copie(userProfile.mesures) === null ? null : copie(userProfile.mesures) };

  // ----- Ce que Santé répond -----
  const valeurPas = () => choix([0, 100, 3000, 5000, 8000, 12000.4, 12000.5, 20000, '7000', 'abc', null, -50, 1e9]);
  const pas = [];
  for (let k = 0; k <= 8; k++) if (chance(0.7)) pas.push({ startDate: a(jour(k), '00:00:00'), value: valeurPas() });
  const poids = [];
  for (let n = entier(0, 14); n > 0; n--) poids.push({ startDate: a(jour(entier(0, 95)), choix(['06:30:00', '08:00:00', '12:15:00', '21:40:00', '23:59:59'])), value: choix([80.43, 81, 80.44, 80.45, 19.9, 20, 20.04, 399.9, 400, 150.04, 0, -80, '82.5', 'abc', null, 72.449, 72.45]) });
  const gras = [];
  for (let n = entier(0, 14); n > 0; n--) gras.push({ startDate: a(jour(entier(0, 95)), choix(['06:30:00', '08:00:00', '12:15:00', '21:40:00'])), value: choix([0.183, 0.19, 0.5, 1, 0, 0.02, 0.021, 0.7, 0.699, 0.7049, 18.3, 2, 2.04, 69.96, 70, 1.5, 25, '0.22', 'abc', null, -0.2]) });
  window.__reponsesNatives['Health.isAvailable'] = { available: true };
  window.__reponsesNatives['Health.queryAggregated'] = { samples: pas };
  window.__reponsesNatives['Health.readSamples'] = o => o.dataType === 'bodyFat' ? { samples: gras } : { samples: poids };
  localStorage.setItem('mc_sante_apple', '1');
  localStorage.setItem('mc_sante_gras', '1');
  pas.forEach(e => sonde.add(dateEnChaine(new Date(e.startDate))));
  poids.forEach(e => sonde.add(dateEnChaine(new Date(e.startDate))));
  gras.forEach(e => sonde.add(dateEnChaine(new Date(e.startDate))));
  const etat = () => {
    const o = {};
    [...sonde].sort().forEach(d => { const j = getDay(d); o[d] = { steps: copie(j.steps), weight: copie(j.weight) }; });
    return o;
  };
  const jours0 = etat();
  const n = await lireSante(true);
  return { avant: { jours: jours0, mesures: avant.mesures }, pas, poids, gras, n, apres: { jours: etat(), mesures: copie(userProfile.mesures) } };
}

(async () => {
  const navigateur = await lancerNavigateur();
  const mondes = [];
  try {
    const { page, erreurs } = await ouvrirAppli(navigateur, { natif: true, horloge: Date.UTC(2026, 11, 8, 17, 30) });
    for (let k = 0; k < MONDES; k++) {
      mondes.push(await page.evaluate(dansLaPage, k + 1));
      if (erreurs.length) throw new Error(`monde ${k + 1}, erreurs JavaScript dans la page : ` + erreurs.join(' | '));
    }
  } finally { await navigateur.close(); }
  let commit = 'inconnu';
  try { commit = require('child_process').execFileSync('git', ['-C', SOURCE, 'rev-parse', '--short', 'HEAD'], { encoding: 'utf8' }).trim(); } catch (e) {}
  fs.mkdirSync(SORTIE, { recursive: true });
  const fichier = path.join(SORTIE, 'sante.json');
  fs.writeFileSync(fichier, JSON.stringify({ appli_web: commit, mondes }) + '\n');
  console.log(`${mondes.length} mondes, ${mondes.reduce((s, m) => s + m.n, 0)} journées complétées, ${mondes.filter(m => m.n === 0).length} sans rien (appli web ${commit}) → `
    + `${path.relative(process.cwd(), fichier)} (${Math.round(fs.statSync(fichier).size / 1024)} Ko)`);
})().catch(e => { console.error(e); process.exit(1); });
