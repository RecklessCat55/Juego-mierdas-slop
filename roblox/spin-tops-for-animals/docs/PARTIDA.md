# La tirada, versión 2: contrato

Sale de la primera prueba real del juego. Quien jugaba dijo cuatro cosas: siempre suena
lo mismo, es aburrido porque sólo se sube fuerza, los golpes no encajan con lo que se ve,
y las letras parecen un PNG pegado. Este documento manda sobre `DISENO.md` donde choquen.

**Regla de oro:** en cada tirada el jugador decide algo al menos dos veces, y todo lo que
se ve tocar, toca (y al revés).

## 1. Tirada en vivo

Antes el servidor calculaba la tirada entera al lanzar. Ahora se calcula sobre la marcha, a pasos
fijos, y **la conduce quien juega** (sección 3).

```lua
-- shared/Util/RunSim.luau (pura; sigue recibiendo reloj y azar)
export type World = {
	inZone: (zone: number) -> { Types.Animal },   -- vivos, orden estable por id
	get: (id: number) -> Types.Animal?,
	--- aplica daño YA; devuelve la vida que queda (0 = vencido y retirado)
	hurt: (id: number, amount: number) -> number,
	--- ¿puede coger este jugador esa recarga? (la marca como cogida)
	take: (key: number) -> boolean,
}
RunSim.begin(input): State                -- input: el de ahora con `world` en vez de `animals`
RunSim.step(state, untilT)                -- añade tramos enteros a state.events hasta pasar de untilT
RunSim.steer(state, tick, wheel: number?) -- volante −1…1 desde ese paso; nil = piloto automático
RunSim.dash(state, x, z): boolean         -- pide embestida; se aplica al empezar el siguiente tramo
RunSim.drain(state): { RunEvent }         -- sucesos nuevos desde la última vez
RunSim.run(input, pilot?): Result         -- para bots y pruebas: begin + step hasta el final
```

- Pasos fijos de 1/20 s y azar con semilla (`Kit.Rng`), que viaja en `Run`: con el mismo mundo y el
  mismo volante, servidor y cliente calculan lo mismo.
- **La peonza propia la calcula el cliente al momento**, con este mismo módulo y un `World` suyo
  (la vida que le llega del servidor menos sus golpes sin confirmar). Girar se nota en el acto.
- El servidor calcula cada tirada con `Config.Run.lag` (0,25 s) de retraso, metiendo cada volante en
  su paso; lo que llega tarde entra en el siguiente. **Sólo él** quita vida, vence y paga.
- `Run` (a todos): igual que ahora, más la semilla. **`RunMore`** (a todos, un solo envío por paso con
  todas las tiradas): `{ { userId, buffer }, … }`. Nunca más de 10 por segundo. Las peonzas de los
  demás se dibujan con eso.
- La propia usa `RunMore` para corregirse: menos de 1 stud, nada; hasta 10, se funde en 0,3 s; más,
  salta. Un golpe ya enseñado no se repite al confirmarse; si no se confirma en 1 s, el animal
  recupera la vida sin efectos.
- Quien entra tarde no ve tiradas a medias: ignora `RunMore` de quien no conoce.
- El daño se aplica en el momento (dos jugadores pueden compartir animal). El premio se paga
  cuando la peonza **se ve** llegar (`Due`, como ahora). Irse a mitad: se termina la tirada de
  golpe sin embestidas y se paga todo.

## 2. Contacto de verdad (hitboxes)

`shared/Util/Contact.luau`, puro. Lo usan servidor y cliente: **un solo sitio con los radios**.

- `Contact.animalRadius(species, size)`: medio ancho real del dibujo en planta. Una prueba
  recorre las 54 especies y compara con las piezas de `AnimalArt` (error ≤ 10 %).
- `Contact.topRadius(topId, scale)`: ídem con `TopArt` y la escala con la que se pinta.
- `Contact.sweep(x0, z0, x1, z1, cx, cz, r)`: primer punto de contacto de un círculo que se
  mueve en línea recta, o nil.

### Rollo rugby: siempre hacia delante

Pedido por quien lo probó: con el imán alto la peonza iba en línea recta de un animal a otro,
también hacia atrás y de lado, y quedaba raro. Ahora **la peonza sólo avanza**:

