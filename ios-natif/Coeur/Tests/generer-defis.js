#!/usr/bin/env node
/* Les défis entre gymbros du cœur Swift (Defis.swift), vérifiés contre ceux de l'appli web : le nettoyage de ce que rend le
   serveur (`nettoyerDefi`), mon score (`scoreDefi`, séance en cours comprise), le classement (`classementDefi`), les textes
   (`valeurDefi`, quand, durée, invitation), les défis montrés (`defisHTML`), le rang et la victoire (`verifierDefis`),
   les exercices proposés (`majListeExercicesDefi`), l'XP de saison et les badges « Vainqueur » et de saison (`vitrineHTML`).
   Les comptes tirés au hasard de `calculs.json` fournissent séances, repas et profil.

   À relancer quand les défis changent dans l'appli web, après generer-calculs.js :
     node ios-natif/Coeur/Tests/generer-defis.js <dossier du dépôt mon-coach> [cas par fuseau] */
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const PAR_FUSEAU = Number(process.argv[3] || 70);
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const FUSEAUX = ['UTC', 'Europe/Paris', 'America/New_York'];
const calculs = JSON.parse(fs.readFileSync(path.join(SORTIE, 'calculs.json'), 'utf8'));

async function dansLaPage([monde, sc]) {
  const copie = v => v === undefined ? null : JSON.parse(JSON.stringify(v));
  appData = assainirJournees(copie(monde.journees));
  userProfile = assainirProfil(copie(monde.profil)) || { height: 175, age: 25, gender: 'm', weight: 70 };
  musculationProgrammes = copie(monde.programmes).map(assainirProgramme).filter(Boolean);
  musculationHistorique = copie(monde.seances).map(assainirSeance).filter(Boolean);
  musculationExosPerso = []; exercicesCommunaute = [];
  cacheHabitudesSeance = null; cacheHabitudesProgrammes = null; memoSaisonsPassees = null;
  if (typeof invaliderHistorique === 'function') invaliderHistorique(); else invaliderAjustement();
  const etatAvant = etatPro, sessionAvant = sessionUtilisateur;
  if (!monde.accesPro) { sessionUtilisateur = sessionUtilisateur || { id: 'u1', email: 'moi@exemple.test' }; etatPro = { systeme: true, utilisateur: sessionUtilisateur.id, abonnement: null }; }
  currentDate = todayStr();
  const auj = todayStr();
  // La séance en cours : les exercices d'une séance, séries cochées.
  musculationSessionActive = sc.active ? { exercices: copie(musculationHistorique[sc.active.indice % musculationHistorique.length].exercices || []).map(e => ({ ...e, series: (e.series || []).map(x => ({ ...x, fait: true })) })) } : null;
  monPseudo = sc.monPseudo ? { pseudo: sc.monPseudo } : null;
  // Les défis tels que le serveur les rend, certains abîmés.
  const nettoyes = sc.bruts.map(r => nettoyerDefi(copie(r)));
  defisGymbros = nettoyes.filter(Boolean);
  const classementDe = d => classementDefi(d).map(x => ({ pseudo: x.pseudo, moi: !!x.moi, score: x.score }));
  const defis = defisGymbros.map(d => ({
    id: d.id, score: scoreDefi(d), classement: classementDe(d),
    quand: (() => { const fini = d.fin < auj, jours = Math.round((Date.parse(d.fin) - Date.parse(auj)) / 864e5) + 1; return fini ? 'terminé le ' + dateCourteFr(d.fin) : jours > 1 ? 'encore ' + jours + ' j' : 'dernier jour'; })(),
    duree: Math.round((Date.parse(d.fin) - Date.parse(d.debut)) / 864e5) + 1,
    invitation: `${d.createur ? '@' + d.createur : 'Un gymbro'} te lance un défi : ${CRITERES_DEFI[d.critere].explication} sur ${Math.round((Date.parse(d.fin) - Date.parse(d.debut)) / 864e5) + 1} jours.`,
    valeurs: sc.valeurs.map(v => { const h = document.createElement('div'); h.innerHTML = valeurDefi(d, v); const s = h.querySelector('small'); const u = s.textContent; s.remove(); return [h.textContent, u]; })
  }));
  const montres = invitationsDefis().concat(defisGymbros.filter(d => d.monStatut === 'accepte' && d.fin >= auj), defisGymbros.filter(d => d.monStatut === 'accepte' && d.fin < auj).slice(0, 3)).map(d => d.id);
  const invitations = invitationsDefis().map(d => d.id);
  // Le rang et la victoire.
  const appels = { fetes: [], depasses: [] };
  const ancienneFete = window.celebrer, ancienDepassement = window.signalerDepassement, ancienRecaler = window.recalerXP;
  window.celebrer = (t, s, i) => { appels.fetes.push([t, s, i]); };
  window.signalerDepassement = (d, devant) => { appels.depasses.push([d.id, devant.pseudo]); };
  window.recalerXP = () => {};
  localStorage.setItem(DEFIS_RANGS_LS, JSON.stringify(sc.rangsVus));
  localStorage.setItem(DEFIS_GAGNES_LS, JSON.stringify(sc.gagnesAvant));
  verifierDefis();
  const verdict = { rangs: JSON.parse(localStorage.getItem(DEFIS_RANGS_LS)), gagnes: JSON.parse(localStorage.getItem(DEFIS_GAGNES_LS)), fetes: appels.fetes, depasses: appels.depasses };
  window.celebrer = ancienneFete; window.signalerDepassement = ancienDepassement; window.recalerXP = ancienRecaler;
  // Les exercices proposés.
  const exos = document.getElementById('defi-exos');
  defiBrouillon = { exercice: sc.choisi, jours: sc.jours, critere: sc.critere, amis: new Set(['ami']) };
  gymbroLiens = [{ pseudo: 'ami', statut: 'acceptee' }];
  document.getElementById('defi-recherche').value = sc.recherche;
  majListeExercicesDefi(); majFormDefi();
  const propositions = [...exos.querySelectorAll('button')].map(b => b.dataset.id);
  const explication = document.getElementById('defi-explication').textContent;
  const libelleChoisi = sc.choisi && trouverExercice(sc.choisi) ? libelleExercice(trouverExercice(sc.choisi)) : null;
  defiBrouillon = null;
  // L'XP de saison et les badges de victoire, avec des défis gagnés (certains hors saison).
  localStorage.setItem(DEFIS_GAGNES_LS, JSON.stringify(sc.gagnes));
  memoSaisonsPassees = null;
  const p = passeSaison();
  const base = badgesUtilisateur();
  vitrineHTML(base, p);
  const extra = badgesVitrine.slice(base.length).map(b => ({ nom: b.nom, detail: b.detail, valeur: String(b.valeur), explication: b.explication, g: b.g, saison: b.saison || null }));
  const saison = { xp: p.xp, palier: p.palier, defiGymbro: p.detail.defiGymbro };
  localStorage.removeItem(DEFIS_RANGS_LS); localStorage.removeItem(DEFIS_GAGNES_LS);
  etatPro = etatAvant; sessionUtilisateur = sessionAvant;
  return { aujourdHui: auj, active: copie(musculationSessionActive), nettoyes: sc.bruts.map((r, i) => { const n = nettoyerDefi(copie(r)); return n ? { ...n } : null; }), defis, montres, invitations, verdict, propositions, explication, libelleChoisi, saison, extra };
}

