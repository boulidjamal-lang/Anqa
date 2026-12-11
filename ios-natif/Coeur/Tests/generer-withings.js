#!/usr/bin/env node
/* La balance Withings du cœur Swift (Withings.swift), vérifiée contre celle de l'appli web (`rangerPeseesWithings`).
   La fonction serveur rend les pesées des 90 derniers jours ; l'appli en garde une par jour (la plus récente) : le poids dans un jour
   encore sans pesée, la composition (masse grasse, muscle, os, eau) là où elle manque. Ce script fait ranger à l'appli web des
   centaines de mondes au hasard (journées déjà pesées, mesures déjà prises, valeurs absurdes, mesures absentes).

   À relancer quand la balance change dans l'appli web :
     node ios-natif/Coeur/Tests/generer-withings.js <dossier du dépôt mon-coach> [nombre de mondes] */
process.env.TZ = 'UTC';
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const MONDES = Number(process.argv[3] || 250);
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
  const ts = (d, h) => Math.floor(new Date(d + 'T' + h + 'Z').getTime() / 1000);

  appData = {};
  const sonde = new Set();
  for (let k = 0; k <= 95; k++) {
    if (!chance(0.35)) continue;
    const d = jour(k), j = getDay(d);
    if (chance(0.5)) j.weight = choix([0, 70, 82.5, '81', null, -3, 'abc']);
    sonde.add(d);
  }
  userProfile.mesures = chance(0.15) ? undefined : {};
  if (userProfile.mesures) for (let k = 0; k <= 95; k++) {
    if (!chance(0.25)) continue;
    const d = jour(k);
    userProfile.mesures[d] = choix([{ grassePct: 20.5 }, { poids: 80 }, { grassePct: null, poids: 79 }, { muscleKg: 33 }, { osKg: 3.1, eauPct: 55 }, { tour: 90, grassePct: 18 }, {}, null, 0]);
    sonde.add(d);
  }
  const avantMesures = copie(userProfile.mesures);

  const mesure = (type, valeur, unite) => ({ value: Math.round(valeur * Math.pow(10, -unite)), type, unit: unite, algo: 0, fm: 3 });
  const valeur = (liste) => choix(liste);
  const groupes = [];
  for (let n = entier(0, 14); n > 0; n--) {
    const d = jour(entier(0, 95));
    const measures = [];
    if (chance(0.9)) measures.push(mesure(1, valeur([80.45, 81, 72.449, 72.45, 19.9, 20, 20.04, 399.9, 400, 150.04, 0, 65.3]), -3));
    if (chance(0.6)) measures.push(mesure(6, valeur([18.3, 2, 2.04, 69.96, 70, 25.55, 0, 40]), -2));
    if (chance(0.5)) measures.push(mesure(76, valeur([35.5, 5, 5.04, 199.9, 200, 0, 38.25]), -2));
    if (chance(0.5)) measures.push(mesure(88, valeur([3.1, 0.3, 0.34, 14.9, 15, 0, 2.8]), -2));
    if (chance(0.5)) measures.push(mesure(77, valeur([55.5, 20, 20.04, 89.9, 90, 0, 60.15]), -2));
    if (chance(0.1)) measures.push({ value: 12, type: 999, unit: 0 });
    groupes.push({ grpid: 1000 + n, date: ts(d, choix(['00:00:30', '06:30:00', '12:15:00', '21:40:00', '23:59:59'])), measures });
    sonde.add(d);
  }
  const etat = () => {
    const o = {};
    [...sonde].sort().forEach(d => { const j = appData[d]; o[d] = { weight: j ? copie(j.weight) : null }; });
    return o;
  };
  const jours0 = etat();
  const n = rangerPeseesWithings(copie(groupes));
  return { avant: { jours: jours0, mesures: avantMesures }, groupes, n, apres: { jours: etat(), mesures: copie(userProfile.mesures) } };
}

(async () => {
  const navigateur = await lancerNavigateur();
  const mondes = [];
  try {
    const { page, erreurs } = await ouvrirAppli(navigateur, { horloge: Date.UTC(2026, 11, 8, 17, 30) });
    for (let k = 0; k < MONDES; k++) {
      mondes.push(await page.evaluate(dansLaPage, k + 1));
      if (erreurs.length) throw new Error(`monde ${k + 1}, erreurs JavaScript dans la page : ` + erreurs.join(' | '));
    }
  } finally { await navigateur.close(); }
  fs.mkdirSync(SORTIE, { recursive: true });
  const fichier = path.join(SORTIE, 'withings.json');
  fs.writeFileSync(fichier, JSON.stringify({ mondes }) + '\n');
  console.log(`${mondes.length} mondes, ${mondes.reduce((s, m) => s + m.n, 0)} journées complétées, ${mondes.filter(m => m.n === 0).length} sans rien → ${path.relative(process.cwd(), fichier)} (${Math.round(fs.statSync(fichier).size / 1024)} Ko)`);
})().catch(e => { console.error(e); process.exit(1); });
