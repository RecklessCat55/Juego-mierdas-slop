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
