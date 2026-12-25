# PROGRESS — Último Giro

## Solicitud de expansión (2026-12-13)

- Creado `IDEAS.md` con 124 propuestas puntuadas del 1 al 10, agrupadas en ocho sistemas y adaptadas a los módulos y límites reales del juego.
- Verificación de documento: numeración 1–124 completa, sin duplicados ni huecos; todas las puntuaciones entre 1 y 10. Incluye shortlist y secuencia de integración por etapas.
- No se incorporaron 124 features al código: el pedido fue proponerlas; cada implementación futura debe ir en iteraciones aisladas y con pruebas.

## Estado inicial (2026-12-13)

- **Proyecto activo:** `/home/user/UltimoGiro-v0.2`, copia de trabajo. Juego JavaScript con HTML autocontenido generado desde `src/`, CSS y build Python. No hay framework ni gestor de dependencias en la raíz; `steam/package.json` corresponde al wrapper Electron/Steam.
- **Repositorio/historial:** esta carpeta no tiene `.git`; `git status` y `git log` no están disponibles. `/home/user/repo-audit`, usado en una sesión anterior, tampoco existe ahora. No se pudo inspeccionar historial ni issues remotas.
- **Documentación:** `LEEME.md`; no hay README.md, CONTRIBUTING.md, TODO.md ni docs adicionales. Búsqueda de TODO/FIXME/XXX/HACK sólo encontró menciones de “TODO” en el resumen de los tests.
- **Stack:** JavaScript sin dependencias para motor/UI; Python 3.13.18 para build; Node.js v20.20.2 para tests; Electron/Steam encapsulado en `steam/`.
- **Comandos estándar ejecutados:** `python3 build.py`, `node test/core.js`, `node test/balance.js 200`.
- **Línea base:** build OK (~279.4 KB) y copia Steam sincronizada; pruebas del motor verdes; simulación de balance completada. La guía inicialmente tenía tasas de Brava/Pesada desactualizadas; corregidas en la iteración 1.
- **Balance de bots, 200 runs/kit:** runs completas Clásica 57,5%, Brava 34,5%, Pesada 33,0%; llegada a etapa final 66,5%, 59%, 51,5%; victoria final entre quienes llegan 86%, 58%, 64%. Bot torpe (Clásica) 0%. Son simulaciones, no datos de jugadores.
- **Fallos de la línea base:** ninguno en build/suites. No hay dependencias instaladas para arrancar Electron/Steam.

## Iteraciones completadas

### 1 — Documentación de balance (OK)

- `LEEME.md` sincronizado con resultados medidos y nota de que son simulaciones.
- `python3 build.py`, `node test/core.js` y `node test/balance.js 200`: pasan; `dist/UltimoGiro.html` coincide con `steam/app/index.html`.

### 2 — Smoke test del bundle (OK)

- Añadido `test/build.py`: valida artefactos, copia Steam byte a byte, ausencia de marcadores/recursos remotos y sintaxis JS de los scripts inline. Documentado en `LEEME.md`.
- `python3 build.py && python3 test/build.py && node test/core.js`: pasa, sin dependencias nuevas.

### 3 — Balance automatizado de kits (OK)

- `test/core.js` protege el rango de victorias de los tres kits con límites amplios y comprueba que el bot torpe no gane habitualmente. En 60 semillas: 62%, 53%, 35%, 0% respectivamente.
- `node test/core.js` y `python3 test/build.py`: pasan. Sin cambiar cifras de juego.

### 4 — Wrapper Steam/Electron estático (OK)

- Añadido `test/steam.py`: revisa manifiesto, rutas empaquetadas, aislamiento/navegación declarados y sintaxis de `main.js`/`preload.js`.
- `python3 test/steam.py` y `node --check steam/main.js && node --check steam/preload.js`: pasan. **Runtime Steam/Electron no ejecutado**; no se instalaron paquetes ni se tocó `steam_appid.txt`.

