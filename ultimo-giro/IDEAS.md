# 124 ideas complejas para expandir Último Giro

**Cómo leer la puntuación:** valor esperado para el juego (profundidad, rejugabilidad, claridad y encaje con su identidad), no coste de desarrollo. 10 = merece prototipo prioritario; 1 = idea de nicho o arriesgada. Todas requieren diseño, implementación y pruebas; no son compromisos de meterlas todas.

**Límites de adaptación:** mantener el núcleo «montas, lanzas y no tocas», la estética CRT/neón, runs reproducibles, español/inglés, un único HTML sin red y guardados pequeños. Si una idea toca el combate, actualizar el simulador y el balance bot; si toca datos persistidos, ampliar validación/pruebas de guardado.

## A. Montaje, piezas y construcciones (1–16)

1. **Sets de fabricante [10/10].** Cada kit de cuatro piezas de una familia activa un bonus de conjunto (p. ej., estabilidad, críticos o empuje); mostrarlo en el panel, proyectarlo en `buildStats` y evitar que las piezas individuales pierdan valor al mezclarse.
2. **Sinergias de ranuras vecinas [9/10].** Bonos por parejas de piezas adyacentes (punta–anillo, anillo–peso, peso–núcleo), con un diagrama de ensamblaje que explique exactamente qué se activa.
3. **Piezas con doble cara [9/10].** Permitir elegir entre dos perfiles de una pieza —más giro o más fuerza, por ejemplo— antes del duelo, guardando la elección en la run y sin añadir una quinta ranura.
4. **Maestría por uso [8/10].** Cada pieza gana experiencia al contribuir a una victoria; desbloquea una elección pequeña de especialización y conserva el progreso entre runs sin inflar indefinidamente las estadísticas.
5. **Plano de construcción guardable [9/10].** Guardar, nombrar y restaurar combinaciones de piezas, pegatinas y niveles como JSON validado; incluir versión de esquema y compatibilidad con run sembrada.
6. **Comparador de builds por escenarios [10/10] — prototipo aislado funcional.** `prototypes/build-comparator.html` compara dos montajes custom con la misma semilla, escenario, ángulo y fuerza, usando `src/core.js`; reporta resultado, daño, duración, giro, racha y fuentes. Aún no promedia varios escenarios ni se integra en el menú de campaña.
7. **Pegatinas con polaridad [8/10].** Una pegatina puede ser positiva o negativa según su ranura; el taller explica el intercambio y `shopPreview` compara el efecto neto completo.
8. **Evolución de pegatinas [8/10].** Fusionar dos copias para subir de nivel, con costes crecientes y topes explícitos; guardar el nivel por instancia y probar todos los efectos acumulativos.
9. **Piezas dañadas y reparables [6/10].** Introducir desgaste opcional entre duelos que reduce un atributo y se repara con oro; incluir una forma de evitar castigo permanente y probar que no convierta la economía en impuestos inevitables.
10. **Montajes prearmados con identidad [8/10].** Tres configuraciones iniciales alternativas por kit (agresiva, técnica, resistente), cada una con tutorial contextual, sin desbloquear poder por pago.
11. **Peso total y centro de masa [7/10].** Calcular una característica legible de equilibrio a partir del peso, punta y anillo; traducirla en aceleración y recuperación, no en una cifra opaca más.
12. **Efectos de pegatina con contrapartida [8/10].** Revisar los efectos dominantes para que cada gran bonus tenga un coste comprensible y aparezca como delta verde/rojo en la tienda.
13. **Biblioteca de piezas [7/10].** Álbum local con descripción, estadísticas y pista de desbloqueo; mostrar qué falta sin revelar spoilers de jefes que el jugador aún no conoce.
14. **Piezas de jefe como trofeos [8/10].** Tras vencer a un jefe, desbloquear una pieza inspirada en su regla con versión equilibrada para el jugador; registrar su procedencia en el códice.
15. **Afinidad de kit [7/10].** Cada kit obtiene una bonificación lateral por estilo coherente (no simplemente más daño) y un reto para aprender a usarlo; validar que no vuelva obligatorio un único arquetipo.
16. **Pruebas A/B de taller [8/10].** Crear una bancada de práctica donde se cambie una pieza por vez y se comparen métricas bajo idéntica semilla, clima y lanzamiento.

