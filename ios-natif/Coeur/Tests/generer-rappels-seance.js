#!/usr/bin/env node
/* Les notifications d'une séance en cours du cœur Swift, vérifiées contre celles de l'appli web.
   Pendant une séance : une notification programmée à la fin de chaque repos (elle sonne écran verrouillé), et une autre
   30 minutes après la dernière action (« Séance en pause »), reprogrammée à chaque geste. Ce script donne à l'appli web
   (dépôt mon-coach, faux iPhone de ses tests) des centaines de séances au hasard — exercices connus ou non, repos propres
   ou par défaut, repos déjà finis ou signalés, dernière action récente ou ancienne — et note les notifications qu'elle
   programme. Le cœur Swift (Rappels.swift) doit en programmer exactement les mêmes (RappelsTests).

   À relancer quand ces rappels changent dans l'appli web :
     node ios-natif/Coeur/Tests/generer-rappels-seance.js <dossier du dépôt mon-coach> [nombre de séances]
   (le dépôt mon-coach doit avoir ses dépendances : npm ci). */
process.env.TZ = 'UTC';
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const SEANCES = Number(process.argv[3] || 300);
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const T0 = Date.UTC(2026, 11, 8, 17, 30);
const { lancerNavigateur, ouvrirAppli } = require(path.join(SOURCE, 'tests', 'outils.js'));

async function dansLaPage([graine, maintenant]) {
  let g = (Math.imul((graine ^ 0x9e3779b9) >>> 0, 0x85ebca6b) >>> 0) || 1;
  const alea = () => { g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; return g / 4294967296; };
  for (let i = 0; i < 5; i++) alea();
  const entier = (a, b) => a + Math.floor(alea() * (b - a + 1));
  const choix = l => l[entier(0, l.length - 1)];
  const chance = p => alea() < p;
  const copie = v => v === undefined ? null : JSON.parse(JSON.stringify(v));

  const CONNUS = toutesLesExercices().slice(0, 40).map(e => e.id);
  const nbExos = entier(1, 4);
  const exercices = [];
  for (let ei = 0; ei < nbExos; ei++) {
    const exo = { exerciceId: chance(0.8) ? choix(CONNUS) : choix(['mien_1', 'inconnu_7', '']), series: [] };
    if (chance(0.5)) exo.nom = choix(['Tirage maison', 'Squat perso', '', null]);
    if (chance(0.4)) exo.repos = choix([30, 45, 60, 120, 180, '90', 0, 'abc', null]);
    for (let si = entier(1, 5); si > 0; si--) exo.series.push({ poids: entier(0, 100), reps: entier(1, 12), fait: chance(0.6) });
    exercices.push(exo);
  }
  const debut = maintenant - entier(5, 120) * 60000;
  const session = { debut, programmeNom: choix(['Haut du corps', 'Jambes', '', null, undefined]), exercices };
  if (chance(0.9)) session.derniereAction = maintenant - choix([0, 1000, 60000, 5 * 60000, 20 * 60000, 29 * 60000 + 59000, 30 * 60000, 31 * 60000, 90 * 60000, entier(0, 3600000)]);
  userProfile.reposDefaut = choix([undefined, 60, 120, 'abc', null, 0]);
  musculationSessionActive = copie(session);

  // Les repos : seulement ceux de séries cochées, partis avant maintenant ; certains déjà signalés.
  reposActifs = {};
  reposSignales = {};
  exercices.forEach((exo, ei) => exo.series.forEach((s, si) => {
    if (!s.fait || !chance(0.7)) return;
    const cible = reposCibleExo(ei) * 1000;
    const decalage = choix([0, 5000, cible - 2001, cible - 2000, cible - 1999, cible - 30000, cible + 10000, cible + 60000, entier(0, 240000)]);
    const clef = ei + '_' + si;
    reposActifs[clef] = maintenant - Math.max(0, decalage);
    if (chance(0.15)) reposSignales[clef] = true;
  }));
  const sonde = { reposActifs: copie(reposActifs), reposSignales: copie(reposSignales) };

  window.__reponsesNatives['LocalNotifications.checkPermissions'] = { display: 'granted' };
  permissionRappels = true;

  // Les repos.
  rappelsReposSignature = '';
  rappelsReposIds = [];
  window.__appelsNatifs = [];
  await majRappelsReposMaintenant();
  const repos = window.__appelsNatifs.filter(a => a[0] === 'LocalNotifications' && a[1] === 'schedule')
    .flatMap(a => a[2].notifications.map(n => ({ id: n.id, title: n.title, body: n.body, at: new Date(n.schedule.at).getTime(), sound: n.sound })));

  // La séance laissée en plan.
  rappelPauseSignature = null;
  try { localStorage.removeItem(RAPPEL_PAUSE_LS); } catch (e) {}
  window.__appelsNatifs = [];
  await majRappelSeancePauseMaintenant();
  const planifiees = window.__appelsNatifs.filter(a => a[0] === 'LocalNotifications' && a[1] === 'schedule').flatMap(a => a[2].notifications);
  const pause = planifiees.length ? { id: planifiees[0].id, title: planifiees[0].title, body: planifiees[0].body, at: new Date(planifiees[0].schedule.at).getTime(), extra: planifiees[0].extra } : null;
  musculationSessionActive = null;
  reposActifs = {};
  reposSignales = {};
  return { maintenant, session: copie(session), profilRepos: copie(userProfile.reposDefaut), sonde, repos, pause };
}

(async () => {
  const navigateur = await lancerNavigateur();
  const seances = [];
  try {
    const { page, erreurs } = await ouvrirAppli(navigateur, { natif: true, horloge: T0 });
    for (let k = 0; k < SEANCES; k++) {
      seances.push(await page.evaluate(dansLaPage, [k + 1, T0]));
      if (erreurs.length) throw new Error(`séance ${k + 1}, erreurs JavaScript dans la page : ` + erreurs.join(' | '));
    }
  } finally { await navigateur.close(); }
  let commit = 'inconnu';
  try { commit = require('child_process').execFileSync('git', ['-C', SOURCE, 'rev-parse', '--short', 'HEAD'], { encoding: 'utf8' }).trim(); } catch (e) {}
  fs.mkdirSync(SORTIE, { recursive: true });
  const fichier = path.join(SORTIE, 'rappels-seance.json');
  fs.writeFileSync(fichier, JSON.stringify({ appli_web: commit, seances }) + '\n');
  console.log(`${seances.length} séances, ${seances.reduce((n, s) => n + s.repos.length, 0)} fins de repos programmées, ${seances.filter(s => s.pause).length} rappels « séance en pause » (appli web ${commit}) → `
    + `${path.relative(process.cwd(), fichier)} (${Math.round(fs.statSync(fichier).size / 1024)} Ko)`);
})().catch(e => { console.error(e); process.exit(1); });