1. **Nunca retrocede ni va de lado.** `z` no baja jamás y el rumbo está siempre a ±45° de
   «adelante». Lo que queda detrás o al lado, se perdió: ya lo cogerás en la próxima.
2. **El imán curva, no teletransporta.** La peonza tiene rumbo y gira poco a poco (tope de giro
   por stud). El imán da alcance por delante, y algo más de giro, dentro de un cono de ±45°. Con
   imán 63 se ve una curva suave que enlaza animales, no un zigzag de rectas.
3. **Placaje.** El golpe ocurre cuando los bordes se tocan, **nunca en el centro**. Cada golpe
   **empuja al animal hacia delante** en el rumbo de la peonza (más si es pequeño, menos si es
   grande), la peonza lo sigue y vuelve a tocarlo: una melé que avanza hasta que cae. El ritmo es
   el `pace()` de siempre; el avance por golpe, entre 1,5 y 6 studs.
4. El empuje es estado compartido y sale de los sucesos (`Herding.push`, la misma función en
   servidor y cliente): todos ven al animal donde está de verdad. Si sobrevive, vuelve andando a
   su sitio en ~3 s. Contra un muro, una valla u otro animal ya no avanza: queda aplastado y
   recibe +25 %.
5. **Carambola:** si la peonza, o el animal que empuja, toca a otro, también le pega. Por eso
   las manadas valen tanto.
6. Al caer uno, la peonza sale desviada hasta ±35° hacia delante, buscando al siguiente.
7. Vallas laterales: rebota hacia dentro sin perder avance. Muro del final: la única excepción;
   carga como un carnero, con un retroceso de 2,5 studs como mucho.
8. La peonza nunca se mete dentro de un animal, un muro, una valla ni un champiñón.
9. Prueba obligatoria, en 500 tiradas al azar: `z` nunca baja (salvo la regla 7), el rumbo nunca
   pasa de ±45°, ningún suceso deja a la peonza solapada más de 0,3 studs con nada vivo y todo
   golpe ocurre a `radio + radio ± 0,3`. Lo mismo con imán 15 y con el máximo.

El estadio de Nyx no cambia: es un cuenco y ahí se gira en redondo.

## 3. Tú conduces

Pedido por quien lo probó: «quiero que sea más interactivo». Ya no se lanza y se mira: **se conduce
un placaje**, siempre hacia delante.

- **Volante.** Móvil: arrastrar el pulgar en cualquier parte del campo. Teclado: A/D o flechas. Ratón:
  la peonza busca el lado del puntero mientras se mantiene pulsado. Mando: palanca izquierda.
  El volante pide un rumbo dentro de los ±45°, y gira deprisa (unos 200°/s): se esquiva y se apunta.
- Remoto `Steer(paso, volante)`: enteros, volante de −16 a 16, sólo al cambiar y 10/s como mucho.
- **El imán ayuda, no conduce.** Con las manos puestas sólo curva los últimos studs hacia el animal que
  ya ibas a rozar (más cuanto más imán). Sin tocar nada, conduce el piloto automático.
- **El automático también se puede coger.** En cuanto se toca, manda la persona; tras 1,2 s sin tocar,
  vuelve el piloto. Se ve quién conduce por un volante pequeño junto a la peonza.
- **Embestida** (`Dash(x, z)`, botón, Espacio o A): recta, 2,2× de velocidad, hasta 60 studs, hacia
  delante: si se apunta detrás o al lado, sale por el borde del cono. Atraviesa, y a cada animal que
  cruza le da un golpazo (×2, sin gastar giro). La frenan los Huge/Titan, los caparazones y el muro
  (contra el muro, ×3). Cargas: 2 al salir, +1 cada 4 de combo, máximo 3. Números finitos dentro del
  campo, 5/s; se ignora sin tirada, sin cargas o con otra pedida.
- **¡PLACAJE!** Embestir justo antes de tocar (0,25 s) pega ×3 y devuelve la carga. Es la habilidad que
  se aprende, y la que hace ruido.
- **Empujar con cabeza.** Como el animal va delante, girando se le lleva contra una valla, el muro u
  otro animal (+25 % y carambola). No hay que machacar ningún botón: pulsar mucho no da nada.
