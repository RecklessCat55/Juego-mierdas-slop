# Relevo: cómo seguir en una sesión nueva

Escrito el 26 de diciembre de 2026. Todo lo que hace falta está en la rama `claude/lucid-ptolemy-9g4f5g`.
A la rama principal (`main`) le faltan los últimos commits: la curva nueva de renaceres, la herramienta de la prueba
de diversión, su veredicto, la ronda 1 y este documento.

## Qué se está haciendo

Dos juegos de Roblox independientes, **Spin Tops For Animals** (peonzas) y **Toy Car Loop** (coches), lo más
divertidos posible, para publicarlos a nombre de quien los encarga. Lo que ha pedido:

- Se le responde en español, corto y sin tecnicismos.
- Ahorro total de tokens, aunque vaya más lento: un solo programador a la vez entre los dos juegos, una foto y
  una revisión por entrega, la batería completa una vez por fase.
- Opus piensa y revisa, Sonnet con esfuerzo alto programa, Haiku explora.
- Autonomía: no pararse a preguntar qué toca. Para de verdad cuando lo pide.
- Nada se hace público sin su permiso: primero lo prueba. Subir la versión privada sí está autorizado.
- Al final, ofrecer (no crear por cuenta propia) un repositorio para cada juego.

## Dónde se quedó

**Peonzas, las tres rondas de diversión: cerradas y subidas** a la experiencia privada (versión 7). Las dos baterías pasan
enteras. Resultados y lo que queda, al final de [VEREDICTO.md](VEREDICTO.md).

**Corral con animales fijados y casita: hecho y subido** (versión 8).

**Animales especiales únicos: hechos y subidos** (versión 9).

**Duelos de animales entre jugadores: hechos y subidos** (versión 10).

**Auras, anillos, alas y cintas: hechos y subidos**, sin texturas (versión 11).

**Dibujos de Kenney en las auras: hechos y subidos** (versión 12), con el sí de quien encarga el juego. La pluma de las alas, nuestra, también
(versión 14).

**Animales voladores: hechos y subidos** (versión 13).

**Lo siguiente:** el paso 1 de la lista; los especiales de cada peonza, la racha y el último tirón
(PARTIDA.md §12) están **a medias y sin revisar** en `docs/a-medias/especiales-peonza.patch` (`git apply` desde la raíz): fallaba
la partida de la Fiebre en automático. Parado a petición de quien encarga el juego: no seguir hasta que lo pida.

## Qué viene después

Un paso cada vez, por este orden:

1. Las tiradas se parecen demasiado (87 %): adelantar las fases que dan variedad a las peonzas. Lanzamiento,
   clima, mundos con portal, PvP opcional, cartas y jefe (`spin-tops-for-animals/docs/PARTIDA.md` §9–15).
2. Los otros 27 modelos de coche (`toy-car-loop/docs/COCHES.md` §6).
3. Fiebre y circuito que suena en los coches ([DOPAMINA.md](DOPAMINA.md)).
4. Auditoría de Toy Car Loop, sin arreglar: AUTO con el pedal se ignora en Turbo y Laps; `SetLayout` llega antes de
   acabar; Builder y ParadeView se recalculan con cada cambio de dinero; hasta 3 niveles de Cars por un precio; la
   tarjeta del desfile reaparece sobre la carrera o el editor; RaceView crea tablas en cada fotograma; el álbum se
   rehace cerrado; `Rebirth.max` de 60 a 37; los carteles se amontonan con 9 puertas o más; la ayuda tapa texto.
5. Fusión de coches por familias (`toy-car-loop/docs/FUSION.md`).
6. Carreras conducidas con clima (`toy-car-loop/docs/CARRERAS.md`).
7. Cierre: estados de [PLAN.md](PLAN.md), README y diseño de los coches, LEEME, portadas nuevas, personas de prueba
   para los coches, comprobar si el audio de efectos ya está aprobado, experiencia privada y audio de Toy Car Loop,
   y el paso `tienda`.

## Lo publicado

Peonzas, **privada**, versión 14 (con las tres rondas, el corral nuevo, los especiales, los duelos, las auras y los voladores):
universo `10794669476`, lugar `92047407272623`, https://www.roblox.com/games/92047407272623.
Toy Car Loop, **privada**, versión 2, con su audio y sin icono, miniaturas ni tienda: universo `10795077214`, lugar
`96072675648994`, https://www.roblox.com/games/96072675648994. Ninguna persona ha confirmado cómo van de sonido, tacto y fluidez las
últimas versiones; las pruebas son con jugadores simulados. Detalles en [PUBLICAR.md](PUBLICAR.md).

## Preparar la máquina

- El entorno `juego-mierdas-slop` ya guarda la clave de Roblox. El aviso «ROBLOX_API_KEY está vacía» es normal.
- Programas: versiones en `rokit.toml`. `rokit install` falla en la nube (no llega a la API de GitHub): se bajan los zip
  de `github.com/<repo>/releases/download/…` a `~/.local/bin`.
- Tipos: `scripts/globalTypes.d.luau` del repositorio de luau-lsp (etiqueta 1.71.0), y `RBX_TYPES=<ruta>`.
- Las skills de Roblox de GitHub se instalaron en la máquina, no en el repositorio. Si hacen falta, están en
  `tabooharmony/roblox-brain` y `gamedev-skills/awesome-gamedev-agent-skills`; se revisan antes de instalarlas.
- Fotos de `partida.sh`: `npm i three@0.170 @fontsource/fredoka @fontsource/fredoka-one @fontsource/luckiest-guy`
  en una carpeta temporal y `MUNDO_NPM=<carpeta>/node_modules`.

Desde `roblox/`:

| Orden | Para |
| --- | --- |
| `herramientas/errores.sh <juego>` | Tipos, lint y formato |
| `herramientas/todo.sh <juego>` | Batería completa |
| `herramientas/partida.sh <juego> todas` | Prueba de diversión; sale en `$SALIDA` |
| `python3 herramientas/sync-kit.py` | Copiar el kit a los dos juegos (se edita en `kit/`) |
| `python3 herramientas/publicar.py <juego> --solo lugar` | Subir la versión |

No abrir `herramientas/mundo/api.json`: es enorme.
