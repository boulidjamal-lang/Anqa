// Chaque build envoyé sur TestFlight est aussi proposé au groupe externe « amis » (celui du lien public) : ajouté au groupe, puis
// soumis à la validation d'Apple. Validé, il arrive aux amis tout seul (Apple les prévient : sans cela, il faudrait cliquer
// « Avertir les testeurs » à la main après chaque validation).
//
// Usage : BUILD=<numéro> node scripts/testflight-amis.mjs ; BUILD=essai : lecture seule, dit ce qui manque pour la validation.
// Clé App Store Connect : ASC_KEY_ID, ASC_ISSUER_ID, ASC_PRIVATE_KEY (secrets GitHub). Le journal est public : il ne dit ni
// adresse, ni nom, ni compte de test, seulement quels champs sont vides.
import crypto from 'node:crypto';

const { ASC_KEY_ID, ASC_ISSUER_ID, ASC_PRIVATE_KEY, BUILD } = process.env;
const API = 'https://api.appstoreconnect.apple.com/v1';
const BUNDLE_ID = process.env.BUNDLE_ID || 'com.jambou.askesis';
const GROUPE = 'amis';
const A_TESTER = "Utilise l'app comme tous les jours : tes repas, tes séances, tes progrès. Si quelque chose ne va pas, dis-le depuis Mon profil › Signaler un problème.";
const ATTENTE_MAX_MS = 50 * 60 * 1000;

function jeton() {
  const b64 = o => Buffer.from(JSON.stringify(o)).toString('base64url');
  const maintenant = Math.floor(Date.now() / 1000);
  const corps = b64({ alg: 'ES256', kid: ASC_KEY_ID, typ: 'JWT' }) + '.'
    + b64({ iss: ASC_ISSUER_ID, iat: maintenant, exp: maintenant + 600, aud: 'appstoreconnect-v1' });
  const signature = crypto.sign('sha256', Buffer.from(corps), { key: ASC_PRIVATE_KEY, dsaEncoding: 'ieee-p1363' });
  return corps + '.' + signature.toString('base64url');
}

async function api(chemin, methode = 'GET', corps) {
  const r = await fetch(API + chemin, { method: methode, body: corps && JSON.stringify(corps),
    headers: { Authorization: 'Bearer ' + jeton(), 'Content-Type': 'application/json' } });
  if (!r.ok) {
    let detail = '';
    try { detail = ((await r.json()).errors || []).map(e => [e.code, e.detail || e.title].join(' ')).join(' ; '); } catch { /* corps vide */ }
    throw new Error(`${methode} ${chemin.split('?')[0]} : HTTP ${r.status}${detail ? ' — ' + detail : ''}`);
  }
  return r.status === 204 ? null : r.json();
}

function arret(texte) { console.log('::error::' + texte); process.exit(1); }

if (!BUILD) arret('BUILD (numéro du build, ou « essai ») manquant');
const essai = BUILD === 'essai';

const { data: apps } = await api(`/apps?filter[bundleId]=${encodeURIComponent(BUNDLE_ID)}&fields[apps]=bundleId,primaryLocale`);
const app = apps.find(a => a.attributes.bundleId === BUNDLE_ID);
if (!app) arret(`app ${BUNDLE_ID} introuvable sur App Store Connect`);

const { data: groupes } = await api(`/apps/${app.id}/betaGroups?fields[betaGroups]=name,isInternalGroup,publicLinkEnabled&limit=50`);
const externes = groupes.filter(g => !g.attributes.isInternalGroup);
const groupe = externes.find(g => g.attributes.name.trim().toLowerCase() === GROUPE);
if (!groupe) arret(`pas de groupe externe « ${GROUPE} » (groupes externes : ${externes.map(g => g.attributes.name).join(', ') || 'aucun'})`);
console.log(`Groupe « ${groupe.attributes.name} » : lien public ${groupe.attributes.publicLinkEnabled ? 'ouvert' : 'fermé'}.`);

