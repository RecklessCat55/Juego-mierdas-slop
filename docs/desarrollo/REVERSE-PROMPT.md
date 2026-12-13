# Reverse prompt — The Loopler (HTML)

Un *reverse prompt* es el encargo que habría que darle a una IA para que reconstruya desde
cero lo que ya existe. Aquí van tres piezas: **(1)** el prompt maestro que genera el juego
completo, **(2)** los prompts de iteración por fases (el orden real en que se construyó) y
**(3)** la lista de aceptación que decide si la reproducción es fiel o no.

---

## 1 · PROMPT MAESTRO (copiar y pegar)

> Quiero una **versión web jugable, en un solo archivo HTML autocontenido**, inspirada en el
> juego de Steam *The Loopler* (Mheep, appid 4150860): un arcade de carreras de circuitos
> cerrados en 2.5D vista desde arriba donde el coche da vueltas solo y tú construyes la
> puntuación colocando puertas en el circuito.
>
> **Restricciones duras**
> - Un único `TheLoopler.html` que funcione abriéndolo con doble clic (`file://`), **sin
>   internet, sin CDN, sin frameworks, sin fuentes externas, sin imágenes externas**. Todo el
>   arte en canvas y CSS. Persistencia en `localStorage` con degradación elegante si no existe.
> - Español en toda la interfaz. Objetivo nº 1 declarado: **que sea divertido y adictivo**,
>   no que sea un clon exacto.
> - Debe funcionar en escritorio y en móvil (390×844 probado), sin scroll horizontal.
>
> **Bucle de juego**
> - La run se divide en **8 antes**; cada ante en **3 ciegas**: pequeña, grande y **jefe**.
>   Pantalla previa de elección de ciega con meta, reglas especiales, y estimación de "haces X
>   por vuelta / necesitas Y / tienes Z vueltas". Deja **saltar la ciega** a cambio de oro
>   (nunca la del jefe) y muestra siempre **la siguiente ciega** (horizonte de información).
> - La ciega es una carrera de **vueltas** (10/12/14 según dificultad): cada vuelta consume
>   combustible y acumula desgaste. Si llega a 0 alguna de las dos barras, pierdes.
> - El coche **avanza solo**; tú colocas **puertas** en las ranuras del circuito. Cada puerta
>   tiene nivel y efecto (puntos, multiplicador, oro, velocidad, combos…). Al pasar por una
>   puerta se dispara, da puntos y alimenta las combinaciones.
> - **Estructura tipo Balatro**: al superar una ciega → **draft de 1 carta gratis de 3** +
>   **tienda** (cartas de acción, reliquias, puertas en venta, taller de boxes, subir nivel de
>   puerta/carta, re-tirar el draft). La **build se ve siempre**: lista de cartas, reliquias y
>   stats agregados (multiplicadores de puntos, oro, puertas, velocidad, desgaste/vuelta,
>   vueltas por ciega). Los **jefes** cambian reglas (p. ej. +70 % de desgaste por vuelta).
> - 15 circuitos, 9 coches con stats distintas, 3 "kits" de inicio, 60 cartas, 14 reliquias,
>   18 combinaciones, 12 modificadores de etapa, 14 jefes, 15 logros y 16 desbloqueos
>   progresivos. Modo **infinito** tras la victoria.
>
> **Sensación (juice), escalado al peso del evento**
> - Micro: la puerta hace *pop*, sale un número flotante, 6–9 partículas, sonido de nota
>   ascendente. Medio: vuelta completada → banner + más partículas + shake leve. Grande: ciega
>   superada, jefe, récord → shake fuerte, flash de color, fanfarria, cámara lenta de 200 ms.
> - Contadores que ruedan, texto que "hace punch" al cambiar, y **respeto absoluto a
>   `prefers-reduced-motion`** (desactiva partículas, shake y animaciones).
> - Velocidades 1×/2×/4× y modo **Auto** que juega solo para ver la run entera.
>
> **Interfaz**
> - Arriba: HUD con ante, ciega, puntos, oro, vueltas, velocidad y multiplicador; barra de
>   meta, barra de combustible y barra de desgaste. A la derecha, panel con pestañas
>   (Puertas / Ranuras / Cartas / Reliquias / Combos) y pie con atajos. En móvil el panel se
>   convierte en cajón deslizante y el lienzo **rota 90°** para que el circuito se vea "de pie".
> - Controles: clic en un chip y luego en una ranura para colocar; clic en ranura ocupada para
>   retirar; `1`/`2`/`4` velocidad, `Espacio` pausa, `Esc` ajustes, `A` autojuego.
> - Piezas de UI con **volumen**: contornos negros de 2–3 px, sombras duras desplazadas,
>   tipografía chunky en mayúsculas y acentos saturados (referencia: Balatro).
>
> **Ajuste (no negociable: la partida no debe romperse sola)**
> - `goalBase 170`, crecimiento de meta **2.8** por ciega, 8 antes, vueltas 10/12/14,
>   combustible 1.0 por vuelta, desgaste 3.0 por vuelta, velocidad base 360 (máx. 2400),
>   puntos base por vuelta 12, 12 cartas máximo (nivel máx. 5), puertas nivel 10 máximo,
>   8 boxes máximo, oro de ciega `30 + 12·etapa`, precio de subir carta `25 + 18·nivel`,
>   precio de subir puerta `14 + 8·nivel + 5·max(0, nivel−3)²`, boxes `75 + 65·n`.
> - El **early game debe ser incómodo**: en la primera ciega casi no llegas. Nada de
>   multiplicadores gratuitos que escalen solos.
>
> **Entrega esperada**: el HTML jugable + un README técnico + un análisis de por qué engancha
> (referencias: Balatro, Ultrapool, CloverPit, Megabonk) + un arnés de pruebas en Node
> (balance automático, búsqueda de exploits, telemetría de una run completa, smoke test de UI
> con jsdom y capturas de pantalla con Playwright).

