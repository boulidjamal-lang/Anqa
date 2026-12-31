#!/usr/bin/env node
/* « Programme par IA » du cœur Swift (ProgrammeIA.swift), vérifié contre l'assistant de l'appli web : le questionnaire en sept
   étapes rempli au hasard (objectif, expérience, charges, jours, durée, répartition, matériel, priorités, exercices à garder ou à
   éviter, sommeil, stress, zones gênantes), le récapitulatif, la consigne envoyée à l'IA, puis ce que la page fait de plusieurs
   réponses (JSON propre, entouré de phrases, identifiants hors liste, nombres absurdes, rien d'exploitable, erreur), l'aperçu
   des programmes, les séries par semaine et par muscle, et le programme ajouté au compte.
   Les comptes sont ceux de `calculs.json` (repas, pesées, séances passées, trois fuseaux).

   À relancer quand l'assistant change dans l'appli web, après generer-calculs.js :
     node ios-natif/Coeur/Tests/generer-programme-ia.js <dossier du dépôt mon-coach> [cas par fuseau]
   (le dépôt mon-coach doit avoir ses dépendances : npm ci). */
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const PAR_FUSEAU = Number(process.argv[3] || 40);
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const FUSEAUX = ['UTC', 'Europe/Paris', 'America/New_York'];
const calculs = JSON.parse(fs.readFileSync(path.join(SORTIE, 'calculs.json'), 'utf8'));

