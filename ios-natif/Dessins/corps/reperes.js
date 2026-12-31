// Le point de chaque muscle où s'arrête le trait de la planche (« Épaules ——— ») : le plus au milieu de sa couleur, là où le plus
// grand rond tient dedans. De face, sur le côté gauche du dessin (les noms de gauche) ; de dos, sur le côté droit. Il écrit la table
// `Mannequin.reperes` (repère de la planche) ; à relancer quand `corps-aplats.json` change :
//   node Dessins/corps/reperes.js            (Playwright et son Chromium)
const {chromium} = require('playwright');
const fs = require('fs'), path = require('path');
const racine = path.join(__dirname, '..', '..');
const planches = JSON.parse(fs.readFileSync(path.join(racine, 'Coeur/Sources/AskesisCoeur/Ressources/mannequin.json')));
const aplats = JSON.parse(fs.readFileSync(path.join(racine, 'App/Ressources/corps-aplats.json')));
// Le muscle qui porte le point de chaque groupe, de chaque côté où il se voit bien.
const muscles = {
  face: {trapezes: 'trapezius', epaules: 'deltoids', pectoraux: 'chest', biceps: 'biceps', avant_bras: 'forearm', abdos: 'abs', adducteurs: 'adductors', quadriceps: 'quadriceps', mollets: 'tibialis'},
  dos: {trapezes: 'trapezius', epaules: 'deltoids', dos: 'upper-back', triceps: 'triceps', avant_bras: 'forearm', lombaires: 'lower-back', fessiers: 'gluteal', adducteurs: 'adductors', ischios: 'hamstring', mollets: 'calves'},
};
(async () => {
  const navigateur = await chromium.launch(), page = await navigateur.newPage();
  const sortie = {};
  for (const sexe of ['homme', 'femme']) for (const vue of ['face', 'dos']) {
    const [x, y, l, h] = planches[sexe].vb[vue].split(/[\s,]+/).map(Number);
    for (const [groupe, slug] of Object.entries(muscles[vue])) {
      const trace = aplats[`${sexe}-${vue}`][slug];
      if (!trace) throw new Error(`${sexe}-${vue} : pas de ${slug}`);
      const p = await page.evaluate(({trace, x, y, l, h, vue}) => {
        const t = document.createElement('canvas'); t.width = l; t.height = h;
        const g = t.getContext('2d', {willReadFrequently: true});
        g.translate(-x, -y); g.fill(new Path2D(trace));
        const d = g.getImageData(0, 0, l, h).data, D = new Float32Array(l * h);
        const garde = i => vue === 'face' ? i < l / 2 - 6 : i > l / 2 + 6;
        for (let j = 0; j < h; j++) for (let i = 0; i < l; i++) D[j * l + i] = d[(j * l + i) * 4 + 3] > 127 && garde(i) ? 1e6 : 0;
        const r2 = Math.SQRT2;
        for (let j = 1; j < h - 1; j++) for (let i = 1; i < l - 1; i++) { const k = j * l + i; if (D[k]) D[k] = Math.min(D[k], D[k - 1] + 1, D[k - l] + 1, D[k - l - 1] + r2, D[k - l + 1] + r2); }
        for (let j = h - 2; j > 0; j--) for (let i = l - 2; i > 0; i--) { const k = j * l + i; if (D[k]) D[k] = Math.min(D[k], D[k + 1] + 1, D[k + l] + 1, D[k + l + 1] + r2, D[k + l - 1] + r2); }
        let m = 0; for (let k = 0; k < D.length; k++) if (D[k] < 1e5 && D[k] > D[m]) m = k;
        return [x + m % l, y + Math.floor(m / l), D[m]];
      }, {trace, x, y, l, h, vue});
      (sortie[sexe] ??= {}); (sortie[sexe][vue] ??= {})[groupe] = p.map(Math.round);
    }
  }
  await navigateur.close();
  for (const sexe in sortie) {
    console.log(`        ${sexe === 'femme'}: [`);
    for (const vue in sortie[sexe]) console.log(`            .${vue}: [${Object.entries(sortie[sexe][vue]).map(([g, [a, b]]) => `"${g}": (${a}, ${b})`).join(', ')}],`);
    console.log('        ],');
  }
  if (process.argv[2]) fs.writeFileSync(process.argv[2], JSON.stringify(sortie));
})();
