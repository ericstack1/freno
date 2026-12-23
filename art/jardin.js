// Paints Freno's garden. See art/README.md.
const hex = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16)), cl = (v, a = 0, b = 1) => v < a ? a : v > b ? b : v, TAU = 6.2832
const mk = (w, h) => { const c = document.createElement('canvas'); c.width = w; c.height = h; return c }
function Painter(w0, h0, seed, S = 1) {
  const W = Math.round(w0 * S), H = Math.round(h0 * S)
  let sd = seed; const rnd = () => (sd = (sd * 16807) % 2147483647) / 2147483647, R = (a, b) => a + (b - a) * rnd(), pick = l => l[Math.floor(rnd() * l.length)]
  const buf = new Float32Array(W * H * 3), mask = mk(W, H), mx = mask.getContext('2d', { willReadFrequently: true })
  const sky = (stops, f = (x, y) => y / h0, grain = 20) => { const s = stops.map(hex), n = s.length - 1; for (let y = 0, j = 0; y < H; y++) for (let x = 0; x < W; x++, j += 3) { const t = cl(f(x / S, y / S)) * n, i = Math.min(n - 1, t | 0), u = t - i, g = (Math.random() - .5) * grain; for (let k = 0; k < 3; k++) buf[j + k] = s[i][k] + (s[i + 1][k] - s[i][k]) * u + g } }
  // rim: how powdery the edge is; mix: grain in the colour itself
  function dab(path, box, { blur = 2, rim = 1, c0, c1 = c0, from, to, a = 1, grain = 26 }) {
    blur *= S; box = box.map(v => v * S); from = from?.map(v => v * S); to = to?.map(v => v * S); const p = blur * 3 + 4, x0 = Math.max(0, Math.floor(box[0] - p)), y0 = Math.max(0, Math.floor(box[1] - p)), x1 = Math.min(W, Math.ceil(box[2] + p)), y1 = Math.min(H, Math.ceil(box[3] + p)); if (x1 <= x0 || y1 <= y0) return
    mx.filter = `blur(${blur}px)`; mx.setTransform(S, 0, 0, S, 0, 0); mx.beginPath(); path(mx); mx.fill(); mx.setTransform(1, 0, 0, 1, 0, 0); mx.filter = 'none'; const d = mx.getImageData(x0, y0, x1 - x0, y1 - y0).data; mx.clearRect(0, 0, W, H)
    const A = hex(c0), B = hex(c1), f = from || [0, box[1]], g = to || [0, box[3]], vx = g[0] - f[0], vy = g[1] - f[1], vv = vx * vx + vy * vy || 1
    for (let y = y0, i = 3; y < y1; y++) for (let x = x0; x < x1; x++, i += 4) { const m = d[i] / 255; if (!m) continue; const n = Math.random() + Math.random() - 1, q = cl(m + n * rim * 2.4 * m * (1 - m)) * a, t = cl(((x - f[0]) * vx + (y - f[1]) * vy) / vv + n * .14), s = n * grain, j = (y * W + x) * 3; for (let k = 0; k < 3; k++) buf[j + k] += (A[k] + (B[k] - A[k]) * t + s - buf[j + k]) * q } }
  const bb = (...p) => { const X = p.map(q => q[0]), Y = p.map(q => q[1]); return [Math.min(...X), Math.min(...Y), Math.max(...X), Math.max(...Y)] }
  const oval = (x, y, rx, ry, o, r = 0) => { const m = Math.max(rx, ry); dab(c => c.ellipse(x, y, rx, ry, r, 0, 7), [x - m, y - m, x + m, y + m], o) }
  // tongue: a rounded paddle from (x,y) towards angle. tip 0 = pointed, 1 = very round. sq squashes it for perspective
  const tongue = (x, y, ang, len, wid, o, tip = .8, base = .3) => { const ux = Math.cos(ang), uy = Math.sin(ang), P = (a, b) => [x + ux * a - uy * b, y + uy * a + ux * b], w = wid / 2, pk = .42 + .26 * tip, e = 1.7 - tip * 1.15, q = []
    for (const sd of [1, -1]) for (let i = 0; i <= 36; i++) { const u = sd > 0 ? i / 36 : 1 - i / 36, t = Math.sin(u * Math.PI / 2), h = t < pk ? base + (1 - base) * Math.sin(Math.PI / 2 * t / pk) : Math.pow(Math.max(0, 1 - ((t - pk) / (1 - pk)) ** 2), e); q.push(P(len * t, sd * w * h)) }
    dab(c => { q.forEach((a, i) => i ? c.lineTo(...a) : c.moveTo(...a)); c.closePath() }, bb(...q), { from: [x, y], to: P(len, 0), ...o }) }
  const line = (pts, w0, w1, o) => dab(c => { const [a, b, d] = pts; const nrm = (p, q) => { const l = Math.hypot(q[0] - p[0], q[1] - p[1]) || 1; return [-(q[1] - p[1]) / l, (q[0] - p[0]) / l] }, n0 = nrm(a, b), n1 = nrm(b, d); c.moveTo(a[0] + n0[0] * w0, a[1] + n0[1] * w0); c.quadraticCurveTo(b[0] + n0[0] * w0, b[1] + n0[1] * w0, d[0] + n1[0] * w1, d[1] + n1[1] * w1); c.lineTo(d[0] - n1[0] * w1, d[1] - n1[1] * w1); c.quadraticCurveTo(b[0] - n0[0] * w0, b[1] - n0[1] * w0, a[0] - n0[0] * w0, a[1] - n0[1] * w0); c.closePath() }, bb(...pts), { from: pts[0], to: pts[2], ...o })
  const grade = (mul, addc) => { for (let j = 0; j < buf.length; j++) buf[j] = buf[j] * mul[j % 3] + addc[j % 3] }
  const canvas = () => { const c = mk(W, H), x = c.getContext('2d'), im = x.createImageData(W, H); for (let i = 0, j = 0; j < buf.length; i += 4, j += 3) { im.data[i] = buf[j]; im.data[i + 1] = buf[j + 1]; im.data[i + 2] = buf[j + 2]; im.data[i + 3] = 255 } x.putImageData(im, 0, 0); return c }
  return { rnd, R, pick, sky, dab, oval, tongue, line, grade, canvas, buf }
}
// Where the bird's eyes go in the menu's picture.
const OJOS = [466, 337]
const TONO = { tarde: [[1.03, .74, .62], [18, 0, 14]], noche: [[.42, .5, .72], [2, 6, 34]] }, RADIO = { sol: 74, tulipan: 60, marg: 68, cinco: 66, abanico: 62, capullo: 64 }, HOJA = { rim: .35, grain: 9 }
function flor(p, x, y, k, r, J = Array.from({ length: 30 }, () => [p.R(-.05, .05), p.R(.88, 1.06)])) { const o = { ...HOJA, blur: 1.4 }
  if (k == 'capullo') for (const s of [-.3, .3, 0]) p.tongue(x, y + 26, -1.57 + s, r * .98, r * .5, { ...o, c0: '#2a7a48', c1: s ? '#5faa58' : '#a8cf6a' }, .25)
  if (k == 'sol') { for (let j = 0; j < 30; j++) p.tongue(x, y, j * TAU / 30 + J[j][0], r * J[j][1], r * .2, { ...o, c0: '#f7a712', c1: j % 3 ? '#ffe23a' : '#ffcf1c' }, .3); p.oval(x, y - 4, r * .34, r * .2, { ...o, blur: 5, c0: '#d98a10', c1: '#a65f10' }) }
  if (k == 'tulipan') for (const [s, c] of [[-.55, '#f0454a'], [.55, '#e02c3c'], [-.2, '#ff6a5c'], [.22, '#f23c48']]) p.tongue(x, y + r * .7, -1.57 + s, r * 1.7, r * .95, { ...o, blur: s < 0 ? 3 : 6, c0: '#ff8a5c', c1: c }, .6)
  if (k == 'marg') { for (let j = 0; j < 9; j++) p.tongue(x, y, j * TAU / 9 + .2, r, r * .42, { ...o, c0: '#ffe9e0', c1: '#ffffff' }, .8); p.oval(x, y, r * .2, r * .18, { ...o, c0: '#ffd22e', c1: '#f39a18' }) }
  if (k == 'abanico') for (let j = 0; j < 5; j++) p.tongue(x, y + r * .5, -1.57 + (j - 2) * .38, r * 1.5, r * .5, { ...o, c0: '#ff5a4a', c1: '#ffb0a0' }, .5)
  if (k == 'cinco') { for (let j = 0; j < 5; j++) p.tongue(x, y, j * TAU / 5 - .3, r, r * .78, { ...o, blur: 2.4, c0: '#ffd257', c1: '#ff7a2a' }, .7); p.oval(x, y, r * .16, r * .16, { ...o, c0: '#fff3b0' }) } }