## B. Duelo, física y lectura del impacto (17–32)

17. **Fases de duelo legibles [9/10].** Dividir el combate en apertura, intercambio y desgaste con señales visuales discretas; que cada fase salga de los datos reales del motor, no de temporizadores decorativos.
18. **Daño explicado golpe a golpe [10/10] — prototipo validado e integrado.** Añadir un desglose plegable de fuerza, multiplicadores, impacto y factores de contacto al resumen del mejor choque, con texto equivalente en ES/EN y sin indicadores permanentes en combate.
19. **Telemetría de órbitas [8/10].** Mostrar durante el duelo trazos configurables de trayectorias recientes para ayudar a entender persecución, deriva y salidas de estadio sin saturar el CRT.
20. **Inercia de lanzamiento [8/10].** Hacer que dirección, fuerza y ventana perfecta influyan en la órbita inicial; diseñar una zona de riesgo/beneficio calibrada con el simulador y tutorial progresivo.
21. **Recuperación tras choque [8/10].** Diferenciar rebote, tambaleo y estabilización mediante estados físicos medibles que permitan que las piezas de estabilidad tengan un efecto legible.
22. **Rachas con escalones de riesgo [8/10].** Escalar el premio por golpes consecutivos pero aumentar la exposición a contraataques; probar ventanas y límites para que una racha larga no decida sola cada run.
23. **Choques de precisión [7/10].** Clasificar impactos por zona relativa de contacto (borde, centro, roce) con iconos y valores; sólo si la geometría actual lo permite sin simulación frágil.
24. **Golpes de muro con perfiles [8/10].** Separar daño de pared, rebote y riesgo de autoexpulsión para que Muelle/Yunque y contratos de muro tengan consecuencias previsibles.
25. **Desgaste gradual visible [9/10].** Acompañar la barra de giro con bandas de estado y una previsión de desgaste aproximada; conservar el umbral de muerte súbita y no falsear el giro real.
26. **Interrupciones de tempo [7/10].** Introducir microventanas de pausa visual tras impactos grandes, con ajuste de intensidad y opción de desactivarlas; nunca detener la física ni quitar control al usuario.
27. **Récord de golpe contextual [7/10].** Comparar el golpe actual con récord de run y kit, resaltando qué combinación produjo el récord y guardando el dato con límites de tamaño.
28. **Desempate con criterio transparente [6/10].** Si se añade una modalidad sin muerte súbita, decidir por giro, daño y control de arena en orden visible, no por un sorteo opaco.
29. **Arenas de práctica con maniquí [8/10].** Probar una construcción contra un objetivo de giro fijo, configurable por velocidad y masa, fuera de la campaña y sin recompensas de run.
30. **Replay determinista de un duelo [10/10] — prototipo de desarrollo validado.** `prototypes/duel-replay.html` serializa semilla, kit, tramo, ángulo, fuerza, versión del motor, escenario y huella FNV-1a de 64 bits; vuelve a simular y reproduce una visualización ligera. Payload medido: 356 B. Rechaza otra versión del motor y entradas inválidas. Se conserva como herramienta local; no se añade al HUD de campaña.
31. **Cámara de impacto configurable [6/10].** Elegir entre encuadre amplio, seguimiento de la peonza propia o foco en Nyx; respetar el escalado 1280×720 y movimiento reducido.
32. **Resumen de causalidad de derrota [9/10].** Traducir la telemetría final en dos causas accionables (p. ej., desgaste alto y pocos impactos) y enlazarlas a piezas/controles pertinentes, evitando consejos genéricos.

## C. Nyx: rival, memoria y contrajuego (33–46)

