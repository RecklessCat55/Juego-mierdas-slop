export default function ({ modelo, datos }) {
  const luz = { sol: { de: [-0.55, 0.85, -0.75], color: '#fff3dc', fuerza: 1.25, blando: 3 }, contra: { de: [0.8, 0.5, 0.9], color: '#8fe6ff', fuerza: 1.2, blando: 4 }, cielo: { arriba: '#6bb8ff', medio: '#cfeaff', fuerza: 0.5 }, rebote: { color: '#ffd9c0', fuerza: 0.3 }, relleno: { de: [0.4, 0.1, -1], color: '#fff0f6', fuerza: 0.2 } };
  const ids = ['woody','brick','crayon','banana','sneaker','soap','duck','toaster','burger','bathtub','pizza','cactus','cat','shark','melon','robot','piano','frog','dino','unicorn','toilet','icecream','rocket','penguin','dragon','kraken','ufo','volcano','king','phoenix','moon','glitch','goldthrone','nyx','galaxy','blackhole'];
  const hoja = (id, lista, mut) => ({ id, talla: [1800, 1200], muestras: 12, luz, sombra: { centro: [0, 0, 0], radio: 60 }, camara: { de: [-14, 62, -84], a: [0, -2, 2], fov: 36 },
    modelos: lista.map((c, i) => ({ piezas: modelo(`coche/${c}/${mut}`), en: [(2.5 - (i % 6)) * 11, 0, (2.5 - Math.floor(i / 6)) * 12 - 0], giro: [0, -28, 0], capa: 'f' })),
    capas: [{ tipo: 'cielo', colores: [[0, '#8fa6c8'], [1, '#cfd8e8']] }, { tipo: '3d', capa: 'f' }] });
  const arco = (id) => ({ id: 'cat-puertas', talla: [1800, 900], muestras: 12, luz, sombra: { centro: [0, 0, 0], radio: 70 }, camara: { de: [0, 30, -110], a: [0, 8, 0], fov: 40 },
    modelos: ['add','mult','echo','chain','convoy','pole','photo','boost','jackpot'].map((g, i) => ({ piezas: modelo(`puerta/${g}`), en: [(2 - (i % 5)) * 16, i < 5 ? 0 : 22, 0], capa: 'f' })),
    capas: [{ tipo: 'cielo', colores: [[0, '#8fa6c8'], [1, '#cfd8e8']] }, { tipo: '3d', capa: 'f' }] });
  return [hoja('cat-coches', ids, 'normal'), hoja('cat-oro', ids.slice(0, 36), 'gold'), arco()];
}