// Only the plants, on transparent: painted over black and over white with the same dice, then compared.
function recorte(W, H, S, tono, paint) { const real = Math.random, run = c => { let s = 7; Math.random = () => (s = (s * 48271) % 2147483647) / 2147483647; const p = Painter(W, H, 29, S); p.sky([c, c], () => 0, 0); paint(p); return p.buf }, a = run('#000000'), b = run('#ffffff'); Math.random = real
  const [mul, sum] = TONO[tono] || [[1, 1, 1], [0, 0, 0]], c = mk(Math.round(W * S), Math.round(H * S)), x = c.getContext('2d'), im = x.createImageData(c.width, c.height)
  for (let i = 0, j = 0; j < a.length; i += 4, j += 3) { const al = cl(1 - (b[j] - a[j] + b[j + 1] - a[j + 1] + b[j + 2] - a[j + 2]) / 765); im.data[i + 3] = al * 255; if (al > .003) for (let k = 0; k < 3; k++) im.data[i + k] = a[j + k] / al * mul[k] + sum[k] } x.putImageData(im, 0, 0); return c }
// One loose flower for the pause, in a 220 square.
const suelta = (k, tono) => recorte(220, 220, 2, tono, p => flor(p, 110, 110, k, RADIO[k] * 1.1))
// The app's icon: the bird over its first flowers, in the rounded square macOS uses.
function icono() { const z = 1.65, side = 824, from = [104, 238], art = jardin(10, 0, z), c = mk(1024, 1024), x = c.getContext('2d'), n = side / 500
  x.save(); x.shadowColor = 'rgba(0,0,0,.3)'; x.shadowBlur = 20; x.shadowOffsetY = 10; x.beginPath(); x.roundRect(100, 100, side, side, 186); x.fill(); x.restore()
  x.save(); x.beginPath(); x.roundRect(100, 100, side, side, 186); x.clip(); x.drawImage(art, from[0] * z, from[1] * z, 500 * z, 500 * z, 100, 100, side, side)
  x.translate(100, 100); x.scale(n, n); x.translate(-from[0], -from[1]); x.drawImage(pajaro('naranja'), 82, 132, 520, 420)
  for (const s of [-1, 1]) { const ex = OJOS[0] + s * 34, ey = OJOS[1], g = x.createLinearGradient(0, ey - 32, 0, ey + 32); g.addColorStop(0, '#fff'); g.addColorStop(.75, '#f2f7ff'); g.addColorStop(1, '#cfe3f2')
    x.fillStyle = g; x.beginPath(); x.arc(ex, ey, 32, 0, 7); x.fill(); x.fillStyle = '#000'; x.beginPath(); x.arc(ex + 5, ey - 5, 20, 0, 7); x.fill() }
  x.restore(); return c }
