# Animales especiales: cada uno, único

Pedido de quien encarga el juego: «que todos los especiales se sientan únicos; por ejemplo, que los arcoíris vayan cambiando de color con
un toque neón». Hoy cada mutación es sobre todo un tinte y una estela de su color.
Estado: **programado** (sin probar en Roblox de verdad). Va después del corral y antes de los duelos.
El cuerpo de cada mutación está en `Art/AnimalArt`, los números en `Util/Aura` y el efecto en `Controllers/Specials`.

Regla: se reconocen **de lejos, en silueta y en movimiento**, sin leer el nombre. Cada uno tiene material, movimiento, partículas, sonido y
forma de caer propios. Se ven igual en el campo y en el corral. En las ventanas (casita, «Mis animales», tarjeta de caza, renacer) van
con su cuerpo y sus colores, sin partículas ni neón, y solo el arcoíris cambia de color, mientras se ve. El álbum
enseña especies sin mutación, así que no hay nada que animar. Los duelos, cuando se programen, usarán
`Specials.attach`.

| Especial | Cuerpo | Se mueve y suelta | Al caer | Sonido |
|---|---|---|---|---|
| 🌟 Dorado | Metal pulido, collar neón y un destello de ocho puntas flotando | Un brillo lo recorre cada 3 s; deja moneditas | Fuente de monedas | Campanilla |
| ❄️ Hielo | Cristal translúcido, pinchos de hielo en el lomo y la cabeza | Vaho y escarcha en el suelo que pisa | Se rompe en cristales | Cristal |
| ⚡ Eléctrico | Oscuro con rayas neón amarillas que parpadean, orejas y cola en zigzag | Pequeños rayos entre orejas y cola; da tirones | Rayo del cielo | Chispazo |
| 🍬 Caramelo | Rayas de bastón rosa y blanco, brillo de azúcar y una piruleta en la cabeza | Bota como gelatina; deja virutas | Estalla en caramelos | Pop |
| 🌈 Arcoíris | **Neón suave; el color recorre todo el arcoíris en 4 s, de la cabeza a la cola, como una ola.** Lo grande va mate; cresta en arco y franjas en los costados, neón; ojos y hocico no cambian | Estela con los siete colores | Un arcoíris cruza el campo | Arpa que sube |
| 🌑 Sombra | Casi negro, ojos y bordes neón violeta | Humo que sube; a ratos se vuelve medio transparente | Se deshace en humo y vuelve al suelo | Susurro grave |

- **Legendarios:** aro propio en el suelo y entrada con columna de luz. **Secretos** (son 6, no 5): aro doble y además un gesto que solo hace ese
  animal: la vaca disco gira su bola de luces, el gato taco pierde lechuga, el pato plátano se pela, el rey capibara lleva corona flotante, el
  gato galaxia tiene estrellas moviéndose por los costados y el robo-rex barre con la luz de su visor.
- **Tamaños:** el Enorme hace temblar un poco el suelo al andar (una sacudida leve de cámara si está cerca; en el corral no); el Titán, además,
  levanta polvo y suena grave.
- **Sonidos:** no hay audios nuevos. Son efectos del juego con otro tono (`Aura.KINDS`): como mucho uno cada 4 s entre todos al caer, y de
  ambiente solo tras 11 s de silencio.
- Si se juntan (Titán arcoíris), manda la mutación en el color y el tamaño en el paso.

## Límites

- Nada de esto cambia vida, dinero ni probabilidades: solo se ve y se oye.
- Todo en el cliente, en **un solo bucle** para todos. El color cambia 10 veces por segundo, no en cada fotograma. Con efecto completo, los
  12 más cercanos; el resto conserva cuerpo y color. Gama baja: sin partículas ni luces.
- Una luz de verdad (`PointLight`) solo en legendarios y secretos, y 4 a la vez como mucho.
- «Menos movimiento»: los colores cambian muy despacio (la vuelta, en 30 s) y nada parpadea. Nunca más de 3 destellos por segundo, en ningún
  modo: lo que parpadea va al compás. El ajuste «Menos efectos» del juego es la gama baja, y además cuenta como «menos movimiento».
