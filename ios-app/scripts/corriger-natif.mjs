/* Corrections du code natif des modules installés par npm (appliquées à chaque préparation,
   après npm ci). Chaque correction vérifie qu'elle trouve exactement ce qu'elle attend :
   si le module change, la compilation s'arrête plutôt que de livrer sans la correction.

   Santé (@capgo/capacitor-health) : compilé avec le SDK iOS 27.2 (Xcode 27), « date >= date »
   appelle une fonction système nouvelle, liée « faible » (static Date.>= de Foundation), que
   l'iOS 27.2 bêta 24B5084k n'a pas : adresse nulle, l'app se fermait au lancement (builds 81
   et 115, Health.swift queryAggregated). « !(a < b) » n'utilise que Date.<, présent partout. */
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

export function corrigerNatif(racine) {
  const f = join(racine, 'node_modules/@capgo/capacitor-health/ios/Sources/HealthPlugin/Health.swift');
  if (!existsSync(f)) throw new Error('Health.swift introuvable (module Santé)');
  let s = readFileSync(f, 'utf8');
  const motif = /guard endDate >= startDate else/g;
  const n = (s.match(motif) || []).length;
  if (n === 0 && s.includes('guard !(endDate < startDate) else')) return 'Santé : déjà corrigé';
  if (n !== 4) throw new Error(`Health.swift : 4 comparaisons « endDate >= startDate » attendues, ${n} trouvées`);
  s = s.replace(motif, 'guard !(endDate < startDate) else');
  // Aucune autre comparaison « >= » entre dates ne doit rester.
  const reste = s.split('\n').filter(l => /(Date|date)\w*\s*>=\s*\w*(Date|date)/.test(l));
  if (reste.length) throw new Error('Health.swift : comparaison de dates « >= » restante : ' + reste[0].trim());
  writeFileSync(f, s);
  return `Santé : ${n} comparaisons de dates réécrites`;
}