// What grows over the edges of the page, fully grown. Each piece is rooted in its own edge.
const BORDES = { izq: [300, 760], der: [300, 760], esquina1: [480, 380], esquina2: [480, 380], abajo: [900, 200], arriba1: [420, 190], arriba2: [420, 190] }
function borde(cual) { const [W, H] = BORDES[cual]; return recorte(W, H, 1.5, '', p => { const { R } = p, V = ['#1f7a48', '#5fa552', '#17603a', '#2f7d4c']
  const hoja = (x, y, a, l) => p.tongue(x, y, a, l, l * .36, { ...HOJA, blur: 1.1, c0: '#1f6a3c', c1: '#8cc85e' }, .2, .15)
  const helecho = (x, y, a, l, c) => { const ex = x + Math.cos(a) * l, ey = y + Math.sin(a) * l; p.line([[x, y], [(x + ex) / 2, (y + ey) / 2], [ex, ey]], 2.6, 1, { ...HOJA, blur: .8, c0: c }); for (let i = 1; i < 13; i++) for (const s of [-1, 1]) { const t = i / 13; p.tongue(x + (ex - x) * t, y + (ey - y) * t, a + s * .95, l * .34 * (1.15 - t), 9, { ...HOJA, blur: .7, c0: c }, .2) } }
  const con = (x, y, k, z, sx, sy) => { p.line([[sx, sy], [(x + sx) / 2 + (sx < x ? -10 : 10), (y + sy) / 2], [x, y + 8]], 3.4, 2.6, { ...HOJA, blur: .9, c0: '#1d6a3c', c1: '#7fbf55' }); flor(p, x, y, k, RADIO[k] * z) }
  if (cual == 'izq' || cual == 'der') { const L = cual == 'izq', x = v => L ? v : W - v, a = v => L ? v : -Math.PI - v
    for (let i = 0; i < 11; i++) { const y = 60 + i * 68; helecho(x(-8), y + 40, a(-.75 + R(-.2, .2)), 130 + R(0, 60), V[i % 4]); hoja(x(-6), y + 20, a(-.35 + R(-.3, .3)), 100 + R(0, 40)) }
    for (const [v, y, k, z, w] of L ? [[120, 110, 'cinco', .78, 210], [84, 300, 'marg', .85, 390], [150, 440, 'abanico', .85, 540], [86, 610, 'sol', .9, 700]] : [[92, 80, 'tulipan', .85, 180], [140, 250, 'sol', .85, 350], [84, 420, 'cinco', .85, 510], [146, 580, 'marg', .9, 680]]) con(x(v), y, k, z, x(-8), w) }
  if (cual[0] == 'e') { const L = cual == 'esquina1', x = v => L ? v : W - v, a = v => L ? v : -Math.PI - v
    for (let i = 0; i < 12; i++) { const t = i / 11; helecho(x(t * 400), H + 14, a(-1.15 - t * .5 + R(-.2, .2)), 250 - t * 130 + R(0, 40), V[i % 4]); hoja(x(t * 380 + 10), H + 10, a(-1.2 - t * .4 + R(-.3, .3)), 170 - t * 60) }
    for (const [v, y, k, z] of L ? [[84, 130, 'marg', .95], [190, 200, 'tulipan', 1], [90, 268, 'sol', 1.05], [300, 262, 'cinco', .9], [392, 318, 'marg', .7]] : [[96, 120, 'cinco', .95], [196, 214, 'abanico', 1.05], [84, 262, 'marg', 1.05], [300, 270, 'sol', .9], [396, 322, 'tulipan', .66]]) con(x(v), y, k, z, x(v * .8 + 10), H + 14) }
  if (cual == 'abajo') { for (let i = 0; i < 26; i++) helecho(i * 36, H + 14, -1.57 + R(-.3, .3), 80 + R(0, 70), V[i % 4]); ['sol', 'marg', 'abanico', 'cinco', 'tulipan', 'marg', 'sol'].forEach((k, i) => con(80 + i * 123, 120 + (i % 2) * 22, k, .66, 86 + i * 123, H + 14)) }
  if (cual[0] == 'a' && cual != 'abajo') { const L = cual == 'arriba1'; for (let i = 0; i < 11; i++) { const v = i * 36; p.tongue(L ? v : W - v, -14, 1.57 + (L ? -.35 : .35) + R(-.25, .25), 175 - i * 10 + R(-12, 12), 40, { ...HOJA, blur: 1.1, c0: '#0c3a24', c1: i % 3 ? '#2f8a4c' : '#5fa552' }, .1) } } }) }
