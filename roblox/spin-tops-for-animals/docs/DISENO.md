# Diseño de Spin Tops For Animals

Cómo funciona el juego por dentro y con qué números. Todo sale del código a 24 de diciembre de
2026: si algo no cuadra, **manda el código** (`src/shared/Config.luau` y los catálogos de al lado).

Los números grandes van como en el juego: K = mil, M = millón, B = mil millones, T = billón.
Los animales no sufren ni desaparecen: **se marean** y se vienen a tu corral.

## 1. El bucle

```
apuntas y sueltas en lo VERDE  →  la peonza marea animales  →  viven en tu corral y dan dinero
        ↑                                                                    ↓
animales más raros  ←  zona nueva  ←  rompes el muro  ←  mejoras la peonza  ←┘
```

| Cada… | Pasa esto | Para qué |
| --- | --- | --- |
| unos 7 segundos | Una tirada | Puntería y sorpresa: ¿qué habrá caído? |
| 5–20 segundos | Algo que comprar | «Una más y lo dejo» |
| 5 minutos | Cambia el cielo y los animales mutan | Motivo para quedarse un rato |
| 10 minutos | Nyx, a la vez en todos los servidores | Jugar juntos |
| 25 minutos, más o menos | Renacer | Empezar más fuerte y ver zonas nuevas |
| día | Premio diario, dinero de mientras no estabas | Volver mañana |

## 2. Los primeros 5 minutos

Al entrar manda un solo botón, **LANZA**. Alrededor hay lo justo: tu dinero, la zona con su muro, la
mejora de Fuerza y la tienda. Una mano señala una cosa cada vez y desaparece en cuanto la haces.

| Momento | Qué pasa |
| --- | --- |
| 0:00 | Primer lanzamiento. En los 4 primeros el imán alcanza muchísimo: siempre cae alguien |
| 0:08 | Primera mejora. Aparecen Giro, Imán, las misiones y el cielo |
| antes de 1:00 | Tercera mejora. Aparecen los regalos y el premio diario, y se presenta el muro |
| 1:00–1:15 | Cae el primer muro: 🌲 Bosque |
| 3:25–3:55 | Tercera zona. Asoma *Renacer*, como meta a la vista |

Son tiempos de **robots que lanzan sin parar**: una persona irá más despacio. La partida simulada de
alguien nuevo exige la primera mejora antes de 25 s, la tercera antes de 60 s y la segunda zona
antes de 4 minutos; si un cambio lo empeora, la prueba falla.

Lo demás aparece cuando ya sirve para algo: ampliar el corral con 5 animales, las peonzas al poder
pagar una (o las dos cosas, al llegar al Bosque), el álbum con 3 especies, *Renacer* en la tercera zona
y las ventajas con 8 gemas.

## 3. La tirada

- **El medidor** va y viene; tarda 0,85 s en llenarse. Soltar en verde (80–94 %) da **×1,25** de
  fuerza. Pasarse da ×1 y quedarse corto, entre ×0,6 y ×1,05: fallar nunca te deja sin nada.
- **El giro es la gasolina.** Cada golpe gasta 1 y avanzar gasta un poco. Cuando se acaba, la peonza
  cae.
- **El imán** la desvía hacia los animales cercanos que puede vencer. También puedes tocar un animal,
  o el muro, para ir directa.
- **Combo:** cada animal mareado en la misma tirada paga un 10 % más que el anterior, hasta ×3.
- **Críticos:** 5 % de los golpes, ×2,5.
- **Al final de la zona** golpea el muro con el giro que le quede. Si lo rompe, sigue en la zona
  siguiente sin parar.
- **Lanzamiento automático**, gratis, a partir de 12 lanzamientos. Lanza al 70 %, así que nunca clava el
  verde: hacerlo tú rinde más.

## 4. La economía

### Las cuatro mejoras (con dinero)

