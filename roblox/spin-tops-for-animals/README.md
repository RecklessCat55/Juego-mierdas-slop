# 🌀 Spin Tops For Animals

Lanzas una peonza, mareas a los animales y se vienen a vivir a tu corral, donde dan dinero sin parar.
Con ese dinero mejoras la peonza, rompes el muro de cada zona y llegas a animales más raros. Cada
10 minutos aparece **Nyx**, una peonza gigante, y todo el servidor pelea junto contra ella.

| | |
| --- | --- |
| Plataforma | Roblox: móvil primero, también ordenador y tableta |
| Personas por servidor | **8 como máximo** (una parcela para cada una) |
| Idiomas | Inglés, español y portugués |
| Contenido | 12 zonas, 54 animales, 14 peonzas, 6 tipos de cielo |
| Autor | RecklessCat55 |

> **Todavía no se ha probado en Roblox Studio.** Lo que hay es: revisión de tipos, 53 pruebas
> unitarias y 28 partidas completas simuladas con el código real, todas bien. Falta verlo en Studio
> y en un móvil de verdad antes de publicar.

Cómo se juega por dentro y con qué números: [docs/DISENO.md](docs/DISENO.md). Por qué este juego y
no otro: [INVESTIGACION.md](../docs/INVESTIGACION.md).

## Abrirlo

**Lo más rápido, sin instalar nada más que Roblox Studio:**

1. Abre [`build/spin-tops-for-animals.rbxl`](build/spin-tops-for-animals.rbxl).
2. Arriba a la izquierda, elige *Test* y pulsa **Play** (F5).
3. Para probarlo en compañía: en ese mismo menú, *Server & Clients*, 2 jugadores y **Play** (F7).

En Studio nada es de verdad: la partida no se guarda, las compras son gratis y no se apuntan
estadísticas.

