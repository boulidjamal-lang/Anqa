#!/usr/bin/env node
/* Le coach du jour du cœur Swift (CoachJour.swift), vérifié contre celui de l'appli web (`analyseCoach`) : pour des comptes
   tirés au hasard (ceux de `calculs.json`), à toute heure du jour, avec ou sans pseudo, recettes perso, séance en cours,
   eau, pas, poids visé, on note chaque constat (clé, priorité, icône, texte, action).

   À relancer quand le coach change dans l'appli web, après generer-calculs.js :
     node ios-natif/Coeur/Tests/generer-coach.js <dossier du dépôt mon-coach> [cas par fuseau]
   (le dépôt mon-coach doit avoir ses dépendances : npm ci). */
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const PAR_FUSEAU = Number(process.argv[3] || 140);
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const FUSEAUX = ['UTC', 'Europe/Paris', 'America/New_York'];
const calculs = JSON.parse(fs.readFileSync(path.join(SORTIE, 'calculs.json'), 'utf8'));

async function dansLaPage([monde, decale, scenario]) {
  await chargerRecettesAskesis();
  const copie = v => v === undefined ? null : JSON.parse(JSON.stringify(v));
  appData = assainirJournees(copie(monde.journees));
  userProfile = assainirProfil(copie(monde.profil)) || { height: 175, age: 25, gender: 'm', weight: 70 };
  if (scenario.poidsVise) userProfile.poidsVise = scenario.poidsVise;
  musculationProgrammes = copie(monde.programmes).map(assainirProgramme).filter(Boolean);
  musculationHistorique = copie((scenario.clones || []).concat(monde.seances)).map(assainirSeance).filter(Boolean);
  musculationSessionActive = scenario.seanceActive ? copie(scenario.seanceActive) : null;
  recettesPerso = copie(scenario.recettesPerso);
  cacheHabitudesSeance = null; cacheHabitudesProgrammes = null;
  const etatAvant = etatPro, sessionAvant = sessionUtilisateur, pseudoAvant = monPseudo;
  if (!monde.accesPro) { sessionUtilisateur = sessionUtilisateur || { id: 'u1', email: 'moi@exemple.test' }; etatPro = { systeme: true, utilisateur: sessionUtilisateur.id, abonnement: null }; }
  if (scenario.pseudo) { sessionUtilisateur = sessionUtilisateur || { id: 'u1', email: 'moi@exemple.test' }; monPseudo = { pseudo: scenario.pseudo, partage_seances: false }; } else monPseudo = null;
  if (typeof invaliderHistorique === 'function') invaliderHistorique(); else invaliderAjustement();
  const auj = todayStr();
  currentDate = shiftDate(auj, -decale);
  Object.keys(scenario.injections).forEach(d => Object.assign(getDay(d), scenario.injections[d]));
  if (typeof invaliderHistorique === 'function') invaliderHistorique(); else invaliderAjustement();
  const day = getDay(currentDate);
  let repasFinaux = null;
  if (scenario.viser && sumMeals(day).kcal > 0) {
    // Les repas du jour remis à l'échelle : à tel pourcentage de l'objectif (kcal) ou de ses protéines.
    const t0 = computeTargets(day, currentDate), s0 = sumMeals(day);
    const facteur = scenario.viser.p ? scenario.viser.p * t0.protein / Math.max(1, s0.p) : scenario.viser.kcal * t0.target / s0.kcal;
    const champs = scenario.viser.p ? ['p'] : ['kcal', 'p', 'c', 'f', 'grams'];
    Object.values(day.meals).forEach(l => (l || []).forEach(it => champs.forEach(c => { if (Number.isFinite(Number(it[c]))) it[c] = Math.round(Number(it[c]) * facteur * 10) / 10; })));
    repasFinaux = JSON.parse(JSON.stringify(day.meals));
  }
  const totals = sumMeals(day), t = computeTargets(day, currentDate);
  const constats = analyseCoach(day, totals, t).map(c => ({ cle: c.cle, prio: c.prio, icone: c.icone, texte: c.texte, action: c.action ? { libelle: c.action.libelle, faire: c.action.faire } : null }));
  etatPro = etatAvant; sessionUtilisateur = sessionAvant; monPseudo = pseudoAvant; musculationSessionActive = null;
  return { aujourdHui: auj, jour: currentDate, heure: new Date().getHours(), repasFinaux, constats };
}

