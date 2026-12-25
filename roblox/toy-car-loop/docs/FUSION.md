# Fusionar coches

Pedido: «que se puedan fusionar los coches, que cada uno tenga una característica y vayas fusionándolos; fusiones de fusiones».

La clave para que haya miles sin modelar miles: cada coche se hace **por grupos de piezas con anclajes** (COCHES.md), y
fusionar es ponerle a la carrocería de uno las piezas del otro. A mano sólo se hacen las recetas secretas.

## 1. Cada coche, su característica

Doce, cada una en tres coches de distinta rareza. Nivel I en rarezas 1-2, II en 3-4 y III en 5-6.

| | Característica | En el circuito (AFK) | En carrera |
|---|---|---|---|
| 🍀 | Suerte | 1 de cada 12/10/8 vueltas vale ×3 | Cajas mejores |
| 💨 | Ligero | Da la vuelta 8/14/20 % más rápido | Más velocidad punta |
| 🔁 | Eco | Una puerta, por turno, cuenta dos veces cada 5/4/3 vueltas | El derrape carga dos veces seguidas |
| 💥 | Bruto | Adelantar a otro coche tuyo le da +15/25/35 % en esa vuelta | Empuja más y no pierde al chocar |
| 🧊 | Helado | Con nieve o lluvia vale ×1,5/1,75/2 | No resbala |
| 🔥 | Ardiente | +3/4/5 % por vuelta seguida, hasta +30/40/50 % | El turbo dura más |
| 🫧 | Saltarín | Las puertas «+» le dan 20/30/40 % más | Salta los obstáculos |
| 👑 | Jefe | Los demás coches ganan 4/6/8 % | Sale con ventaja |
| ⚡ | Chispa | Tus perfectos le valen +20/30/40 % | El derrape carga antes |
| 🌀 | Portal | 1 de cada 10/8/6 vueltas es instantánea | Un atajo por carrera |
| 🎵 | Rítmico | La Fiebre sube 8/12/16 % más deprisa | Turbo gratis si aceleras al ritmo |
| 🧲 | Imán | Cada vuelta se lleva un 5/8/11 % del coche de delante, sin quitárselo | Atrae cajas y turbos |

Lo de «1 de cada N» va por turno, no al azar: se ve venir con un contador en el coche.

## 2. Fusionar

- **A + B = un coche nuevo** con la carrocería de A, las piezas de B y **las dos características**. El orden importa: A+B ≠ B+A.
- Vale lo de los dos juntos ×1,15 y **ocupa un solo sitio** del garaje. Esa es la gracia: el garaje es pequeño.
- Cuesta la mitad de lo que valen los dos. Tamaño y acabado: el mejor de cada uno.
- **Fusiones de fusiones:** hasta 3 generaciones (2, 4 y 8 coches dentro). Como mucho 4 características: si salen más, eliges
  cuáles se quedan. Dos iguales se suman y suben de nivel, hasta V.
- **Sin sorpresas malas:** antes de pagar ves el modelo, las características y el valor. No hay azar ni se paga con Robux.
- **Separar** cuando quieras: vuelven los dos coches tal como eran (el dinero no). Nadie pierde su favorito.
- Se desbloquea con el cuarto coche. La primera va guiada y es gratis.

Datos: `Car = { c, z, m, p: { Car }? }`, donde `p` son los dos padres (y `c`, `z`, `m` los suyos ya calculados). Con ese árbol se dibuja, se
nombra y se separa. El servidor comprueba profundidad ≤ 3, que los dos sean tuyos y distintos, y cobra con todo o nada.
`shared/Util/Fusion.luau`, puro y con spec: `Fusion.preview(a, b, keep?)`, `valid`, `traits(car)`, `name(car, lang)`.

## 3. Cómo se ve: `shared/Art/FusionArt.luau`

- **1.ª generación:** carrocería, cara y color de A; **corona, cola y ruedas** de B, y el color de acento de B en una raya.
  Se colocan con `mount` y se escalan de 0,7 a 1,3. Costura con remaches donde se juntan.
- **2.ª:** además los lados y la cara de uno de los otros dos (párpado de uno, boca de otro) y costura dorada con chispas.
- **3.ª:** todo lo anterior y piezas de los demás flotando alrededor, costura que brilla y estela de dos colores.
- Tope de piezas: 46 / 54 / 60 enteros y 18 en ligero. Si se pasa, se quitan primero los detalles (`d`).
- **Nombre:** principio del de A y final del de B, en cada idioma: *Tibu* + *guesa* = **Tibuguesa**. 2.ª: «Súper…»; 3.ª: «Ultra…».
- **Carácter en carrera:** el peso lo pone la carrocería, el agarre las ruedas y la velocidad la cola.

## 4. Recetas secretas

Doce parejas (en cualquier orden) tienen **modelo hecho a mano**, nombre propio y una característica extra de nivel III:

Tibuguesa (shark+burger, la boca es el pan) · Patocohete (duck+rocket) · Gatostada (cat+toaster) · Unihelado
(unicorn+icecream) · Ranovni (frog+ufo) · Dragón Volcánico (dragon+volcano) · Krakenpiano (kraken+piano, ocho manos) ·
Ladrillosaurio (brick+dino) · Pingüipolo (penguin+soap) · Lunapizza (moon+pizza) · Su Majestad Nyx (nyx+goldthrone) ·
Zapatagujero (sneaker+blackhole).

Si juntas una pareja secreta sin conocerla, la vista previa enseña lo normal y un «✨ ¿?»: **sólo puede salir mejor**. El álbum
tiene su página con las doce siluetas y una pista para cada una.

**Descubridores:** la primera persona del mundo en hacer una mezcla de 1.ª generación (hay 1.260) queda apuntada: «Descubierto
por Ana». Se ve en la vista previa. Un registro por mezcla y `UpdateAsync`; si falla, no pasa nada.

## 5. La máquina

Una batidora de juguete gigante en el cuarto con dos bocas. Arrastras o eliges los dos coches; entran, dan vueltas cada vez más
rápido, chocan tres veces —cada una suelta una pieza— y se ve la silueta: caja que tiembla y **sale conduciendo** a tu
pista mientras el presentador dice el nombre. 2,5 s la primera vez, 0,6 s las repetidas; tocar lo salta.
Botón «⭐ Mejor mezcla»: propone la que más te sube el ingreso, para no andar probando 36×36.

## 6. Equilibrio y pruebas

- Bots con y sin fusiones: quien fusiona va entre 15 y 25 % más rápido, y ninguna característica aparece en más del 40 % de
  los mejores garajes. Llenar el garaje de coches sueltos no puede ganar a fusionar, ni una sola fusión enorme a dos buenas.
- Las 1.260 parejas y 500 de 2.ª y 3.ª al azar se construyen sin errores, dentro de medidas y presupuesto. Hoja con 48 para mirarlas.
- Guardar, cargar y separar: vuelve exactamente lo mismo. Perfiles viejos siguen valiendo (`p` vacío).
