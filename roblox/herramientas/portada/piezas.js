/* Piezas sueltas para las escenas: caras exageradas, muñecos, billetes, estrellas y cintas
   de viento. Todo sale de las mismas formas básicas que usa el arte de los juegos y mira
   a −Z con el suelo en y = 0, como `Make`. */
import { azar } from './lienzo.js';

const RAD = Math.PI / 180;
export const TINTA = '#231c33';

// ------------------------------------------------------------------ matrices de 3×3 por filas
const por = (a, b) => [0, 3, 6].flatMap((f) => [0, 1, 2].map((c) => a[f] * b[c] + a[f + 1] * b[c + 3] + a[f + 2] * b[c + 6]));
const aplica = (a, v) => [0, 3, 6].map((f) => a[f] * v[0] + a[f + 1] * v[1] + a[f + 2] * v[2]);
export function rota([x, y, z]) { // = CFrame.Angles
  const [a, b, c] = [x, y, z].map((g) => g * RAD), s = Math.sin, k = Math.cos;
  return por(por([1, 0, 0, 0, k(a), -s(a), 0, s(a), k(a)], [k(b), 0, s(b), 0, 1, 0, -s(b), 0, k(b)]), [k(c), -s(c), 0, s(c), k(c), 0, 0, 0, 1]);
}
/* forma, tamaño, posición, color, { r: giro, mat, t } */
export const P = (f, z, p, c, o = {}) => ({ f, z, m: [...p, ...rota(o.r || [0, 0, 0])], c, mat: o.mat, t: o.t, n: o.n });
/* Coloca un grupo de piezas dentro de otro. */
export function pon(piezas, { en = [0, 0, 0], r = [0, 0, 0], k = 1, eje = [0, 0, 0] } = {}) {
  const R = rota(r);
  return piezas.map((p) => {
    const q = aplica(R, [0, 1, 2].map((i) => (p.m[i] - eje[i]) * k));
    return { ...p, color: undefined, z: p.z.map((x) => x * k), m: [...q.map((x, i) => x + eje[i] + en[i]), ...por(R, p.m.slice(3))] };
  });
}
export const pinta = (piezas, cambia) => piezas.map((p, i) => ({ ...p, color: undefined, ...cambia(p, i) }));

// ------------------------------------------------------------------ caras
const casi = (a, b, m = 0.012) => Math.abs(a - b) < m;
const esOjo = (p) => p.f === 'b' && casi(p.z[0] / p.z[1], 0.55 / 0.85) && casi(p.z[2] / p.z[1], 0.2 / 0.85, 0.04) && (p.c === TINTA || p.mat === 'Neon');
const esBrillo = (p) => p.f === 'b' && casi(p.z[0] / p.z[1], 0.22 / 0.28) && casi(p.z[2] / p.z[1], 0.12 / 0.28, 0.06) && p.c === '#ffffff';

/* Ojos que ya trae un modelo: dónde están y cuánto miden (1 = tamaño normal). */
export function ojosDe(piezas) {
  return piezas.filter(esOjo).map((p) => ({ x: p.m[0], y: p.m[1], z: p.m[2], k: p.z[1] / 0.85, lado: Math.sign(p.m[0]) || 1 }));
}
/* Cambia los ojos del modelo por otros: `hace(ojo)` devuelve piezas centradas en el origen. */
export function conOjos(piezas, hace, extra = []) {
  const ojos = ojosDe(piezas), nuevas = [...ojos.flatMap((o) => pon(hace(o), { en: [o.x + (o.dx || 0), o.y, o.z], k: o.k })), ...(typeof extra === 'function' ? extra(ojos) : extra)];
  return [...piezas.filter((p) => !esOjo(p) && !esBrillo(p)), ...nuevas.map((p) => ({ ...p, cabeza: true }))];
}
/* Gira sólo la cabeza, por el cuello. `ref` = el modelo de antes de cambiarle los ojos. */
export function cabecea(piezas, r, ref = piezas) {
  const o = ojosDe(ref)[0]; if (!o) return piezas;
  const { k, y, z } = o, suya = (p) => p.cabeza || (p.z[2] < 3 * k && p.m[1] > y - 1.4 * k && p.m[2] < z + 2.6 * k);
  const eje = [0, y - 1.2 * k, z + 2.2 * k];
  return piezas.flatMap((p) => (suya(p) ? pon([p], { r, eje }) : [p]));
}