33. **Tell antes de una contramedida [10/10] — ya existe, no duplicar.** El panel de Nyx ya enseña la contramedida, el porcentaje leído y su explicación desde `run.next.counter`; las pruebas del core cubren la lectura. El prototipo consiste en verificar esa pista en preduelo y preservar el texto actual, no añadir un segundo aviso.
34. **Memoria con decaimiento [9/10].** Dar más peso a hábitos recientes que a toda la run, para que Nyx responda a la evolución del jugador y no siga castigando una táctica abandonada.
35. **Contramedidas de dos ejes [8/10].** Si hay evidencia suficiente, Nyx responde a una mezcla de fuentes de daño en vez de sólo la dominante; limitarlo para que no contrarreste todos los estilos a la vez.
36. **Rivales con personalidades tácticas [9/10].** Diferenciar jefes por patrones de acercamiento, conservación de giro y agresividad mediante parámetros existentes, no por texto que prometa mecánicas inexistentes.
37. **Rival persistente por kit [8/10].** Nyx recuerda qué kit la venció y prepara una respuesta moderada en la siguiente run; permitir que el jugador vea y resetee esa memoria.
38. **Apuestas de lectura [8/10].** Antes del duelo, elegir aceptar, esquivar o explotar la contramedida prevista: cada opción intercambia oro, heat o riesgo de combate.
39. **Árbol de resentimiento [7/10].** Hacer que el heat desbloquee variantes de diálogo y reglas de jefe, pero aplicar topes y no penalizar a quien pierde varias veces.
40. **Rival de espejo [8/10].** Crear un jefe que copie una estadística dominante de la build propia, con límites visibles y contrajuego mediante cambios de montaje.
41. **Pruebas de lectura de Nyx [7/10].** Entre distritos, mostrar qué señales detectó (críticos, muro, racha, desgaste) con una explicación breve y un botón para ocultarla.
42. **Señuelos tácticos [7/10].** Permitir instalar una pieza que reduzca la señal aparente de una estrategia a cambio de potencia; probar que no invalide la mecánica de adaptación.
43. **Revancha de jefe [8/10].** Tras perder contra un jefe, desbloquear una revancha de práctica con semilla fija, sin botín de campaña y con informe de mejoras.
44. **Diálogo reactivo a decisiones [8/10].** Escribir líneas para compras, venta, contrato ignorado y contramedida superada, seleccionadas por estado real y con traducción natural.
45. **Diario de Nyx [7/10].** Archivo de observaciones acumuladas de la rival, desbloqueado gradualmente; cada entrada refleja una run real y puede releerse desde el menú.
46. **Jefa final con memoria de run [9/10].** La última peonza adapta su patrón a las dos fuentes de daño más usadas, con avisos previos y límites para evitar counters inevitables.

## D. Campaña, rutas y progresión (47–62)

