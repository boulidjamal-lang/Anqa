#!/usr/bin/env node
/* La consigne que l'appli web donne à l'IA pour analyser un repas (`PROMPT_JSON_ALIMENTS`), recopiée telle quelle dans
   le cœur Swift (Sources/AskesisCoeur/ConsigneIA.swift). Le test AnalyseIATests la compare à celle de l'appli web.

   À relancer quand la consigne change dans l'appli web :
     node ios-natif/Coeur/Tests/generer-consigne-ia.js <dossier du dépôt mon-coach> */
process.env.TZ = 'UTC';
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const SORTIE = path.join(__dirname, '..', 'Sources', 'AskesisCoeur', 'ConsigneIA.swift');
const { lancerNavigateur, ouvrirAppli } = require(path.join(SOURCE, 'tests', 'outils.js'));

(async () => {
  const navigateur = await lancerNavigateur();
  let consigne;
  try {
    const { page } = await ouvrirAppli(navigateur, {});
    consigne = await page.evaluate(() => PROMPT_JSON_ALIMENTS);
  } finally { await navigateur.close(); }
  if (/"#|\n|\\/.test(consigne)) throw new Error('la consigne contient un guillemet suivi de #, un retour à la ligne ou une barre oblique : à écrire autrement');
  fs.writeFileSync(SORTIE, `import Foundation

/// La consigne donnée à l'IA pour reconnaître les aliments d'un repas, recopiée de l'appli web (\`PROMPT_JSON_ALIMENTS\`) par
/// ios-natif/Coeur/Tests/generer-consigne-ia.js : ne pas la modifier ici.
enum ConsigneIA {
    static let aliments = #"${consigne}"#
}
`);
  console.log(`consigne de ${consigne.length} caractères → ${path.relative(process.cwd(), SORTIE)}`);
})().catch(e => { console.error(e); process.exit(1); });
