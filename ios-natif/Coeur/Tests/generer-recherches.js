#!/usr/bin/env node
/* La recherche d'aliments en ligne du cœur Swift, vérifiée contre celle de l'appli web.
   L'appli web tourne avec la VRAIE bibliothèque du serveur (supabase-js) face au faux serveur de ses propres tests
   (dépôt mon-coach, tests/faux-supabase.js), garni d'une base d'aliments aux colonnes de la table CIQUAL, d'aliments
   créés par les utilisateurs, et d'un faux service USDA. Un compte y a déjà mangé : sa recherche réunit quatre
   sources (déjà mangé, aliments des utilisateurs, base, USDA) sans doublon, et un produit renommé dans la base
   prend son nouveau nom dans les repas déjà notés.
   Ce script note, pour chaque recherche : les demandes parties (adresse, paramètres, corps), les réponses reçues,
   ce que rechercherTousAliments rend, les journées que la recherche a réécrites et les noms retenus par
   code-barres. Et, à part : les colonnes que l'appli reconnaît dans plusieurs tables d'aliments.
   Le cœur Swift (RechercheAliments.swift) doit envoyer les mêmes demandes et, aux mêmes réponses, rendre la même
   chose (RecherchesTests).

   À relancer quand la recherche de l'appli web change :
     node ios-natif/Coeur/Tests/generer-recherches.js <dossier du dépôt mon-coach>
   (le dépôt mon-coach doit avoir ses dépendances : npm ci). */
process.env.TZ = 'UTC';
const fs = require('fs');
const path = require('path');
const SOURCE = path.resolve(process.argv[2] || process.env.SOURCE_APPLI || path.join(__dirname, '..', '..', '..', '..', 'mon-coach-main'));
const SORTIE = path.join(__dirname, 'AskesisCoeurTests', 'Vecteurs');
const { lancerNavigateur } = require(path.join(SOURCE, 'tests', 'outils.js'));
const { creerFauxSupabase, reponsesParDefaut } = require(path.join(SOURCE, 'tests', 'faux-supabase.js'));

const HTML = fs.readFileSync(path.join(SOURCE, 'index.html'), 'utf8');
const HOTE_SUPABASE = new URL(HTML.match(/const SUPA_URL_DEFAUT = '([^']+)'/)[1]).host;
const HOTE_USDA = 'api.nal.usda.gov';
const HOTE_APPLI = 'appli.test';
const CHART_JS = path.join(SOURCE, 'node_modules', 'chart.js', 'dist', 'chart.umd.min.js');
const SUPABASE_JS = path.join(SOURCE, 'node_modules', '@supabase', 'supabase-js', 'dist', 'umd', 'supabase.js');
const EMAIL = 'moi@exemple.test', MOT_DE_PASSE = 'un-mot-de-passe', ID = 'u-1-0000-4000-8000-000000000000';

const sansAccents = t => String(t || '').toLowerCase().replace(/œ/g, 'oe').replace(/æ/g, 'ae').normalize('NFD').replace(/[̀-ͯ]/g, '').replace(/[^a-z0-9]+/g, ' ').trim();
const jourMoins = k => new Date(Date.now() - k * 86400000).toISOString().slice(0, 10);

/* La base d'aliments, aux colonnes de la table CIQUAL (dans cet ordre : deux colonnes de protéines, l'énergie en kJ
   avant celle en kcal), plus ce que l'appli y a ajouté : code_barre, source, recherche (le nom sans accents). */
const COLONNES = ['alim_code', 'alim_nom_fr', 'alim_nom_eng', 'Energie, Règlement UE N° 1169/2011 (kJ/100 g)', 'Energie, Règlement UE N° 1169/2011 (kcal/100 g)',
  'Protéines, N x facteur de Jones (g/100 g)', 'Protéines, N x 6.25 (g/100 g)', 'Glucides (g/100 g)', 'Lipides (g/100 g)', 'Sucres (g/100 g)', 'Fibres alimentaires (g/100 g)',
  'AG saturés (g/100 g)', 'Sel chlorure de sodium (g/100 g)', 'Sodium (mg/100 g)', 'code_barre', 'source', 'recherche'];
