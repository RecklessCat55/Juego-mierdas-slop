# Animales voladores

Idea de quien encarga el juego: animales que vuelan, más exclusivos porque hace falta la rampa para darles.
Estado: **programado** (sin publicar). Usa las auras y alas de [ESPECIALES.md](ESPECIALES.md). Lo que se hizo distinto está al final.

## Cómo se cazan

1. **Llega uno.** Cada 2-3 min aparece un volador en la zona, con su sombra en el suelo, y da vueltas a la altura del salto, cerca de la rampa. Se queda
   3 turnos (75 s); si nadie lo caza, se va volando. Uno por zona a la vez.
2. **Por el suelo no se le toca:** la peonza pasa por debajo. Ni golpes, ni rayos, ni explosiones, ni cascotes llegan arriba.
3. **Rampa.** Con un volador en la zona la rampa brilla y una línea de puntos marca el salto. Saltar ya pasa cerca de él.
4. **En el aire, ¡EMBISTE!** Durante el salto (1 s) el botón cambia a 🪽 y la embestida va hacia arriba. Si lo toca, cae con él y lo aplasta contra el suelo.
   Si falla, cae sin castigo y conserva la carga.
5. **Vida: 3 toques**, no depende de la fuerza. El daño se queda hasta que se va, y cada toque es de un salto distinto. Así vale igual en la zona 1 que en la 12
   y lo decide saber conducir. Si le dan varias personas, se lo lleva cada una que le haya dado (una copia para cada quien).

**Primera vez:** el primero de cada jugador cae con 1 toque, y una ayuda de 4 s dice «¡Salta por la rampa!».

## Quiénes son

Una especie nueva por zona, solo voladora, con cuerpo propio (no un animal de tierra con alas): abeja reina, búho, pez volador, buitre con gafas, tucán,
murciélago, dragón de nieve, libélula, hada gominola, dron, fénix y ballena estelar. El reparto y los nombres se ajustan al tema de cada zona.

- Rareza nueva a la vista, **Volador** (🪽 azul cielo), con fila propia en el álbum. Ganan como un legendario de su zona.
- Pueden salir con mutación, igual que los demás. Un volador arcoíris es lo más raro que se ve en el campo.
- En el corral **vuelan de verdad**, dando vueltas por encima de los otros. En la casita duermen en una percha.
- En los duelos, carácter propio: `fly`, una vez por animal, pasa por encima de una jugada de 🛡️ Plantarse y no la pierde.
- No los da ningún código, tienda ni regalo: solo se cazan. Eso es lo que los hace exclusivos.

## Automático

Puede pillar una rampa por casualidad, pero **no embiste en el aire**: no caza voladores. Es un motivo para coger el mando.

## Datos y seguridad

- `Species.list` guarda el orden en la red y el `id` en los perfiles: las nuevas van **al final** de la lista, sin mover ninguna.
- `air = true` en el animal; `RunSim` y `RunBlows` lo saltan en todo lo que sea suelo. La posición sale de una función pura con semilla y hora
  (como `Herding`), igual en cliente y servidor. El toque en el aire lo decide el servidor.
- Las especies nuevas no entran en el sorteo normal, ni en misiones de «vence X», ni cuentan para el premio de álbum completo de zona de quien ya lo tenía.
- El bonus de álbum sube con ellas: comprobar con `tests/balance` que los renaceres no cambian más de un 10 %.

## Pruebas

Por el suelo no se le hace daño de ninguna forma · salto y embestida bien apuntados lo tocan, y sin embestir no · predicción igual en cliente y servidor ·
el automático no caza ninguno en 2 h · conduciendo bien, uno de cada 2-3 que aparecen · nadie cobra dos veces ni se pierde la copia de otro ·
perfil antiguo intacto · la rampa y el volador se ven en móvil pequeño.

## Lo que difiere del diseño

- **Duelos:** `fly` sirve una vez **por equipo** y duelo, no por animal: con tres voladores, repetir Embestir ganaba 3 de cada 4.
  Aun así repetir Embestir gana un 58-59 %: en la prueba de equilibrio el volador lleva el margen del pesado (0,15), no el de 0,06.
- **Álbum:** el volador no cuenta para el premio de zona completa de nadie (tampoco de quien aún no lo tenía).
- **Misiones:** cazar un volador suma a su propia cuenta (`stats.flyers`), no a vencidos, grandes, mutantes ni épicos.
- **Copias:** quien remata lo cobra al verlo caer; los demás que le dieron, en ese momento. Quien se ha ido antes se queda sin él.
- **En el aire** tocar el suelo también embiste hacia el volador (no hay otro sitio al que ir). No se le puede apuntar desde el suelo.
- **Percha:** enseña como mucho 3 y sólo en tu casita (la casita es privada).
- **Clima:** no nace con la mutación del cielo, pero el cielo puede mutarlo mientras vuela, como a los demás.
- **Medidas** (`Config.Air`): da vueltas 22 studs por delante de la rampa (radio 7) y se desliza a la nueva al cambiar el turno; la subida mide 22 studs.

## Medido (`tests/balance`, 12 semillas, 125 min)

Quien va a por ellos caza 1 de cada 3 que aparecen; el automático, ninguno. Los renaceres totales no cambian (81 antes y después).
El primer renacer medio (24 semillas) pasa de 19:54 a 22:12 (+12 %) para un robot que persigue **todos** los voladores; sin perseguirlos es 20:19 (+2 %).
