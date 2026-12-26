# Relevo: cómo seguir en una sesión nueva

Escrito el 26 de diciembre de 2026. Todo lo que hace falta está en la rama `claude/lucid-ptolemy-9g4f5g`.
A la rama principal (`main`) le faltan los últimos commits: la curva nueva de renaceres, la herramienta de la prueba
de diversión, su veredicto, los arreglos a medias y este documento.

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

**Arreglos de diversión de las peonzas, ronda 1: a medias.** El commit «A medias: arreglos de diversión…» pasa
tipos, lint y formato en los dos juegos. No se ha pasado la batería ni se han repetido las partidas. El motivo de
cada arreglo está en [VEREDICTO.md](VEREDICTO.md). Lo encargado, que hay que contrastar con el código:

1. Golpe mínimo: cada golpe quita una parte de la vida máxima (~10 % normal, ~30 % embestida; ni muros ni Nyx),
   igual en cliente y servidor. Meta: al menos 85 % de tiradas con algún animal tumbado y 2–5 de media, del minuto
   0 al 120, yendo siempre a la zona más nueva. Después, recolocar `Config.Rebirth.costs`: primer renacer a los
   22–27 min jugando, los siguientes entre 12 y 40, y el automático cerca del doble.
2. Quien empieza: menús de uno en uno (se veían los ocho en el segundo 1), con prueba; la tienda, desde el primer
   muro; primera Fiebre antes de 90 s aunque se juegue mal.
3. En automático, comprar solo cada 6 s, con interruptor «Auto-compra» encendido de serie, y elegir la zona donde
   más tumba.
4. Ninguna ventana se abre sola (el botón de Nyx late) y las ayudas duran 4 s como mucho, sin tapar el centro.
5. `Config.Offline.rate` de 0,5 a 0,15 en los dos juegos.
6. Sanear NaN e infinito en `kit/server/Data.luau` al cargar y guardar, con prueba.

**Para cerrarla:** `todo.sh` de las peonzas, partidas de toy-car-loop, repetir `partida.sh` y comparar con la tabla
de VEREDICTO.md, commit, subir la versión privada (sería la 5) y apuntar el resultado. Tres rondas como máximo.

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

Peonzas, **privada**, versión 4 (sin la curva nueva de renaceres ni lo de la ronda 1):
universo `10794669476`, lugar `92047407272623`, https://www.roblox.com/games/92047407272623.
Toy Car Loop no tiene experiencia todavía. Ninguna persona ha confirmado cómo van de sonido, tacto y fluidez las
últimas versiones; las pruebas son con jugadores simulados. Detalles en [PUBLICAR.md](PUBLICAR.md).

## Preparar la máquina

- El entorno `juego-mierdas-slop` ya guarda la clave de Roblox. El aviso «ROBLOX_API_KEY está vacía» es normal.
- Programas: `rokit install` dentro de un juego (versiones en `rokit.toml`).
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