/* Ojo mareado: disco blanco con espiral. `d` diámetro, `v` vueltas, `giro` de partida. */
export function espiral({ d = 1.5, v = 2.1, giro = 0, grosor = 0.17, color = TINTA, fondo = '#ffffff', borde = 0.13, sentido = 1 } = {}) {
  const l = [];
  if (borde) l.push(P('c', [0.2, d + borde * 2, d + borde * 2], [0, 0, 0.0], TINTA, { r: [0, 90, 0] }));
  l.push(P('c', [0.3, d, d], [0, 0, -0.06], fondo, { r: [0, 90, 0] }));
  const n = 26, r1 = d / 2 - grosor * 0.35, r0 = 0.02;
  const en = (i) => { const t = i / n, a = (giro * RAD + t * v * Math.PI * 2) * sentido, r = r0 + (r1 - r0) * t; return [Math.cos(a) * r, Math.sin(a) * r]; };
  for (let i = 0; i < n; i++) {
    const [x0, y0] = en(i), [x1, y1] = en(i + 1), largo = Math.hypot(x1 - x0, y1 - y0);
    l.push(P('b', [largo + grosor * 0.75, grosor * (0.7 + 0.45 * (i / n)), 0.12], [(x0 + x1) / 2, (y0 + y1) / 2, -0.23], color, { r: [0, 0, Math.atan2(y1 - y0, x1 - x0) / RAD] }));
  }
  return l;
}
/* Ojo como un plato: blanco enorme y pupila diminuta. */
export function plato({ d = 1.5, alto = 1, pupila = 0.42, mira = [0, 0], iris = null, borde = 0.12 } = {}) {
  const l = [];
  if (borde) l.push(P('c', [0.2, d + borde * 2, d + borde * 2], [0, 0, 0], TINTA, { r: [0, 90, 0] }));
  l.push(P('c', [0.32, d, d], [0, 0, -0.06], '#ffffff', { r: [0, 90, 0] }));
  const [mx, my] = mira;
  if (iris) l.push(P('c', [0.34, pupila * 1.9, pupila * 1.9], [mx, my, -0.09], iris, { r: [0, 90, 0] }));
  l.push(P('c', [0.36, pupila, pupila], [mx, my, -0.12], TINTA, { r: [0, 90, 0] }));
  l.push(P('b', [pupila * 0.36, pupila * 0.36, 0.1], [mx + pupila * 0.2, my + pupila * 0.24, -0.3], '#ffffff'));
  return l;
}
/* Ojo cerrado de alegría: ^ */
export const contento = ({ d = 1.1, grosor = 0.3, color = TINTA } = {}) => [-1, 1].map((s) => P('b', [d * 0.68, grosor, 0.24], [s * d * 0.25, 0, -0.05], color, { r: [0, 0, s * -38] }));
/* Ojo brillante, de dibujos: pupila enorme con dos luces. */
export const brillante = ({ d = 1.25, borde = 0.1 } = {}) => [
  P('c', [0.2, d + borde * 2, d + borde * 2], [0, 0, 0], TINTA, { r: [0, 90, 0] }), P('c', [0.32, d, d], [0, 0, -0.06], '#ffffff', { r: [0, 90, 0] }),
  P('c', [0.34, d * 0.74, d * 0.74], [0, -d * 0.05, -0.09], TINTA, { r: [0, 90, 0] }),
  P('c', [0.3, d * 0.3, d * 0.3], [-d * 0.13, d * 0.14, -0.15], '#ffffff', { r: [0, 90, 0] }), P('c', [0.3, d * 0.15, d * 0.15], [d * 0.14, -d * 0.16, -0.15], '#ffffff', { r: [0, 90, 0] }),
];
/* Ojo triste: párpado caído hacia fuera y una lágrima. */
export const triste = ({ d = 1.3, lado = 1, color, lagrima = true } = {}) => [
  ...plato({ d, pupila: 0.56, mira: [0, -d * 0.12], borde: 0.1 }),
  ...pon([P('b', [d * 1.25, d * 0.62, 0.34], [0, d * 0.42, -0.14], color), P('b', [d * 1.25, 0.12, 0.36], [0, d * 0.12, -0.15], TINTA)], { r: [0, 0, lado * -20] }),
  ...(lagrima ? [P('o', [0.42, 0.42, 0.42], [lado * d * 0.3, -d * 0.62, -0.3], '#6fd6ff', { mat: 'Brillante' })] : []),
];
/* Boca abierta sobre una cara: (0,0) es el centro del hueco. */
export function boca({ w = 1.4, h = 1, lengua = true, dientes = true, fuera = 0, marco = 0.1, dentro = '#5b1230', rosa = '#ff6f91' } = {}) {
  const l = [];
  if (marco) l.push(P('b', [w + marco * 2, h + marco * 2, 0.16], [0, 0, 0], TINTA));
  l.push(P('b', [w, h, 0.2], [0, 0, -0.03], dentro));
  if (dientes) l.push(P('b', [w * 0.8, h * 0.2, 0.16], [0, h / 2 - h * 0.1, -0.09], '#ffffff'));
  if (lengua) l.push(P('b', [w * 0.62, h * 0.42 + fuera, 0.24], [0, -h / 2 + h * 0.21 - fuera / 2, -0.1 - (fuera ? 0.06 : 0)], rosa));
  if (lengua && fuera) l.push(P('b', [0.08, (h * 0.42 + fuera) * 0.72, 0.06], [0, -h / 2 + h * 0.25 - fuera / 2, -0.28], '#d9476d'));
  return l;
}
/* Mandíbula abierta para un cuadrúpedo del juego: se deduce de dónde tiene los ojos.
   Parte la cabeza en dos, como en los juguetes: paladar, dientes, lengua y quijada. */
