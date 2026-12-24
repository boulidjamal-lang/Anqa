#!/usr/bin/env node
/* Les séances en direct et à deux du cœur Swift (Direct.swift), vérifiées contre l'appli web : le résumé que publie ma séance
   (`instantaneSeance`), les exercices donnés à l'invité (`programmeDuo`), le nettoyage de ce que rendent les autres comptes
   (`nettoyerDirect`, `nettoyerDuo`, `nettoyerProgrammeDuo`) et ce qu'on en montre (`resumeDirect`, `reposDirect`, `ilYA`).

   À relancer quand le direct change dans l'appli web, après generer-calculs.js :
     node ios-natif/Coeur/Tests/generer-direct.js <dossier du dépôt mon-coach> [cas par fuseau] */
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const PAR_FUSEAU = Number(process.argv[3] || 40);
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const FUSEAUX = ['UTC', 'Europe/Paris', 'America/New_York'];
const calculs = JSON.parse(fs.readFileSync(path.join(SORTIE, 'calculs.json'), 'utf8'));

async function dansLaPage([monde, sc]) {
  const copie = v => v === undefined ? null : JSON.parse(JSON.stringify(v));
  userProfile = assainirProfil(copie(monde.profil)) || { height: 175, age: 25, gender: 'm', weight: 70 };
  if (sc.reposDefaut) userProfile.reposDefaut = sc.reposDefaut;
  musculationProgrammes = []; musculationExosPerso = []; exercicesCommunaute = [];
  const hist = copie(monde.seances).map(assainirSeance).filter(Boolean);
  const src = hist[sc.indice % hist.length];
  const s = { programmeId: null, programmeNom: sc.nomProg, debut: sc.debut, notes: '', exercices: copie(src.exercices).map((e, i) => {
    const o = { ...e, series: (e.series || []).map((x, j) => ({ ...x, fait: sc.faits[(i * 7 + j) % sc.faits.length], ...(sc.records[(i * 5 + j) % sc.records.length] ? { record: sc.records[(i * 5 + j) % sc.records.length] } : {}) })) };
    if (sc.reposExo[i % sc.reposExo.length] !== null) o.repos = sc.reposExo[i % sc.reposExo.length];
    if (sc.liens[i % sc.liens.length]) o.supersetSuivant = true;
    return o;
  }) };
  musculationSessionActive = s;
  reposActifs = copie(sc.repos);
  const instantane = instantaneSeance(s), programme = programmeDuo(s);
  const maintenant = Date.now();
  const directs = sc.bruts.map(r => { const d = nettoyerDirect(copie(r)); return d; });
  const resumes = directs.map(d => d && { r: resumeDirect(d), repos: reposDirect(d),
    chips: d.ex.map(e => e.s.map(x => x ? (() => { const h = document.createElement('div'); h.innerHTML = chipDirectHTML(x, trouverExercice(e.id)); return h.textContent; })() : null)) });
  const duos = sc.brutsDuo.map(r => nettoyerDuo(copie(r)));
  const programmes = sc.brutsProg.map(p => nettoyerProgrammeDuo(copie(p)));
  return { maintenant, session: copie(s), instantane, programme, directs, resumes, duos, programmes,
    ilya: sc.ilya.map(ms => ilYA(ms)), durees: sc.durees.map(n => dureeMinSec(n)) };
}

