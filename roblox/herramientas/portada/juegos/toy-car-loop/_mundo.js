export default function ({ modelo, datos }) {
  const luz = { sol: { de: [-0.4, 0.9, -0.5], color: '#fff3dc', fuerza: 1.2, blando: 3 }, cielo: { arriba: '#8a8cff', medio: '#ffe8d8', fuerza: 0.6 }, rebote: { color: '#ffc38a', fuerza: 0.35 }, relleno: { de: [0.4, 0.1, -1], color: '#fff0f6', fuerza: 0.3 } };
  const sin = modelo('mundo').filter((p) => p.n !== 'Ceiling');
  const v = (id, de, a, fov) => ({ id, talla: [1920, 1080], muestras: 12, luz, sombra: { centro: a, radio: 250 }, camara: { de, a, fov }, modelos: [{ piezas: sin, capa: 'f' }], capas: [{ tipo: 'cielo', colores: [[0, '#333'], [1, '#666']] }, { tipo: '3d', capa: 'f' }] });
  return [v('v-mundo-a', [-72, 50, -130], [-72, 5, 0], 60), v('v-mundo-b', [0, 30, -190], [0, 20, 100], 65), v('v-mundo-c', [0, 30, 190], [0, 20, -100], 65)];
}
