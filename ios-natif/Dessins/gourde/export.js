// Refabrique les deux images de la gourde dans le catalogue de l'app : `node export.js` (il faut Playwright).
// Le papier, l'eau, sa surface, le filet et les crans du bouchon n'y sont pas : l'app les dessine elle-même (`Gourde.swift`).
const { chromium } = require('playwright'), fs = require('fs'), path = require('path');
const { bouteille, bouchon, Z } = require('./encre.js');
const D = path.join(__dirname, '../../App/Ressources/Assets.xcassets/');
// Le cadre de chaque image dans le repère de la gourde (x, y, largeur, hauteur) : les mêmes nombres que `MoteurGourde.dessiner`.
const IMAGES = { 'gourde-encre': [bouteille(), 0, 0, 60, 86], 'gourde-bouchon': [bouchon(), -12, -14, 24, 22] };
(async () => {
  const b = await chromium.launch();
  await Promise.all(Object.entries(IMAGES).map(async ([nom, [dessin, ...cadre]]) => {
    const [x, y, l, h] = cadre.map(v => v * Z), p = await b.newPage({ viewport: { width: l, height: h }, deviceScaleFactor: 1 });
    await p.setContent(`<body style="margin:0;overflow:hidden"><svg style="display:block" width="${l}" height="${h}" viewBox="${x} ${y} ${l} ${h}">${dessin}</svg></body>`);
    const d = D + nom + '.imageset/'; fs.mkdirSync(d, { recursive: true });
    await p.screenshot({ path: d + nom + '.png', omitBackground: true });
    fs.writeFileSync(d + 'Contents.json', JSON.stringify({ images: [{ filename: nom + '.png', idiom: 'universal' }], info: { author: 'xcode', version: 1 } }, null, 2) + '\n');
  }));
  await b.close();
})();
