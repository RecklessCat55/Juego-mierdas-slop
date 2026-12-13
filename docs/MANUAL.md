# THE LOOPLER · HTML — manual

> Roguelite de *slot-cars* en un solo archivo HTML. No conduce nadie: tú construyes la pista.
> Versión documentada: **v32 (5 de noviembre de 2026)** · build `TheLoopler.html` **576,4 KB**.
> Documentos hermanos: [`TECNICO.md`](TECNICO.md) (cómo está hecho, 38 capítulos) · [`INSPIRACION.md`](INSPIRACION.md) (en qué se basa) · [`INFORME-EXPLORACION-v32.md`](INFORME-EXPLORACION-v32.md) (qué salió al jugar los 6 modos).

---

## 1 · Qué es

Un roguelite de carreras de slot en el que **no conduces**: colocas **puertas** en las ranuras del circuito y el coche, al pasar, las dispara en orden. Encadenar ciertas puertas forma **combinaciones**; las combinaciones y las cartas multiplican lo que puntúa cada vuelta. Cada ciega te da un número limitado de vueltas de combustible y hay que llegar a la meta antes de vaciar el depósito o romper el motor.

Todo va en un único archivo, **sin internet, sin instalación y sin dependencias**. El progreso se guarda en el navegador.

---

## 2 · Cómo se juega en 60 segundos

1. **El coche corre solo**, en bucle. Cada vuelta dispara tus puertas **en el orden del circuito**.
2. **Coloca puertas**: clic en una puerta del panel derecho y luego en una ranura libre del circuito. Clic en una ranura ocupada la retira. El botón **Auto** coloca todas.
3. **La pantalla de ciega te dice si llegas**: «haces por vuelta» frente a «necesitas por vuelta», con un rango honesto (no un oráculo).
4. **Supera la ciega** → tienda: carta gratis entre 3, puertas, reliquias, mejoras, **vueltas extra** y compactar puertas repetidas.
5. **Cada ante son 3 ciegas**: pequeña, grande y **jefe**. El jefe cambia una regla (14 jefes distintos).
6. **Gana al jefe del ante 8**. En la pantalla de victoria puedes seguir en **modo sin fin** o **entrar en el Bucle** (◍): prestigio acumulable que multiplica puntos, carga maldiciones y te deja elegir una carta que se queda entre runs.

**Límites reales de una ciega**: combustible (`16 / 18 / 20` vueltas según pequeña/grande/jefe, más las «vueltas extra» que compres) y **desgaste** (se acumula con la velocidad y las puertas que castigan; al 100 % te quedas fuera).

---

## 3 · Los seis modos de juego

| Modo | Icono | Duración | La decisión que cambia | Cómo se pierde |
|---|---|---|---|---|
| **Clásica** | ▦ | 20-30 min | build frente a meta | combustible o desgaste |
| **A la fuerza** | ◈ | 20-30 min | jugar fuera de tu zona: te sortean un arquetipo y, si lo mantienes, todo puntúa **×1,3** | lo de siempre, pero sin bonus |
| **Vuelta rápida** | ◷ | **2 min** | una sola ciega, **90 s**, sin tienda | se acaba el reloj |
| **Temporada** | ⇉ | 15-20 min | economía a largo plazo: **5 circuitos**, 1 ciega + tienda por circuito | un circuito perdido termina la temporada |
| **Duelo** | ⚔ | 20-30 min | **Nyx corre a la vez** con su máquina | si cruza la meta antes que tú |
| **Laboratorio** | ⊞ | 1-3 min | resolver **8 puzles** con build fija y meta | no llegas a la meta del puzle |

### 3.1 · A la fuerza — los 6 arquetipos

| Arquetipo | Se mantiene si… |
|---|---|
| ✥ Con coro | llevas 2+ coches fantasma |
| ⊘ Encadenado | cierras cada vuelta con 1+ combinación |
| ◈ Banquero | no bajas de 40 de oro |
| ➤ A fondo | mantienes la velocidad a 1,2× la base |
| ▮ Lleno de puertas | tienes el 75 % de las ranuras ocupadas |
| ▤ Biblioteca | llevas 4+ cartas |

Se comprueba **en cada vuelta**: la chapa verde/roja del HUD te dice si el ×1,3 está activo.

### 3.2 · Vuelta rápida — la meta cambia con el circuito

La meta no es la del ante: es una tabla medida por circuito para que el mismo sprint sea justo en todos.

| Circuito | Meta | Circuito | Meta | Circuito | Meta |
|---|---|---|---|---|---|
| Óvalo | 970 | Estrella | 1.110 | Petalos | 810 |
| Autódromo | 910 | Lazo | 810 | Nudo | 1.200 |
| Ocho | 930 | Gema | 1.760 | Doble círculo | 950 |
| Infinito | 890 | Ciclón | 1.450 | Corazón | 1.260 |
| Trébol | 1.140 | Cacahuete | 750 | Hora | 1.620 |

### 3.3 · Laboratorio — los 8 puzles (en orden de dificultad)

| # | Puzle | Circuito · coche | Meta |
|---|---|---|---|
| 1 | Dos puertas, una meta | Óvalo · escarabajo | 410 |
| 2 | El orden importa | Óvalo · escarabajo | 630 |
| 3 | El puente | Ciclón · dado | 850 |
| 4 | **Sin frenos** | Gema · rayo | 1.170 |
| 5 | Cadena de tres | Ocho · cometa | 1.630 |
| 6 | Un fantasma ayuda | Óvalo · espectro | 2.530 |
| 7 | La vuelta perfecta | Corazón · cisterna | 4.150 |
| 8 | Coro completo | Infinito · espectro | 5.000 |