// The bird, without its eyes: the app draws them live. It and its hats share a 520 by 420 box that goes at (82, 132) in the menu and (942, 132) in the pause.
// tail, lower tail, body, belly, head, wing, feathers
const PLUMAS = {
  naranja: [['#e63a20', '#ff6a34'], ['#c62a1c', '#f04a2a'], ['#ff5426', '#ff9a2c'], '#ffd84a', ['#ff4a22', '#ff7a2c'], ['#f23a1e', '#b81f1c'], '#ffb27a'],
  azul: [['#2a63d8', '#5a9bff'], ['#1f4bb0', '#3d7cf0'], ['#2f7cf0', '#6cc0ff'], '#fff0c0', ['#2a6cec', '#5aa8ff'], ['#2456cf', '#173a96'], '#a9d0ff'],
  rosa: [['#e03a86', '#ff8ab8'], ['#b82a72', '#ea5a9c'], ['#ff5a9c', '#ffb0a8'], '#fff0c8', ['#ff4a92', '#ff8ab4'], ['#d62f7c', '#9c1f6a'], '#ffc4dc'],
  verde: [['#e23a2a', '#ffb02a'], ['#1f7ad0', '#4ab0f0'], ['#28b04e', '#a4e23e'], '#ffe14a', ['#1fa548', '#7ad644'], ['#1178c8', '#0d4f96'], '#ffe14a'],
  morado: [['#6a3ad8', '#a07cff'], ['#5228b0', '#7c50e8'], ['#7a4cf0', '#c49aff'], '#ffd9a0', ['#6e40ea', '#a47cff'], ['#5a2cc4', '#3a1a90'], '#d4c0ff'],
}
const pajaro = color => recorte(520, 420, 2, '', p => { const [t1, t2, body, belly, head, wing, lines] = PLUMAS[color], bx = 290, by = 290, G = { rim: .35, grain: 9 }, B = { ...G, blur: 1.6 }, two = c => ({ c0: c[0], c1: c[1] })
  p.tongue(bx - 50, by + 14, 2.86, 232, 58, { ...B, ...two(t1) }, .15, .7); p.tongue(bx - 50, by + 26, 2.7, 190, 44, { ...B, ...two(t2) }, .15, .7)
  p.oval(bx, by + 8, 122, 88, { ...B, ...two(body) }, -.32); p.oval(bx + 30, by + 58, 74, 44, { ...G, blur: 16, c0: belly, a: .95 }, -.3); p.oval(bx + 88, by - 62, 74, 72, { ...B, ...two(head) })
  p.tongue(bx + 34, by - 14, 2.86, 196, 104, { ...B, blur: 1.4, ...two(wing) }, .2, .3); for (let i = 0; i < 4; i++) p.line([[bx - 10 - i * 26, by - 2 + i * 12], [bx - 60 - i * 20, by + 14 + i * 8], [bx - 112 - i * 10, by + 28 + i * 5]], 1.6, .8, { ...G, blur: .8, c0: lines })
  p.tongue(bx + 146, by - 66, -.12, 66, 38, { ...B, c0: '#ffb81e', c1: '#ffe24a' }, .05, .9); for (const s of [10, 44]) p.line([[bx + s, by + 90], [bx + s + 2, by + 100], [bx + s + 4, by + 112]], 3, 3, { ...G, blur: .8, c0: '#6b2a18' }) })
