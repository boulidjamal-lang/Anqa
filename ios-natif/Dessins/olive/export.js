// Refabrique les images d'Olive (clair et sombre) dans le catalogue de l'app : `node export.js` (il faut Playwright).
// Les yeux n'y sont pas : l'app les trace elle-même (`Olive.Yeux`), pour qu'ils clignent et changent d'humeur.
const { chromium } = require('playwright'), fs = require('fs'), path = require('path');
const { encre: f } = require('./encre.js');
const D = path.join(__dirname, '../../App/Ressources/Assets.xcassets/');
// Où commence chaque dessin dans le repère de 512, et sa largeur : les mêmes nombres que `Olive.cadre`.
const B={cape:[46,424],couronne:[46,424],haltere:[46,464],tete:[72,370]};
(async()=>{const b=await chromium.launch();await Promise.all(Object.entries(B).flatMap(([pose,[x,l]])=>[false,true].map(async sombre=>{
const k=pose==='tete'?.5:1.5,p=await b.newPage({viewport:{width:l,height:512},deviceScaleFactor:k});
await p.setContent(`<body style="margin:0;background:transparent;overflow:hidden"><div style="margin-left:${-x}px">${f(512,{pose,sombre,yeux:false})}</div></body>`);
const n=`olive-${pose}${sombre?'-sombre':''}`,d=D+n+'.imageset/';fs.mkdirSync(d,{recursive:true});await p.screenshot({path:d+n+'.png',omitBackground:true});
fs.writeFileSync(d+'Contents.json',JSON.stringify({images:[{filename:n+'.png',idiom:'universal'}],info:{author:'xcode',version:1}},null,2)+'\n');await p.close();})));await b.close()})()
