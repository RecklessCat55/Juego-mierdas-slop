# Fusionar coches, por familias

Pedido: fusionar coches con características, y fusiones de fusiones; «si es caótico, por familias: comida con comida, pato con gato».

## 1. Seis familias × seis características = 36 coches

**Sólo se fusionan coches de la misma familia.** Cada familia tiene las seis características, una por coche.

| | 🍀 Suerte | 💨 Ligero | 🔥 Ardiente | 🧊 Helado | 🔁 Eco | 👑 Jefe |
|---|---|---|---|---|---|---|
| 🍔 Comida | melon | banana | pizza | icecream | cactus | burger |
| 🐾 Animales | cat | duck | dino | penguin | frog | shark |
| 🏠 Casa | soap | sneaker | toaster | bathtub | toilet | goldthrone |
| 🔧 Taller | crayon | woody | robot | brick | piano | glitch |
| 🐉 Leyendas | unicorn | phoenix | dragon | kraken | nyx | king |
| 🚀 Cosmos | moon | rocket | volcano | ufo | blackhole | galaxy |

| | En el circuito | En carrera |
|---|---|---|
| Suerte | Cada 10 vueltas, una vale ×3 (contador a la vista) | Mejores cajas |
| Ligero | Vuelta un 15 % más rápida | Más velocidad |
| Ardiente | +4 % por vuelta seguida, hasta +40 % | El turbo dura más |
| Helado | Con lluvia o nieve vale ×1,75 | No resbala |
| Eco | Cada 4 vueltas, una puerta cuenta dos veces | El derrape carga doble |
| Jefe | Los demás coches ganan un 6 % más | Sale con ventaja |

## 2. Reglas

- **A + B → carrocería de A, piezas de B y las dos características.** Botón 🔄 para darles la vuelta antes de pagar.
- Vale lo de los dos ×1,15 y ocupa **un solo sitio** del garaje. Cuesta la mitad de lo que valen los dos.
- **Fusión de fusiones:** una vez más (4 coches, hasta 4 características). La misma característica repetida suma, tope ×2.
- Tamaño y acabado: el mejor de los dos. Ves el resultado exacto antes de pagar: ni azar ni Robux.
- **Separar** cuando quieras: vuelven los dos tal como eran. Se desbloquea con el cuarto coche; la primera es gratis y guiada.
- Datos: `Car = { c, z, m, p: { Car }? }` con los dos padres. `shared/Util/Fusion.luau` puro con spec: `valid`, `preview`, `traits`, `name`.
  El servidor comprueba familia, profundidad ≤ 2, que sean tuyos y distintos, y cobra todo o nada.

## 3. Cómo se ve: `shared/Art/FusionArt.luau`

Carrocería, cara y color de A; corona, cola y ruedas de B colocadas con `mount` (COCHES.md). La segunda fusión añade los lados
del tercero, la estela del cuarto y una costura dorada. Tope 46 y 54 piezas; ligero, 18.
Nombre: principio de uno y final del otro (*Pato* + *gato* = **Patogato**); la segunda, «Súper…».

**Una receta especial por familia**, con modelo a mano y las dos características dobladas: burger+icecream (Menú Gigante) ·
duck+cat (Patogato) · sneaker+toilet (Zapaváter) · robot+piano (Robopiano) · dragon+unicorn (Dragoncornio) · rocket+ufo (Cohetovni).

**Álbum:** una página por familia con sus 15 parejas en silueta. Completar la página: +10 % a esa familia para siempre.

**La máquina:** batidora de juguete; entran, chocan tres veces y el nuevo sale conduciendo a tu pista (2 s la primera vez, 0,5 s
después). Al elegir uno, los de otras familias se apagan. Botón «⭐ Mejor mezcla».

## 4. Se da por bueno

Las 180 mezclas se construyen dentro de presupuesto (una hoja con todas) · guardar, cargar y separar devuelve lo mismo · quien fusiona va
un 15-25 % más rápido y ninguna familia gana a otra de su nivel por más de un 10 %.
