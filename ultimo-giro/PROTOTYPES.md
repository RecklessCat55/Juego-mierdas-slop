# Registro de prototipos — Último Giro

> Las capturas `*-check.png` citadas como evidencia no están en el repositorio (pesaban 17 MB entre todas); se quedaron en el espacio de trabajo original.

Este tablero acompaña las 124 propuestas de `IDEAS.md`. Se prototipan por separado; no se integran automáticamente por tener puntuación alta. Once tienen ya un resultado registrado: seis integradas (#18, #76, #81, #93, #99 y #109), una funcionalidad equivalente ya existente (#33), dos herramientas de desarrollo validadas (#30 y #123), una herramienta de comparación aislada (#6) y una propuesta en iteración (#47); por tanto, 113 siguen pendientes de prototipo/evaluación.

## Rúbrica de selección

Puntuar de 0 a 2: encaje con peonzas/CRT/Nyx; decisión o comprensión que aporta; legibilidad; ausencia de ruido (2 = limpio, 0 = distrae); y estabilidad/accesibilidad/balance. Integrar si suma 8–10 sin 0 en tema o ruido; iterar si suma 6–7; mantener fuera del juego principal si suma 0–5 o contradice «montas, lanzas y no tocas». No borrar prototipos descartados: dejar nota de por qué.

## Resultados hasta ahora

- **#76 — Libro de cuentas de run: 9/10, integrado.** Panel plegable en el taller: el resumen cerrado conserva entradas, salidas y saldo; abierto, lista los ocho últimos movimientos con categoría, barrio y duelo. El motor agrega totales de toda la run y acota el historial persistido a 32 registros compactos. Core registra pagos de duelo/contrato/botín y gastos/ventas de tienda; `test/core.js` verifica reconciliación, categorías, cap, tamaño del guardado y compatibilidad de partidas antiguas. Chromium probó en ES/EN las transacciones reales del motor, una compra desde el taller y panel cerrado por defecto; cero errores JS. Evidencia: `prototype-76-game-check.png`.
- **#81 — Jefes de dos fases: 9/10, integrado.** Los seis jefes de barrio cambian patrón a mitad del giro; Las Gemelas cambian cuando queda una. Telemetría interna `bossPhase` y anuncio localizado ES/EN accesible, sin controles extra ni una pantalla nueva. Chromium forzó la transición de Ancla y verificó el banner y `aria-live` en ambos idiomas. `test/boss-phases.js` compara baseline/fase con 80 semillas × 3 kits por jefe; el descenso máximo observado fue 9 puntos en Brava/Sedienta y 7 en Pesada/Sedienta. El test detectó inicialmente que mutar reglas compartidas contaminaba simulaciones posteriores; el motor ahora clona reglas por duelo y el test protege ese aislamiento. Evidencia: `prototype-81-check.png`.
- **#30 — Replay determinista: 9/10, validado como herramienta local.** `prototypes/duel-replay.html` reproduce la simulación a partir de semilla, kit, etapa, lanzamiento y versión del motor, muestra una animación de trayectoria reducida y verifica la huella de 64 bits. El payload medido ocupa 356 bytes; replays de etapa normal, jefe y final funcionaron; también se comprobó cambio ES/EN, rechazo de versión incompatible y cero errores JS. Se queda como utilidad aislada: no añade controles ni almacenamiento al HUD/campaña.
- **#47 — Mapa de rutas: prototipo aislado en iteración.** `prototypes/route-map.html` ofrece dos decisiones de ruta: mejora de anillo o apuesta −4/+8 % meta/+6 si se gana; después del primer duelo, afinar +10 % fuerza o reparar +15 % giro, sólo para el siguiente duelo. La tienda real continúa separada y disponible en el mapa; compra/venta/mejora/cambio de ofertas/espacios mantienen el libro. Tres duelos y jefe obligatorio; export/import valida run, ruta y RNG. Chromium verificó ambas opciones temporales aplicadas a `d.S`/`d.P` sin persistir en la build, compra real, seis transacciones con conciliación, tienda plegable, comparativas de pieza/pegatina, guardado legado v2, jefe/avance, ES/EN, móvil 390 px y `pageErrors: []`. `node test/route-map.js` compara cuatro estrategias en 50 semillas × 3 kits por rama y una campaña completa por política; todos los números son bots, no dificultad humana. Conteo de softlocks reparado (antes nunca incrementaba): prueba explícita a 0 ◈ y 0 bloqueos observados por kit, sin prometer ausencia universal. Resultados de campaña: Clásica 9/11/9/10 victorias de 50 para taller/reparar, taller/afinar, apuesta/reparar, apuesta/afinar; Brava 7/7/6/6; Pesada 4/5/3/4; bot estándar de tienda 31/50, 21/50, 12/50. No son políticas idénticas. Evidencia: `prototype-47-check.png` (ES/desktop), `prototype-47-en-check.png` (EN/móvil). Guion humano pendiente de ejecución: `test/route-map-playtest.md`. **ITERAR, no integrar antes de playtest humano/calibración.**
- **#18 — Desglose del mejor choque: 10/10, integrado.** Panel `<details>` cerrado en el resumen, factores fuerza × multi total × impacto × contacto × peonza × clima; el jugador lo abre sólo si quiere. La prueba del motor reconstruye el daño con tolerancia `1e-8`; Chromium jugó una run y verificó ES/EN, estado cerrado inicial, expansión y cero errores JS. El total se marca `≈` porque los factores se redondean. Resultado: aporta comprensión, no invade la acción ni altera física. Evidencia: `prototype-18-check.png`.
- **#6 — Comparador de montajes: 9/10, prototipo validado en herramienta aparte.** `prototypes/build-comparator.html` compara dos builds personalizadas con igual semilla, escenario, ángulo y fuerza; expone resultado, daño, duración, giro, récord, racha y fuentes. Chromium confirmó determinismo, cambio ES/EN conservando piezas/pegatinas, resultados visibles tras comparar y cero errores. Se queda como herramienta de desarrollo, no dentro del menú de campaña; un único escenario no equivale a un promedio.
- **#33 — Pista de contramedida: ya implementada.** El panel lateral preduelo presenta la lectura de Nyx, porcentaje y explicación. `core.js` ya prueba la lectura dominante. No se añade un segundo aviso que duplique la misma información.
- **#93 — Pista tras derrota: 9/10, integrada.** El prototipo mostró una sola recomendación según motivo: falta de daño, muerte súbita o contramedida de Nyx. Persistencia por motivo en `META.tut` evita repetirla; smoke test de Chromium verificó las tres ramas, que la segunda derrota no repite la misma pista, ES/EN mediante catálogo y cero errores JS. Queda en el panel de resultado, bajo la causa de derrota, sin tocar HUD ni combate. Evidencia: `prototype-93-check.png`.
- **#123 — Matriz de pruebas: 9/10, validada como tooling de desarrollo (no feature jugable).** `test/matrix.js` recorre 8.640 duelos: 3 kits × 12 rivales (peonzas, jefes y final) × 20 climas × 6 estadios × 2 semillas. En cada caso revisa que la run sea válida y reanudable antes del duelo y que la simulación termine con tiempo/daño/giro/récord finitos; también resuelve los seis contratos por kit y valida que el oro y el estado no queden inválidos. Resultado: útil para detectar regresiones sin añadir interfaz ni ruido al juego. Límite: no es una prueba exhaustiva de toda secuencia de campaña, no cubre regresiones de balance universal y no puede demostrar ausencia absoluta de softlocks. `node test/matrix.js` pasa.

## Cola de 124 propuestas

| ID | Propuesta | Score | Estado del prototipo |
|---:|---|:---:|---|
| 1 | Sets de fabricante | 10/10 | PENDIENTE |
| 2 | Sinergias de ranuras vecinas | 9/10 | PENDIENTE |
| 3 | Piezas con doble cara | 9/10 | PENDIENTE |
| 4 | Maestría por uso | 8/10 | PENDIENTE |
| 5 | Plano de construcción guardable | 9/10 | PENDIENTE |
| 6 | Comparador de builds por escenarios | 10/10 | HERRAMIENTA AISLADA · 9/10 |
| 7 | Pegatinas con polaridad | 8/10 | PENDIENTE |
| 8 | Evolución de pegatinas | 8/10 | PENDIENTE |
| 9 | Piezas dañadas y reparables | 6/10 | PENDIENTE |
| 10 | Montajes prearmados con identidad | 8/10 | PENDIENTE |
| 11 | Peso total y centro de masa | 7/10 | PENDIENTE |
| 12 | Efectos de pegatina con contrapartida | 8/10 | PENDIENTE |
| 13 | Biblioteca de piezas | 7/10 | PENDIENTE |
| 14 | Piezas de jefe como trofeos | 8/10 | PENDIENTE |
| 15 | Afinidad de kit | 7/10 | PENDIENTE |
| 16 | Pruebas A/B de taller | 8/10 | PENDIENTE |
| 17 | Fases de duelo legibles | 9/10 | PENDIENTE |
| 18 | Daño explicado golpe a golpe | 10/10 | VALIDADO / INTEGRADO · 10/10 |
| 19 | Telemetría de órbitas | 8/10 | PENDIENTE |
| 20 | Inercia de lanzamiento | 8/10 | PENDIENTE |
| 21 | Recuperación tras choque | 8/10 | PENDIENTE |
| 22 | Rachas con escalones de riesgo | 8/10 | PENDIENTE |
| 23 | Choques de precisión | 7/10 | PENDIENTE |
| 24 | Golpes de muro con perfiles | 8/10 | PENDIENTE |
| 25 | Desgaste gradual visible | 9/10 | PENDIENTE |
| 26 | Interrupciones de tempo | 7/10 | PENDIENTE |
| 27 | Récord de golpe contextual | 7/10 | PENDIENTE |
| 28 | Desempate con criterio transparente | 6/10 | PENDIENTE |
| 29 | Arenas de práctica con maniquí | 8/10 | PENDIENTE |
| 30 | Replay determinista de un duelo | 10/10 | VALIDADO · TOOLING 9/10 |
| 31 | Cámara de impacto configurable | 6/10 | PENDIENTE |
| 32 | Resumen de causalidad de derrota | 9/10 | PENDIENTE |
| 33 | Tell antes de una contramedida | 10/10 | YA CUBIERTA · NO DUPLICAR |
| 34 | Memoria con decaimiento | 9/10 | PENDIENTE |
| 35 | Contramedidas de dos ejes | 8/10 | PENDIENTE |
| 36 | Rivales con personalidades tácticas | 9/10 | PENDIENTE |
| 37 | Rival persistente por kit | 8/10 | PENDIENTE |
| 38 | Apuestas de lectura | 8/10 | PENDIENTE |
| 39 | Árbol de resentimiento | 7/10 | PENDIENTE |
| 40 | Rival de espejo | 8/10 | PENDIENTE |
| 41 | Pruebas de lectura de Nyx | 7/10 | PENDIENTE |
| 42 | Señuelos tácticos | 7/10 | PENDIENTE |
| 43 | Revancha de jefe | 8/10 | PENDIENTE |
| 44 | Diálogo reactivo a decisiones | 8/10 | PENDIENTE |
| 45 | Diario de Nyx | 7/10 | PENDIENTE |
| 46 | Jefa final con memoria de run | 9/10 | PENDIENTE |
| 47 | Mapa de rutas por distrito | 10/10 | ITERAR · sin integración |
| 48 | Eventos con decisiones | 9/10 | PENDIENTE |
| 49 | Riesgo/atajo de campaña | 8/10 | PENDIENTE |
| 50 | Distritos con regla persistente | 9/10 | PENDIENTE |
| 51 | Mini-jefes opcionales | 8/10 | PENDIENTE |
| 52 | Objetivos de distrito | 8/10 | PENDIENTE |
| 53 | Recompensa por consistencia | 7/10 | PENDIENTE |
| 54 | Run con semilla compartible | 9/10 | PENDIENTE |
| 55 | Capítulos narrativos ramificados | 8/10 | PENDIENTE |
| 56 | Desbloqueos por dominio | 9/10 | PENDIENTE |
| 57 | Campaña corta de aprendizaje | 8/10 | PENDIENTE |
| 58 | Modo historia con checkpoints | 7/10 | PENDIENTE |
| 59 | Reglas mutadoras de campaña | 8/10 | PENDIENTE |
| 60 | Campañas temáticas | 8/10 | PENDIENTE |
| 61 | Finales por estilo | 7/10 | PENDIENTE |
| 62 | Modo torneo local | 8/10 | PENDIENTE |
| 63 | Contratos de distrito encadenados | 9/10 | PENDIENTE |
| 64 | Contrato elegido por apuesta | 8/10 | PENDIENTE |
| 65 | Contratos cooperativos entre objetivos | 8/10 | PENDIENTE |
| 66 | Reroll limitado de contrato | 7/10 | PENDIENTE |
| 67 | Contratos con perfiles de dificultad | 8/10 | PENDIENTE |
| 68 | Mercado de piezas usadas | 8/10 | PENDIENTE |
| 69 | Reciclaje de pegatinas | 8/10 | PENDIENTE |
| 70 | Tienda con vendedor rival | 7/10 | PENDIENTE |
| 71 | Economía de favores | 7/10 | PENDIENTE |
| 72 | Puja ciega de botín | 6/10 | PENDIENTE |
| 73 | Impuestos de jefe configurables | 6/10 | PENDIENTE |
| 74 | Recompensas por contrato fallido | 7/10 | PENDIENTE |
| 75 | Objetos consumibles de un uso | 8/10 | PENDIENTE |
| 76 | Libro de cuentas de run | 9/10 | VALIDADO / INTEGRADO · 9/10 |
| 77 | Estadios con subzonas activas | 9/10 | PENDIENTE |
| 78 | Clima que evoluciona | 8/10 | PENDIENTE |
| 79 | Arena destruible ligera | 7/10 | PENDIENTE |
| 80 | Riesgos de borde legibles | 8/10 | PENDIENTE |
| 81 | Jefes de dos fases | 10/10 | VALIDADO / INTEGRADO · 9/10 |
| 82 | Jefe que altera el taller | 8/10 | PENDIENTE |
| 83 | Jefes contrarios al kit | 8/10 | PENDIENTE |
| 84 | Jefes con piezas visibles | 8/10 | PENDIENTE |
| 85 | Climas extremos con elección | 8/10 | PENDIENTE |
| 86 | Arena espejo | 7/10 | PENDIENTE |
| 87 | Arena giratoria | 7/10 | PENDIENTE |
| 88 | Circuito de rebotes | 8/10 | PENDIENTE |
| 89 | Jefe cazador de contratos | 7/10 | PENDIENTE |
| 90 | La Negra con firmas distintas | 9/10 | PENDIENTE |
| 91 | Galería de jefes superados | 6/10 | PENDIENTE |
| 92 | Laboratorio de arenas | 8/10 | PENDIENTE |
| 93 | Tutorial contextual por primera dificultad | 10/10 | VALIDADO / INTEGRADO |
| 94 | Modo sin destellos completo | 9/10 | PENDIENTE |
| 95 | Intensidad de movimiento graduable | 9/10 | PENDIENTE |
| 96 | Tamaño de texto de HUD | 8/10 | PENDIENTE |
| 97 | Alto contraste | 8/10 | PENDIENTE |
| 98 | Narración de estado | 8/10 | PENDIENTE |
| 99 | Controles reasignables | 9/10 | VALIDADO · INTEGRADO |
| 100 | Compatibilidad táctil | 8/10 | PENDIENTE |
| 101 | Etiquetas semánticas para Canvas | 8/10 | PENDIENTE |
| 102 | Zoom/paneles responsivos | 8/10 | PENDIENTE |
| 103 | Historial de eventos consultable | 9/10 | PENDIENTE |
| 104 | Idioma configurable en título | 7/10 | PENDIENTE |
| 105 | Ayuda con ejemplos interactivos | 8/10 | PENDIENTE |
| 106 | Pausa configurable de transición | 7/10 | PENDIENTE |
| 107 | Herramientas para daltonismo | 8/10 | PENDIENTE |
| 108 | Preferencias sincronizadas y validadas | 7/10 | PENDIENTE |
| 109 | Modo ascensión | 10/10 | VALIDADO · INTEGRADO |
| 110 | Desafío diario ampliado | 9/10 | PENDIENTE |
| 111 | Retos con build fija | 9/10 | PENDIENTE |
| 112 | Modo supervivencia por oleadas | 8/10 | PENDIENTE |
| 113 | Jefes aleatorios por draft | 8/10 | PENDIENTE |
| 114 | Mutadores combinados en endless | 9/10 | PENDIENTE |
| 115 | Replay compartible compacto | 9/10 | PENDIENTE |
| 116 | Códice de estrategia desbloqueable | 8/10 | PENDIENTE |
| 117 | Editor de reglas de reto | 7/10 | PENDIENTE |
| 118 | Medallas por calidad | 8/10 | PENDIENTE |
| 119 | Estadísticas de carrera | 8/10 | PENDIENTE |
| 120 | Herramienta de comparación de semillas | 8/10 | PENDIENTE |
| 121 | Nueva partida+ con reglas narrativas | 7/10 | PENDIENTE |
| 122 | Galería de finales alternativos | 6/10 | PENDIENTE |
| 123 | Pruebas automatizadas por matriz | 10/10 | VALIDADO · TOOLING 9/10 |
| 124 | Telemetría local exportable | 8/10 | PENDIENTE |

## Orden sugerido

Seguir el shortlist de `IDEAS.md`: #47 mapa de rutas (iteración en curso, no integrado). #18, #76, #81, #93, #99 y #109 se integraron tras validar sus prototipos; #30 y #123 quedan como herramientas de desarrollo validadas; #6 se conserva aislada y sólo se ampliará si un experimento de varios escenarios justifica la complejidad. Prototipos de alta complejidad se hacen primero como herramienta separada cuando meterlos en la campaña pueda introducir ruido.
