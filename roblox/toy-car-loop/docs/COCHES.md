# Los 36 coches, bien hechos

Pedido por quien lo probó: «cúrrate más los modelos de los coches». Las ideas valen; el modelo no:
son objetos puestos encima de un monopatín, casi todo cajas lisas, con las ruedas en un palo.

La regla que lo cambia todo: **el objeto ES el coche, no va encima**. Tapado el tema, tiene que
seguir pareciendo un coche de juguete; tapadas las ruedas, tiene que seguir reconociéndose el objeto.

## 1. Lo que lleva todo coche

- **Postura de coche trucado:** ruedas de atrás más grandes (2,5) que las de delante (2,0), morro
  bajo, culo alto. Las ruedas asoman por fuera de la carrocería.
- **Aletas:** cada rueda tiene su arco (óvalo o cilindro del color de la carrocería, o una pieza del
  tema: lechuga, espuma, garra). Se acabó el eje a la vista de lado a lado.
- **Ruedas de verdad:** goma gorda, llanta metida hacia dentro y un tapacubos con algo asimétrico
  (radios, aspa, dibujo del tema). Hoy ningún código hace girar las ruedas.
- **Cara de coche:** ojos, que son los faros, con párpado o ceja según su carácter; una boca o
  parrilla; parachoques. Ninguna cara igual a otra.
- **Trasera:** dos pilotos rojos y un escape. Es lo que más se ve en la carrera.
- **Un sitio de conductor:** cabina, asiento, parabrisas o escotilla.
- **Nada de caras lisas:** toda superficie de más de 2,5 studs lleva algo que la parta (raya, panel,
  rejilla, remache, escalón). Los cantos gordos se rompen con óvalos, cuñas o una capa más estrecha.
- **Color:** un principal, un secundario que contraste, un acento y un oscuro. Nada de marrón sobre
  marrón. Los brillos (una tira clara arriba) hacen que parezca plástico.

## 2. Piezas y presupuesto

- Forma nueva en el kit, `"egg"`: óvalo de tres medidas (`SpecialMesh` de tipo `Sphere`). El
  material no se ve en ella, así que no lleva Neon, y el acabado se nota sobre todo en las demás.
- **Dos niveles de detalle.** Cada pieza puede llevar `d = true` (detalle). `CarArt.pieces(id,
  acabado)` da el modelo entero; con el tercer argumento `true` quita los detalles.
  - Entero: hasta 30 piezas en Común y Raro, 38 en Épico y Legendario, 46 en Mítico y Secreto.
    Para tus coches, el desfile, la carrera, el álbum y las miniaturas.
  - Ligero: hasta 14 piezas. Para los coches de los demás en sus pistas. Misma silueta y colores.
    Quedan las 4 gomas (sin llanta ni radio) y 10 piezas de carrocería y cara.
- Las ruedas gastan 12 del entero (10 con `through`, llanta pasante), así que para el coche
  quedan 18 en Común y Raro, 26 en Épico y Legendario y 34 en Mítico y Secreto. `through` sólo
  vale si la carrocería baja hasta y ≈ 0,75 y tapa el centro: si no, se ve el eje.
- **Fusiones:** cada pieza lleva grupo (`body`, `face`, `crown`, `tail`, `side`, `wheel`) y cada
  modelo declara `mount` (roof, rear, flank, nose, width). La cara nunca va apoyada en la corona.
- Medidas: hasta 6,9 de ancho, 7,35 de alto y unos 8 de largo (colas y llamas, hasta z = ±5,3). Pisa en y = 0 y mira a −Z.
- `paint` y `trim` siguen igual: el acabado tiñe `paint`, y la cara no cambia nunca.

## 3. Subir de rareza se tiene que ver de lejos

| Rareza | Qué gana |
|---|---|
| 1 | Limpio y simpático. Una sola broma. |
| 2 | Alerón o adorno grande. Dos colores fuertes. |
| 3 | Motor a la vista o escapes dobles. |
| 4 | Silueta que se sale del coche: alas, cuerno, tentáculos. |
| 5 | Luces: bajos de neón, llantas que brillan, fuego. |
| 6 | Imposible: piezas que flotan alrededor, sin soporte. |

## 4. Coche a coche

**1.** `woody` ranchera de madera clara con paneles oscuros, remaches y una tabla de surf en la baca ·
`brick` ladrillo de construcción con ocho tetones, matrícula y volante grande · `crayon` dragster: el
cuerpo es la cera, el morro la punta, papel rasgado y el alerón otra cera más pequeña · `banana`
descapotable: la piel abierta en cuatro tiras hace de aletas y la fruta es la cabina · `sneaker`
zapatilla baja: suela blanca gorda como faldón, cordones, lengüeta de parabrisas y raya al lado ·
`soap` pastilla redondeada con espuma en las cuatro aletas y burbujas en el escape.