export function fauces(piezas, { abre = 26, lengua = 1, color = null, dientes = true, ancho = 2.5 } = {}) {
  const o = ojosDe(piezas)[0], k = o.k, y = o.y / k - 0.2 - 1.2, cara = o.z / k + 0.03;
  const c = color || piezas.find((p) => p.f === 'b' && casi(p.z[0] / k, 2.8) && casi(p.z[1] / k, 2.4))?.c || '#ff9eb5';
  const oscuro = '#4a0d28';
  const baja = pon([
    P('b', [ancho, 0.6, 2.2], [0, -0.3, -1.1], c),
    P('b', [ancho - 0.36, 0.12, 2.0], [0, 0.02, -1.06], oscuro),
    ...(dientes ? [-0.75, 0.75].map((x) => P('b', [0.34, 0.3, 0.26], [x, 0.14, -2.04], '#ffffff')) : []),
    P('b', [1.3, 0.26, 1.9 + lengua * 0.3], [0, 0.18, -1.2 - lengua * 0.15], '#ff6f91'),
    ...(lengua ? [P('b', [1.3, 0.3 + lengua * 0.85, 0.28], [0, 0.16 - lengua * 0.42, -2.3 - lengua * 0.18], '#ff6f91'), P('b', [0.1, 0.14 + lengua * 0.6, 0.08], [0, 0.1 - lengua * 0.36, -2.46 - lengua * 0.18], '#d9476d')] : []),
  ], { r: [-abre, 0, 0] });
  const hueco = 2.2 * Math.tan(abre * RAD);
  return pon([
    ...baja,
    P('b', [ancho - 0.3, hueco + 0.5, 1.2], [0, -hueco * 0.35, -0.5], oscuro),
    P('b', [ancho - 0.3, 0.1, 2.0], [0, -0.03, -1.06], oscuro),
    ...(dientes ? [P('b', [0.95, 0.34, 0.26], [0, -0.16, -2.02], '#ffffff'), P('b', [0.05, 0.34, 0.05], [0, -0.16, -2.16], '#c9c4d6')] : []),
  ].map((p) => ({ ...p })), { en: [0, y * k, (cara + 2.2) * k], k });
}
export const ceja = (w, h, x, y, z, giro, color = TINTA) => P('b', [w, h, 0.26], [x, y, z], color, { r: [0, 0, giro] });