- El color no es la única pista: cada uno lleva forma o movimiento propio, para quien no distingue colores.
- Al apuntarlo o golpearlo, el destello de golpe se ve por encima del efecto.

## Pruebas

Cada mutación tiene cuerpo, partículas, caída y sonido, y no hay dos iguales · con 40 especiales en pantalla no se pasa de 12 completos ni de 4 luces ·
al irse un animal no queda nada suelto · gama baja y «menos movimiento» se respetan · fotos de los seis juntos: se distinguen también en gris.

## Segunda parte: auras, anillos y alas

Pedido de quien encarga el juego: auras flotantes (ParticleEmitter) y anillos de energía o alas (Beam). Estado: **programado** (sin
probar en Roblox de verdad).

**Cuanto más raro, más lleva encima.** Así se sabe de lejos cuál vale más, y las alas siguen impresionando.

| Quién | Aura | Anillo | Alas |
|---|---|---|---|
| Con mutación | Sí, la suya | — | — |
| Legendario | Destellos de su color | Uno, inclinado, girando a la altura del cuerpo | — |
| Secreto | Destellos rosas | Dos cruzados, girando al revés | Sí |
| TITÁN con mutación | Sí, la suya | Uno, del color de la mutación | Sí, de la mutación |

El anillo sustituye al aro de piezas del suelo (menos piezas). Si coinciden varias filas, se queda lo mayor de cada columna; el color, de la mutación.

| Mutación | Aura (sube despacio alrededor, no tapa la cara) | Alas |
|---|---|---|
| 🌟 Dorado | Motas de oro que suben y se apagan | Plumas doradas, aleteo lento |
| ❄️ Hielo | Copos que caen en espiral | Tres esquirlas rectas, casi quietas |
| ⚡ Eléctrico | Chispas cortas que saltan hacia fuera | Zigzag que da tirones |
| 🍬 Caramelo | Virutas de colores que flotan | Alas redondas de hada, aleteo rápido |
| 🌈 Arcoíris | Motas que recorren los siete colores | Cada pluma de un color, con la misma ola del cuerpo |
| 🌑 Sombra | Humo violeta desde el suelo | De murciélago, medio transparentes |

### Cómo

- **Anillo:** 2 `Beam` sin textura, `FaceCamera`, entre dos `Attachment` opuestos a distancia R, con el eje X tangente. `CurveSize` = 4/3 · R (se
  desvía un 1,8 % del círculo). Gira el `Attachment` padre, no cada `Beam`.
- **Alas:** 3 `Beam` curvos por lado que salen del lomo, anchos en la base y en punta al final. Aletean moviendo las puntas. Nacen detrás de la cabeza y
  no bajan del lomo: ni tapan la cara ni esconden a otro animal.
- **Aura:** un solo emisor por animal, el que ya existe rehecho; no se añade otro. Dibujos internos de Roblox (`sparkles_main`, `smoke_main`).
- **Cinta (`Trail`):** al andar en el campo, dos `Attachment` en el lomo (uno arriba y otro abajo) y vida de 0,3-0,5 s. Arcoíris: los siete colores,
  y sustituye a su emisor de estela, que era el más caro (16 por segundo). Secretos y TITÁN con mutación: de su color. Los demás, sin cinta.
  En el corral no hay: están quietos.
- **Explosión (`Emit`, con `Enabled` apagado):** 20 partículas del aura al aparecer en el campo, al llegar al corral, al fijarlo con el corazón y al
  ganar un duelo. Usa el emisor del aura; si no lo tiene encendido por el tope, no hay explosión.
- **Encendido suave:** tamaño y transparencia entran y salen poco a poco, nada aparece de golpe. Motas, copos y chispas pegadas al animal
  (`LockedToPart`); humo y virutas, sueltos, para que se queden atrás.
