#!/usr/bin/env node
/* « Mes séances prévues » (Profil) du cœur Swift (SeancesPrevues.swift), vérifié contre l'appli web : ce que `renderSeancesPrevues`
   écrit (séance du jour, jours à venir, jours de séance, programme de chaque jour) et ce que deviennent les réglages du profil après
   chaque geste (`choisirModeSeances`, `basculerJourSeance`, `choisirProgrammeJour`, `definirSeanceDuJour`). Ce script reprend les
   comptes de `calculs.json`, avance l'horloge, rejoue des gestes tirés au hasard et note l'écran et le profil.

   À relancer quand cet écran change dans l'appli web, après generer-calculs.js :
     node ios-natif/Coeur/Tests/generer-seances-prevues.js <dossier du dépôt mon-coach> [cas par fuseau]
   (le dépôt mon-coach doit avoir ses dépendances : npm ci). */
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const PAR_FUSEAU = Number(process.argv[3] || 120);
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const FUSEAUX = ['UTC', 'Europe/Paris', 'America/New_York'];
const calculs = JSON.parse(fs.readFileSync(path.join(SORTIE, 'calculs.json'), 'utf8'));

async function dansLaPage([monde, gestes]) {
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
  const faits = [];
  for (const g of gestes) {
    if (g[0] === 'mode') choisirModeSeances(g[1]);
    else if (g[0] === 'jour') basculerJourSeance(g[1]);
    else if (g[0] === 'programme') choisirProgrammeJour(g[1], g[2]);
    else if (g[0] === 'aujourdhui') definirSeanceDuJour(g[1]);
    faits.push(g);
  }
  renderSeancesPrevues();
  const el = document.getElementById('seances-prevues-contenu');
  const lignes = [...el.querySelectorAll('.sp-ligne')].map(l => ({
    jour: l.querySelector('.sp-quand').childNodes[0].textContent, heure: (l.querySelector('.sp-quand small') || {}).textContent || '',
    nom: l.querySelector('.sp-nom b').textContent, detail: l.querySelector('.sp-nom small').textContent, kcal: l.querySelector('.sp-kcal').textContent,
    duJour: l.classList.contains('sp-ligne--jour') }));
  const sortie = {
    aujourdHui: todayStr(), profil: copie(userProfile.seancesPrevues === undefined ? null : userProfile.seancesPrevues),
    titres: [...el.querySelectorAll('.sp-titre')].map(x => x.textContent), notes: [...el.querySelectorAll('.sp-note')].map(x => x.textContent), lignes,
    actions: [...el.querySelectorAll('.sp-actions button')].map(b => b.textContent),
    jours: [...el.querySelectorAll('.sp-jours button')].map(b => ({ label: b.getAttribute('aria-label'), actif: b.getAttribute('aria-pressed') === 'true' })),
    programmes: [...el.querySelectorAll('.sp-prog')].map(l => ({ nom: l.querySelector('span').textContent,
      options: [...l.querySelectorAll('option')].map(o => ({ valeur: o.value, texte: o.textContent, choisi: o.selected })) })),
    prevues: prochainesSeances(7).map(s => [s.date, s.source, Math.round(s.kcal)]), gestes: faits
  };
  etatPro = etatAvant; sessionUtilisateur = sessionAvant;
  return sortie;
}

(async () => {
  const sorties = [];
  let g = 0x7a3c91d5;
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
        const avance = k < mondes.length ? 0 : entier(0, 40);
        const auj = decalage(monde.aujourdHui, avance);
        const instant = await page.evaluate(d => new Date(d + 'T10:00:00').getTime(), auj);
        await page.clock.setFixedTime(instant);
        // Des gestes au hasard (aucun au tout début : l'écran tel que le compte le montre).
        const gestes = [];
        const n = k < mondes.length ? 0 : entier(1, 4);
        for (let i = 0; i < n; i++) {
          const t = entier(0, 3);
          if (t === 0) gestes.push(['mode', ['auto', 'jours', 'off'][entier(0, 2)]]);
          else if (t === 1) gestes.push(['jour', entier(0, 6)]);
          else if (t === 2) gestes.push(['programme', entier(0, 6), monde.programmes.length && alea() < 0.7 ? monde.programmes[entier(0, monde.programmes.length - 1)].id : '']);
          else gestes.push(['aujourdhui', alea() < 0.5]);
        }
        const r = await page.evaluate(dansLaPage, [monde, gestes]);
        if (r.aujourdHui !== auj) throw new Error(`l'horloge de la page dit ${r.aujourdHui}, pas ${auj}`);
        sorties.push({ fuseau, monde: rang, ...r });
        if (erreurs.length) throw new Error(`cas ${sorties.length}, erreurs JavaScript dans la page : ` + erreurs.join(' | '));
      }
    } finally { await navigateur.close(); }
  }
  fs.mkdirSync(SORTIE, { recursive: true });
  fs.writeFileSync(path.join(SORTIE, 'seances-prevues.json'), JSON.stringify({ appli_calculs: calculs.appli_web, cas: sorties }) + '\n');
  const avecLigne = sorties.filter(s => s.lignes.length).length, avecProg = sorties.filter(s => s.programmes.length).length;
  const modes = ['auto', 'jours', 'off'].map(m => `${m} ${sorties.filter(s => (s.profil && s.profil.mode || 'auto') === m).length}`).join(', ');
  console.log(`${sorties.length} cas, ${avecLigne} avec des séances prévues, ${avecProg} avec le choix des programmes (${modes})`);
})().catch(e => { console.error(e); process.exit(1); });
