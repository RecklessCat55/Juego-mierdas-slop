import { P, pon } from '../../piezas.js';
export default function ({ modelo, datos }) {
  const luz = { sol: { de: [-0.55, 0.85, -0.75], color: '#fff3dc', fuerza: 1.25, blando: 3 }, contra: { de: [0.8, 0.5, 0.9], color: '#8fe6ff', fuerza: 1.5, blando: 4 }, cielo: { arriba: '#6bb8ff', medio: '#cfeaff', fuerza: 0.42 }, rebote: { color: '#ffffff', fuerza: 0.2 }, relleno: { de: [0.4, 0.1, -1], color: '#fff0f6', fuerza: 0.16 } };
  const hoja = (id, nombres, cols, paso, alto, k = 1, mut = '') => {
    const filas = Math.ceil(nombres.length / cols), W = cols * paso, H = filas * alto;
    return { id, talla: [1600, Math.round(1600 * H / W)], muestras: 24, luz, camara: { de: [W * 0.35, H * 1.1, -H * 3.2 - 20], a: [0, 0, 0], fov: 2 * Math.atan(H * 0.56 / Math.hypot(W * .35, H * 1.1, H * 3.2 + 20)) * 180 / Math.PI }, sombra: { centro: [0, 0, 0], radio: W * 0.6 },
      modelos: nombres.map((n, i) => ({ piezas: modelo(n + mut), en: [W / 2 - ((i % cols) + 0.5) * paso, H / 2 - (Math.floor(i / cols) + 1) * alto + 0.4, 0], giro: [0, -28, 0], escala: k, capa: 'a' })),
      capas: [{ tipo: 'cielo', colores: [[0, '#3f6fb5'], [1, '#89b6e8']] }, { tipo: '3d', capa: 'a' }, { tipo: 'resplandor', alfa: 0.7 }] };
  };
  const tops = ['wood', 'rubber', 'saw', 'hammer', 'magnet', 'drill', 'comet', 'storm', 'twin', 'gravity', 'phoenix', 'star', 'crown', 'lanegra'].map((x) => 'peonza/' + x);
  const an = ['chick', 'bunny', 'piggy', 'cow', 'squirrel', 'fox', 'raccoon', 'bear', 'disco_cow', 'crab', 'seagull', 'turtle', 'flamingo', 'gecko', 'fennec', 'camel', 'scorpion', 'taco_cat', 'frog', 'parrot', 'monkey', 'tiger', 'meerkat', 'zebra', 'giraffe', 'lion', 'banana_duck', 'penguin', 'seal', 'polar_bear', 'mammoth', 'duck', 'beaver', 'crocodile', 'capybara', 'king_capybara', 'gummy_bear', 'cotton_sheep', 'donut_cat', 'choco_moose', 'magma_slug', 'fire_fox', 'lava_turtle', 'baby_dragon', 'robo_rex', 'alien_blob', 'moon_bunny', 'astro_dog', 'space_whale', 'shadow_cat', 'glitch_goose', 'void_axolotl', 'cosmic_unicorn', 'galaxy_cat'].map((x) => 'animal/' + x);
  const grandes = ['cow', 'lion', 'giraffe', 'king_capybara', 'robo_rex', 'baby_dragon', 'cosmic_unicorn', 'galaxy_cat', 'mammoth', 'tiger', 'void_axolotl', 'crocodile', 'polar_bear', 'choco_moose', 'flamingo', 'space_whale'].map((x) => 'animal/' + x);
  return [hoja('cat-peonzas', tops, 7, 6.6, 6), hoja('cat-animales', an.slice(0, 27), 9, 9, 10.5, 1, '/None'), hoja('cat-animales2', an.slice(27), 9, 9, 10.5, 1, '/None'), hoja('cat-arcoiris', grandes, 8, 9, 11, 1, '/Rainbow'), hoja('cat-oro', grandes, 8, 9, 11, 1, '/Golden'), hoja('cat-hielo', grandes, 8, 9, 11, 1, '/Frozen'), hoja('cat-sombra', grandes, 8, 9, 11, 1, '/Shadow')];
}
