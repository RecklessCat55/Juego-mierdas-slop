# The Loopler · HTML

**Fan game jugable en un único archivo HTML.** No conduce nadie: tú construyes la pista. Roguelite de carreras de *slot* con puertas, combinaciones, cartas, 6 modos y una rival que aprende de cómo ganas.

**▶ Jugar: [`TheLoopler.html`](TheLoopler.html)** — doble clic. Sin internet, sin instalar nada, sin dependencias. Build **v32**, 576 KB.

---

## Documentación

| Documento | Para qué |
|---|---|
| **[docs/MANUAL.md](docs/MANUAL.md)** | Manual del jugador: cómo se juega, los 6 modos, contenido, controles, guardado, semilla, diario. |
| **[docs/TECNICO.md](docs/TECNICO.md)** | Cómo está hecho: 38 capítulos de ingeniería, del motor al audio procedural. |
| **[docs/INSPIRACION.md](docs/INSPIRACION.md)** | Honestidad intelectual: qué es ingeniería inversa, qué es homenaje y qué se descartó. |
| **[docs/INFORME-EXPLORACION-v32.md](docs/INFORME-EXPLORACION-v32.md)** | Una run de cada modo, funcionalidad por funcionalidad, con 18 conclusiones priorizadas y sus números medidos. |
| **[docs/desarrollo/](docs/desarrollo/LEEME-desarrollo.md)** | Archivo: análisis, betas, dirección de arte y borradores (histórico, con índice). |
| **[PROMPT-AUDITORIA-TheLoopler.md](PROMPT-AUDITORIA-TheLoopler.md)** | Encargo de auditoría externa adaptado a este proyecto (QA + dev web + diseñador de pulido): cómo jugarlo, qué medir y qué informe entregar. |

## El paquete repartible

[`jugar-local/`](jugar-local/) contiene el HTML, tres lanzadores (`Jugar-Windows.bat`, `jugar-mac.command`, `jugar-linux.sh`) y `servir.py` para quien no pueda abrir archivos locales (`http://localhost:8080`). Su guía rápida es [`jugar-local/LEEME.md`](jugar-local/LEEME.md).

## Código y pruebas

```
loopler-html/src/core.js   motor puro, testeable en Node
loopler-html/src/ui.js     canvas, HUD, tienda, entrada
loopler-html/build.py      concatena src/ → ../TheLoopler.html
loopler-html/test/         balance, smoke, v32 y capturas headless
```

```bash
python3 loopler-html/build.py          # recompila el HTML
node loopler-html/test/v32.js          # suite de la versión
node loopler-html/test/balance.js      # curva de dificultad medida
```

## En una línea

15 circuitos · 9 coches · 60 cartas · 14 reliquias · 34 puertas · 18 combinaciones · 14 jefes · 20 climas · 6 modos de juego · 8 puzles de laboratorio · guardado local sin cuentas.

---

*Fan game no oficial, sin ánimo de lucro y sin afiliación con Mheep ni Zero Percent. Sin código, arte, sonido ni textos del juego original: sólo la idea de mecánicas.*