/* Corona de estrellitas alrededor de la cabeza. */
export function corona({ r = 2, y = 5, n = 5, d = 0.8, desde = 0, inclina = 14, color = '#ffe14c', z = 0 } = {}) {
  const l = [];
  for (let i = 0; i < n; i++) {
    const a = ((i + desde) / n) * Math.PI * 2;
    l.push(P('e', [d, d, d * 0.42], [Math.cos(a) * r, 0, Math.sin(a) * r], i % 2 ? '#fff6b8' : color, { r: [0, 0, (i * 47) % 72], mat: 'Estrella' }));
  }
  return pon(l, { en: [0, y, z], r: [inclina, 0, inclina * 0.6] });
}

// ------------------------------------------------------------------ dinero
/* El símbolo $ con cajitas (1 de alto, mirando arriba). */
function dolar(color, k = 1, y = 0) {
  const s = [[0, 0.36, 0.5, 0.13], [-0.2, 0.2, 0.13, 0.3], [0, 0.02, 0.5, 0.13], [0.2, -0.17, 0.13, 0.3], [0, -0.34, 0.5, 0.13], [0, 0, 0.1, 1.05]];
  return s.map(([x, z, w, h]) => P('b', [w * k, 0.05 * k, h * k], [x * k, y, -z * k], color, { mat: 'Mate' }));
}
export const billete = () => [
  P('b', [2.4, 0.07, 1.2], [0, 0, 0], '#2fae52'), P('b', [2.14, 0.09, 0.96], [0, 0, 0], '#8df09a'), P('b', [1.94, 0.1, 0.78], [0, 0, 0], '#3fc463'),
  P('c', [0.12, 0.7, 0.7], [0, 0, 0], '#d8ffd0', { r: [0, 0, 90] }), ...dolar('#1f8a3d', 0.52, 0.07), ...pon(dolar('#1f8a3d', 0.52, 0.07), { r: [180, 0, 0] }),
];
export const fajo = (alto = 0.7) => [
  ...[0, 1, 2, 3].flatMap((i) => [P('b', [2.4 - (i % 2) * 0.05, alto / 4 - 0.015, 1.2 - (i % 2) * 0.04], [(i % 2) * 0.03, alto * (i + 0.5) / 4, 0], i % 2 ? '#8be79a' : '#35b558')]),
  P('b', [2.12, 0.04, 0.94], [0, alto + 0.01, 0], '#8df09a'), P('b', [1.92, 0.05, 0.76], [0, alto + 0.01, 0], '#3fc463'),
  P('b', [0.62, alto + 0.06, 1.26], [0, alto / 2, 0], '#fff3c4'), ...dolar('#1f8a3d', 0.56, alto + 0.06),
];

