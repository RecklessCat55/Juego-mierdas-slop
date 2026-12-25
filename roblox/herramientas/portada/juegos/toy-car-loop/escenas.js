/* Portadas de «Toy Car Loop». Los coches miran a −Z y pisan en y = 0; las pistas salen
   del propio juego, así que un coche se coloca por los studs que lleva recorridos. */
import { P, pon, plato, billete, muneco, cinta, trozos, TINTA } from '../../piezas.js';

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

  // ---------------------------------------------------------------- la habitación
  /* Fondo propio y corto: suelo, alfombra de la pista y unos pocos juguetes del juego,
     desenfocados. La pared es el degradado 2D. */
  const cuarto = (alfombra, juguetes = [], centro = [0, 0]) => [
    { piezas: [P('b', [1600, 2, 1600], [0, -1, 0], '#d79a62', { mat: 'Mate' })], capa: 'fondo', sinSombra: true },
    ...(alfombra ? [{ piezas: [P('b', [94, 0.5, 92], [centro[0], 0.25, centro[1]], alfombra, { mat: 'Mate' }), P('b', [88, 0.1, 86], [centro[0], 0.52, centro[1]], '#ffffff', { mat: 'Mate' }), P('b', [85, 0.1, 83], [centro[0], 0.56, centro[1]], alfombra, { mat: 'Mate' })], capa: 'fondo' }] : []),
    ...juguetes.map(([n, en, giro = 0, escala = 1]) => ({ piezas: modelo('juguete/' + n), en, giro: [0, giro, 0], escala, capa: 'fondo', rugosidad: 0.6 })),
  ];
  /* El sol viene siempre de detrás de la cámara, un poco de lado: las caras quedan claras. */
  const luzPara = (de, a, o = {}) => {
    const b = [de[0] - a[0], de[2] - a[2]], n = Math.hypot(...b) || 1, [x, z] = [b[0] / n, b[1] / n];
    return dia({ sol: { de: [x - z * 0.55, 1.15, z + x * 0.55], color: '#fff3dc', fuerza: 1.2, blando: 3 }, contra: { de: [-x + z * 0.6, 0.55, -z - x * 0.6], color: '#ff9ae8', fuerza: 1.5, blando: 4 }, relleno: { de: [x, 0.1, z], color: '#fff0f6', fuerza: 0.22 }, ...o });
  };
  /* Coche puesto en la pista a `s` studs de la meta. `cara`: con los ojos de carrera. */
  const enPista = (pista, s, id, { acabado = 'normal', k = 1, lado = 0, alto = 0, cara = false, derrapa = 0, capa = 'sujeto' } = {}) => {
    const piezas = id === 'duck' && cara ? patoRapido(acabado) : cara ? ganas(coche(id, acabado), { crece: 1.3 }) : coche(id, acabado);
    return { piezas: enMarco(derrapa ? pon(piezas, { r: [0, derrapa, 0] }) : piezas, marco(pista, s, lado, alto), k), capa };
  };
  const puerta = (pista, s, tipo, k = 1, capa = 'sujeto') => ({ piezas: enMarco(modelo('puerta/' + tipo), marco(pista, s), k), capa });
  const rastro = (pista, s0, s1, { lado = 0, alto = 2.2, ancho = 2.4, color = '#ffffff', capa = 'estela', fuerza = 1.5 } = {}) =>
    cinta({ puntos: Array.from({ length: 30 }, (_, i) => sitio(marco(pista, s0 + (s1 - s0) * (i / 29), lado, alto))), ancho: (t) => ancho * (0.3 + 0.7 * t), color, fuerza, alfa: (t) => 0.95 * t, capa, afila: [0.05, 0.03] });
  const pista = (id) => ({ piezas: modelo(id === 'carrera' ? 'carrera' : 'pista/' + id), capa: 'pista', rugosidad: 0.45 });
  const numero = (texto, en, alto, giro, relleno = ['#fff9a8', '#ffb81f']) => rotulo(texto, en, alto, relleno, '#ffffff', { giro, ancla: 'centro', baile: 0.02 });

  // ---------------------------------------------------------------- 1 · la puerta ×2
  const puertaX2 = () => {
    const G = 7, de = [36, 11, -41], a = [9, 7.4, -24];
    const boca = sitio(marco('oval', G, 0, 6));
    return {
      id: 'miniatura-1', talla: [1920, 1080], muestras: 128, sombras: 3072, sombra: { centro: [8, 3, -26], radio: 34 },
      luz: luzPara(de, a, { niebla: { color: '#d9a6ff', cerca: 60, lejos: 240, hasta: 0.6 } }),
      camara: { de, a, fov: 42, giro: -4, lente: { apertura: 0.12, foco: 24 } },
      modelos: [
        ...cuarto('#7fd6ff', [['castle', [-70, 0, 8], 60, 1.2], ['teddy', [-52, 0, 50], 30, 1.5], ['ballStriped', [-60, 0, -40], 0, 1.3], ['stacker', [-20, 0, 66], 0, 1.2], ['rocket', [14, 0, 72], 0, 1.2]]),
        pista('oval'),
        puerta('oval', G, 'mult', 1.35), puerta('oval', G - 15, 'add', 1.1),
        enPista('oval', G + 10, 'duck', { cara: true, k: 1.1, alto: 1.0, lado: -1.8, derrapa: 24 }),
        enPista('oval', G - 2, 'shark', { cara: true, lado: 1.6 }),
        enPista('oval', G - 11, 'burger', { k: 1.05 }),
        enPista('oval', G - 25, 'icecream', { acabado: 'candy' }),
        { piezas: trozos({ en: boca, n: 46, r: [5, 13], d: [0.3, 0.9], colores: ['#ffe14c', '#ffffff', '#ff9f2e', '#7df0ff', '#ff6fb8'], semilla: 8 }), capa: 'sujeto' },
        ...[[G + 3, -8, 8, 40], [G - 2, 9, 11, -30], [G + 12, 7.5, 9, 70], [G + 1, -10, 14, 10], [G - 6, -7, 9, -60], [G + 6, 9, 3.5, 20]].map(([s, lado, alto, g]) => ({ piezas: billete(), en: sitio(marco('oval', s, lado, alto)), giro: [-55, g, 22], escala: 1.15, capa: 'sujeto' })),
      ],
      cintas: [rastro('oval', G - 2, G + 6, { lado: -2.4, ancho: 1.6 }), rastro('oval', G - 2, G + 6, { lado: 1.6, ancho: 1.6, color: '#fff27a' })],
      capas: [
        { tipo: 'cielo', colores: [[0, '#4a17b8'], [0.45, '#c24ee8'], [0.75, '#ff9bd8']] },
        { tipo: 'rayos', en: { mundo: boca }, n: 18, color: '#ffffff', alfa: 0.5, hasta: 0.75 },
        { tipo: '3d', capa: 'fondo', desenfoque: 3.5 },
        { tipo: '3d', capa: 'pista' },
        { tipo: 'estallido', en: { mundo: boca }, puntas: 15, dentro: 0.6, semilla: 6, anillos: [{ r: 470, color: '#ffe14c', alfa: 0.9 }, { r: 340, color: '#fff7b8' }] },
        { tipo: '3d', capa: 'estela' },
        { tipo: '3d', capa: 'sujeto', contornos: [{ px: 4, color: TINTA }] },
        { tipo: 'velocidad', en: { mundo: boca }, n: 56, dentro: 0.42, alfa: 0.5, grosor: 0.02, semilla: 4 },
        cartel('+5', { mundo: sitio(marco('oval', G - 15, 0, 13.6)) }, 110, '#38c172', { giro: -4 }),
        cartel('×2', [0.5, 0.15], 230, '#ff9f2e', { giro: -5 }),
        { tipo: 'resplandor', alfa: 0.55 },
        numero('+10', [0.8, 0.14], 150, 9), numero('+20', [0.87, 0.43], 200, -8), numero('+40', [0.19, 0.3], 160, -12),
      ],
    };
  };

  // ---------------------------------------------------------------- 2 · el rizo
  const rizo = () => {
    const d = datos.pistas.loop, s0 = d.piruetas[0].s, L = 2 * Math.PI * 11.5 + 3;
    const de = [-21, 8, -2], a = [9, 12.5, 31];
    const coches = [['unicorn', 0.23, 'normal', 1.2], ['ufo', 0.5, 'normal', 1.15], ['phoenix', 0.76, 'normal', 1.15]];
    return {
      id: 'miniatura-2', talla: [1920, 1080], muestras: 128, sombras: 3072, sombra: { centro: [7, 10, 32], radio: 34 },
      luz: luzPara(de, a, { niebla: { color: '#bfe8ff', cerca: 70, lejos: 260, hasta: 0.6 } }),
      camara: { de, a, fov: 44, giro: -4, lente: { apertura: 0.1, foco: 42 } },
      modelos: [
        ...cuarto('#8ee6a8', [['robot', [-42, 0, 66], -20, 1.4], ['castle', [52, 0, 74], 10, 1.1], ['teddy', [24, 0, 88], 0, 1.3], ['drum', [-20, 0, 80], 0, 1.4]]),
        pista('loop'),
        ...coches.map(([id, f, acabado, k]) => enPista('loop', s0 + f * L, id, { acabado, k, cara: id === 'unicorn' })),
        enPista('loop', s0 + L + 13, 'duck', { cara: true, k: 1.1, alto: 0.6, lado: 0.8 }),
        enPista('loop', s0 - 9, 'shark', { cara: true, k: 1.2 }),
        { piezas: trozos({ en: [7, 13, 32], n: 40, r: [14, 22], d: [0.35, 1], colores: ['#ffe14c', '#ffffff', '#ff6fb8', '#7df0ff'], semilla: 19 }), capa: 'sujeto' },
      ],
      cintas: coches.map(([, f], i) => rastro('loop', s0 + f * L - 15, s0 + f * L - 3, { alto: 2.6, ancho: 3.4, color: ['#ff9f2e', '#7df0ff', '#ffe14c'][i] })),
      capas: [
        { tipo: 'cielo', colores: [[0, '#1668e8'], [0.5, '#4fc8ff'], [0.85, '#d8f6ff']] },
        { tipo: 'rayos', en: { mundo: [7, 13, 32] }, n: 16, color: '#ffffff', alfa: 0.55, hasta: 0.8 },
        { tipo: '3d', capa: 'fondo', desenfoque: 3 },
        { tipo: 'halo', en: { mundo: [7, 13, 32] }, r: 700, color: '#fff3b0', alfa: 0.7 },
        { tipo: '3d', capa: 'pista', contornos: [{ px: 3, color: '#2a145c' }] },
        { tipo: '3d', capa: 'estela' },
        { tipo: '3d', capa: 'sujeto', contornos: [{ px: 4, color: TINTA }] },
        { tipo: 'velocidad', en: { mundo: [7, 13, 32] }, n: 50, dentro: 0.46, alfa: 0.45, grosor: 0.018, semilla: 7 },
        { tipo: 'resplandor', alfa: 0.5 },
        rotulo('LOOP!', [0.035, 0.26], 260, ['#ffffff', '#ffe14c'], '#8a3cf0'),
      ],
    };
  };

  // ---------------------------------------------------------------- 3 · contra Nyx
  /* La gata de RaceView, sentada en su coche (ahí vive como función local). */
  const gata = (at) => [
    P('o', [2.4, 2.4, 2.4], [0, at + 0.9, 0.9], '#1c1628'), P('o', [2.3, 2.3, 2.3], [0, at + 2.5, 0.2], '#1c1628'),
    P('b', [2.45, 0.7, 0.3], [0, at + 2.75, -0.95], '#be46ff', { mat: 'Neon' }),
    ...[-0.5, 0.5].map((x) => P('b', [0.4, 0.34, 0.2], [x, at + 2.75, -1.12], '#ffe85a', { mat: 'Neon' })),
    P('c', [2.6, 0.5, 0.5], [0, at + 1.8, 2.3], '#1c1628', { r: [0, 0, 70] }),
    ...[-0.75, 0.75].map((x) => P('w', [0.35, 1.1, 0.8], [x, at + 3.9, 0.2], '#1c1628')),
  ];
  const carrera = () => {
    const S = 40, de = [S + 31, 45.5, -191], a = [S + 1, 40.6, -176];
    const nyx = [...coche('nyx'), ...gata(3.8)];
    const impulso = (s, lado) => ({ piezas: enMarco([P('b', [7, 0.16, 9], [0, 0.04, 0], '#28dc78', { mat: 'Neon' }), ...[-1.6, 1.8].flatMap((z) => [-1, 1].map((l) => P('b', [3.4, 0.12, 1], [l * 1.25, 0.2, z], '#ffffff', { r: [0, -l * 40, 0], mat: 'Neon' })))], marco('carrera', s, lado)), capa: 'pista' });
    const aceite = (s, lado) => ({ piezas: enMarco([[0, 0, 7.4], [2.4, 2.6, 3.6], [-2.2, -2.8, 2.8]].map(([x, z, g]) => P('c', [0.14, g, g], [x, 0.06, z], '#181028', { r: [0, 0, 90], mat: 'Brillante' })), marco('carrera', s, lado)), capa: 'pista' });
    const fuego = (s, lado, k) => ({ piezas: enMarco([P('o', [1.7, 1.7, 1.7], [-0.7, 2, 5.4], '#ff9628', { mat: 'Neon' }), P('o', [1.7, 1.7, 1.7], [0.7, 2, 5.4], '#ff9628', { mat: 'Neon' }), P('o', [1.2, 1.2, 1.2], [0, 2, 6.6], '#ffe14c', { mat: 'Neon' })], marco('carrera', s, lado), k), capa: 'sujeto' });
    return {
      id: 'miniatura-3', talla: [1920, 1080], muestras: 128, sombras: 3072, sombra: { centro: [S, 36, -178], radio: 34 },
      luz: luzPara(de, a, { contra: { de: [-0.8, 0.5, 0.6], color: '#ff4fa0', fuerza: 2.4, blando: 5 }, cielo: { arriba: '#6a58e0', medio: '#ffb0e0', fuerza: 0.45 }, niebla: { color: '#5a2a90', cerca: 90, lejos: 320, hasta: 0.6 }, neon: 1.6 }),
      camara: { de, a, fov: 40, giro: -6, lente: { apertura: 0.14, foco: 30 } },
      modelos: [
        ...cuarto(null, [['castle', [-90, 0, -120], 40, 1.6], ['ballStriped', [-50, 0, -200], 0, 1.6], ['robot', [-120, 0, -190], 60, 1.8], ['rocket', [-60, 0, -90], 0, 1.8], ['teddy', [-140, 0, -140], 50, 2]]),
        pista('carrera'),
        impulso(S + 9, -7), aceite(S + 2, 9), impulso(S - 26, 7),
        { piezas: enMarco(nyx, marco('carrera', S + 1, 5), 1.8), capa: 'sujeto' },
        enPista('carrera', S + 8, 'duck', { cara: true, k: 1.25, lado: -7, alto: 0.3 }),
        enPista('carrera', S - 17, 'shark', { cara: true, k: 1.25, lado: -8 }),
        fuego(S + 8, -7, 1.25), fuego(S + 1, 5, 1.8),
      ],
      cintas: [
        rastro('carrera', S - 12, S + 3, { lado: -7, alto: 2.6, ancho: 3.6, color: '#ffe14c' }),
        rastro('carrera', S - 20, S - 6, { lado: 5.5, alto: 3, ancho: 4.2, color: '#c46bff', fuerza: 2 }),
      ],
      capas: [
        { tipo: 'cielo', colores: [[0, '#12062e'], [0.4, '#4a1478'], [0.72, '#c22a7a'], [1, '#ff8a5a']] },
        { tipo: 'rayos', en: { mundo: sitio(marco('carrera', S - 1, 5.5, 8)) }, n: 16, color: '#ff3d8b', alfa: 0.55, hasta: 0.8 },
        { tipo: '3d', capa: 'fondo', desenfoque: 3 },
        { tipo: '3d', capa: 'pista' },
        { tipo: 'halo', en: { mundo: sitio(marco('carrera', S - 1, 5.5, 7)) }, r: 640, color: '#d06bff', alfa: 0.6 },
        { tipo: '3d', capa: 'estela' },
        { tipo: '3d', capa: 'sujeto', contornos: [{ px: 7, color: '#ffffff' }, { px: 4, color: '#0a0416' }] },
        { tipo: 'velocidad', en: { mundo: sitio(marco('carrera', S - 6, 0, 5)) }, n: 70, dentro: 0.4, alfa: 0.5, color: '#ffd0ee', grosor: 0.018, semilla: 4 },
        { tipo: 'resplandor', alfa: 0.7 },
        { tipo: 'vineta', alfa: 0.45, desde: 0.42, hasta: 0.75 },
        rotulo('BEAT', [0.035, 0.235], 215, ['#ffffff', '#ff7a93'], '#ff1f4d', { fuera: '#14061f' }),
        rotulo('NYX!', [0.045, 0.45], 215, ['#e9ffb0', '#8cf02a'], '#5a1fb8', { fuera: '#14061f', semilla: 7 }),
      ],
    };
  };

  // ---------------------------------------------------------------- 4 · el desfile
  const desfile = () => {
    const de = [24, 11, 26], a = [0, 7.6, 1];
    const cinta7 = [P('b', [13, 2, 336], [0, 1, 0], '#7c5cff'), ...[-6.6, 6.6].map((x) => P('b', [0.8, 2.6, 336], [x, 1.3, 0], '#ffd23b')), ...Array.from({ length: 24 }, (_, i) => P('b', [10, 0.1, 1.2], [0, 2.05, -96 + i * 8], '#a48cff'))];
    const desfila = (id, z, { acabado = 'normal', k = 1.05, y = 2.1 } = {}) => ({ piezas: coche(id, acabado), en: [0, y, z], giro: [0, 180, 0], escala: k, capa: 'sujeto' });
    const quiere = (o, en, mira, escala = 1.2) => ({ piezas: muneco({ gesto: 'asombro', ...o }), en, giro: [0, (Math.atan2(-(mira[0] - en[0]), -(mira[2] - en[2])) * 180) / Math.PI, 0], escala, capa: 'primero' });
    // el plato de luz de los coches especiales (ParadeView)
    const plato9 = [P('c', [0.2, 13.5, 13.5], [0, 2.2, 1], '#ffd23b', { r: [0, 0, 90], mat: 'Neon' })];
    return {
      id: 'miniatura-4', talla: [1920, 1080], muestras: 128, sombras: 3072, sombra: { centro: [0, 4, 2], radio: 28 },
      luz: luzPara(de, a, { contra: { de: [-0.8, 0.6, -0.4], color: '#ffe9a8', fuerza: 2, blando: 4 }, niebla: { color: '#e9c4ff', cerca: 60, lejos: 240, hasta: 0.6 }, neon: 1.25, puntos: [{ en: [2, 6, 3], color: '#ffd23b', fuerza: 2.5, radio: 18 }] }),
      camara: { de, a, fov: 42, giro: 3, lente: { apertura: 0.14, foco: 28 } },
      modelos: [
        ...cuarto(null, [['castle', [-62, 0, -12], -60, 1.3], ['teddy', [-48, 0, -58], -40, 1.6], ['ballStriped', [-44, 0, 22], 0, 1.3], ['stacker', [-70, 0, -55], 0, 1.6], ['robot', [-30, 0, -90], -20, 1.6]]),
        { piezas: cinta7, capa: 'pista' },
        { piezas: plato9, capa: 'pista' },
        { piezas: ganas(coche('dino'), { crece: 1.35, cejas: false }), en: [0, 2.3, 1], giro: [0, 180, 0], escala: 1.6, capa: 'sujeto' },
        desfila('pizza', -15), desfila('duck', -27), desfila('toaster', -39), desfila('cat', 15.5, { k: 0.95 }),
        quiere({ peinado: 'coletas', piel: '#c98a5a', pelo: '#2b1a12', ropa: '#ff5c8a', ropa2: '#ffe14c', brazoI: [0, 0, -140], brazoD: [0, 0, 140] }, [3, 0, 14.5], [14, 0, 20], 1.15),
        quiere({ peinado: 'puas', ropa: '#2f8bff', ropa2: '#ffffff', brazoI: [105, 0, -8], brazoD: [105, 0, 8] }, [11, 0, -8], [15, 0, 10], 1.15),
        ...[[5, 13, -10, 20], [-4, 15, 6, -40], [2, 14.5, -9, 10]].map(([x, y, z, g]) => ({ piezas: billete(), en: [x, y, z], giro: [-55, g, 20], escala: 1.1, capa: 'sujeto' })),
        { piezas: trozos({ en: [0, 7, 1], n: 34, r: [7, 12], d: [0.25, 0.75], colores: ['#ffe14c', '#fff6b8', '#ffffff'], semilla: 31, mat: 'Estrella', forma: 'e' }), capa: 'sujeto' },
      ],
      capas: [
        { tipo: 'cielo', colores: [[0, '#2a1290'], [0.45, '#8a3cf0'], [0.8, '#ff9bd8']] },
        { tipo: 'rayos', en: { mundo: [0, 7, 1] }, n: 20, color: '#ffe14c', alfa: 0.75, hasta: 0.75 },
        { tipo: '3d', capa: 'fondo', desenfoque: 3.5 },
        { tipo: 'halo', en: { mundo: [0, 7, 1] }, r: 700, color: '#fff0a0', alfa: 0.6 },
        { tipo: '3d', capa: 'pista' },
        { tipo: '3d', capa: 'sujeto', contornos: [{ px: 4, color: TINTA }] },
        { tipo: '3d', capa: 'primero', contornos: [{ px: 8, color: '#ffffff' }, { px: 4, color: TINTA }] },
        { tipo: 'destellos', puntos: [[[-6, 13, -2], 70], [[-7, 7, -7], 52], [[6, 3.5, 6], 40]].map(([en, r]) => ({ en: { mundo: en }, r })) },
        { tipo: 'resplandor', alfa: 0.55 },
        rotulo('LEGENDARY!', [0.034, 0.245], 186, ['#fff9a8', '#ffb81f'], '#8a3cf0'),
      ],
    };
  };

  return [icono(), puertaX2(), rizo(), carrera(), desfile()];
}
