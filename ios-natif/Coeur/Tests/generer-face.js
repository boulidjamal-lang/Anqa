#!/usr/bin/env node
/* La fiche d'un gymbro face à moi (FaceAFace.swift), vérifiée contre celle de l'appli web (`profilGymbroHTML`, `ficheGymbroHTML`) :
   le verdict de la semaine, la régularité sur 8 semaines, ses records, ce qu'il travaille, le duel sur les exercices communs et ses
   dernières séances. Les séances de deux comptes tirés au hasard (`calculs.json`) font moi et lui.

   À relancer quand la fiche change dans l'appli web, après generer-calculs.js :
     node ios-natif/Coeur/Tests/generer-face.js <dossier du dépôt mon-coach> [cas par fuseau] */
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const PAR_FUSEAU = Number(process.argv[3] || 50);
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const FUSEAUX = ['UTC', 'Europe/Paris', 'America/New_York'];
const calculs = JSON.parse(fs.readFileSync(path.join(SORTIE, 'calculs.json'), 'utf8'));

async function dansLaPage([monde, autre, sc]) {
  const copie = v => v === undefined ? null : JSON.parse(JSON.stringify(v));
  userProfile = assainirProfil(copie(monde.profil)) || { height: 175, age: 25, gender: 'm', weight: 70 };
  musculationProgrammes = []; musculationSessionActive = null; musculationExosPerso = []; exercicesCommunaute = [];
  musculationHistorique = copie(monde.seances).map(assainirSeance).filter(Boolean);
  const auj = todayStr(), depuis90 = decalerJours(auj, -90);
  const miennes = musculationHistorique.filter(h => h.date >= depuis90);
  // Ses séances : celles d'un autre compte, ramenées pour que la plus récente tombe `recul` jours avant aujourd'hui.
  let brutes = copie(autre.seances).map(assainirSeance).filter(Boolean);
  if (brutes.length) {
    const dernier = brutes.map(h => h.date).sort().pop();
    const delta = Math.round((Date.parse(auj) - Date.parse(dernier)) / 864e5) - sc.recul;
    brutes.forEach(h => { h.date = decalerJours(h.date, delta); });
  }
  let siennes = sc.vide ? [] : brutes.filter(h => h.date >= depuis90 && h.date <= auj).map((h, i) => ({ h, i })).sort((a, b) => a.h.date < b.h.date ? 1 : a.h.date > b.h.date ? -1 : a.i - b.i).map(x => x.h);
  // Ses dernières séances plus lourdes (de quoi battre des records) et des séries cochées.
  if (sc.boost) siennes.slice(0, sc.boostN).forEach(h => (h.exercices || []).forEach(e => (e.series || []).forEach(x => { x.fait = true; if (Number(x.poids) > 0) x.poids = Math.round(Number(x.poids) * sc.boost * 2) / 2; })));
  seancesGymbros = { ami: { quand: Date.now(), seances: siennes } };
  profilsGymbros = { ami: { bio: '', avatar: null, membreDepuis: sc.depuis } };
  saisonsGymbros = sc.xp == null ? [] : [{ pseudo: 'ami', saison: { id: sc.autreSaison ? '1999-1' : saisonDe(auj).id, xp: sc.xp } }];
  gymbroDuelTout = true;
  const racine = document.createElement('div');
  racine.innerHTML = profilGymbroHTML('ami', siennes) + (siennes.length ? ficheGymbroHTML('ami', siennes, miennes) : '');
  const T = (n, s) => { const e = n.querySelector(s); return e ? e.textContent : null; };
  const L = (n, s) => [...n.querySelectorAll(s)];
  const sem = racine.querySelector('.gsem');
  const regCarte = L(racine, '.gb-carte').find(c => c.querySelector('.greg'));
  const gliste = racine.querySelector('.gliste');
  const duelCarte = L(racine, '.gb-carte').find(c => c.querySelector('.gduel-bilan'));
  return {
    aujourdHui: auj,
    miennes: copie(miennes), siennes: copie(siennes),
    verdict: sem ? sem.querySelector('.gsem-verdict').innerHTML : null,
    lignes: sem ? L(sem, '.gvs-l').map(l => { const b = l.querySelectorAll('b'); return [b[0].textContent, l.querySelector('span').textContent, b[1].textContent, b[0].classList.contains('gagne'), b[1].classList.contains('gagne')]; }) : [],
    chiffres: regCarte ? L(regCarte, '.greg-chiffres > div').map(d => [d.querySelector('b').textContent, d.querySelector('small').textContent]) : [],
    colonnes: regCarte ? L(regCarte, '.greg-c').map(c => [parseInt(c.querySelector('.g1').style.height), parseInt(c.querySelector('.g2').style.height), c.querySelector('small').textContent, c.classList.contains('cours')]) : [],
    records: gliste ? L(gliste, '.gli').map(r => [T(r, 'b'), T(r, 'small'), T(r, '.gli-top b')]) : [],
    recordsPlus: gliste ? T(gliste, '.gplus-note') : null,
    muscles: L(racine, '.gmu:not(.gmu-tete)').map(m => [m.querySelector('span').textContent, parseInt(m.querySelector('.gmu-b i').style.width), m.querySelector('b').textContent, m.querySelector('em').textContent]),
    bilanDuels: duelCarte ? duelCarte.querySelector('.gduel-bilan').innerHTML : null,
    duels: L(racine, '.gexo').map(x => { const e = x.querySelector('.gecart'), s = x.querySelectorAll('.gduel-l span'); return [x.querySelector('b').textContent, e ? e.textContent : '', parseInt(x.querySelector('.g1').style.width), s[0].textContent, s[1].textContent, s[0].classList.contains('gagne'), s[1].classList.contains('gagne')]; }),
    seances: L(racine, '.gseance').map(s => [T(s, '.gseance-t b'), !!s.querySelector('.grec'), T(s, 'small'), L(s, 'li').map(li => [li.querySelector('span').textContent, li.querySelector('small').textContent, li.querySelector('em').textContent]), T(s, '.gplus-note')]),
    entete: L(racine, '.profil-gymbro-chiffres > *').map(e => e.textContent),
    tete: !!racine.querySelector('.gface-p'),
    anneau: siennes.some(h => h && h.date === auj)
  };
}