(async () => {
  const sorties = [];
  let g = 0x5a3c9d1;
  const alea = () => { g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; return g / 4294967296; };
  const entier = (a, b) => a + Math.floor(alea() * (b - a + 1));
  const choix = l => l[Math.floor(alea() * l.length)];
  const decalage = (jour, n) => new Date(Date.UTC(...jour.split('-').map((x, i) => i === 1 ? Number(x) - 1 : Number(x))) + n * 864e5).toISOString().slice(0, 10);
  const uuid = () => Array.from({ length: 36 }, (_, i) => [8, 13, 18, 23].includes(i) ? '-' : '0123456789abcdef'[entier(0, 15)]).join('');
  const PSEUDOS = ['Moi', 'alex', 'zoe', 'Léa', 'tom_fit', 'sam.run', 'Zoé', 'bob'];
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
        const moi = choix(['Moi', 'moi', 'MOI', null]);
        // Des défis sur des exercices et des jours de ses séances.
        const bruts = [];
        for (let n = entier(1, 5); n > 0; n--) {
          const s = choix(monde.seances), exos = (s.exercices || []).filter(e => e && e.exerciceId);
          const debut = decalage(typeof s.date === 'string' ? s.date : auj, -entier(0, 12)), duree = choix([7, 14, 30]);
          const membres = [];
          for (const p of PSEUDOS.slice().sort(() => alea() - 0.5).slice(0, entier(1, 5))) membres.push({ pseudo: p, statut: choix(['accepte', 'accepte', 'invite', 'refuse']), score: choix([0, entier(0, 400), entier(0, 400) / 2, 1e8, -5, 'abc', null, 120, 120]) });
          if (moi && alea() < 0.85 && !membres.some(m => m.pseudo.toLowerCase() === moi.toLowerCase())) membres.push({ pseudo: moi, statut: choix(['accepte', 'accepte', 'invite']), score: entier(0, 300) });
          const r = {
            id: alea() < 0.04 ? 'pas-un-uuid' : uuid(), createur: choix(['alex', 'zoe', '', null, 'Moi']),
            exercice_id: exos.length && alea() < 0.9 ? choix(exos).exerciceId : 'inconnu', exercice_nom: choix(['Développé couché', 'Squat', 'Tractions', '', null]),
            critere: choix(['charge', 'reps', 'tonnage', 'charge', 'reps', 'autre']), debut: alea() < 0.05 ? 'demain' : debut + (alea() < 0.3 ? 'T00:00:00' : ''),
            fin: decalage(debut, duree - 1), mon_statut: choix(['accepte', 'accepte', 'invite']), membres
          };
          bruts.push(r);
        }
        const gagnes = (n => Array.from({ length: n }, (_, i) => ({ id: uuid(), exercice: choix(['Squat', 'Traction', 'Développé couché']), critere: choix(['charge', 'reps']),
          fin: decalage(auj, alea() < 0.75 ? -entier(0, 20) : -entier(40, 400)) })))(choix([0, 0, 1, 2, 5, 13, 14, 16]));
        const sc = {
          bruts, monPseudo: moi, active: alea() < 0.3 ? { indice: entier(0, 40) } : null,
          valeurs: [0, 12, 80, 112.5, 9999.9, 10000, 24680, 1234567],
          rangsVus: Object.fromEntries(bruts.filter(() => alea() < 0.7).map(r => [r.id, choix([1, 2, 3, 0])])),
          gagnesAvant: gagnes.slice(0, entier(0, 2)),
          gagnes, recherche: choix(['', '', 'dev', 'squat', 'curl', 'zzz', 'Traction', 'é']), jours: choix([7, 14, 30]), critere: choix(['charge', 'reps', 'tonnage']),
          choisi: alea() < 0.7 ? (bruts[0].exercice_id) : null
        };
        const r = await page.evaluate(dansLaPage, [monde, sc]);
        if (r.aujourdHui !== auj) throw new Error(`l'horloge de la page dit ${r.aujourdHui}, pas ${auj}`);
        sorties.push({ fuseau, monde: rang, sc, ...r });
        if (erreurs.length) throw new Error(`cas ${sorties.length}, erreurs JavaScript dans la page : ` + erreurs.join(' | '));
      }
    } finally { await navigateur.close(); }
  }
  fs.mkdirSync(SORTIE, { recursive: true });
  fs.writeFileSync(path.join(SORTIE, 'defis.json'), JSON.stringify({ appli_calculs: calculs.appli_web, cas: sorties }) + '\n');
  const n = f => sorties.reduce((a, s) => a + f(s), 0);
  console.log(`${sorties.length} cas ; ${n(s => s.defis.length)} défis (${n(s => s.defis.filter(d => d.score > 0).length)} avec un score), ${n(s => s.verdict.fetes.length)} victoires, ${n(s => s.verdict.depasses.length)} dépassements, ${n(s => s.extra.length)} badges en plus, ${n(s => s.saison.defiGymbro > 0 ? 1 : 0)} saisons avec de l'XP de défi`);
})().catch(e => { console.error(e); process.exit(1); });