El catálogo está **ordenado por meta**: el 1 es el tutorial y el 8, el examen final. El 4 (**Sin frenos**) es el más exigente en proporción: turbo + gema castigan el desgaste, y en la exploración de la v32 fue el que más intentos consumió (1 de 3 runs lo pasó).

Cada puzle guarda **tu récord y tus intentos**. Se abre desde el menú: modo **Laboratorio** → *Abrir el Laboratorio ▸*.

---

## 4 · Contenido

| Pieza | Cantidad |
|---|---|
| Circuitos | **15** (6-8 ranuras cada uno) |
| Coches | **9** con rasgo propio |
| Kits de salida | **3** (Clásico, Turbo, Comercio) |
| Puertas | **34** definidas · **22** en el pool (12 retiradas por redundantes) |
| Combinaciones | **18** |
| Cartas | **60** |
| Reliquias | **14** |
| Jefes | **14**, cada uno con su regla |
| Climas | **20** (los extremos sólo en ciegas de jefe) |
| Contratos opcionales | **6** |
| Maldiciones del Bucle | **5** |
| Antes | **8** (3 ciegas cada uno) |
| Logros | **15** |
| Desbloqueos | **22** (16 de objetos + 6 de contenido) |

---

## 5 · Nyx, la piloto del abismo

Nyx no es una IA: son **seis contadores**. Al cerrar cada ciega mira cómo ganas (fantasmas, combos, oro, velocidad, cartas, puertas) y, si tienes una muleta clara, **te la quita** en la siguiente con una regla y una frase propia. Nunca repite el mismo golpe dos ciegas seguidas, no aparece en las primeras ciegas ni con menos de 4 vueltas, y en las ciegas de jefe no cambia la regla: sólo aprieta la meta un 8 %.

Su **resentimiento** (0-100) se guarda entre runs: cuanto más la humillas (aguantar una contramedida, tumbar un jefe, ganar la run), antes te lee y más paga; a cambio sube la meta de los jefes. Se ve en el menú como `☠ 86 · Está picada`.

| Nivel | Nombre | Resentimiento | Te lee a partir de | Paga | Meta de jefe |
|---|---|---|---|---|---|
| 0 | Ni te conoce | 0+ | 75 % de vueltas | +0 % | +4 % |
| 1 | Le caes mal | 20+ | 68 % | +4 % | +7 % |
| 2 | Te tiene fichado | 45+ | 60 % | +9 % | +10 % |
| 3 | Está picada | 70+ | 50 % | +15 % | +14 % |
| 4 | Le has tocado el motor | 90+ | 42 % | +22 % | +20 % |

El resentimiento sube **+7** por aguantar una contramedida, **+10** por tumbar un jefe y **+15** por ganar la run.

---

## 6 · Controles y atajos (los que funcionan de verdad)

| Acción | Cómo |
|---|---|
| Colocar / quitar puerta | clic en la puerta y clic en la ranura; clic en la ranura ocupada para retirar |
| Intercambiar dos ranuras | clic en una ranura y luego en otra |
| Autocolocar todo | botón **Auto** o tecla **A** |
| Pausa / reanudar el reloj | **Espacio** o botón ❚❚ |
| Velocidad ×1 / ×2 / ×4 | teclas **1 / 2 / 4** o los botones |
| Ayuda | botón **?** del HUD |
| Ajustes | botón **⚙** o **Esc** desde ajustes para salir |
| Panel en pantalla estrecha | botón **☰** |

> Nota honesta: el menú anuncia «**H** ayuda» y la barra inferior del juego insinúa «**?** ayuda», pero en la v32 **ninguna de las dos teclas está bindeada** (sólo funcionan `Espacio`, `1/2/4`, `A` y `Esc`). Está identificado como defecto **P1.1** en el informe de exploración y se corrige en la próxima versión; hasta entonces, usa el botón **?** del HUD.

---

## 7 · Guardado y privacidad

- Todo se guarda en el **`localStorage` del navegador**: récord, legado ◈, logros, combos descubiertos, Bucle, diario, semilla, historial de 20 runs, espectro y resentimiento de Nyx.
- Claves: `loopler_html_best`, `loopler_legacy`, `loopler_combos`, `loopler_achv`, `loopler_set`, `loopler_meta`, `loopler_intro`, `loopler_ghost`, `loopler_loop`, `loopler_daily`, `loopler_seed`.
- **No hay red, ni cuentas, ni analítica.** Abrir el archivo desde otra carpeta u otro navegador es otro progreso. Menú → **Borrar progreso** deja todo a cero.

---

## 8 · Semilla compartible y desafío diario

- **⚄ Semilla** (menú): escribe un número y jugarás **la misma run** que quien use ese número — mismo circuito, mismos climas, mismos jefes y misma tienda. Sin servidores. «Al azar» genera una y «Aleatoria» la quita.
- **◈ Diario**: una fecha = una semilla = la misma run para todo el mundo, con racha y un solo intento.
- Cada run acaba en el **historial** (Progreso): modo, circuito, coche, puntos, semilla y si la ganaste.

---

## 9 · Cómo abrirlo

| Opción | Qué hacer |
|---|---|
| **Rápida** | doble clic en `TheLoopler.html` |
| **Servidor local** | carpeta `jugar-local/`: `Jugar-Windows.bat`, `jugar-mac.command`, `jugar-linux.sh` o `python3 servir.py` → `http://localhost:8080` |

Si el navegador bloquea archivos locales, usa la segunda opción. Para empezar de cero, menú → **Borrar progreso**.

---

## 10 · Ajustes disponibles

Sonido, música procedural, volumen, calidad gráfica, tamaño de píxel, **CRT** (`Auto / Máxima / Rápido / Sin`), suavizado y **movimiento reducido**. El CRT se puede cambiar con la partida en marcha sin recargar.