(async () => {
  const sorties = [];
  let g = 0x2545f491;
  const alea = () => { g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; return g / 4294967296; };
  const entier = (a, b) => a + Math.floor(alea() * (b - a + 1));
  const choix = l => l[Math.floor(alea() * l.length)];
  const decalage = (jour, n) => new Date(Date.UTC(...jour.split('-').map((x, i) => i === 1 ? Number(x) - 1 : Number(x))) + n * 864e5).toISOString().slice(0, 10);
  const PSEUDOS = ['jambou', 'élise', "o'brien", 'a&b', 'zoé', 'karim'];
  const NOMS_RECETTES = ['Bol de skyr protéiné', 'Poulet curry coco', 'Omelette aux herbes', 'Salade de lentilles', 'Pâtes thon tomate', 'Porridge protéiné', 'Riz & légumes sautés', 'Wrap dinde'];
  const INGREDIENTS = [
    ['Blanc de poulet', 120, 160 / 1.2, 33 / 1.2, 0, 3], ['Skyr nature', 150, 63, 11, 4, 0.2], ['Oeufs', 120, 140, 12, 1, 10], ['Riz basmati cuit', 180, 130, 2.7, 28, 0.3],
    ['Lentilles cuites', 200, 115, 9, 20, 0.4], ['Thon au naturel', 100, 115, 26, 0, 1], ['Flocons d\'avoine', 60, 370, 13, 60, 7], ['Jambon blanc', 80, 110, 20, 1, 3],
    ['Whey chocolat', 30, 380, 78, 8, 6], ['Huile d\'olive', 10, 884, 0, 0, 100], ['Pâtes complètes cuites', 200, 150, 5.5, 29, 1.2], ['Saumon', 130, 200, 20, 0, 13]
  ];
  const recettePerso = i => {
    const nb = entier(2, 4), ingredients = [];
    for (let k = 0; k < nb; k++) { const [nom, grammes, kcal100, p100, c100, f100] = choix(INGREDIENTS); ingredients.push({ nom, grammes, kcal100, p100, c100, f100 }); }
    const r = { id: 'rp' + i + '-' + entier(1, 9999), nom: choix(NOMS_RECETTES), portions: entier(1, 3), ingredients };
    if (alea() < 0.5) r.repas = choix([['breakfast'], ['lunch', 'dinner'], ['snack'], ['breakfast', 'snack'], ['dinner']]);
    return r;
  };
  for (const fuseau of FUSEAUX) {
    process.env.TZ = fuseau;
    const { lancerNavigateur, ouvrirAppli } = require(path.join(SOURCE, 'tests', 'outils.js'));
    const navigateur = await lancerNavigateur();
    try {
      const { page, erreurs } = await ouvrirAppli(navigateur, { horloge: Date.UTC(2026, 11, 8, 11, 0) });
      const mondes = calculs.mondes.map((m, i) => [m, i]).filter(([m]) => m.fuseau === fuseau);
      for (let k = 0; k < PAR_FUSEAU; k++) {
        const [monde, rang] = mondes[k % mondes.length];
        const avance = alea() < 0.65 ? 0 : entier(1, 14);
        const auj = decalage(monde.aujourdHui, avance);
        const heure = alea() < 0.15 ? choix([7, 10, 11, 20, 22, 23]) : entier(0, 23), minute = choix([0, 30, 59]);
        const instant = await page.evaluate(([d, h, m]) => new Date(d + 'T' + String(h).padStart(2, '0') + ':' + String(m).padStart(2, '0') + ':00').getTime(), [auj, heure, minute]);
        await page.clock.setFixedTime(instant);
        const decale = alea() < 0.8 ? 0 : entier(1, 10);
        const scenario = { pseudo: alea() < 0.5 ? choix(PSEUDOS) : null, poidsVise: alea() < 0.5 ? entier(55, 95) + (alea() < 0.5 ? 0.5 : 0) : 0, recettesPerso: [], seanceActive: null, injections: {} };
        for (let i = 0, n = entier(0, 3); i < n; i++) scenario.recettesPerso.push(recettePerso(i));
        // De l'eau et des pas sur les jours autour du jour affiché (les comptes tirés au hasard en ont peu).
        const centre = decalage(auj, -decale);
        for (let i = 0; i <= 8; i++) {
          const d = decalage(centre, -i), inj = {};
          if (alea() < 0.55) inj.eauMl = entier(0, 3500);
          if (i === 0 && alea() < 0.5) inj.steps = entier(500, 14000);
          if (Object.keys(inj).length) scenario.injections[d] = inj;
        }
        // Des repas sur le jour affiché : ceux d'un autre jour du compte, entiers ou à moitié (les comptes tirés au hasard
        // n'ont souvent rien de noté ce jour-là).
        if (alea() < 0.6) {
          const avecRepas = Object.keys(monde.journees).filter(d => monde.journees[d] && monde.journees[d].meals && Object.values(monde.journees[d].meals).some(l => Array.isArray(l) && l.length));
          if (avecRepas.length) {
            const source = monde.journees[choix(avecRepas)];
            const meals = JSON.parse(JSON.stringify(source.meals));
            const coupe = alea();
            ['breakfast', 'lunch', 'snack', 'dinner'].forEach((r, i) => { if (coupe < 0.5 && i >= entier(1, 3)) meals[r] = []; });
            if (alea() < 0.25) Object.keys(meals).forEach(r => { meals[r] = (meals[r] || []).concat(JSON.parse(JSON.stringify(source.meals[choix(Object.keys(source.meals))] || []))); });
            scenario.injections[centre] = Object.assign(scenario.injections[centre] || {}, { meals });
          }
        }
        if (alea() < 0.3) scenario.viser = choix([{ kcal: 0.95 }, { kcal: 1 }, { kcal: 1.06 }, { kcal: 0.7 }, { kcal: 1.4 }, { p: 1.05 }, { p: 1.3 }]);
        if (alea() < 0.3 && monde.seances.length) {
          // Des séances en plus : des copies d'une séance du compte, hier, avant-hier, aujourd'hui, pour la récupération et le volume.
          scenario.clones = [];
          for (const d of [auj, decalage(auj, -1), decalage(auj, -2), decalage(auj, -3)].filter(() => alea() < 0.6)) {
            const c = JSON.parse(JSON.stringify(choix(monde.seances)));
            c.id = 'clone-' + d + '-' + entier(1, 9999); c.date = d;
            (c.exercices || []).forEach(e => (e.series || []).forEach(x => { x.fait = true; }));
            scenario.clones.push(c);
          }
        }
        if (alea() < 0.12 && monde.seances.length) {
          // Une séance en cours : une copie de la dernière, rejouée aujourd'hui, à moitié faite.
          const modele = JSON.parse(JSON.stringify(monde.seances[0]));
          modele.id = 'en-cours'; modele.date = auj;
          (modele.exercices || []).forEach(e => (e.series || []).forEach((s, j) => { s.fait = j % 2 === 0; }));
          scenario.seanceActive = modele;
        }
        const r = await page.evaluate(dansLaPage, [monde, decale, scenario]);
        if (r.aujourdHui !== auj) throw new Error(`l'horloge de la page dit ${r.aujourdHui}, pas ${auj}`);
        sorties.push({ fuseau, monde: rang, instant, scenario, ...r });
        if (erreurs.length) throw new Error(`cas ${sorties.length}, erreurs JavaScript dans la page : ` + erreurs.join(' | '));
      }
    } finally { await navigateur.close(); }
  }
  fs.mkdirSync(SORTIE, { recursive: true });
  fs.writeFileSync(path.join(SORTIE, 'coach.json'), JSON.stringify({ appli_calculs: calculs.appli_web, cas: sorties }) + '\n');
  const cles = {};
  sorties.forEach(s => s.constats.forEach(c => { cles[c.cle] = (cles[c.cle] || 0) + 1; }));
  console.log(`${sorties.length} cas ; constats par règle : ` + Object.keys(cles).sort().map(k => `${k} ${cles[k]}`).join(', '));
})().catch(e => { console.error(e); process.exit(1); });
