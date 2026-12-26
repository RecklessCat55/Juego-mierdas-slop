# Duelos de animales

Pedido de quien encarga el juego: «batallas de versus con los animales que tengas en el corral contra otra gente».
Estado: **programado** (sin probar en Roblox de verdad). Usa los `id` y los corazones del corral ([CORRAL.md](CORRAL.md)).
Es aparte del PvP de peonzas de [PARTIDA.md](PARTIDA.md) §14.

## Cómo se juega (1 a 2 min)

1. **Retar.** El botón ⚔️ (aparece con 3 animales), tocar a otro jugador o la campana de la plaza abren «Duelos»: se reta a alguien o a
   «quien sea». Al otro le sale «¿Duelo?» 10 s arriba, sin tapar el medidor ni el volante. Hay interruptor «No molestar» (guardado).
   Si nadie acepta en 15 s, rival de la casa, y se dice que lo es (decir que no a un reto directo no corta la búsqueda). No se vuelve a
   molestar a la misma persona en 20 s, ni el mismo retador en 90 s. Con menos de 3 animales se pelea con los que haya, los mismos por lado.
2. **Equipo.** 3 animales de tu corral, en el orden que quieras. Salen puestos los del último duelo o los fijados. 15 s.
3. **Pelea.** Cada animal, montado en su peonza, en un cuenco. Es un sumo con una sola barra de mareo: llena, sale del cuenco. En cada choque los dos eligen
   a la vez y en secreto, con 5 s:

   | Jugada | Gana a | Pierde con |
   |---|---|---|
   | 💥 Embestir | 🎯 Apuntar | 🛡️ Plantarse |
   | 🛡️ Plantarse | 💥 Embestir | 🎯 Apuntar |
   | 🎯 Apuntar | 🛡️ Plantarse | 💥 Embestir |

   Si eligen lo mismo, chocan y los dos se marean un poco. Quien no elige a tiempo hace una al azar.
4. **El carácter cuenta**, una vez por animal y a la vista del rival:

   | Carácter | Qué hace |
   |---|---|
   | 💨 `dodge` | al perder, casi esquiva: recibe el 35 % del empujón |
   | 🐚 `shell` | al perder, aguanta la mitad |
   | 🪀 `bouncy` | al perder, recibe el empujón y devuelve la mitad |
   | 💣 `boom` | al caer marea al rival |
   | 🏋️ `heavy` | su primer choque ganado empuja más: el doble si estaba plantado, ×1,4 si no |
   | 💪 terco | los animales sin rasgo: su primer empate lo gana |
   | 🪽 `fly` | voladores: pasa por encima de un 🛡️ Plantarse y no lo pierde (uno por equipo) |

   El terco es nuevo: sin él, los animales sin rasgo perdían de sobra contra los que tienen uno.
5. Cae uno, sale el siguiente. Gana quien deja al otro sin animales. A los 2 min gana quien tenga menos mareo.
   Hay un botón 🏳️ (dos toques) para rendirse.

## Que sea justo

- Rareza, tamaño y mutación suman como mucho un **8 %** de empujón: gana quien lee mejor al rival. Un pollito querido puede ganar.
- **Nunca se pierde un animal, dinero ni gemas**, y no se apuesta nada.
- El corral sigue dando dinero durante el duelo.

## Qué se gana

- Quien gana: monedas (3 min de su ingreso) y una copa. Quien pierde: 1 min (y en empate, los dos). Con premio, 10 duelos al día (UTC,
  los de la casa cuentan) y 3 contra la misma persona; después se sigue jugando sin premio (evita que dos amigos se dejen ganar).
  Quien se va o se rinde no cobra.
- Cada animal guarda sus victorias y las enseña en su ficha: 1, 10 y 50 dan cinta, corona y aura. Solo adorno. Da más motivo para fijarlo.
  Se apuntan a los que llegaron a salir, y sólo en duelos con premio.
- Clasificación semanal de copas (empieza en lunes), en un cartel junto al cuenco. Contra la casa, un tercio del premio y sin copas.

## Datos y seguridad

- `shared/Util/DuelSim.luau` puro (estado + dos jugadas + azar → estado nuevo), con pruebas. `server/Systems/Duels.luau`, `client/Controllers/DuelView.luau`.
- Todo lo decide el servidor. La jugada del rival no se manda hasta que han elegido los dos: si no, un tramposo la vería.
- El equipo se copia al empezar: vender o mover un animal a mitad no cambia nada. Quien se desconecta pierde; si se va mientras se elige
  equipo o se cierra el servidor, el duelo se anula sin premio.
- `shared/Util/DuelBook.luau`: límites, copas, medallas y equipos (puro, con pruebas). Los números, en `Config.Duel`.
- Remotos con límite de ritmo: `DuelAsk`, `DuelAnswer`, `DuelTeam`, `DuelMove` (C2S); `Duel` (S2C). Uno por persona a la vez.
- No se puede retar en plena tirada, contra Nyx o en otro duelo; el modo automático se pausa y vuelve solo.
- Quien quiera mirar ve el cuenco en la plaza (un duelo a la vez; quien pelea ve el suyo).

## Pruebas

Ninguna jugada gana más del 40 % contra azar · repetir siempre la misma ronda el 50 % de los duelos (entre pesados, plantarse llega al 63 %:
es su carácter y se ve) · el mejor equipo contra el peor gana menos del 65 % con jugadas al azar · un 3 contra 3 son unos 25 choques
(1,5 a 2 min) · la jugada del rival no sale del servidor antes de tiempo · irse a mitad da la victoria al otro y no duplica premio ·
nadie pierde un animal · límite de premios.
