// La chaussure des pas, à l'encre comme Hector : vue de dessus, pied droit, pointe en haut. Repère 300 × 562.
const F = v => +v.toFixed(1); let g = 11;
const h = () => { g = (g * 16807) % 2147483647; return g / 2147483647; }, hh = a => (h() - .5) * 2 * a;
const NOIR = '#17121F', PAPIER = '#FFFDF8', CORAIL = '#F2603C';
// Le tremblé de la main : lent, jamais dentelé.
const bruit = a => { const f = [0, 1, 2].map(k => [2 * Math.PI / [31, 57, 103][k], h() * 6.28, [.25, .35, .4][k]]); return s => a * f.reduce((x, [w, p, m]) => x + m * Math.sin(w * s + p), 0); };
const larg = (w, t) => { const n = w.length - 1, x = Math.min(n - 1e-6, Math.max(0, t * n)), i = Math.floor(x), c = (1 - Math.cos((x - i) * Math.PI)) / 2; return w[i] + (w[i + 1] - w[i]) * c; };
function lisse(p, pas = 3) {
  const q = [p[0], ...p, p[p.length - 1]], c = [];
  for (let i = 1; i < q.length - 2; i++) {
    const a = q[i - 1], b = q[i], d = q[i + 1], e = q[i + 2], m = Math.max(2, Math.ceil(Math.hypot(d[0] - b[0], d[1] - b[1]) / pas));
    for (let k = 0; k < m; k++) { const t = k / m; c.push([0, 1].map(j => .5 * (2 * b[j] + (d[j] - a[j]) * t + (2 * a[j] - 5 * b[j] + 4 * d[j] - e[j]) * t * t + (3 * b[j] - a[j] - 3 * d[j] + e[j]) * t ** 3))); }
  }
  c.push(p[p.length - 1]); return c;
}
// Un trait de pinceau : la ligne, ses épaisseurs du début à la fin.
function trait(p, w, jeu = .8) {
  const c = lisse(p), n = c.length, G = [], D = [], b1 = bruit(jeu), b2 = bruit(jeu); let s = 0;
  c.forEach((m, i) => {
    const a = c[Math.max(0, i - 1)], b = c[Math.min(n - 1, i + 1)], l = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1, nx = -(b[1] - a[1]) / l, ny = (b[0] - a[0]) / l, e = larg(w, i / (n - 1)) / 2;
    if (i) s += Math.hypot(m[0] - c[i - 1][0], m[1] - c[i - 1][1]);
    const u = Math.min(1, e / 3); G.push([m[0] + nx * (e + u * b1(s)), m[1] + ny * (e + u * b1(s))]); D.unshift([m[0] - nx * (e + u * b2(s)), m[1] - ny * (e + u * b2(s))]);
  });
  return 'M' + [...G, ...D].map(v => `${F(v[0])} ${F(v[1])}`).join('L') + 'Z';
}
// Un contour fermé : ses épaisseurs, réparties sur le tour depuis la pointe, vers la droite (l'ombre est à droite).
function contour(P, w, jeu = .8) {
  const n = P.length, G = [], D = [], v = [...w, w[0]], o = [0, 1, 2, 3].map(() => h() * 6.28), b = (t, k) => jeu * (.5 * Math.sin(2 * Math.PI * 7 * t + o[k]) + .4 * Math.sin(2 * Math.PI * 17 * t + o[k + 1]));
  P.forEach((m, i) => {
    const a = P[(i - 1 + n) % n], c = P[(i + 1) % n], l = Math.hypot(c[0] - a[0], c[1] - a[1]) || 1, nx = -(c[1] - a[1]) / l, ny = (c[0] - a[0]) / l, t = i / n, e = larg(v, t) / 2;
    G.push([m[0] + nx * (e + b(t, 0)), m[1] + ny * (e + b(t, 0))]); D.push([m[0] - nx * (e + b(t, 2)), m[1] - ny * (e + b(t, 2))]);
  });
  const d = q => 'M' + q.map(z => `${F(z[0])} ${F(z[1])}`).join('L') + 'Z'; return d(G) + d(D.reverse());
}
// Les deux formes que l'app remplit : la semelle (le papier) et la tige (le vert). Les mêmes nombres sont dans
// `CartesRepasVues.swift` (`FormeChaussure`) : un point de départ, puis des courbes (deux poignées et l'arrivée).
const SEMELLE = [[136, 12], [[202, 8], [264, 74], [268, 164]], [[271, 232], [247, 276], [243, 336]], [[240, 384], [246, 420], [242, 458]], [[237, 518], [199, 550], [150, 550]], [[100, 550], [63, 516], [59, 462]], [[56, 418], [73, 384], [69, 334]], [[64, 282], [33, 236], [32, 166]], [[31, 80], [74, 16], [136, 12]]];
const TIGE = [[139, 39], [[195, 35], [241, 90], [244, 165]], [[246, 230], [224, 276], [220, 336]], [[217, 382], [223, 418], [219, 456]], [[214, 504], [189, 526], [150, 526]], [[110, 526], [87, 502], [83, 460]], [[80, 420], [97, 384], [93, 334]], [[88, 282], [57, 234], [56, 166]], [[55, 94], [92, 43], [139, 39]]];
const chemin = c => `M${c[0].join(' ')}` + c.slice(1).map(s => 'C' + s.map(p => p.join(' ')).join(' ')).join('') + 'Z';
const points = (c, n = 24) => { const o = []; let a = c[0]; for (const [b, d, e] of c.slice(1)) { for (let k = 0; k < n; k++) { const t = k / n, u = 1 - t; o.push([0, 1].map(j => u ** 3 * a[j] + 3 * u * u * t * b[j] + 3 * u * t * t * d[j] + t ** 3 * e[j])); } a = e; } return o; };
// Le T du logo, posé sur la semelle intérieure.
const T_LOGO = 'M235 295L470 292L505 405L543 291L785 287L785 347L583 427V1024H437V427L235 352Z';

