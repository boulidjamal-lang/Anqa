#!/usr/bin/env node
/* Le mannequin de l'appli web (les planches face et dos, homme et femme, tracés de react-native-body-highlighter, licence
   MIT) pour le cœur Swift (Mannequin.swift) :
     - Sources/AskesisCoeur/Ressources/mannequin.json : les planches telles que l'appli web les porte
       (assets/donnees.js, constante MANNEQUIN) ;
     - Vecteurs/mannequin.json : pour chaque tracé, ce que le navigateur en mesure (longueur, boîte, point d'arrivée),
       que le lecteur de tracés SVG du cœur doit retrouver ; et les cadrages (vue, jambes, zone montrée) que
       `cadrageCorps` rend pour des répartitions de muscles tirées au hasard.

   À relancer quand le mannequin change dans l'appli web :
     node ios-natif/Coeur/Tests/generer-mannequin.js <dossier du dépôt mon-coach>
   (le dépôt mon-coach doit avoir ses dépendances : npm ci). */
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const RESSOURCES = path.join(__dirname, '..', 'Sources', 'AskesisCoeur', 'Ressources');
const { lancerNavigateur, ouvrirAppli } = require(path.join(SOURCE, 'tests', 'outils.js'));

async function dansLaPage() {
  const sortie = { planches: MANNEQUIN, chemins: [], cadrages: [] };
  const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
  document.body.appendChild(svg);
  const mesurer = d => {
    const p = document.createElementNS('http://www.w3.org/2000/svg', 'path');
    p.setAttribute('d', d);
    svg.appendChild(p);
    const longueur = p.getTotalLength(), b = p.getBBox();
    const fin = longueur > 0 ? p.getPointAtLength(longueur) : { x: 0, y: 0 };
    const debut = longueur > 0 ? p.getPointAtLength(0) : { x: 0, y: 0 };
    p.remove();
    return { longueur, boite: [b.x, b.y, b.width, b.height], debut: [debut.x, debut.y], fin: [fin.x, fin.y] };
  };
  for (const sexe of ['homme', 'femme']) {
    for (const vue of ['face', 'dos']) {
      const planche = MANNEQUIN[sexe];
      sortie.chemins.push(Object.assign({ sexe, vue, slug: 'contour' }, mesurer(planche.contour[vue])));
      planche[vue].forEach(([slug, traces]) => traces.forEach(d => sortie.chemins.push(Object.assign({ sexe, vue, slug }, mesurer(d)))));
    }
  }
  // Les cadrages : des répartitions de séries au hasard (suite pseudo-aléatoire fixe).
  let g = 0x1b873593;
  const alea = () => { g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; return g / 4294967296; };
  const groupes = Object.keys(GROUPES_MUSCULAIRES);
  for (let i = 0; i < 400; i++) {
    const poids = {};
    const n = 1 + Math.floor(alea() * 5);
    for (let k = 0; k < n; k++) poids[groupes[Math.floor(alea() * groupes.length)]] = Math.floor(alea() * 4) + 1;
    if (alea() < 0.1) poids[groupes[Math.floor(alea() * groupes.length)]] = 0;
    for (const femme of [false, true]) for (const haut of ['buste', 'torse']) {
      userProfile.gender = femme ? 'f' : 'm';
      const c = cadrageCorps(poids, haut);
      sortie.cadrages.push({ poids: Object.entries(poids), femme, haut, vue: c.vue, jambes: c.jambes, vb: c.vb });
    }
  }
  userProfile.gender = 'm';
  return sortie;
}

(async () => {
  const navigateur = await lancerNavigateur();
  try {
    const { page, erreurs } = await ouvrirAppli(navigateur, { horloge: Date.UTC(2026, 11, 8, 11, 0) });
    const sortie = await page.evaluate(dansLaPage);
    if (erreurs.length) throw new Error('erreurs dans la page : ' + erreurs.join(' | '));
    fs.mkdirSync(RESSOURCES, { recursive: true });
    fs.writeFileSync(path.join(RESSOURCES, 'mannequin.json'), JSON.stringify(sortie.planches));
    fs.mkdirSync(SORTIE, { recursive: true });
    fs.writeFileSync(path.join(SORTIE, 'mannequin.json'), JSON.stringify({ chemins: sortie.chemins, cadrages: sortie.cadrages }));
    console.log(`mannequin : ${sortie.chemins.length} tracés, ${sortie.cadrages.length} cadrages`);
  } finally {
    await navigateur.close();
  }
})().catch(e => { console.error(e); process.exit(1); });
