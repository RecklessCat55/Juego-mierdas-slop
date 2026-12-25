# El subidón

Pedido: «súbele la dopamina, más estímulos visuales, se está desaprovechando la idea».

Qué falla hoy: hay efectos, pero **sueltos y siempre iguales**. El golpe 40 se ve como el golpe 1, el dinero
es un número que cambia y una mejora no cambia nada a la vista. Se arregla con un sistema, no con más confeti:

1. **Escala.** Todo sube de intensidad según lo bien que vas (la Fiebre).
2. **Se toca.** El dinero sale de los bichos y de los coches, cae, rebota y vuela al contador.
3. **Se cuenta.** Cada tirada acaba en un recuento que se va multiplicando a golpes.
4. **Se queda.** Lo que mejoras se ve en la peonza, en los coches y en tu isla.
5. **Se ve venir.** Siempre hay algo que brilla un poco más allá.

Límites (el público es joven): nada de azar pagado nuevo, ni «casi te toca» de mentira, ni prisas falsas. Lo grande
celebra algo que ha pasado de verdad. Nunca más de 3 destellos por segundo, ni pantallazos blancos.
Con `Fx.isCalm()`: mismas recompensas, sin sacudidas, sin cámara lenta y sin cambio de colores de golpe.

## 1. La Fiebre (los dos juegos)

`kit/shared/Hype.luau`, puro y con spec. Un número de 0 a 100 y seis niveles.

```lua
Hype.new(value: number?): State
Hype.feed(state, points: number, now: number, auto: boolean): number?   -- nivel nuevo si cambia
Hype.step(state, now: number): number?                                  -- enfriar; nivel nuevo si cambia
Hype.level(state): number        -- 0..5
Hype.isFever(state, now): boolean
```

| Nivel | Desde | Nombre | Qué cambia a la vista (se suma a lo anterior) |
|---|---|---|---|
| 0 | 0 | – | Normal |
| 1 | 15 | Calienta | Estela del color de la peonza, chispas en cada golpe |
| 2 | 35 | Se enciende | Estela de fuego, bordes cálidos, música ×1,03, ángulo de cámara +3° |
| 3 | 60 | Arde | El suelo se ilumina a tu paso, líneas de velocidad, los bichos de delante huyen con ojos de susto |
| 4 | 85 | Locura | Estela arcoíris, monedas dobles a la vista, letras de tramo 5, música ×1,06 |
| 5 | 100 | **¡FIEBRE!** | 8 s: el mundo cambia (abajo) y **el dinero vale ×2 de verdad** |

- Se enfría 8 puntos por segundo tras 1,5 s sin sucesos, y nunca baja más de un nivel cada 2 s.
- Con el automático o AFK los puntos valen el 60 % y el tope es el nivel 4: **la Fiebre se gana jugando**. Al llegar
  al tope, el medidor late y dice «¡Conduce tú!» (una vez cada 5 min como mucho).
- Al acabar la Fiebre queda en 35: se baja del subidón, no se cae.
- La cuenta la lleva el servidor con los mismos sucesos que el cliente; el ×2 sólo lo aplica el servidor.
- **¡FIEBRE!**: 0,4 s de transición; cielo violeta con estrellas, campo o pista en colores neón que laten con la
  música (`Sound.PlaybackLoudness` suavizado, 15 veces por segundo), todo lo que cae estalla en monedas y estrellas,
  cada golpe toca la nota siguiente de una melodía (`Sfx.note`) y un aro de cuenta atrás rodea el medidor.
  Los demás jugadores te ven con la estela y una columna de luz.
- Medidor: pieza propia junto al dinero, vertical, con llama. Sin texto salvo al cambiar de nivel.

## 2. El dinero se toca: `kit/client/Loot.luau`

`Loot.burst(position, amount, tier)` y `Loot.toCounter(target)`.

- Por cantidad (comparada con tu ingreso, no en absoluto): moneda, puñado, saco, lingote, diamante. Se ve de un vistazo si algo ha sido gordo.
- Salen hacia arriba, rebotan una vez (0,35 s), se quedan un instante y vuelan **a la peonza o al coche**; al
  terminar la tirada o la vuelta, de ahí al contador. Cada llegada es un «clin» un tono más alto.
- El contador se infla con cada llegada, corre hasta la cifra y cambia de color al pasar de K a M, de M a B…
  Ese cambio de letra es un momento grande (§5).
- 48 piezas como máximo, reutilizadas; 20 en gama baja. Sólo cliente: el dinero real ya lo ha dado el servidor.

## 3. El recuento: `kit/client/Tally.luau`

Al acabar una tirada o una carrera (en el circuito, sólo en la vuelta con premio). Dura 1,8 s y **nunca frena**:
tirar otra vez lo termina de golpe.

1. Sale la cifra base y sube con las monedas.
2. Los multiplicadores caen uno a uno y **golpean** la cifra: carambolas ×1,4 → clima ×1,1 → Fiebre ×2. Cada uno
   con su sonido, más grave y más fuerte, y la cifra crece y se calienta de color.
3. Total. Si es récord: sello «¡RÉCORD!», onda por el suelo y los bichos del corral saltando.

Los multiplicadores ya existen: aquí sólo se enseñan. Si no hay ninguno, el recuento dura 0,6 s. En automático,
versión pequeña junto al contador.

