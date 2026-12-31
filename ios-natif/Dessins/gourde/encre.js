// La gourde de l'eau bue, à l'encre comme la chaussure et Hector. Le repère est celui de l'app (`Gourde.swift`, 60 × 86), agrandi
// Z fois ici : les épaisseurs des traits sont ainsi les mêmes que celles de la chaussure (562 de haut).
const Z = 6.5, F = v => +v.toFixed(1); let g = 11;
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
// Une ligne (déjà à l'échelle) en trait de pinceau : ses épaisseurs du début à la fin.
function ruban(c, w, jeu) {
  const n = c.length, G = [], D = [], b1 = bruit(jeu), b2 = bruit(jeu); let s = 0;
  c.forEach((m, i) => {
    const a = c[Math.max(0, i - 1)], b = c[Math.min(n - 1, i + 1)], l = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1, nx = -(b[1] - a[1]) / l, ny = (b[0] - a[0]) / l, e = larg(w, i / (n - 1)) / 2;
    if (i) s += Math.hypot(m[0] - c[i - 1][0], m[1] - c[i - 1][1]);
    const u = Math.min(1, e / 3); G.push([m[0] + nx * (e + u * b1(s)), m[1] + ny * (e + u * b1(s))]); D.unshift([m[0] - nx * (e + u * b2(s)), m[1] - ny * (e + u * b2(s))]);
  });
  return 'M' + [...G, ...D].map(v => `${F(v[0])} ${F(v[1])}`).join('L') + 'Z';
}
const grand = p => p.map(([x, y]) => [x * Z, y * Z]);
const trait = (p, w, jeu = .8) => `<path d="${ruban(lisse(grand(p)), w, jeu)}" fill="${NOIR}"/>`;
const poly = p => 'M' + grand(p).map(v => `${F(v[0])} ${F(v[1])}`).join('L') + 'Z';
// Le contour de la bouteille, du col à gauche jusqu'au col à droite : les mêmes nombres que `MoteurGourde.exterieur`.
function contour() {
  const k = 7.5 * (1 - .5523), H = 19.5, o = []; let a = [22.5, H];
  const va = (b, d, e) => { const n = Math.max(4, Math.round(Math.hypot(e[0] - a[0], e[1] - a[1]) * 1.6)); for (let i = 0; i < n; i++) { const t = i / n, u = 1 - t; o.push([0, 1].map(j => u ** 3 * a[j] + 3 * u * u * t * b[j] + 3 * u * t * t * d[j] + t ** 3 * e[j])); } a = e; };
  const L = p => va(a.map((v, j) => v + (p[j] - v) / 3), a.map((v, j) => v + (p[j] - v) * 2 / 3), p);
  L([22.5, 22.5]); va([22.5, 27.5], [10, 27], [10, 35]); L([10, 50]); va([10, 55], [10.9, 56], [10.9, 60]); va([10.9, 64], [10, 65], [10, 70]); L([10, 76.5]); va([10, 84 - k], [10 + k, 84], [17.5, 84]);
  L([42.5, 84]); va([50 - k, 84], [50, 84 - k], [50, 76.5]); L([50, 70]); va([50, 65], [49.1, 64], [49.1, 60]); va([49.1, 56], [50, 55], [50, 50]); L([50, 35]); va([50, 27], [37.5, 27.5], [37.5, 22.5]); L([37.5, H]);
  o.push(a); return o;
}
// Le T du logo, imprimé sur la gourde comme sur la semelle.
const T_LOGO = 'M235 295L470 292L505 405L543 291L785 287L785 347L583 427V1024H437V427L235 352Z';
// Le niveau d'une part de l'objectif, comme `VersementEau.surface`.
const surface = part => 80.8 - part * 43.4;