function ligneBase(code, nom, kcal, p, c, f, plus = {}) {
  const l = {};
  const valeurs = { alim_code: code, alim_nom_fr: nom, alim_nom_eng: plus.en || '', 'Energie, Règlement UE N° 1169/2011 (kJ/100 g)': typeof kcal === 'number' ? String(Math.round(kcal * 4.184)) : '-',
    'Energie, Règlement UE N° 1169/2011 (kcal/100 g)': kcal, 'Protéines, N x facteur de Jones (g/100 g)': p, 'Protéines, N x 6.25 (g/100 g)': typeof p === 'number' ? p + 0.4 : p,
    'Glucides (g/100 g)': c, 'Lipides (g/100 g)': f, 'Sucres (g/100 g)': plus.suc === undefined ? null : plus.suc, 'Fibres alimentaires (g/100 g)': plus.fib === undefined ? null : plus.fib,
    'AG saturés (g/100 g)': plus.ags === undefined ? null : plus.ags, 'Sel chlorure de sodium (g/100 g)': plus.sel === undefined ? null : plus.sel, 'Sodium (mg/100 g)': plus.sodium === undefined ? null : plus.sodium,
    code_barre: plus.codeBarre === undefined ? null : plus.codeBarre, source: plus.source || 'ciqual', recherche: sansAccents(nom) };
  COLONNES.forEach(col => { l[col] = valeurs[col]; });
  return l;
}
const BASE = [
  ligneBase(9100, 'Riz basmati, cru', 352, '7,2', '78', '0,9', { suc: '< 0,5', fib: '1,4', ags: '0,2', sel: '0,01', sodium: '4' }),
  ligneBase(9101, 'Riz basmati, cuit', 130, 2.7, 28.2, 0.3, { fib: 0.4, sodium: 2 }),
  ligneBase(9102, 'Riz basmati', 350, 7.1, 77.5, 0.8),
  ligneBase(9103, 'Riz complet, cru', 353, 7.5, 72.8, 2.8, { fib: 3.5 }),
  ligneBase(9104, 'Riz thaï', 348, 7, 77, 0.6, { codeBarre: '3250391234567' }),
  ligneBase(36005, 'Poulet, rôti', 165, 31, 0, 3.6, { ags: '1', sodium: 82 }),
  ligneBase(36006, 'Poulet, blanc, cru', 110, '23,3', 'traces', '1,8', { sel: '-' }),
  ligneBase(36007, 'Poulet rôti (cuisse)', 215, 26, 0, 12),
  ligneBase(19024, 'Crème fraîche épaisse, 30 % MG', 292, 2.4, 2.8, 30, { ags: 20.6, suc: 2.8 }),
  ligneBase(19025, 'Crème fraîche légère, 15 % MG', 162, 2.9, 3.6, 15),
  ligneBase(22000, 'Œuf, entier, cru', 140, 12.7, 0.3, 9.8, { sodium: 124 }),
  ligneBase(22001, 'Oeuf dur', 134, 13.5, 0.5, 8.6),
  ligneBase(2069, "Jus d'orange, pur jus", 44.6, 0.7, 9.4, 0.15, { suc: 8.5 }),
  ligneBase(17270, "Huile d'olive vierge extra", 900, 0, 0, 100, { ags: 15.1 }),
  ligneBase(17271, 'Huile de colza', 900, 0, 0, 100),
  ligneBase(19500, 'Lait demi-écrémé, UHT', 46.3, 3.3, 4.8, 1.5, { sodium: '42,5' }),
  ligneBase(19501, 'Lait 1/2 écrémé pasteurisé', 46, 3.2, 4.8, 1.55),
  ligneBase(19590, 'Yaourt grec, nature', 97, 9, 3.9, 5),
  ligneBase(19591, 'Yaourt à la grecque nature 0 % bio extra', 57, 10, 4, 0.2),
  ligneBase(19592, 'Yaourt nature', 61, 4, 5.3, 2.7),
  ligneBase(9810, 'Pâtes complètes bio', 350, 13.2, 64.5, 2.4, { codeBarre: '7613035974685', source: 'perso' }),
  ligneBase(9811, 'Pâtes sèches, crues', 359, 12.5, 71, 1.7),
  ligneBase(13005, 'Banane, pulpe, crue', 90.5, 1.1, 20.5, 0.25),
  ligneBase(13006, 'Banane plantain', 122.6, 1.3, 32, 0.4, { codeBarre: 3560070123456, fib: 2.3 }),
  // Un produit que le compte a noté sous un autre nom (même code-barres), et un autre aliment qui porte cet ancien nom.
  ligneBase(13100, 'Compote de pommes', 68, 0.3, 16, 0.2, { codeBarre: '3021760400012', source: 'perso' }),
  ligneBase(13101, 'Compote pomme', 103, 0.2, 25, 0.1),
  ligneBase(31000, 'Skyr', 63, 11, 3.8, 0.2, { codeBarre: 3017620422003 }),
  ligneBase(7001, 'Pain complet', 247, 9, 41, 3.4, { sel: 1.2 }),
  ligneBase(7002, 'Pain de mie, complet', 259, 8.8, 44, 4.2, { sodium: '480' }),
  ligneBase(40000, '', 100, 1, 1, 1),
  ligneBase(40001, 'Aliment sans valeurs', '-', '', null, 'abc')
];
/* Les aliments créés par les utilisateurs, tels que la fonction chercher_aliments les rend. */
const PARTAGES = [
  { id: 'p1', nom: 'Skyr nature 0 %', kcal100: 64, p100: 11, c100: 4, f100: 0.2, code_barre: '3017620422003', est_mien: false, valide: true, cree_le: '2026-10-01T10:00:00Z' },
  { id: 'p2', nom: 'Poulet rôti', kcal100: 166, p100: 30.5, c100: 0, f100: 3.7, code_barre: '', est_mien: true, valide: false, cree_le: '2026-11-02T10:00:00Z' },
  { id: 'p3', nom: 'Riz basmati', kcal100: '351', p100: '7.2', c100: 78, f100: 0.9, code_barre: null, est_mien: false, valide: true, cree_le: '2026-09-02T10:00:00Z' },
  { id: 'p4', nom: 'Riz au lait maison', kcal100: 118, p100: 3.2, c100: 20, f100: 2.6, code_barre: '', est_mien: true, valide: true, cree_le: '2026-11-20T10:00:00Z' },
  { id: 'p5', nom: 'Poulets rôtis du dimanche', kcal100: 190, p100: 27, c100: 0, f100: 9, code_barre: '', est_mien: false, valide: false, cree_le: '2026-11-21T10:00:00Z' },
  { id: 'p6', nom: 'Crème fraîche', kcal100: 300, p100: 2.2, c100: 2.5, f100: 31, code_barre: '', est_mien: false, valide: true, cree_le: '2026-11-22T10:00:00Z' },
  { id: 'p7', nom: "Jus d'orange pressé", kcal100: 45, p100: 0.7, c100: 10, f100: 0.2, code_barre: '0049000042566', est_mien: false, valide: true, cree_le: '2026-11-23T10:00:00Z' },
  { id: 'p8', nom: 'Pâtes complètes', kcal100: 348, p100: 13, c100: 64, f100: 2.5, code_barre: '7613035974685', est_mien: false, valide: true, cree_le: '2026-08-23T10:00:00Z' },
  { id: 'p9', nom: 'Huile olive', kcal100: 899, p100: 0, c100: 0, f100: 99.9, code_barre: '', est_mien: false, valide: true, cree_le: '2026-08-24T10:00:00Z' },
  { id: 'p10', nom: 'Pain complet maison', kcal100: 240, p100: 9.5, c100: 43, f100: 2.1, code_barre: '', est_mien: false, valide: true, cree_le: '2026-08-25T10:00:00Z' },
  { id: 'p11', nom: 'Pain complet aux graines', kcal100: 265, p100: 11, c100: 40, f100: 5.5, code_barre: '', est_mien: true, valide: false, cree_le: '2026-08-26T10:00:00Z' }
];
/* Le service USDA : ce qu'il répond pour quelques mots. */
const nutriments = (kcal, p, c, f) => [{ nutrientName: 'Energy', unitName: 'KCAL', value: kcal }, { nutrientName: 'Energy', unitName: 'kJ', value: Math.round(kcal * 4.184) },
  { nutrientName: 'Protein', unitName: 'G', value: p }, { nutrientName: 'Carbohydrate, by difference', unitName: 'G', value: c }, { nutrientName: 'Total lipid (fat)', unitName: 'G', value: f }];
const USDA = [
  { mots: 'riz', foods: [{ description: 'RIZ BASMATI', gtinUpc: '070038640721', foodNutrients: nutriments(356, 8.89, 77.78, 0) }, { description: 'Riz soufflé', foodNutrients: nutriments(402.4, 6.34, 89.75, 0.5) },
    { description: 'Riz sans calories', foodNutrients: nutriments(0, 1, 1, 1) }, { foodNutrients: nutriments(120, 2.266, 25.04, 0.25) }] },
  { mots: 'skyr', foods: [{ description: 'Skyr', gtinUpc: '3017620422003', foodNutrients: nutriments(63, 11.05, 3.96, 0.2) }] },
  { mots: 'huile', foods: [{ description: 'Huile de noix', foodNutrients: nutriments(884, 0, 0, 100) }] },
  { mots: 'oeuf', statut: 429 }, { mots: 'creme fraiche', statut: 500 }, { mots: 'banane', coupe: true }, { mots: 'jus d orange', lent: 7000, foods: [{ description: 'Jus tardif', foodNutrients: nutriments(45, 1, 10, 0) }] }
];

