# Dos mitades: el circuito gana solo, las carreras las conduces tú

Pedido por quien lo prueba: «que tengas el apartado de farmeo AFK, que es el de las puertas, y
luego que también haya carreras donde tú puedes elegir el coche que tienes dando vueltas».

| | Circuito de puertas | Carreras |
|---|---|---|
| Qué es | Farmeo AFK. Va solo, siempre. | Conduces tú, con volante de verdad. |
| Qué haces | Comprar, colocar puertas, mejorar | Girar, derrapar, esquivar, adelantar |
| Qué da | El dinero de cada segundo | Un buen empujón: dinero, gemas, coches |
| Coche | Todos los tuyos | **El que elijas de los que dan vueltas** |

Mientras corres, tu circuito sigue ganando y se dice en pantalla: «Tu circuito: +$1.2M».

## 1. Cuándo se corre

- Botón grande **CARRERA**, siempre disponible desde el tercer coche. Nada de esperar 10 minutos.
- Al pulsarlo: elegir coche → parrilla. Se espera 8 s a que se apunte gente del servidor (se les
  avisa con un botón) y se rellena con bots hasta 6 corredores. Nyx corre siempre.
- Tres vueltas, entre 60 y 80 s. Gana quien cruza primero, no quien suma metros en un minuto.
- La **Gran Carrera de Nyx** sigue cada 10 minutos, igual pero con premio grande y todos juntos.

## 2. Elegir coche

- Salen los coches de tu circuito como tarjetas con su modelo girando, y tres barras:
  **Velocidad, Agarre y Peso**. Sale marcado el último que usaste. Un toque para elegir y otro
  para correr.
- Las barras salen del coche, no de tus mejoras: `shared/Racing.luau`, puro. El nivel sube las tres
  poco a poco (el mejor coche corre como mucho un 18 % más que el peor: se gana conduciendo).
  Cada coche tiene además un carácter: el tiburón gira, la hamburguesa pesa, el cohete corre y
  derrapa mal… Tamaño grande = más peso, menos agarre.
- El coche se ve en la carrera con su tamaño y su acabado.

## 3. Conducir

Arcade, sin la física de Roblox: el coche vive en coordenadas del circuito (avance `s`, posición a lo
ancho `x`, velocidad, rumbo respecto a la pista), así no vuelca, no se cae y se puede comprobar.
Todo en `shared/Util/Drive.luau`, puro y con pruebas.

- **Acelera solo.** Se gira a izquierda y derecha y hay un botón de **DERRAPE** y otro de **TURBO**.
- En las curvas el coche se va hacia fuera según velocidad, peso y agarre: hay que girar. En
  recta, se coloca donde quieras, sin carriles.
- **Derrape:** mantenerlo en una curva gira más cerrado y carga chispas: azules, naranjas, moradas.
  Al soltar, impulso de 0,6 / 1,1 / 1,7 s. Es lo que separa a quien sabe.
- **Turbo:** se llena recogiendo monedas y derrapando. Es la parte «suelta en VERDE» de siempre en
  la salida, que se queda.
- **Rebufo:** 1 s detrás de otro coche da un tirón.
- **Choques:** contra el borde, pierde un 25 % y saltan chispas (nunca se queda parado); entre
  coches, el más pesado aparta al otro.
- En la pista: recuadros de impulso, aceite (trompo de 0,8 s), monedas y rampas cortas con salto.
- Mandos: móvil, arrastrar el pulgar izquierdo en cualquier sitio y botones a la derecha; teclado,
  A/D o flechas, Mayús o Espacio derrape, F turbo; mando, palanca, gatillo derecho derrape, A turbo.
- Se siente en 1 fotograma: el coche propio lo calcula el cliente. Se inclina al girar, las ruedas
  giran, la cámara se abre con la velocidad y se retrasa un poco en las curvas.

## 4. Red y trampas

- El cliente manda `Drive(s, x, v, marcas)` a 10 Hz como mucho, números comprobados. El servidor no
  se lo cree: acepta avanzar como mucho lo que ese coche puede con los impulsos que ha podido
  coger, `s` nunca salta ni da la vuelta sin pasar por los puntos de control, y si no cuadra lo
  devuelve a lo último bueno. Las vueltas, el orden y los premios los decide el servidor.