// Tout ce qui se pose sur le papier et sur l'eau : le contour, les plis de la taille, les hachures, les graduations, le T, la bague.
function bouteille() {
  g = 11; const out = [`<path d="${ruban(grand(contour()), [8, 9, 9.5, 9.5, 10, 11, 14, 16, 16, 15.5, 15, 14, 12], .9)}" fill="${NOIR}"/>`], T = (p, w, j) => out.push(trait(p, w, j));
  // Le verre, à gauche, dans la lumière : un trait brisé, et l'épaule.
  T([[13.2, 36], [12.9, 43], [13, 49]], [.6, 4, .5]); T([[13.5, 66], [13.1, 71], [13.3, 76]], [.5, 3.6, .4]); T([[14.4, 32.2], [17.4, 28.9], [21.4, 26.9]], [.5, 4.6, .6]);
  // L'ombre : des hachures le long du bord droit, de l'épaule au fond.
  for (let k = 0; k < 17; k++) { const v = 34 + k * 2.75, x = 49.4 - (v > 53 && v < 67 ? .8 : 0), l = 4.2 + 1.3 * Math.sin(k * 1.35) + hh(.6); if (Math.abs(v - 60) < 4.5) continue; T([[x, v], [x - l * .5, v + .55], [x - l, v + 1.7]], [5.6, 4, .4], .3); }
  for (let k = 0; k < 6; k++) { const v = 26.6 + k * 1.5, x = 40.6 + k * 1.75; T([[x, v], [x - 1.7, v + .5], [x - 3.2, v + 1.5]], [5, 3.4, .4], .3); }
  for (let k = 0; k < 6; k++) { const x = 45 - k * 2.6; T([[x, 82.6], [x - .4, 81], [x - 1.4, 79.2 + k * .25]], [5, 3.4, .4], .3); }
  // La taille : deux plis qui font le tour (à droite, celui du haut s'arrête avant la graduation de la moitié).
  T([[11.4, 57.6], [19, 59.4], [27, 59.9]], [6, 4, .4]); T([[48.6, 56.6], [47, 57.3], [45.2, 57.6]], [8, 5, .5]); T([[11.5, 61.8], [17, 63.2], [22, 63.7]], [4.6, 3.2, .4]); T([[48.5, 61.8], [44, 63], [39.5, 63.6]], [6, 4, .4]);
  for (const q of [.25, .5, .75]) T([[q === .5 ? 37 : 39.6, surface(q)], [44, surface(q)]], [4.6, 5.4, 4.2], .3);
  out.push(`<path d="${T_LOGO}" transform="translate(${22.4 * Z} ${46 * Z}) scale(.092) translate(-510 -655)" fill="${NOIR}"/>`);
  // La bague du goulot, corail comme la tirette de la chaussure.
  out.push(`<rect x="${21 * Z}" y="${17 * Z}" width="${18 * Z}" height="${3.7 * Z}" rx="8" fill="${CORAIL}" stroke="${NOIR}" stroke-width="7.5"/>`);
  return out.join('');
}

// Le bouchon et son anse, autour de son centre. Ses crans n'y sont pas : l'app les trace, ils défilent quand il se dévisse.
function bouchon() {
  g = 29; const anse = `M${-5.3 * Z} ${-6.8 * Z}C${-5.3 * Z} ${-13.6 * Z} ${5.3 * Z} ${-13.6 * Z} ${5.3 * Z} ${-6.8 * Z}`;
  return `<path d="${anse}" fill="none" stroke="${NOIR}" stroke-width="25" stroke-linecap="round"/><path d="${anse}" fill="none" stroke="${PAPIER}" stroke-width="10.5" stroke-linecap="round"/>`
    + `<path d="${poly([[-7.8, -6.6], [7.8, -6.6], [9.9, -4.6], [9.9, 5], [8.6, 6.4], [-8.6, 6.4], [-9.9, 5], [-9.9, -4.6]])}" fill="${PAPIER}" stroke="${NOIR}" stroke-width="10" stroke-linejoin="round"/>`
    + trait([[9.9, -4.6], [10.1, 0], [9.9, 5]], [6, 9, 6], .4) + trait([[-8.6, 6.5], [0, 6.7], [8.8, 6.4]], [5, 8, 8], .4) + trait([[-8.4, -4.9], [0, -5], [8.4, -4.9]], [2, 3.6, 3.4], .3);
}
module.exports = { bouteille, bouchon, Z };
