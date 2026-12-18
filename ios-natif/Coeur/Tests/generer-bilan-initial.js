#!/usr/bin/env node
/* Le bilan initial de la première connexion du cœur Swift (BilanInitial.swift), vérifié contre l'appli web : ce que `onbSuivant(2)`
   reproche aux réponses de la première étape, et l'objectif que `onbCalculerApercu` calcule (l'objectif, le métabolisme, la dépense,
   les macros, le plancher). Des réponses tirées au hasard, valables ou non.

   À relancer quand le questionnaire change dans l'appli web :
     node ios-natif/Coeur/Tests/generer-bilan-initial.js <dossier du dépôt mon-coach> [nombre de cas]
   (le dépôt mon-coach doit avoir ses dépendances : npm ci). */
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const NB = Number(process.argv[3] || 500);
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const { lancerNavigateur, ouvrirAppli } = require(path.join(SOURCE, 'tests', 'outils.js'));

async function dansLaPage(cas) {
  const sortie = [];
  for (const c of cas) {
    document.getElementById('onb-age').value = c.age;
    document.getElementById('onb-taille').value = c.taille;
    document.getElementById('onb-poids').value = c.poids;
    onbReponses.gender = c.genre; onbReponses.pasHabituels = c.pas; onbReponses.goal = c.objectif;
    onbEtape = 1;
    document.getElementById('onb-erreur-1').textContent = '';
    onbSuivant(2);
    const erreur = document.getElementById('onb-erreur-1').textContent;
    let apercu = null;
    if (!erreur && c.pas && c.objectif) {
      onbCalculerApercu();
      apercu = {
        cible: document.getElementById('onb-cible').textContent,
        lignes: [...document.querySelectorAll('#onb-detail .onb-ligne')].map(l => [l.children[0].textContent, l.children[1].textContent]),
        plancher: (document.querySelector('#onb-detail .onb-plancher') || {}).textContent || null
      };
    }
    sortie.push({ ...c, erreur, apercu });
  }
  return sortie;
}

(async () => {
  let g = 0x2f6e2b1;
  const alea = () => { g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; return g / 4294967296; };
  const entier = (a, b) => a + Math.floor(alea() * (b - a + 1));
  const cas = [];
  for (let i = 0; i < NB; i++) {
    const valable = alea() < 0.75;
    cas.push({
      genre: alea() < 0.04 ? null : ['m', 'f'][entier(0, 1)],
      age: valable ? String(entier(14, 100)) : alea() < 0.5 ? String(entier(1, 13)) : alea() < 0.5 ? '' : String(entier(101, 140)),
      taille: valable ? String(entier(120, 230)) : alea() < 0.5 ? String(entier(80, 119)) : alea() < 0.5 ? '' : String(entier(231, 260)),
      poids: valable ? String(entier(300, 3000) / 10) : alea() < 0.5 ? String(entier(100, 299) / 10) : alea() < 0.5 ? '' : String(entier(3001, 4000) / 10),
      pas: [3000, 6000, 10000, 14000][entier(0, 3)], objectif: ['seche', 'maintien', 'masse', 'recomposition'][entier(0, 3)]
    });
  }
  const navigateur = await lancerNavigateur();
  try {
    const { page, erreurs } = await ouvrirAppli(navigateur, { horloge: Date.UTC(2026, 11, 8, 11, 0) });
    const sortie = await page.evaluate(dansLaPage, cas);
    if (erreurs.length) throw new Error('erreurs dans la page : ' + erreurs.join(' | '));
    fs.mkdirSync(SORTIE, { recursive: true });
    fs.writeFileSync(path.join(SORTIE, 'bilan-initial.json'), JSON.stringify({ aujourdHui: '2026-12-08', cas: sortie }) + '\n');
    const planchers = sortie.filter(s => s.apercu && s.apercu.plancher).length, erreursN = sortie.filter(s => s.erreur).length;
    console.log(`${sortie.length} cas, ${erreursN} avec une erreur, ${sortie.filter(s => s.apercu).length} aperçus dont ${planchers} au plancher`);
  } finally { await navigateur.close(); }
})().catch(e => { console.error(e); process.exit(1); });
