#!/usr/bin/env node
/* Les textes libres du profil (la bio) et la photo, vérifiés contre l'appli web : `texteInterdit` et `estAvatarValide`.

   À relancer quand ces règles changent dans l'appli web :
     node ios-natif/Coeur/Tests/generer-bio.js <dossier du dépôt mon-coach> */
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');

(async () => {
  let g = 0x7d2c4a9;
  const alea = () => { g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; return g / 4294967296; };
  const choix = l => l[Math.floor(alea() * l.length)];
  const entier = (a, b) => a + Math.floor(alea() * (b - a + 1));
  const sains = ['Objectif 100 kg au développé', 'Salle le soir', 'Pompes et pâtes', 'constant', 'La team du matin', 'Support de la bande', 'Classe 3ème', 'sexe', 'Un con', 'Assis', 'Cul de sac', 'passion', 'Bite de ski', 'Analyse du coach', 'Équipe Askesis', 'Hitler était un monstre', 'Je suis admin du groupe', 'F u c k', 'Mon p0rn0 préféré', 'pute', 'salope!', 'Ça va ? Très bien.', '', '   ', 'a'.repeat(160), 'Été 2026 : sèche, puis masse.'];
  const morceaux = ['Je', 'fais', 'de la muscu', 'avec', 'mon', 'ami', 'conne', 'con', 'viol', 'merde', 'xxx', 'team', 'staff', 'Claude', 'root', 'x', 'é', '3', '_', '.', '-', "l'", 'cretin', 'debile', 'putain', 'FuCk', 'f.u.c.k', 'n1gga', 'tapette', 'pd', 'ntm', 'chier', 'zizi', 'admin'];
  const textes = sains.slice();
  for (let i = 0; i < 420; i++) {
    const n = entier(1, 6), seps = [' ', ' ', ' ', '', '.', ',', '-', '_', '/', "'", '’'];
    let t = '';
    for (let k = 0; k < n; k++) t += choix(morceaux) + choix(seps);
    textes.push(alea() < 0.2 ? t.toUpperCase() : t);
  }
  const b64 = n => Array.from({ length: n }, () => choix('ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/=')).join('');
  const photos = ['data:image/jpeg;base64,' + b64(100), 'data:image/jpeg;base64,', 'data:image/png;base64,' + b64(50), 'data:image/jpeg;base64,' + b64(40000 - 23), 'data:image/jpeg;base64,' + b64(40000),
    'data:image/jpeg;base64,abc def', 'data:image/jpeg;base64,abc-def', 'data:image/jpeg;base64,abc\n', 'DATA:image/jpeg;base64,abc', 'https://exemple.test/a.jpg', '', 'data:image/jpeg;base64,éé'];
  for (let i = 0; i < 40; i++) photos.push('data:image/jpeg;base64,' + b64(entier(1, 300)) + choix(['', '', '', ' ', '!', '=', '==', '%']) + b64(entier(0, 5)));
  const { lancerNavigateur, ouvrirAppli } = require(path.join(SOURCE, 'tests', 'outils.js'));
  const navigateur = await lancerNavigateur();
  try {
    const { page, erreurs } = await ouvrirAppli(navigateur, { horloge: Date.UTC(2026, 11, 8, 11, 0) });
    const r = await page.evaluate(([t, p]) => ({ textes: t.map(x => [x, texteInterdit(x)]), photos: p.map(x => [x, estAvatarValide(x)]) }), [textes, photos]);
    if (erreurs.length) throw new Error('erreurs JavaScript dans la page : ' + erreurs.join(' | '));
    fs.mkdirSync(SORTIE, { recursive: true });
    fs.writeFileSync(path.join(SORTIE, 'bio.json'), JSON.stringify(r) + '\n');
    console.log(`${r.textes.length} textes (${r.textes.filter(x => x[1]).length} refusés), ${r.photos.length} photos (${r.photos.filter(x => x[1]).length} valides)`);
  } finally { await navigateur.close(); }
})().catch(e => { console.error(e); process.exit(1); });