- **Que haya qué esquivar:** por zona y turno, 2 charcos de barro (frena a la mitad) y 1 rampa (salta 1 s
  por encima de todo y aplasta al caer, 14 studs). Van con las recargas, en `Pickups.luau`.

## 4. Animales con carácter

`shared/Traits.luau`: tabla especie → rasgo. Como mucho uno, y cada zona tiene al menos dos.

| Rasgo | Quién | Qué hace |
|---|---|---|
| `dodge` | conejo, zorro, ardilla, mono, suricata, gatos… | Esquiva de un salto el primer golpe normal (`Miss`). La embestida no se esquiva. |
| `shell` | tortuga, escorpión, cocodrilo, robot… | Los 3 primeros golpes hacen el 35 %. Un golpazo parte el caparazón de una vez y hace ×3. |
| `bouncy` | rana, gominola, gelatinas, capibara… | Lanza la peonza hacia delante, el triple de rápido, y le devuelve 1 de giro. |
| `boom` | babosa de magma, dragón, donut… | Al caer explota: 2,5× la fuerza en 20 studs. |
| `heavy` | vaca, oso, mamut, ballena… | Al caer rueda 45 studs en la dirección del golpe y arrolla: 2× la fuerza. |

## 5. Cosas en el campo

`shared/Util/Pickups.luau`, puro y sin red: con (zona, turno de 25 s, índice) servidor y
cliente calculan lo mismo. Cada jugador tiene las suyas; el servidor apunta las cogidas.

- **3 recargas por zona y turno**, separadas de los bordes. Clases:
  `battery` (+30 % del giro máximo), `giant` (5 s: radio ×1,8 y daño ×1,8), `bomb`
  (4× la fuerza en 24 studs), `coins` (15 s de ingresos), `clones` (6 s: +1 golpe por golpe).
- **2 champiñones por zona**, fijos: la lanzan hacia delante con fuerza, devuelven 0,5 de giro (máximo 6 por
  tirada) y el golpe siguiente hace ×1,5.
- El piloto automático no las busca ni esquiva el barro. Quien conduce, sí: de ahí la ventaja.

## 6. Sucesos

Los números 1…10 no cambian. `Move` es también cada punto de una curva. Nuevos:

| Nº | Nombre | id | value |
|---|---|---|---|
| 11 | Miss | animal | 0 |
| 12 | Crack (se parte el caparazón) | animal | 0 |
| 13 | Bumper | índice de champiñón | 0 |
| 14 | Pickup | clave de la recarga | número de clase |
| 15 | Dash (sale la embestida) | cargas que quedan | ángulo |
| 16 | Smash (golpazo) | animal | daño |
| 17 | Boom | animal u 0 si es bomba | radio |
| 18 | Roll (rueda un `heavy`) | animal | ángulo |
| 19 | Charge (carga nueva) | cargas | 0 |
| 20 | Tackle (¡placaje!) | animal | daño |
| 21 | Mud (entra o sale del barro) | 0 | 1 / 0 |
| 22 | Jump (salta la rampa; el aplastón sale como `Boom`) | 0 | segundos |

El daño de explosiones y rodadas sale como `Zap` normales detrás del suceso.

## 7. Equilibrio

Los bots de `tests/balance.luau` ganan dos perfiles: `auto` (piloto automático, nunca toca nada) y
`activo` (conduce hacia el grupo mejor, coge lo que pilla de camino, embiste bien la mitad de
las veces y falla como una persona). Objetivos:

- `activo` conserva los tiempos de hoy: primer renacer alrededor de 25 min.
- `auto` va entre 1,5 y 2 veces más lento. Nunca se queda atascado.
- Una tirada normal dura entre 6 y 10 s. Máximo absoluto, 25 s.
- El servidor calcula 8 tiradas a la vez en menos de 1 ms por paso (medirlo con lune).

## 8. Cómo se siente (cliente)

- Golpe: en el **punto de contacto**, no encima de la cabeza. Chispas en la dirección de
  salida, el animal se aplasta y retrocede hasta 1 stud **sólo a la vista**, y vuelve.
- Micropausa del propio trompo: 0,04 s en crítico, 0,07 s en golpazo. Sólo visual; el reloj de
  sucesos se recupera antes del siguiente.