(async () => {
  const sorties = [];
  let g = 0x1d872b41;
  const alea = () => { g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; return g / 4294967296; };
  const entier = (a, b) => a + Math.floor(alea() * (b - a + 1));
  const choix = l => l[Math.floor(alea() * l.length)];
  const decalage = (jour, n) => new Date(Date.UTC(...jour.split('-').map((x, i) => i === 1 ? Number(x) - 1 : Number(x))) + n * 864e5).toISOString().slice(0, 10);
  const uuid = () => Array.from({ length: 36 }, (_, i) => [8, 13, 18, 23].includes(i) ? '-' : '0123456789abcdef'[entier(0, 15)]).join('');
  const nombreBizarre = () => choix([0, 1, 5, 12, 80, 100.5, 999, 999.9, 1000, 1500, -3, '12', '80.5', '', null, true, false, 'abc', 1e15, [], {}, 2.5, 0.5, 1.5, 7]);
  const nom = () => choix(['Squat', '  Développé couché  ', '', '   ', 'x'.repeat(120), null, 12, 'Tractions', 'Curl é']);
  const serie = () => choix([null, null, [entier(20, 120), entier(1, 15), choix([0, 1, 1, true, '1'])], [nombreBizarre(), nombreBizarre(), nombreBizarre()], [50], [], 'abc', null, [60.5, 8.5, 1], [0, 0]]);
  const exDirect = () => choix([
    () => ({ id: choix(['e1', 'e2', 'sw-tirage-vertical-a-la-poulie', 'inconnu', '', 'y'.repeat(100), 12, null]), nom: nom(), n: nombreBizarre(), s: Array.from({ length: entier(0, 5) }, serie) }),
    () => ({ id: 'e1', nom: 'Squat', n: entier(1, 5), s: Array.from({ length: entier(0, 5) }, () => choix([[entier(20, 120), entier(1, 15), 0], null])) }),
    () => null, () => 'texte', () => [], () => ({ s: 'pas une liste' }), () => ({ id: 'e39', n: 3, s: Array.from({ length: 25 }, () => [10, 5, 0]) })
  ])();
  const donnees = (maintenant) => choix([
    () => ({ v: 1, nom: nom(), debut: choix([maintenant - entier(1, 90) * 60000, nombreBizarre(), null, 1e14]), repos: choix([maintenant - entier(0, 250) * 1000, null, nombreBizarre()]), rc: choix([90, 120, nombreBizarre(), null]),
      fini: choix([false, true, 1, 0, null, undefined, 'x']), ex: Array.from({ length: entier(0, 6) }, exDirect) }),
    () => ({ nom: 'Push', ex: Array.from({ length: 35 }, () => ({ id: 'e1', n: 3, s: [[60, 8, 0]] })) }),
    () => ({ nom: 'Sans ex' }), () => null, () => 'rien', () => ({ ex: 'pas une liste' }), () => []
  ])();
  const programmeBrut = () => choix([
    () => ({ nom: nom(), debut: choix([Date.now(), 0, -5, 'abc', null]), ex: Array.from({ length: entier(0, 5) }, () => choix([
      () => ({ id: choix(['e1', 'e2', 'inconnu']), nom: nom(), n: choix([nombreBizarre(), 3, 4, 25, 0]), ss: choix([1, 0, true, undefined]) }),
      () => ({ id: '', n: 3 }), () => null, () => ({ n: 3 }), () => 'x'])()) }),
    () => null, () => 'x', () => ({ nom: 'Sans exercices' }), () => ({ ex: 'x' }), () => []
  ])();
  for (const fuseau of FUSEAUX) {
    process.env.TZ = fuseau;
    const { lancerNavigateur, ouvrirAppli } = require(path.join(SOURCE, 'tests', 'outils.js'));
    const navigateur = await lancerNavigateur();
    try {
      const { page, erreurs } = await ouvrirAppli(navigateur, { horloge: Date.UTC(2026, 11, 8, 11, 0) });
      const mondes = calculs.mondes.map((m, i) => [m, i]).filter(([m]) => m.fuseau === fuseau && m.seances.length);
      for (let k = 0; k < PAR_FUSEAU; k++) {
        const [monde, rang] = mondes[k % mondes.length];
        const instant = Date.UTC(2026, 11, 8, 11, 0) + entier(0, 40) * 86400000 + entier(0, 86000) * 1000;
        await page.clock.setFixedTime(instant);
        const maintenant = instant;
        const repos = {};
        for (let i = 0; i < entier(0, 4); i++) repos[`${entier(0, 7)}_${entier(0, 4)}`] = maintenant - entier(1, 400) * 1000 - i * 7;
        const sc = {
          indice: entier(0, 50), nomProg: choix(['Push', 'Séance libre', null, '', 'x'.repeat(80), 'Jambes é']), debut: choix([maintenant - entier(1, 90) * 60000, maintenant - 3600000]),
          reposDefaut: choix([0, 60, 120, 150]), reposExo: [choix([null, null, 45, 0, '75', 200]), null, choix([null, 100])],
          faits: [true, true, false, true, false, true, true, true, false], records: [0, 0, 0, 1, 0, true, 0], liens: [false, true, false],
          repos, bruts: Array.from({ length: entier(2, 6) }, () => ({ pseudo: choix(['lea.muscu', 'tom_fit', '', null, 12, 'alex']), donnees: donnees(maintenant), maj: choix([new Date(maintenant - entier(1, 600) * 1000).toISOString(), new Date(maintenant - 7200000).toISOString()]) })),
          brutsDuo: Array.from({ length: entier(2, 5) }, () => ({ id: choix([uuid(), 12, null]), pseudo: choix(['lea.muscu', '', null, 'tom']), statut: choix(['attente', 'acceptee', 'refusee', 'terminee', 'autre', null]),
            hote: choix([true, false, 1, null]), cree_le: choix([new Date(maintenant - entier(1, 5000) * 1000).toISOString(), 'pas une date', null]), programme: programmeBrut() })),
          brutsProg: Array.from({ length: 6 }, programmeBrut),
          ilya: [maintenant, maintenant - 30000, maintenant - 90000, maintenant - 59 * 60000, maintenant - 61 * 60000, maintenant - 5 * 3600000, maintenant + 120000, maintenant - 26 * 3600000],
          durees: [0, 5, 59, 60, 61, 125, 3599, 3600, 7325]
        };
        const r = await page.evaluate(dansLaPage, [monde, sc]);
        if (r.maintenant !== maintenant) throw new Error(`l'horloge de la page dit ${r.maintenant}, pas ${maintenant}`);
        sorties.push({ fuseau, monde: rang, sc, ...r });
        if (erreurs.length) throw new Error(`cas ${sorties.length}, erreurs JavaScript dans la page : ` + erreurs.join(' | '));
      }
    } finally { await navigateur.close(); }
  }
  fs.mkdirSync(SORTIE, { recursive: true });
  fs.writeFileSync(path.join(SORTIE, 'direct.json'), JSON.stringify({ appli_calculs: calculs.appli_web, cas: sorties }) + '\n');
  const n = f => sorties.reduce((a, s) => a + f(s), 0);
  console.log(`${sorties.length} cas ; ${n(s => s.directs.filter(Boolean).length)} directs gardés sur ${n(s => s.directs.length)}, ${n(s => s.duos.filter(Boolean).length)} duos, ${n(s => s.programmes.filter(Boolean).length)} programmes, ${n(s => 'repos' in s.instantane ? 1 : 0)} instantanés avec repos`);
})().catch(e => { console.error(e); process.exit(1); });