/* La table des aliments partagés, telle que la recherche par code-barres la lit : un produit validé et son doublon en
   attente, un produit à moi pas encore validé, un produit retiré, un produit en attente chez quelqu'un d'autre (que
   je ne vois pas), un produit sans nom. */
const PARTAGES_TABLE = [
  { id: 't1', nom: 'Skyr brouillon', kcal100: 60, p100: 10, c100: 4, f100: 0.1, code_barre: '3017620422003', valide: false, createur_id: ID, supprime: false },
  { id: 't2', nom: 'Skyr nature 0 %', kcal100: 63.6, p100: '11', c100: 4, f100: 0.2, code_barre: '3017620422003', valide: true, createur_id: 'u-9', supprime: false },
  { id: 't3', nom: 'Jus multifruits', kcal100: '48.4', p100: '0.5', c100: 11, f100: null, code_barre: '5449000000996', valide: false, createur_id: ID, supprime: false },
  { id: 't4', nom: 'Produit retiré', kcal100: 100, p100: 1, c100: 1, f100: 1, code_barre: '1111111111116', valide: true, createur_id: 'u-9', supprime: true },
  { id: 't5', nom: "En attente chez un autre", kcal100: 100, p100: 1, c100: 1, f100: 1, code_barre: '2222222222222', valide: false, createur_id: 'u-9', supprime: false },
  { id: 't6', nom: '', kcal100: 100, p100: 1, c100: 1, f100: 1, code_barre: '3333333333338', valide: true, createur_id: 'u-9', supprime: false }
];
/* OpenFoodFacts : ce qu'il répond pour quelques codes (statut HTTP, lenteur, coupure, ou la fiche). */
const OFF = {
  '3017620422003': { status: 1, product: { product_name: 'Skyr OFF', brands: "Siggi's, Autre", nutriments: { 'energy-kcal_100g': 63, proteins_100g: 11, carbohydrates_100g: 4, fat_100g: 0.2 } } },
  '2222222222222': { status: 1, product: { product_name: 'Granola aux noix', brands: ' Jordans , Autre marque', quantity: '500 g', nutriments: { 'energy-kcal_100g': 452.4, proteins_100g: '9.5', carbohydrates_100g: 60.2, fat_100g: 17.9 } } },
  '3068320114453': { status: 1, product: { product_name: 'Eau minérale naturelle', brands: 'Volvic', categories_tags: ['fr:eaux-de-source', 'fr:eaux-minerales'], nutriments: { 'energy-kcal_100g': 0, proteins_100g: 0, carbohydrates_100g: 0, fat_100g: 0 } } },
  '5449000000439': { status: 1, product: { product_name: 'Soda au cola', brands: 'Coca-Cola', categories_tags: ['en:beverages', 'en:sodas'], nutriments: { energy_100g: 180, carbohydrates_100g: '10.6' } } },
  '3175680011480': { status: 1, product: { product_name: '', brands: '', quantity: '6 x 125 g', nutriments: { 'energy-kcal_100g': 97.4, proteins_100g: 9, carbohydrates_100g: 3.9, fat_100g: 5 } } },
  '8000500310427': { status: 1, product: { product_name: 'Pâte à tartiner', brands: 'Nutella,Ferrero', nutriments: {} } },
  '4000000000001': { status: 1, product: { product_name: 'Boisson protéinée', serving_size: '330 ml', nutriments: { 'energy-kcal_100g': 60.5, proteins_100g: 7.6, carbohydrates_100g: 4.2, fat_100g: 1.5 } } },
  '4000000000002': { status: 1, product: { product_name: "Lait d'amande", quantity: '1 L', nutriments: { 'energy-kcal_100g': 24, proteins_100g: 0.5, carbohydrates_100g: 3, fat_100g: 1.1 } } },
  '4000000000003': { status: 1, product: { product_name: 'Bière blonde', product_quantity_unit: 'ml', brands: 'Brasserie', nutriments: { 'energy-kcal_100g': 43, proteins_100g: 0.4, carbohydrates_100g: 3.5, fat_100g: 0 } } },
  '4000000000004': { status: 1, product: { product_name: 'Compote sans sucres', quantity: '4 x 100 g', serving_size: '100 g', categories_tags: ['en:desserts'], nutriments: { 'energy-kcal_100g': 52.5, proteins_100g: 0.3, carbohydrates_100g: 12, fat_100g: 0.1 } } },
  '4000000000005': { lent: 9200, status: 1, product: { product_name: 'Trop tard', nutriments: { 'energy-kcal_100g': 10 } } },
  '4000000000006': { statut: 500 },
  '4000000000007': { coupe: true },
  '0049000042566': { status: 0, status_verbose: 'product not found' }
};

/* Ce que le compte a déjà mangé : des produits que la base ou les utilisateurs connaissent sous un autre nom. */
function journeesDuCompte() {
  const a = (name, grams, kcal, p, c, f, plus = {}) => Object.assign({ name, grams, kcal, p, c, f }, plus);
  const j = {};
  const poser = (k, repas) => { j[jourMoins(k)] = { meals: Object.assign({ breakfast: [], lunch: [], snack: [], dinner: [] }, repas), maj: Date.now() - k * 86400000 }; };
  poser(9, { breakfast: [a('Skyr nature', 150, 96, 16.5, 6, 0.3, { code: '3017620422003' })], lunch: [a('Pâtes complètes', 100, 348, 13, 64, 2.5), a('Poulet rôti', 150, 248, 46.5, 0, 5.4)] });
  poser(7, { breakfast: [a('Skyr nature', 150, 96, 16.5, 6, 0.3)], lunch: [a('Riz basmati', 80, 281.6, 5.8, 62.4, 0.7), a("Huile d'olive", 10, 88.4, 0, 0, 10)], dinner: [a('Pâtes complètes', 120, 417.6, 15.6, 76.8, 3, { code: '7613035974685' })] });
  poser(5, { snack: [a('Compote pomme', 100, 68, 0.3, 16, 0.2, { code: '3021760400012' })] });
  poser(4, { breakfast: [a('Yaourt grec', 125, 121, 11.25, 4.9, 6.25), a("Jus d'orange", 200, 90, 1.4, 20, 0.4, { unite: 'ml', eauMl: 200, code: '0049000042566' })], dinner: [a('Riz basmati', 90, 316.8, 6.5, 70.2, 0.8)] });
  // Le jus, déjà noté sous son nom actuel avec son code-barres, et une fois à la main sous ce même nom, sans code.
  poser(2, { lunch: [a('Poulet rôti', 180, 297, 55.8, 0, 6.5), a('Crème fraîche', 30, 87.6, 0.7, 0.8, 9)],
    snack: [a('Banane', 120, 107, 1.3, 24, 0.4), a("Jus d'orange pressé", 150, 67.5, 1, 15, 0.3, { unite: 'ml', eauMl: 150, code: '0049000042566' })] });
  poser(1, { breakfast: [a('Oeufs', 110, 157, 13.9, 0.8, 10.9), a("Jus d'orange pressé", 100, 45, 0.7, 10, 0.2, { unite: 'ml', eauMl: 100 })],
    dinner: [a('Pâtes complètes', 110, 382.8, 14.3, 70.4, 2.75), a('Skyr nature 0 %', 150, 96, 16.5, 6, 0.3, { code: ' 3017620422003 ' })] });
  return j;
}