- Durante la tirada el botón grande pasa a ser **EMBESTIR**, con sus cargas dibujadas. También
  vale **tocar el campo**: va hacia ahí. Botón, Espacio o gatillo del mando: a lo mejor que
  haya delante (recarga > grupo de animales > animal con caparazón > recto).
- Al pedirla hay respuesta en el mismo fotograma (aura, sonido de carga, anillo en el destino)
  porque el servidor tarda unos 0,3 s.
- Los rasgos se reconocen sin leer: conejo que salta, caparazón que brilla y se parte en
  trozos, mecha encendida en los que explotan.

### Letras: `kit/client/Pop.luau`

```lua
Pop.word(text, style, { at: UDim2?, size: number?, quiet: boolean? })   -- en pantalla
Pop.world(position, text, style, size?)                                 -- cartel de cómic en el mundo
Pop.combo(count, best)                                                  -- contador vivo; Pop.comboEnd(total)
```

Estilos: `perfect`, `good`, `weak`, `smash`, `crack`, `dodge`, `boing`, `boom`, `strike`,
`giant`, `reward`, `combo1`…`combo5` (por tramos: 2, 4, 7, 11, 16).

- Letra a letra, cada una con su entrada, giro y altura. Relieve de verdad (2 o 3 capas
  desplazadas), borde grueso, degradado y un brillo que la recorre.
- Nada aparece y se desvanece sin más: entra con golpe, vive (respira, tiembla según el tramo)
  y sale con intención (estalla, cae o vuela hacia el dinero).
- El combo **no es un cartel**: es un contador que crece, se inclina, cambia de color y prende
  fuego con los tramos; al acabar la tirada hace recuento y vuela al dinero.
- `quiet` (automático): mismo estilo, la mitad de tamaño y sin tapar el centro.
- Todo reutilizado (sin crear objetos por golpe) y respetando `Fx.isCalm()`.

### Sonido: `kit/client/Sfx.luau`

```lua
Def.variants: { Def }?     -- elige una al azar y nunca repite la anterior
Def.layers: { Def }?       -- suenan a la vez (cada una con su retraso opcional)
Sfx.voice(name, pitch?, volume?)   -- igual que play, pero corta a la voz anterior del mismo grupo
```

`src/client/Sounds.luau` (sólo datos) tiene todas las definiciones del juego y
`src/shared/Voices.luau` da a cada especie su familia de voz y su tono.

- Golpe normal: 6 variantes como mínimo; el tono sube por la escala con la racha.
- Golpe según lo que se toca: carne, caparazón, gelatina, muro, champiñón, metal.
- **Cada familia de animales tiene su voz** al recibir (1 de cada 3 golpes) y al caer
  (siempre): pío, chillido, maullido, ladrido, mugido, gruñido, croar, trompeta, robot,
  burbuja, espectro… Los grandes suenan más graves.
- `oof.ogg` deja de ser el sonido de caída. Mientras el audio propio no esté subido suena la
  reserva, así que la reserva también tiene que variar: combina los archivos del cliente por
  capas, tonos y efectos.

## 9. Rondas: cartas y jefe

La embestida da algo que hacer *dentro* de la tirada. Las rondas hacen que **ninguna tirada
sea igual a la anterior**, aunque la fuerza no haya cambiado.

- Una **ronda** son 5 tiradas (~1 min). Tras las tiradas 1 a 4 se eligen **1 de 3 cartas**; sus
  efectos se acumulan hasta el final de la ronda. La 5.ª es contra el **jefe**. Luego, cofre y
  a empezar otra con la mano vacía.
- Repetir carta la sube de nivel (máximo 3). Siempre sale al menos una carta que ya tienes o
  que combina con ella: que se note que «estoy montando algo».
- Elegir es rápido: 3 botones grandes con dibujo, nombre y una frase. Teclas 1, 2 y 3. Si no se
  elige en 6 s, o con el automático puesto (1,5 s), elige sola una al azar: **el automático
  nunca se para, pero elige peor que una persona**.
- La primera ronda de la vida enseña: cartas fijas y fáciles, jefe blando.

