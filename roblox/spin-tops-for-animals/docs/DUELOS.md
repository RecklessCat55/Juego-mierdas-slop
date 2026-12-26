# Duelos de animales

Pedido de quien encarga el juego: «batallas de versus con los animales que tengas en el corral contra otra gente».
Estado: **diseñado, sin programar**. Va después del corral nuevo ([CORRAL.md](CORRAL.md)): usa sus `id` y sus corazones.
Es aparte del PvP de peonzas de [PARTIDA.md](PARTIDA.md) §14.

## Cómo se juega (1 a 2 min)

1. **Retar.** Tocas a otro jugador (o la campana ⚔️ de la plaza) y le sale «¿Duelo?» 10 s, sin tapar la partida. Hay interruptor «No molestar».
   Si nadie quiere en 15 s, rival de la casa, y se dice que lo es.
2. **Equipo.** 3 animales de tu corral, en el orden que quieras. Salen puestos los del último duelo o los fijados. 15 s.
3. **Pelea.** Cada animal, montado en su peonza, en un cuenco. Es un sumo: gana el que saca al otro o lo marea. En cada choque los dos eligen
   a la vez y en secreto, con 5 s:

   | Jugada | Gana a | Pierde con |
   |---|---|---|
   | 💥 Embestir | 🎯 Apuntar | 🛡️ Plantarse |
   | 🛡️ Plantarse | 💥 Embestir | 🎯 Apuntar |
   | 🎯 Apuntar | 🛡️ Plantarse | 💥 Embestir |

   Si eligen lo mismo, chocan y los dos se marean un poco. Quien no elige a tiempo hace una al azar.
4. **El carácter cuenta**, una vez por animal y a la vista del rival: `dodge` esquiva una jugada perdida · `shell` aguanta la mitad ·
   `bouncy` devuelve el empujón · `boom` marea al rival al caer · `heavy` empuja el doble plantado.
5. Cae uno, sale el siguiente. Gana quien deja al otro sin animales. A los 2 min gana quien tenga menos mareo.

## Que sea justo

- Rareza, tamaño y mutación suman como mucho un **±20 %** entre los dos equipos: gana quien lee mejor al rival. Un pollito querido puede ganar.
- **Nunca se pierde un animal, dinero ni gemas**, y no se apuesta nada.
- El corral sigue dando dinero durante el duelo.

## Qué se gana

- Quien gana: monedas (3 min de su ingreso) y una copa. Quien pierde: 1 min. Con premio, 10 duelos al día y 3 contra la misma persona;
  después se sigue jugando sin premio (evita que dos amigos se dejen ganar).
- Cada animal guarda sus victorias y las enseña en su ficha: 1, 10 y 50 dan cinta, corona y aura. Solo adorno. Da más motivo para fijarlo.
- Clasificación semanal de copas. Contra la casa, un tercio del premio y sin copas.

## Datos y seguridad

- `shared/Util/DuelSim.luau` puro (estado + dos jugadas + azar → estado nuevo), con pruebas. `server/Systems/Duels.luau`, `client/Controllers/DuelView.luau`.
- Todo lo decide el servidor. La jugada del rival no se manda hasta que han elegido los dos: si no, un tramposo la vería.
- El equipo se copia al empezar: vender o mover un animal a mitad no cambia nada. Quien se desconecta pierde.
- Remotos con límite de ritmo: `DuelAsk`, `DuelAnswer`, `DuelTeam`, `DuelMove` (C2S); `Duel` (S2C). Uno por persona a la vez.
- No se puede retar en plena tirada, contra Nyx o en otro duelo; el modo automático se pausa y vuelve solo.
- Quien quiera mirar ve el cuenco en la plaza.

## Pruebas

Ninguna jugada gana más del 40 % contra azar · el mejor equipo contra el peor gana menos del 65 % con jugadas al azar · la jugada del rival no
sale del servidor antes de tiempo · irse a mitad da la victoria al otro y no duplica premio · nadie pierde un animal · límite de premios.