47. **Mapa de rutas por distrito [10/10] — prototipo aislado; sigue en iteración.** `prototypes/route-map.html` ofrece dos decisiones de ruta distintas a la tienda normal: mejora de anillo/apuesta y, tras el primer duelo, ajuste temporal de fuerza +10 % o reparación de giro +15 % para el siguiente duelo. La tienda real permanece operativa en el mapa y sus compras/ventas/mejoras usan el motor y el libro de cuentas; así las paradas no duplican la compra de pegatinas. Se conserva el jefe obligatorio y tres duelos por distrito; run/ruta/RNG se exportan y reanudan. Chromium verificó efectos temporales, compatibilidad de guardados v2 con la anterior opción de pegatina, tienda plegable y comparaciones de ofertas, seis transacciones, ES/EN y móvil 390 px sin overflow. `node test/route-map.js` recorre cuatro políticas (taller/apuesta × afinar/reparar) con 50 semillas × 3 kits y compara campañas con un bot de tienda completa. Victorias de bots por política: Clásica 9/11/9/10 de 50; Brava 7/7/6/6; Pesada 4/5/3/4; referencia 31/50, 21/50 y 12/50. No son políticas idénticas ni datos de jugadores. Un contador de softlocks anterior era inerte; corregido, prueba opciones/acciones y una run válida a 0 ◈; 0 bloqueos observados en 50 campañas/kit (no garantía universal). Guion humano en `test/route-map-playtest.md`, aún no ejecutado. Sigue aislado: no integrar sin playtest y calibración económica.
48. **Eventos con decisiones [9/10].** Añadir encuentros sin combate (apostar oro, reparar, vender un recuerdo) con consecuencias claras y elecciones mutuamente excluyentes.
49. **Riesgo/atajo de campaña [8/10].** Permitir saltar un duelo normal por una ruta más difícil que entrega mejor economía, preservando duración y estructura de jefes.
50. **Distritos con regla persistente [9/10].** Cada barrio recibe una regla temática que modifica física/economía y se anuncia en el mapa; combinarla con clima sin apilar modificadores invisibles.
51. **Mini-jefes opcionales [8/10].** Insertar un rival de desafío entre jefes principales que otorga una elección, nunca poder gratis sin riesgo ni repetición de la misma táctica.
52. **Objetivos de distrito [8/10].** Cada barrio propone una meta opcional distinta (p. ej. ganar con giro, muro o mezcla de daño) y paga sólo al cumplirla.
53. **Recompensa por consistencia [7/10].** Bonificar una secuencia de victorias con una elección de utilidad, evitando multiplicar oro hasta volver irrelevante la tienda.
54. **Run con semilla compartible [9/10].** Exportar código con semilla y versión de reglas; al importarlo, advertir si la versión ya no garantiza el mismo resultado.
55. **Capítulos narrativos ramificados [8/10].** Las decisiones de ruta cambian escenas de Nyx y detalles del final, conservando el relato compacto y no añadiendo texto a cada combate.
56. **Desbloqueos por dominio [9/10].** Abrir piezas, kits alternativos y retos por logros de estilo, no sólo por victoria total; mostrar requisitos en el menú.
57. **Campaña corta de aprendizaje [8/10].** Secuencia de tres duelos guiados que enseña órbita, tienda y lectura de Nyx con derrotas formativas sin castigo persistente.
58. **Modo historia con checkpoints [7/10].** Reducir frustración permitiendo reintentar el distrito actual con recursos limitados; separar sus récords del modo torneo normal.
59. **Reglas mutadoras de campaña [8/10].** Tras dominar una run, elegir un modificador global (más muros, menos tienda, más desgaste) con recompensa proporcional y control de compatibilidad de saves.
60. **Campañas temáticas [8/10].** Runs con pool curado de piezas, climas y jefes que cambian la estrategia sin agregar dependencias ni contenido remoto.
61. **Finales por estilo [7/10].** Crear variaciones de epílogo según mezcla de daño, contratos y heat, sin convertir estadísticas ocultas en una única respuesta correcta.
62. **Modo torneo local [8/10].** Encadenar varias runs con reglas predefinidas, clasificación local y exportación de resultados en texto para compartir manualmente.

## E. Contratos, economía y recompensas (63–76)

63. **Contratos de distrito encadenados [9/10].** Completar dos objetivos compatibles en un barrio crea un contrato final más arriesgado, con premio fijado de antemano y sin penalidad por rechazarlo.
64. **Contrato elegido por apuesta [8/10].** Aumentar el premio al ofrecer oro antes del duelo; validar que la recompensa no pueda financiarse mediante ciclos de venta/compra.
65. **Contratos cooperativos entre objetivos [8/10].** Objetivos que combinan condiciones (ganar bajo contraataque con racha mínima) con verificación explícita y progresión visible durante el combate.
66. **Reroll limitado de contrato [7/10].** Pagar una cantidad pequeña para renovar las tres ofertas una sola vez; sembrar el resultado para reproducibilidad y evitar rerolls infinitos.
67. **Contratos con perfiles de dificultad [8/10].** Elegir suave, estándar o exigente con oro diferente, mostrando probabilidad/criterio en lugar de sólo cambiar el premio.
68. **Mercado de piezas usadas [8/10].** Ofertas con descuentos y atributos mixtos que rotan por semilla, con etiquetas de estado y previsión completa en `shopPreview`.
69. **Reciclaje de pegatinas [8/10].** Convertir objetos sobrantes en chatarra para una receta limitada; hacer visibles coste de oportunidad y precio de venta actual.
70. **Tienda con vendedor rival [7/10].** Nyx ofrece una mejora potente con condición (p. ej. heat o venta futura); permitir rechazar sin castigo y registrar el trato.
71. **Economía de favores [7/10].** Acciones de run conceden fichas no monetarias para una elección de utilidad, evitando que todo el progreso se traduzca en más oro.
72. **Puja ciega de botín [6/10].** Pagar oro por una de varias recompensas ocultas; revelar odds y techo de pérdida antes de aceptar.
73. **Impuestos de jefe configurables [6/10].** El jefe bloquea una categoría de tienda durante un distrito a cambio de mejores ofertas en otra; nunca quitar la única forma de recuperar estabilidad.
74. **Recompensas por contrato fallido [7/10].** No pagar oro, pero conceder progreso de una barra de aprendizaje para evitar que varias condiciones binarias se sientan como tiempo perdido.
75. **Objetos consumibles de un uso [8/10].** Añadir herramientas de combate de uso único (lubricante, contrapeso temporal) con ranura limitada y lectura de impacto antes de la compra.
76. **Libro de cuentas de run [9/10] — validado e integrado.** En el taller, un `<details>` cerrado muestra saldo y totales de entradas/salidas; al abrirlo, enseña los últimos ocho movimientos. El motor conserva totales acumulados y 32 filas compactas por run; abarca duelo, contrato, botín, compras, ventas, cambios y mejoras. Guardados antiguos toman su saldo como apertura sin duplicarlo.

