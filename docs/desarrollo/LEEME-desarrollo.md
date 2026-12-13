# Documentos de desarrollo (archivo)

Aquí vive todo lo que **no** es documentación de uso: análisis intermedios, pruebas beta, dirección de arte y borradores de prompts. Se conserva por trazabilidad — cada decisión del juego actual está justificada en alguno de estos textos — pero **no está actualizado**.

Para leer el juego tal y como está hoy: [`../MANUAL.md`](../MANUAL.md) · [`../TECNICO.md`](../TECNICO.md) · [`../INSPIRACION.md`](../INSPIRACION.md).

---

## Índice por estado

| Archivo | De qué va | Versión | Estado |
|---|---|---|---|
| [`DISENO-diversion-v22.md`](DISENO-diversion-v22.md) | Pilar de diseño vigente: dificultad exponencial, sin scroll, clima aleatorio, el combustible como límite, winrate objetivo 40 % y run de 20-30 min | v22 | **Vigente** (es el documento rector; el resto son insumos) |
| [`DESIGN-adiccion.md`](DESIGN-adiccion.md) | Investigación de bucles adictivos: Ultrapool, Balatro, horizonte de información, calma→flash→pico | v4 | Referencia (vigente como fuente) |
| [`IDEAS-20.md`](IDEAS-20.md) | Lluvia de ideas de sistemas: oro = arquetipo, contratos, duelos, laboratorio | v20 | **Ejecutado** en su mayoría (5 modos E-I salieron de aquí) |
| [`ANALISIS-run-v5.md`](ANALISIS-run-v5.md) | Autopsia de run: economía, curvas de meta, puntos por vuelta | v5 | Histórico |
| [`BETA-TEST-v19.md`](BETA-TEST-v19.md) | Guion de pruebas beta y resultados | v19 | Histórico |
| [`ART-DIRECTION-v8.md`](ART-DIRECTION-v8.md) | Dirección de arte: cartas gruesas, contorno negro, sombra dura, CRT | v8 | Histórico (ejecutado) |
| [`ART-DIRECTION-v9-Nyx.md`](ART-DIRECTION-v9-Nyx.md) | Nyx: píxel en pista, vectorial en el retrato, momentos clave | v9 | **Vigente** para cualquier cambio de arte de Nyx |
| [`REVERSE-PROMPT.md`](REVERSE-PROMPT.md) | Prompt de ingeniería inversa del juego original de Steam, tal como se escribió en la fase 1 | v2 | Histórico (cumplido) |

## Lo que estos documentos ya decidieron (y sigue en pie)

- **No clon, sí reinterpretación apta para HTML**: un único archivo, sin red ni dependencias.
- **Aditivo y verificable**: cada versión añade y se prueba; nada de reescrituras.
- **Ajustes por constantes**: todas las perillas viven en `CFG` (`src/core.js:41`), nunca números sueltos.
- **Nyx determinista**: seis contadores, cero IA generativa.
- **Música procedural**: nunca un MP3, nunca una canción cantada completa (v16 rechazada); el jefe sí admite «secciones» (v21).
- **Controles y guardado se avisan antes de tocarse.**

## Documentos que **no** se archivan

- `docs/MANUAL.md`, `docs/TECNICO.md`, `docs/INSPIRACION.md`, `docs/INFORME-EXPLORACION-v32.md` — hablan del juego actual.
- `jugar-local/LEEME.md` — instrucciones dentro del paquete que se reparte.
