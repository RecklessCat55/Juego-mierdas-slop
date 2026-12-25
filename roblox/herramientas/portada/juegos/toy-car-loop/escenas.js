/* Portadas de «Toy Car Loop». Los coches miran a −Z y pisan en y = 0; las pistas salen
   del propio juego, así que un coche se coloca por los studs que lleva recorridos. */
import { P, pon, pinta, plato, rota, billete, fajo, muneco, cinta, trozos, azar, TINTA } from '../../piezas.js';

export default function ({ modelo, datos }) {
  // ---------------------------------------------------------------- colocar cosas
  /* Pasa unas piezas a un marco de 12 números (posición y matriz por filas). */
  const enMarco = (piezas, m, k = 1) => {
    const R = m.slice(3), por = (v) => [0, 1, 2].map((f) => R[f * 3] * v[0] + R[f * 3 + 1] * v[1] + R[f * 3 + 2] * v[2]);
    return piezas.map((p) => {
      const q = por([0, 1, 2].map((i) => p.m[i] * k)), Rp = [0, 1, 2].map((c) => por([p.m[3 + c], p.m[6 + c], p.m[9 + c]]));
      return { ...p, color: undefined, z: p.z.map((x) => x * k), m: [q[0] + m[0], q[1] + m[1], q[2] + m[2], ...[0, 1, 2].flatMap((f) => [Rp[0][f], Rp[1][f], Rp[2][f]])] };
    });
  };
  /* El marco de la pista a `s` studs de la meta, corrido `lado` a un lado y `alto` arriba. */
  const marco = (pista, s, lado = 0, alto = 0) => {
    const d = datos.pistas[pista], k = (((s % d.largo) + d.largo) % d.largo) / d.paso, i = Math.floor(k), t = k - i;
    const a = d.marcos[i % d.marcos.length], b = d.marcos[(i + 1) % d.marcos.length], m = a.map((x, j) => x + (b[j] - x) * t);
    for (let j = 0; j < 3; j++) m[j] += m[3 + j * 3] * lado + m[4 + j * 3] * alto;
    return m;
  };
  const sitio = (m) => [m[0], m[1], m[2]];
  const coche = (id, acabado = 'normal') => modelo(`coche/${id}/${acabado}`);

  // ---------------------------------------------------------------- cara de velocidad
  /* Ojos grandes con ceño de carrera en el sitio de los del juguete. */
  const ganas = (piezas, { crece = 1.5, cejas = true } = {}) => {
    const ojos = piezas.filter((p) => p.n === 'Eye');
    const resto = piezas.filter((p) => p.n !== 'Eye' && p.n !== 'Pupil' && !(p.mat === 'Neon' && p.c === '#ffffff'));
    return [...resto, ...ojos.flatMap((o) => {
      const d = o.z[0] * crece, lado = Math.sign(o.m[0]) || 1, en = [o.m[0] * (1 + (crece - 1) * 0.55), o.m[1] + d * 0.06, o.m[2] - d * 0.28];
      return [
        ...pon(plato({ d, pupila: d * 0.5, mira: [-lado * d * 0.07, -d * 0.04], borde: d * 0.08 }), { en }),
        ...(cejas ? [P('b', [d * 1.15, d * 0.27, d * 0.5], [en[0], en[1] + d * 0.52, en[2] - d * 0.14], TINTA, { r: [0, 0, lado * 19] })] : []),
      ];
    })];
  };
  /* El pato abre el pico y la lengua se le va hacia atrás con el viento. */
  const patoRapido = (acabado = 'normal') => {
    const base = coche('duck', acabado).filter((p) => !(p.c === '#ff7a14' && p.f === 'b'));
    return [
      ...ganas(base),
      ...pon([P('b', [2.3, 0.55, 1.7], [0, 0, -0.75], '#ff8a14')], { en: [0, 4.6, -2.85], r: [13, 0, 0] }),
      ...pon([P('b', [2.0, 0.45, 1.4], [0, 0, -0.62], '#f06a0a'), P('b', [1.2, 0.2, 1.2], [0.1, 0.24, -0.7], '#ff6f91'), P('b', [1.0, 0.22, 0.8], [0.55, 0.12, -1.5], '#ff6f91', { r: [0, -38, -20] })], { en: [0, 3.72, -2.9], r: [-27, 0, 0] }),
      P('b', [1.9, 0.9, 0.5], [0, 4.15, -2.95], '#5b1230'),
    ];
  };

  // ---------------------------------------------------------------- 2D
  const redondo = (g, x, y, w, h, r) => { g.beginPath(); g.roundRect(x - w / 2, y - h / 2, w, h, r); };
  /* El cartel flotante de las puertas, como el del juego (color, filo blanco, letra gorda). */
  const cartel = (texto, en, alto, color, { giro = 0, ancho = 0 } = {}) => ({
    tipo: 'libre',
    pinta: (g, S) => {
      const [x, y] = S.punto(en), h = alto * S.u;
      g.translate(x, y); g.rotate(giro * Math.PI / 180);
      g.font = `${h * 0.82}px LuckiestGuy`; g.textAlign = 'center'; g.textBaseline = 'middle'; g.lineJoin = 'round';
      const w = ancho ? ancho * S.u : g.measureText(texto).width + h * 0.62;
      redondo(g, 0, h * 0.09, w + h * 0.2, h * 1.2, h * 0.4); g.fillStyle = TINTA; g.fill();
      redondo(g, 0, 0, w + h * 0.1, h * 1.1, h * 0.36); g.fillStyle = '#ffffff'; g.fill();
      redondo(g, 0, 0, w - h * 0.04, h * 0.96, h * 0.3); g.fillStyle = color; g.fill();
      g.lineWidth = h * 0.17; g.strokeStyle = TINTA; g.strokeText(texto, 0, h * 0.1);
      g.fillStyle = '#ffffff'; g.fillText(texto, 0, h * 0.06);
    },
  });
  const rotulo = (texto, en, alto, relleno, dentro, o = {}) => ({ tipo: 'texto', texto, en, ancla: 'izq', alto, giro: -5, baile: 0.05, relleno, canto: alto * 0.075, bordes: [{ px: alto * 0.1, color: o.fuera || TINTA }, { px: alto * 0.045, color: dentro, sinCanto: true }], brillo: 0.25, ...o });

  const dia = (o = {}) => ({
    sol: { de: [-0.55, 0.85, -0.75], color: '#fff3dc', fuerza: 1.25, blando: 3 },
    contra: { de: [0.8, 0.5, 0.9], color: '#ff9ae8', fuerza: 1.6, blando: 4 },
    cielo: { arriba: '#8a8cff', medio: '#ffe0f4', fuerza: 0.42 },
    rebote: { color: '#ffc38a', fuerza: 0.32 },
    relleno: { de: [0.4, 0.1, -1], color: '#fff0f6', fuerza: 0.22 },
    ...o,
  });
  const violeta = [
    { tipo: 'cielo', radial: [0.5, 0.55, 0.8], colores: [[0, '#ff7ad9'], [0.5, '#a23cf0'], [1, '#3a12a8']] },
  ];
  const borde = [{ px: 11, color: '#ffffff' }, { px: 4, color: TINTA }];

  // ---------------------------------------------------------------- icono
  /* Una sola idea: el pato sale disparado de la puerta ×2. */
  const icono = () => ({
    id: 'icono', talla: [512, 512], muestras: 160, luz: dia(), sombras: 1536, sombra: { centro: [0, 5, 1], radio: 14 },
    camara: { de: [-7.4, 4.4, -19.5], a: [0.1, 6.1, 0], fov: 37, giro: -7 },
    modelos: [
      { piezas: modelo('puerta/mult'), en: [1.9, -1.6, 4], giro: [0, 22, 0], escala: 1.12, capa: 'puerta' },
      { piezas: pon(patoRapido(), { r: [-6, 0, 11], eje: [0, 3.5, 0] }), en: [-1.0, 0.75, -3.6], giro: [0, 14, 0], escala: 1.04, capa: 'sujeto' },
      { piezas: trozos({ en: [0, 4, 4], n: 20, r: [6, 9], d: [0.35, 0.9], colores: ['#ffe14c', '#ffffff', '#7df0ff'], semilla: 8 }), capa: 'puerta' },
    ],
    capas: [
      ...violeta,
      { tipo: 'halo', en: [0.5, 0.5], r: 330, color: '#ffd9ff', alfa: 0.85 },
      { tipo: 'velocidad', en: [0.45, 0.55], n: 46, dentro: 0.42, alfa: 0.8, grosor: 0.024, semilla: 4 },
      { tipo: '3d', capa: 'puerta', contornos: borde },
      { tipo: '3d', capa: 'sujeto', contornos: borde },
      cartel('×2', [0.71, 0.14], 120, '#ff9f2e', { giro: 7 }),
      { tipo: 'resplandor', alfa: 0.5 },
    ],
  });

  return [icono()];
}
