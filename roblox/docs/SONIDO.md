# Que suene bien de verdad

Pedidos: «más variedad de sonidos», «lo que fallaba eran los efectos», «busca efectos gratis en internet y añádelos».

## 1. Qué fallaba

- El audio propio no está subido a Roblox (`SoundIds.sfx = 0`), así que todo tiraba de la reserva.
- La reserva son **los 11 archivos que trae el cliente** (comprobado en su manifiesto, versión 0.751): saltar, caer,
  pitido del volumen… cambiados de tono. Por muchas capas que se pongan, suena a eso.
- Si el audio subido no cargase (moderación, permisos), `sourceOf` lo elegiría igual: **silencio total**.

## 2. De dónde sale cada sonido: tres escalones

1. **Lo nuestro:** `audio/efectos.ogg` por juego, hecho con **grabaciones de verdad CC0** (§3). Es lo que hay que oír al final.
2. **Biblioteca de Roblox**, mientras no se suba lo nuestro: `kit/server/SoundFinder.luau` busca con
   `AssetService:SearchAudioAsync` (`AudioSubType = SoundEffect`, `MaxDuration`), dentro de `pcall`.
   - Sólo vale si lo publica Roblox (`Creator.Id == 1`) o `IsEndorsed`, el título acaba en «(SFX)» y lleva la palabra pedida
     y ninguna prohibida. Hasta 4 variantes por efecto.
   - Unas 24 búsquedas, una cada 2,5 s; si da 429, espera 30 s. El resultado se guarda en un DataStore con la versión de la lista y
     los demás servidores ya no buscan. Se manda al cliente en la foto inicial.
3. **Lo del cliente:** lo que hay hoy, como último recurso.

**Nada se da por cargado:** cada archivo se prueba con `ContentProvider:PreloadAsync(lista, función)` y sólo se usa con
`Enum.AssetFetchStatus.Success`. Si falla, ese efecto baja un escalón y sale **un** aviso claro en la salida con el
motivo. Con la trampa `sonidos` (sólo pruebas) se ve la lista: efecto, escalón y un botón para oírlo.

## 3. Grabaciones: `/home/user/roblox/cc0/` (fuera del repositorio)

`CC0-Public-Domain-Sounds` (4.036) y dos de Kenney. Sólo carpetas con licencia CC0 clara: `kenney_*`, `*-CC0-*`/`*-cc0-*`
(rubberduck), `bb - *`, `Micro Pack - *`, `warfork-cc0`. Al repositorio va sólo el resultado y `audio/CREDITOS.md` con archivo de
origen, autor y licencia de cada efecto (no obliga, pero es lo correcto).

| Efecto | De dónde |
|---|---|
| Golpe a un bicho | `impactPunch_medium/heavy`, `impactSoft_*` + un chasquido claro (`bfh1_hit`) |
| Caparazón, metal | `impactPlate_*`, `impactMetal_*`, `impactBell_heavy` |
| Gelatina, barro | `slime`, `plop`, `bubble` |
| Champiñón y rebotes | `spring`, `Slide Whistle` (Quick Rise, Bounce) |
| Bicho que cae | voz de su familia + `Slide Whistle - Fast Drop` corto |
| Voces por familia | `80-CC0-creature-*` (cute, monster, bug, grunt, roar), `angerdog`, `Cat Meows` |
| Muros | `impactPlank`, `impactMining`, `bfh1_rock_breaking`, `bfh1_wood_breaking` |
| Dinero | `chipLay`, `chipsCollide`, `chipsStack`, `handleCoins`: cada «clin» un tono más |
| Bote y premio grande | `chipsHandle` en cascada + `jingles_STEEL`/`PIZZI` |
| Mejora, compra | `powerUp`, `confirmation` + moneda |
| Menús | `kenney_interfacesounds` (click, open, close, switch, toggle) |
| Explosiones | `bang`, `cannon`, `explosion` |
| Lanzar, embestir | `Organic Wooshes`, `sfx100v2_air` + `spring` |
| Coches | puerta = `jingles`/marimba afinada; choque `impactPlate`; meta `jingles_NES` corto; derrape de ruido filtrado |
| **Presentador** | `kenney_voiceoverfighter`: «Combo!», «Multi kill!», «Flawless victory!» · `voiceoverpack`: «New highscore!», «Level up!», «Power up!» |

El presentador sólo en momentos grandes (`Show.big`), como mucho uno cada 8 s, y con su propio ajuste para quitarlo.
Lo que no exista grabado y ya suene bien sintetizado (campanillas, melodías), se queda.

## 4. Cómo se prepara cada uno

- Mono, 48 kHz, **sin silencio delante** (el golpe entra en menos de 10 ms), cola entera hasta −30 dB y fundido corto.
- Pico ≤ −3 dBTP. Los cortos (< 0,4 s) se igualan por pico; los largos, a unos −18 LUFS. La música, ~10 dB por debajo.
- **Que se oiga en un móvil:** si un golpe tiene casi todo por debajo de 300 Hz, se le suma un chasquido claro.
- 6 variantes del golpe normal, 3 como mínimo de todo lo que se repita más de una vez cada 5 s.
- En el juego: todo plano (hijo de `SoundService`), `Volume` ≤ 1, y un limitador suave en el grupo de efectos.

## 5. Se da por bueno

- Prueba con cargas que fallan: sin atlas, con atlas caducado, sin biblioteca y sin nada: **siempre suena algo** y nunca hay error.
- Medidas de cada efecto (duración, ataque, pico, energía por encima de 300 Hz) y una hoja con la onda de todos.
- Los dos juegos con `efectos.ogg` nuevo, `efectos.json`, `SoundIds.luau` y `CREDITOS.md`.
- Guía de un minuto para subirlo a mano en Studio, por si no se usa la clave: subir el archivo, copiar su número y pegarlo en
  el atributo `EfectosId` de `ReplicatedStorage` (el juego lee ese atributo antes que `SoundIds`).
