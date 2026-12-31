// Le T de l'icône, à l'encre : la même forme et la même place que le T en relief, au pinceau de la gourde et d'Hector.
const F = v => +v.toFixed(1); let g = 11;
const h = () => { g = (g * 16807) % 2147483647; return g / 2147483647; }, hh = a => (h() - .5) * 2 * a;
const bruit = a => { const f = [0, 1, 2].map(k => [2 * Math.PI / [61, 113, 207][k], h() * 6.28, [.25, .35, .4][k]]); return s => a * f.reduce((x, [w, p, m]) => x + m * Math.sin(w * s + p), 0); };
const larg = (w, t) => { const n = w.length - 1, x = Math.min(n - 1e-6, Math.max(0, t * n)), i = Math.floor(x), c = (1 - Math.cos((x - i) * Math.PI)) / 2; return w[i] + (w[i + 1] - w[i]) * c; };
function lisse(p, pas = 5) {
  const q = [p[0], ...p, p[p.length - 1]], c = [];
  for (let i = 1; i < q.length - 2; i++) { const a = q[i - 1], b = q[i], d = q[i + 1], e = q[i + 2], m = Math.max(2, Math.ceil(Math.hypot(d[0] - b[0], d[1] - b[1]) / pas));
    for (let k = 0; k < m; k++) { const t = k / m; c.push([0, 1].map(j => .5 * (2 * b[j] + (d[j] - a[j]) * t + (2 * a[j] - 5 * b[j] + 4 * d[j] - e[j]) * t * t + (3 * b[j] - a[j] - 3 * d[j] + e[j]) * t ** 3))); } }
  c.push(p[p.length - 1]); return c;
}
function ruban(c, w, jeu) {
  const n = c.length, G = [], D = [], b1 = bruit(jeu), b2 = bruit(jeu); let s = 0;
  c.forEach((m, i) => { const a = c[Math.max(0, i - 1)], b = c[Math.min(n - 1, i + 1)], l = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1, nx = -(b[1] - a[1]) / l, ny = (b[0] - a[0]) / l, e = larg(w, i / (n - 1)) / 2;
    if (i) s += Math.hypot(m[0] - c[i - 1][0], m[1] - c[i - 1][1]);
    const u = Math.min(1, e / 8); G.push([m[0] + nx * (e + u * b1(s)), m[1] + ny * (e + u * b1(s))]); D.unshift([m[0] - nx * (e + u * b2(s)), m[1] - ny * (e + u * b2(s))]); });
  return 'M' + [...G, ...D].map(v => `${F(v[0])} ${F(v[1])}`).join('L') + 'Z';
}
// La forme de l'icône d'origine, tige prolongée hors du cadre.
const P = { a: [235, 295], b: [470, 292], c: [505, 405], d: [543, 291], e: [785, 287], f: [785, 347], g: [583, 427], h: [583, 1070], i: [437, 1070], j: [437, 427], k: [235, 352] };
const poly = q => 'M' + q.map(p => p.map(F).join(' ')).join('L') + 'Z';
// Le corps, aux bords tremblés d'un bois gravé.
function corps(jeu) {
  const o = [], n = Object.values(P); n.forEach((p, i) => { const q = n[(i + 1) % n.length], l = Math.hypot(q[0] - p[0], q[1] - p[1]), m = Math.max(1, Math.round(l / 9)), nx = -(q[1] - p[1]) / l, ny = (q[0] - p[0]) / l, b = bruit(jeu); for (let k = 0; k < m; k++) { const t = k / m, u = Math.sin(Math.PI * t) ** .4 * b(l * t); o.push([p[0] + (q[0] - p[0]) * t + nx * u, p[1] + (q[1] - p[1]) * t + ny * u]); } }); return poly(o);
}
const mi = (a, b, t = .5) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t];
/** genre : plein (l'encre, la lumière gravée dedans) | trait (contour et hachures) | lavis (le même, lavis corail décalé). Le fond est
 * celui de l'app (`Theme.fond`), et la lumière gravée le laisse voir. */