// ------------------------------------------------------------------ muñecos
/* Figura cuadrada propia: cabezona, de juguete. Los brazos y piernas giran desde su eje. */
export function muneco(o = {}) {
  const { piel = '#ffcf9e', pelo = '#5b3218', ropa = '#ff7a1f', ropa2 = '#ffffff', pantalon = '#2b3a67', zapato = '#ffffff', peinado = 'puas', gesto = 'risa', mira = [0, 0] } = o;
  const l = [], cadera = 1.55, hombro = 3.15;
  const pierna = (s, r) => pon([P('b', [0.95, 1.2, 1.0], [0, -0.6, 0], pantalon), P('b', [1.02, 0.5, 1.35], [0, -1.32, -0.14], zapato), P('b', [1.04, 0.16, 1.37], [0, -1.5, -0.14], TINTA)], { en: [s * 0.53, cadera, 0], r });
  const brazo = (s, r) => pon([P('b', [0.8, 0.95, 0.86], [0, -0.38, 0], ropa), P('b', [0.72, 0.95, 0.78], [0, -1.2, 0], piel), P('b', [0.84, 0.6, 0.86], [0, -1.7, 0], piel)], { en: [s * 1.45, hombro - 0.1, 0], r });
  l.push(...pierna(-1, o.piernaI || [0, 0, 0]), ...pierna(1, o.piernaD || [0, 0, 0]));
  l.push(P('b', [2.05, 1.8, 1.2], [0, cadera + 0.85, 0], ropa), P('b', [2.09, 0.4, 1.24], [0, cadera + 0.62, 0], ropa2), P('b', [1.1, 0.24, 1.1], [0, hombro + 0.2, 0], piel));
  l.push(...brazo(-1, o.brazoI || [0, 0, -10]), ...brazo(1, o.brazoD || [0, 0, 10]));
  const c = [P('b', [2.5, 2.2, 2.1], [0, 1.1, 0], piel)], f = -1.06; // cabeza: suelo en su barbilla
  const pelos = {
    puas: [P('b', [2.66, 0.62, 2.28], [0, 2.2, 0.03], pelo), P('b', [2.62, 1.2, 0.5], [0, 1.6, 0.92], pelo), ...[-0.95, -0.32, 0.32, 0.95].map((x, i) => P('b', [0.6, 0.85, 0.7], [x, 2.6 + (i % 2) * 0.18, -0.55 + (i % 2) * 0.3], pelo, { r: [-22, 0, -x * 16] })), ...[-0.6, 0.1, 0.75].map((x) => P('b', [0.62, 0.8, 0.6], [x, 2.62, 0.5], pelo, { r: [18, 0, -x * 14] })), P('b', [0.8, 0.42, 0.2], [-0.72, 1.92, f - 0.06], pelo, { r: [0, 0, 10] }), P('b', [0.8, 0.36, 0.2], [0.5, 1.96, f - 0.06], pelo, { r: [0, 0, -8] })],
    coletas: [P('b', [2.68, 0.7, 2.3], [0, 2.16, 0.04], pelo), P('b', [2.64, 1.5, 0.55], [0, 1.45, 0.94], pelo), P('b', [2.6, 0.4, 0.24], [0, 1.95, f - 0.06], pelo), ...[-1, 1].flatMap((s) => [P('b', [0.4, 0.42, 0.5], [s * 1.5, 1.95, 0.25], '#ffe14c'), P('b', [0.72, 1.7, 0.78], [s * 1.95, 1.2, 0.3], pelo, { r: [0, 0, s * 20] }), P('b', [0.5, 0.6, 0.56], [s * 2.3, 0.25, 0.3], pelo, { r: [0, 0, s * 20] })])],
    gorra: [P('b', [2.66, 1.0, 2.26], [0, 2.1, 0.02], ropa), P('b', [2.3, 0.3, 1.9], [0, 2.7, 0.05], ropa), P('b', [2.3, 0.22, 1.2], [0, 1.75, f - 0.5], ropa2, { r: [-6, 0, 0] }), P('b', [0.4, 0.22, 0.4], [0, 2.92, 0.05], ropa2), P('b', [2.62, 0.9, 0.5], [0, 1.35, 0.9], pelo), ...[-1, 1].map((s) => P('b', [0.2, 0.8, 0.7], [s * 1.3, 1.25, -0.35], pelo))],
    moño: [P('b', [2.66, 0.66, 2.28], [0, 2.18, 0.03], pelo), P('b', [2.62, 1.7, 0.52], [0, 1.35, 0.92], pelo), ...[-1, 1].map((s) => P('b', [0.3, 1.7, 1.2], [s * 1.32, 1.35, 0.35], pelo)), P('b', [1.2, 1.0, 1.1], [0, 2.95, 0.3], pelo), P('b', [1.7, 0.42, 0.24], [-0.4, 1.96, f - 0.06], pelo, { r: [0, 0, 7] }), P('b', [0.9, 0.46, 0.22], [0.8, 2.0, f - 0.06], pelo, { r: [0, 0, -14] })],
  };
  c.push(...(pelos[peinado] || pelos.puas));
  const [mx, my] = mira;
  if (gesto === 'asombro') {
    for (const s of [-1, 1]) c.push(...pon(plato({ d: 0.86, pupila: 0.36, mira: [mx * 0.2, my * 0.2], borde: 0.07 }), { en: [s * 0.58, 1.22, f], k: 1 }), ceja(0.6, 0.16, s * 0.6, 1.83, f - 0.12, s * -10, pelo));
    c.push(...pon(boca({ w: 0.7, h: 0.72, dientes: false, marco: 0.06 }), { en: [0, 0.42, f] }));
  } else {
    const bravo = gesto === 'decidido';
    for (const s of [-1, 1]) {
      c.push(P('b', [0.42, 0.66, 0.16], [s * 0.6 + mx * 0.1, 1.16, f], TINTA), P('b', [0.17, 0.2, 0.1], [s * 0.6 + mx * 0.1 + 0.08, 1.34, f - 0.07], '#ffffff'));
      c.push(ceja(0.66, 0.17, s * 0.6, bravo ? 1.62 : 1.78, f - 0.1, bravo ? s * 20 : s * -8, pelo));
    }
    c.push(...pon(boca({ w: bravo ? 1.0 : 1.05, h: bravo ? 0.44 : 0.6, lengua: !bravo, marco: 0.06 }), { en: [0, 0.46, f] }));
  }
  l.push(...pon(c, { en: [0, hombro + 0.3, 0], r: o.cabeza || [0, 0, 0] }));
  return l;
}

