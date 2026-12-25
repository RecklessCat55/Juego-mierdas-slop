# Publicar los juegos, paso a paso

Un programa sube todo por ti: el juego, los sonidos, las imágenes, la tienda y la ficha. El juego
queda **privado** (sólo entras tú) hasta que tú lo abras. Los botones van **en inglés, como salen
en la web**. Si la web ha cambiado algo, busca el nombre más parecido.

## 1. Lo que necesitas

- Una cuenta de Roblox **tuya** (no de grupo), con al menos 2 días.
- Un ordenador con [Python](https://www.python.org/downloads/) 3.9 o más nuevo, y con
  [Roblox Studio](https://create.roblox.com/) para probar.
- [Rokit](https://github.com/rojo-rbx/rokit), y con él los dos programas que montan el juego:

```
rokit add --global rojo-rbx/rojo@7.8.1
```

```
rokit add --global lune-org/lune@0.11.2
```

Todas las órdenes se ejecutan dentro de la carpeta `roblox` del proyecto. En Windows escribe
`python` donde pone `python3`.

```
cd Juego-mierdas-slop/roblox
```

## 2. Pruébalo antes

Monta el fichero del juego (para el otro, cambia el nombre las tres veces):

```
rojo build spin-tops-for-animals/default.project.json -o spin-tops-for-animals/build/spin-tops-for-animals.rbxl
```

Ábrelo en Studio y pulsa **Play**. En Studio las compras son gratis y la partida no se guarda.

- [ ] Se entiende qué hacer sin que nadie lo explique.
- [ ] Se llega a comprar la primera mejora y se abren la tienda y las misiones.
- [ ] No sale nada en rojo en la ventana **Output**.

Después ensaya la publicación. **No manda nada**: enseña lo que haría y avisa de lo que falta.

```
python3 herramientas/publicar.py todos --ensayo
```

Un aviso «Sin subir porque no están» significa que ese sonido o imagen todavía no existe. Se
puede publicar igual y repetir la orden cuando esté.

## 3. Crear la clave

La clave es como una contraseña: no la pegues en chats, correos ni ficheros.

1. Entra con tu cuenta en
   [este enlace](https://create.roblox.com/dashboard/credentials?prefill=1&scope=universe%3A*%3Awrite%2Cpublish&scope=universe.place%3A*%3Awrite&scope=asset%3A*%3Aread%2Cwrite&scope=game-pass%3A*%3Aread%2Cwrite&scope=developer-product%3A*%3Aread%2Cwrite&scope=legacy-universe%3A*%3Amanage),
   que abre el formulario con los permisos ya marcados. Si no se abre el formulario, ve a
   **API Keys** → **Create API Key**.
2. Ponle un nombre, por ejemplo `publicar-juegos`.
3. En **Access Permissions** tienen que estar estos diez permisos. Si falta alguno, añádelo con
   **Select API System** y **Select Operations**.

   | Permiso | Para |
   | --- | --- |
   | `universe:write` | crear el juego, dispositivos y servidores privados |
   | `universe:publish` | publicar el juego |
   | `universe.place:write` | nombre, descripción y jugadores por servidor |
   | `asset:read` y `asset:write` | sonidos, imágenes, icono y miniaturas |
   | `game-pass:read` y `game-pass:write` | pases |
   | `developer-product:read` y `developer-product:write` | productos |
   | `legacy-universe:manage` | textos en español y portugués |

4. **Restrict by Experience** tiene que quedar **desactivado**: el juego todavía no existe, así que
   no se puede elegir.
5. En **Security**, sin restricción de IP, y pon una fecha de caducidad corta (una o dos semanas).
6. Pulsa **Save & Generate key** y copia la clave. Sólo la necesitas durante la publicación.

## 4. Publicar

Guarda la clave sólo en la ventana que tienes abierta. Ejecuta la orden, pega la clave y pulsa
Intro (no se ve nada al pegarla).

En Mac o Linux:

```
read -rs ROBLOX_API_KEY && export ROBLOX_API_KEY
```

En Windows (PowerShell):

```
$env:ROBLOX_API_KEY = [Net.NetworkCredential]::new('', (Read-Host -AsSecureString)).Password
```

Publica el primer juego:

```
python3 herramientas/publicar.py spin-tops-for-animals
```

Y el segundo:

```
python3 herramientas/publicar.py toy-car-loop
```

| Paso | Qué hace |
| --- | --- |
| `universo` | crea el juego en tu cuenta, privado |
| `audio` | sube los sonidos y apunta sus números en el juego |
| `imagenes` | sube el icono y las miniaturas |
| `tienda` | crea los pases y productos con sus precios |
| `lugar` | monta el juego, comprueba que lleva el código correcto y lo publica |
| `ficha` | nombre, descripción en tres idiomas, jugadores, dispositivos, icono y miniaturas |
| `comprobar` | lee lo publicado y avisa si algo no coincide |

Al final salen el enlace **Jugar**, el enlace **Panel** y unas líneas **Falta:** con lo pendiente.
Roblox revisa los sonidos e imágenes, y puede tardar. Repite la orden más tarde para ver cómo van.
Sin la identidad verificada, el cupo mensual de sonidos puede ser pequeño (una página de Roblox
dice 10, y los dos juegos suman 6).

**Guarda los cambios** que deja el programa (por ejemplo, con un commit): `publicacion.json`,
`ProductIds.luau` y `SoundIds.luau` de cada juego. Ahí están los números de lo creado. Si se
pierden, el programa crearía otro juego distinto.

## 5. Si se corta o da un error

**Repite la misma orden.** Sigue por donde iba y no crea nada dos veces.

| Mensaje | Qué hacer |
| --- | --- |
| «no lo repito» | Se cortó justo al crear algo. El mensaje dice dónde mirarlo en la web y qué línea cambiar en `publicacion.json` |
| «No está claro si se ha creado» | Espera unos minutos y repite |
| 401 | La clave está mal copiada o ha caducado. Guárdala otra vez (apartado 4) |
| 403 | Falta el permiso que nombra el mensaje: añádelo a la clave y repite |
| 429 o 500 | Roblox está ocupado o fallando: espera y repite |
| «Ha quedado sin subir» | Lee el aviso de arriba. Si Roblox rechazó un fichero, hay que cambiarlo |
| «Falta el programa `rojo`» (o `lune`) | Repite el apartado 1 y abre una ventana nueva |

## 6. Lo que sólo puedes hacer tú

El programa no puede hacer nada de esto. Entra en
[Creator Dashboard](https://create.roblox.com/dashboard/creations) y abre tu juego.

**Probarlo de verdad.** Abre el enlace **Jugar** en el ordenador y en el móvil, con tu cuenta.
Mira que los botones no queden bajo el joystick ni bajo el de saltar, y que al salir y volver se
conserve la partida. Haz una compra barata (cuesta Robux de verdad) y comprueba que llega.

**Verificar tu edad.** En roblox.com: **Settings** → **Account Info** → **Continue with ID**.
También vale la [estimación por la cara](https://about.roblox.com/age-estimation).

**Género.** **Publish settings** → **Game details** → **Genre**: Simulation, **Subgenre**:
Incremental Simulator → **Save Changes**. Sólo se puede cambiar una vez cada 30 días.

**Cuestionario de contenido.** **Publish settings** → **Content ratings** → **Get a rating**.
Responde pensando en lo más fuerte que se puede ver en el juego, sigue con **Continue** y termina
con **Send**. No se vende nada al azar.

**Hacerlo público.** **Publish settings** → **Manage Audience** → **Manage access** → pestaña
**Public** → **Save Changes**. Con **Friends** activado sólo entran tus amigos.

Al principio sólo lo ven mayores de 16. Para **todas las edades** hace falta además:

- Si eres mayor de 18, verificarte con documento (**Continue with ID**); la cara no basta.
- **2-Step Verification** activada en tu cuenta.
- El cuestionario entero, con resultado Minimal, Mild o Moderate.
- Llevar 2 meses con Roblox Plus o Premium, o pagar 1.000 Robux por juego. Los devuelven si en
  60 días mantiene 25 jugadores muy activos y Roblox no lo sanciona.
- Superar una evaluación: 100 partidas de jugadores muy activos en 60 días.

Las condiciones cambian: mira la
[página oficial](https://create.roblox.com/docs/production/publishing/kids-and-select).

**Servidores privados.** Sólo se abren con el juego ya público. Entonces ejecuta:

```
python3 herramientas/publicar.py todos --solo ficha
```

**Miniaturas de la portada (opcional).** **Configurations** → **Places** → tu lugar →
**Thumbnails** → pestaña **Home Page** → **Edit active thumbnails**.

## 7. Al terminar, quita la clave

Bórrala de la ventana. En Mac o Linux:

```
unset ROBLOX_API_KEY
```

En Windows:

```
Remove-Item Env:ROBLOX_API_KEY
```

Y en la web, en [API Keys](https://create.roblox.com/dashboard/credentials), bórrala o desactiva
**Enable Key**. Una clave sin usar 60 días caduca sola.

## 8. Actualizar el juego

1. Cambia el código, los precios, los textos, los sonidos o las imágenes.
2. Pruébalo y haz el ensayo (apartado 2).
3. Activa la clave (o crea otra) y ejecuta la misma orden del apartado 4. Sólo sube lo que ha
   cambiado. El juego ya público se actualiza en el momento.
4. Los servidores abiertos siguen con lo anterior hasta que se vacían. Para forzarlo:
   **Configurations** → **Server management** → **Restart Servers**.
5. Vuelve a guardar los cambios, como en el apartado 4.

El nombre, la descripción, los precios y las imágenes se cambian **aquí**, no en la web: el
programa vuelve a poner lo que diga el proyecto. Si una actualización cambia lo que respondiste en
el cuestionario, hay que repetirlo.
