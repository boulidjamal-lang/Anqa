// Les trapèzes du dos de l'app (Mannequin.trapezes) : node ios-natif/Coeur/Tests/generer-trapezes.js imprime les deux tracés de chaque
// planche à coller dans Mannequin.swift. La planche du site gardait un cerf-volant à bords droits ; ceux-ci suivent le cou,
// l'épine de l'omoplate, puis descendent en pointe en recouvrant les rhomboïdes (MannequinTests le vérifie).
// Des trapèzes anatomiques : du bas du crâne aux épaules (bord du cou en courbe), le long de l'épine de l'omoplate, puis la
// pointe basse jusqu'au milieu du dos ; la moitié droite est le miroir de la gauche autour de la colonne.
const r = x => Math.round(x * 10) / 10;
function moitie(p) {
  const { a, b, c, d } = p; // a : haut près de la colonne ; b : acromion ; c : bout de l'épine de l'omoplate ; d : pointe basse
  const k = p.cou; // contrôles du bord du cou
  return [
    `M${a[0]} ${a[1]}`,
    `C${k[0][0]} ${k[0][1]} ${k[1][0]} ${k[1][1]} ${k[2][0]} ${k[2][1]}`,
    `C${k[3][0]} ${k[3][1]} ${k[4][0]} ${k[4][1]} ${b[0]} ${b[1]}`,
    `C${p.epine[0][0]} ${p.epine[0][1]} ${p.epine[1][0]} ${p.epine[1][1]} ${c[0]} ${c[1]}`,
    `C${p.bas[0][0]} ${p.bas[0][1]} ${p.bas[1][0]} ${p.bas[1][1]} ${d[0]} ${d[1]}`,
    'Z'
  ].join('');
}
function miroir(d, axe) {
  // Les nombres vont par paires x y dans ces tracés (M, C, L uniquement).
  return d.replace(/([MCL])([^MCLZ]+)/g, (_, cmd, nums) => {
    const n = nums.trim().split(/[\s,]+/).map(Number);
    const out = [];
    for (let i = 0; i < n.length; i += 2) out.push(r(2 * axe - n[i]), r(n[i + 1]));
    return cmd + out.join(' ');
  });
}
const PARAMS = {
  homme: { axe: 1084, a: [1081, 240], cou: [[1066, 243], [1051, 257], [1038, 274], [1021, 296], [999, 309]], b: [978, 318],
           epine: [[990, 326], [1004, 337]], c: [1017, 345], bas: [[1022, 380], [1058, 452]], d: [1081, 494] },
  femme: { axe: 1143, a: [1140, 262], cou: [[1126, 264], [1110, 273], [1098, 284], [1084, 292], [1068, 295]], b: [1055, 297],
           epine: [[1064, 310], [1072, 324]], c: [1080, 333], bas: [[1084, 362], [1112, 404]], d: [1140, 456] }
};
function trapezes(sexe) {
  const p = PARAMS[sexe];
  const g = moitie(p);
  return [g, miroir(g, p.axe)];
}
module.exports = { trapezes, PARAMS };
if (require.main === module) for (const s of ['homme', 'femme']) console.log(s, JSON.stringify(trapezes(s)));