- Todo dentro de `Specials` y de su único bucle. `Aura.luau` decide quién lleva qué, puro y con pruebas.

### Lo que quedó distinto al programarlo

- **Anillo:** no hay un `Attachment` padre; cada fotograma se colocan sus dos extremos, que cuelgan de la raíz del animal.
- **Vaho del hielo:** como solo hay un emisor y ahora es el aura (copos), el vaho son nubecitas sueltas y solo sale al andar.
- **Alas:** «los 4 más cercanos» son los 4 más cercanos **que llevan alas**. Sin mutación (secretos) son plumas rosas.
- **Anillos:** con muchos secretos juntos, para no pasar de 60 `Beam` todos conservan un anillo y los más lejanos pierden el segundo.
  Los que no están entre los 12 completos ya no llevan aro.
- **Explosión:** como mucho una por segundo entre todos (así no se pasan las 80 partículas); la que no sale en 1,5 s se pierde. La de
  ganar un duelo la ve quien pelea (sobre el animal que queda en pie), no quien mira desde la plaza.
- **Encendido suave:** entran poco a poco (partículas en tamaño y transparencia; anillos y alas creciendo de grosor). Al perder el turno
  entre los 12 se quitan de golpe.

### Dibujos propios (tercera parte, planificada)

El dueño no las quiere **por ahora**, pero sí planificadas para que las haga Claude de principio a fin. Van después de los voladores. Antes de subir nada a
su cuenta se le enseñan y se le pregunta. Hasta entonces todo sale sin ellas.

| Dibujo | Tamaño | Para | Cómo es |
|---|---|---|---|
| `glow` | 256×256 | Auras | Resplandor redondo que se apaga hacia el borde |
| `feather` | 256×512 | Alas | Una pluma con nervio central y punta suave |
| `flow` | 512×128 | Anillos, cintas | Banda de energía que se repite sin costura a lo largo |

1. **Dibujar** con un programa propio, `herramientas/texturas.py`, igual que los sonidos: en blanco y gris con fondo transparente, para que el juego les ponga
   el color de cada especial. Con tres basta para todos.
2. **Comprobar** antes de enseñar: `flow` casa por los dos lados, los bordes llegan a transparente del todo, y se leen a 32 píxeles.
3. **Enseñar** al dueño una foto de antes y después en el arcoíris, un legendario y un secreto. **Sin su sí, no se sube.**
4. **Subir** con un paso nuevo `texturas` de `publicar.py`, que apunta los números en `publicacion.json` y genera `src/shared/TextureIds.luau`
   (0 = sin dibujo). Repetir la orden no sube nada dos veces.
5. **Usar:** con número, el emisor o el `Beam` lleva `Texture`, y los anillos usan `TextureSpeed` para que la energía fluya. Con 0, como ahora. Si Roblox
   rechaza uno, ese sigue sin dibujo y los demás funcionan.
6. **Probar:** con los tres, con ninguno y con uno rechazado; los mismos topes de partículas y `Beam`.

### Límites

- Solo en los 12 con efecto completo. Alas en los 4 más cercanos; el resto conserva el anillo. Como mucho 60 `Beam`, 6 `Trail` y 80 partículas por segundo entre todos.
- Gama baja: sin aura ni alas, con anillo quieto. «Menos movimiento»: anillo y alas casi quietos.
- En las ventanas no se ven: la ficha pone una insignia (✨ aura, 💫 anillo, 🪽 alas) para que se sepa lo que lleva.
- El color de cada especie sigue leyéndose: `LightEmission` 1 solo en líneas finas.
- La peonza, el apuntado y el resplandor de golpe van siempre por encima.

### Pruebas

Tabla de quién lleva qué, entera · 40 raros juntos no pasan los topes · al irse no queda ningún `Beam`, `Trail` ni `Attachment` · una explosión por suceso, no varias · gama baja y «menos movimiento» ·
el anillo sigue al animal al andar, al botar y en el corral · los contactos no cambian.