// L'encre : tout ce qui se pose par-dessus le papier et le vert. Les lacets et la tirette gardent leur couleur ; la languette et la
// semelle intérieure sont ajourées, on y voit monter le vert.
function encre() {
  g = 11; const out = [], brut = x => out.push(x), T = (p, w, j) => brut(`<path d="${trait(p, w, j)}" fill="${NOIR}"/>`);
  const S = points(SEMELLE), U = points(TIGE), nS = S.length;
  const bord = (y, droite) => U.filter(p => droite ? p[0] > 150 : p[0] < 150).reduce((a, p) => Math.abs(p[1] - y) < Math.abs(a[1] - y) ? p : a);
  // Les crans de la semelle, à droite : courts et en biais (d'un bord à l'autre, on dirait un mètre ruban).
  for (let k = 0; k < 9; k++) { const i = Math.round((.095 + k * .042) * nS), a = S[i], b = U[i], v = (t, d) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t + d]; T([a, v(.35, 3), v(.82, 10)], [8, 5.5, .5], .3); }
  brut(`<path d="${contour(S, [9, 12, 15, 15, 15, 16, 12, 9, 8])}" fill="${NOIR}" fill-rule="evenodd"/>`);
  brut(`<path d="${contour(U, [5, 7, 8, 7, 8, 7, 5, 4.5, 4.5])}" fill="${NOIR}" fill-rule="evenodd"/>`);
  // Le pare-pierres, sa piqûre, et la trame de la toile.
  const couture = [bord(214), [70, 150], [99, 104], [142, 86], [184, 100], [216, 146], bord(214, 1)];
  T(couture, [2, 6, 7, 7, 2]);
  const q = lisse(couture, 1), m = q.length;
  for (let i = Math.round(m * .2); i + 9 < m * .8; i += 15) T([0, 4, 9].map(k => { const a = q[i + k - 1], c = q[i + k + 1], l = Math.hypot(c[0] - a[0], c[1] - a[1]); return [q[i + k][0] + (c[1] - a[1]) / l * 11, q[i + k][1] - (c[0] - a[0]) / l * 11]; }), [2.6, 3.4, 2.6], .1);
  for (let r = 0; r < 3; r++) for (let k = -3 + (r % 2 ? .5 : 0); k <= 3; k++) { if (r === 2 && (Math.abs(k) < 1.6 || Math.abs(k) > 2.6)) continue; brut(`<circle cx="${F(143 + k * 18.5)}" cy="${F(113 + r * 19 + k * k * 3.4)}" r="3.5" fill="${NOIR}"/>`); }
  // Les coutures des côtés, de l'empiècement au bord.
  for (const d of [0, 1]) { const a = d ? 197 : 105, b = bord(270, d); T([[a, 232], [(a + b[0]) / 2 + (d ? -3 : 3), 256], b], d ? [4, 7, 3] : [3, 5.5, 2.5]); }
  // L'ombre : des hachures sur la pointe et le flanc droit, plus légères à gauche.
  for (let k = 0; k < 9; k++) { const p = U[Math.round((.045 + k * .021) * U.length)]; T([p, [p[0] - 11, p[1] + 7], [p[0] - 22 - hh(4), p[1] + 17]], [5.5, 3.8, .4], .3); }
  for (let k = 0; k < 11; k++) { const y = 364 + k * 12.4, x = bord(y, 1)[0]; T([[x, y], [x - 8, y + 4], [x - 15 + hh(2), y + 9]], [5.5, 3.8, .4], .3); }
  for (let k = 0; k < 6; k++) { const y = 412 + k * 13, x = bord(y)[0]; T([[x, y], [x + 6, y + 4], [x + 11 + hh(2), y + 9]], [3.4, 2.5, .4], .3); }
  // L'ouverture : le noir du dedans, ajouré de la semelle intérieure (avec son T) et de la languette.
  brut(`<path fill-rule="evenodd" d="M107 314C100 350 100 388 101 420C102 473 118 503 151 503C184 503 201 473 202 420C203 388 203 350 196 314ZM152 390C129 390 120 408 120 435C121 466 133 485 152 485C171 485 182 466 183 435C183 408 175 390 152 390ZM118 314C118 346 126 368 152 370C178 368 186 346 186 314Z" fill="${NOIR}"/>`);
  brut(`<path d="${T_LOGO}" transform="translate(151.5 443) scale(.082) translate(-510 -655)" fill="${NOIR}"/>`);
  for (let k = 0; k < 4; k++) T([[183 - k * 2.5, 328 + k * 9], [175 - k * 2.5, 331 + k * 9], [166 - k * 3 + hh(2), 336 + k * 8]], [5, 3.6, .4], .3);
  // L'empiècement des œillets.
  T([[104, 372], [104, 330], [103, 290], [107, 232], [120, 197], [151, 181], [181, 196], [195, 232], [200, 290], [199, 330], [199, 372]], [1, 7, 7, 5.5, 5.5, 8, 9, 9, 1]);
  // Les lacets : un ruban clair cerné d'encre, croisé quatre fois.
  const ruban = (d, e = 11, c = 5) => brut(`<path d="${d}" fill="none" stroke="${NOIR}" stroke-width="${e + 2 * c}" stroke-linecap="round" stroke-linejoin="round"/><path d="${d}" fill="none" stroke="${PAPIER}" stroke-width="${e}" stroke-linecap="round" stroke-linejoin="round"/>`);
  const L = [[124, 206], [117, 240], [114, 274], [114, 308]], R = [[178, 206], [186, 240], [189, 274], [190, 308]];
  ruban(`M${L[0]}L${R[0]}`);
  for (let i = 0; i < 3; i++) { const a = [R[i], L[i + 1]], b = [L[i], R[i + 1]], [x, y] = i % 2 ? [a, b] : [b, a]; ruban(`M${x[0]}L${x[1]}`); ruban(`M${y[0]}L${y[1]}`); }
  ruban(`M${L[3]}L${R[3]}`);
  // Le nœud : deux bouts au ferret corail, deux boucles qui tombent de chaque côté.
  for (const [bout, ferret] of [['M147 331C140 350 129 366 111 378', 'M110 379L101 385'], ['M156 331C163 350 175 365 193 376', 'M194 376.5L204 382']]) { ruban(bout, 10); brut(`<path d="${ferret}" fill="none" stroke="${NOIR}" stroke-width="19" stroke-linecap="round"/><path d="${ferret}" fill="none" stroke="${CORAIL}" stroke-width="9" stroke-linecap="round"/>`); }
  for (const d of ['M145 322C132 295 100 286 76 302C55 318 57 349 80 353C104 355 130 340 146 327', 'M157 322C170 295 202 286 226 302C247 318 245 349 222 353C198 355 172 340 156 327']) ruban(d, 11.5);
  brut(`<rect x="139" y="312" width="24" height="22" rx="8.5" fill="${PAPIER}" stroke="${NOIR}" stroke-width="5.5"/>`);
  // La tirette du talon.
  brut(`<path d="M138 507H165V552C165 559 138 559 138 552Z" fill="${CORAIL}" stroke="${NOIR}" stroke-width="7" stroke-linejoin="round"/>`);
  return out.join('');
}

