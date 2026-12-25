import { P } from '../../piezas.js';
export default function ({ modelo, datos }) {
  const luz = { sol: { de: [-0.55, 0.85, -0.75], color: '#fff3dc', fuerza: 1.25, blando: 3 }, contra: { de: [0.8, 0.5, 0.9], color: '#8fe6ff', fuerza: 1.5, blando: 4 }, cielo: { arriba: '#6bb8ff', medio: '#cfeaff', fuerza: 0.42 }, rebote: { color: '#ffd9c0', fuerza: 0.3 }, relleno: { de: [0.4, 0.1, -1], color: '#fff0f6', fuerza: 0.2 } };
  const v = (id, ms, de, a, fov = 55, radio = 70) => ({ id, talla: [960, 540], muestras: 16, luz, sombras: 2048, sombra: { centro: a, radio }, camara: { de, a, fov }, modelos: ms.map((n) => ({ piezas: modelo(n), capa: 'f' })), capas: [{ tipo: 'cielo', colores: [[0, '#1a7bf0'], [1, '#e2f8ff']] }, { tipo: '3d', capa: 'f' }] });
  const x4 = -0.5 * 46;
  const z0 = (i) => 96 + 130 * (i - 1);
  return [
    v('v-parcela-a', ['parcela/4', 'parcela/5', 'parcela/3', 'plaza'], [x4, 26, -14], [x4, 2, 34]),
    v('v-parcela-b', ['parcela/4', 'parcela/5', 'parcela/3', 'plaza'], [x4, 30, 84], [x4, 2, 30]),
    v('v-parcela-c', ['parcela/4', 'parcela/5', 'parcela/3', 'plaza'], [x4 + 30, 14, 66], [x4, 3, 34]),
    v('v-zona9', ['zona/9', 'muro/9'], [0, 14, z0(9) + 4], [0, 8, z0(9) + 90]),
    v('v-zona10', ['zona/10', 'muro/10'], [0, 14, z0(10) + 4], [0, 8, z0(10) + 90]),
    v('v-zona11', ['zona/11', 'muro/11'], [0, 14, z0(11) + 4], [0, 8, z0(11) + 90]),
    v('v-zona12', ['zona/12', 'muro/12'], [0, 14, z0(12) + 4], [0, 8, z0(12) + 90]),
    v('v-zona3', ['zona/3', 'muro/3'], [0, 14, z0(3) + 4], [0, 8, z0(3) + 90]),
  ];
}