### 5 — Validación de guardados (OK)

- Añadidos `isValidRunState` e `isResumableSave`; el menú sólo ofrece continuar para sobres compatibles. La validación no muta ni borra guardados defectuosos.
- Tests para guardados válidos, truncados y ofertas desconocidas. Smoke test en Chromium: el guardado incompleto no ofrece “Continuar”, el válido sí; cero errores JS.

### 6 — Zoom del viewport (OK)

- Quitados `maximum-scale=1` y `user-scalable=no` de la plantilla. El usuario puede ampliar la página; el escalado base del juego no cambia.
- `test/build.py` evita que esas restricciones vuelvan a introducirse.

## Verificación final

- `python3 build.py`
- `python3 test/build.py`
- `python3 test/steam.py`
- `node test/core.js`
- `node test/balance.js 200`

Todas pasan; la build final está limpia y sincronizada con Steam.

## Pendientes y límites

1. **Runtime Steam/Electron:** falta arrancar con dependencias y cliente Steam reales; no se instaló nada ni se alteró configuración de App ID.
2. **Balance con personas:** tasas disponibles son simuladas; no ajustar el balance sólo con bots.
3. **Prueba en dispositivos móviles reales:** el zoom ya no está bloqueado y el test protege el meta viewport, pero pinch-zoom/legibilidad requieren navegador/teléfono físico.

No quedan defectos conocidos que bloqueen la build web. Los pendientes requieren entorno Steam, jugadores o dispositivos reales.

## Prototipado de las 124 ideas (en curso, 2026-12-13)