## 4. Lo que mejoras, se ve

- **Peonza:** cada 10 niveles de fuerza cambia (anillo, púas, filo que brilla, aura, corona) y crece hasta ×1,5 a la
  vista (la zona de contacto no cambia). Cada 10 de giro, la estela es más larga.
- **Coches:** el valor que lleva el coche se ve encima: nada → chispas → fuego → arcoíris → corona. En la meta esa
  carga estalla en monedas según lo que vale.
- **Comprar:** onda que sale del botón y recorre la peonza o la pista. **Botón TODO:** los niveles pasan como un
  contador que acelera en 0,9 s, notas que suben, y golpe final con «+37 niveles». Es el mejor botón del juego: que lo parezca.
- **Puerta nueva:** cae del cielo, golpea, levanta polvo y la pista entera ondula.
- **Tu isla** crece por renacimientos: valla de madera → luces → fuente → estatua de tu mejor peonza → castillo. Se ve desde la de los demás.

## 5. Momentos grandes: `kit/client/Show.luau`

`Show.big(priority, seconds, play)`: **un solo protagonista a la vez**. Si hay uno en marcha, el menor espera (máximo 4 s) o se
queda en pequeño. Mientras dura, lo pequeño baja a la mitad y la música se aparta.

- **Romper un muro:** cámara lenta de 0,35 s sólo a la vista (el reloj de sucesos se recupera), trozos con luz detrás y
  la zona nueva entrando en color de fuera adentro.
- **Golpe final:** cuando cae el último de un grupo de 5 o más, 0,25 s lentos y todos saltan por los aires.
- **Bicho raro o mutado:** columna de luz **visible desde donde tiras**. Eso es lo que hace tirar otra vez.
- **Bicho o coche nuevo:** silueta → caja que tiembla (0,6 s) → sale → rareza. La repetición dura 0,3 s.
- **Cambio de letra del dinero, renacer, mundo nuevo:** el momento más grande que hay, distinto cada uno.

## 6. Cada juego tiene su idea propia

**Peonzas: la fiesta de los bichos.** Los bichos del campo bailan al ritmo de la música y miran a la peonza cuando se
acerca. Los de tu corral son la grada: brincan con las carambolas y tiran confeti en los récords. Sobre el corral se
ven salir monedas de cada bicho, así que el AFK también se mira a gusto.

**Coches: tu circuito suena.** Cada puerta toca una nota de la escala, según su sitio; cuanto más nivel, más
instrumentos. La nota espera como mucho 60 ms para caer a tiempo. Con varios coches, **tu circuito compone su propia
canción**, y ampliarlo la cambia. Las puertas se encienden en ola al paso, y pasar por todas da un acorde y «¡VUELTA LLENA!».
En las carreras: líneas de velocidad con el turbo, chispas que cambian de color al cargar el derrape, «¡POR LOS
PELOS!» al rozar a otro (carga turbo) y golpe de cifra al ganar puesto.

### Escenario limpio

Para que se vea todo esto hay que hacerle sitio. Mientras la peonza gira o corres una carrera, los menús de los lados
y las mejoras **se apartan** (0,2 s) y vuelven al acabar; quedan dinero, medidor de Fiebre y el botón de acción.
En automático no se apartan: se quedan a media transparencia y vuelven al tocar.
En el móvil los botones TODO dejan el zigzag: una sola columna pegada a su mejora, con su misma altura, como si fuese
la oreja del mismo botón.

## 7. Ritmo que se comprueba

Los bots apuntan cada estímulo por tamaño y la prueba falla si pasa más tiempo del debido:

| Tamaño | Ejemplos | Jugando | Automático |
|---|---|---|---|
| Mínimo | golpe, moneda, nota de puerta | 1,2 s | 2 s |
| Pequeño | caída, placaje, nivel de Fiebre | 6 s | 12 s |
| Medio | recuento con multiplicador, mejora, bicho nuevo | 25 s | 45 s |
| Grande | Fiebre, muro, raro, récord | 90 s | 3 min |
| Enorme | mundo nuevo, renacer, Nyx, jefe | 6 min* | 12 min |

\* A partir de la primera hora, 12 min.

**El primer minuto y medio está medido:** 5 s primera tirada · 8 s primera explosión de monedas · 15 s primera mejora
que se nota · 35 s primer muro · 50 s primer bicho del corral · **antes de 90 s, primera Fiebre garantizada**.

Equilibrio: con la Fiebre y sin ella los tiempos de renacer son los mismos (se sube el coste, no se regala progreso).

## 8. Orden

1. **Peonzas, fase 1b** (en cuanto cierre la 1): Hype, Loot, Tally, Show, medidor, Fiebre, muro, peonza que cambia.
2. **Coches, fase 1b**: lo mismo del kit ya hecho + el circuito que suena + valor a la vista + puerta que cae.
3. El resto (islas que crecen, grada, cajas) con la fase siguiente de cada juego.

Aceptación: spec de Hype, prueba de ritmo del §7, 48 piezas como mucho en vuelo, menos de 1 ms por fotograma en el simulador, ninguna
letra encima de otra en los cuatro dispositivos y fotos de los niveles 0, 3 y 5 en las que **se distinga el nivel sin leer nada**.