// ------------------------------------------------------------------ cintas (viento, estelas)
const luz = (h) => { const n = parseInt(h.slice(1), 16); return [n >> 16, (n >> 8) & 255, n & 255].map((v) => { const x = v / 255; return x <= 0.04045 ? x / 12.92 : Math.pow((x + 0.055) / 1.055, 2.4); }); };
/* Banda que pasa por `puntos`, con el ancho hacia `alto`. Se desvanece por las puntas. */
export function cinta({ puntos, ancho = 1, alto = [0, 1, 0], color = '#ffffff', fin = null, alfa = 0.8, fuerza = 1, capa, suma = false, afila = [0.15, 0.15] }) {
  const a = luz(color), b = luz(fin || color), n = puntos.length, ps = [], cs = [];
  puntos.forEach((p, i) => {
    const t = i / (n - 1), k = Math.min(1, t / Math.max(1e-3, afila[0]), (1 - t) / Math.max(1e-3, afila[1]));
    const w = (typeof ancho === 'function' ? ancho(t) : ancho) * (0.25 + 0.75 * Math.sqrt(Math.max(0, k)));
    const col = a.map((x, j) => (x + (b[j] - x) * t) * fuerza), v = (typeof alfa === 'function' ? alfa(t) : alfa) * k;
    ps.push(p.map((x, j) => x + alto[j] * w / 2), p.map((x, j) => x - alto[j] * w / 2)); cs.push([...col, v], [...col, v]);
  });
  return { puntos: ps, colores: cs, capa, suma };
}
/* Remolino alrededor de un eje vertical: el viento de lo que gira. */
/* `sale` = altura sobre `en` a lo largo del eje inclinado (dónde está el cuerpo de la peonza). */
export function remolino({ en, r = 3, sube = 1, sale = 0, vueltas = 0.7, desde = 0, crece = 0, inclina = [0, 0, 0], pasos = 48, ...o }) {
  const R = rota(inclina), puntos = [];
  for (let i = 0; i < pasos; i++) {
    const t = i / (pasos - 1), a = (desde + vueltas * t) * Math.PI * 2, q = r + crece * t;
    puntos.push(aplica(R, [Math.cos(a) * q, sale + sube * t, Math.sin(a) * q]).map((x, j) => x + en[j]));
  }
  return cinta({ puntos, alto: aplica(R, [0, 1, 0]), ...o });
}
/* Trozos sueltos que salen volando de un punto. */
export function trozos({ en, n = 20, r = [2, 6], d = [0.2, 0.7], colores, semilla = 1, cono = null, forma = 'b', mat }) {
  const a = azar(semilla), l = [];
  for (let i = 0; i < n; i++) {
    const phi = a() * Math.PI * 2, y = cono ? cono[0] + (cono[1] - cono[0]) * a() : a() * 2 - 1, s = Math.sqrt(Math.max(0, 1 - y * y)), q = r[0] + (r[1] - r[0]) * a(), t = d[0] + (d[1] - d[0]) * a() * a();
    l.push(P(forma, forma === 'e' ? [t, t, t * 0.4] : [t, t * (0.6 + a() * 0.6), t], [en[0] + Math.cos(phi) * s * q, en[1] + y * q, en[2] + Math.sin(phi) * s * q], colores[Math.floor(a() * colores.length)], { r: [a() * 180, a() * 180, a() * 180], mat }));
  }
  return l;
}
export { azar };

