/* Portadas de «Spin Tops For Animals». Cada escena: cámara, luz, modelos colocados y las
   capas que se pintan en orden. El eje +Z es hacia donde avanza el campo; mirando a +Z, la
   derecha de la imagen es −X. */
import { P, pon, pinta, conOjos, ojosDe, espiral, plato, brillante, boca, fauces, corona, ceja, muneco, billete, fajo, cinta, remolino, trozos, despatarra, piquiabierto, cabecea, polvo, vuelo, azar, TINTA } from '../../piezas.js';

export default function ({ modelo, datos }) {
  // ---------------------------------------------------------------- reparto
  const dia = (o = {}) => ({
    sol: { de: [-0.55, 0.85, -0.75], color: '#fff3dc', fuerza: 1.25, blando: 3 },
    contra: { de: [0.8, 0.5, 0.9], color: '#8fe6ff', fuerza: 1.5, blando: 4 },
    cielo: { arriba: '#6bb8ff', medio: '#cfeaff', fuerza: 0.42 },
    rebote: { color: '#ffd9c0', fuerza: 0.3 },
    relleno: { de: [0.4, 0.1, -1], color: '#fff0f6', fuerza: 0.2 },
    ...o,
  });
  const MAREO = (o) => espiral({ d: o.lado < 0 ? 1.55 : 1.32, giro: o.lado < 0 ? 30 : 200, sentido: o.lado });
  const PASMO = (o) => plato({ d: o.lado < 0 ? 1.55 : 1.4, pupila: 0.4 });
  /* Un animal del juego con cara: mareado (espirales) o pasmado (ojos como platos). */
  const bicho = (id, { mut = 'None', ojos = MAREO, abre = 28, lengua = 1, patas = 0, cuerpo = {} } = {}) => {
    const base = modelo(`animal/${id}/${mut}`), pico = base.some((p) => p.c === '#ffa52e' && p.z[2] >= p.z[1]);
    let l = patas ? despatarra(base, { patas, ...cuerpo }) : base;
    if (pico) l = piquiabierto(l, abre);
    const cuad = base.some((p) => ojosDe(base)[0] && Math.abs(p.z[0] / ojosDe(base)[0].k - 2.8) < 0.02 && Math.abs(p.z[1] / ojosDe(base)[0].k - 2.4) < 0.02);
    return conOjos(l, ojos, cuad && abre ? fauces(base, { abre, lengua }) : []);
  };
  const alto = (id) => { const o = ojosDe(modelo(`animal/${id}/None`))[0]; return o ? o.y + 1.2 * o.k : 5; };

  const rotulo = (texto, en, alto, relleno, dentro, o = {}) => ({ tipo: 'texto', texto, en, ancla: 'izq', alto, giro: -5, baile: 0.05, relleno, canto: alto * 0.075, bordes: [{ px: alto * 0.1, color: o.fuera || TINTA }, { px: alto * 0.045, color: dentro, sinCanto: true }], brillo: 0.25, ...o });

  // ---------------------------------------------------------------- icono
  const icono = () => {
    const id = 'lion', base = modelo(`animal/${id}/None`), { k, y, z } = ojosDe(base)[0];
    const cab = [0.75 * k, y + 0.98 * k, z + 0.75 * k], ladea = [-12, 0, -46], e = 0.92;
    const arco = (d, v, capa, r = 2.45, sale = 2.2, ancho = 0.24) => remolino({ en: cab, r: r * k * e, sale: sale * k * e, sube: 0.1 * k, vueltas: v, desde: d, inclina: ladea, ancho: ancho * k, color: '#ffffff', fuerza: 1.3, alfa: 1, capa, afila: [0.7, 0.12] });
    return {
      id: 'icono', talla: [512, 512], muestras: 160, luz: dia(), sombras: 1536,
      camara: { de: [-0.9 * k, y + 0.1 * k, z - 7.9 * k], a: [0.62 * k, y + 0.42 * k, z + 1.6 * k], fov: 43 }, sombra: { centro: [0, y, z + k], radio: 8 * k },
      modelos: [
        { piezas: pon([...bicho(id, { abre: 0 }), ...fauces(base, { abre: 30 })], { r: [6, 6, 10], eje: [0, y - 1.6 * k, z + 1.5 * k] }), capa: 'sujeto' },
        { piezas: modelo('peonza/wood'), en: cab, giro: ladea, vueltas: 85, capa: 'peonza', escala: e * k },
        { piezas: pon([[-2.55, 1.35, 0.2, 1.0, 14], [-1.75, 2.75, 0.9, 0.7, 40], [2.75, -1.35, -0.6, 0.95, 20], [3.4, 0.0, 0.9, 0.55, 5]].map(([a, b, c, d, r]) => P('e', [d, d, d * 0.4], [a, b, c], '#ffe14c', { r: [0, 0, r], mat: 'Estrella' })), { k }), en: [0, y, z], capa: 'sujeto' },
      ],
      cintas: [arco(0.93, 0.42, 'delante'), arco(0.40, 0.42, 'detras', 2.7), arco(0.05, 0.36, 'detras', 3.0, 2.7, 0.18)],
      capas: [
        { tipo: 'cielo', radial: [0.5, 0.45, 0.75], colores: [[0, '#7df0ff'], [0.5, '#22b8ff'], [1, '#0a5be0']] },
        { tipo: 'rayos', en: [0.5, 0.45], n: 12, color: '#ffffff', alfa: 0.55, hasta: 0.8 },
        { tipo: 'estallido', en: { mundo: cab, dx: 0.02 }, puntas: 13, dentro: 0.62, semilla: 3, anillos: [{ r: 268, color: '#ffffff', alfa: 0.95 }, { r: 218, color: '#fff27a' }] },
        { tipo: '3d', capa: 'detras' },
        { tipo: '3d', capa: 'sujeto', contornos: [{ px: 11, color: '#ffffff' }, { px: 4, color: TINTA }] },
        { tipo: '3d', capa: 'peonza', contornos: [{ px: 11, color: '#ffffff' }, { px: 4, color: TINTA }] },
        { tipo: '3d', capa: 'delante' },
        { tipo: 'resplandor', alfa: 0.5 },
      ],
    };
  };

  // ---------------------------------------------------------------- 1 · combo en la pradera
  const combo = () => {
    const C = [3.2, 0, 146], golpe = [2.4, 3.6, 143];
    const vuela = [ // especie, mutación, dónde, giro, escala
      ['cow', 'None', [-5.8, 5.6, 138], [-8, -22, 20], 1.12],
      ['piggy', 'None', [10.5, 9.2, 143], [18, -30, -28], 1.15],
      ['bunny', 'Candy', [-3.4, 12.6, 147], [-10, 12, 38], 1.2],
      ['chick', 'None', [5.8, 13.8, 146], [10, -18, -32], 1.35],
      ['chick', 'Golden', [-9.2, 11.4, 146], [-12, 30, 40], 1.4],
      ['bunny', 'None', [13.5, 3.4, 147], [30, -40, -50], 1.1],
      ['piggy', 'None', [-15, 7.6, 152], [-20, 40, 48], 1.1],
      ['chick', 'None', [-13.5, 2.4, 146], [-30, 20, 70], 1.2],
    ];
    return {
      id: 'miniatura-1', talla: [1920, 1080], muestras: 128, sombras: 3072, sombra: { centro: [-1, 5, 148], radio: 30 },
      luz: dia({ rebote: { color: '#a5ec7a', fuerza: 0.34 }, contra: { de: [0.7, 0.45, 0.9], color: '#ffe9a8', fuerza: 1.7, blando: 4 }, niebla: { color: '#bfe8ff', cerca: 40, lejos: 260, hasta: 0.75 } }),
      camara: { de: [1.2, 2.7, 124], a: [-0.6, 7.2, 146], fov: 60, giro: -3, lente: { apertura: 0.12, en: [-3, 5, 140] } },
      modelos: [
        ...['zona/1', 'zona/2', 'muro/1'].map((n) => ({ piezas: modelo(n), rugosidad: 0.9, capa: 'fondo' })),
        { piezas: [P('b', [900, 2, 900], [0, -7, 300], '#4fc3f7')], capa: 'fondo', sinSombra: true },
        { piezas: modelo('peonza/wood'), en: C, giro: [-14, 0, 14], vueltas: 95, escala: 2.3, capa: 'sujeto' },
        ...vuela.map(([id, mut, en, giro, escala]) => ({ piezas: pon(bicho(id, { mut, patas: 55 }), { r: [0, 0, 0], en: [0, -alto(id) * 0.6, 0] }), en, giro, escala, capa: 'sujeto' })),
        { piezas: polvo({ en: [3, -0.6, 143.5], n: 34, r: 4.4, d: [0.6, 2.2], semilla: 5, color: '#f4eddc', aplasta: 0.12 }), capa: 'sujeto' },
        { piezas: trozos({ en: [3, 1, 143], n: 46, r: [3, 13], d: [0.25, 0.9], colores: ['#7ed957', '#6ccb47', '#8f5b2c', '#5fbf3c'], semilla: 11, cono: [0.05, 0.95] }), capa: 'sujeto' },
        { piezas: trozos({ en: [3, 4, 143], n: 14, r: [5, 14], d: [0.8, 1.4], colores: ['#ffe14c'], semilla: 21, cono: [0.1, 0.9], forma: 'e', mat: 'Estrella' }), capa: 'sujeto' },
      ],
      cintas: [
        ...vuela.slice(0, 6).map(([, , en]) => vuelo(golpe, en, 1.5, { ancho: 1.8, alfa: 0.6, capa: 'estela' })),
        ...[0.92, 0.42].map((d) => remolino({ en: C, r: 6.1, sale: 5.2, sube: 0.4, vueltas: 0.44, desde: d, inclina: [-14, 0, 14], ancho: 0.6, color: '#ffffff', fuerza: 1.3, alfa: 0.9, capa: d > 0.5 ? 'delante' : 'estela', afila: [0.7, 0.12] })),
      ],
      capas: [
        { tipo: 'cielo', colores: [[0, '#1583f2'], [0.45, '#5cc4ff'], [0.75, '#d3f3ff']] },
        { tipo: 'rayos', en: { mundo: golpe }, n: 18, color: '#ffffff', alfa: 0.5, hasta: 0.7 },
        { tipo: '3d', capa: 'fondo', desenfoque: 2.5 },
        { tipo: 'velocidad', en: { mundo: golpe }, n: 70, dentro: 0.3, alfa: 0.55, grosor: 0.02, semilla: 4 },
        { tipo: 'halo', en: { mundo: golpe }, r: 620, color: '#fff3b0', alfa: 0.75 },
        { tipo: '3d', capa: 'estela' },
        { tipo: '3d', capa: 'sujeto', contornos: [{ px: 4, color: TINTA }] },
        { tipo: '3d', capa: 'delante' },
        { tipo: 'resplandor', alfa: 0.55 },
        rotulo('COMBO x12!', [0.032, 0.25], 195, ['#fff36b', '#ff9a1f'], '#ffffff'),
      ],
    };
  };
  // ---------------------------------------------------------------- 2 · titán arcoíris en la nieve
  /* El león: a otros titanes el morro les tapa los ojos. */
  const titan = (id = 'lion', E = 5.7) => {
    const base = modelo(`animal/${id}/Rainbow`), kE = ojosDe(base)[0].k * E;
    const arco = []; // el arcoíris del cielo del juego (SkyView): seis bandas de neón
    for (let b = 0; b < 6; b++) for (let i = 0; i <= 36; i++) {
      const a = (i * 5) * Math.PI / 180, r = 150 - b * 7;
      const col = ['#ff4d6a', '#ff9d2e', '#ffe23b', '#4fe06a', '#3bb4ff', '#a86bff'][b];
      arco.push(P('b', [r * 0.095, 7.2, 2], [Math.cos(a) * r, Math.sin(a) * r, 0], col, { r: [0, 0, i * 5 + 90], mat: 'Neon' }));
    }
    const pasmado = cabecea(conOjos(base, (o) => plato({ d: o.lado < 0 ? 1.65 : 1.5, pupila: 0.4, mira: [0.12, -0.14] }), fauces(base, { abre: 30, lengua: 0.55 })), [-20, 22, 8], base);
    const T = [-13, 0, 968], gT = [0, -44, 0];
    return {
      id: 'miniatura-2', talla: [1920, 1080], muestras: 128, sombras: 3072, sombra: { centro: [-2, 14, 956], radio: 44 },
      luz: dia({ rebote: { color: '#e8f6ff', fuerza: 0.4 }, contra: { de: [0.6, 0.5, 0.9], color: '#ffd0f4', fuerza: 1.8, blando: 4 }, niebla: { color: '#cfeeff', cerca: 60, lejos: 330, hasta: 0.7 } }),
      camara: { de: [7, 4.2, 914], a: [-4.6, 16.6, 958], fov: 58, giro: 3, lente: { apertura: 0.2, foco: 34 } },
      modelos: [
        ...['zona/7', 'zona/8', 'muro/7'].map((n) => ({ piezas: modelo(n), rugosidad: 0.9, capa: 'fondo' })),
        { piezas: [P('b', [1400, 2, 900], [0, -7, 1200], '#4fc3f7')], capa: 'fondo', sinSombra: true },
        { piezas: arco, en: [-14, -30, 1190], capa: 'cielo', sinSombra: true },
        { piezas: pasmado, en: T, giro: gT, escala: E, capa: 'sujeto' },
        { piezas: muneco({ peinado: 'puas', ropa: '#ff3d5a', ropa2: '#ffe14c', gesto: 'asombro', brazoI: [0, 0, -140], brazoD: [0, 0, 140], piernaI: [0, 0, -16], piernaD: [0, 0, 16] }), en: [12.6, 0.2, 938], giro: [0, 8, 5], escala: 1.25, capa: 'primero' },
        { piezas: modelo('peonza/comet'), en: [5.8, 0.3, 939], giro: [-10, 0, -14], vueltas: 40, escala: 1.25, capa: 'primero' },
        // uno de tamaño normal al lado: así se ve lo que significa «titán»
        { piezas: bicho('lion', { ojos: PASMO }), en: [-8.5, 0.1, 937], giro: [0, -28, 0], escala: 0.95, capa: 'primero' },
        ...[['penguin', [-20, 0.1, 944], [0, -32, 0], 1.5], ['penguin', [-24.5, 0.1, 948], [0, -34, 6], 1.35], ['polar_bear', [20, 0.1, 958], [0, -20, 0], 1.3]].map(([a, en, giro, escala]) => ({ piezas: bicho(a, { ojos: PASMO }), en, giro, escala, capa: 'sujeto' })),
      ],
      capas: [
        { tipo: 'cielo', colores: [[0, '#1a7bf0'], [0.45, '#62c6ff'], [0.8, '#e2f8ff']] },
        { tipo: '3d', capa: 'cielo', desenfoque: 3 },
        { tipo: 'rayos', en: { mundo: [T[0], 26, T[2]] }, n: 16, color: '#ffffff', alfa: 0.4, hasta: 0.75 },
        { tipo: '3d', capa: 'fondo', desenfoque: 2.5 },
        { tipo: 'halo', en: { mundo: [T[0], 20, T[2]] }, r: 900, color: '#fff6d0', alfa: 0.55 },
        { tipo: '3d', capa: 'sujeto', contornos: [{ px: 4, color: TINTA }] },
        { tipo: '3d', capa: 'primero', contornos: [{ px: 4, color: TINTA }] },
        { tipo: 'destellos', puntos: [[0.3, 0.5, 56], [0.86, 0.17, 80], [0.93, 0.47, 50], [0.74, 0.6, 44], [0.73, 0.08, 40]].map(([x, y, r]) => ({ en: [x, y], r })) },
        { tipo: 'resplandor', alfa: 0.55 },
        rotulo('TITAN!', [0.036, 0.285], 265, ['#ffffff', '#ffe14c'], '#ff3d8b', { giro: -6 }),
      ],
    };
  };

  // ---------------------------------------------------------------- 3 · Nyx en el estadio
  const nyx = () => {
    const E = 5.8, N = [-9.5, 1.4, -174];
    // la mirada de Nyx: aparte de su peonza, que gira debajo de ella
    const mala = (s) => pon([P('b', [1.28, 0.86, 0.2], [0, 0, 0], TINTA), P('b', [1.1, 0.68, 0.24], [0, 0, -0.05], '#fff04c', { mat: 'Neon' }), P('b', [0.22, 0.6, 0.12], [-s * 0.12, -0.03, -0.2], '#2a0614'), P('b', [1.6, 0.42, 0.4], [0, 0.42, -0.1], '#140d22')], { r: [0, 0, s * 20], en: [s * 0.86, 3.25, -1.72] });
    const risa = [P('b', [2.7, 0.78, 0.2], [0, 1.72, -2.12], '#140510'), ...[-1.1, -0.66, -0.22, 0.22, 0.66, 1.1].map((x, i) => P('b', [0.36, 0.36, 0.14], [x, 1.95 - Math.abs(x) * 0.02, -2.2], '#fff04c', { r: [0, 0, 45], mat: 'Neon' })), ...[-0.88, -0.44, 0, 0.44, 0.88].map((x) => P('b', [0.32, 0.32, 0.14], [x, 1.45, -2.2], '#fff04c', { r: [0, 0, 45], mat: 'Neon' }))];
    const gN = [-12, -24, 7];
    /* Tres jugadores de espaldas en primer término y sus peonzas volando hacia ella: el
       «todos contra la jefa» se lee por las miradas y las estelas, que apuntan a Nyx. */
    const jugador = (o, en, giro, escala) => ({ piezas: muneco({ gesto: 'decidido', ...o }), en, giro, escala, capa: 'primero' });
    const tiros = [ // peonza, mano de quien la lanza, dónde va, color de su estela, escala
      ['comet', [10.4, 6.4, -193], [5.4, 11.8, -186], '#59c8ff', 1.35],
      ['storm', [-8.0, 7.0, -194], [-5.2, 11.2, -185], '#ffd13b', 1.3],
      ['wood', [5.2, 6.4, -191], [-0.4, 8.2, -185], '#6dff8a', 1.3],
    ];
    // estelas pintadas en pantalla: en 3D se verían de canto, porque huyen de la cámara
    const estela = (mano, en, color) => ({ tipo: 'libre', pinta: (g, S) => {
      const [x0, y0] = S.punto({ mundo: mano }), [x1, y1] = S.punto({ mundo: en }), u = S.u;
      const d = Math.hypot(x1 - x0, y1 - y0) || 1, nx = -(y1 - y0) / d, ny = (x1 - x0) / d;
      const comba = (x1 > x0 ? -1 : 1) * d * 0.16, cx = (x0 + x1) / 2 + nx * comba, cy = (y0 + y1) / 2 + ny * comba;
      for (const [ancho, col, alfa] of [[104, color, 0.95], [38, '#ffffff', 1]]) {
        const l = g.createLinearGradient(x0, y0, x1, y1);
        l.addColorStop(0, col + '00'); l.addColorStop(0.35, col + 'a0'); l.addColorStop(1, col + Math.round(alfa * 255).toString(16).padStart(2, '0'));
        g.fillStyle = l; g.beginPath(); g.moveTo(x0, y0);
        g.quadraticCurveTo(cx + nx * ancho * u * 0.3, cy + ny * ancho * u * 0.3, x1 + nx * ancho * u / 2, y1 + ny * ancho * u / 2);
        g.lineTo(x1 - nx * ancho * u / 2, y1 - ny * ancho * u / 2);
        g.quadraticCurveTo(cx - nx * ancho * u * 0.3, cy - ny * ancho * u * 0.3, x0, y0); g.fill();
      }
    } });
    return {
      id: 'miniatura-3', talla: [1920, 1080], muestras: 128, sombras: 3072, sombra: { centro: [-2, 8, -186], radio: 36 },
      luz: {
        sol: { de: [-0.5, 0.8, -0.8], color: '#ffd9f0', fuerza: 1.0, blando: 4 }, contra: { de: [0.4, 0.5, 0.9], color: '#ff2e63', fuerza: 3.2, blando: 5 },
        cielo: { arriba: '#5a4bd6', medio: '#c04bd0', fuerza: 0.45 }, rebote: { color: '#7a4bff', fuerza: 0.35 }, relleno: { de: [0.4, 0.1, -1], color: '#9fb4ff', fuerza: 0.3 }, neon: 1.7,
        puntos: [{ en: [-9, 18, -188], color: '#ff2e63', fuerza: 5, radio: 34 }, { en: [4.2, 9, -188], color: '#59c8ff', fuerza: 6, radio: 13 }, { en: [-10, 7, -189], color: '#ffc21f', fuerza: 6, radio: 13 }],
        niebla: { color: '#3a1560', cerca: 60, lejos: 170, hasta: 0.6 },
      },
      camara: { de: [4, 9.6, -214], a: [-2.2, 13.8, -176], fov: 57, giro: -3, lente: { apertura: 0.14, foco: 30 } },
      modelos: [
        { piezas: modelo('estadio'), capa: 'fondo' },
        { piezas: modelo('peonza/lanegra'), en: N, giro: gN, escala: E, vueltas: 40, capa: 'sujeto' },
        { piezas: [mala(-1), mala(1), risa].flat(), en: N, giro: gN, escala: E, capa: 'sujeto' },
        ...tiros.map(([id, , en, , escala], i) => ({ piezas: modelo('peonza/' + id), en, giro: [[14, 0, 24], [8, 0, -20], [10, 0, -28]][i], escala, vueltas: 32, capa: 'tiro' })),
        jugador({ peinado: 'puas', ropa: '#2f8bff', ropa2: '#ffffff', brazoI: [-35, 0, -22], brazoD: [128, 0, 14], piernaI: [-26, 0, 0], piernaD: [24, 0, 0], cabeza: [0, -20, 0] }, [12.6, 0.7, -194.5], [0, 138, 0], 1.3),
        jugador({ peinado: 'coletas', piel: '#c98a5a', pelo: '#2b1a12', ropa: '#ffc21f', ropa2: '#ff5c8a', brazoI: [130, 0, -14], brazoD: [-35, 0, 22], piernaI: [24, 0, 0], piernaD: [-26, 0, 0], cabeza: [0, 26, 0] }, [-8.6, 0.7, -196], [0, 210, 0], 1.28),
        jugador({ peinado: 'moño', piel: '#8d5a3b', pelo: '#1d120d', ropa: '#36c26b', ropa2: '#ffffff', brazoI: [132, 0, -24], brazoD: [-20, 0, 30], piernaD: [20, 0, 0] }, [5.4, 0.8, -192], [0, 160, 0], 1.14),
        ...tiros.map(([, , en, color], i) => ({ piezas: trozos({ en, n: 26, r: [2.2, 6], d: [0.18, 0.55], colores: [color, '#ffffff', '#fff6b8'], semilla: 41 + i, mat: 'Neon' }), capa: 'tiro' })),
      ],
      cintas: [
        ...[0.92, 0.42].map((d) => remolino({ en: N, r: 17, sale: 14, sube: 1, vueltas: 0.44, desde: d, inclina: [-12, 0, 7], ancho: 1.3, color: '#ff5c8a', fuerza: 2, alfa: 0.9, capa: d > 0.5 ? 'delante' : 'estela', afila: [0.7, 0.12] })),
      ],
      capas: [
        { tipo: 'cielo', colores: [[0, '#12062e'], [0.4, '#4a1478'], [0.7, '#c22a7a'], [1, '#ff6a4d']] },
        { tipo: 'rayos', en: { mundo: [N[0], 18, N[2]] }, n: 16, color: '#ff3d8b', alfa: 0.55, hasta: 0.8 },
        { tipo: '3d', capa: 'fondo', desenfoque: 2 },
        { tipo: 'halo', en: { mundo: [N[0], 18, N[2]] }, r: 900, color: '#ff2e63', alfa: 0.7 },
        { tipo: '3d', capa: 'estela' },
        { tipo: '3d', capa: 'sujeto', contornos: [{ px: 4, color: '#0a0416' }] },
        { tipo: '3d', capa: 'delante' },
        ...tiros.map(([, , en, color]) => ({ tipo: 'halo', en: { mundo: en }, r: 190, color, alfa: 0.75 })),
        ...tiros.map(([, mano, en, color]) => estela(mano, en, color)),
        { tipo: '3d', capa: 'tiro', contornos: [{ px: 4, color: '#0a0416' }] },
        { tipo: '3d', capa: 'primero', contornos: [{ px: 9, color: '#ffffff' }, { px: 4, color: '#0a0416' }] },
        { tipo: 'velocidad', en: { mundo: [N[0], 14, N[2]] }, n: 60, dentro: 0.42, alfa: 0.35, color: '#ffb3d0', grosor: 0.018, semilla: 4 },
        { tipo: 'resplandor', alfa: 0.7 },
        { tipo: 'vineta', alfa: 0.5, desde: 0.42, hasta: 0.75 },
        rotulo('BOSS', [0.035, 0.24], 225, ['#ffffff', '#ff7a93'], '#ff1f4d', { fuera: '#14061f' }),
        rotulo('FIGHT!', [0.045, 0.45], 225, ['#ffffff', '#ff7a93'], '#ff1f4d', { fuera: '#14061f', semilla: 7 }),
      ],
    };
  };
  // ---------------------------------------------------------------- 4 · tu corral lleno
  const corral = () => {
    const X = -23; // delante del campo; la parcela morada deja ver el oro y los billetes
    const parcela = (n) => ({ piezas: pon(modelo(`parcela/${n}`), { en: [-138, 0, 0] }), capa: 'fondo', rugosidad: 0.75 });
    const FELIZ = () => brillante({ d: 1.4 });
    const mascota = (id, mut, x, z, escala, { ojos = MAREO, giro = 0, tumba = 0, salto = 0, abre = 26, estrellas = false } = {}) => {
      // el oro del juego es metal y, sin un plató alrededor, sale pardo: aquí va lacado y más cálido
      const base = pinta(bicho(id, { mut, ojos, abre }), (p) => (p.mat === 'Foil' ? { mat: 'Brillante', c: '#' + p.c.slice(1).match(/../g).map((h, i) => Math.round(parseInt(h, 16) * [1, 0.86, 0.5][i]).toString(16).padStart(2, '0')).join('') } : {}));
      const l = estrellas ? [...base, ...corona({ r: 2.6, y: alto(id) + 1.6, n: 4, d: 1, inclina: 12 })] : base;
      return { piezas: l, en: [X + x, 0.7 + salto, z], giro: [0, giro, tumba], escala, capa: 'sujeto' };
    };
    const a = azar(17), dinero = [];
    for (let i = 0; i < 34; i++) { // dos chorros de billetes que salen del corral
      const s = i % 2 ? 1 : -1, t = a();
      dinero.push({ piezas: billete(), en: [X + s * (3 + t * 15 + a() * 4), 6 + Math.sin(t * Math.PI) * 9 + a() * 5, 25 + a() * 16], giro: [-40 - a() * 70, a() * 360, (a() - 0.5) * 80], escala: 0.8 + a() * 0.55, capa: 'dinero' });
    }
    const fajos = [[-13.5, 19.5, 20], [-11.2, 18.6, -35], [-12.4, 19.2, 5, 1], [12.6, 18.8, -15], [8.4, 17.6, 30]];
    return {
      id: 'miniatura-4', talla: [1920, 1080], muestras: 128, sombras: 3072, sombra: { centro: [X, 3, 30], radio: 30 },
      luz: dia({ rebote: { color: '#d9c6ff', fuerza: 0.34 }, contra: { de: [0.6, 0.55, 0.9], color: '#ffe9a8', fuerza: 1.8, blando: 4 }, niebla: { color: '#c8ecff', cerca: 70, lejos: 260, hasta: 0.75 } }),
      camara: { de: [X + 0.6, 16.5, -0.5], a: [X - 0.4, 6.4, 30], fov: 50, giro: 2, lente: { apertura: 0.1, foco: 24 } },
      modelos: [
        parcela(6), parcela(7), parcela(8),
        ...['zona/1', 'zona/2', 'muro/1'].map((n) => ({ piezas: modelo(n), rugosidad: 0.9, capa: 'fondo' })),
        { piezas: [P('b', [900, 2, 900], [0, -7, 300], '#4fc3f7')], capa: 'fondo', sinSombra: true },
        // primera fila: el mejor en el centro, como los ordena el juego
        mascota('lion', 'Golden', -0.4, 21.5, 1.38, { ojos: FELIZ, estrellas: true, abre: 30 }),
        mascota('piggy', 'Rainbow', 9.4, 21.5, 1.3, { giro: 14, tumba: -8, estrellas: true }),
        mascota('bunny', 'Candy', -9, 22.5, 1.3, { ojos: FELIZ, giro: -16, tumba: 9 }),
        // segunda fila, en los huecos de la primera
        mascota('fox', 'Rainbow', 6, 31.5, 1.55, { giro: 8, tumba: 6, estrellas: true }),
        mascota('cow', 'Golden', -7.6, 31.5, 1.45, { giro: -10, tumba: -6 }),
        mascota('penguin', 'Frozen', 15.2, 30, 1.5, { ojos: FELIZ, giro: 24 }),
        mascota('chick', 'Golden', -15, 29, 1.6, { ojos: PASMO, giro: -24 }),
        // tercera fila: asoman los altos
        mascota('giraffe', 'Golden', -10.6, 42, 1.4, { ojos: FELIZ, giro: -14 }),
        mascota('cosmic_unicorn', 'Rainbow', 0.4, 41, 1.7, { ojos: FELIZ, salto: 1 }),
        mascota('disco_cow', 'None', 10, 42, 1.45, { giro: 14 }),
        ...dinero,
        ...fajos.map(([x, z, g, piso = 0]) => ({ piezas: fajo(), en: [X + x, 0.75 + piso * 0.72, z], giro: [0, g, 0], escala: 1.15, capa: 'sujeto' })),
        { piezas: muneco({ peinado: 'gorra', ropa: '#ff3d5a', ropa2: '#ffe14c', brazoI: [0, 0, -148], brazoD: [0, 0, 148], piernaI: [0, 0, -10], piernaD: [0, 0, 10], cabeza: [0, 0, -7] }), en: [X - 12.2, 2.6, 16.8], giro: [0, -18, 4], escala: 1.08, capa: 'primero' },
        ...[[-14.8, 9.4, 18, 30], [-8.6, 10.6, 19, -40]].map(([x, y, z, g]) => ({ piezas: billete(), en: [X + x, y, z], giro: [-70, g, 18], escala: 1.1, capa: 'primero' })),
      ],
      capas: [
        { tipo: 'cielo', colores: [[0, '#1668e8'], [0.3, '#4fb8ff'], [0.6, '#e6f9ff']] },
        { tipo: 'rayos', en: { mundo: [X, 6, 34] }, n: 18, color: '#fff6b8', alfa: 0.7, hasta: 0.75 },
        { tipo: '3d', capa: 'fondo', desenfoque: 2.5 },
        { tipo: 'halo', en: { mundo: [X, 6, 30] }, r: 820, color: '#fff0a0', alfa: 0.55 },
        { tipo: '3d', capa: 'dinero', contornos: [{ px: 3, color: '#0f4a22' }] },
        { tipo: '3d', capa: 'sujeto', contornos: [{ px: 4, color: TINTA }] },
        { tipo: '3d', capa: 'primero', contornos: [{ px: 9, color: '#ffffff' }, { px: 4, color: TINTA }] },
        { tipo: 'destellos', puntos: [[[-3, 10.5, 20.5], 62], [[-8, 8, 30], 48], [[-16, 6.4, 28], 40], [[12.6, 14, 41], 52], [[2.4, 3, 20], 34]].map(([[x, y, z], r]) => ({ en: { mundo: [X + x, y, z] }, r })) },
        { tipo: 'resplandor', alfa: 0.5 },
        rotulo('RICH!', [0.04, 0.275], 260, ['#fff9a8', '#ffb81f'], '#1f9d46', { fuera: '#10301c' }),
      ],
    };
  };
  return [icono(), combo(), titan(), nyx(), corral()];
}