(async () => {
  const sorties = [];
  let g = 0x3b9aca7;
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
        const [autre, rangAutre] = mondes[(k * 7 + 3) % mondes.length];
        const auj = decalage(monde.aujourdHui, alea() < 0.6 ? 0 : entier(1, 30));
        const instant = await page.evaluate(d => new Date(d + 'T12:00:00').getTime(), auj);
        await page.clock.setFixedTime(instant);
        const sc = { recul: entier(0, 9), vide: alea() < 0.05, depuis: Date.UTC(2023, 0, 1) + Math.floor(alea() * 1e11), xp: alea() < 0.7 ? entier(0, 14000) : null, autreSaison: alea() < 0.15, boost: alea() < 0.7 ? 1.1 + alea() * 0.6 : 0, boostN: entier(1, 3) };
        const r = await page.evaluate(dansLaPage, [monde, autre, sc]);
        if (r.aujourdHui !== auj) throw new Error(`l'horloge de la page dit ${r.aujourdHui}, pas ${auj}`);
        sorties.push({ fuseau, monde: rang, autre: rangAutre, sc, ...r });
        if (erreurs.length) throw new Error(`cas ${sorties.length}, erreurs JavaScript dans la page : ` + erreurs.join(' | '));
      }
    } finally { await navigateur.close(); }
  }
  fs.mkdirSync(SORTIE, { recursive: true });
  fs.writeFileSync(path.join(SORTIE, 'face.json'), JSON.stringify({ appli_calculs: calculs.appli_web, cas: sorties }) + '\n');
  const n = f => sorties.reduce((a, s) => a + f(s), 0);
  console.log(`${sorties.length} cas ; ${n(s => s.records.length)} records, ${n(s => s.duels.length)} duels, ${n(s => s.muscles.length)} muscles, ${n(s => s.seances.length)} séances, ${n(s => s.seances.filter(x => x[1]).length)} avec record`);
})().catch(e => { console.error(e); process.exit(1); });
