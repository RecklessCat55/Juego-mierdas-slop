# ¿Es divertido?

## Peonzas · 25-12-2026 · ronda 1 (fases 1 y 1b)

**Los primeros diez minutos jugando en serio, sí. Lo demás, no.** Cuatro jugadores simulados (`docs/PRUEBA.md`); nadie de carne y hueso.

Lo mejor: conducir contra un grupo, reventarlo y ver el dinero saltar. Primer golpe en 15 s, primer muro en 1:22, 47 decisiones por minuto.

Lo que falla, de más a menos grave:

1. **Desde el minuto 12 no tumbas nada.** Tiradas con algún vencido: 78 % en los 5 primeros minutos, 36 % en el 12, 14 % en el 15 y **0 de 44
   entre el 24 y el 30**. La vida de los animales sube ×4 por zona y la fuerza no llega. El dinero sigue entrando del corral, así que las cuentas
   salían bien y el juego estaba muerto. Las tiradas se parecen un 87 % entre sí.
2. **Quien empieza se pierde en los menús.** Ve los ocho botones desde el segundo 1 (debían ir saliendo poco a poco), 65 de 182 toques no hacen nada,
   toma 2 decisiones por minuto, no llega a la Fiebre en 8 min ni sale de la zona 1.
3. **El automático no avanza.** Sin gastar, se queda en la zona 4 y gana 62 veces menos que quien juega. Debe ser la mitad.

Menores: la burbuja «¡Cobrar!» se queda en medio de la pantalla; la ventana de Nyx salta a mitad de un lanzamiento; al volver al día siguiente te dan de golpe
lo de varias horas de juego.

Qué se cambia en esta ronda: golpe mínimo según la vida del animal, menús que aparecen de uno en uno, primera Fiebre garantizada también para quien
juega mal, compra automática en el modo automático y lo ganado sin estar rebajado.

## Peonzas · 26-12-2026 · después de la ronda 1

**Mejor: ya se tumba algo casi siempre. Aún no se cierra.** Mismos jugadores simulados; nadie de carne y hueso.

| Tiradas con algún vencido (media) | Antes | Ahora |
|---|---|---|
| Metida, minutos 0-10 | 78 % (0-5) | 81 % (1,5) |
| Metida, minutos 10-15 | 36 % en el 12 | **58 % (1,1)** |
| Metida, minutos 15-25 | 14 % en el 15 | 90 % (2,2) |
| Metida, minutos 25-33 | 0 % (24-30) | 90 % (16) |
| De fondo, 0-33 | — | 97 % (2,0) |

En las cuentas (`tests/balance 125 semillas=1`): 86-100 % por tramo y 2-4,6 de media. Renaceres conduciendo a los 29, 43, 63, 90 y 105 min;
en automático, 49 y 91.

Lo que sigue mal:

1. **El automático gana 10 veces menos en los 10 primeros minutos y 44 menos en el 25-33** (debe ser la mitad).
2. **Bajón del minuto 10 al 15** (zona 7): 58 %, y la meta es 85 %. El primer renacer sale a los 29 min y la meta es 22-27.
3. **Quien empieza** sigue con 2,8 decisiones por minuto (meta 5), 60 de 177 toques sin efecto y sin salir de la zona 1. La Fiebre sí llega.
4. Demasiados carteles a la vez: 13-22 (meta 5).
5. Falla una prueba: 364 s sin un momento enorme (tope 360).
6. Las tiradas se parecen entre el 63 y el 80 % (antes 87 %; meta, menos de 60 %).

## Peonzas · 26-12-2026 · después de la ronda 2

**Ya entretiene de principio a fin sin atascarse.** Mismos jugadores simulados; falta que lo pruebe una persona.

| Medida | Ronda 1 | Ronda 2 |
|---|---|---|
| Tiradas con algún vencido, metida 10-15 min | 58 % (1,1) | 91 % (2,2) |
| Lo mismo, metida 0-10 | 81 % (1,5) | 94 % (2,2) |
| Jugar contra automático, 0-10 min | ×10 | ×2,0 |
| Primer renacer jugando (partida) | — | 19:25 (meta 22-27; en las cuentas, 21:45-26:49) |
| Primer renacer en automático (partida) | — | aún no en el minuto 33 (en las cuentas, 20-25) |
| Quien empieza: decisiones/min · zona 2 | 2,8 · no llega | 7,6 · 4:40 |
| Quien empieza: toques sin efecto | 60 de 177 | 46 de 145 |

Causas: el muro se comía casi todo el giro de la tirada (ahora suelta cascotes sobre los animales); el automático nunca compraba peonzas y
ahorraba demasiado pronto; y la mano del tutorial no guiaba dentro de la ventana de peonzas.

En el 25-33 el automático sale a la par (×0,9), pero no es comparable: quien juega ya ha renacido y vuelve a empezar.

Para la ronda 3 (la última):

1. Desde el minuto 20 jugando: 33-40 vencidos por tirada, tiradas de 20 s, siempre en Fiebre e iguales al 87 %. Demasiado fácil y repetido.
2. Carteles a la vez: 15-21 (meta 5).
3. Quien empieza: 57 % de tiradas con premio, 159 s sin nada nuevo y 405 s sin un momento enorme.
4. En las cuentas, el automático renace por primera vez casi a la vez que quien juega.

## Peonzas · 26-12-2026 · después de la ronda 3 (la última)

**Cerrado: entretiene de principio a fin y ya no se vuelve un paseo.** Jugadores simulados. Subida como versión 7, privada.

| Medida | Ronda 2 | Ronda 3 |
|---|---|---|
| Vencidos por tirada, 15-33 min | 22,4 | 4,4 |
| Duración de la tirada, 15-33 min | 14,4 s | 7,4 s |
| Tiradas con algún vencido, por tramo | 89-100 % | 91-100 % |
| Tiempo en Fiebre | 41 % | 28 % |
| Primer renacer jugando (partida) | 19:26 | 25:23 |
| Carteles a la vez, p95 (meta 5) | 15-25 | 6-8 |
| Quien empieza: tiradas con premio | 62 % | 90 % |
| Quien empieza: máximo sin nada nuevo | 159 s | 89 s |

Causas: tras renacer caían varios muros de golpe y se seguía lanzando desde la zona 1; nombres, números y avisos salían todos a la vez; y la
embestida de quien empieza hería y pasaba de largo.

Primer fallo visto por una persona: el globo de ayuda tapaba el medidor del tiro perfecto. Arreglado, con prueba en cuatro pantallas.

Sin resolver, porque pide contenido nuevo y no más ajustes: en el 25-33, 228 s sin nada nuevo y 457 s sin un momento enorme; quien empieza, 403 s sin
uno enorme; y al principio jugar da 5,6 veces lo del automático (meta 2). Lo cubren el corral, los duelos y las fases de variedad.
