#!/usr/bin/env node
/* Les scénarios de synchronisation du cœur Swift, joués par l'appli web elle-même.
   Deux appareils d'un même compte (téléphone et tablette) font des gestes au hasard — noter, retirer, eau, profil,
   programmes, séances, suppressions — et synchronisent, avec des pannes du serveur et des gestes faits PENDANT une
   demande. Le banc est celui de l'appli web (dépôt mon-coach, tests/scenarios-synchro.js : il y vérifie aussi que
   tout finit d'accord, sans doublon ni perte). Ici, on note l'état de l'appareil et du serveur après chaque
   synchro : le cœur Swift rejoue les mêmes gestes (Tests/AskesisCoeurTests/ScenariosTests.swift) et doit laisser
   l'appareil et le serveur exactement dans le même état, à chaque synchro.

   Les premiers scénarios gardent les états en entier (pour lire un écart) ; les suivants, leur empreinte.

   À relancer quand la synchronisation de l'appli web change :
     node ios-natif/Coeur/Tests/generer-scenarios.js <dossier du dépôt mon-coach> [nombre]
   (le dépôt mon-coach doit avoir ses dépendances : npm ci). */
process.env.TZ = 'UTC';   // les jours des scénarios sont ceux du calendrier UTC
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const NOMBRE = Number(process.argv[3] || 160), EN_ENTIER = Number(process.env.EN_ENTIER || 12);
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const { lancerNavigateur } = require(path.join(SOURCE, 'tests', 'outils.js'));
const S = require(path.join(SOURCE, 'tests', 'scenarios-synchro.js'));

/* L'écriture canonique de l'appli web (clés triées), et une empreinte de cette écriture (FNV-1a 64 bits, UTF-8). */
const canonique = v => (Array.isArray(v) ? '[' + v.map(canonique).join(',') + ']'
  : v && typeof v === 'object' ? '{' + Object.keys(v).filter(k => v[k] !== undefined).sort().map(k => JSON.stringify(k) + ':' + canonique(v[k])).join(',') + '}'
  : JSON.stringify(v === undefined ? null : v));
function empreinte(texte) {
  let h = 0xcbf29ce484222325n;
  for (const o of Buffer.from(texte, 'utf8')) { h ^= BigInt(o); h = (h * 0x100000001b3n) & 0xffffffffffffffffn; }
  return h.toString(16).padStart(16, '0');
}

(async () => {
  const navigateur = await lancerNavigateur();
  const scenarios = [];
  let synchros = 0, mauvais = 0;
  try {
    // D'abord les scénarios choisis (un par défaut que la synchronisation a eu), puis ceux tirés au hasard.
    // CHOISIS=1 : ne rejouer que les scénarios choisis (ceux au hasard sont repris du fichier déjà écrit).
    const aJouer = S.scenariosChoisis().concat(process.env.CHOISIS ? [] : Array.from({ length: NOMBRE }, (x, k) => S.scenarioAuHasard(k + 1)));
    for (const sc of aJouer) {
      const graine = sc.graine;
      // En entier : les scénarios choisis (sauf le très long) et les premiers tirés au hasard.
      const entier = graine < 0 ? sc.etapes.length < 100 : graine <= EN_ENTIER;
      const note = { graine, nom: sc.nom, decalage: sc.decalage, t0: S.T0, depart: null, etapes: [] };
      const apres = new Map();
      const fin = await S.jouerScenario(navigateur, sc, async vu => {
        if (vu.depart) { note.depart = { tel: vu.depart.tel, tab: vu.depart.tab }; return; }
        const s = vu.synchro;
        const etat = { local: s.local, serveur: s.serveur };
        apres.set(vu.etape, Object.assign({ maintenant: s.maintenant, erreur: s.erreur, panne: s.panne, pendant: s.pendant, empreinte: empreinte(canonique(etat)) }, entier ? { etat } : {}));
        synchros++;
      });
      const ecarts = S.verifier(sc, fin);
      if (ecarts.length) { mauvais++; console.log(`scénario ${graine}${sc.nom ? ' (' + sc.nom + ')' : ''} : l'appli web elle-même finit mal — ${ecarts[0]}`); }
      sc.etapes.forEach(e => {
        const copie = JSON.parse(JSON.stringify(e));
        if (copie.pendant) delete copie.pendant.fait;
        if (apres.has(e)) copie.apres = apres.get(e);
        note.etapes.push(copie);
      });
      scenarios.push(note);
    }
  } finally { await navigateur.close(); }
  if (mauvais) { console.error(`${mauvais} scénarios finissent mal dans l'appli web : rien n'est écrit.`); process.exit(1); }
  fs.mkdirSync(SORTIE, { recursive: true });
  if (process.env.CHOISIS) {
    const gardes = JSON.parse(fs.readFileSync(path.join(SORTIE, 'scenarios.json'), 'utf8')).filter(sc => sc.graine > 0);
    gardes.forEach(sc => { scenarios.push(sc); synchros += sc.etapes.filter(e => e.apres).length; });
  }
  fs.writeFileSync(path.join(SORTIE, 'scenarios.json'), JSON.stringify(scenarios) + '\n');
  const commit = (() => { try { return require('child_process').execFileSync('git', ['-C', SOURCE, 'rev-parse', '--short', 'HEAD'], { encoding: 'utf8' }).trim(); } catch (e) { return 'inconnu'; } })();
  fs.writeFileSync(path.join(SORTIE, 'origine-scenarios.json'), JSON.stringify({ appli_web: commit, scenarios: scenarios.length, synchros }) + '\n');
  console.log(`${scenarios.length} scénarios, ${synchros} synchros (appli web ${commit}) → ${path.relative(process.cwd(), path.join(SORTIE, 'scenarios.json'))}`);
})().catch(e => { console.error(e); process.exit(1); });
