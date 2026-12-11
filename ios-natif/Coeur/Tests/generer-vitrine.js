#!/usr/bin/env node
/* La vitrine du profil du cœur Swift (Vitrine.swift), vérifiée contre celle de l'appli web : les trois chiffres, la grille de
   régularité (`regulariteHTML`) et les badges (`badgesUtilisateur`) de comptes tirés au hasard (ceux de `calculs.json`),
   avec de l'eau, des repas, des séances en plus (records, séries) et des gymbros.

   À relancer quand la vitrine change dans l'appli web, après generer-calculs.js :
     node ios-natif/Coeur/Tests/generer-vitrine.js <dossier du dépôt mon-coach> [cas par fuseau] */
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const PAR_FUSEAU = Number(process.argv[3] || 90);
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const FUSEAUX = ['UTC', 'Europe/Paris', 'America/New_York'];
const calculs = JSON.parse(fs.readFileSync(path.join(SORTIE, 'calculs.json'), 'utf8'));

async function dansLaPage([monde, scenario]) {
  const copie = v => v === undefined ? null : JSON.parse(JSON.stringify(v));
  appData = assainirJournees(copie(monde.journees));
  userProfile = assainirProfil(copie(monde.profil)) || { height: 175, age: 25, gender: 'm', weight: 70 };
  musculationProgrammes = copie(monde.programmes).map(assainirProgramme).filter(Boolean);
  musculationHistorique = copie(scenario.clones.concat(monde.seances)).map(assainirSeance).filter(Boolean);
  musculationSessionActive = null;
  cacheHabitudesSeance = null; cacheHabitudesProgrammes = null;
  const etatAvant = etatPro, sessionAvant = sessionUtilisateur;
  if (!monde.accesPro) { sessionUtilisateur = sessionUtilisateur || { id: 'u1', email: 'moi@exemple.test' }; etatPro = { systeme: true, utilisateur: sessionUtilisateur.id, abonnement: null }; }
  currentDate = todayStr();
  Object.keys(scenario.injections).forEach(d => Object.assign(getDay(d), scenario.injections[d]));
  gymbroLiens = Array.from({ length: scenario.gymbros }, () => ({ statut: 'acceptee' }));
  // Des jours des sept derniers à moins de 10 % de l'objectif : leurs repas remis à l'échelle.
  const repasFinaux = {};
  if (scenario.cible) {
    for (let i = 1; i <= 7; i++) {
      const d = shiftDate(todayStr(), -i), jour = getDay(d), s0 = sumMeals(jour);
      if (!(s0.kcal > 0) || scenario.cible[i - 1] == null) continue;
      const facteur = scenario.cible[i - 1] * computeTargets(jour, d).target / s0.kcal;
      Object.values(jour.meals).forEach(l => (l || []).forEach(it => ['kcal', 'p', 'c', 'f', 'grams'].forEach(c => { if (Number.isFinite(Number(it[c]))) it[c] = Math.round(Number(it[c]) * facteur * 10) / 10; })));
      repasFinaux[d] = JSON.parse(JSON.stringify(jour.meals));
    }
  }
  if (typeof invaliderHistorique === 'function') invaliderHistorique(); else invaliderAjustement();
  const niv = niveauUtilisateur();
  const lire = html => { const d = document.createElement('div'); d.innerHTML = html; return d; };
  const reg = lire(regulariteHTML());
  const regularite = {
    cases: [...reg.querySelectorAll('.reg-grille i')].map(i => ({ vide: i.classList.contains('vide'), niveau: Number((i.className.match(/\bn(\d)\b/) || [0, 0])[1]), auj: i.classList.contains('auj'), jour: i.getAttribute('title') })),
    resume: reg.querySelector('.frise-tete span').textContent, mois: [...reg.querySelectorAll('.reg-mois span')].map(s => s.textContent)
  };
  const badges = badgesUtilisateur().map(b => ({ cle: b.cle, nom: b.nom, detail: b.detail, ok: !!b.ok, valeur: String(b.valeur == null ? '' : b.valeur), explication: b.explication,
    niveau: b.niveau == null ? 0 : b.niveau, seuils: b.seuils || [], unite: b.unite || '', progres: b.progres ? [b.progres.v, b.progres.but] : null }));
  const r = { aujourdHui: todayStr(), repasFinaux, chiffres: { seances: musculationHistorique.length, joursSuivis: niv.joursNotes, dAffilee: joursDAffilee() }, regularite, badges };
  etatPro = etatAvant; sessionUtilisateur = sessionAvant;
  return r;
}

