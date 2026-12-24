#!/usr/bin/env node
/* Les astuces du cœur Swift (Astuces.swift), vérifiées contre celles de l'appli web (`ASTUCES`) : les identifiants, l'écran,
   la partie, le groupe et l'IA de chacune (ils sont gardés dans le profil synchronisé : une astuce vue sur le site ne doit
   pas revenir dans l'app), celles qui s'appliquent avec ou sans IA, puis, sur des profils tirés au hasard (astuces déjà
   vues, en double, valeurs étranges), ce que donnent `noterAstuces`, `relancerAstuces` et `validerInterets`.

   Les textes et l'ordre de Profil, eux, sont propres à l'app : ils décrivent ses écrans.

   À relancer quand les astuces changent dans l'appli web :
     node ios-natif/Coeur/Tests/generer-astuces.js <dossier du dépôt mon-coach> [cas] */
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const CAS = Number(process.argv[3] || 400);
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');

async function decrire() {
  const garde = geminiKey;
  const applicables = {};
  for (const cle of ['', 'cle-de-test']) { geminiKey = cle; applicables[cle ? 'avecIA' : 'sansIA'] = astucesApplicables().map(a => a.id); }
  geminiKey = garde;
  return { astuces: ASTUCES.map(a => ({ id: a.id, ecran: a.ecran, partie: a.partie || '', groupe: a.groupe || null, ia: !!a.ia })), applicables };
}

async function dansLaPage(cas) {
  const copie = v => v === undefined ? null : JSON.parse(JSON.stringify(v));
  geminiKey = cas.ia ? 'cle-de-test' : '';
  for (const k of ['astucesVues', 'astucesActives', 'tutorielVu']) delete userProfile[k];
  for (const [k, v] of Object.entries(cas.avant)) userProfile[k] = copie(v);
  if (cas.geste === 'noter') noterAstuces(cas.ids);
  else if (cas.geste === 'relancer') relancerAstuces(cas.groupe || undefined);
  else { interetsChoisis = INTERETS.slice(); validerInterets(); }
  const apres = {};
  for (const k of ['astucesVues', 'astucesActives', 'tutorielVu']) apres[k] = userProfile[k] === undefined ? null : copie(userProfile[k]);
  return apres;
}

(async () => {
  let g = 0x2545f491;
  const alea = () => { g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; return g / 4294967296; };
  const choix = l => l[Math.floor(alea() * l.length)];
  const { lancerNavigateur, ouvrirAppli } = require(path.join(SOURCE, 'tests', 'outils.js'));
  const navigateur = await lancerNavigateur();
  const sorties = [];
  let description;
  try {
    const { page, erreurs } = await ouvrirAppli(navigateur, { horloge: Date.UTC(2026, 11, 8, 11, 0) });
    description = await page.evaluate(decrire);
    const ids = description.astuces.map(a => a.id);
    const quelques = () => ids.filter(() => alea() < 0.45);
    for (let k = 0; k < CAS; k++) {
      const avant = {};
      const forme = alea();
      if (forme < 0.12) { /* rien : un compte d'avant les astuces */ }
      else if (forme < 0.18) avant.astucesVues = choix([null, 'repas-semaine', 3, { a: 1 }, true]);
      else {
        const vues = quelques();
        if (alea() < 0.3 && vues.length) vues.push(choix(vues));
        if (alea() < 0.15) vues.push(choix([7, null, 'astuce-disparue', true, 'repas-semaine']));
        if (alea() < 0.1) vues.splice(Math.floor(alea() * (vues.length + 1)), 0, 7);
        avant.astucesVues = alea() < 0.85 ? vues.sort(() => alea() - 0.5) : ids.slice();
      }
      if (alea() < 0.7) avant.astucesActives = choix([true, false, 1, 0, 'oui', null]);
      if (alea() < 0.3) avant.tutorielVu = choix([true, false]);
      const geste = choix(['noter', 'noter', 'noter', 'relancer', 'relancer', 'interets']);
      const cas = { ia: alea() < 0.5, avant, geste };
      if (geste === 'noter') cas.ids = alea() < 0.2 ? ids.slice() : alea() < 0.5 ? [choix(ids)] : quelques();
      if (geste === 'relancer') cas.groupe = alea() < 0.5 ? 'muscu' : null;
      const apres = await page.evaluate(dansLaPage, cas);
      sorties.push({ ...cas, apres });
      if (erreurs.length) throw new Error(`cas ${sorties.length}, erreurs JavaScript dans la page : ` + erreurs.join(' | '));
    }
  } finally { await navigateur.close(); }
  fs.mkdirSync(SORTIE, { recursive: true });
  fs.writeFileSync(path.join(SORTIE, 'astuces.json'), JSON.stringify({ ...description, cas: sorties }) + '\n');
  const coupees = sorties.filter(s => s.apres.astucesActives === false && s.apres.tutorielVu === true).length;
  console.log(`${description.astuces.length} astuces, ${sorties.length} cas, ${coupees} où elles se coupent`);
})().catch(e => { console.error(e); process.exit(1); });
