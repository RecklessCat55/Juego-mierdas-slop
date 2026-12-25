# Juegos

| Juego | Para entrar | Estado |
|---|---|---|
| **The Loopler** · navegador | **[▶ Jugar](TheLoopler.html)** · [más abajo](#the-loopler) | v32, jugable. |
| **Último Giro** · navegador | **[▶ Jugar](ultimo-giro/dist/UltimoGiro.html)** · [guía](ultimo-giro/LEEME.md) | v0.2, jugable. Dificultad medida con bots, sin pruebas con jugadores; la versión de Steam no se ha ejecutado nunca. |
| **Spin Tops For Animals** · Roblox | **[Fichero para Studio](roblox/spin-tops-for-animals/build/spin-tops-for-animals.rbxl)** · [guía](roblox/spin-tops-for-animals/README.md) | Terminado. Falta probarlo en Roblox Studio y en un móvil. |
| **Toy Car Loop** · Roblox | **[Carpeta](roblox/toy-car-loop/)** | En construcción: todavía no hay fichero para Studio. |

Los de navegador son un único archivo HTML: descárgalo y ábrelo con doble clic. Sobre los de Roblox, empieza por **[roblox/LEEME.md](roblox/LEEME.md)**; para publicarlos, [roblox/docs/PUBLICAR.md](roblox/docs/PUBLICAR.md).

---

## The Loopler

**Fan game en un único archivo HTML.** No conduce nadie: tú construyes la pista. Roguelite de carreras de *slot* con puertas, combinaciones, cartas y una rival que aprende de cómo ganas. Sin internet, sin instalar nada, sin dependencias.

15 circuitos · 9 coches · 60 cartas · 14 reliquias · 34 puertas · 18 combinaciones · 14 jefes · 20 climas · 6 modos de juego · 8 puzles de laboratorio · guardado local sin cuentas.

| Documento | Para qué |
|---|---|
| [docs/MANUAL.md](docs/MANUAL.md) | Manual del jugador: cómo se juega, modos, contenido, controles, guardado, semilla y diario. |
| [docs/TECNICO.md](docs/TECNICO.md) | Cómo está hecho, del motor al audio procedural. |
| [docs/INSPIRACION.md](docs/INSPIRACION.md) | Qué es ingeniería inversa, qué es homenaje y qué se descartó. |
| [docs/INFORME-EXPLORACION-v32.md](docs/INFORME-EXPLORACION-v32.md) | Una run de cada modo, con 18 conclusiones priorizadas y sus números medidos. |
| [docs/desarrollo/](docs/desarrollo/LEEME-desarrollo.md) | Archivo histórico: análisis, betas, dirección de arte y borradores. |
| [PROMPT-AUDITORIA-TheLoopler.md](PROMPT-AUDITORIA-TheLoopler.md) | Encargo de auditoría externa: cómo jugarlo, qué medir y qué informe entregar. |

**Paquete repartible:** [`jugar-local/`](jugar-local/) trae el HTML, lanzadores para Windows, Mac y Linux, y `servir.py` para quien no pueda abrir archivos locales (`http://localhost:8080`). Guía rápida: [`jugar-local/LEEME.md`](jugar-local/LEEME.md).

**Código y pruebas:**

```
loopler-html/src/core.js   motor puro, testeable en Node
loopler-html/src/ui.js     canvas, HUD, tienda, entrada
loopler-html/build.py      une src/ → TheLoopler.html
loopler-html/test/         balance, smoke, versiones y capturas headless
```

```bash
python3 loopler-html/build.py          # recompila el HTML
node loopler-html/test/v32.js          # suite de la versión
node loopler-html/test/balance.js      # curva de dificultad medida
```

Las pruebas de navegador esperan sus dependencias en `/tmp/node_modules` (ver `loopler-html/test/_deps.sh`) y, muchas, el juego en `/home/user/TheLoopler.html`.

*Fan game no oficial, sin ánimo de lucro y sin afiliación con Mheep ni Zero Percent. Sin código, arte, sonido ni textos del juego original: sólo la idea de mecánicas.*