## F. Estadios, climas y jefes (77–92)

77. **Estadios con subzonas activas [9/10].** Añadir una zona que cambia tracción o rebote en ciclos anunciados; representarla en Canvas y testear todas las combinaciones de clima.
78. **Clima que evoluciona [8/10].** Hacer que viento, humedad o magnetismo cambien a mitad del duelo con una señal previa y una sola regla activa cada vez.
79. **Arena destruible ligera [7/10].** Los impactos grandes alteran temporalmente obstáculos o bordes, con estado determinista guardable y límites para no romper la simulación.
80. **Riesgos de borde legibles [8/10].** Pintar zonas de salida según la geometría real de gaps y orientar la UI del estadio para explicar cuándo una órbita arriesga expulsión.
81. **Jefes de dos fases [10/10] — validado e integrado.** Los seis jefes de barrio cambian patrón al perder la mitad del giro; Las Gemelas cambian al quedar una. Cada transición tiene banner breve ES/EN anunciado a lectores de pantalla. `test/boss-phases.js` comprueba semillas deterministas y balance en 80 semillas × 3 kits.
82. **Jefe que altera el taller [8/10].** Tras vencerlo, una categoría cambia de precio o recibe un stock único; mostrar la consecuencia en la siguiente tienda.
83. **Jefes contrarios al kit [8/10].** Diseñar counters suaves a estrategias específicas y al menos dos respuestas viables, probadas con los tres kits iniciales.
84. **Jefes con piezas visibles [8/10].** Representar visualmente la regla que usa cada jefe (peso, núcleo, muelle) y conectar esa señal con el texto de combate.
85. **Climas extremos con elección [8/10].** Antes de un jefe, optar por clima extremo a cambio de botín mejor; impedir que un extremo sea obligatorio para progresar.
86. **Arena espejo [7/10].** Crear una pista simétrica que cambie de inclinación a intervalos, útil para estudiar cómo responde cada build a una alteración reversible.
87. **Arena giratoria [7/10].** Rotar lentamente el vector de gravedad/órbita con avisos, ajustando el sistema físico de forma estable y verificando determinismo.
88. **Circuito de rebotes [8/10].** Poner topes móviles que premien control de órbita; relacionar su posición con eventos de física y no con una animación independiente.
89. **Jefe cazador de contratos [7/10].** Si el jugador acepta un objetivo, el jefe modifica su patrón para presionarlo, con reglas explicadas y premio aumentado.
90. **La Negra con firmas distintas [9/10].** Variar el duelo final por distrito recorrido o estilo dominante, pero ofrecer una telemetría clara antes de la última elección.
91. **Galería de jefes superados [6/10].** Repetir jefes ya vencidos en una sala de práctica, con reglas aisladas y sin afectar el guardado de campaña.
92. **Laboratorio de arenas [8/10].** Probar parejas clima/estadio con semilla fija, comparar los tres kits y exportar una ficha de balance para desarrollo.

## G. Interfaz, accesibilidad y comprensión (93–108)