// Hats, already sitting on the bird's head, a little to one side.
const sombrero = cual => recorte(520, 420, 2, '', p => { const G = { rim: .3, grain: 9, blur: 1.1 }, X = 372, Y = 172, T = -.09
  const at = (x, y) => [X + x * Math.cos(T) - y * Math.sin(T), Y + x * Math.sin(T) + y * Math.cos(T)]
  const cut = (path, c0, c1, o = {}, y0 = -120, y1 = 20) => p.dab(c => { c.translate(X, Y); c.rotate(T); path(c) }, [X - 150, Y - 160, X + 150, Y + 50], { ...G, c0, c1, from: at(0, y0), to: at(0, y1), ...o })
  const disc = (x, y, rx, ry, c0, c1, o = {}) => cut(c => c.ellipse(x, y, rx, ry, 0, 0, 7), c0, c1, o, y - ry, y + ry)
  const band = (w0, w1, y0, y1, c0, c1, sag = 11) => cut(c => { c.moveTo(-w0, y0); c.quadraticCurveTo(0, y0 + sag * 2, w0, y0); c.lineTo(w1, y1); c.quadraticCurveTo(0, y1 + sag * 2, -w1, y1); c.closePath() }, c0, c1, {}, y0, y1 + sag)
  if (cual == 'paja') { disc(0, 0, 118, 23, '#f9dc84', '#d79a34'); for (let i = 0; i < 4; i++) cut(c => { c.ellipse(0, 0, 106 - i * 13, 19 - i * 2.6, 0, 0, 7); c.ellipse(0, 0, 104.4 - i * 13, 17.8 - i * 2.6, 0, 0, 7, true) }, '#b97a22', '#b97a22', { a: .5, blur: .7 })
    cut(c => { c.moveTo(-57, 0); c.quadraticCurveTo(-54, -58, -34, -68); c.quadraticCurveTo(0, -80, 34, -68); c.quadraticCurveTo(54, -58, 57, 0); c.quadraticCurveTo(0, 22, -57, 0) }, '#fbe496', '#e2a840', {}, -76, 8)
    for (const [y, w] of [[-52, 47], [-40, 51]]) cut(c => { c.moveTo(-w, y); c.quadraticCurveTo(0, y + 18, w, y); c.lineTo(w, y + 1.6); c.quadraticCurveTo(0, y + 20, -w, y + 1.6); c.closePath() }, '#b97a22', '#b97a22', { a: .5, blur: .7 })
    band(55.5, 57, -23, -5, '#e8432e', '#b92a24') }
  if (cual == 'barista') { cut(c => { c.moveTo(-66, 4); c.bezierCurveTo(-84, -40, -44, -70, 0, -68); c.bezierCurveTo(48, -68, 78, -40, 64, 4); c.quadraticCurveTo(0, 22, -66, 4) }, '#9c6a44', '#5c3622', {}, -68, 10)
    for (const x of [-30, 30]) cut(c => { c.moveTo(0, -66); c.quadraticCurveTo(x * 1.5, -44, x * 1.25, 10); c.lineTo(x * 1.25 + 1.8, 10); c.quadraticCurveTo(x * 1.5 + 1.8, -44, 0, -66) }, '#3f2214', '#3f2214', { a: .55, blur: .7 })
    cut(c => { c.moveTo(4, 8); c.quadraticCurveTo(70, -14, 112, 10); c.quadraticCurveTo(116, 20, 98, 20); c.quadraticCurveTo(50, 12, 6, 20); c.closePath() }, '#6e4229', '#3f2214', {}, -6, 20)
    disc(0, -68, 8, 6, '#7a4c30', '#5c3622'); disc(4, -26, 23, 23, '#fff6e4', '#f0dcb8'); cut(c => { c.translate(4, -26); c.rotate(.5); c.ellipse(0, 0, 9.5, 14, 0, 0, 7) }, '#7a4526', '#4a2614', {}, -40, -12)
    cut(c => { c.translate(4, -26); c.rotate(.5); c.moveTo(-1.4, -13); c.quadraticCurveTo(6, -4, -1, 0); c.quadraticCurveTo(-7, 5, 1, 13); c.lineTo(3, 12); c.quadraticCurveTo(-4, 5, 1.6, 1); c.quadraticCurveTo(9, -5, 1.4, -13) }, '#f3dfba', '#f3dfba', { blur: .6 }) }
  if (cual == 'bruja') { disc(0, 0, 114, 20, '#5b3f96', '#2a1850')
    cut(c => { c.moveTo(-58, 0); c.quadraticCurveTo(-34, -54, -26, -92); c.quadraticCurveTo(-34, -112, -74, -112); c.quadraticCurveTo(-26, -146, 6, -108); c.quadraticCurveTo(28, -62, 58, 0); c.quadraticCurveTo(0, 22, -58, 0) }, '#6a4cae', '#33205e', {}, -130, 10)
    band(48, 57, -25, -4, '#ff9a2c', '#ee6a1a'); cut(c => { c.roundRect(-15, -17, 30, 25, 4); c.roundRect(-8, -10, 16, 11, 2) }, '#ffe88a', '#f4b52e', { rule: 1 }, -17, 8); cut(c => c.roundRect(-8, -10, 16, 11, 2), '#33205e', '#33205e', { blur: .7 }) }
  if (cual == 'navidad') { cut(c => { c.moveTo(-58, 2); c.bezierCurveTo(-56, -60, -20, -98, 14, -92); c.bezierCurveTo(52, -84, 60, -40, 58, 2); c.closePath() }, '#ff5a48', '#d3202c', {}, -94, 4)
    cut(c => { c.moveTo(18, -91); c.bezierCurveTo(-30, -116, -88, -92, -100, -48); c.lineTo(-82, -40); c.bezierCurveTo(-66, -66, -44, -62, -30, -50); c.closePath() }, '#f2402f', '#b81a28', {}, -106, -44)
    for (let i = 0; i < 9; i++) disc(-60 + i * 15, 4 + Math.sin(i / 8 * Math.PI) * 6, 17, 15, '#ffffff', '#e4ebf2', { blur: 2 }); disc(-93, -36, 21, 21, '#ffffff', '#dfe7f0', { blur: 2 }) }
  if (cual == 'loro') { [[-2.72, 92, '#1f7ad0', '#5ac0ff'], [-2.42, 108, '#1fa548', '#9ae04a'], [-2.1, 118, '#ffb81e', '#ffe85a'], [-1.78, 112, '#ff7a1e', '#ffb03a'], [-1.46, 94, '#e02a2a', '#ff6a4a']].forEach(([a, l, c0, c1]) => p.tongue(368, 184, a, l, 34, { ...G, c0, c1 }, .35, .4)) }
  if (cual == 'corona') { cut(c => { c.moveTo(-56, 2); c.lineTo(-66, -62); c.lineTo(-35, -34); c.lineTo(0, -82); c.lineTo(35, -34); c.lineTo(66, -62); c.lineTo(56, 2); c.quadraticCurveTo(0, 24, -56, 2) }, '#ffe96e', '#f0a11e', {}, -80, 12)
    band(57, 56, -12, 2, '#f7b52c', '#d9861a'); for (const [x, y, r] of [[-66, -64, 8], [0, -85, 9], [66, -64, 8]]) disc(x, y, r, r, '#fff6b8', '#ffc93a'); for (const [x, c] of [[-32, '#2f9af0'], [0, '#f0364a'], [32, '#35b45a']]) disc(x, x ? 2 : 6, 7.5, 7.5, '#ffffff', c) } })