// Ce qu'Apple exige pour valider : on nomme les champs vides, jamais ce qu'ils contiennent.
const { data: revue } = await api(`/apps/${app.id}/betaAppReviewDetail`);
const { data: textes } = await api(`/apps/${app.id}/betaAppLocalizations?limit=50`);
const r = revue?.attributes || {}, t = (textes.find(x => x.attributes.locale === app.attributes.primaryLocale) || textes[0])?.attributes || {};
const manque = [['contactFirstName', 'prénom du contact'], ['contactLastName', 'nom du contact'], ['contactPhone', 'téléphone du contact'], ['contactEmail', 'email du contact']]
  .filter(([k]) => !r[k]).map(([, n]) => n)
  .concat(r.demoAccountRequired && (!r.demoAccountName || !r.demoAccountPassword) ? ['compte de test (identifiant et mot de passe)'] : [])
  .concat(!t.description ? ['description de la bêta'] : [], !t.feedbackEmail ? ['email pour les commentaires'] : []);
console.log(manque.length ? '::warning::Informations sur le test à remplir dans App Store Connect : ' + manque.join(', ') : 'Informations sur le test : tout est rempli.');
if (r.demoAccountRequired === false) console.log("::warning::Aucun compte de test n'est annoncé à Apple : l'app demande de se connecter, la validation peut être refusée.");

if (essai) {
  const { data: derniers } = await api(`/builds?filter[app]=${app.id}&sort=-uploadedDate&limit=3&fields[builds]=version,processingState,expired`);
  for (const b of derniers) {
    const { data: d } = await api(`/builds/${b.id}/buildBetaDetail?fields[buildBetaDetails]=externalBuildState`);
    console.log(`  build ${b.attributes.version} : ${b.attributes.processingState}, externe : ${d.attributes.externalBuildState}`);
  }
  process.exit(0);
}

// Apple traite le build quelques minutes avant qu'on puisse l'ajouter à un groupe.
const debut = Date.now();
let build;
for (;;) {
  const { data } = await api(`/builds?filter[app]=${app.id}&filter[version]=${encodeURIComponent(BUILD)}&limit=1&fields[builds]=version,processingState`);
  build = data[0];
  const etat = build?.attributes.processingState;
  if (etat === 'VALID') break;
  if (etat === 'INVALID' || etat === 'FAILED') arret(`build ${BUILD} refusé au traitement par Apple (${etat})`);
  if (Date.now() - debut > ATTENTE_MAX_MS) arret(`build ${BUILD} pas encore prêt après 50 min : relancer avec « amis:${BUILD} »`);
  await new Promise(ok => setTimeout(ok, 30000));
}

const lienBuild = { build: { data: { type: 'builds', id: build.id } } };
const { data: notes } = await api(`/builds/${build.id}/betaBuildLocalizations?limit=50`);
if (!notes.length) await api('/betaBuildLocalizations', 'POST', { data: { type: 'betaBuildLocalizations', attributes: { locale: app.attributes.primaryLocale, whatsNew: A_TESTER }, relationships: lienBuild } });
for (const n of notes.filter(n => !n.attributes.whatsNew)) {
  await api(`/betaBuildLocalizations/${n.id}`, 'PATCH', { data: { type: 'betaBuildLocalizations', id: n.id, attributes: { whatsNew: A_TESTER } } });
}

await api(`/betaGroups/${groupe.id}/relationships/builds`, 'POST', { data: [{ type: 'builds', id: build.id }] });
console.log(`Build ${BUILD} ajouté au groupe « ${groupe.attributes.name} ».`);

const { data: detail } = await api(`/builds/${build.id}/buildBetaDetail`);
if (!detail.attributes.autoNotifyEnabled) {
  await api(`/buildBetaDetails/${detail.id}`, 'PATCH', { data: { type: 'buildBetaDetails', id: detail.id, attributes: { autoNotifyEnabled: true } } });
}

if (detail.attributes.externalBuildState === 'READY_FOR_BETA_SUBMISSION') {
  try {
    await api('/betaAppReviewSubmissions', 'POST', { data: { type: 'betaAppReviewSubmissions', relationships: lienBuild } });
  } catch (e) {
    // Apple n'examine qu'un build à la fois pour une même version : celui-ci attendra son tour.
    if (!/ANOTHER_BUILD|another build/i.test(e.message)) arret(`build ${BUILD} dans le groupe, mais pas soumis à Apple : ${e.message}`);
    console.log(`::warning::Un autre build est encore en validation chez Apple : une fois validé, relancer avec « amis:${BUILD} ».`);
  }
}
const { data: apres } = await api(`/builds/${build.id}/buildBetaDetail?fields[buildBetaDetails]=externalBuildState`);
console.log(`Build ${BUILD}, côté externe : ${apres.attributes.externalBuildState}.`);