// ------------------------------------------------------------------ poses de animales del juego
/* Abre las patas de un cuadrúpedo (sus cuatro primeras piezas) o las alas de un pájaro. */
export function despatarra(piezas, { patas = 50, abre = 22, alas = 70 } = {}) {
  return piezas.map((p, i) => {
    if (i < 4 && p.f === 'b' && casi(p.z[0], p.z[2]) && casi(Math.abs(p.m[0]), p.z[0]))
      return pon([p], { r: [(p.m[2] < 0 ? patas : -patas) * (i % 2 ? 1 : 0.8), 0, Math.sign(p.m[0]) * abre], eje: [p.m[0], p.m[1] + p.z[1] / 2, p.m[2]] })[0];
    if (/^Wing/.test(p.n || '')) return pon([p], { r: [0, 0, Math.sign(p.m[0]) * alas], eje: [p.m[0], p.m[1] + p.z[1] / 2, p.m[2]] })[0];
    return p;
  });
}
/* Pico abierto: parte en dos el pico naranja que ya trae el pájaro. */
export function piquiabierto(piezas, abre = 30) {
  return piezas.flatMap((p) => {
    if (p.c !== '#ffa52e' || p.f !== 'b' || p.m[2] > -1 || p.z[2] < p.z[1]) return [p];
    const [w, h, l] = p.z, eje = [p.m[0], p.m[1], p.m[2] + l / 2];
    const mitad = (s) => P('b', [w, h * 0.55, l * 1.15], [p.m[0], p.m[1] + s * h * 0.25, p.m[2]], s > 0 ? '#ffa52e' : '#f08a1c');
    return [...pon([mitad(1)], { r: [abre * 0.35, 0, 0], eje }), ...pon([mitad(-1), P('b', [w * 0.6, h * 0.3, l * 0.95], [p.m[0], p.m[1] + h * 0.1, p.m[2]], '#ff6f91')], { r: [-abre, 0, 0], eje }), P('b', [w * 0.8, h * 0.8, 0.3 * w], [p.m[0], p.m[1], p.m[2] + l * 0.4], '#5b1230')];
  });
}
/* Humo de dibujos: bolas blancas apiñadas en anillo o en montón. */
export function polvo({ en, n = 14, r = 3, d = [0.8, 2], semilla = 2, color = '#ffffff', aplasta = 0.3, arco = [0, 360] }) {
  const a = azar(semilla), l = [];
  for (let i = 0; i < n; i++) {
    const g = (arco[0] + (arco[1] - arco[0]) * ((i + a() * 0.7) / n)) * RAD, q = r * (0.75 + a() * 0.5), t = d[0] + (d[1] - d[0]) * a();
    l.push(P('o', [t, t, t], [en[0] + Math.cos(g) * q, en[1] + t * 0.3 + a() * r * aplasta, en[2] + Math.sin(g) * q], color, { mat: 'Mate' }));
  }
  return l;
}
/* Nube de bolas (centro en el origen). */
export function nube({ w = 5, n = 9, d = [1.6, 2.8], color = '#ffffff', semilla = 3 } = {}) {
  const a = azar(semilla);
  return Array.from({ length: n }, (_, i) => { const x = (i / (n - 1) - 0.5) * w, t = d[0] + (d[1] - d[0]) * (1 - Math.abs(x) / (w * 0.5)) * (0.6 + a() * 0.4); return P('o', [t, t, t], [x, a() * 0.5, (a() - 0.5) * 1.2], color, { mat: 'Mate' }); });
}
/* Revienta un muro de losas (cajas de cara a Z): lo parte en ladrillos y manda a volar los
   que están a menos de `radio` de `en`. Devuelve [los que aguantan, los que vuelan]. */
