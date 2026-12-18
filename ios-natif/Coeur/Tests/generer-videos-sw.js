#!/usr/bin/env node
/* Les vidéos de démonstration de la bibliothèque d'exercices (copies SmartWorkout gardées dans assets/videos-sw de l'appli
   web, autorisation déclarée par le propriétaire de l'appli, voir AUDIT_2026-11_registre.md) pour le cœur Swift :
     - Sources/AskesisCoeur/VideosSWTable.swift : pour chaque exercice qui en a une, l'identifiant de sa vidéo
       (assets/videos-sw/<identifiant>.mp4, avec son aperçu .jpg) ;
     - Vecteurs/videos-sw.json : ce que `videoSmartWorkout` de l'appli web rend pour chaque exercice connu (ceux de la
       bibliothèque, les retirés, les fusionnés), et les fichiers présents dans assets/videos-sw.

   À relancer quand la table VIDEOS_SMARTWORKOUT change dans l'appli web :
     node ios-natif/Coeur/Tests/generer-videos-sw.js <dossier du dépôt mon-coach>
   (le dépôt mon-coach doit avoir ses dépendances : npm ci). */
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const CIBLE = path.join(__dirname, '..', 'Sources', 'AskesisCoeur', 'VideosSWTable.swift');
const { lancerNavigateur, ouvrirAppli } = require(path.join(SOURCE, 'tests', 'outils.js'));

async function dansLaPage() {
  const ids = new Set();
  toutesLesExercices().forEach(e => ids.add(e.id));
  EXERCICES_RETIRES.forEach(e => ids.add(e.id));
  Object.keys(REDIRECTIONS_EXERCICES).forEach(i => ids.add(i));
  Object.keys(VIDEOS_SMARTWORKOUT).forEach(i => ids.add(i));
  const cas = [...ids].sort().map(id => {
    const v = videoSmartWorkout(id);
    return [id, v ? v[0] : null];
  });
  return { actif: VIDEOS_SW_BETA, table: VIDEOS_SMARTWORKOUT, cas };
}

(async () => {
  const navigateur = await lancerNavigateur();
  try {
    const { page, erreurs } = await ouvrirAppli(navigateur, { horloge: Date.UTC(2026, 11, 8, 11, 0) });
    const r = await page.evaluate(dansLaPage);
    if (erreurs.length) throw new Error('erreurs dans la page : ' + erreurs.join(' | '));
    if (!r.actif) throw new Error('VIDEOS_SW_BETA est désactivé dans l\'appli web : rien à porter');
    const lignes = Object.keys(r.table).sort().map(id => id + '\t' + r.table[id][0]);
    fs.writeFileSync(CIBLE, `// Fichier écrit par Tests/generer-videos-sw.js : ne pas le modifier à la main.
// La table VIDEOS_SMARTWORKOUT de l'appli web : ${lignes.length} exercices de la bibliothèque qui ont une vidéo de démonstration
// (assets/videos-sw/<identifiant>.mp4, aperçu <identifiant>.jpg). Une ligne par exercice : son identifiant, une tabulation,
// l'identifiant de sa vidéo.

enum VideosSWTable {
    static let lignes = #"""
${lignes.join('\n')}
"""#
}
`);
    const fichiers = fs.readdirSync(path.join(SOURCE, 'assets', 'videos-sw')).filter(f => f.endsWith('.mp4')).map(f => f.slice(0, -4)).sort();
    fs.mkdirSync(SORTIE, { recursive: true });
    fs.writeFileSync(path.join(SORTIE, 'videos-sw.json'), JSON.stringify({ cas: r.cas, fichiers }));
    console.log(`vidéos : ${lignes.length} exercices, ${r.cas.length} cas, ${fichiers.length} fichiers`);
  } finally {
    await navigateur.close();
  }
})().catch(e => { console.error(e); process.exit(1); });
