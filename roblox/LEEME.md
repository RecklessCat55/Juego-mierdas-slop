# Los juegos de Roblox

Dos juegos nuevos para Roblox que nacen de los de navegador. Comparten el código de base y las
herramientas; por lo demás son independientes: cada uno se publica por su cuenta.

| Juego | De qué va | Nace de | Estado |
| --- | --- | --- | --- |
| 🌀 [**Spin Tops For Animals**](spin-tops-for-animals/README.md) | Lanzas peonzas, mareas animales y llenas tu corral. Cada 10 minutos, todo el servidor contra Nyx | [Último Giro](../ultimo-giro/LEEME.md) | Terminado. Falta probarlo en Roblox Studio |
| 🏎️ **Toy Car Loop** ([carpeta](toy-car-loop)) | Coches de juguete que dan vueltas en tu alfombra. Pones puertas de sumar y multiplicar, y el orden importa | Lo aprendido con [The Loopler](../LEEME.md), con nombre, arte y reglas propias | En construcción |

**Para verlo ya:** abre [`spin-tops-for-animals/build/spin-tops-for-animals.rbxl`](spin-tops-for-animals/build/spin-tops-for-animals.rbxl)
con Roblox Studio y pulsa **Play**. En Studio las compras son gratis y la partida no se guarda.

> Ninguno de los dos se ha probado todavía en Roblox Studio ni en un móvil. Se han probado con un
> simulador propio que ejecuta el código real, con varias personas a la vez y con fallos provocados.
> Encuentra muchos errores, pero no sustituye a verlo con tus ojos.

## Publicarlos, en tres pasos

1. **Pruébalo.** Ábrelo en Studio y, después, en tu móvil. La lista de lo que hay que mirar está en la guía.
2. **Súbelo.** El juego, las imágenes, los sonidos y los productos de la tienda.
3. **Ábrelo al público.** Primero sólo pueden entrar mayores de 16; para todo el mundo hay unos requisitos más.

La guía completa, paso a paso: **[docs/PUBLICAR.md](docs/PUBLICAR.md)**. Y para la semana siguiente:
[qué mirar los primeros 7 días y qué cambiar](docs/INVESTIGACION.md#8-los-primeros-7-días).

## Documentos

| Documento | Para |
| --- | --- |
| [docs/INVESTIGACION.md](docs/INVESTIGACION.md) | Por qué estos dos juegos y no otros: qué funciona en Roblox, qué se descartó, riesgos y fuentes |
| [docs/PUBLICAR.md](docs/PUBLICAR.md) | Cómo publicarlos |
| [docs/KIT.md](docs/KIT.md) | Para programar: normas, herramientas y piezas comunes |
| [README de Spin Tops](spin-tops-for-animals/README.md) | Abrirlo, cambiar precios, animales y códigos |
| [Diseño de Spin Tops](spin-tops-for-animals/docs/DISENO.md) | Cómo funciona por dentro, con sus números |

## Qué hay en cada carpeta

| Carpeta | Qué es |
| --- | --- |
| `spin-tops-for-animals/` · `toy-car-loop/` | Un juego cada una, completo por sí solo: `src/` código, `build/` fichero para Studio, `marketing/` imágenes, `audio/` sonidos y `tests/` pruebas |
| `kit/` | Lo común a los dos: guardado, tienda, misiones, premios, menús, avisos, idiomas… Se cambia **aquí**, nunca en las copias `src/*/Kit` |
| `herramientas/` | Comprobar, jugar sin Studio, hacer fotos, generar imágenes y sonidos, y publicar |

## Comprobar que todo va bien

Desde esta carpeta:

| Orden | Para |
| --- | --- |
| `herramientas/todo.sh spin-tops-for-animals` | Pasar todas las pruebas de un juego. Unos 15 segundos |
| `python3 herramientas/sync-kit.py` | Copiar el kit a los dos juegos después de cambiarlo |

Los programas necesarios se instalan con [Rokit](https://github.com/rojo-rbx/rokit): `rokit install`
dentro de la carpeta de cualquiera de los dos juegos. El resto de órdenes está en [KIT.md](docs/KIT.md).

Autor: **RecklessCat55**. Ninguno de los dos usa código, arte ni sonidos de otros juegos. La única pieza de
otra persona es [ProfileStore](https://github.com/MadStudioRoblox/ProfileStore) (licencia Apache-2.0), que
se encarga de guardar las partidas.
