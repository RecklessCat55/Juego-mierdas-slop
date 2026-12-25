# ¿Es divertido? Cómo se prueba

Pedido: «cuando lo termines, pruébalo, dime si es divertido y, si no, en qué falla y mejóralo». Se hace **al cerrar cada
fase**, no sólo al final. Que no haya errores no cuenta como divertido: la versión que resultó un tostón pasaba todas las pruebas.

## 1. Jugarlo

`herramientas/partida.sh <proyecto> <persona> <minutos>`: servidor y cliente de verdad en el simulador, con entradas como las
de una persona (tarda en reaccionar, falla, se distrae). Guarda la partida segundo a segundo y una tira de fotos cada 2 s.

| Persona | Cómo juega | Qué se mira |
|---|---|---|
| **Nueva** | 9 años, móvil, no lee, toca lo que brilla | Si entiende qué hacer en 10 s; primer minuto y medio |
| **Metida** | Conduce, apunta, gasta bien | Si jugar bien se nota y si siempre hay algo que decidir |
| **De fondo** | Automático y mirando a ratos | Si apetece mirar y si algo le invita a coger el mando |
| **La que vuelve** | Entra al día siguiente | Si sabe por dónde iba y hay algo nuevo en 20 s |

Minutos 0-10, 25-35 y 120-130 (con trampas de prueba para llegar, por las mismas funciones del juego).

## 2. Medirlo

| Pregunta | Medida | Aprobado |
|---|---|---|
| ¿Decido algo? | Decisiones que cambian el resultado, por minuto | ≥ 12 metida · ≥ 5 nueva |
| ¿Importa cómo juego? | Dinero por minuto: jugando bien contra automático | entre ×1,6 y ×2,2 |
| ¿Es siempre igual? | Parecido entre una tirada (o vuelta) y las 5 anteriores | < 60 % |
| ¿Pasa algo? | Ritmo de estímulos de DOPAMINA §7 | cumple |
| ¿Sé qué quiero? | Tiempo sin una meta a la vista a menos de 3 min | 0 s |
| ¿Me aburro? | Rato más largo sin nada nuevo (cosa, bicho, regla, sitio) | ≤ 90 s en la 1.ª hora |
| ¿Me frustro? | Fallos seguidos sin saber por qué o sin premio | ≤ 2 |
| ¿Se entiende? | Letreros a la vez en pantalla / tapado del centro | ≤ 5 / ≤ 10 % |

## 3. Mirarlo

Opus repasa las tiras de fotos **sin leer antes las medidas** y contesta por escrito, por cada persona: qué quiero hacer ahora mismo ·
qué ha sido lo mejor de este minuto · en qué momento dejaría de jugar y por qué · qué le contaría a un amigo. Si a lo último no
sale una frase clara, la fase no aprueba aunque las medidas estén bien.

## 4. Arreglarlo

Los tres fallos que más aburren, no veinte pequeños. Se arreglan, se repite **la misma partida** (misma semilla) y se
compara antes y después. Como mucho tres rondas por fase; si sigue sin aprobar, lo que falla es la idea: se cambia o se quita.

Resultado en `docs/VEREDICTO.md`, con fecha: divertido sí o no, por qué, qué falla y qué se ha cambiado.

## 5. Lo que esto no puede decir

El simulador no es Roblox: no dice cómo se siente el mando en la mano, ni cómo suena, ni a cuántos fotogramas va en un
móvil. Eso sale de una partida de verdad de 10 minutos. Con cada versión va una hoja de cinco preguntas para
quien la pruebe, y **lo que diga una persona pesa más que cualquier medida de aquí**.

De la skill de pruebas de Roblox: las trampas se comprueban en el servidor y sólo valen en Studio o para quien está en la lista, llaman a las
funciones de verdad, y las fases con varios jugadores se prueban con dos, entrando en los dos órdenes y saliendo a mitad.

## 6. Números de la economía (repaso del 25-12 con la skill de economía)

- **Peonzas, renacer.** Antes los huecos entre renaceres eran 24, 13, **6**, 9, 15, 21, 13, 18, **43**, **50** min. Ahora 24, 14, 12, 14,
  22, 18, 25, 35, 15, 21 jugando y 42, 19, 24, 24, 25, 19, 37, 38 en automático. Son datos en `Config.Rebirth.costs`.
- **Peonzas, por vigilar:** giro, imán y corral llegan al máximo hacia las 1:45-2:30. Desde ahí sólo se mejora la fuerza: lo tienen que
  llenar los mundos y las cartas, no más niveles.
- **Coches:** 18, 14, 14 y 20 min entre renaceres; se repasa cuando esté la fusión.
- **Los dos:** falta cambiar por el valor de fábrica cualquier número roto (NaN o infinito) al cargar y antes de guardar
  (`kit/server/Data.luau`). Nada al azar se paga con Robux, así que no hay que enseñar probabilidades.
