#!/usr/bin/env node
/* Les cartes des repas de l'écran Repas, vérifiées contre l'appli web (`renderMeals`, `friseJourneeHTML`) : le nombre d'aliments,
   l'invitation d'un repas vide, la barre d'équilibre (part des calories de chaque macro), les macros du repas en grammes, la
   teinte de chaque aliment (sa macro dominante), et l'apport conseillé d'un repas vide (part de l'objectif du jour).

   À relancer quand ces règles changent dans l'appli web :
     node ios-natif/Coeur/Tests/generer-repas-cartes.js <dossier du dépôt mon-coach> */
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');

(async () => {
  let g = 0x5a3c91f;
  const alea = () => { g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; return g / 4294967296; };
  const choix = l => l[Math.floor(alea() * l.length)];
  const entier = (a, b) => a + Math.floor(alea() * (b - a + 1));
  const noms = ['Pomme', 'Riz basmati', 'Poulet', 'Œufs', 'Pain complet', 'Beurre', 'Lait', 'Yaourt grec', 'Huile d\'olive', 'Amandes', 'Saumon', 'Banane', 'Café', 'Fromage blanc'];
  // Une macro : un nombre, parfois un texte, absent, nul, zéro ou à virgule.
  const macro = () => {
    const r = alea();
    if (r < 0.08) return undefined;
    if (r < 0.12) return null;
    if (r < 0.2) return 0;
    if (r < 0.26) return String(entier(0, 60));
    if (r < 0.3) return 'abc';
    return Math.round(alea() * 600) / 10;
  };
  const aliment = () => {
    const a = { name: choix(noms), grams: entier(5, 400), kcal: entier(0, 900) };
    for (const k of ['p', 'c', 'f']) { const v = macro(); if (v !== undefined) a[k] = v; }
    // Des égalités exactes entre les calories des macros (4 kcal par g de protéines ou de glucides, 9 par g de lipides).
    if (alea() < 0.08) { a.p = 9; a.c = 9; a.f = 4; }
    if (alea() < 0.05) { a.p = 0; a.c = 9; a.f = 4; }
    return a;
  };
  const cas = [];
  for (let i = 0; i < 160; i++) {
    const meals = {};
    for (const m of ['breakfast', 'lunch', 'snack', 'dinner']) meals[m] = alea() < 0.3 ? [] : Array.from({ length: entier(1, 5) }, aliment);
    cas.push(meals);
  }
  const cibles = [0, 1, 999, 1234.4, 1500, 1941, 2150, 2347.5, 2999, 3600];
  for (let i = 0; i < 40; i++) cibles.push(Math.round(alea() * 400000) / 100);

  const { lancerNavigateur, ouvrirAppli } = require(path.join(SOURCE, 'tests', 'outils.js'));
  const navigateur = await lancerNavigateur();
  try {
    const { page, erreurs } = await ouvrirAppli(navigateur, { horloge: Date.UTC(2026, 11, 8, 11, 0) });
    const r = await page.evaluate(([cas, cibles]) => {
      const lus = cas.map(meals => {
        renderMeals({ meals });
        const repas = {};
        for (const m of MEALS) {
          const carte = document.querySelector(`#meals-container .meal-card[data-repas="${m}"]`);
          if (carte.classList.contains('meal-card--vide')) { repas[m] = { vide: true, titre: carte.querySelector('.meal-title').textContent.trim() }; continue; }
          repas[m] = {
            vide: false,
            nombre: carte.querySelector('.meal-title small').textContent.trim(),
            equilibre: [...carte.querySelectorAll('.repas-equilibre i')].map(i => Number(i.style.flexGrow === '' ? i.style.flex : i.style.flexGrow)),
            macros: [...carte.querySelectorAll('.repas-macros span')].map(s => s.textContent),
            teintes: [...carte.querySelectorAll('.food-item')].map(li => li.style.getPropertyValue('--teinte').trim())
          };
        }
        return { meals, repas };
      });
      const part = { breakfast: .25, lunch: .35, snack: .1, dinner: .3 };
      const conseils = cibles.map(t => ({ cible: t, parts: MEALS.map(m => nombreFr(Math.round(t * part[m] / 10) * 10)) }));
      return { cas: lus, conseils };
    }, [cas, cibles]);
    if (erreurs.length) throw new Error('erreurs JavaScript dans la page : ' + erreurs.join(' | '));
    fs.mkdirSync(SORTIE, { recursive: true });
    fs.writeFileSync(path.join(SORTIE, 'repas-cartes.json'), JSON.stringify(r) + '\n');
    const pleins = r.cas.reduce((n, c) => n + Object.values(c.repas).filter(x => !x.vide).length, 0);
    console.log(`${r.cas.length} journées (${pleins} repas notés), ${r.conseils.length} objectifs`);
  } finally { await navigateur.close(); }
})().catch(e => { console.error(e); process.exit(1); });