async function dansLaPage([monde, rep, reponse]) {
  const copie = v => v === undefined ? null : JSON.parse(JSON.stringify(v));
  appData = assainirJournees(copie(monde.journees));
  userProfile = assainirProfil(copie(monde.profil)) || { height: 175, age: 25, gender: 'm', weight: 70 };
  musculationProgrammes = copie(monde.programmes).map(assainirProgramme).filter(Boolean);
  musculationHistorique = copie(monde.seances).map(assainirSeance).filter(Boolean);
  musculationSessionActive = null;
  cacheHabitudesSeance = null; cacheHabitudesProgrammes = null;
  if (typeof invaliderHistorique === 'function') invaliderHistorique(); else invaliderAjustement();
  const etatAvant = etatPro, sessionAvant = sessionUtilisateur;
  const R = { auj: todayStr() };
  const texte = el => el ? el.textContent.replace(/\s+/g, ' ').trim() : null;
  const raz = () => {
    const m = document.getElementById('ia-programme-modal');
    m.querySelectorAll('.onb-option.choisi').forEach(b => b.classList.remove('choisi'));
    m.querySelectorAll('textarea, input').forEach(i => { i.value = ''; });
    m.querySelector('#ia-prog-duree [data-valeur="60"]').classList.add('choisi');
    iaProgPriorites = {}; iaProgOrdrePriorites = [];
  };
  const clic = (id, v) => { const b = document.querySelector(`#${id} .onb-option[data-valeur="${v}"]`); if (b) b.click(); };
  const iaDispo = iaIndisponible, generer = geminiGenerate;
  iaIndisponible = () => false;
  let appel = null;
  geminiGenerate = async (parts, type) => {
    appel = { parts: JSON.parse(JSON.stringify(parts)), type };
    if (reponse === '__erreur__') throw new Error('boom');
    const vraies = reponse === '__ids__' ? JSON.stringify({ explication: ['Test.'], programmes: [{ nom: 'Un', exercices: R.proposables.slice(0, 3).map(id => ({ exerciceId: id, series: 3, reps: 10 })) }, { nom: 'Deux', exercices: R.proposables.slice(3, 9).map(id => ({ exerciceId: id, series: 4, reps: 8, poids: 40, plage: '6-10' })) }] })
      : reponse.replace(/ID(\d)/g, (_, n) => R.proposables[Number(n) % Math.max(1, R.proposables.length)] || 'zz');
    R.reponseEnvoyee = vraies;
    return vraies;
  };
  try {
    raz();
    ouvrirAssistantProgrammeIA();
    // Les charges pré-remplies d'après les séances des 8 dernières semaines.
    R.chargesAuto = IA_PROG_CHARGES.map(c => [document.getElementById(`ia-prog-charge-${c.cle}-kg`).value, document.getElementById(`ia-prog-charge-${c.cle}-reps`).value]);
    R.chargesAutoNote = texte(document.getElementById('ia-prog-charges-auto'));
    if (rep.objectif) clic('ia-prog-objectif', rep.objectif);
    if (rep.echeance != null) clic('ia-prog-echeance', rep.echeance);
    document.getElementById('ia-prog-phrase').value = rep.phrase;
    if (rep.niveau) clic('ia-prog-niveau', rep.niveau);
    IA_PROG_CHARGES.forEach((c, i) => {
      if (!rep.charges[i]) return;
      document.getElementById(`ia-prog-charge-${c.cle}-kg`).value = rep.charges[i][0];
      document.getElementById(`ia-prog-charge-${c.cle}-reps`).value = rep.charges[i][1];
    });
    rep.jours.forEach(j => clic('ia-prog-jours', j));
    if (rep.duree) clic('ia-prog-duree', rep.duree);
    if (rep.split) clic('ia-prog-split', rep.split);
    if (rep.salleComplete) document.getElementById('ia-prog-salle-complete').click();
    rep.materiels.forEach(m => clic('ia-prog-materiel', m));
    rep.gestes.forEach(([g, v]) => choisirPrioriteIAProgramme(g, v));
    document.getElementById('ia-prog-inclure').value = rep.inclure;
    document.getElementById('ia-prog-exclure').value = rep.exclure;
    if (rep.sommeil) clic('ia-prog-sommeil', rep.sommeil);
    if (rep.stress) clic('ia-prog-stress', rep.stress);
    rep.limites.forEach(l => clic('ia-prog-limites', l));
    document.getElementById('ia-prog-notes').value = rep.notes;
    // Les réponses, telles que le formulaire les relit.
    const r = reponsesIAProgramme();
    R.lues = { jours: r.jours.map(j => j[0]), materiels: r.materiels, priorites: r.priorites, maintenir: r.maintenir, limites: r.limites, duree: r.duree, split: r.splitCle, charges: r.charges };
    const exos = toutesLesExercices().filter(e => !r.materiels.length || r.materiels.includes(e.materiel));
    R.proposables = exos.map(e => e.id);
    // Le récapitulatif.
    iaProgAller(8);
    R.recap = [...document.querySelectorAll('#ia-prog-recap .ia-prog-recap-bloc')].map(b => [b.querySelector('button').getAttribute('onclick'), texte(b.querySelector('small')), texte(b.querySelector('p'))]);
    // La demande.
    await genererProgrammesIA();
    const boite = document.getElementById('ia-prog-erreur');
    R.erreur = boite.classList.contains('hidden') ? null : texte(boite);
    R.etapeVisible = [...document.querySelectorAll('#ia-programme-modal .ia-prog-etape')].filter(e => !e.classList.contains('hidden')).map(e => Number(e.dataset.etape));
    R.erreursEtapes = [1, 2, 3].map(i => texte(document.getElementById('ia-prog-erreur-' + i)));
    if (appel) {
      const t = appel.parts[0].text, m1 = 'un par ligne :\n', m2 = '\n\nRéponds UNIQUEMENT';
      const a = t.indexOf(m1) + m1.length, b = t.indexOf(m2);
      R.appel = { type: appel.type, parts: appel.parts.length, consigne: t.slice(0, a) + '⟦catalogue⟧' + t.slice(b), catalogue: t.slice(a, b).split('\n').map(l => l.split('|')[0]) };
      if (rep.materiels.length === 0 || rep.salleComplete) R.cataloguePlein = t.slice(a, b);
    }
    R.proposes = iaProgrammesProposes ? JSON.parse(JSON.stringify(iaProgrammesProposes)) : null;
    R.explication = iaProgExplication.slice();
    R.seances = iaProgSeancesSemaine;
    const volume = () => {
      const c = document.getElementById('ia-prog-volume');
      return { titre: texte(c.querySelector('.titre-section')), note: texte(c.querySelector('p.note')), lignes: [...c.querySelectorAll('.zone-ligne')].map(l => [texte(l.querySelector('.zone-ligne-tete span')), texte(l.querySelectorAll('.zone-ligne-tete span')[1]), texte(l.querySelector('.zone-ligne-note'))]) };
    };
    if (iaProgrammesProposes) {
      R.apercu = [...document.querySelectorAll('#ia-prog-resultats-liste label')].map(l => [texte(l.querySelector('strong')), [...l.querySelectorAll('li')].map(texte)]);
      R.pourquoi = [...document.querySelectorAll('#ia-prog-pourquoi li')].map(texte);
      R.volume = volume();
      // Un programme décoché : le volume suit.
      if (iaProgrammesProposes.length > 1) {
        document.getElementById('ia-prog-check-0').checked = false;
        rendreVolumeIAProgramme();
        R.volumeSans0 = volume();
        document.getElementById('ia-prog-check-0').checked = true;
      }
      // L'ajout : ce qui rejoint les programmes du compte.
      const avant = musculationProgrammes.length;
      const garde = iaProgrammesProposes.length > 1 && rep.decocher ? 1 : 0;
      if (garde) document.getElementById('ia-prog-check-0').checked = false;
      ajouterProgrammesIASelectionnes();
      R.ajoutes = musculationProgrammes.slice(avant).map(p => JSON.parse(JSON.stringify(Object.assign({}, p, { id: 'x', creeLe: 0, maj: 0 }))));
    }
  } finally { geminiGenerate = generer; iaIndisponible = iaDispo; etatPro = etatAvant; sessionUtilisateur = sessionAvant; fermerFeuilles && fermerFeuilles(); }
  return R;
}

