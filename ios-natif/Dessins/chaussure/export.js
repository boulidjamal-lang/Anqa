// Refabrique les deux images de la chaussure dans le catalogue de l'app : `node export.js` (il faut Playwright).
// Le papier, le vert et leur ombre n'y sont pas : l'app les remplit elle-même (`VueChaussure`), pour que le vert monte.
const { chromium } = require('playwright'), fs = require('fs'), path = require('path');
const { encre, aile } = require('./encre.js');
const D = path.join(__dirname, '../../App/Ressources/Assets.xcassets/');
// Le cadre de chaque image dans le repère de la chaussure (x, y, largeur, hauteur) : les mêmes nombres que `VueChaussure`.
const IMAGES = { 'chaussure-encre': [encre(), 0, 0, 300, 562], 'chaussure-aile': [aile(), 214, 312, 200, 170] };
(async () => {
  const b = await chromium.launch();
  await Promise.all(Object.entries(IMAGES).map(async ([nom, [dessin, x, y, l, h]]) => {
    const p = await b.newPage({ viewport: { width: l, height: h }, deviceScaleFactor: 1 });
    await p.setContent(`<body style="margin:0;overflow:hidden"><svg style="display:block" width="${l}" height="${h}" viewBox="${x} ${y} ${l} ${h}">${dessin}</svg></body>`);
    const d = D + nom + '.imageset/'; fs.mkdirSync(d, { recursive: true });
    await p.screenshot({ path: d + nom + '.png', omitBackground: true });
    fs.writeFileSync(d + 'Contents.json', JSON.stringify({ images: [{ filename: nom + '.png', idiom: 'universal' }], info: { author: 'xcode', version: 1 } }, null, 2) + '\n');
  }));
  await b.close();
})();