export function revienta(piezas, { en, radio = 14, trozo = [5, 3.8], hacia = 1, fuerza = 22, semilla = 5, k = [0.45, 1] }) {
  const a = azar(semilla), firmes = [], sueltos = [];
  for (const p of piezas) {
    const nx = Math.max(1, Math.round(p.z[0] / trozo[0])), ny = Math.max(1, Math.round(p.z[1] / trozo[1])), w = p.z[0] / nx, h = p.z[1] / ny;
    for (let i = 0; i < nx; i++) for (let j = 0; j < ny; j++) {
      const x = p.m[0] - p.z[0] / 2 + (i + 0.5) * w, y = p.m[1] - p.z[1] / 2 + (j + 0.5) * h, z = p.m[2];
      const dx = x - en[0], dy = y - en[1], d = Math.hypot(dx, dy), borde = radio * (0.82 + a() * 0.36);
      if (d > borde) { firmes.push(P('b', [w, h, p.z[2]], [x, y, z], p.c)); continue; }
      const q = 1 - d / borde, v = fuerza * (0.35 + 0.65 * a()) * (0.35 + q), t = k[0] + (k[1] - k[0]) * a();
      sueltos.push(P('b', [w * t, h * t, p.z[2] * t], [x + dx * 0.9 * (0.5 + a()) + (a() - 0.5) * 5, Math.max(1, y + dy * 0.8 * (0.5 + a()) + a() * 5), z + hacia * v], p.c, { r: [a() * 180, a() * 180, a() * 180] }));
    }
  }
  return [firmes, sueltos];
}
/* Estela de algo que vuela de un punto a otro en arco. */
export function vuelo(desde, hasta, alto = 3, o = {}) {
  const puntos = Array.from({ length: 30 }, (_, i) => { const t = i / 29; return desde.map((x, j) => x + (hasta[j] - x) * t + (j === 1 ? 4 * alto * t * (1 - t) : 0)); });
  const d = hasta.map((x, j) => x - desde[j]), n = Math.hypot(d[0], d[2]) || 1;
  return cinta({ puntos, ancho: (t) => (o.ancho || 1.4) * (0.3 + 0.7 * t), alto: o.plana ? [-d[2] / n, 0, d[0] / n] : [0, 1, 0], alfa: (t) => (o.alfa || 0.7) * t * t, afila: [0.05, 0.02], color: o.color || '#ffffff', fin: o.fin, fuerza: o.fuerza || 1.2, capa: o.capa });
}