function icone({ genre = 'plein', fond = '#F2EADB', noir = '#17121F', papier = fond, lavis = '#F2603C' } = {}) {
  g = 11; const N = [], B = [], T = (p, w, j = 1.6) => N.push(ruban(lisse(p), w, j)), G = (p, w, j = 1) => B.push(ruban(lisse(p), w, j)); let dessous = '';
  if (genre === 'plein') {
    dessous = `<path d="${corps(3.4)}" fill="${noir}"/>`;
    // La lumière vient d'en haut à gauche : un long trait de gouge le long de la tige, des tailles qui s'éteignent vers la droite.
    G([[462, 456], [459, 570], [463, 706]], [3, 15, 3]); G([[460, 752], [463, 830], [460, 912]], [2, 13, 2]); G([[463, 958], [460, 1010], [463, 1070]], [2, 11, 8]);
    for (let k = 0; k < 11; k++) { const y = 492 + k * 52 + hh(5), l = 58 + 22 * Math.sin(k * 1.7) + hh(8); if (k === 5 || k === 9) continue; G([[484, y], [484 + l * .5, y - 8], [484 + l, y - 21]], [16, 10.5, 1.2], .8); }
    G([[262, 319], [345, 315], [440, 316]], [3, 13, 2]); G([[570, 314], [660, 312], [758, 310]], [2, 12, 3]);
    for (let k = 0; k < 5; k++) { const x = 274 + k * 36; G([[x, 338], [x + 7, 354 + k * 2], [x + 18, 366 + k * 7 + hh(3)]], [13, 9, 1.2], .6); }
    for (let k = 0; k < 5; k++) { const x = 580 + k * 34; G([[x, 335], [x + 6, 353 - k], [x + 16, 384 - k * 7 + hh(3)]], [12, 8.500, 1.2], .6); }
  } else {
    dessous = genre === 'lavis' ? `<path d="${corps(1)}" fill="${papier}"/><path d="${corps(3)}" fill="${lavis}" transform="translate(12 10)"/>` : `<path d="${corps(1)}" fill="${papier}"/>`;
    // Le contour, un coup de pinceau par côté : fin dans la lumière, épais dans l'ombre.
    const L = (a, b, w, x = [0, 0], y = [0, 0]) => { const p = [P[a][0] + x[0], P[a][1] + x[1]], q = [P[b][0] + y[0], P[b][1] + y[1]]; T([p, mi(p, q, .33), mi(p, q, .67), q], w); };
    L('a', 'b', [27, 31, 28], [-14, 0], [9, 0]); L('b', 'c', [28, 31, 28], [0, -9], [1, 7]); L('c', 'd', [31, 34, 30], [-1, 7], [0, -9]); L('d', 'e', [29, 33, 39], [-9, 0], [20, 0]); L('e', 'f', [42, 44, 42], [0, -14], [0, 12]);
    L('f', 'g', [41, 48, 45], [8, -3], [-4, 2]); L('g', 'h', [46, 54, 49, 55, 51], [0, -4]); L('i', 'j', [32, 29, 33, 30, 32], [0, 0], [0, -4]); L('j', 'k', [32, 34, 30], [4, 2], [-9, -3]); L('k', 'a', [28, 30, 27], [0, 10], [0, -10]);
    for (const [q, e] of [['g', 45], ['j', 31], ['c', 29]]) N.push('M' + Array.from({ length: 16 }, (_, i) => [P[q][0] + e / 2 * Math.cos(i * Math.PI / 8), P[q][1] + e / 2 * Math.sin(i * Math.PI / 8)].map(F).join(' ')).join('L') + 'Z');
    for (let k = 0; k < 13; k++) { const y = 474 + k * 45 + hh(3), l = 56 + 15 * Math.sin(k * 1.35) + hh(5); T([[568, y], [568 - l * .5, y + 7], [568 - l, y + 21]], [27, 18, 1.800], .8); }
    for (let k = 0; k < 5; k++) { const x = 744 - k * 35, y = 350 + k * 13.500; T([[x, y], [x - 4, y - 15], [x - 13, y - 31 - k * 4 + hh(3)]], [22, 15, 1.800], .6); }
    for (let k = 0; k < 3; k++) { const x = 404 - k * 42, y = 404 - k * 15; T([[x, y], [x - 5, y - 14], [x - 14, y - 30 + k * 3]], [17, 12, 1.500], .6); }
    T([[473, 486], [470, 580], [473, 668]], [1.500, 13, 1.500]); T([[472, 760], [470, 820], [472, 878]], [1.500, 11, 1.200]);
  }
  return `<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024"><rect width="1024" height="1024" fill="${fond}"/>${dessous}<g fill="${noir}">${N.map(d => `<path d="${d}"/>`).join('')}</g><g fill="${papier}">${B.map(d => `<path d="${d}"/>`).join('')}</g></svg>`;
}
module.exports = { icone };
