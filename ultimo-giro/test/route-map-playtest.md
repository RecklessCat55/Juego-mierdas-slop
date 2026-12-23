# #47 · Guion de playtest humano (prototipo aislado)

## Qué valida — y qué no

La build de `prototypes/route-map.html` valida si se entiende el mapa, las consecuencias económicas, el taller y el jefe obligatorio. **Los duelos se simulan automáticamente con el motor y fuerza de lanzamiento fija (0,87): esta prueba no mide habilidad de combate, dificultad humana ni balance de victoria.** No integrar #47 basándose sólo en esta sesión.

## Sesión recomendada

- 5–8 personas que no hayan visto el prototipo; 8–12 minutos cada una.
- Sin nombres, correo ni datos personales. Etiquetar como P1, P2…; anotar kit, semilla y versión del prototipo.
- Usar la misma semilla `4821` y kit `La Clásica` para observar la interfaz de forma comparable. Si la run pierde antes de mostrar el taller, reiniciar con semilla `4822` y anotar el cambio; no reinterpretar esa sesión como balance.
- No explicar qué opción conviene. Leer sólo: «Explora el mapa, toma las decisiones que tomarías normalmente y cuéntame qué esperas que ocurra».
- Pedir que verbalice lo que entiende antes de pulsar. No corregir hasta terminar la tarea.

## Tareas y preguntas neutrales

1. **Primera parada:** «¿Qué opciones ves? ¿Qué crees que arriesga o gana cada una? Elige una». Registrar tiempo hasta elegir, opción y si identifica espontáneamente coste/meta/premio.
2. **Después del duelo 1:** «Encuentra la tienda. Mira una pegatina y una pieza. ¿Qué cambiaría cada compra en tu montaje?». Registrar si descubre el plegado, las comparaciones y si interpreta el delta con el signo correcto. La tienda es independiente de la ruta; no exigir una compra.
3. **Segunda parada:** «¿Qué esperas que haga el ajuste de fuerza? ¿Y la reparación? ¿En qué se diferencian? Elige una». Registrar expectativa, elección y si entiende que ambos efectos son gratuitos y duran un duelo.
4. **Jefe y progresión:** «¿Puedes saltarte el jefe? ¿Qué ocurre después de ganarlo?». Registrar comprensión del bloqueo y avance de barrio.
5. **Cierre:** «¿Qué decisión te pareció más significativa? ¿Hubo alguna opción que pareciera obviamente correcta o inútil? ¿Qué texto/UI te confundió?».

## Cuestionario breve (1 = nada; 5 = totalmente)

- Entendí qué debía hacer en el mapa: 1 2 3 4 5
- Entendí el coste y riesgo de la apuesta antes de aceptarla: 1 2 3 4 5
- Entendí qué hace el ajuste de fuerza y cuánto dura: 1 2 3 4 5
- Entendí qué hace la reparación y cuánto dura: 1 2 3 4 5
- Encontré y entendí las compras normales del taller: 1 2 3 4 5
- La comparación de estadísticas me ayudó a decidir: 1 2 3 4 5 / No la vi
- Sentí que mis elecciones cambiaban la run: 1 2 3 4 5
- ¿Qué cambiarías primero? __________________________________________

## Hoja de registro (copiar una por persona)

```text
ID: P__   Kit: __________   Semilla: ______   Build/fecha: __________
Primera parada elegida: __________   Tiempo (s): ____
Identificó stake 4 ◈: sí / no     Identificó meta +8 %: sí / no
Identificó premio 6 ◈ al ganar: sí / no     Entendió neto +2 ◈: sí / no
Encontró tienda: sí / no     Abrió comparación: sí / no
Interpretó correctamente al menos un delta: sí / no / no aplica
Segunda parada elegida (afinar / reparar): __________   Esperaba: __________
Entendió afinar +10 % fuerza sólo para el próximo duelo: sí / no
Entendió reparación +15 % giro sólo para el próximo duelo: sí / no
Entendió jefe obligatorio y avance: sí / no
Puntuaciones: mapa __ apuesta __ reparación __ tienda __ comparación __ agencia __
Confusión/frase literal (sin datos personales): _____________________
```

## Criterios para decidir el siguiente paso

- Si 2 o más participantes no pueden explicar el coste o la condición de pago de la apuesta, iterar su etiqueta/confirmación antes de tocar los valores económicos.
- Si 2 o más no encuentran la tienda o confunden el delta, corregir jerarquía/explicación; no asumir que el problema es el balance.
- Si la reparación o el ajuste de fuerza se interpreta como permanente, reforzar “siguiente duelo” en el mapa y el resultado.
- Si no se entiende que los eventos de ruta (afinar/reparar) son distintos de las compras normales y pueden combinarse, reforzar la jerarquía entre mapa y tienda.
- Una muestra pequeña es formativa y descriptiva. No convertir porcentajes de elección en una estimación poblacional, ni respuestas de preferencia en prueba de balance.
- Al terminar, exportar el estado desde la interfaz sólo si hace falta reproducir la ruta; compartirlo sin datos personales. Mantenerlo fuera de los guardados del juego principal.