**2.** `duck` pato de goma con gafas de aviador, alas pegadas de aletas y cola de alerón · `toaster`
cromada años 50: dos tostadas que asoman, palanca al lado, ruleta detrás · `burger` por capas: pan de
abajo de chasis, lechuga ondulada de aletas, queso que gotea, carne, pan con sésamo de techo y dos
patatas de escape · `bathtub` bañera con patas doradas de aletas, espuma, patito y ducha de alerón ·
`pizza` porción con la punta de morro, borde gordo detrás, queso que cae y peperoni de llantas ·
`cactus` maceta de barro con faldón, cactus con dos brazos en alto, flor y púas claras.

**3.** `cat` naranja a rayas, orejas, bigotes, patas delanteras de aletas y cola en alto · `shark`
morro en punta, branquias, dientes en el parachoques y aleta de alerón · `melon` media sandía: cáscara
a rayas de casco, interior rojo con pepitas, asiento en la pulpa · `robot` cabeza cuadrada con pantalla
de ojos, brazos que agarran las ruedas, antena y tuercas · `piano` de cola: tapa abierta con su
puntal, teclado de parrilla, pedales dorados de escape · `frog` ojos saltones arriba, boca enorme, ancas
de aletas y lengua de alfombra.

**4.** `dino` tiranosaurio que corre: cabeza con dientes, bracitos, placas en el lomo y cola · `unicorn`
cuerno dorado en espiral, crin de cuatro colores al viento y nubes de aletas · `toilet` taza deportiva:
tapa de alerón, cisterna de motor, rollo de papel que ondea y desatascador de palanca · `icecream`
carrito con toldo a rayas, cucurucho de tres bolas, sirope que gotea y guinda · `rocket` cohete tumbado:
morro rojo, ojo de buey, cuatro aletas, propulsores laterales y llama · `penguin` en trineo: esquís
delante, bufanda al viento, gorro y aletas de alas.

**5.** `dragon` alas de murciélago abiertas, cuernos, cresta, humo en la nariz y cola con punta ·
`kraken` cabeza enorme, seis tentáculos que rodean las ruedas, ventosas y ancla · `ufo` platillo con
cúpula y marciano al volante, luces en el borde y rayo hacia el suelo · `volcano` montaña con ríos de
lava que bajan hasta las aletas, humo y piedras · `king` carroza: corona de techo, manto rojo con
armiño, joyas, cetro de escape · `phoenix` cabeza de águila, alas de llama en tres capas y cola larga.

**6.** `moon` luna creciente con cráteres, astronauta sentado, bandera y estrellas alrededor · `glitch`
coche partido en franjas desplazadas de colores imposibles, con píxeles sueltos · `goldthrone` el
váter de oro: respaldo de trono, rubíes, alfombra roja y ángeles de escobilla · `nyx` deportivo negro
bajo y afilado con cara de gata, ojos amarillos, orejas de toma de aire, garras y neón morado · `galaxy`
cuerpo de noche con espiral, anillos inclinados y planetas en órbita · `blackhole` esfera negra
que lo curva todo: disco encendido e inclinado, y trozos de coche cayendo hacia dentro.

## 5. Cómo se da por bueno

Una hoja con los 36, en tres cuartos y por detrás, al lado de la de antes. De cada coche: se reconoce a
120 px, se distingue de los demás en negro sobre blanco, no hay piezas que parpadeen por estar en el
mismo plano, nada flota sin querer (salvo la rareza 6) y con los seis acabados sigue teniendo cara.

## 6. Muestra aprobada (25-12): lo que vale para los otros 27

Los 9 de muestra (woody, sneaker, duck, burger, shark, melon, rocket, dragon, nyx) son el nivel. Se copian de ahí: el
bulto redondo como cuerpo, las cejas, las ruedas grandes detrás y el dibujo del tapacubos.

- Falta en el kit: ayudantes de boca, parachoques y escape. Hacerlos lo primero, que se repiten 27 veces.
- La boca, siempre clara y más grande de lo que parece necesario; se ve a 120 px.
- Corona, cola y ruedas propias en todos: se acaba `P.legacy`. Las ruedas `through` sólo si la carrocería tapa el eje.
- Ligero: conserva el color de los tapacubos (con ruedas todas negras queda soso).
- Retoques: `nyx` cambia la cúpula de bulto por una cabina baja y afilada y la cola en curva de tres tramos; `burger` ondula la lechuga;
  `sneaker` sonríe.
- **Las ruedas tienen que girar** en la pista y en la carrera (hoy no las mueve nadie).