(async () => {
  const sorties = [];
  let g = 0x1b873593;
  const alea = () => { g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; return g / 4294967296; };
  const entier = (a, b) => a + Math.floor(alea() * (b - a + 1));
  const choix = l => l[Math.floor(alea() * l.length)];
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
        const avance = alea() < 0.6 ? 0 : entier(1, 40);
        const auj = decalage(monde.aujourdHui, avance);
        const instant = await page.evaluate(([d, h]) => new Date(d + 'T' + String(h).padStart(2, '0') + ':15:00').getTime(), [auj, entier(6, 22)]);
        await page.clock.setFixedTime(instant);
        const scenario = { clones: [], injections: {}, gymbros: choix([0, 0, 0, 1, 2, 3, 6, 11]), cible: alea() < 0.45 ? Array.from({ length: 7 }, () => alea() < 0.85 ? 0.88 + alea() * 0.24 : null) : null };
        const eauHaute = alea() < 0.35;
        // De l'eau et des repas sur les jours récents (les comptes tirés au hasard en ont peu).
        const avecRepas = Object.keys(monde.journees).filter(d => monde.journees[d] && monde.journees[d].meals && Object.values(monde.journees[d].meals).some(l => Array.isArray(l) && l.length));
        for (let i = 0; i <= 40; i++) {
          const d = decalage(auj, -i), inj = {};
          if (i < 9 && alea() < 0.6) inj.eauMl = eauHaute ? entier(3200, 6000) : entier(0, 3800);
          if (i < 30 && avecRepas.length && alea() < (scenario.cible ? 0.8 : 0.35)) inj.meals = JSON.parse(JSON.stringify(monde.journees[choix(avecRepas)].meals));
          if (Object.keys(inj).length) scenario.injections[d] = inj;
        }
        // Des séances en plus : plus lourdes que les anciennes, ce mois-ci (records), et d'autres plus loin.
        if (monde.seances.length && alea() < 0.6) {
          for (const delta of [entier(0, 25), entier(26, 90), entier(0, 25)].filter(() => alea() < 0.7)) {
            const c = JSON.parse(JSON.stringify(choix(monde.seances)));
            c.id = 'clone-' + delta + '-' + entier(1, 9999); c.date = decalage(auj, -delta);
            (c.exercices || []).forEach(e => (e.series || []).forEach(x => { x.fait = true; if (Number(x.poids) > 0) x.poids = Math.round(Number(x.poids) * (delta < 26 ? 1.4 : 0.8) * 2) / 2; }));
            scenario.clones.push(c);
          }
          scenario.clones.sort((a, b) => a.date < b.date ? 1 : a.date > b.date ? -1 : 0);
        }
        const r = await page.evaluate(dansLaPage, [monde, scenario]);
        if (r.aujourdHui !== auj) throw new Error(`l'horloge de la page dit ${r.aujourdHui}, pas ${auj}`);
        sorties.push({ fuseau, monde: rang, scenario, ...r });
        if (erreurs.length) throw new Error(`cas ${sorties.length}, erreurs JavaScript dans la page : ` + erreurs.join(' | '));
      }
    } finally { await navigateur.close(); }
  }
  fs.mkdirSync(SORTIE, { recursive: true });
  fs.writeFileSync(path.join(SORTIE, 'vitrine.json'), JSON.stringify({ appli_calculs: calculs.appli_web, cas: sorties }) + '\n');
  const gagnes = {};
  sorties.forEach(s => s.badges.forEach(b => { if (b.ok) gagnes[b.cle] = (gagnes[b.cle] || 0) + 1; }));
  console.log(`${sorties.length} cas ; badges gagnés : ` + Object.keys(gagnes).sort().map(k => `${k} ${gagnes[k]}`).join(', '));
})().catch(e => { console.error(e); process.exit(1); });