| Carta | Efecto por nivel |
|---|---|
| Placadora | Empuja +60 %; cada carambola pega +25 % |
| Chispas | Cada 4 golpes, un rayo a 2/3/4 animales cercanos |
| Mecha | Al caer, un animal explota (1/1,6/2,4× la fuerza, 14 studs) |
| Vampira | Cada caída devuelve 1,5/2,5/3,5 de giro |
| Gemela | Una copia más que golpea al 35 % |
| Embestida | +1 carga y las embestidas pegan +40 % |
| Gigante | Radio +20 % y daño +15 % |
| Dorada | +35 % de dinero y una recarga de monedas más |
| Rompecorazas | Ignora 1/2/3 golpes de caparazón; muros +50 % |
| Furia | +2/3/4 % de daño por golpe de la tirada (tope +100 %) |
| Séptima vida | Al caer revive con 25/35/45 % del giro |
| Imán loco | Imán +35 % y atrae las recargas |

**Jefe**: el animal legendario de la zona, enorme y con corona. Aparece al empezar la 5.ª
tirada en la zona del jugador, con vida medida para esa persona (que caiga ~70 % de las veces
jugando y ~35 % en automático). Tiene un punto débil que cambia de lado: la embestida que lo
acierta hace ×3. Lo puede golpear todo el que pase (premio para quien puso daño). Dura 45 s; si
se escapa, premio de consuelo. Cofre: gemas y un animal grande o mutado seguro.

- `shared/Boons.luau` (catálogo y función pura `Boons.apply(stats, hand) -> stats, mods`),
  `server/Systems/Rounds.luau`, `client/Controllers/Cards.luau`. La mano vive en memoria: no se
  guarda. Remotos: `Offer` (S2C), `Pick(1..3)` (C2S), `Round` (S2C).
- `RunSim` recibe `mods` en su entrada; con `mods` vacío se comporta igual que sin rondas.

## 10. Momentos de zona

Cada ~100 s, en cada zona con gente, uno al azar (nunca dos veces seguidas el mismo, ni encima
de Nyx): **estampida** (15 animales pequeños cruzan el campo durante 12 s; combos enormes) o
**fugitivo dorado** (un animal de oro que huye 15 s y sólo se le pilla embistiendo; vale 2 min de
ingresos). Se anuncian con 3 s de aviso.

## 11. Pedidos sueltos de quien lo prueba

- **Botón «TODO»** en cada mejora: gasta todo el dinero en ella de una vez y dice cuántos niveles
  compra. Nadie debe tener que pulsar cien veces.
- **Música conocida que pegue con cada juego**, del acuerdo de Monstercat con Roblox: «Crab Rave»
  en el campo, «Neon» (5410080857) contra Nyx y los jefes, «PLAY» en Toy Car Loop. Si una no carga, suena la
  siguiente de su lista.

## 12. Tirar la peonza (fase 2)

Pedido: «que tuviese más mecánicas el hecho de tirar la peonza» y «que pudieses apuntar tú». El
corral sigue siendo el farmeo AFK; aquí es donde se juega.

1. **Apuntar.** Un solo gesto: mantener y arrastrar mueve la flecha del suelo (rumbo ±45° y sitio de
   salida); la aguja de fuerza va y viene mientras tanto; al soltar, sale. Teclado: mantener E y girar
   con A/D. El remoto pasa a `Launch(fuerza, rumbo, salida)`, todo acotado también en el servidor.
2. **Racha de perfectos.** Tres seguidos: **LANZAMIENTO DE ORO** (peonza ×1,4 y +50 % de fuerza).
3. **Especial de cada peonza.** Un botón que se llena con 8 de combo:

| Peonza | Especial |
|---|---|
| wood | Remolino: 1 s golpeando todo a 10 studs |
| rubber | Superbote: salta y aplasta 16 studs |
| saw | Sierra: 2 s atravesando sin frenar |
| hammer | Martillazo: el golpe siguiente ×6, y tiembla el suelo |
| magnet | Imantar: junta delante a todos los que haya a 40 studs |
| drill | Topo: va bajo tierra y sale 30 studs después reventando caparazones |
| comet | Cometa: embestida gratis hasta el fondo, dejando fuego |
| storm | Tormenta: seis rayos a los más cercanos |
| twin | Gemelas: 5 s con dos peonzas más a los lados |
| gravity | Agujero: 2 s tragando y dañando lo que hay delante |
| phoenix | Renacer: +40 % de giro y una ola de llamas |
| star | Lluvia de estrellas: ocho, delante |
| crown | Decreto: 4 s en que todo paga ×3 |
| lanegra | Zarpazo: tres garras a lo ancho del campo |