`PROTOTYPES.md` lleva la rúbrica, evidencia y estado individual de las 124 propuestas; 113 aún están pendientes de prototipo/evaluación formal. Las funcionalidades equivalentes existentes (#33) se registran como tales, no como nuevas integraciones.

### Iteración 7 — #93, pista contextual tras derrota (OK / integrada)

- **Elección:** #93 por su puntuación alta y porque una sugerencia concreta puede convertir el resumen de derrota en aprendizaje; limitarla al final de run reduce el ruido durante el duelo.
- **Cambios:** una pista por motivo —falta de daño, muerte súbita o lectura de Nyx—, persistida por categoría para no repetirla en cada run. Añadida a ES/EN, sin cambios a física, HUD ni combate.
- **Verificación:** Chromium probó las tres ramas, memoria entre runs y no repetición; cero errores JS. Captura: `prototype-93-check.png`. Pasan `node --check src/ui.js`, build, `test/build.py`, `test/steam.py`, `test/core.js` y `test/balance.js 200`; artefactos Steam/web sincronizados.
- **Resultado: OK.** Integrada como ayuda breve al lado de la causa de derrota.
- **Siguiente:** #47 (prototipado en la iteración 9).

### Iteración 8 — #123, matriz combinatoria de pruebas (OK / tooling)

- **Elección:** completar una cobertura ya parcial que puede proteger prototipos posteriores sin añadir interfaz ni sistemas al juego.
- **Cambios:** añadido `test/matrix.js`, que recorre 8.640 duelos (3 kits × 12 rivales × 20 climas × 6 estadios × 2 semillas), valida runs/reanudabilidad, terminación y valores finitos; verifica además la resolución de los seis contratos por kit. Documentado en `LEEME.md`, `IDEAS.md` y `PROTOTYPES.md`.
- **Verificación:** matriz OK; `python3 build.py`, `python3 test/build.py`, `python3 test/steam.py`, `node test/core.js` y `node test/balance.js 200` pasan; HTML web y Steam coinciden.
- **Límites:** matriz de escenarios para estabilidad, no prueba matemática de toda campaña, balance universal ni ausencia absoluta de softlocks.
- **Resultado: OK como herramienta de desarrollo (9/10); no es una feature para jugadores.**
- **Siguiente:** #47 (prototipado en iteración 9).

### Iteración 9 — #47, mapa de rutas por distrito (ITERAR / no integrado)

- **Elección:** propuesta prioritaria que podría dar agencia en campaña, pero altera la ruta fija actual.
- **Cambios:** `prototypes/route-map.html`, prototipo local ES/EN con dos decisiones de parada, jefe obligatorio en tercer tramo, exportación/reanudación de estado validada y progresión por barrios. No toca la campaña real ni sus guardados.
- **Verificación:** Chromium comprobó ramas, jefe obligatorio, avance de barrio, estado corrupto rechazado, reanudación, idioma, vista móvil y cero errores JS. Captura: `prototype-47-check.png`.
- **Resultado: ITERAR (6/10).** La navegación se entiende, pero los nodos aún no producen consecuencias jugables; integrar ahora convertiría elecciones en decoración y sumaría complejidad sin decisión real.
- **Siguiente:** #30 (prototipado en iteración 10).

### Iteración 10 — #30, replay determinista (OK / tooling)

- **Elección:** la determinación por semilla ya existe; probar replay compacto, verificable por versión y sin añadir controles al duelo.
- **Cambios:** `prototypes/duel-replay.html` reconstruye y anima una vista reducida desde semilla, kit, tramo, ángulo, fuerza y versión del motor. El JSON conserva escenario, resumen y huella FNV-1a de 64 bits; tope de 4 KB. Rechaza replays de otra versión.
- **Verificación:** Chromium confirmó coincidencia al reproducir/importar, rechazo de versión incompatible, ES/EN, tramo normal, jefe y final, y cero errores JS. Payload medido: 356 B; evidencia `prototype-30-check.png`.
- **Resultado: OK como herramienta local (9/10); no se integra en el HUD/campaña.** La reejecución exacta funciona y aporta diagnóstico; mantenerlo fuera del juego evita guardar datos adicionales en cada run.
- **Siguiente:** #81 (prototipado e integrado en iteración 11).

### Iteración 11 — #81, jefes con segunda fase (OK / integrado)

- **Elección:** añadir evolución táctica legible a los jefes sin controles nuevos ni otra pantalla.
- **Cambios:** los seis jefes de barrio tienen un cambio de patrón al 50 % del giro; Las Gemelas cambian cuando queda una. Coraza pierde su protección parcial y busca más; Sedienta acelera el desgaste del jugador; Gemelas, Ancla y Espejo cambian agresividad; Púas aumenta el retroceso de 1,2 % a 1,4 %. Banner ES/EN con `aria-live=assertive`; reglas copiadas por duelo para no contaminar el catálogo compartido.
- **Verificación:** `node test/boss-phases.js` compara baseline/fase en 80 semillas × 3 kits × 6 jefes; todas las transiciones son deterministas, al menos 90 % disparan y ningún caso cae más de 10 puntos porcentuales en esa muestra. Chromium comprobó anuncio ES/EN y accesibilidad. `build`, `test/build.py`, `test/steam.py`, `test/core.js`, `test/matrix.js` y `test/balance.js 200` pasan; artefactos sincronizados. Captura: `prototype-81-check.png`.
- **Hallazgo corregido:** la primera versión del banco mutó reglas globales y falló repetición exacta; el motor ahora clona las reglas por duelo y `test/boss-phases.js` protege el aislamiento.
- **Resultado: OK, integrado (9/10).**
- **Siguiente:** #76 (prototipado e integrado en iteración 12).

### Iteración 12 — #76, libro de cuentas de run (OK / integrado)

- **Elección:** explicar los cambios de oro para que el jugador entienda por qué una compra dejó de ser asequible; la vista debe ser opcional y compacta.
- **Prototipo:** `prototypes/run-ledger.html` usa pagos y operaciones reales de `src/core.js`; probó categorías, compra, venta, reroll y reconciliación. La lista colapsada conserva espacio.
- **Cambios:** el motor registra entradas/salidas por categoría; totales de vida de run y máximo 32 movimientos compactos, sin superar 4 KB en prueba. Se registran pagos de duelo, contrato, botín Cartera, compras, ventas, reroll, mejora y hueco. Partidas antiguas crean saldo de apertura sin duplicarlo. En el taller, resumen plegado muestra entradas/salidas/saldo; abierto lista últimos ocho movimientos por duelo.
- **Verificación:** `test/core.js` comprueba reconciliación exacta, todos los tipos de operación, límite/categorías, tamaño y saves antiguos. Chromium probó en ES/EN los pagos, saldo, taller y compra desde la tienda; panel cerrado inicialmente y cero errores JS. Build, `test/build.py`, `test/steam.py`, `test/matrix.js`, `test/boss-phases.js`, `test/core.js` y balance 200 pasan; HTML web y Steam sincronizados. Evidencia: `prototype-76-game-check.png`.
- **Resultado: OK, integrado (9/10).** No cambia economía; sólo la hace explicable.
- **Siguiente:** #99, controles reasignables, primero como prototipo local para medir conflictos y accesibilidad.

### Iteración 13 — #99, controles reasignables (OK / integrado)

- **Prototipo:** `prototypes/control-remap.html`, laboratorio aislado ES/EN con captura para teclado y mando, conflictos, prueba de entrada y persistencia. Validó reasignaciones, rechazo de duplicados, traducción y recarga sin errores JS.
- **Cambios:** las asignaciones se guardan dentro de `META.set.controls` y se normalizan al cargar saves antiguos o inválidos. Ajustes muestra teclas/botones actuales, permite capturar y restaurar valores; los conflictos mantienen la captura activa sin guardar. Teclado y mando pasan por las asignaciones semánticas reales; se conservan stick y cruceta arriba/abajo para navegación. La ayuda ya no promete teclas fijas y la indicación de lanzamiento refleja la asignación actual. Textos ES/EN y panel compacto para no desbordar la resolución.
- **Verificación:** Chromium probó en el juego captura y uso real de la acción reasignada para teclado y mando, conflictos en ambos, persistencia, restablecimiento, ES/EN y cero errores de página. El mando se simuló con Gamepad API; no hubo prueba con hardware físico. Captura de Ajustes: `control-remap-integrated-check.png`. `python3 build.py`, `test/build.py`, `test/steam.py`, `node test/core.js`, `node test/matrix.js`, `node test/boss-phases.js` y `node test/balance.js 200` pasan; HTML web/Steam sincronizados.
- **Evaluación:** encaja con el tono y queda dentro de Ajustes, sin añadir una pantalla ni interrumpir la partida; supera el prototipo, así que se conserva integrado. La acción se puede comprobar desde el propio remapeador, y las acciones disponibles del mando siguen equivalentes.
- **Resultado: OK, integrado (9/10).** Pendiente sólo validar con uno o más mandos físicos.
- **Siguiente:** #109, Ascensión, primero como prototipo aislado.

### Iteración 14 — #109, modo ascensión (OK / integrado)

- **Prototipo:** `prototypes/ascension-lab.html` ejercita la elección de regla, progresión, registros separados, semilla y reintento. `prototypes/ascension-balance.js` aplica las reglas del motor real a 50 semillas pareadas por caso, tres kits y cuatro reglas en niveles 0/1/3/5; resultados en `prototype-109-balance.txt`.
- **Cambios:** tras una victoria de campaña normal aparece la opción de ascender; Endless no se reemplaza. Cada nivel reinicia con una regla acumulativa elegida entre +4 % de giro de Nyx, +4 % de fuerza de Nyx, −4 % de giro inicial propio o −5 % de oro de duelos (tributo limitado a 50 %). Reintentar conserva regla, kit, calor y semilla. Récords por nivel y resentimiento de Nyx en ascensión queda separado de los récords/calentamiento normales; la semilla exacta se conserva para repetir la misma configuración.
- **Balance observado:** bot competente, baseline 50 semillas: victorias 52 % Clásica, 34 % Brava, 28 % Pesada. Con cinco acumulaciones de una misma regla, el rango observado fue 36–42 % en La Clásica, 18–24 % en La Brava y 10–22 % en La Pesada, según regla; el giro extra para Nyx es el caso más duro en La Pesada (10 %). Es una señal de dificultad ascendente, no una estimación de jugadores humanos; queda pendiente playtest humano.
- **Verificación:** `node test/ascension.js` comprueba escalado, tributo en el libro, saves antiguos/nuevos y repetibilidad. Chromium ejercitó victoria final, elección, inicio con modificador, derrota, recarga/reintento con la misma semilla, desbloqueo del nivel siguiente, acumulación, récords separados, retorno desde título y ES/EN; cero errores de página. `python3 build.py`, `test/build.py`, `test/steam.py`, `node test/core.js`, `node test/matrix.js`, `node test/boss-phases.js`, `node test/balance.js 200` y la calibración #109 pasan; HTML web/Steam sincronizados. Captura: `ascension-game-check.png`.
- **Evaluación:** encaja con la rivalidad de Nyx y sólo aparece al terminar una campaña; es opcional, separado de Endless y no añade señales al HUD salvo el nivel. Se integra, con calibración provisional hasta probar con personas.
- **Resultado: OK, integrado (9/10 provisional).**
- **Siguiente:** #47, iterar el mapa de rutas para que cada parada tenga una consecuencia jugable y no sea una elección decorativa.

### Iteración 15 — #47, consecuencias jugables en paradas (ITERAR / aislado)

- **Cambios:** primera versión conectada al motor real: mejora de anillo o apuesta en la primera parada; compra de pegatina o reparación en la segunda. Tres duelos por distrito y jefe obligatorio en el tercero; sin combates añadidos.
- **Motor/guardado:** añadidas a la validación del libro las categorías de pago real `hucha` y `apuesta`; `test/core.js` cubre su compatibilidad con guardados. El prototipo exporta run, ruta y RNG.
- **Seguimiento:** la apuesta inicial no cobraba una entrada al elegirla y el primer análisis sólo cubría La Clásica. Se ajusta en la iteración 16 con riesgo/coste explícito y comparación de los tres kits.

### Iteración 16 — #47, calibración de apuesta y prueba de los tres kits (ITERAR / aislado)

- **Ajuste:** la apuesta ahora arriesga 4 ◈ al aceptar, aumenta 8 % la meta del duelo y paga 6 ◈ al ganar (beneficio neto +2 ◈; derrota pierde la entrada). La compra/venta se registra en la run; si no hay saldo suficiente, la opción queda bloqueada. Se mantiene taller como alternativa de mejora de anillo y la segunda parada conserva compra de pegatina o reparación +15 % de giro.
- **Prueba:** `node test/route-map.js` recorre 50 semillas × 3 kits para cada rama (150 por combinación), usa la tienda/mejora/duelos reales y comprueba que el jefe sigue en la tercera pelea y que el libro reconcilia saldo. Clears: taller/pegatina 145/150; taller/reparación 139/150; apuesta/pegatina 130/150; apuesta/reparación 118/150. Oro final medio: 23,3; 29,8; 30,3; 37,0 ◈. Pegatina comprada 150/150 en ramas que la ofrecen. Ningún bot perdió el primer duelo: la tasa no mide el riesgo humano de la apuesta, ni demuestra balance universal.
- **Verificación:** `node test/route-map.js` cubre los tres kits y contabilidad; `node test/core.js`, build, validación web y Steam pasan. Matriz 8.640, fases de jefe y balance 200 pasaron en la iteración anterior. La QA visual se completó en la iteración 17.
- **Estado:** prototipo aislado, no integrado. Pendientes: feedback humano y decisión de calibración económica.

### Iteración 17 — #47, QA de navegador y arreglo de controles (ITERAR / aislado)

- **Hallazgo:** el botón de jefe y el avance de barrio no respondían: el helper `$` recibe IDs sin `#`, pero se le pasaban `#fightBoss` y `#nextDistrict`. Corregidos ambos selectores. Chromium confirmó que el jefe se simula y el botón lleva al barrio siguiente. El smoke también detectó que la etiqueta de etapa mostraba `{0}/3` por una clave de idioma duplicada; separada en `duel` y `stage`.
- **QA:** Chromium completó taller → reparación → jefe obligatorio → siguiente barrio; verificó apuesta ganada −4/+6 ◈ y reconciliación del libro, y forzó una meta artificial de 1e9 para comprobar que una derrota pierde la entrada y no entrega premio. También probó exportación, recarga, reanudación válida, rechazo de JSON inválido, ES/EN y layout móvil de 390 px sin overflow. `pageErrors: []`. Evidencia nueva: `prototype-47-check.png` y `prototype-47-en-check.png`.
- **Regresión final:** `python3 build.py`, `node test/route-map.js`, `node test/core.js`, `python3 test/build.py`, `python3 test/steam.py`, parseo HTML y `node --check` del script del prototipo pasan; artefactos Steam/web coinciden. La prueba también simula 150 campañas de tres distritos con política de gasto agresivo y no encuentra softlocks por falta de saldo.
- **Resultado:** la navegación y persistencia ya están verificadas en navegador, pero #47 sigue fuera del juego principal. Los bots no perdieron el primer duelo de apuesta; se necesita playtest humano para medir si la entrada/riesgo y el premium de oro están bien calibrados.

### Iteración 18 — #47, conservar tienda normal y cablear el overlay (ITERAR / aislado)

- **Cambio:** se conectó `marketHTML()`/`marketAction()` al render y a los botones del prototipo. La tienda normal del motor queda activa dentro del mapa, con ofertas, pegatinas, piezas, vender, mejorar, cambiar ofertas y comprar espacio; las paradas de ruta añaden consecuencias sin reemplazar la tienda ni añadir combates. Las descripciones dinámicas usan `G.descOf` para sustituir variables de piezas/pegatinas correctamente.
- **QA Chromium:** compra real de pegatina comprobada con débito y conciliación del libro; exportar, recargar e importar; tienda disponible en el estado previo al jefe; jefe obligatorio y avance al barrio 2; reparación de emergencia accesible al forzar saldo cero; apuesta con −4/+6 y libro conciliado; ES/EN, 390 px sin overflow y `pageErrors: []`. Capturas actualizadas: `prototype-47-check.png`, `prototype-47-en-check.png`.
- **Auditoría del harness:** se eliminó la apuesta sintética del bot de campaña (no representaba el taller normal siempre disponible) y se renombró “política restringida” como “route overlay policy”. En 50 semillas/kit, esa política obtiene 9/50, 7/50 y 4/50 victorias vs bot de tienda completa 31/50, 21/50 y 12/50. Las decisiones automatizadas no son idénticas; sirve para encontrar brechas, no para estimar dificultad humana. Ramas de distrito: taller/pegatina 148/150, taller/reparación 140/150, apuesta/pegatina 132/150, apuesta/reparación 115/150; sin softlocks en las campañas comprobadas.
- **Suite final:** `python3 build.py`, `node test/route-map.js`, `node test/core.js`, `node test/matrix.js`, `node test/boss-phases.js`, `node test/balance.js 200`, `python3 test/build.py` y `python3 test/steam.py` pasaron. Build web y paquete Steam validados.
- **Estado:** #47 sigue aislado; no integrar antes de playtest humano y calibración económica.

### Iteración 19 — #47, controlar la densidad de la tienda (ITERAR / aislado)

- **Cambio UX:** el taller normal sigue en el mapa, pero ahora sus ofertas se pueden plegar/abrir con un botón localizado y accesible (`aria-expanded`/`aria-controls`). Se abre automáticamente cuando se habilita tras ganar el primer duelo y conserva la preferencia del jugador al comprar y al guardar/reanudar; mejora el foco en la ruta sin ocultar la tienda.
- **Compatibilidad:** la nueva preferencia `marketOpen` es opcional. Se inicializa para guardados/exportaciones previas que no la contienen, tanto al cargar almacenamiento local como al importar JSON.
- **QA Chromium:** comprobó taller cerrado antes de tener ofertas, apertura tras el primer duelo, plegado y persistencia tras recarga, compra que conserva el estado abierto y concilia el libro, importación de un estado legado sin `marketOpen`, texto EN, móvil 390 px sin overflow y `pageErrors: []`. Capturas actualizadas `prototype-47-check.png` y `prototype-47-en-check.png`. Una primera prueba halló que la importación directa no normalizaba el campo nuevo; se corrigió y se repitió satisfactoriamente.
- **Regresión:** `python3 build.py`, `node test/route-map.js`, `node test/core.js`, `node test/matrix.js`, `node test/boss-phases.js`, `node test/balance.js 200`, `python3 test/build.py` y `python3 test/steam.py` pasaron; web/Steam sincronizados. Los datos de bots de #47 no cambian y continúan siendo experimentales, no medida de dificultad humana.
- **Estado:** permanece aislado, pendiente de playtest humano y calibración económica.

### Iteración 20 — #47, comparar la oferta con el montaje real (ITERAR / aislado)

- **Cambio:** las ofertas de pegatinas y piezas ahora pueden desplegar una comparación calculada por `G.shopPreview`: poder, fuerza, multi y giro máximo antes/después, con delta de poder destacado cuando cambia. Las ofertas cuyo efecto no altera esos atributos base muestran una nota de “efecto especial” en vez de insinuar que son inútiles. Se usan valores localizados; cada comparación está en un `<details>` nativo para mantener compacto el mercado y ser utilizable por teclado/lector de pantalla. La vista previa no modifica la run.
- **QA Chromium:** encontró ofertas con mejora +18, +3, una reducción −5 y efectos especiales sin cambio de estadísticas base; expandir la comparación dejó la run sin modificar. Probó los seis flujos visibles de tienda (comprar pegatina, comprar pieza, mejorar, vender, reroll y comprar espacio) con saldo suficiente y conciliación del libro después de cada acción. ES/EN, 390 px sin overflow, cero errores JS. Capturas actualizadas.
- **Suite:** `python3 build.py`, `node test/route-map.js`, `node test/core.js`, `node test/matrix.js`, `node test/boss-phases.js`, `node test/balance.js 200`, `python3 test/build.py`, `python3 test/steam.py` y `node --check` del script del prototipo pasaron. Las cifras automatizadas de campaña permanecen experimentales, no dificultad humana.
- **Estado:** #47 aislado; pendiente playtest humano y calibración económica.

### Iteración 21 — #47, hacer real la comprobación de softlock (ITERAR / aislado)

- **Hallazgo del harness:** `softlocks` en el resumen de campaña se inicializaba a cero pero nunca se incrementaba; el anterior “0” era una métrica vacía aunque el bot sí tenía reparaciones de respaldo. Se reemplazó por enumeración explícita de paradas disponibles, errores al ejecutar la acción y conteo acumulado.
- **Regresión:** añadida prueba con run válida a 0 ◈: la primera y la segunda parada deben dejar reparación gratuita accesible y el estado debe seguir siendo válido/reanudable. La campaña aplica ahora el selector que usa esa lista de opciones, y detiene/incrementa si no hay opción o falla la acción.
- **Resultado actual:** las 50 campañas/kit continúan sin bloqueos comprobados (Clásica 0, Brava 0, Pesada 0); resultados de victoria no cambiaron (9/50, 7/50, 4/50). El bot todavía prioriza mejora y pegatina/reparación; la comparación con el bot estándar no es una estimación humana.
- **Verificación:** Chromium rehizo capturas ES/desktop y EN/móvil; el paquete de pruebas completo, build web/Steam y parseo del script #47 pasaron.
- **Preparación de validación:** creado `test/route-map-playtest.md` con guion breve, preguntas neutrales, hoja de registro y criterios para diferenciar problemas de comprensión de problemas económicos. Explicita que los duelos se auto-simulan y no sirven para medir dificultad humana.
- **Estado:** #47 sigue aislado y requiere ejecutar el playtest humano descrito y calibrar la economía.

### Iteración 22 — #47, hacer que la segunda parada sea una decisión de ruta real (ITERAR / aislado)

- **Hallazgo de diseño:** con la tienda normal ya activa, “comprar pegatina” como segunda parada duplicaba la tienda; el bot hacía `shopListo` antes y dejaba cero compras para esa rama. Se sustituyó la opción por un ajuste temporal único, manteniendo el taller como sistema independiente.
- **Cambio:** segunda parada ahora enfrenta `afinar` (+10 % de fuerza en el siguiente duelo) frente a `reparar` (+15 % de giro inicial/máximo en el siguiente duelo). Ambos aplican al estado de duelo `d.S`/`d.P`, no modifican la build guardada y no añaden coste ni combate. Se actualizaron mapa, tarjetas, recapitulación, ES/EN y guion humano. Se mantienen imports v2 que registraron la antigua elección de pegatina, mostrándola como opción de ruta anterior.
- **Auditoría de balance automatizada:** `test/route-map.js` ahora prueba cuatro políticas completas (taller/apuesta × reparar/afinar), 50 semillas por kit, con tienda estándar en los mismos puntos; compara con el bot de tienda completa. Victorias por política: Clásica taller/reparar 9/50, taller/afinar 11/50, apuesta/reparar 9/50, apuesta/afinar 10/50; Brava 7/50, 7/50, 6/50, 6/50; Pesada 4/50, 5/50, 3/50, 4/50. Referencia tienda estándar 31/50, 21/50, 12/50. Son bots con heurísticas distintas, muestras de 50 y no miden dificultad humana. Por distrito, clears 150/150 en taller/afinar, taller/reparar y apuesta/afinar; apuesta/reparar 149/150.
- **Verificación funcional:** Chromium interceptó `G.startDuel`/`G.launch` para verificar el ×1,10 de fuerza y ×1,15 de giro en el duelo real; ruta legada v2, ambos botones de parada, idioma EN/ES, móvil 390 px sin overflow, `pageErrors: []`. Se ejecutó campaña completa por 4 políticas y 3 kits; contador de softlock activo y 0 observados por kit; run a 0 ◈ sigue con reparación de emergencia en primera parada y ambas opciones temporales en la segunda.
- **Estado:** #47 sigue aislado. Valores temporales son hipótesis para playtest, no calibración final; usar `test/route-map-playtest.md` con participantes antes de valorar integración.

### Resultados aceptados anteriores

- **#18:** desglose plegable del mejor choque integrado; cálculo reconstruido con tolerancia `1e-8`, smoke Chromium ES/EN. Evidencia `prototype-18-check.png`.
- **#6:** comparador determinista y bilingüe en `prototypes/build-comparator.html`, verificado en Chromium. **Decisión: conservar como herramienta aislada de desarrollo, no integrar al menú de campaña**, ya que sus escenarios son útiles para comparar builds pero un único escenario no basta como recomendación de balance. Evidencia `prototype-6-check.png`.
- **#33:** pista/contramedida de Nyx ya está en la tarjeta preduelo; no duplicar.

