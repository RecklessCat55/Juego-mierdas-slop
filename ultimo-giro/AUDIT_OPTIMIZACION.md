# Auditoría de arquitectura, código y rendimiento

**Proyecto:** Último Giro v0.2  
**Alcance revisado:** motor de simulación, UI/canvas, persistencia, empaquetado HTML, puente Electron/Steam y pruebas existentes.  
**Criterio:** preservar reglas, compatibilidad de guardados y determinismo; aceptar optimizaciones sólo si son seguras y, cuando sea posible, medibles.

## Resumen ejecutivo

El juego es una aplicación autocontenida: `src/` se compila a un HTML único y se copia byte por byte a `steam/app/index.html`. El motor puro (`core.js`) está separado de UI/render (`ui.js`) y de la capa de integración de Nyx; Steam está limitado a un preload y handlers IPC. Esa separación facilita las pruebas deterministas y mantiene el juego funcional en navegador sin Steam.

Se aplicaron optimizaciones en rutas calientes del motor y de la interfaz. La suite determinista y los chequeos de build/Steam pasan. La cifra de mejora del motor debe leerse como benchmark local de Node, no como garantía por dispositivo. No se ejecutó una build instalable de Electron/Steam ni una comparación reproducible de FPS en hardware real.

## Cambios aplicados

### Motor (`src/core.js`)

- Los hooks pasivos y de combate se recopilan una vez al iniciar cada duelo, en `d.hooks`, y se reutilizan durante el paso físico y las transiciones. Esto evita volver a recorrer las ranuras y crear callbacks temporales por invocación.
- El cambio conserva referencias/orden de ejecución; las pruebas de mismo seed y mismo lanzamiento exacto siguen pasando.

### UI/render/input (`src/ui.js`, `src/style.css`)

- La geometría invariable del fondo de 160×90 (ángulo, radio y viñeta) se precalcula una vez; el bucle del shader reutiliza esos valores por píxel.
- El pintado reutiliza tablas constantes para tintes, ojos, paleta de aurora y peonzas del menú; evita construir arrays de colores por peonza y reemplaza el `filter().reduce()` de la barra HUD por un bucle directo.
- Los arcos del muro y los tramos entre huecos se calculan una vez por objeto de arena mediante `WeakMap`, no se vuelven a mapear/ordenar en cada frame.
- La animación de Nyx reutiliza tablas de coordenadas/ángulos y evita crear callbacks `some`/`forEach` en cada frame al revisar y pintar sus canvas.
- La ruta de sondeo del mando ya no convierte `GamepadList` con `Array.from`, no mapea botones a un array nuevo por frame y reutiliza dos arrays alternos para detectar flancos de pulsación.
- La longitud del stick se calcula una vez por frame y se comparte entre las decisiones de control.
- Se eliminó la consulta de `getAnimations()` del bucle RAF, que inspeccionaba animaciones DOM durante cada frame; la clase de animación se reinicia al producirse el siguiente evento de golpe.
- Con CRT desactivado el canvas se oculta y `drawCrt` sale antes de limpiar/dibujar el lienzo 1280×720.
- Las llamadas repetidas a reanudar un `AudioContext` suspendido quedan limitadas por una promesa pendiente y una ventana de reintento de un segundo.

No se cambió el paso fijo de física ni las fórmulas de combate. Se probó una caché del factor de arrastre, pero sus mediciones A/B fueron mixtas y se retiró: no se conserva una optimización sin beneficio reproducible.

### Distribución y shell

- `build.py` continúa generando el HTML autónomo y sincronizando la copia de Steam.
- La auditoría estática del wrapper confirma aislamiento de contexto, Node desactivado en renderer, navegación/ventanas externas bloqueadas y exposición del puente `PLATFORM` previsto.

## Rendimiento medido

Benchmark local con Node (medición comparativa original en `/tmp/bench-core.js`; se añadió `test/bench-core.js` para que las siguientes comparaciones puedan repetirse desde el proyecto), antes y después de la optimización de hooks:

| Caso | Antes | Después | Cambio observado |
|---|---:|---:|---:|
| Crear y resolver 3.000 duelos | 1,361 ms/op | 0,977 ms/op | −28 % |
| 100 campañas completas | 17,268 ms/op | 14,615 ms/op | −15 % |
| 12.000 pasos físicos × 100 | 7,718 ms/op | 4,519 ms/op | −41 % |

Son tiempos de una muestra comparativa local; la variación entre procesos y semillas fue visible en mediciones posteriores, y las campañas hacen distinto número de duelos. El perfil previo mostraba `physStep` como principal coste, así que aún queda margen allí. Las optimizaciones recientes de canvas/input no tienen una comparación controlada de FPS y no se les asigna una cifra. Para repetir mediciones: `node test/bench-core.js` (o `BENCH_N=20 node test/bench-core.js` para una pasada corta).

## Validación ejecutada

- `node --check src/core.js` y `node test/core.js`: **OK**, incluidas semillas/determinismo, guardados, contenido, 1.440 combinaciones y balance.
- `node test/ascension.js`: **OK**.
- `node test/boss-phases.js`: **OK**; 3 kits × 6 jefes, sin regresión superior a 10 puntos porcentuales según la prueba.
- `node test/route-map.js`: **OK** (políticas de bots; no representa dificultad humana).
- `node test/matrix.js`: **OK**, 8.640 duelos y contratos.
- `node test/balance.js`: ejecutado en la pasada completa de la suite, **OK**.
- `python3 build.py`, `python3 test/build.py`, `python3 test/steam.py`: **OK**; scripts inline sintácticamente válidos, sin recursos remotos y copia Steam idéntica.
- `BENCH_N=20 node test/bench-core.js`: **OK** como smoke del benchmark mantenible (sin umbrales de rendimiento).

El test de Steam es estático: el propio script informa que el runtime no se ejecutó. La UI se validó por compilación/sintaxis y análisis de sus rutas calientes; no se completó una nueva prueba manual de mando físico ni una medición de FPS tras los últimos cambios.

## Hallazgos y riesgos que conviene conservar en el radar

1. **`physStep` sigue dominando el coste del motor.** `nearestEnemy`, trigonometría/`hypot`, integración de cuerpos y colisiones son candidatos. Reducirlos requiere medir y preservar la trayectoria determinista, no reescribirlos a ciegas.
2. **El CRT es deliberadamente caro cuando está activado.** Compone una capa HD con grano, aberración y cristal; el ajuste desactivado ahora evita el trabajo del canvas, pero el modo activo no se ha simplificado porque cambiar resolución/calidad afectaría el aspecto.
3. **Persistencia Electron usa IPC síncrono para lecturas.** Las lecturas son principalmente de arranque; escrituras atómicas son síncronas en el proceso principal. No hay evidencia de que sean un cuello durante el juego, así que no se alteró el contrato de guardado.
4. **Build/runtime de distribución.** Los chequeos validan manifiesto, preload, archivos y HTML, pero no sustituyen un arranque real con Steam abierto ni builds por plataforma.
5. **Playtest humano pendiente.** Las simulaciones automatizadas de campaña/mapa son métricas de bots y no sustituyen el playtest humano de #47.

## Archivos principales modificados

- `src/core.js`
- `src/ui.js`
- `src/style.css`
- `dist/UltimoGiro.html` (regenerado)
- `steam/app/index.html` (sincronizado por el build)