4. **Copiloto.** Se elige una mascota del corral para que vaya montada en la peonza. Sigue ganando dinero
   en el corral. Ayuda según su rasgo: `dodge` +1 embestida, `shell` ni el barro ni los pinchos la
   frenan, `bouncy` saltos dobles, `boom` cada 5 vencidos explota uno, `heavy` empuja +40 %, sin rasgo
   +15 % de dinero. Un poco más cuanto más rara.
5. **Último tirón.** Al acabarse el giro se cierra un aro en 0,9 s: pulsar a tiempo devuelve un 30 %. Una
   vez por tirada. El automático no lo hace.

Se abren de una en una, para no marear: apuntar y girar desde la primera; embestida, a la 3.ª tirada;
último tirón, a la 6.ª; especial, con la segunda peonza; copiloto, con 5 mascotas; PvP, en el mundo 3.

**Estado (26-12).** Hechos la racha (2), los 14 especiales (3) y el último tirón (5). Apuntar (1) y el copiloto (4) siguen sin
hacer: `Launch` sólo lleva fuerza y objetivo. Lo que hace cada especial está en `Util/RunSpecials.luau` y sus números en
`Config.Special`, `Config.Gold` y `Config.Pull`; cómo se ve, en `Controllers/PowerView.luau`. En lo que difiere de arriba:

- La carga (8 vencidos) **se guarda entre tiradas**: una tirada tumba de 2 a 5 animales y con 8 seguidos casi no saldría.
- Los especiales de un solo golpe (Superbote, Topo, Tormenta, Renacer, Estrellas, Zarpazo) quitan como poco un 38 % de la
  vida, como una embestida. El ×6 del Martillazo se aplica al golpe ya con su mínimo, y el temblor golpea a 14 studs.
- El automático no usa nada; en sus lanzamientos ni se abre el aro. Un tiro del automático corta la racha.
- El tirón vale entre 0,25 y 0,9 s: antes de eso no cuenta ni se gasta.
- Teclas: especial con Q o Y del mando; tirón con el botón de embestir (o tocar, Espacio, E).
- Equilibrio (`balance 125 semillas=8`, antes → después): activo, primer renacer 22:23 → 20:44 y 53 → 51 renaceres;
  automático, igual. Parecido entre tiradas (metida): 70/66 % → 67/66 %; la meta (< 60 %) sigue sin cumplirse.

## 13. Mundos con portal (fase 4)

Pedido: «que no sea todo uniforme, que sean mundos con un portal». Hoy son doce rectángulos iguales de
120 × 130 en fila. Pasan a ser doce islas separadas, cada una con su forma, su cielo y **su regla**.

- En la plaza, un arco por mundo: encendido si está abierto, y con cuánta gente hay dentro.
- Al fondo de cada mundo, en vez de muro, un **portal sellado** (misma vida y misma lógica). Se rompe a
  placajes. Si ya está abierto, la peonza **lo cruza sin parar** y sigue en el mundo siguiente.
- La simulación no se entera: sigue con `x` y una `z` continua. Sólo `Layout.place(zona, x, z)` sabe en qué
  isla cae cada cosa; nadie más convierte coordenadas. El cliente construye sólo el mundo donde está y
  prepara el siguiente, así que además va más ligero.
- Las reglas son datos (`shared/Worlds.luau`) hechos con seis piezas: `posts` (obstáculos redondos que
  desvían), `wind` (empujón lateral), `grip` (cuánto se gira), `vents` (chorros a su hora), `belt` (suelo
  que arrastra) y `gravity` (saltos). Todo sale del reloj y la semilla: igual para todos.

