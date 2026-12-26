# El corral: tus animales son tuyos

Pedido de quien encarga el juego: poder **fijar** animales y **no perder nunca por la cara** uno con el que te has encariñado.
Antes: se quedaban los que más dinero dan, el resto se vendía sin avisar y al renacer solo sobrevivían los 3 mejores.
Estado: **programado**. Las reglas puras están en `Util/Economy` (lo que gana y quién sale) y `Util/Pen` (casita, renacer, reparación).

## Reglas

1. **Fijar.** Tocas un animal tuyo (en el corral o en la ventana) y sale un corazón. Un fijado nunca sale solo del corral, nunca
   se vende y sigue contigo al renacer. Para venderlo o guardarlo hay que quitarle antes el corazón.
   Un fijado vive siempre en el corral: fijar uno de la casita lo saca (el peor sin fijar le cambia el sitio), y uno dormido
   no se puede fijar hasta que despierte.
2. **Cuántos.** 3 al empezar y +1 cada 2 renaceres, hasta 8. Siempre menos que los sitios del corral.
3. **Fijar no castiga.** Un fijado gana como mínimo lo mismo que el peor no fijado del corral. Si no hay otros, lo suyo.
4. **La casita.** Quien vivía en el corral y pierde el sitio no se vende: se va a dormir a la casita (60 sitios), que se ve al lado
   del corral. De ahí se saca, se fija o se vende a mano (el automático ni saca ni guarda: nada vuelve solo). Los recién cazados que no entran en el corral se venden como ahora.
5. **Casita llena.** Se vende el que menos vale, nunca uno raro ni el único de su especie, y se avisa antes: con 50, un aviso pequeño.
   Si solo quedan protegidos, se vende el recién llegado, como si no hubiera entrado.
   «Raro» es épico o mejor, dorado, arcoíris, sombra o TITÁN. Guardar a mano con la casita llena no se permite:
   nunca se vende a nadie por tocar «Guardar».
6. **Renacer.** Se quedan los fijados; si son menos de 3, se completa con los mejores. Los demás van a la casita. Los de una zona
   aún cerrada duermen hasta que la vuelves a abrir: no se pierde a nadie y renacer sigue siendo empezar de nuevo.
   Para que de verdad no se pierda nadie, al renacer la casita puede pasarse de 60; después, por cada uno que llega
   se vende como mucho uno, así que no se vacía de golpe. Guardar uno de una zona cerrada pide confirmar.
   La ventana de renacer enseña quién se queda antes de confirmar.
7. El automático nunca fija, suelta ni vende fijados.

## Ventana «Mis animales»

Se abre con el botón «Animales» (desde 3 animales; va en una tercera columna junto a los menús, para no caer bajo el joystick),
tocando un animal de tu corral (abre su ficha y no lanza la peonza) o tocando la casita.
Arriba el corral, abajo la casita. Tocar uno: su dibujo, lo que gana y tres botones (corazón, sacar o guardar, vender). Vender uno raro
pide confirmar. No se abre sola. La primera vez que se queda un raro, una ayuda de 4 s al acabar la tirada: «Tócalo para fijarlo» (espera si hay otra ayuda o el tutorial).

## Datos y seguridad

- `Pet.id` (número propio, del contador `petSeq`) y `Pet.fav`. `lodge = {}` para la casita. Hace falta migración 1 → 2: poner `id` a los
  que ya hay; nadie pierde nada.
- Remotos `PetFav(id, sí/no)`, `PetMove(id, corral/casita)`, `PetSell(id)`: el servidor busca el `id` en ese perfil y decide.
- `Economy.placePet` sigue pura: recibe los fijados y devuelve quién sale. Misma función en `tests/balance`, donde quien conduce
  saca además de la casita lo que despierta y mejora su corral (`sacar=0` para no hacerlo).
- Al cargar, `Pen.repair` da número a quien no lo tenga o lo repita, sin quitar animales.

## Pruebas

Un fijado malo aguanta 500 cazas mejores · renacer conserva los fijados · quien sale va a la casita · no se saca a nadie de una zona cerrada ·
un `id` ajeno o repetido no hace nada · no se duplica al mover y vender a la vez · un perfil antiguo entra sin perder animales ·
los tiempos de renacer no cambian más de un 10 %.
Están en `Util/Pen.spec` y en las partidas «corral…», «mis animales…», «renacer conserva…», «un perfil antiguo…» y
«el primer raro…». Balance con 16 semillas a 125 min: los renaceres medios se mueven menos de un 3 %.
