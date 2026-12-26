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
