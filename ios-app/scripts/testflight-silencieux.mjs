// Nouveau build TestFlight sans e-mail aux testeurs : dès que le build envoyé
// apparaît sur App Store Connect, sa notification automatique des testeurs
// (buildBetaDetails.autoNotifyEnabled) est coupée. Le build reste disponible
// dans l'app TestFlight des testeurs ; il n'y a simplement plus d'e-mail ni de
// notification « nouvelle version disponible ».
//
// Usage : BUILD=<numéro du build> node scripts/testflight-silencieux.mjs
// Clé App Store Connect : ASC_KEY_ID, ASC_ISSUER_ID, ASC_PRIVATE_KEY (secrets
// GitHub). Rien n'est affiché de la clé ni des adresses des testeurs.
import crypto from 'node:crypto';

const { ASC_KEY_ID, ASC_ISSUER_ID, ASC_PRIVATE_KEY, BUILD } = process.env;
const API = 'https://api.appstoreconnect.apple.com/v1';
const BUNDLE_ID = process.env.BUNDLE_ID || 'com.jambou.askesis';
const ATTENTE_MAX_MS = 20 * 60 * 1000;

function jeton() {
  const b64 = o => Buffer.from(JSON.stringify(o)).toString('base64url');
  const maintenant = Math.floor(Date.now() / 1000);
  const corps = b64({ alg: 'ES256', kid: ASC_KEY_ID, typ: 'JWT' }) + '.'
    + b64({ iss: ASC_ISSUER_ID, iat: maintenant, exp: maintenant + 600, aud: 'appstoreconnect-v1' });
  const signature = crypto.sign('sha256', Buffer.from(corps), { key: ASC_PRIVATE_KEY, dsaEncoding: 'ieee-p1363' });
  return corps + '.' + signature.toString('base64url');
}

async function api(chemin, options = {}) {
  const r = await fetch(API + chemin, { ...options, headers: { Authorization: 'Bearer ' + jeton(), 'Content-Type': 'application/json' } });
  if (!r.ok) {
    let detail = '';
    try { detail = ((await r.json()).errors || []).map(e => e.detail || e.title).join(' ; '); } catch { /* corps vide */ }
    throw new Error(`${options.method || 'GET'} ${chemin.split('?')[0]} : HTTP ${r.status}${detail ? ' — ' + detail : ''}`);
  }
  return r.status === 204 ? null : r.json();
}

if (!BUILD) { console.log('::error::BUILD (numéro du build) manquant'); process.exit(1); }

const { data: apps } = await api(`/apps?filter[bundleId]=${encodeURIComponent(BUNDLE_ID)}&fields[apps]=bundleId`);
const app = apps.find(a => a.attributes.bundleId === BUNDLE_ID);
if (!app) { console.log(`::error::app ${BUNDLE_ID} introuvable sur App Store Connect`); process.exit(1); }

// Le build met quelques minutes à apparaître après l'envoi.
const debut = Date.now();
let build = null;
while (!build) {
  const { data } = await api(`/builds?filter[app]=${app.id}&filter[version]=${encodeURIComponent(BUILD)}&limit=1&fields[builds]=version,processingState`);
  build = data[0] || null;
  if (build) break;
  if (Date.now() - debut > ATTENTE_MAX_MS) { console.log(`::warning::build ${BUILD} pas encore visible après 20 min : notification non coupée`); process.exit(0); }
  await new Promise(ok => setTimeout(ok, 30000));
}

const { data: detail } = await api(`/builds/${build.id}/buildBetaDetail?fields[buildBetaDetails]=autoNotifyEnabled`);
if (detail.attributes.autoNotifyEnabled === false) console.log(`Build ${BUILD} : notification des testeurs déjà coupée.`);
else {
  await api(`/buildBetaDetails/${detail.id}`, { method: 'PATCH',
    body: JSON.stringify({ data: { type: 'buildBetaDetails', id: detail.id, attributes: { autoNotifyEnabled: false } } }) });
  console.log(`Build ${BUILD} : notification automatique des testeurs coupée (plus d'e-mail « nouvelle version »).`);
}

// Pour savoir qui pourrait encore être prévenu : les groupes de testeurs
// internes en distribution automatique reçoivent chaque build d'office.
try {
  const { data: groupes } = await api(`/apps/${app.id}/betaGroups?fields[betaGroups]=name,isInternalGroup,hasAccessToAllBuilds&limit=50`);
  for (const g of groupes) {
    const a = g.attributes;
    console.log(`  groupe « ${a.name} » : ${a.isInternalGroup ? 'interne' : 'externe'}${a.isInternalGroup && a.hasAccessToAllBuilds ? ', distribution automatique (Apple prévient ces testeurs à chaque build)' : ''}`);
  }
} catch (e) { console.log('Groupes de testeurs non lus : ' + e.message); }