// « riz », « oeuf » et « creme fraiche » reviennent : ce qui a déjà répondu n'est pas redemandé (USDA au quota dépassé
// non plus) ; USDA en panne, si.
const RECHERCHES = ['riz', 'poulet roti', 'skyr', 'pates completes', 'creme fraiche', 'oeuf', 'zzzz', "jus d'orange", 'riz', 'a', 'yaourt grec nature 0 % bio extra', 'CRÈME', 'huile', 'lait 1/2', 'banane', 'pain  complet',
  'RIZ   Basmati', 'oeuf', 'creme fraiche'];

(async () => {
  const navigateur = await lancerNavigateur();
  const demandes = [], reponses = new Map();
  let etape = 'ouverture', horsLigne = false, parCode = false, partage = false;
  const sortie = { recherches: [], schemas: [] };
  try {
    const srv = reponsesParDefaut(creerFauxSupabase());
    srv.ajouterCompte(EMAIL, MOT_DE_PASSE, { id: ID, meta: { consentement: { conditions: 1, sante: true, le: '2026-01-01T00:00:00.000Z' } } });
    const maj = Date.now() - 40 * 86400000;
    srv.table('profil').push({ utilisateur: ID, donnees: { height: 180, age: 30, gender: 'm', weight: 75, alimentsFavoris: ['riz basmati'], maj }, maj });
    const journees = journeesDuCompte();
    Object.keys(journees).forEach(d => srv.table('journees').push({ utilisateur: ID, jour: d, donnees: journees[d], maj: journees[d].maj }));
    BASE.forEach(l => srv.table('aliments_base').push(l));
    srv.rpc.chercher_aliments = args => {
      const mots = sansAccents(args.p_query).split(' ').filter(Boolean);
      return PARTAGES.filter(a => mots.every(m => sansAccents(a.nom).includes(m))).slice(0, args.p_limite);
    };

    const ctx = await navigateur.newContext({ viewport: { width: 393, height: 852 }, reducedMotion: 'reduce', serviceWorkers: 'block' });
    await ctx.route(/^https?:/, async r => {
      const req = r.request(), url = new URL(req.url());
      if (url.host === HOTE_APPLI) {
        const f = path.join(SOURCE, decodeURIComponent(url.pathname === '/' ? '/index.html' : url.pathname));
        if (f.startsWith(SOURCE + path.sep) && fs.existsSync(f)) return r.fulfill({ path: f });
        return r.fulfill({ status: 404, body: '' });
      }
      if (/\/npm\/chart\.js@/.test(url.href)) return r.fulfill({ path: CHART_JS, contentType: 'application/javascript', headers: { 'access-control-allow-origin': '*' } });
      if (/\/npm\/@supabase\/supabase-js@/.test(url.href)) return r.fulfill({ path: SUPABASE_JS, contentType: 'application/javascript', headers: { 'access-control-allow-origin': '*' } });
      if (url.host === HOTE_SUPABASE) {
        let note = false;
        if (req.method() !== 'OPTIONS' && /^\/rest\/v1\/(aliments_base|rpc\/chercher_aliments)$/.test(url.pathname) && (url.pathname.endsWith('chercher_aliments') || url.searchParams.get('select') === '*')) {
          note = true;
          let corps = null;
          try { corps = req.postDataJSON(); } catch (e) { corps = null; }
          const d = { etape, service: 'serveur', methode: req.method(), chemin: url.pathname, parametres: [...url.searchParams.entries()], entetes: req.headers(), corps };
          demandes.push(d);
          reponses.set(req, d);
          if (horsLigne) { d.reponse = { coupee: true }; return r.abort(); }
        }
        // La recherche d'un code-barres : nos deux tables, interrogées par code.
        if (!note && parCode && req.method() === 'GET' && /^\/rest\/v1\/(aliments_base|aliments_partages)$/.test(url.pathname)) {
          const d = { etape, service: 'serveur', methode: 'GET', chemin: url.pathname, parametres: [...url.searchParams.entries()], entetes: req.headers(), corps: null };
          demandes.push(d);
          // Une table qui met plus de 6 s à répondre : l'appli n'attend pas sa réponse.
          if (srv.etat.lenteurMs > 6000) d.reponse = { lente: true }; else reponses.set(req, d);
        }
        // L'aliment ajouté part vers la base des utilisateurs : on vérifie qu'il n'y est pas (par nom, par code), puis on l'y crée.
        if (!note && partage && /^\/rest\/v1\/(aliments_base|aliments_partages)$/.test(url.pathname) && ['GET', 'POST'].includes(req.method())) {
          let corps = null;
          try { corps = req.postDataJSON(); } catch (e) { corps = null; }
          const d = { etape, service: 'serveur', methode: req.method(), chemin: url.pathname, parametres: [...url.searchParams.entries()], entetes: req.headers(), corps, partage: true };
          demandes.push(d);
          reponses.set(req, d);
        }
        if (horsLigne) return r.abort();
        return srv.route(r);
      }
      if (url.host === 'world.openfoodfacts.org') {
        const d = { etape, service: 'off', methode: req.method(), chemin: url.pathname, parametres: [...url.searchParams.entries()], entetes: req.headers(), corps: null };
        demandes.push(d);
        const entetes = { 'content-type': 'application/json', 'access-control-allow-origin': '*' };
        const cas = OFF[decodeURIComponent(url.pathname.replace(/^\/api\/v0\/product\//, '').replace(/\.json$/, ''))] || { status: 0, status_verbose: 'product not found' };
        if (horsLigne || cas.coupe) { d.reponse = { coupee: true }; return r.abort(); }
        if (cas.lent) { d.reponse = { lente: true }; await new Promise(ok => setTimeout(ok, cas.lent)); }
        const statut = cas.statut || 200, corps = statut === 200 ? JSON.stringify({ status: cas.status, product: cas.product, status_verbose: cas.status_verbose }) : '<html>Service indisponible</html>';
        if (!d.reponse) d.reponse = { statut, corps };
        return r.fulfill({ status: statut, headers: statut === 200 ? entetes : { 'content-type': 'text/html', 'access-control-allow-origin': '*' }, body: corps }).catch(() => {});
      }
      if (url.host === HOTE_USDA) {
        const d = { etape, service: 'usda', methode: req.method(), chemin: url.pathname, parametres: [...url.searchParams.entries()], entetes: req.headers(), corps: null };
        demandes.push(d);
        if (horsLigne) { d.reponse = { coupee: true }; return r.abort(); }
        const cas = USDA.find(u => sansAccents(url.searchParams.get('query')) === u.mots);
        const entetes = { 'content-type': 'application/json', 'access-control-allow-origin': '*' };
        if (cas && cas.coupe) { d.reponse = { coupee: true }; return r.abort(); }
        if (cas && cas.lent) { d.reponse = { lente: true }; await new Promise(ok => setTimeout(ok, cas.lent)); }
        const statut = (cas && cas.statut) || 200, corps = JSON.stringify(statut === 200 ? { totalHits: cas ? cas.foods.length : 0, foods: cas ? cas.foods : [] } : { error: { code: 'OVER_RATE_LIMIT' } });
        if (!d.reponse) d.reponse = { statut, corps };
        return r.fulfill({ status: statut, headers: entetes, body: corps }).catch(() => {});
      }
      return r.abort();
    });
    await ctx.addInitScript(() => { try { if (!localStorage.getItem('installPopupVu')) localStorage.setItem('installPopupVu', String(Date.now())); } catch (e) {} });
    const page = await ctx.newPage();
    const erreurs = [];
    page.on('pageerror', e => erreurs.push(e.message));
    page.on('response', async rep => {
      const d = reponses.get(rep.request());
      if (d) { try { d.reponse = { statut: rep.status(), corps: await rep.text() }; } catch (e) { d.reponse = { statut: rep.status(), corps: '' }; } }
    });
    await page.goto(`https://${HOTE_APPLI}/index.html`, { waitUntil: 'load' });
    await page.waitForFunction(() => typeof allerA === 'function' && typeof Chart !== 'undefined' && typeof ecranDemarrageAffiche === 'function' && !ecranDemarrageAffiche(), null, { timeout: 15000 });
    await page.fill('#compte-email-input', EMAIL);
    await page.fill('#compte-mdp-input', MOT_DE_PASSE);
    await page.click('#compte-bouton');
    await page.waitForFunction(e => sessionUtilisateur && sessionUtilisateur.email === e && !document.getElementById('compte-modal').classList.contains('show'), EMAIL, { timeout: 15000 });
    await page.waitForFunction(() => !syncEnCours && !syncRedemander && document.getElementById('puce-sync').getAttribute('data-etat') === 'ok', null, { timeout: 30000 });
    const recues = await page.evaluate(() => Object.keys(appData).length);
    if (recues < Object.keys(journees).length) throw new Error(`l'appli web n'a reçu que ${recues} journées`);

    // ----- Les colonnes reconnues dans plusieurs tables d'aliments -----
    const TABLES = [
      COLONNES,
      ['id', 'nom', 'kcal', 'proteines', 'glucides', 'lipides'],
      ['code', 'libelle', 'energie_kj', 'energie_kcal', 'prot', 'gluc', 'lip', 'fibres', 'sucres', 'sel', 'ean', 'origine', 'nom_normalise'],
      ['uuid', 'name', 'calories', 'protein_g', 'carbohydrate_g', 'fat_g', 'saturated_fat_g', 'sugar_g', 'fiber_g', 'salt_g', 'barcode', 'search'],
      ['Identifiant', 'Aliment', 'Énergie (kJ)', 'Joules', 'Protéines', 'Carbo', 'Fat', 'Sélénium (µg)', 'Sodium (mg)', 'AG saturés', 'Gencod'],
      ['produit', 'titre', 'energie', 'slug', 'codebarre', 'source'],
      ['x', 'y', 'z']
    ];
    for (const colonnes of TABLES) {
      srv.tables.set('aliments_base', [Object.fromEntries(colonnes.map(c => [c, 'x']))]);
      const schema = await page.evaluate(async () => { const s = await detecterSchemaAliments(true); const o = {}; Object.keys(s).forEach(k => { if (s[k] !== undefined) o[k] = s[k]; }); return o; });
      sortie.schemas.push({ colonnes, schema });
    }
    srv.tables.set('aliments_base', []);
    sortie.schemas.push({ colonnes: [], schema: await page.evaluate(async () => JSON.parse(JSON.stringify(await detecterSchemaAliments(true)))) });
    srv.tables.set('aliments_base', BASE.slice());
    await page.evaluate(() => { schemaAliments = null; cacheAliments.clear(); });
    demandes.length = 0;

    // ----- Deux règles qui ne dépendent d'aucun compte : l'aide cru / cuit et l'unité probable, d'après le nom -----
    sortie.regles = await page.evaluate(() => {
      const NOMS = ['Riz basmati, cru', 'Riz basmati, cuit', 'RIZ COMPLET', 'Rizière', 'Rizé', 'Pâtes complètes', 'PÂTES', 'Pates', 'Pâté de campagne', 'Spaghettis', 'Penne rigate', 'Quinoa', 'Boulgour', 'Boulghour fin',
        'Semoule fine', 'Couscous', 'Lentilles vertes', 'Lentille corail', 'Pois chiches', 'Haricots rouges', 'Haricot blanc', 'Haricots verts', 'Flageolets', 'Fèves sèches', 'Feves seches', 'Poulet, blanc', 'Poulet grillé',
        'Poulet grillée', 'POULET GRILLÉ', 'Dinde', 'Bœuf', 'Boeuf haché', 'BŒUF', 'Veau', 'Porc', 'Agneau', 'Steak haché', 'Haché', 'Viande hachée', 'Escalope de dinde', 'Cuisses de poulet', 'Saumon', 'Saumon poêlé',
        'Saumon cru', 'Cabillaud vapeur', 'Colin', 'Lieu noir', 'Thon frais', 'Thon en boîte', 'Truite', 'Dorade', 'Merlu', 'Poisson pané frit', 'Crevettes', 'Crevettes sautées', 'Bœuf sauté', 'Poulet rôti', 'Poulet roti',
        'Poulet rôti, cru avant cuisson', 'Riz bouilli', 'Pommes de terre frites', 'Pomme', 'Lait demi-écrémé', 'Laitue', 'Eau', 'Eau pétillante', 'Jus de pomme', 'Coca-Cola', 'Café', 'Thé vert', 'Théière', 'Bière blonde',
        'Vin rouge', 'Vinaigre', 'Red Bull', 'Redbull', 'Red velvet', 'Bull dog', 'Smoothie fraise', 'Sirop de menthe', 'Yop', 'Yaourt', 'Volvic', 'San Pellegrino', 'Infusion', 'Boisson au soja', 'Soda', 'Cidre brut',
        'Milkshake', 'Limonade', 'Nectar', 'Kombucha', 'Orangina', 'Huile d\'olive', 'Riz au lait maison', '', '   '];
      return NOMS.map(nom => { const a = aideCruCuit(nom); return { nom, aide: a ? { facteur: a.facteur, nom: a.nom } : null, unite: uniteProbableParNom(nom) }; });
    });

    // ----- Les recherches -----
    const compte = await page.evaluate(() => ({ aujourdHui: todayStr(), journees: JSON.parse(JSON.stringify(appData)), profil: JSON.parse(JSON.stringify(userProfile)) }));
    sortie.compte = compte;
    let n = 0;
    const chercher = async (q, variante) => {
      etape = 'r' + (n++);
      const debut = demandes.length;
      const rendu = await page.evaluate(async q => {
        const avant = JSON.parse(JSON.stringify(appData));
        const net = p => { const o = Object.assign({}, p); delete o.badge; return JSON.parse(JSON.stringify(o)); };
        const r = await rechercherTousAliments(q);
        const modifiees = {};
        Object.keys(appData).forEach(d => { if (JSON.stringify(appData[d]) !== JSON.stringify(avant[d])) modifiees[d] = JSON.parse(JSON.stringify(appData[d])); });
        return { deja: r.deja.map(net), suite: r.suite.map(net), probleme: r.probleme || '', modifiees, nomsParCode: Object.keys(nomsParCode).map(c => [c, nomsParCode[c]]) };
      }, q);
      await page.waitForTimeout(60);   // les réponses sont lues (page.on('response'))
      sortie.recherches.push(Object.assign({ etape, q, variante: variante || '', demandes: demandes.slice(debut) }, rendu));
    };
    for (const q of RECHERCHES) await chercher(q);

    // ----- La feuille d'ajout sur ces résultats : ce qu'elle affiche, puis des aliments trouvés réglés et ajoutés -----
    sortie.feuilles = [];
    const FEUILLES = [['lunch', 'riz', [[1, ['cuit', 'valider']], [3, ['+', '+', 'cuit', 'valider']], [0, ['valider']], [4, ['valider']], [4, ['choix3', 'modifier']], [1, ['modifier']]]],
      ['dinner', 'poulet roti', [[0, ['cuit', 'cuit', '-', 'valider']]]], ['snack', 'banane', [[1, ['valider']], [1, ['modifier']]]], ['snack', 'compote', []],
      ['breakfast', 'lait 1/2', [[0, ['choix2', 'valider']], [0, ['saisie:33', 'modifier']]]], ['snack', 'huile', [[0, ['saisie:12,5', 'valider']], [1, ['modifier']], [2, []]]],
      ['lunch', 'creme fraiche', [[0, ['-', '-', 'valider']], [1, ['saisie:0', 'valider']]]], ['dinner', 'pates completes', []], ['dinner', 'pain  complet', [[1, ['choix0', 'valider']]]],
      ['breakfast', "jus d'orange", [[0, ['valider']]]], ['lunch', 'zzzz', []], ['snack', 'oeuf', [[0, ['cuit', 'valider']], [1, ['saisie:1600', 'valider']]]]];
    for (const [repas, q, gestes] of FEUILLES) {
      etape = 'f' + (n++);
      const debut = demandes.length;
      const rendu = await page.evaluate(async ([repas, q, gestes]) => {
        const copie = v => v === undefined ? null : JSON.parse(JSON.stringify(v));
        const texte = el => el ? el.textContent : null;
        const corps = document.getElementById('ajout-corps');
        fermerFeuilles();
        document.querySelectorAll('.modal.show').forEach(m => fermerModal(m.id));
        ouvrirFeuilleRepas(repas);
        document.getElementById('ajout-q').value = q;
        await afficherResultatsAjout(q);
        majPiedAjout();
        // Les sections de la feuille, dans l'ordre : leur titre et leurs lignes.
        const sections = () => Array.from(corps.querySelectorAll(':scope > .ajout-section')).map(h => ({ titre: texte(h.querySelector('span')), bloc: h.nextElementSibling }))
          .filter(x => x.bloc && x.bloc.classList.contains('ajout-liste') && !['Mes recettes', 'Recettes Askēsis'].includes(x.titre));
        const vue = () => ({ sections: sections().map(x => ({ titre: x.titre, lignes: Array.from(x.bloc.querySelectorAll(':scope > .ajout-ligne')).map(l => ({ nom: texte(l.querySelector('.ajout-nom')), meta: texte(l.querySelector('.ajout-meta')) })) })),
          notes: Array.from(corps.querySelectorAll(':scope > .ajout-note')).map(texte) });
        const produits = () => sections().filter(x => x.titre !== 'Déjà mangé').flatMap(x => Array.from(x.bloc.querySelectorAll(':scope > .ajout-ligne')));
        const panneau = () => {
          const p = corps.querySelector('.ajout-portion');
          if (!p) return null;
          const cuit = p.querySelector('.ajout-cuit');
          return { champ: p.querySelector('input').value, unite: texte(p.querySelector('.ajout-qte span')), kcal: texte(p.querySelector('.ajout-portion-kcal b')), macros: texte(p.querySelector('.ajout-macros')),
            choix: Array.from(p.querySelectorAll('.ajout-choix button')).map(b => ({ q: Number(b.dataset.q), texte: b.textContent, actif: b.getAttribute('aria-pressed') === 'true' })),
            possible: !p.querySelector('.ajout-valider').disabled,
            cuit: cuit.classList.contains('hidden') ? null : { texte: texte(cuit.querySelector('span')).trim(), bouton: texte(cuit.querySelector('button')) } };
        };
        const sortie = { vue: vue(), gestes: [] };
        for (const [rang, actions] of gestes) {
          const l = produits()[rang];
          if (!l) { sortie.gestes.push({ rang, absent: true }); continue; }
          fermerPortions();
          l.querySelector('.ajout-info').click();
          const g = { rang, nom: texte(l.querySelector('.ajout-nom')), ouverte: panneau(), actions: [] };
          const p = corps.querySelector('.ajout-portion');
          for (const action of actions) {
            if (action === 'cuit') { const b = p.querySelector('.ajout-cuit button'); if (b) b.click(); }
            else if (action === '+' || action === '-') p.querySelector('.ajout-pas[data-pas="' + (action === '+' ? 1 : -1) + '"]').click();
            else if (action.startsWith('choix')) p.querySelectorAll('.ajout-choix button')[Number(action.slice(5))].click();
            else if (action.startsWith('saisie:')) { const champ = p.querySelector('input'); champ.value = action.slice(7); champ.dispatchEvent(new Event('input', { bubbles: true })); }
            else if (action === 'valider') p.querySelector('.ajout-valider').click();
            else if (action === 'modifier') {
              p.querySelector('.ajout-modifier').click();
              const v = id => document.getElementById(id).value;
              g.detail = { nom: v('man-name'), quantite: v('man-grams'), unite: uniteCourante, kcal100: v('man-kcal100'), p100: v('man-p100'), c100: v('man-c100'), f100: v('man-f100'),
                fib100: v('man-fib100'), suc100: v('man-suc100'), sel100: v('man-sel100'), ags100: v('man-ags100'), code: copie(codeCourant) };
              await validerAjoutManuel();
              document.querySelectorAll('.modal.show').forEach(m => fermerModal(m.id));
            }
            g.actions.push({ action, rendu: action === 'valider' || action === 'modifier' ? null : panneau() });
          }
          fermerPortions();
          g.journee = copie(appData[currentDate]);
          sortie.gestes.push(g);
        }
        fermerFeuilleRepas();
        document.getElementById('ajout-q').value = '';
        return sortie;
      }, [repas, q, gestes]);
      await page.waitForTimeout(60);
      sortie.feuilles.push(Object.assign({ etape, repas, q, demandes: demandes.slice(debut) }, rendu));
    }

    // ----- Le code-barres : notre base d'abord (aliments partagés et base d'aliments, ensemble), puis OpenFoodFacts,
    //       puis ce qui a déjà été mangé ; ce que la fenêtre affiche, puis le produit ajouté au repas -----
    sortie.codes = [];
    srv.tables.set('aliments_partages', PARTAGES_TABLE.map(l => Object.assign({}, l)));
    await page.evaluate(() => {
      window.__dit = null; window.__rep = false; window.__confirmerVrai = confirmer;
      confirmer = (texte, opts) => { window.__dit = { texte: String(texte), boutons: [(opts && opts.ok) || 'Confirmer', (opts && opts.annuler) || 'Annuler'] }; return Promise.resolve(window.__rep); };
    });
    // [le code tel qu'il est lu, la quantité tapée avant « Ajouter au repas » (null : pas d'ajout), la situation]
    const CODES = [['3017620422003', '150'], ['5449000000996', '250'], ['1111111111116', null], ['2222222222222', '40'], ['3333333333338', null], ['7613035974685', '82,5'], ['3560070123456', ''],
      [' 3250391234567 ', '60'], ['3068320114453', '500'], ['5449000000439', '330'], ['3175680011480', 'abc'], ['8000500310427', '30'], ['4000000000001', '330'], ['4000000000002', null],
      ['4000000000003', '250'], ['4000000000004', '100'], ['0049000042566', '200'], ['4000000000006', null], ['4000000000007', null], ['3017620422003', '100', 'nos tables en panne'],
      ['7613035974685', null, 'nos tables en panne'], ['3021760400012', '120', 'hors ligne'], ['9999999999994', null, 'hors ligne'], ['4000000000005', null, 'OpenFoodFacts trop lent'],
      ['3250391234567', null, 'nos tables trop lentes']];
    for (const [code, quantite, variante] of CODES) {
      etape = 'c' + (n++);
      const debut = demandes.length;
      if (variante === 'hors ligne') { horsLigne = true; await ctx.setOffline(true); }
      if (variante === 'nos tables en panne') srv.etat.erreur500 = /aliments_(base|partages)/;
      if (variante === 'nos tables trop lentes') srv.etat.lenteurMs = 6600;
      parCode = true;
      const rendu = await page.evaluate(async code => {
        const copie = v => v === undefined ? null : JSON.parse(JSON.stringify(v));
        const avant = copie(appData);
        fermerFeuilles();
        document.querySelectorAll('.modal.show').forEach(m => fermerModal(m.id));
        activeMealId = 'snack'; currentScannedFood = null; window.__dit = null; window.__rep = false;
        document.getElementById('barcode-result').classList.add('hidden');
        await chercherProduitOFFParCode(code);
        const visible = !document.getElementById('barcode-result').classList.contains('hidden');
        const v = id => document.getElementById(id);
        const modifiees = {};
        Object.keys(appData).forEach(d => { if (JSON.stringify(appData[d]) !== JSON.stringify(avant[d])) modifiees[d] = copie(appData[d]); });
        return { trouve: visible ? copie(currentScannedFood) : null,
          affiche: visible ? { nom: v('barcode-name').value, source: v('barcode-source').textContent, unite: v('barcode-grams-unite').textContent, quantite: v('barcode-grams').value } : null,
          question: copie(window.__dit), modifiees, nomsParCode: Object.keys(nomsParCode).map(c => [c, nomsParCode[c]]) };
      }, code);
      parCode = false;
      if (srv.etat.lenteurMs) await page.waitForTimeout(1200);   // les réponses lentes finissent d'arriver, pour rien
      srv.etat.erreur500 = null; srv.etat.lenteurMs = 0;
      if (variante === 'hors ligne') { await ctx.setOffline(false); horsLigne = false; }
      await page.waitForTimeout(80);   // les réponses sont lues
      if (rendu.trouve && quantite !== null) {
        partage = true;
        rendu.ajout = await page.evaluate(async quantite => {
          const copie = v => v === undefined ? null : JSON.parse(JSON.stringify(v));
          window.__dit = null; window.__rep = true;
          const eauAvant = getDay(currentDate).eauMl;
          document.getElementById('barcode-grams').value = quantite;
          await ajouterAlimentBarcode();
          const r = { quantite, question: copie(window.__dit), journee: copie(appData[currentDate]) };
          if (document.getElementById('manual-modal').classList.contains('show')) {
            const v = id => document.getElementById(id).value;
            r.manuel = { nom: v('man-name'), quantite: v('man-grams'), unite: uniteCourante, kcal100: v('man-kcal100'), code: copie(codeCourant) };
            fermerModal('manual-modal');
          }
          return r;
        }, quantite);
        // Le produit ajouté part aussi vers la base des utilisateurs (vérifications, puis création) : on laisse finir.
        await page.waitForTimeout(500);
        partage = false;
        srv.tables.set('aliments_partages', PARTAGES_TABLE.map(l => Object.assign({}, l)));
      }
      sortie.codes.push(Object.assign({ etape, code, variante: variante || '', demandes: demandes.slice(debut) }, rendu));
    }
    await page.evaluate(() => { confirmer = window.__confirmerVrai; });

    // Une table d'aliments sans colonne de recherche : les mots tels qu'ils sont tapés, dans le nom.
    srv.tables.set('aliments_base', BASE.map(l => { const o = Object.assign({}, l); delete o.recherche; return o; }));
    await page.evaluate(() => { schemaAliments = null; cacheAliments.clear(); cacheVider(); cacheUSDA.clear(); });
    for (const q of ['Crème Fraîche', 'creme fraiche', 'poulet rôti', 'zzzz']) await chercher(q, 'sans colonne de recherche');

    // Des tables plus simples, où le sel se déduit du sodium (en mg, puis en g).
    const simple = (sodium, lignes) => lignes.map(([nom, kcal, p, c, f, na]) => ({ id: nom.length, nom, kcal, proteines: p, glucides: c, lipides: f, [sodium]: na, nom_recherche: sansAccents(nom) }));
    const SIMPLES = [['Jambon blanc', 115, 21, 1, 3, 800], ['Jambon cru', 240, 28, 0.5, 14, '2100'], ['Jambon sans sel', 110, 20, 1, 3, null], ['Jambonneau', 172, 19, 0, 10.5, '-']];
    srv.tables.set('aliments_base', simple('sodium (mg)', SIMPLES));
    await page.evaluate(() => { schemaAliments = null; cacheAliments.clear(); cacheVider(); cacheUSDA.clear(); });
    await chercher('jambon', 'sodium en mg');
    srv.tables.set('aliments_base', simple('sodium', SIMPLES.map(l => l.slice(0, 5).concat([typeof l[5] === 'number' ? l[5] / 1000 : l[5]]))));
    await page.evaluate(() => { schemaAliments = null; cacheAliments.clear(); cacheVider(); cacheUSDA.clear(); });
    await chercher('jambon', 'sodium en g');

    // La base en panne, puis vide ; puis hors ligne.
    srv.tables.set('aliments_base', BASE.slice());
    await page.evaluate(() => { schemaAliments = null; cacheAliments.clear(); cacheVider(); cacheUSDA.clear(); });
    srv.etat.erreur500 = /aliments_base/;
    await chercher('riz', 'base en panne');
    srv.etat.erreur500 = null;
    srv.tables.set('aliments_base', []);
    await page.evaluate(() => { schemaAliments = null; cacheAliments.clear(); cacheVider(); cacheUSDA.clear(); });
    await chercher('poulet', 'base vide');
    srv.tables.set('aliments_base', BASE.slice());
    await page.evaluate(() => { schemaAliments = null; cacheAliments.clear(); cacheVider(); cacheUSDA.clear(); });
    // Hors ligne : rien ne part (le navigateur le sait pour la base ; les deux autres demandes échouent).
    horsLigne = true;
    await ctx.setOffline(true);
    await chercher('riz', 'hors ligne');
    await ctx.setOffline(false);
    horsLigne = false;

    if (erreurs.length) throw new Error('erreurs JavaScript dans la page : ' + erreurs.join(' | '));
    await ctx.close();
  } finally { await navigateur.close(); }

  // La clé du projet et les jetons sont remplacés par leur rôle : seule la forme compte.
  const cle = (demandes.find(d => d.entetes.apikey) || { entetes: {} }).entetes.apikey;
  const role = v => v === 'Bearer ' + cle ? 'Bearer CLE' : /^Bearer /.test(v || '') ? 'Bearer JETON' : v;
  sortie.recherches.concat(sortie.feuilles, sortie.codes).forEach(r => {
    r.demandes = r.demandes.map(d => ({ service: d.service, methode: d.methode, chemin: d.chemin, parametres: d.parametres,
      entetes: Object.fromEntries(Object.entries(d.entetes).filter(([nom]) => ['apikey', 'authorization', 'accept', 'content-type', 'prefer', 'accept-profile', 'content-profile'].includes(nom))
        .map(([nom, v]) => [nom, nom === 'apikey' ? 'CLE' : nom === 'authorization' ? role(v) : v])),
      corps: d.corps, reponse: d.reponse || null, partage: d.partage || undefined }));
  });
  const commit = (() => { try { return require('child_process').execFileSync('git', ['-C', SOURCE, 'rev-parse', '--short', 'HEAD'], { encoding: 'utf8' }).trim(); } catch (e) { return 'inconnu'; } })();
  const version = JSON.parse(fs.readFileSync(path.join(SOURCE, 'node_modules', '@supabase', 'supabase-js', 'package.json'), 'utf8')).version;
  fs.mkdirSync(SORTIE, { recursive: true });
  const fichier = path.join(SORTIE, 'recherches.json');
  fs.writeFileSync(fichier, JSON.stringify(Object.assign({ appli_web: commit, bibliotheque: 'supabase-js ' + version, utilisateur: ID }, sortie)) + '\n');
  console.log(`${sortie.codes.length} codes-barres : ` + sortie.codes.map(c => c.code.trim().slice(-4) + (c.variante ? ' (' + c.variante + ')' : '') + ' → '
    + (c.trouve ? '« ' + c.affiche.nom + ' » [' + c.affiche.source.replace('Trouvé dans : ', '') + ', ' + c.affiche.unite + ']' + (c.ajout ? (c.ajout.manuel ? ' → à la main' : ' → ajouté') : '') : 'rien')
    + ' {' + c.demandes.map(d => d.service === 'off' ? 'off' : d.chemin.split('/').pop().replace('aliments_', '')).join(',') + '}').join(' ; '));
  const total = sortie.recherches.reduce((t, r) => t + r.demandes.length, 0);
  console.log(`${sortie.feuilles.length} feuilles d'ajout, ${sortie.feuilles.reduce((t, f) => t + f.gestes.length, 0)} aliments trouvés réglés ; ` + sortie.feuilles.map(f => '« ' + f.q + ' » : ' + f.vue.sections.map(x => x.titre + ' ' + x.lignes.length).join(', ')).join(' | '));
  console.log(`${sortie.recherches.length} recherches, ${total} demandes, ${sortie.schemas.length} tables reconnues (appli web ${commit}, supabase-js ${version}) → ${path.relative(process.cwd(), fichier)} (${Math.round(fs.statSync(fichier).size / 1024)} Ko)`);
  sortie.recherches.forEach(r => console.log(`  « ${r.q} »${r.variante ? ' (' + r.variante + ')' : ''} : ${r.demandes.map(d => d.service === 'usda' ? 'usda' : d.chemin.split('/').pop() + (d.parametres.some(p => p[0] === 'limit' && p[1] === '1') ? ' (colonnes)' : '')).join(', ') || 'aucune demande'}`
    + ` → déjà mangé ${r.deja.length}, suite ${r.suite.length}${Object.keys(r.modifiees).length ? ', journées réécrites ' + Object.keys(r.modifiees).length : ''}${r.probleme ? ' — ' + r.probleme : ''}`));
})().catch(e => { console.error(e); process.exit(1); });