| Mundo | Forma | Su regla |
|---|---|---|
| Pradera | ancha y limpia | balas de paja que se empujan |
| Bosque | camino con curvas | árboles: eslalon |
| Playa | media luna | una ola cruza cada 6 s y empuja de lado |
| Desierto | dunas | tornado que se mueve y arenas movedizas |
| Jungla | dos orillas | río con corriente y rampas de tronco |
| Sabana | enorme | estampidas a menudo |
| Tierra Helada | cuesta abajo | resbala: más deprisa y gira menos |
| Pantano | islotes | géiseres que lanzan por los aires |
| Caramelo | circuito de tarta | paredes y setas de gelatina que aceleran |
| Volcán | grieta central | la lava quema giro; caen rocas con aviso |
| Espacio | pasarelas | poca gravedad: saltos enormes, meteoritos |
| Vacío | trozos sueltos | portales dentro del campo que cambian de carril |

## 14. PvP (fase 5)

Pedido: «que pudieses dañar a otras gentes si te activas el PvP».

- **Apagado de serie.** Botón ⚔️ desde el mundo 3. Encendido, la peonza lleva aro rojo; sólo choca con quien
  también lo lleve, en el mismo mundo. No se cambia a mitad de tirada.
- **Choque de peonzas:** quien va embistiendo gana el golpe: quita giro y desvía al otro. Si embisten los
  dos, manda quien pulsó más cerca del contacto. El daño es en % de giro y las mejoras cuentan como
  mucho un ±20 %: gana quien conduce mejor, no quien lleva más horas.
- **Qué se gana:** un 25 % del botín de esa tirada de quien pierde. Nunca se pierde dinero guardado, animales
  ni gemas. Tras caer, 10 s de escudo.
- **Coliseo:** portal propio en la plaza. Hasta 8 peonzas en un cuenco, girando en redondo, con fuerzas
  igualadas y bots para rellenar. Gana la última que gira. Reutiliza el estadio de Nyx.
- Lo decide todo el servidor. Clasificación semanal de placajes.

## 15. El clima cambia la partida (fase 3)

Pedido: climatología «que sean game changers»: «se pone a nevar, el giro dura más, pero tienes menos control
de dónde va». `Util/Sky.luau` ya da el calendario y el pronóstico; hoy sólo cambia mutaciones. Ahora cada
cielo da algo bueno **y** algo que obliga a jugar distinto:

| Cielo | A favor | A cambio |
|---|---|---|
| ❄️ Nevada | el giro se gasta un 35 % menos y corre un 10 % más | gira a la mitad y sigue resbalando de lado |
| 🌧️ Lluvia (nuevo) | embestir por un charco llega el doble | el barro ocupa el doble |
| ⚡ Tormenta | caen rayos avisados 1 s antes: meterse en el círculo da 4 s de daño ×2 | el rayo deja vacío ese sitio: hay que ir a por el siguiente |
| 💨 Vendaval (nuevo) | los animales salen volando el doble de lejos | empuja de lado; cambia cada 8 s, con flechas |
| 🍬 Azúcar | vallas y suelo rebotan y aceleran | los animales van a tope: esquivan más |
| 🌈 Arcoíris | una franja cruza el campo: montarse da velocidad y embestidas | se mueve, hay que perseguirla |
| 🌟 Dorado | todo paga ×2 y los animales van lentos | dura menos |
| 🌑 Eclipse | animales un tamaño más grandes | sólo se ve lo que alumbra la peonza |

- Los números salen de `shared/Weather.luau`, en datos: `grip`, `spinCost`, `speed`, `wind`, `mud`… Son las mismas
  piezas que usarán los mundos (§13), así que se hacen aquí primero. Clima y mundo se multiplican.
- El clima de una tirada es el que había **al lanzar**: no cambia a mitad.
- Aviso 10 s antes y, al empezar, icono y una frase de cinco palabras: «¡NIEVE! Dura más, resbala más».
- Se tiene que ver y oír: nieve que cuaja en el suelo, huellas y surcos de la peonza, charcos con salpicón,
  hierba tumbada por el viento, cielo y luz propios, sonido de fondo. En móvil, menos partículas.
- El automático nota la mitad de lo malo y la mitad de lo bueno. En conjunto, los cielos no deben cambiar lo
  que se gana de media más de un ±10 %; a quien sepa aprovecharlos, hasta un +40 % mientras duran.