// Airbrush behind, crisp cut-out plants in front, and a bird. n = open flowers, 0 to 10.
function jardin(n, wide, zoom = 1, bare = wide) { const m = n == 0 ? 'noche' : n < 4 ? 'tarde' : 'dia', W = wide ? 1728 : 760, H = 1080, ox = wide ? 860 : 0, K = wide ? 1.12 : 1, X = x => ox + 380 + (x - 380) * K, p = Painter(W, H, 29, wide ? 1.5 : zoom), { R, pick } = p, G = { rim: .35, grain: 9 }
  p.sky(['#1f7446', '#b9d8a0', '#4f9a62', '#1f6a45'], (x, y) => y / H, 8)
  for (const [x, y, r, c, b] of [[90, 70, 230, '#1f7a48', 60], [720, 120, 190, '#ffc12e', 60], [440, 270, 180, '#fdeee6', 70], [560, 330, 150, '#f6c9cf', 60], [250, 420, 170, '#9cc7e6', 60], [80, 520, 180, '#1f7a48', 55], [700, 560, 200, '#12502f', 60], [420, 640, 190, '#5fae5c', 60], [150, 830, 200, '#0e4a30', 60], [560, 900, 220, '#1d6a3c', 60], [350, 90, 110, '#3f8f4a', 40], [600, 470, 90, '#fff4ea', 40]]) p.oval(X(x), y, r * K, r * .8, { ...G, blur: b, c0: c, a: .85 })
  if (wide) for (const [x, y, r, c] of [[180, 180, 420, '#1f7446'], [560, 330, 330, '#2a8450'], [120, 620, 300, '#155c38'], [520, 660, 260, '#3f9a55'], [820, 300, 200, '#8fc08a'], [300, 960, 380, '#0e4a30'], [800, 900, 260, '#1d6a3c']]) p.oval(x, y, r, r * .7, { ...G, blur: 80, c0: c, a: .9 })
  const fern = (x, y, a, l, c, w = 2.6) => { const ex = x + Math.cos(a) * l, ey = y + Math.sin(a) * l, k = 13; p.line([[x, y], [(x + ex) / 2 + 12, (y + ey) / 2], [ex, ey]], w, 1, { ...G, blur: .8, c0: c }); for (let i = 2; i < k; i++) for (const s of [-1, 1]) { const t = i / k; p.tongue(x + (ex - x) * t + 12 * 2 * t * (1 - t), y + (ey - y) * t, a + s * .95, l * .34 * (1.15 - t), 8, { ...G, blur: .7, c0: c }, .2) } }
  const spray = (x, y, l, c) => { for (let i = 0; i < 15; i++) { const a = -Math.PI * i / 14; p.line([[x, y], [x + Math.cos(a) * l * .5, y + Math.sin(a) * l * .5 - 5], [x + Math.cos(a) * l, y + Math.sin(a) * l]], 1.8, 1, { ...G, blur: .7, c0: c }) } }
  for (let i = 0; i < (wide ? 28 : 12); i++) p.tongue(R(0, W), R(520, 760), -1.57 + R(-.7, .7), R(150, 260), R(36, 66), { ...G, blur: R(5, 12), c0: pick(['#0f4d30', '#1f7a48', '#3f9450', '#8fb84a']), c1: pick(['#2f8a4c', '#a8cf6a', '#1c6b45']) }, .3)
  for (const q of [[40, 640, -1.3, 230, '#2f7d4c'], [130, 620, -1.7, 200, '#6fae5c'], [715, 640, -1.8, 250, '#0d3f28'], [640, 650, -1.4, 190, '#7fb85a']]) fern(X(q[0]), ...q.slice(1))
  if (wide) for (const q of [[60, 1100, -1.35, 250, '#5fa552'], [190, 1110, -1.7, 270, '#0d3f28'], [330, 1100, -1.4, 230, '#8fc060'], [470, 1110, -1.75, 280, '#2f7d4c'], [640, 1100, -1.4, 260, '#0d3f28']]) fern(...q)
  for (const q of [[70, 440, 74, '#1d6a44'], [690, 380, 70, '#155236']]) spray(X(q[0]), ...q.slice(1))
  if (wide) for (const q of [[250, 980, 84, '#cfe39a'], [560, 980, 90, '#155236'], [90, 940, 70, '#155236']]) spray(...q)
  for (const [x, y, a, l] of [[560, -20, 1.9, 170], [610, -20, 1.4, 190], [670, -20, 1.0, 170], [520, -20, 2.4, 120]]) p.tongue(X(x), y, a, l, 40, { ...G, blur: 1.2, c0: '#0c3a24', c1: '#2f8a4c' }, .1)
  // a quiet bed, so nothing competes with the ten flowers
  for (const [x, y, rx, ry, c, a] of [[380, 760, 420, 210, '#0f4a30', .8], [380, 1040, 460, 150, '#0a3824', .9]]) p.oval(X(x), y, rx * K, ry, { ...G, blur: 60, c0: c, a })
  for (const [x, y, a, l] of [[60, 1100, -1.75, 300], [170, 1110, -1.35, 330], [310, 1100, -1.7, 300], [450, 1110, -1.4, 330], [590, 1100, -1.75, 310], [710, 1110, -1.45, 330]]) fern(X(x), y, a, l, '#17603a', 3)
  // ten flowers in two rows of five: they close from the last one back
  const kinds = ['sol', 'tulipan', 'marg', 'cinco', 'abanico', 'marg', 'cinco', 'sol', 'abanico', 'tulipan'], lift = [0, -16, 6, -12, 4, 6, -8, 8, -14, 0], y0 = wide ? 680 : 650, dy = wide ? 184 : 172
  const F = kinds.map((k, i) => [92 + (i % 5) * 144, y0 + (i / 5 | 0) * dy + lift[i], k, { sol: 74, tulipan: 60, marg: 68, cinco: 66, abanico: 62 }[k] * (wide ? 1.1 : 1)])
  const J = F.map(() => [R(-24, 24), R(-12, 12), Array.from({ length: 30 }, () => [R(-.05, .05), R(.88, 1.06)])])
  F.forEach(([x, y], i) => p.line([[X(x) + J[i][0], 1110], [X(x) + J[i][1], (y + 1110) / 2], [X(x), y + 20]], 4, 3, { ...G, blur: .9, c0: '#1d6a3c', c1: '#7fbf55' }))
  F.forEach(([x, y], i) => { for (const [d, s] of i < 5 ? [[96, i % 2 ? 1 : -1]] : [[104, 1], [128, -1], [190, i % 2 ? 1 : -1]]) p.tongue(X(x) + J[i][1] * d / 230, y + d, -1.57 + s * .95, i < 5 ? 48 : 74, i < 5 ? 17 : 26, { ...G, blur: 1.1, c0: '#2a7a42', c1: '#8cc85e' }, .2, .15) })
  if (!bare) F.forEach(([x, y, k, r], i) => flor(p, X(x), y, i < n ? k : 'capullo', r, J[i][2])) // the app draws them loose on top, so they can be pulled out
  // only the bird's branch: the bird is a loose piece, so it can hop, change color and wear hats
  p.line([[ox + 250, 550], [ox + 390, 518], [ox + 560, 540]], 6, 3, { ...G, blur: 1, c0: '#0c3324', c1: '#3b7a40' })
  if (TONO[m]) p.grade(...TONO[m])
  return p.canvas() }