**Para cambiar el código:** instala [Rokit](https://github.com/rojo-rbx/rokit), ejecuta
`rokit install` en esta carpeta y luego `rojo serve`. Con el complemento de Rojo en Studio, cada
cambio aparece al momento.

### Órdenes para probar

En el chat del juego. Sólo funcionan en Studio y, ya publicado, para la cuenta dueña. Si el juego
pertenece a un grupo, publicado no le funcionan a nadie.

| Orden | Hace |
| --- | --- |
| `/gm cash 1e6` · `/gm gems 100` | Dinero o gemas |
| `/gm zone 5` | Abre hasta la zona 5 |
| `/gm top saw` | Te da una peonza |
| `/gm animal capybara 3 2` | Saca un animal en tu zona: nombre, tamaño (1–4) y mutación (1–7) |
| `/gm give capybara/2/2` | Ese animal, directo a tu corral |
| `/gm boost x2cash 60` | Potenciador durante 60 segundos |
| `/gm buy starter` | Simula una compra |
| `/gm launch 0.9` | Lanza con esa potencia |
| `/gm nyx` | Llama a Nyx ahora mismo |
| `/gm reset` | Empieza de cero (te expulsa: vuelve a entrar) |

## Cambiar cosas

Casi todo lo que querrás tocar son **listas y números en `src/shared/`**.

| Quiero cambiar… | Fichero | Ojo con |
| --- | --- | --- |
| Precio de las mejoras | `Config.luau` → `Config.Upgrades` | Pasa los robots después: un número pequeño lo mueve todo |
| Dureza de los muros | `Config.luau` → `Config.Walls` | |
| Cuándo y cuánto da renacer | `Config.luau` → `Config.Rebirth` | |
| Peonzas y su precio | `Tops.luau` | No cambies los `id` |
| Animales | `Species.luau` y su nombre en `Strings.luau` | Ver abajo |
| Zonas | `Zones.luau` | |
| Nyx: cada cuánto, vida, premios | `Config.luau` → `Config.Nyx` | |
| El cielo: cada cuánto y con qué suerte | `Util/Sky.luau` | |
| Misiones, premio diario y regalos | `Goals.luau` | |
| **Códigos** | `src/server/CodeList.luau` | Está en el servidor a propósito: así nadie los lee |
| Tienda: qué da y su precio en Robux | `Products.luau` | El precio que se cobra es el de Roblox: cámbialo en los dos sitios |
| Cualquier texto | `Strings.luau` | Siempre en los tres idiomas |
| Los datos que se guardan | `src/server/Template.luau` | Si cambias su forma, sube `VERSION` y añade una migración |

### Añadir un animal

1. En `Species.luau`, una línea **al final de su zona**:
   ```lua
   add(1, "Rare", "hamster", { body = "quad", main = "F2B66D", belly = "FFF3E0", accent = "D98B45", ears = "round" })
   ```
2. En `Strings.luau`, su nombre en inglés, español y portugués:
   ```lua
   add("sp_hamster", "Hamster", "Hámster", "Hamster")
   ```

El dibujo sale solo a partir de esos datos. **Los `id` son para siempre**: están dentro de las
partidas guardadas. Se pueden añadir animales, pero no quitarlos ni cambiarles el `id`.

### Códigos que ya funcionan

| Código | Da |
| --- | --- |
| `RELEASE` | 20 gemas y 10 minutos de tus ingresos |
| `DIZZY` | Dinero x2 durante 15 minutos |
| `NYX` | 15 gemas y fuerza x2 durante 10 minutos |
| `CAPYBARA` | Un cerdito grande de oro y 10 gemas |

### Cambios al momento, sin publicar

En Creator Hub → tu juego → *Configs*, crea alguna de estas claves. Llegan solas a los servidores
que ya están abiertos; si la borras, vuelve el valor normal.

| Clave | Tipo | Para |
| --- | --- | --- |
| `cash_mult` | número | Fin de semana de dinero x2: pon `2` |
| `power_mult` | número | Lo mismo con la fuerza |
| `mutation_mult` | número | Más animales mutantes |
| `event_message` | texto | Un aviso para cada persona que entre |

## Comprobarlo

Desde la carpeta `roblox/`:

| Orden | Para |
| --- | --- |
| `herramientas/todo.sh spin-tops-for-animals` | **Todo**: tipos, estilo, pruebas, partidas y paquete. Unos 15 segundos |
| `herramientas/errores.sh spin-tops-for-animals` | Sólo errores de escritura, y arregla el formato |
| `lune run herramientas/jugar.luau spin-tops-for-animals` | Sólo las partidas simuladas |
| `cd spin-tops-for-animals && lune run tests/specs` | Sólo las pruebas unitarias |
| `cd spin-tops-for-animals && lune run tests/balance 60` | Cuatro robots juegan 60 minutos: cuánto tarda cada zona |
| `cd spin-tops-for-animals && rojo build default.project.json -o build/spin-tops-for-animals.rbxl` | Vuelve a crear el fichero de Studio |

`tests/balance` deja probar un número sin tocar el código:
`lune run tests/balance 60 Upgrades.power.cost=20`.

La revisión de tipos necesita las definiciones de Roblox de `luau-lsp`: indica dónde están con la
variable `RBX_TYPES`. Lo demás se instala con `rokit install`.

## Cómo está ordenado

```
src/shared/            reglas y catálogos, comunes a servidor y pantalla
  Config · Species · Tops · Zones · Goals · Products · Strings
  Util/                las cuentas del juego, sin nada de Roblox, y sus pruebas (*.spec.luau)
  Art/                 cómo se dibujan animales y peonzas
src/server/            lo que decide
  Systems/             Runs (tiradas) · Herd (animales) · Progress (dinero, zonas, renacer)
                       Plots (parcelas) · Nyx · World (mapa) · Meta (misiones, códigos…)
  Template · CodeList  datos guardados y códigos
src/client/            lo que se ve
  Controllers/         un fichero por parte de la pantalla
src/*/Kit/             código común a los dos juegos: NO se edita aquí
tests/                 lanzador de pruebas y robots de economía
build/                 el juego listo para abrir en Studio
```

`src/*/Kit` son copias de [`roblox/kit`](../kit). Cambia el original y ejecuta
`python3 herramientas/sync-kit.py`. Más en [KIT.md](../docs/KIT.md).

## Antes de publicar

El paso a paso está en [PUBLICAR.md](../docs/PUBLICAR.md). Lo que no se puede olvidar:

- [ ] Abrirlo en Studio y en un móvil.
- [ ] Poner el servidor en **8 jugadores como máximo**. Una novena persona se quedaría sin parcela.
- [ ] Crear los pases y productos. Hasta entonces la tienda se ve, pero sus botones no hacen nada.
- [ ] Comprobar con una compra real de las baratas que llega el premio.
- [ ] Poner al menos dos miniaturas que enseñen el juego de verdad.