- A los demás se les ve con interpolación, 0,15 s por detrás. Los choques entre personas los
  resuelve cada una sobre su propio coche.
- Los bots y Nyx los lleva el servidor con el mismo `Drive`, con errores humanos: cada bot tiene
  un nivel y afloja o aprieta poco, sin que se note.

## 5. Premios

- Cuenta la posición: 1.º 3 min de ingresos, 2.º 2, 3.º 1,5, los demás 1. Más 1 gema por podio.
- Gran Carrera: lo de siempre (8 y 3 minutos, 12 y 4 gemas, y su coche a las 7 victorias).
- Correr sin parar debe ganar entre 1,5 y 2,5 veces lo que gana quien sólo mira el circuito: que
  compense jugar, sin que lo AFK parezca inútil. Probarlo en `tests/balance.luau`.
- Récord de vuelta propio y del servidor, a la vista al terminar.

## 6. Cómo se da por bueno

Pruebas de `Drive`: la misma entrada da lo mismo a 30, 60 y 144 fps (error < 1 %); sin girar en
las curvas se choca pero se termina; derrapando bien se gana entre un 6 y un 12 % por vuelta; ningún
coche es siempre el mejor; un cliente que miente en `s`, `v` o `x` no gana nada. Partida simulada
con 1, 3 y 6 personas, alguien que se va y alguien que entra tarde. Fotos de elegir coche,
parrilla, curva derrapando, meta y resultados, en móvil y en ordenador.

## 7. Lo aprendido con la carrera de antes

- La luz normal sólo se pone con `CameraRig.mode() == "race"`: la elección de coche y la parrilla deben
  estar ya en ese modo, o se cuela la luz del suceso (disco, noche…).
- El asfalto es muy oscuro: los coches negros necesitan bordes claros.
- El campo de visión llega a su tope a 85 studs/s; hay que repartirlo hasta la velocidad máxima real para
  que los acelerones se noten. La cámara se retrasa velocidad/11 studs: dale un punto adelantado.
- Quita los controles de Roblox **después** de `CameraRig.race` (el editor de puertas los reactiva al
  cambiar de modo) y devuélvelos siempre: al acabar, al salir, al reaparecer y si no llega el final.
- Los coches de los demás, con un muelle sin rebote y sin retroceder nunca.
- Antes de salir, Nyx cae en el centro de la pantalla: semáforo y número, a la izquierda.

## 8. El clima cambia la carrera

Pedido: «en los coches se pone a nevar, se hiela la pista y, claro, tienes menos control». `Util/Room.luau` ya da el
calendario de sucesos; se le añaden nieve, lluvia y viento (se abre la ventana de la habitación) y cada suceso
pasa a cambiar la conducción. Números en `shared/Weather.luau`, leídos por `Drive`.

| Suceso | Qué cambia al conducir |
|---|---|
| ❄️ Nieve | pista helada: 45 % menos de agarre, frenar y girar tarde se paga; los derrapes cargan el doble |
| 🌧️ Lluvia | charcos: pisarlos a tope hace aquaplaning; el que va delante levanta agua y tapa la vista |
| 💨 Viento | empuja de lado en las rectas; los coches pesados casi no lo notan |
| 🫧 Burbujas | poca gravedad: las rampas son saltos enormes |
| 🍬 Azúcar | pista pegajosa: más lento, pero los impulsos duran el doble |
| 🌙 Luces fuera | sólo alumbran los faros |
| 🪩 Disco | los recuadros de impulso cambian de sitio con la música |
| 🌟 Dorado | monedas ×3 por la pista |

- **Elegir coche importa:** al elegir se ve el tiempo que va a hacer y qué barra conviene («❄️ Nieve: busca
  agarre»), con una marca en los tres coches que mejor le van.
- El clima de una carrera es el de la salida y no cambia hasta la meta. Nyx y los bots lo sufren igual.
- **El circuito AFK nunca pierde.** Cada suceso potencia un tipo de puerta (×1,5 mientras dura) y se ve en los
  coches: resbalan, salpican, vuelan un poco. Quien mira el pronóstico y recoloca, gana más.