93. **Tutorial contextual por primera dificultad [10/10] — prototipo validado e integrado.** Tras una derrota, mostrar una pista breve para daño, muerte súbita o lectura de Nyx sólo la primera vez que aparece ese motivo; registrar su clave en `META.tut` y no repetirla en cada run.
94. **Modo sin destellos completo [9/10].** Hacer que la opción de flashes cubra también CRT, rayos, banners y transiciones; probar contraste y que no desaparezcan señales mecánicas.
95. **Intensidad de movimiento graduable [9/10].** Añadir deslizadores de sacudida, estelas y animación de Nyx, más el respeto automático a `prefers-reduced-motion`.
96. **Tamaño de texto de HUD [8/10].** Ofrecer normal/grande con reflujo de paneles, botones y contratos dentro del canvas fijo, sin ocultar estado ni permitir scroll accidental.
97. **Alto contraste [8/10].** Añadir paleta con indicadores que no dependan sólo del color; mantener la identidad violeta/cian mediante bordes, patrones e iconos.
98. **Narración de estado [8/10].** Modo de voz opcional que lee lanzamiento, contrato, aviso de jefe y resultado mediante API del navegador si existe, con fallback silencioso y sin red.
99. **Controles reasignables [9/10].** Permitir remapear teclado y gamepad, mostrar conflictos y mantener acciones equivalentes para mando sin depender de una tecla concreta.
100. **Compatibilidad táctil [8/10].** Añadir zonas táctiles grandes para ángulo, fuerza y pausa; no tapar el tablero y ofrecer botón de accesibilidad para reducir precisión requerida.
101. **Etiquetas semánticas para Canvas [8/10].** Dar descripciones dinámicas a estado del duelo y barras; asegurar que cada botón HTML tenga nombre accesible y foco visible.
102. **Zoom/paneles responsivos [8/10].** Mejorar el layout cuando el usuario amplía la página: permitir paneo entre HUD y tablero sin comprimir ilegiblemente todo a 16:9.
103. **Historial de eventos consultable [9/10].** Crear una lista de texto accesible con golpes, críticos, muro y contramedidas que se actualice en paralelo al Canvas.
104. **Idioma configurable en título [7/10].** Elegir español/inglés antes de iniciar y no sólo en ajustes, manteniendo nombres y decimales coherentes durante una run.
105. **Ayuda con ejemplos interactivos [8/10].** Simular una compra, un lanzamiento perfecto y una lectura de Nyx en un tutorial que pueda repetirse desde el menú.
106. **Pausa configurable de transición [7/10].** Permitir extender o quitar las pausas de resultados, sin afectar tiempo de duelo ni aleatoriedad física.
107. **Herramientas para daltonismo [8/10].** Añadir marcadores de forma/textura a rarezas, críticos, clima y zonas doradas junto con una leyenda opcional.
108. **Preferencias sincronizadas y validadas [7/10].** Consolidar idioma, audio, CRT y ayudas en un esquema versionado común para Web/Electron, sin que un campo corrupto bloquee el juego.

## H. Rejugabilidad, pruebas y endgame local (109–124)

109. **Modo ascensión [10/10].** Tras ganar, elegir un modificador acumulativo por nivel y guardar récords separados; mantener semillas reproducibles y equilibrar cada escalón por simulación.
110. **Desafío diario ampliado [9/10].** Curar semilla, kit y regla del día con tabla local de resultados; compartir manualmente código y tiempo, sin servidor ni ranking falsificable presentado como oficial.
111. **Retos con build fija [9/10].** Diseñar escenarios breves que entregan una peonza concreta y piden una meta de combate, para enseñar combinaciones que la campaña no garantiza.
112. **Modo supervivencia por oleadas [8/10].** Encadenar duelos con reparaciones escasas y sin tienda completa; separar sus reglas y récord de la campaña principal.
113. **Jefes aleatorios por draft [8/10].** Elegir entre tres rivales antes de cada distrito usando pool balanceado y semilla local; no repetir jefes consecutivos.
114. **Mutadores combinados en endless [9/10].** Elegir un modificador cada pocos duelos, con sinergias predefinidas y límite de combinaciones para que el balance sea testeable.
115. **Replay compartible compacto [9/10].** Exportar acciones y semillas de un duelo como texto corto, validar versión y longitud al importar y mostrar advertencia si no coincide el motor.
116. **Códice de estrategia desbloqueable [8/10].** Registrar hallazgos de build y jefes en páginas locales que explican interacciones realmente observadas, no consejos escritos a mano que puedan quedar obsoletos.
117. **Editor de reglas de reto [7/10].** Construir retos locales con selección de kit, clima, arena, giro y piezas permitidas; validar reglas incompatibles antes de lanzar.
118. **Medallas por calidad [8/10].** Otorgar bronce/plata/oro por metas adicionales a la victoria y mostrar umbrales verificables, con recompensas cosméticas o registros y no poder obligatorio.
119. **Estadísticas de carrera [8/10].** Graficar duración, fuente de daño, compras y etapa alcanzada por run, con límite de historial para no crecer sin control.
120. **Herramienta de comparación de semillas [8/10].** Correr dos builds con la misma semilla y parámetros y presentar diferencias agregadas, útil para diseño y para el laboratorio del jugador.
121. **Nueva partida+ con reglas narrativas [7/10].** Rejugar con la memoria de Nyx intacta y pool alterado, separando estadísticas y desbloqueos de la campaña inicial.
122. **Galería de finales alternativos [6/10].** Desbloquear escenas por acciones de campaña y mostrarlas en una galería local, sin dependencias de video ni recursos remotos.
123. **Pruebas automatizadas por matriz [10/10] — matriz ampliada de estabilidad añadida.** `test/matrix.js` recorre 8.640 duelos con kits × rivales × climas × estadios × 2 semillas, comprueba salida finita/terminal y validez/reanudabilidad de la run, además de resolver cada contrato por kit. No sustituye pruebas de balance ni demuestra ausencia absoluta de softlocks.
124. **Telemetría local exportable [8/10].** Guardar métricas compactas y exportarlas como JSON/CSV sólo por acción explícita del jugador, para análisis de balance respetando el modo sin red.

