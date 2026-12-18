#!/usr/bin/env node
/* Les icônes d'aliments du cœur Swift, vérifiées contre celles de l'appli web. Le web choisit un emoji d'après le nom de
   l'aliment : une longue liste de mots-clés (`ICONES_ALIMENTS`), le mot qui vient le plus tôt dans le nom l'emporte, à
   égalité le plus long, puis l'ordre de la liste. Ce script :
   1. recopie la liste de l'appli web dans `Sources/AskesisCoeur/IconesAlimentsTable.swift` (ne pas l'éditer à la main) ;
   2. note, pour des milliers de noms (ceux des recettes, ceux des comptes de calculs.json, des assemblages de mots-clés
      pris au hasard), l'icône automatique et la clé de l'icône choisie à la main, dans `icones.json`.
   Le cœur Swift (IconesAliments.swift) doit rendre les mêmes (IconesAlimentsTests).

   À relancer quand la liste change dans l'appli web, après generer-calculs.js :
     node ios-natif/Coeur/Tests/generer-icones.js <dossier du dépôt mon-coach> [noms au hasard]
   (le dépôt mon-coach doit avoir ses dépendances : npm ci). */
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const HASARD = Number(process.argv[3] || 6000);
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const TABLE = path.join(__dirname, '..', 'Sources', 'AskesisCoeur', 'IconesAlimentsTable.swift');
const calculs = JSON.parse(fs.readFileSync(path.join(SORTIE, 'calculs.json'), 'utf8'));
const recettes = JSON.parse(fs.readFileSync(path.join(__dirname, '..', 'Sources', 'AskesisCoeur', 'Ressources', 'recettes-askesis.json'), 'utf8'));
const recherches = JSON.parse(fs.readFileSync(path.join(SORTIE, 'recherches.json'), 'utf8'));

(async () => {
  const { lancerNavigateur, ouvrirAppli } = require(path.join(SOURCE, 'tests', 'outils.js'));
  const navigateur = await lancerNavigateur();
  try {
    const { page, erreurs } = await ouvrirAppli(navigateur, { horloge: Date.UTC(2026, 11, 8, 11, 0) });
    const regles = await page.evaluate(() => ICONES_ALIMENTS.map(([re, icone, faible]) => ({ source: re.source, flags: re.flags, icone, faible: !!faible })));
    if (regles.some(r => r.flags)) throw new Error('une règle a des drapeaux : ' + JSON.stringify(regles.filter(r => r.flags)));
    // 1. La table, en Swift.
    const echapper = s => s.replace(/\\/g, '\\\\').replace(/"/g, '\\"');
    const lignes = regles.map(r => `        (#"${r.source}"#, "${r.icone}", ${r.faible}),`).join('\n');
    fs.writeFileSync(TABLE, `// Généré par Tests/generer-icones.js d'après ICONES_ALIMENTS de l'appli web : ne pas modifier à la main.
enum IconesAlimentsTable {
    /// (expression régulière sur le nom normalisé, icône, mot « faible » : il ne décide que si rien d'autre n'est reconnu).
    static let regles: [(String, String, Bool)] = [
${lignes}
    ]
}
`);
    // 2. Les noms : ceux des recettes, des comptes, des recherches, puis des assemblages de mots-clés.
    const noms = new Set();
    recettes.forEach(r => { noms.add(r.nom); (r.ingredients || []).forEach(i => i && i.nom && noms.add(i.nom)); });
    calculs.mondes.forEach(m => Object.values(m.journees || {}).forEach(j => Object.values((j && j.meals) || {}).forEach(l => (Array.isArray(l) ? l : []).forEach(a => a && typeof a.name === 'string' && noms.add(a.name)))));
    JSON.stringify(recherches, (k, v) => { if (k === 'name' && typeof v === 'string') noms.add(v); return v; });
    const fragments = new Set();
    regles.forEach(r => r.source.replace(/\\b|\^|\$/g, '').split(/[()|]/).forEach(f => {
      f = f.trim();
      if (!f || /[\\\[\]*+{}]/.test(f)) return;
      fragments.add(f.replace(/(.)\?/g, '$1'));
      fragments.add(f.replace(/.\?/g, ''));
    }));
    const liste = [...fragments].filter(Boolean);
    let g = 0x3c6ef372;
    const alea = () => { g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; return g / 4294967296; };
    const piocher = () => liste[Math.floor(alea() * liste.length)];
    liste.forEach(f => noms.add(f));
    const decor = ['', ' ', 'de', 'au', 'aux', 'a la', 'maison', 'bio', 'light', '0%', 'x2', 'Œuf', 'ÉCLAIR', "l'", 'AVEC'];
    for (let i = 0; i < HASARD; i++) {
      const n = 1 + Math.floor(alea() * 3), mots = [];
      for (let k = 0; k < n; k++) { mots.push(decor[Math.floor(alea() * decor.length)]); mots.push(piocher()); }
      noms.add(mots.join(' ').replace(/\s+/g, ' ').trim());
    }
    ['', ' ', '   ', '🍕', 'ß', 'Crème brûlée', 'CAFÉ', 'jus d’orange', 'Pain au chocolat', 'pain  au   chocolat', 'œufs', 'Ünïcödé', '12345'].forEach(n => noms.add(n));
    const cas = await page.evaluate(ns => ns.map(n => [n, cleIconeAliment(n), iconeAlimentAuto(n)]), [...noms]);
    if (erreurs.length) throw new Error('erreurs JavaScript dans la page : ' + erreurs.join(' | '));
    let commit = 'inconnu';
    try { commit = require('child_process').execFileSync('git', ['-C', SOURCE, 'rev-parse', '--short', 'HEAD'], { encoding: 'utf8' }).trim(); } catch (e) {}
    fs.mkdirSync(SORTIE, { recursive: true });
    const fichier = path.join(SORTIE, 'icones.json');
    fs.writeFileSync(fichier, JSON.stringify({ appli_web: commit, regles: regles.length, cas }) + '\n');
    const par = {};
    cas.forEach(c => { par[c[2]] = (par[c[2]] || 0) + 1; });
    console.log(`${regles.length} règles, ${cas.length} noms, ${Object.keys(par).length} icônes différentes rendues (appli web ${commit}) → ${path.relative(process.cwd(), fichier)} (${Math.round(fs.statSync(fichier).size / 1024)} Ko)`);
  } finally { await navigateur.close(); }
})().catch(e => { console.error(e); process.exit(1); });