| Mejora | Empieza en | Cada nivel | Primeros precios | Máximo |
| --- | --- | --- | --- | --- |
| Fuerza | 6 | ×1,1 | 14 · 37 · 72 · 121 | 400 |
| Giro | 8 | +1 | 60 · 220 · 526 · 1,05K | 52 |
| Imán | 15 | +2 | 45 · 184 · 491 · 1,1K | 24 |
| Corral | 8 huecos | +1 | 400 · 2,08K · 8,11K · 28,1K | 12 |

Fórmula: `cost × (1 + nivel)^costPower × costGrowth^nivel`. Los primeros niveles son casi gratis y
luego cada zona cuesta un esfuerzo parecido.

### Lo que vale un animal

Dinero por segundo = **zona × rareza × tamaño × mutación**. La vida se calcula igual.

| Rareza | Dinero | Vida | Sale | | Tamaño | Dinero | Vida | Sale |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Común | ×1 | ×1 | 60 % | | Normal | ×1 | ×1 | 88 % |
| Raro | ×3 | ×2,1 | 27 % | | Grande | ×2 | ×1,5 | 9 % |
| Épico | ×9 | ×4,6 | 10 % | | Enorme | ×5 | ×3 | 2,5 % |
| Legendario | ×30 | ×11 | 3 % | | TITÁN | ×15 | ×7 | 0,5 % |
| Secreto | ×150 | ×40 | 0,2 % | | | | | |