## Prioridad propuesta para añadirlas

### Primero: prototipos de mayor valor y menor dependencia externa

1. **#123 Matriz de pruebas:** refuerza cualquier feature posterior; ampliar por bloques y mantener tiempos razonables.
2. **#33 Pistas de Nyx:** hace más justa y legible la contramedida ya existente; prototipo sólo con datos del `nyxRead` actual.
3. **#6 Comparador de builds:** aprovecha semillas y motor puro; separar claramente estimación de resultado real.
4. **#18 Desglose de daño:** mejora decisiones de taller y lectura del duelo; usa `d.src` y datos calculados del motor.
5. **#93 Tutorial contextual:** reduce abandono inicial, con guardado versionado de ayudas y opción de repetición.
6. **#47 Mapa de rutas:** gran salto estratégico; iteración aislada con ruteo, guardado y consecuencias reales en curso. Antes de integrar, cerrar QA visual y playtest/balance.
7. **#30 Replay determinista:** viable después de fijar versión del motor y formato de serialización.
8. **#81 Jefes de dos fases:** añadir uno como piloto antes de generalizar; cubrir sus estados en matriz de física.
9. **#76 Libro de cuentas:** de bajo riesgo y sin tocar física; conectar cada ingreso/gasto al mismo sistema de economía.
10. **#99 Controles reasignables — validada e integrada:** prototipo independiente superado; las acciones semánticas se conectaron a teclado y gamepad con gestión de conflictos, persistencia y textos ES/EN. Falta la comprobación con mando físico.
11. **#109 Ascensión — validada e integrada:** prototipo local y calibración en el motor real; añade una regla acumulativa por nivel, semilla reproducible y récords separados. La subida es opcional tras vencer a Nyx y no sustituye el modo Endless.
12. **#101 Canvas accesible:** combinar descripciones del estado, semántica de controles y prueba de lector de pantalla.

### Secuencia de integración

- **Etapa A — fiabilidad:** #123, pruebas de guardado/versionado y perfiles de rendimiento; no modificar combate.
- **Etapa B — legibilidad:** #33, #18, #93 y #101; probar ES/EN, teclado, mando y movimiento reducido.
- **Etapa C — profundidad de run:** #47, #63, #68, #76; usar saves versionados, límites de economía y runs bot en cada iteración.
- **Etapa D — sistemas de combate:** #1, #2, #17, #20, #77 y #81, en pilotos individuales con regresión de balance para los tres kits.
- **Etapa E — rejugabilidad:** #30, #54, #109, #110 y #114; sin servicios online requeridos.

Cada propuesta debe convertirse en una iteración aislada: especificación breve, implementación mínima, prueba automatizada, run jugada si altera gameplay, verificación ES/EN y actualización de `PROGRESS.md`. Preservar el arte, CRT y el tono de Nyx; no añadir 124 features de una vez.
