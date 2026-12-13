# The Loopler · cómo jugar en local

Todo va dentro de un único archivo: **no necesita internet ni instalar nada.**

**Manual completo: [`MANUAL.md`](MANUAL.md)** — va en esta misma carpeta: modos, contenido, controles, guardado.

## Opción 1 (la más rápida)

Doble clic en **`TheLoopler.html`**. Se abre en tu navegador y ya está.

Si al hacer doble clic se abre un editor de código en vez del navegador:
clic derecho → *Abrir con* → Chrome / Firefox / Edge / Safari.

## Opción 2 (servidor local, si tu navegador bloquea archivos locales)

- **Windows:** doble clic en `Jugar-Windows.bat`
- **macOS:** doble clic en `jugar-mac.command`
- **Linux:** doble clic en `jugar-linux.sh` (o `python3 servir.py` en una terminal)
- Con Python a mano en cualquier sistema: `python3 servir.py`

Se abre solo en `http://localhost:8080`. Para cerrarlo: `Ctrl+C` en la ventana negra.

## Reglas en 20 segundos

1. El coche da vueltas solo. Cada vuelta puntúa y dispara las puertas en el orden en que las has colocado.
2. Tienes un número limitado de **vueltas de combustible** por ciega: **16 / 18 / 20** según sea pequeña, grande o jefe (más las «vueltas extra» que compres).
3. La pantalla de ciega te dice si llegas: *haces por vuelta* frente a *necesitas por vuelta*.
4. Supera la ciega → tienda (carta gratis entre 3, puertas, reliquias, mejoras y vueltas extra).
5. Cada ante son 3 ciegas; la tercera es un **jefe** que cambia las reglas (14 jefes distintos).
6. Supera el jefe del **ante 8** y ganas. Después: **modo sin fin** o entrar en el **Bucle** (prestigio con maldiciones).

## Controles

| Acción | Tecla / gesto |
|---|---|
| Colocar una puerta | clic en la ficha (panel derecho) y luego clic en una ranura del circuito |
| Quitar una puerta | clic en la ranura ocupada |
| Intercambiar dos ranuras | clic en una ranura libre y luego en otra |
| Autocolocar / quitar | botón **Auto** o tecla `A` |
| Pausa | `espacio` (o el botón ❚❚) |
| Velocidad | `1` / `2` / `4` o los botones x1 x2 x4 |
| Ayuda | botón **?** del HUD |
| Ajustes (sonido, calidad, CRT) | el engranaje; `Esc` para cerrar |
| Panel en móvil | botón ☰ |

Consejo: empieza en x2 — a x1 las ciegas se hacen largas.

## Los 6 modos

| Modo | Icono | Duración | Qué cambia |
|---|---|---|---|
| Clásica | ▦ | 20-30 min | la run de siempre: 8 antes |
| A la fuerza | ◈ | 20-30 min | te sortean un arquetipo; mantenerlo da ×1,3 |
| Vuelta rápida | ◷ | 2 min | una sola ciega de 90 s, sin tienda |
| Temporada | ⇉ | 15-20 min | 5 circuitos, 1 ciega y 1 tienda por circuito |
| Duelo | ⚔ | 20-30 min | Nyx corre a la vez: si cruza antes, pierdes |
| Laboratorio | ⊞ | 1-3 min | 8 puzles con build fija |

## Cómo se guarda el progreso

El récord, el legado (◈), los logros, los combos descubiertos y el resentimiento de Nyx se guardan en el **almacenamiento local del navegador**.
Si abres el archivo desde otra carpeta o navegador, verás un progreso distinto.
Para empezar de cero: menú → **Borrar progreso**. No hay red, ni cuentas, ni analítica.