Si en una zona no queda ningún animal épico o mejor, su suerte se multiplica por 4: siempre hay algo
apetecible a la vista. Las mutaciones están en [el cielo](#7-el-cielo).

- **Al marearlo** paga al momento 4 segundos de lo que da, por el combo.
- **Si no cabe** en el corral, se vende el más flojo por 6 segundos de lo que da. No se pierde nada.
- Hay 12 animales por zona y 2 más por cada persona extra, hasta 20. Vuelven a salir en 5–11 s.

### Lo que multiplica para siempre

| Fuente | Efecto |
| --- | --- |
| Renacer | +50 % de dinero, +30 % de fuerza, 25 gemas y 1 hueco (hasta 10) cada vez |
| Álbum | +2 % por especie y +0,5 % por cada tamaño o mutación. 1.512 combinaciones |
| Gemas | +10 % de dinero, +10 % de fuerza, +20 % por animal mareado o +1 h y +5 % sin estar |
| Amigos en el servidor | +15 % por cada uno, hasta 5 |

**Renacer** pide abrir la zona 4 y tener 2M la primera vez; después, una zona más y cinco veces más
dinero (cuando ya no quedan zonas, 2,2 veces más). Conservas las peonzas, las gemas, el álbum y tus 3
mejores animales. Hay 60 niveles.

**Mientras no estás** el corral sigue dando el 50 %, hasta 8 horas.

### El ritmo, medido con robots

Cuatro robots durante 150 minutos, sin Nyx, misiones, regalos ni gemas. Dos **activos** (conducen
hacia donde miraría el piloto, cogen las recargas que pillan de camino, embisten bien la mitad de las
veces y lanzan perfecto la mitad) y dos **automáticos** (no tocan nada):

| | activo | auto |
| --- | --- | --- |
| Zona 4 | 5:48–6:04 | 8:54–9:07 |
| Zona 5 | 9:06–9:56 | 15:31–15:35 |
| Primer renacer | 24:14–26:37 | 40:42–41:44 |
| Renaceres en 150 min | 8 | 7 |
| Tirada media (máxima) | 6,7–6,9 s (15,8 s) | 7,1 s (15,7 s) |
| La espera más larga entre compras, 1.ª hora | 2:34–3:26 | 4:22–4:56 |

Sin renacer nunca (`lune run tests/balance 240 Rebirth.cost=1e18`), un activo llega a la zona 12 hacia
el minuto 121–123 y ninguna mejora de Imán, Giro o Corral se agota antes del minuto 106: siempre quedan
al menos tres vivas hasta la última zona.

Se repite con `lune run tests/balance 150`. Sirve para comparar cambios, no para adivinar lo que hará
la gente: los robots ni se aburren ni se distraen.

## 5. Las zonas

La vida de los animales crece ×4 por zona, su dinero ×3,2 y la vida del muro ×5,5. Por eso no basta con
subir Fuerza: hace falta una peonza nueva o renacer.

| | Zona | Común · Raro · Épico · Legendario | Secreto | Dinero/s | Muro |
| --- | --- | --- | --- | --- | --- |
| 1 | 🌼 Pradera | Pollito · Conejito · Cerdito · Vaca | | 1 | 1,2K |
| 2 | 🌲 Bosque | Ardilla · Zorro · Mapache · Oso | Vaca Disco | 3,2 | 6,6K |
| 3 | 🏖️ Playa | Cangrejo · Gaviota · Tortuga · Flamenco | | 10,2 | 36,3K |
| 4 | 🌵 Desierto | Geco · Fénec · Camello · Escorpión | Gato Taco | 32,8 | 200K |
| 5 | 🌴 Jungla | Rana · Loro · Mono · Tigre | | 104 | 1,1M |
| 6 | 🦁 Sabana | Suricata · Cebra · Jirafa · León | Pato Plátano | 335 | 6,04M |
| 7 | ❄️ Tierra Helada | Pingüino · Foca · Oso Polar · Mamut | | 1,07K | 33,2M |
| 8 | 🐊 Pantano | Pato · Castor · Cocodrilo · Capibara | Rey Capibara | 3,44K | 183M |
| 9 | 🍭 Reino Caramelo | Osito de Goma · Oveja de Algodón · Gato Dónut · Alce de Choco | | 11K | 1B |
| 10 | 🌋 Volcán | Babosa de Magma · Zorro de Fuego · Tortuga de Lava · Dragoncito | Robo Rex | 35,2K | 5,53B |
| 11 | 🚀 Espacio | Bicho Alien · Conejo Lunar · Perro Astronauta · Ballena Espacial | | 113K | 30,4B |
| 12 | 🌌 El Vacío | Gato Sombra · Ganso Glitch · Ajolote del Vacío · Unicornio Cósmico | Gato Galaxia | 360K | 167B |

*Dinero/s* es el de un animal común, normal y sin mutación. Los secretos salen también, con muy poca
suerte, en la zona anterior a la suya. **Cada persona tiene sus propios muros**; los animales, en
cambio, son de todos.

## 6. Las peonzas

Cada una cambia cómo se juega, no sólo el número.

| | Peonza | Fuerza | Precio | Zona | Qué la hace distinta |
| --- | --- | --- | --- | --- | --- |
| 🪵 | de Madera | ×1 | gratis | 1 | La clásica |
| 🎈 | Saltarina | ×1,6 | 350 | 1 | Golpear gasta un 30 % menos de giro |
| ⚙️ | Sierra | ×2,6 | 4,5K | 2 | 45 % de golpear dos veces |
| 🔨 | Martillo | ×4,4 | 42K | 3 | +18 % de críticos, y pegan ×5 |
| 🧲 | Imán | ×7,4 | 360K | 4 | +70 % de alcance |
| 🪛 | Taladro | ×12,5 | 3,1M | 5 | ×3 contra los muros |
| ☄️ | Cometa | ×21 | 26M | 6 | Más rápida, y su primer golpe pega ×2,5 |
| 🌩️ | Tormenta | ×36 | 230M | 7 | Al marear a uno, electrocuta a 2 más |
| 👯 | Gemela | ×61 | 2B | 8 | Todos los golpes son dobles |
| 🕳️ | Agujero Negro | ×104 | 18B | 9 | Golpea a los de alrededor |
| 🐦‍🔥 | Fénix | ×177 | 160B | 10 | Revive una vez con medio giro |
| 🌠 | Estrella | ×300 | 1,5T | 11 | Cadenas y críticos ×4 |
| 🖤 | La Negra | ×90 | ganar 7 veces a Nyx | — | Salpica, atrae y da más críticos |
| 👑 | Real | ×3 | Pack Inicial | — | +10 % de dinero |

## 7. El cielo

Cada 5 minutos toca un tiempo distinto, que dura 2 min 40 s. Sale del reloj, así que **es el mismo en
todos los servidores**: se puede anunciar y quedar con amigos. No se puede comprar.

| Cielo | Mutación | Dinero | Vida | Cada cuánto toca |
| --- | --- | --- | --- | --- |
| 🌟 Hora Dorada | de Oro | ×3 | ×1,4 | 26 % |
| ❄️ Ventisca | de Hielo | ×4 | ×1,6 | 24 % |
| ⚡ Tormenta | de Rayos | ×5 | ×1,8 | 20 % |
| 🍬 Lluvia de Azúcar | de Caramelo | ×6 | ×1,9 | 15 % |
| 🌈 Arcoíris | Arcoíris | ×8 | ×2,2 | 10 % |
| 🌑 Eclipse | de Sombra | ×10 | ×2,5 | 5 % |

Mientras dura, entre un 18 y un 30 % de los animales que salen ya vienen mutados, y cada 6 segundos muta
uno en cada zona donde haya alguien. Con el cielo despejado sólo hay un 2 % de Oro.

## 8. Nyx

| | |
| --- | --- |
| Cuándo | A los :05, :15, :25, :35, :45 y :55 de cada hora, en todos los servidores |
| Dura | 80 segundos; 30 antes sale el aviso |
| Vida | 12 + 50 por cada persona que pelea a la vez (salir y volver a entrar no la sube) |
| Cómo se le gana | **Cambiando de intensidad.** Cada 11 s lee la que más usa el servidor (suave, media o fuerte) y se blinda: contra esa entra el 35 % del daño; contra las otras, el 180 % |
| Si te caes | Tienes 4 s para que otra peonza te toque y te levante con medio giro. Si no, vuelves a lanzar |
| Al 50 % de vida | Se enfurece y persigue más deprisa |
| Si ganáis | 8 minutos de tus ingresos y 12 gemas |
| Si perdéis | 3 minutos y 4 gemas: intentarlo siempre compensa |
| Quien más ayuda | 3 gemas extra. Rescatar cuenta como ayudar |

**Tu fuerza no cuenta, ni nada que hayas comprado.** Alguien que lleva dos minutos ayuda igual que quien
lleva dos meses.

## 9. Dinero de verdad, sin trampas

| Se vende | Robux | Da |
| --- | --- | --- |
| **Pack Inicial** (una vez) | 49 | Peonza Real, 40 gemas, 15 min de ingresos y 20 min de dinero x2 |
| x2 Dinero · x2 Fuerza | 249 · 299 | Para siempre |
| Giro Rápido | 149 | Las tiradas van un 60 % más rápido |
| +6 Huecos de Corral | 129 | Para siempre |
| VIP | 199 | +20 % de dinero y el nombre dorado |
| Fiesta en el Server | 99 | Dinero x2 **para todo el servidor**, 15 min |
| x2 Fuerza 15 min | 39 | |
| Propina · Hucha · Cofre | 25 · 89 · 249 | 30, 150 o 600 minutos de tus ingresos |
| 60 o 300 gemas | 49 · 199 | |

**Las reglas:** nada aleatorio, nada que moleste a otra persona, ninguna cuenta atrás falsa, y ninguna
ventaja contra Nyx. La compra más visible, la Fiesta, es un regalo para los demás.

Los premios en «minutos de tus ingresos» valen lo mismo el primer día que el trigésimo: no hay que subir
los precios según se avanza.

## 10. Qué se mide

Todo llega solo a Creator Hub → *Analytics*, menos en Studio, donde no se apunta nada.

- **Embudo de bienvenida**, 9 pasos: `Launch` → `Knock` → `Upgrade` → `Upgrade3` → `Wall` → `Top` →
  `Zone2` → `Quest` → `Done`. `Quest` no se envía nunca suelto: se salta de `Zone2` a `Done`.
- **Economía:** de dónde sale y en qué se va el dinero y las gemas, agrupado cada minuto.
- **Sucesos sueltos:** `Zone_n`, `Top_…`, `Rebirth`, `Quest_…`, `Daily`, `Code_…`, `Tip_…`, `Pass_…`,
  `Buy_…`, `Invite_opened`, `Joined_by_invite`, `Ad_done` y `Ad_fail`. Son unos 60 nombres y Roblox
  admite 100: queda sitio para unos pocos más.

Qué mirar y qué cambiar según lo que salga: [INVESTIGACION.md](../../docs/INVESTIGACION.md#8-los-primeros-7-días).

## 11. Seguridad en 5 puntos

1. **El servidor calcula la tirada entera.** El móvil sólo dice con qué potencia sueltas y a qué
   apuntas; el resultado vuelve hecho y se representa.
2. **Una sola lista de mensajes** (`Remotes.luau`), cada uno con su tipo, su rango y su ritmo máximo. Lo
   que no encaja se tira sin responder.
3. **El dinero sólo se mueve por un sitio** (`Kit/Wallet`), y los precios se calculan siempre en el
   servidor.
4. **Tu partida sólo está abierta en un servidor a la vez.** Si no se puede leer, se avisa y se sale:
   nunca se juega con una partida vacía que luego pise la buena.
5. **Cada compra se entrega una vez y se confirma a Roblox cuando ya está guardada.** Ni cobros sin
   premio, ni premios repetidos.

Hay una partida simulada que envía basura e inunda todos los mensajes, y otras con dos servidores a la
vez, con el guardado fallando a ratos y con recibos repetidos.

## 12. Rendimiento y red

- **Los animales no viajan por la red.** Cada pantalla calcula dónde están con una semilla y el reloj.
- Una tirada ocupa 15 bytes por suceso y se envía de golpe; el resto del estado se agrupa a 10 veces por
  segundo como mucho.
- El mapa son piezas quietas, y los animales se mueven todos juntos en una sola orden.
- Sólo se dibujan los animales cercanos, y 8 por cada corral ajeno. Los efectos se reciclan.
- Quien prefiere menos movimiento lo tiene: se respeta el ajuste de Roblox y hay *Menos efectos* dentro
  del juego.

Falta medirlo en un móvil modesto de verdad: el simulador no dice nada de los fotogramas por segundo.

## 13. Límites conocidos

| Límite | Consecuencia |
| --- | --- |
| Sin probar en Studio ni en dispositivos | Puede haber detalles de aspecto, de sonido o de velocidad por corregir |
| 8 personas por servidor | Es el número de parcelas (`Config.World.plots`); subirlo exige rehacer el mapa |
| La potencia del lanzamiento la dice el móvil | Alguien con trampas puede clavar siempre el verde: como mucho, un 25 % más de fuerza para sí, y no afecta a nadie |
| Los animales son de todos | Si dos personas atacan al mismo, se lo queda quien da el último golpe |
| Los *x2* no cuentan en premios por minutos | «30 minutos de tus ingresos», el premio diario o el de Nyx se calculan sin pases ni potenciadores |
| La Peonza Real sólo se compra | Se supera gratis en la zona 3 con el Martillo |
| El anuncio con premio no tiene botón | El servidor ya sabe darlo; falta ponerlo cuando el juego llegue a 2.000 visitantes al mes |
| Sólo hay marcas de *más dinero* y *más renaceres* | Se actualizan cada 2 minutos y enseñan a 10 personas |
