// Olive à l'encre : traits de pinceau d'épaisseur variable, hachures, un seul lavis corail posé un peu décalé.
const { CASQUE, T, YEUX, SOURCIL } = require('./forme.js');
const F = v => +v.toFixed(1), rad = a => a * Math.PI / 180; let g = 7;
const h = () => { g = (g * 16807) % 2147483647; return g / 2147483647; }, hh = a => (h() - .5) * 2 * a;
// Un trait : points, épaisseur aux tiers (début, milieu, fin).
function trait(p, w = [0, 6, 0], jeu = .5) {
  const q = [p[0], ...p, p[p.length - 1]], c = [];
  for (let i = 1; i < q.length - 2; i++) for (let k = 0; k < 10; k++) { const t = k / 10, a = q[i - 1], b = q[i], d = q[i + 1], e = q[i + 2]; c.push([0, 1].map(j => .5 * (2 * b[j] + (d[j] - a[j]) * t + (2 * a[j] - 5 * b[j] + 4 * d[j] - e[j]) * t * t + (3 * b[j] - a[j] - 3 * d[j] + e[j]) * t ** 3))); }
  c.push(p[p.length - 1]); const n = c.length, G = [], D = [];
  c.forEach((m, i) => { const a = c[Math.max(0, i - 1)], b = c[Math.min(n - 1, i + 1)], l = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1, nx = -(b[1] - a[1]) / l, ny = (b[0] - a[0]) / l, t = i / (n - 1), e = (t < .5 ? w[0] + (w[1] - w[0]) * Math.sin(t * Math.PI) : w[2] + (w[1] - w[2]) * Math.sin(t * Math.PI)) / 2 + hh(jeu) * .5; G.push([m[0] + nx * Math.max(.2, e), m[1] + ny * Math.max(.2, e)]); D.unshift([m[0] - nx * Math.max(.2, e), m[1] - ny * Math.max(.2, e)]); });
  return 'M' + [...G, ...D].map(v => `${F(v[0])} ${F(v[1])}`).join('L') + 'Z';
}
const miroir = p => p.map(([x, y]) => [512 - x, y]);
// pose : cape | haltere | couronne | tete. yeux : faux pour les images de l'app (l'app dessine les yeux, qui clignent).
function encre(t, { sombre: s, humeur = 'calme', pose = t < 50 ? 'tete' : 'cape', yeux = true } = {}) {
  g = 7; const petit = pose === 'tete', id = 'e' + pose + (s ? 's' : 'c') + Math.floor(Math.random() * 1e9), noir = s ? '#F6EEE2' : '#17121F', papier = s ? '#17121F' : '#FFFDF8', corail = s ? '#FF7A59' : '#F2603C';
  const L = [], T0 = (p, w, j) => L.push(trait(p, w, j));
  const cx = 256, cy = 232, de = a => 158 + 80 * Math.pow(Math.max(0, 1 - (a / 84) ** 2), .66), P = (a, r) => [cx + r * Math.sin(rad(a)), cy - r * Math.cos(rad(a))];
  // Panache : le lavis, puis les crins.
  let lavis = 'M'; const B = []; for (let a = -74; a <= 74; a += 2) B.push(P(a, de(a) + (a % 6 ? 0 : 7) + hh(3))); for (let a = 74; a >= -74; a -= 4) B.push(P(a, 143)); lavis += B.map(p => `${F(p[0])} ${F(p[1])}`).join('L') + 'Z';
  if (!petit) for (let k = 0; k < 74; k++) { const a = -73 + k * 146 / 73 + hh(.9), r0 = 146 + h() * 12, r1 = de(a) * (.80 + .22 * h()) + 4, d = hh(2.4) + a * .03, dr = a > 12; T0([P(a, r0), P(a + d * .5, (r0 + r1) / 2), P(a + d, Math.max(r0 + 14, r1))], [dr ? 5.5 : 3.6, dr ? 4.6 : 2.8, .2], .4); }
  const bordCrin = []; for (let a = -75; a <= 75; a += 6) bordCrin.push(P(a, de(a) + 3 + hh(3)));
  for (let k = 0; k + 3 < bordCrin.length; k += 3) T0(bordCrin.slice(k, k + 4), [1, petit ? 12 : 4.6, 1], .6);
  // Contour du casque
  const C = [[256, 103], [306, 108], [350, 140], [376, 186], [381, 228], [377, 278], [370, 326], [372, 380], [391, 431]];
  T0(C, [5, petit ? 20 : 11, 8]); T0(miroir(C), [5, petit ? 18 : 7.5, 6]);
  const J = [[391, 431], [350, 438], [312, 462], [285, 512]]; T0(J, [7, petit ? 18 : 11, 3]); T0(miroir(J), [6, petit ? 18 : 8, 3]);
  let noirs = `<path d="${T}" fill="${noir}"/>` + (petit ? '' : `<path d="M227 490H285V534H227Z" fill="${noir}"/>`);
  if (!petit) {
    // Double filet de l'ouverture et de la mâchoire
    T0([[146, 260], [184, 276], [218, 292]], [2, 4, 3]); T0([[218, 292], [218, 360], [217, 430], [216, 474]], [3, 4, 1]); T0([[366, 260], [328, 276], [294, 292]], [2, 5, 4]); T0([[294, 292], [294, 360], [295, 430], [296, 474]], [4, 5, 1]);
    T0([[146, 216], [196, 217], [236, 216]], [1, 4, 2]); T0([[366, 216], [316, 217], [276, 216]], [1, 4.500, 2]);
    // Sourcil forgé et arête
    for (const f of [p => p, miroir]) { T0(f([[256, 240], [262, 214], [300, 190], [372, 200]]), [5, 6.5, .4]); T0(f([[266, 226], [286, 206], [324, 198], [366, 202]]), [1, 2.600, .4]); }
    T0([[256, 112], [251, 150], [248, 190], [256, 212]], [1, 4, 1]); T0([[256, 112], [262, 150], [265, 190], [256, 212]], [2, 8, 2]);
    // Ombre portée à droite : aplat puis hachures qui suivent le galbe
    noirs += `<path d="M371 190C382 230 376 280 369 322C366 360 370 400 388 429C372 430 360 432 350 436C352 396 344 372 348 330C352 296 366 280 366 262V222C366 210 368 200 371 190Z" fill="${noir}"/>`;
    for (let k = 0; k < 17; k++) { const y = 300 + k * 8.2; T0([[353 + hh(2), y], [336 - k * .3, y + 5], [316 - k * .9 + hh(5), y + 13]], [5, 3.600, .2], .4); }
    for (let k = 0; k < 15; k++) { const a = 34 + k * 3.4, r = 122; T0([[256 + r * Math.sin(rad(a)) * 1.0, 232 - r * Math.cos(rad(a))], [256 + (r - 16) * Math.sin(rad(a - 1)), 234 - (r - 16) * Math.cos(rad(a - 1))], [256 + (r - 34 - 8 * h()) * Math.sin(rad(a - 3)), 238 - (r - 34) * Math.cos(rad(a - 3))]], [5.500, 3.6, .2], .4); }
    for (let k = 0; k < 9; k++) { const y = 312 + k * 11; T0([[146 + hh(2), y], [158, y + 4], [172 + hh(5), y + 9]], [2.600, 2, .2], .3); }
    for (let k = 0; k < 7; k++) T0([[276 + k * 8, 124 + k * 4 + hh(2)], [282 + k * 8, 140 + k * 4], [284 + k * 8, 158 + k * 3]], [.3, 2.4, .2], .3);
    // Coups et rayures
    T0([[186, 330], [196, 352], [200, 378]], [.3, 3, .3]); T0([[178, 344], [186, 360]], [.3, 2, .3]); T0([[196, 150], [212, 142]], [.3, 2.6, .3]);
    for (const [x, y] of [[152, 420], [172, 427], [192, 440], [208, 460], [360, 420], [340, 427], [320, 440], [304, 460]]) noirs += `<circle cx="${x}" cy="${y}" r="3.6" fill="${x > 256 ? papier : noir}"/>`;
  }
  // Buste : cape à gauche, épaule nue à droite
  const X = L.length; let corps = '', capeL = '', defs = '', devant = '';
  if (!petit) {
    const K = [], T1 = (p, w, j) => K.push(trait(p, w, j));
    capeL = 'M150 446C96 462 28 486 4 560L-4 640H292C286 588 262 540 224 492C204 470 178 450 150 446Z';
    T1([[152, 444], [96, 462], [36, 494], [6, 556], [-4, 640]], [3, 10, 6]); T1([[222, 488], [256, 536], [280, 588], [290, 640]], [4, 9, 6]);
    T1([[176, 462], [160, 520], [108, 570], [80, 640]], [2, 8, 5]); T1([[190, 470], [186, 530], [150, 590], [138, 640]], [2, 6, 4]); T1([[204, 482], [214, 540], [200, 600], [200, 640]], [2, 9, 6]); T1([[120, 468], [78, 510], [48, 570], [38, 640]], [.5, 4, 2]); T1([[214, 494], [240, 550], [244, 600], [246, 640]], [1, 6, 5]);
    for (let k = 0; k < 9; k++) T1([[164 - k * 7, 512 + k * 13], [176 - k * 6, 520 + k * 13], [184 - k * 5, 534 + k * 12]], [4, 3, .2], .3);
    for (let k = 0; k < 8; k++) T1([[212 + k * 1.5, 520 + k * 14], [222 + k * 1.5, 528 + k * 14], [228 + k * 2, 540 + k * 14]], [4, 3, .2], .3);
    T1([[362, 440], [414, 460], [476, 488], [506, 548], [516, 640]], [3, 12, 9]); T1([[436, 494], [462, 530], [468, 580], [462, 640]], [.5, 6, 3]);
    T1([[322, 474], [350, 476], [392, 470], [420, 476]], [.5, 5, .5]); T1([[306, 524], [350, 516], [410, 528], [446, 566]], [.5, 5, 2]); T1([[300, 512], [303, 560], [306, 640]], [1, 5, 3]);
    for (let k = 0; k < 13; k++) T1([[500 + k * .6, 536 + k * 9], [486, 540 + k * 9], [470 + hh(4), 548 + k * 9]], [5, 3.6, .2], .4);
    for (let k = 0; k < 10; k++) T1([[330 + k * 10, 452 + k * 2.4], [334 + k * 10, 462 + k * 2], [336 + k * 10, 473 + k]], [4, 3, .2], .3);
    T1([[392, 452], [350, 520], [312, 590], [290, 640]], [2, 5, 4]); T1([[414, 462], [376, 530], [340, 596], [320, 640]], [3, 7, 5]);
    // La découpe du buste : une courbe aux bords effilochés, pour qu'il tienne seul au milieu d'une carte.
    const bas = []; let creux = false; for (let x = 590; x >= -60; x -= creux ? 4 + 5 * h() : 7 + 15 * h()) { const q = (x - 256) / 270; creux = !creux; bas.push([x, 594 - 58 * Math.pow(Math.min(1.1, Math.abs(q)), 2.4) - (creux ? 3 + 11 * h() * h() : -2 * h())]); }
    const decoupe = `M-60 200H620V536L${bas.map(p => p.map(F).join(' ')).join('L')}L-60 536Z`;
    let bras = '';
    if (pose === 'haltere') {
      const Bk = [], A = (p, w, j) => Bk.push(trait(p, w, j)), disque = (x, y, l, H) => `<rect x="${x}" y="${y - H / 2}" width="${l}" height="${H}" rx="7" fill="${noir}"/>`;
      A([[446, 410], [437, 470], [434, 530], [440, 584]], [6, 11, 5]); A([[512, 410], [530, 466], [540, 520], [536, 560]], [7, 13, 5]);
      A([[462, 424], [456, 470], [458, 520]], [.4, 4.5, .4]); A([[494, 430], [508, 480], [512, 530]], [.4, 5, .4]);
      for (let k = 0; k < 11; k++) A([[529 + k * .7, 460 + k * 8], [516 + k * .5, 464 + k * 8], [502 + hh(4), 471 + k * 8]], [5, 3.6, .2], .4);
      const poing = 'M444 330C444 316 454 308 466 312C472 304 486 304 492 311C504 307 516 314 516 328C518 356 514 382 508 398H452C444 380 442 354 444 330Z';
      A([[444, 330], [446, 314], [458, 309], [466, 314]], [5, 9, 4]); A([[466, 314], [472, 303], [486, 303], [492, 312]], [4, 9, 4]); A([[492, 312], [504, 306], [517, 314], [516, 332]], [4, 9, 6]); A([[516, 332], [517, 362], [508, 398]], [8, 11, 7]); A([[444, 330], [443, 362], [452, 398]], [7, 8, 6]);
      A([[466, 316], [467, 334], [465, 350]], [5, 5, .5]); A([[492, 314], [493, 334], [490, 350]], [5, 6, .5]); A([[448, 356], [466, 364], [490, 363], [512, 352]], [1, 5, 2]); A([[452, 376], [468, 368]], [.5, 4, .5]);
      bras = `<path d="M446 404C436 470 430 540 442 600H540C542 530 528 460 512 404Z" fill="${papier}"/><rect x="398" y="326" width="150" height="17" rx="6" fill="${papier}" stroke="${noir}" stroke-width="6"/>${disque(404, 334, 20, 96)}${disque(388, 334, 13, 66)}${disque(524, 334, 20, 96)}${disque(545, 334, 13, 66)}<path d="M411 296V372M531 296V372" stroke="${papier}" stroke-width="3.600" stroke-linecap="round" stroke-dasharray="30 8 40 6"/>
      <path d="${poing}" fill="${papier}"/><path d="M446 396H512L516 420C498 430 460 430 442 420Z" fill="${corail}" transform="translate(3 2)"/><path d="${Bk.join('')}${trait([[446, 397], [478, 402], [511, 396]], [3, 6, 3])}${trait([[442, 421], [478, 430], [516, 420]], [3, 7, 3])}" fill="${noir}"/>`;
    }
    corps = `<g clip-path="url(#${id}d)"><path d="M200 440H352C420 458 506 478 516 640H200Z" fill="${papier}"/><path d="${capeL}" fill="${papier}"/><path d="${capeL}" fill="${corail}" transform="translate(5 5)"/><path d="M128 436L196 440C206 506 232 548 258 560C294 544 332 500 346 436L386 436C340 420 172 420 128 436Z" fill="${noir}"/><path d="${K.join('')}" fill="${noir}"/></g><circle cx="208" cy="496" r="17" fill="${papier}" stroke="${noir}" stroke-width="5"/><path d="M208 486V506M198 496H218M201 489L215 503M215 489L201 503" stroke="${noir}" stroke-width="2.600" stroke-linecap="round"/>`;
    defs = `<clipPath id="${id}d"><path d="${decoupe}"/></clipPath>`; devant = bras ? `<g clip-path="url(#${id}d)">${bras}</g>` : '';
  }
  if (pose === 'couronne') {
    const or = s ? '#FFD36B' : '#F4B63F', N = [], W = []; for (const c of [1, -1]) for (let k = 0; k < 8; k++) { const a = c * (84 - k * 10.6), b = P(a, 137); for (const w of [-1, 1]) { const d = a - c * 90 + w * c * 33, L = 44 - k * 1.2, u = [Math.sin(rad(d)), -Math.cos(rad(d))], v = [-u[1], u[0]], q = (t, m) => [b[0] + u[0] * L * t + v[0] * m, b[1] + u[1] * L * t + v[1] * m]; const A = [q(0, 0), q(.3, 9), q(.68, 8), q(1, 0)], B = [q(0, 0), q(.3, -9), q(.68, -8), q(1, 0)]; W.push(`M${A.map(p => p.map(F).join(' ')).join('L')}L${[...B].reverse().map(p => p.map(F).join(' ')).join('L')}Z`); N.push(trait(A, [2, 5.5, 2], .3), trait(B, [2, 4, 2], .3), trait([q(.08, 0), q(.4, .5), q(.74, 0)], [.6, 2.4, .3], .2)); } }
    devant += `<path d="${W.join('')}" fill="${papier}"/><path d="${W.join('')}" fill="${or}" transform="translate(2.500 2.500)"/><path d="${N.join('')}" fill="${noir}"/>`;
  }
  const o = YEUX[humeur][0];
  return `<svg width="${t}" height="${t}" viewBox="0 0 512 512"><defs><filter id="${id}" x="-5%" y="-5%" width="110%" height="110%"><feTurbulence type="fractalNoise" baseFrequency=".045" numOctaves="2" seed="4"/><feDisplacementMap in="SourceGraphic" scale="${petit ? 0 : 3.6}"/></filter>${defs}</defs>
  <g transform="${petit ? 'translate(256 256) scale(.94) translate(-256 -252)' : 'translate(256 8) scale(.83) translate(-256 8)'}"><g filter="url(#${id})">${corps}<path d="${lavis}" fill="${corail}" transform="translate(5 4)"/><path d="${CASQUE}" fill="${papier}"/>${noirs}<path d="${L.join('')}" fill="${noir}"/>${yeux ? `<g fill="${papier}"><path d="${o}"/><path d="${o}" transform="translate(512 0) scale(-1 1)"/></g>` : ''}${devant}</g></g></svg>`;
}
module.exports = { encre };
