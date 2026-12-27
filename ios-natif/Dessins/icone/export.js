// Refabrique les trois icônes de l'app dans son catalogue : `node export.js [plein|trait|lavis]` (il faut Playwright). Claire et
// sombre sur le fond de l'app (`Theme.fond`), et teintée (iOS pose sa couleur sur les gris). L'App Store refuse la transparence :
// le fond couvre toute l'image, sans canal alpha.
const { chromium } = require('playwright'), path = require('path');
const { icone } = require('./encre.js');
const D = path.join(__dirname, '../../App/Ressources/Assets.xcassets/AppIcon.appiconset/'), genre = process.argv[2] || 'plein';
const ICONES = { 'AppIcon-512@2x': {}, 'AppIcon-sombre': { fond: '#13100E', noir: '#F7EFE3', lavis: '#FF7A59' }, 'AppIcon-teinte': { fond: '#000000', noir: '#F4F4F4', lavis: '#9A9A9A' } };
(async () => {
  const b = await chromium.launch();
  await Promise.all(Object.entries(ICONES).map(async ([nom, couleurs]) => {
    const p = await b.newPage({ viewport: { width: 1024, height: 1024 }, deviceScaleFactor: 1 });
    await p.setContent(`<body style="margin:0;overflow:hidden">${icone({ ...couleurs, genre }).replace('<svg ', '<svg style="display:block" ')}</body>`);
    await p.screenshot({ path: D + nom + '.png' });
  }));
  await b.close();
})();