---

## 2 · PROMPTS DE ITERACIÓN (en el orden en que se pidieron)

1. **Investigación antes de tocar código**: «Investiga a fondo qué hace adictivos juegos como
   Ultrapool, Balatro, Megabonk y CloverPit, y documéntalo en `DESIGN-adiccion.md` con
   mecanismos concretos y cómo aplicarlos a este juego.»
2. **v3 — pulido**: «Mejora la interfaz, quita el lag (partículas y fondo cacheados, calidad
   gráfica auto), añade más contenido y hazlo responsive.»
3. **v4 — estructura Balatro**: «Reorganiza la run como Balatro: pantalla de elección de
   ciega, ciegas jefe y la build siempre visible.»
4. **v5 — balance**: «El juego se rompe demasiado fácil. Toca los números y complica el early
   game, sin que deje de ser divertido.»
5. **v6 — jugar de verdad**: «Juega una run entera tú mismo, analízala en `ANALISIS-run-v5.md`
   y aplica todas las mejoras que propongas (P1–P5), sin dejar ninguna fuera.»
6. **Local**: «Quiero jugarlo en mi ordenador sin instalar nada ni depender de internet: un
   archivo y lanzadores para Windows/mac/Linux.»
7. **v7 — apariencia Balatro**: «Más Balatro: cartas gruesas, contornos negros, sombras
   duras, tipografía chunky en mayúsculas y acentos saturados.»
8. **v8 — dirección de arte**: «Investiga el arte de Balatro/Ultrapool/CloverPit: pixel art
   retro + filtro CRT + psicodelia sutil. Pixel gordo, scanlines, aberración cromática,
   curvatura leve, glow de fósforo, fieltro verde de casino con neón, paleta retro coherente
   de 16 colores, feedback juicy con motion-blur en los combos, y que se vea bien en vertical
   de móvil.»

---

## 3 · CRITERIOS DE ACEPTACIÓN (lo que hace que la copia sea fiel)

- [ ] `TheLoopler.html` abre y se juega **sin red** (0 peticiones externas).
- [ ] Tamaño ~232 KB, sin dependencias; 15 circuitos / 9 coches / 60 cartas / 14 reliquias /
      18 combos / 12 modificadores / 15 logros / 14 jefes / 3 kits.
- [ ] La run se puede completar (8 antes) y sigue con modo infinito.
- [ ] `node test/ui-smoke.js` → **0 errores**; `node test/telemetry.js` → termina en victoria.
- [ ] Una run automática a 4× no produce NaN, ni puntuaciones absurdas, ni bloqueos.
- [ ] Móvil 390×844: `scrollWidth === 390`, sin recortes de texto en el panel derecho.
- [ ] Ajustes conmutan en caliente: sonido, calidad gráfica, **píxeles (Nítido/×2/×3)**,
      **filtro CRT (Sin/Suave/Fuerte)** y reducir movimiento.
- [ ] Con `prefers-reduced-motion: reduce` no hay remolino, ni banda de refresco, ni shake.
- [ ] Cualquier cambio de CSS se valida buscando tokens corruptos antes de compilar.