// L'aile de droite, ouverte (celles des sandales d'Hermès) : elle s'attache au talon, autour du point `PIVOT`. L'autre est son reflet.
const PIVOT = [230, 430];
function aile() {
  g = 23; const t = (p, w) => `<path d="${trait(p, w, .5)}" fill="${NOIR}"/>`;
  return `<path d="M226 384C262 344 330 322 404 336C392 358 366 372 342 376C358 380 370 384 384 386C368 404 342 412 318 410C330 416 342 422 354 426C336 440 312 444 292 440C300 448 308 454 318 460C294 470 262 472 228 464Z" fill="${PAPIER}"/>`
    + t([[226, 384], [270, 350], [330, 332], [404, 336]], [9, 11, 10, 3]) + t([[404, 336], [382, 362], [342, 376], [292, 382]], [3, 8, 6, .5]) + t([[342, 376], [364, 384], [384, 386]], [2, 6, 3]) + t([[384, 386], [358, 408], [318, 410], [278, 408]], [3, 8, 6, .5])
    + t([[318, 410], [338, 420], [354, 426]], [2, 6, 3]) + t([[354, 426], [326, 442], [292, 440], [262, 434]], [3, 8, 6, .5]) + t([[292, 440], [304, 452], [318, 460]], [2, 6, 3]) + t([[318, 460], [280, 470], [228, 464]], [3, 9, 8])
    + t([[268, 356], [282, 372], [270, 388], [280, 402], [264, 414], [270, 430], [254, 440]], [2, 5, 4, 5, 4, 5, 2]) + [[300, 350, 356, 352], [300, 392, 346, 394], [284, 424, 320, 428]].map(([a, b, c, d]) => t([[a, b], [(a + c) / 2, (b + d) / 2 - 1], [c, d]], [.5, 3.4, .5])).join('');
}

