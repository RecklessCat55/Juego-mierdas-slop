# Último Giro

**Roguelite de peonzas contra Nyx. Montas, lanzas y no tocas.**
Juego original (nombre de trabajo), en un solo archivo HTML, sin red ni dependencias. Versión 0.1.0: primera versión jugable de principio a fin.

**▶ Jugar:** [`dist/UltimoGiro.html`](dist/UltimoGiro.html) (doble clic) o `python -m http.server --directory dist` y abrir `http://localhost:8000/UltimoGiro.html`.

## Cómo se juega

- Tú no controlas la peonza: la montas (4 piezas + pegatinas), eliges **desde dónde** la lanzas y **con cuánta fuerza**, y el duelo se resuelve solo.
- Cada duelo es contra **Nyx**. Su peonza tiene un **giro**; bájaselo a cero a golpes antes de que el tuyo se gaste. A los 50 s llega la muerte súbita.
- Cada choque hace **FUERZA × MULTI × impacto**. Críticos, racha, muro y sacarla del estadio multiplican.
- 7 barrios × 3 duelos; el tercero de cada barrio es un jefe con regla propia. Al vencerlo eliges **botín**. Al final, **La Negra**; después, modo sin fin.
- **Nyx te lee**: seis contadores miran de dónde sale tu daño. Si dependes de una sola cosa, en el duelo siguiente viene preparada contra ella. Su resentimiento (0-100) se guarda entre runs.

Teclas: `Espacio` lanzar/pausa · `← →` apuntar · `F` velocidad · `Esc` pausa/volver · `H` ayuda · `Intro` botón principal · `F11` pantalla completa. Mando: stick apunta, A confirma, B vuelve, Start pausa, Y velocidad, cruceta navega.

## Contenido (v0.1.0)

24 piezas (6 por hueco) · 35 pegatinas · 8 botines · 6 estadios · 11 climas (3 extremos, sólo en jefes) · 5 peonzas de Nyx + 6 jefes + jefa final · 6 contramedidas · 3 peonzas de salida · 13 logros · español e inglés.

## Código

```
src/core.js      motor puro: física, contenido, balance, tienda (sin DOM; corre en Node)
src/nyx.js       retrato animado de Nyx en Canvas 2D (traído del proyecto anterior del autor)
src/ui.js        canvas, paneles, overlays, audio procedural, teclado, ratón y mando
src/style.css    estética neón
build.py         src/ → dist/UltimoGiro.html (y lo copia a steam/app/index.html)
test/core.js     pruebas del motor: determinismo, guardado, todo el contenido, reglas, balance
test/balance.js  bots que juegan runs enteras: % de victorias y curva por etapa
steam/           envoltorio Electron + Steamworks (ver abajo)
```

```bash
python build.py            # recompila
node test/core.js          # debe acabar en TODO EN VERDE
node test/balance.js 200   # curva de dificultad medida
```

Todas las perillas de balance están en `CFG` (principio de `src/core.js`). `CFG.goalTable` es el giro de la peonza de Nyx por barrio y está **medido con bots**, no calculado.

**Balance medido** (200 runs por caso, bot que compra con cabeza): La Clásica 57 %, La Brava 38 %, La Pesada 41 % de victorias. Bot que compra sin pensar: 0 %. Duelos de 8-28 s.

## Restricciones que respeta

Un solo archivo, sin red (el build falla si aparece un recurso remoto) · sin IA generativa: Nyx son contadores deterministas · música y efectos procedurales, sin archivos de audio · sin scroll: escenario fijo 1280×720 escalado · climas extremos sólo en jefes · guardado tolerante a campos ausentes · semilla reproducible (misma semilla y mismo lanzamiento = mismo duelo exacto).

## Steam

`steam/` contiene el envoltorio de escritorio. **No lo he ejecutado**: requiere `npm install` (descarga Electron) y el cliente de Steam abierto.

```bash
python build.py
cd steam
npm install
npm start            # prueba local; con Steam abierto usa el App ID 480 (Spacewar, la app de pruebas de Valve)
npm run dist:win     # genera steam/build/win-unpacked, que es lo que se sube con SteamPipe
```

Lo que ya está hecho en el juego para Steam:

- **Logros** con identificadores estables (`ACH_FIRST_WIN`, `ACH_RUN_WIN`…, ver `ACHIEVEMENTS` en `core.js`). Hay que crear en Steamworks logros con esos mismos nombres de API.
- **Guardado en archivos** (`userData/save/*.json`, escritura atómica) para activar Steam Auto-Cloud sobre esa carpeta.
- **Mando** completo y navegación por foco: base para Steam Deck.
- **Español e inglés**, pantalla completa, pausa al perder el foco, salir desde el menú.

Lo que tienes que hacer tú (no lo puede hacer nadie por ti):

1. Alta en **Steamworks** y pago de la tasa por aplicación (Steam Direct). Te dan tu **App ID**: ponlo en `steam/steam_appid.txt`.
2. **Comprobar el nombre**: buscar «Último Giro» / «Last Spin» en Steam y en registros de marcas antes de fijarlo.
3. **Página de tienda**: cápsulas e imágenes en los tamaños que pide Steamworks, 5+ capturas, tráiler, descripción, etiquetas. La página debe estar publicada como «Próximamente» al menos dos semanas antes del lanzamiento.
4. Configurar en Steamworks: logros, Auto-Cloud, compatibilidad de mando, y subir el build con SteamPipe.
5. Revisión de Valve del build y de la página antes de poder publicar.

## Qué falta para un lanzamiento comercial

- **Contenido**: para 10+ horas hacen falta bastantes más piezas, pegatinas, jefes y estadios, y metaprogresión (desbloqueos más allá de las 3 peonzas).
- **Arte de las peonzas**: ahora son discos con franjas; cada pieza debería verse en la peonza.
- **Pruebas con jugadores reales**: el balance está medido con bots, no con personas.
- **Rendimiento y Steam Deck**: sin medir en hardware real.
- **Más idiomas**, icono de la aplicación, firma del ejecutable.

## Relación con el proyecto anterior

Este juego **no** es el fan game `TheLoopler.html` ni lo reutiliza como juego: tiene otro núcleo (duelo físico de peonzas, no un coche que dispara puertas en orden), otro contenido y otro nombre. Del proyecto anterior sólo se conservan piezas propias del autor: el azar con semilla, el formato de cifras, el concepto de Nyx (contadores y resentimiento), su retrato animado, el clima con extremos sólo en jefes y la estética CRT/neón. El fan game sigue intacto en la raíz.