(async () => {
  const sorties = [];
  let commit = 'inconnu', cataloguePlein = null;
  let g = 0x5eed1234;
  const alea = () => { g ^= g << 13; g >>>= 0; g ^= g >>> 17; g ^= g << 5; g >>>= 0; return g / 4294967296; };
  const entier = (a, b) => a + Math.floor(alea() * (b - a + 1));
  const choix = l => l[entier(0, l.length - 1)];
  const chance = p => alea() < p;
  const sousEnsemble = (l, p) => l.filter(() => chance(p));
  const OBJECTIFS = ['muscle', 'force', 'perte_gras', 'endurance', 'recomposition', 'forme'];
  const NIVEAUX = ['debutant', 'intermediaire', 'avance'];
  const JOURS = ['lu', 'ma', 'me', 'je', 've', 'sa', 'di'];
  const MATERIELS = ['barre', 'haltere', 'machine', 'poulie', 'poids_corps', 'kettlebell', 'elastique', 'autre'];
  const GROUPES = ['pectoraux', 'dos', 'epaules', 'biceps', 'triceps', 'quadriceps', 'ischios', 'fessiers', 'adducteurs', 'mollets', 'abdos', 'lombaires', 'avant_bras', 'trapezes'];
  const LIMITES = ['aucune', 'épaule', 'coude', 'poignet', 'bas du dos', 'genou', 'hanche', 'nuque'];
  const TEXTES = ['', '', '', 'développé couché, tractions', 'squat, rien au sol', 'des épaules plus larges et 10 tractions d\'ici l\'été', 'épaule droite qui tire <b>fort</b>', "séances courtes le matin", '  espaces  autour  ', 'accents é à ç et « guillemets »'];
  const REPONSES = ['__ids__', '__ids__', '__ids__', '__ids__', '__erreur__', '', 'Je ne peux pas faire ça.', '{"programmes": []}', '{"explication": "pas une liste", "programmes": [{"nom": "x", "exercices": [{"exerciceId": "nexistepas"}]}]}',
    'Voici ton plan : {"explication": ["Un.", "Deux.", 3, "", null, "Quatre.", "Cinq.", "Six."], "programmes": [{"nom": "A très long nom ' + 'x'.repeat(100) + '", "exercices": [{"exerciceId": "ID0", "series": "4", "reps": 25, "poids": 62.3, "plage": "6 à 10"}, {"exerciceId": "ID1", "series": 1, "reps": 2, "poids": -5, "plage": "abc"}, {"exerciceId": "ID2", "series": 9.6, "reps": "x", "poids": "30", "plage": "12-8"}, null, {"exerciceId": 5}, {"exerciceId": "ID3", "series": 0, "reps": 0, "poids": 0, "plage": " 10 "}]}, {"nom": "", "exercices": [{"exerciceId": "ID4"}]}, {"nom": "Vide", "exercices": []}, {"exercices": [{"exerciceId": "ID5", "series": 3, "reps": 8, "poids": 20.25}]}] } Bonne chance !'];
  for (const fuseau of FUSEAUX) {
    process.env.TZ = fuseau;
    const { lancerNavigateur, ouvrirAppli } = require(path.join(SOURCE, 'tests', 'outils.js'));
    const navigateur = await lancerNavigateur();
    try {
      const { page, erreurs } = await ouvrirAppli(navigateur, { horloge: Date.UTC(2026, 11, 8, 11, 0) });
      const fuseauVu = await page.evaluate(() => Intl.DateTimeFormat().resolvedOptions().timeZone);
      if (fuseauVu !== fuseau) throw new Error(`le navigateur est à l'heure de ${fuseauVu}, pas de ${fuseau}`);
      const mondes = calculs.mondes.map((m, i) => [m, i]).filter(([m]) => m.fuseau === fuseau);
      for (let k = 0; k < PAR_FUSEAU; k++) {
        const [monde, rang] = mondes[(k * 7) % mondes.length];
        const instant = await page.evaluate(d => new Date(d + 'T12:00:00').getTime(), monde.aujourdHui);
        await page.clock.setFixedTime(instant);
        const complet = chance(0.2);
        const gestes = [];
        for (let i = entier(0, 6); i > 0; i--) gestes.push([choix(GROUPES), choix(['maintenir', 'normal', 'priorite', 'priorite'])]);
        const rep = {
          objectif: chance(0.95) ? choix(OBJECTIFS) : null, echeance: choix(['', '3 mois', '6 mois', '1 an', null]), phrase: choix(TEXTES),
          niveau: chance(0.95) ? choix(NIVEAUX) : null,
          charges: [0, 1, 2, 3].map(() => chance(0.45) ? [choix(['60', '62.5', '100', '0', '', '17.25']), choix(['8', '5', '12', '', '1'])] : null),
          jours: chance(0.95) ? sousEnsemble(JOURS, 0.5).concat(chance(0.5) ? [] : [choix(JOURS)]).filter((j, i, l) => l.indexOf(j) === i) : [],
          duree: choix([null, 30, 45, 60, 75, 90]), split: choix([null, 'full_body', 'haut_bas', 'ppl', 'autre']),
          salleComplete: complet, materiels: complet ? [] : chance(0.3) ? [] : sousEnsemble(MATERIELS, 0.5),
          gestes, inclure: choix(TEXTES), exclure: choix(TEXTES),
          sommeil: choix([null, 'moins de 6 h', '6 à 7 h', '7 à 8 h', 'plus de 8 h']), stress: choix([null, '1', '2', '3', '4', '5']),
          limites: chance(0.3) ? ['aucune'] : sousEnsemble(LIMITES.slice(1), 0.25), notes: choix(TEXTES), decocher: chance(0.4)
        };
        const reponse = choix(REPONSES);
        const r = await page.evaluate(dansLaPage, [monde, rep, reponse]);
        if (r.cataloguePlein && !cataloguePlein) cataloguePlein = r.cataloguePlein;
        delete r.cataloguePlein;
        delete r.proposables;
        sorties.push({ fuseau, monde: rang, rep, reponse, ...r });
        if (erreurs.length) throw new Error(`cas ${sorties.length}, erreurs JavaScript dans la page : ` + erreurs.join(' | '));
      }
    } finally { await navigateur.close(); }
  }
  try { commit = require('child_process').execFileSync('git', ['-C', SOURCE, 'rev-parse', '--short', 'HEAD'], { encoding: 'utf8' }).trim(); } catch (e) {}
  fs.mkdirSync(SORTIE, { recursive: true });
  const fichier = path.join(SORTIE, 'programme-ia.json');
  fs.writeFileSync(fichier, JSON.stringify({ appli_web: commit, appli_calculs: calculs.appli_web, catalogue: cataloguePlein, cas: sorties }) + '\n');
  const avecProgrammes = sorties.filter(s => s.proposes && s.proposes.length).length, erreur = sorties.filter(s => s.erreur).length, sansAppel = sorties.filter(s => !s.appel).length;
  console.log(`${sorties.length} cas : ${sorties.filter(s => s.appel).length} consignes envoyées, ${avecProgrammes} avec des programmes, ${erreur} avec une erreur, ${sansAppel} arrêtés avant l'envoi (appli web ${commit}) → ${path.relative(process.cwd(), fichier)} (${Math.round(fs.statSync(fichier).size / 1024)} Ko)`);
})().catch(e => { console.error(e); process.exit(1); });
