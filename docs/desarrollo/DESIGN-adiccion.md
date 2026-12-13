# Por qué engancha este género (y qué voy a meter en el juego)

Investigación sobre *Balatro*, *Ultrapool*, *Megabonk* y el género roguelite-incremental, traducida a decisiones concretas de diseño.

## Los 7 factores que aparecen en TODAS las fuentes

| # | Factor | Cómo se manifiesta en esos juegos | Qué implica para el nuestro |
|---|---|---|---|
| 1 | **Juice / feedback** | "El UI es el juego": sonidos que suben de tono, números que cuentan, animaciones de cascada. La matemática puede ser aburrida si el feedback no lo es | Faltaba casi todo. Es el mayor ROI: shake, partículas, escala de pitch, números que ruedan |
| 2 | **Patrones reconocibles** (el "póker" de Balatro) | Balatro usa manos de póker: cero fricción de entrada y espacio enorme de sinergias. Ultrapool hace lo mismo con el billar | Nuestro equivalente natural: **la secuencia de puertas de una vuelta = una "mano"**. Hay que nombrarla y premiarla |
| 3 | **Escalada exponencial con techo** | Metas exponenciales, el jugador descubre el muro solo. "Se pierde por un cálculo de 3 turnos antes" | Ya existe (×1.58), pero hay que **enseñar el muro** y hacer que la culpa sea del jugador, no del dado |
| 4 | **Recompensa variable e intermitente** | El esquema más adictivo según la psicología conductual: tamaño y momento impredecibles. Multi-nivel: tirada, tienda, re-roll, sinergia inesperada | Añadir **jackpot de vuelta**, re-rolls, y que la suerte sea *moldeable* (stat de suerte) no caprichosa |
| 5 | **"Uno más" por troceado** | Balatro: runs → antes → rondas. Megabonk: cada run da plata para el hub. Morsels pequeños = seguir jugando | Metas ya cortas (15–30 vueltas) + **hito a mitad de etapa** que premia en el momento |
| 6 | **Metaprogresión con moneda** | Megabonk: Silver desbloquea personajes/armas. Balatro: barajas y stakes | **Legado**: moneda persistente que desbloquea coches, circuitos y perks. Da sentido a morir |
| 7 | **Near-miss + reinicio sin fricción** | "Casi lo consigo", revancha inmediata, cero tiempo de carga | Pantalla de fin que dice **cuánto te faltó**, récord, y botón *Revancha* con el mismo setup |

Extras que se repiten: **romper el juego es el objetivo** (no parchear lo roto, subir la escalada), **economía con tensión gastar/ahorrar** (intereses), **descubrimiento como colección** (ver combos nuevos) y **claridad visual antes que espectáculo**.

## Las 6 implementaciones (de mayor a menor impacto)

### 1. Combinaciones de pista — el "póker" del juego ⭐ (la grande)
La secuencia de puertas que se disparan en una vuelta se evalúa como una mano:

| Combo | Condición | Efecto |
|---|---|---|
| Doblete | 2 puertas iguales seguidas | ×1.15 |
| Trío | 3 iguales seguidas | ×1.45 |
| Sándwich | mult → X → mult | ×1.6 |
| Escalera | 4 tipos distintos seguidos | ×1.5 |
| Escalera Real | 5 tipos distintos seguidos | ×2.3 |
| Doble Filo | 2+ multiplicadoras en la vuelta | +0.20 al mult. de etapa |
| Cosecha | 3+ puertas de oro | +60% del oro de la vuelta |
| Cadena Rota | cadena → puntos/mult | ×1.8 |
| Eco Perfecto | eco justo después de mult | +0.25 al mult. de etapa |
| Turbina | 2+ turbos | +20% velocidad de etapa |

Se **acumulan** (varios combos en la misma vuelta = fuegos artificiales) y se **descubren** (panel de colección). Convierte "colocar puertas" en "componer una mano".

### 2. Capa de juice
- Shake de pantalla proporcional al evento.
- Partículas: chispas al disparar una puerta, monedas al ganar oro, explosión al cerrar vuelta.
- **Escala de pitch**: cada puerta de la vuelta suena un semitono más agudo (combo audible).
- Número de puntuación que rueda y "golpea" al subir; banners de combos.
- Súper vuelta (jackpot) con flash dorado y fanfarria.

### 3. Economía con decisiones
- **Intereses** al cerrar etapa: +1 de oro por cada 10 ahorrados (máx 8) → tensión ahorrar/gastar.
- **Re-roll** de la tienda con coste creciente.
- **Saltarse el draft** a cambio de oro.

### 4. Legado (metaprogresión)
Puntos por etapa y puntuación → desbloquean coches, circuitos y perks permanentes. Progreso visible en menú y en fin de run.

### 5. Near-miss y revancha
Fin de run con "te faltaron N puntos", récord, legado ganado, siguiente desbloqueo y botón de revancha inmediata.

### 6. Hito de mitad de etapa
Al 50% de la meta: banner + oro + combustible. Recompensa en el momento, no al final.

## Riesgos que voy a evitar (también salen en la investigación)
- Juice que tapa información → shake y flash acotados, y solo en eventos importantes.
- RNG que decide runs → mantener la suerte moldeable (stat) y la tienda con re-roll.
- Runs largas (Megabonk critica runs de 6 h) → objetivo 10–20 min.