// L'aperçu complet, comme dans l'app : les ailes, l'ombre, le papier, le vert en vague, l'encre. `part` : de 0 à 1.
let n = 0;
function vue(part, { hauteur = 86, vert = '#16A34A', ombre = '#B3E3C7', angle = part >= 1 ? 0 : 6, ailes = part >= 1 ? 1 : 0 } = {}) {
  const id = 'c' + (n++), y = 540 - 518 * part, r = (1 - ailes) * 58, A = ailes ? `<g transform="rotate(${r} ${PIVOT.join(' ')})">${aile()}</g>` : ''; let v = `M-20 ${y}`;
  for (let x = -20, u = 1; x < 340; x += 90, u = -u) v += `Q${x + 45} ${y - 22 * u} ${x + 90} ${y}`;
  return `<svg width="${hauteur * 300 / 562}" height="${hauteur}" viewBox="0 0 300 562" style="overflow:visible;transform:rotate(${angle}deg)">${A}<g transform="translate(300 0) scale(-1 1)">${A}</g><clipPath id="${id}"><path d="${chemin(TIGE)}"/></clipPath><path d="${chemin(SEMELLE)}" fill="${ombre}" transform="translate(0 18)"/><path d="${chemin(SEMELLE)}" fill="${PAPIER}"/>${part > 0 ? `<g clip-path="url(#${id})"><path d="${v}V600H-20Z" fill="${vert}" opacity="${.35 + .65 * part}"/></g>` : ''}${encre()}</svg>`;
}
module.exports = { vue, encre, aile, PIVOT, SEMELLE, TIGE };
