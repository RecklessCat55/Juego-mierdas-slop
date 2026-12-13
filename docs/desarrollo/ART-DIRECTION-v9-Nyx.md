# The Loopler · Dirección de arte v9 — «Slot-Racing Oculto»
### Nyx, la Piloto del Abismo + motor ritual procedural

Biblia breve (2 páginas) de la fase v9. Todo lo que aparece aquí **está implementado**
en `TheLoopler.html` salvo lo que se marca como pendiente.

---

## 0. Decisiones cerradas (las que había que tomar)

| Pregunta | Decisión |
|---|---|
| Alcance | Biblia breve **+** implementación jugable (v9). |
| Paleta | **Híbrida**: fondo abisal azul-negro, **circuito verde fósforo**, oro para el dinero, rojo/morado **reservados** a jefe, combos altos y multiplicadores. |
| Presencia de Nyx | **Sólo en la tarjeta de desafío de jefe, derrota y victoria.** Si está siempre, deja de dar miedo. |
| «Batir a Nyx» | **Como hasta ahora**: la ciega de jefe conserva sus reglas; Nyx es la cara que las anuncia y se burla. Sin coche rival (queda como idea futura). |
| Audio | **Motor ritual completo**: 5 capas procedurales con capas que entran por intensidad. |
| Estilo gráfico | **Píxel en el circuito** (v8) **+ Nyx vectorial** en canvas: contraste deliberado entre el mundo y la antagonista. |

---

## 1. Concepto

No es un infierno: es una **máquina de slot cars clandestina, poseída**. El circuito es un
sello; las puertas, tarjetas de acceso; el combustible, sangre de motor; el desgaste,
corrupción. Tú construyes un motor de puntos; **Nyx intenta corromper la carrera**.

Regla que gobierna el juego: *el bucle tiene que seguir siendo hipnótico y legible.* Nyx y
la psicodelia aportan tensión **encima** del bucle, nunca encima del jugador.

## 2. Jerarquía visual (de más a menos importante)

1. **Coche y circuito** — legibles siempre, en cualquier estado.
2. **Puertas** — distinguibles por color y forma (×: morado, ★: oro, ◈: oro/amarillo).
3. **HUD crítico** — meta, combustible, desgaste.
4. **Nyx y los efectos** — aparecen para marcar tensión; **jamás** tapan coche, siguiente
   puerta, meta ni barras. Nyx nunca ocupa más del ~35 % de la pantalla.

## 3. Paleta v9 (híbrida)

| Rol | Hex |
|---|---|
| Abismo (fondo) | `#050508` |
| Fieltro/panel base | `#080b10` · paneles `#0b0e16` |
| **Fósforo (circuito, puntos, positivo)** | `#39ff88` |
| Oro (dinero, CTA) | `#ffc400` |
| Rojo arterial (peligro, jefe, desgaste, Nyx) | `#ff003c` |
| Morado corrupción (mult., combos, aura) | `#8a00ff` / texto `#b06bff` |
| Hueso fósforo (texto y números) | `#f2fff6` |

**Regla:** máximo **3 acentos visibles** a la vez. El rojo no se usa como decoración.

## 4. El circuito

- Asfalto abisal `#0a1013` con **doble filo de fósforo** (`rgba(57,255,136,.30)` fuera y
  junta interior al 34 %), contorno negro `#02040a` de 41 px y sombra dura de 50 px.
- Línea central discontinua por circuito (cada uno conserva su acento: naranja, cian,
  violeta…), animada y más brillante en súper vuelta.
- El coche mantiene el blanco hueso con franja roja: es el punto más brillante del lienzo.

## 5. Nyx · ficha de personaje

- **Silueta**: casco racing angular con **dos cuernos asimétricos** (izquierdo largo y
  curvo, derecho corto y recto), mentón con rejilla de tres ranuras, visor horizontal tipo
  ranura de arcade y **dorsal «13»** en el lateral.
- **Ojos**: dos triángulos rojos con `shadowBlur` y núcleo blanco. Se estrechan al castigar.
- **Sin boca**: cuando provoca, el visor muestra una **sonrisa de píxeles**.
- **Aura**: morado con dithering (puntos de 4 px) y líneas de velocidad rojas.
- **Estados implementados**:
  | Estado | Cuándo | Cómo se ve |
  |---|---|---|
  | `neutral` | — | ojos fijos, aura baja |
  | `taunt` | tarjeta de desafío | aura pulsante, sonrisa intermitente, balanceo de la tarjeta |
  | `punish` | derrota | ojos estrechos, glitch horizontal, tarjeta con sombra roja |
  | `win` | victoria | ojos apagados, visor agrietado, cuernos sin brillo, sombra verde |
  | `defeat` | (reservado para animación de caída) | visor roto, inclinación de 0,18 rad |
- **Técnica**: 100 % Canvas 2D sobre un lienzo de 290×205 (`polígono + lineTo + fillRect +
  shadowBlur`), DPR-aware, con `prefers-reduced-motion` → un solo fotograma estático.
- **Pendiente (no en v9)**: animación de derrota con caída de la tarjeta y coche rival.

## 6. Audio · motor ritual

Sin ficheros: todo con **Web Audio API** sobre el `AudioContext` que ya usaban los SFX, con
bus propio + compresor (los SFX no se mezclan con la música).

- **Tempo**: 124 BPM (132 en jefe). Rejilla de 16 pasos, planificador con *lookahead*.
- **Escala**: frigia dominante en La (A Bb C# D E F G) para tensión oscura.
- **Capas** (entran por intensidad, no por melodía):
  1. **Motor**: 3 sierras graves (55 / 55,4 / 41,2 Hz) → paso bajo con Q 9 barrido por LFO.
     Sube de frecuencia con la velocidad del coche y con la intensidad.
  2. **Bajo**: patrón de 16 pasos sobre la raíz y la quinta, con envolvente de filtro.
  3. **Arpegio**: cuadrada con dos osciladores desafinados ±6 cents y delay con realimentación
     (entra al 35 % de intensidad; sube una octava al 72 %).
  4. **Percusión**: kick sintetizado (seno 120→40 Hz) y hi-hat de ruido blanco filtrado
     (entra al 55 %; siempre en jefe).
  5. **Drone de Nyx**: 3 sierras desafinadas con eco (sólo en jefes), con entrada y salida
     suaves al entrar/salir del jefe + *riser* de sierra ascendente.
- **Intensidad** (0–1) = combos activos + exceso de velocidad + combustible bajo; en jefe
  tiene un mínimo de 0,64. Se interpola suavemente (6 % por tick, 10 Hz).
- **Reglas**: el audio **sólo arranca con un gesto del usuario** (política del navegador);
  hay ajustes de **Música sí/no** y **Volumen bajo/medio/alto**, persistidos en
  `localStorage` junto al resto.

## 7. Coherencia

- Todo el juego mantiene el lenguaje «carta gruesa»: borde negro de 3–5 px, sombra sólida,
  tipografía mono pesada en mayúsculas. La tarjeta de Nyx es la única pieza con
  `rotate(-1,2deg)` permanente, y sólo ella usa el morado como color de superficie.
- El CRT de la v8 (scanlines, aberración cromática en bordes, curvatura, banda de refresco)
  sigue conmutable: **Sin / Suave / Fuerte**, suave por defecto.
- `prefers-reduced-motion` desactiva el balanceo de la tarjeta, el glitch de Nyx, el
  remolino psicodélico, la banda de refresco y el shake.

## 8. Dónde está cada cosa

| Pieza | Archivo |
|---|---|
| Motor de música (5 capas) | `loopler-html/src/ui.js` → `MUS`, `musicInit/StepAt/Schedule/Update` |
| Nyx (dibujo + estados + tarjeta) | `loopler-html/src/ui.js` → `NYX`, `nyxMount/Unmount/Draw`, `nyxCard` |
| Paleta abisal, filo de fósforo y fieltro | `loopler-html/src/ui.js` (`buildBg`, `draw`) |
| CSS de Nyx y tema v9 | `loopler-html/src/style.css` (bloques `v9`, `v9b`) |
| Capturas | `test/v9-nyx.png`, `test/v9-nyx-mobile.png`, `test/v9-track.png` |

---

## 9 · v10: Nyx como protagonista (actualización)

La decisión de v9 («sólo en el jefe») se amplía: Nyx ahora **estructura** el jefe en lugar de
aparecer sólo en su tarjeta. Reglas nuevas que hay que respetar al seguir trabajando:

- **Tarjeta heroica**: es la pieza más grande de la pantalla de jefe y la única con sombra
  sólida violeta. Título, estado, frase, regla y meta: en ese orden de lectura.
- **Burbuja de diálogo**: siempre en el panel (nunca sobre la cara) y con una frase del banco
  correspondiente al estado. Una frase nueva **como máximo cada 7 s**.
- **Vigía en carrera**: ojos rojos abajo a la izquierda, 76×76, opacidad 0,94 y
  `pointer-events:none`; desaparece en cuanto se abre cualquier overlay. No puede tapar el
  aviso inferior ni el HUD.
- **Entrada**: 2,1 s, se salta al tocar; con `prefers-reduced-motion` es instantánea.
- **Veredicto**: en derrota y victoria, placa de color (rojo = garaje, verde = pasa).
- **Presupuesto de espacio**: los lienzos de Nyx nunca superan 360×250, y en móvil se
  reordenan en columna centrada.
- **Voz**: frases cortas, chulescas, sin insultos, en segunda persona. Nunca explica reglas
  (para eso está la ficha del jefe).

## §10 · v14 — Capa TRON sobre la waifu (conceptos del jugador)

Dos estados canónicos del retrato, tomados de los conceptos entregados:
1. **MÁQUINA** (visor cerrado): malla oscura, EKG ámbar como ojos (rojo dentado = furia,
   plano gris + grietas = caída), boca de matriz de puntos. Es el estado del vigía y del castigo.
2. **DEMONIO** (visor levantado): gorra-casco ladeada con orejas de gata, pelo rosa en tres
   tonos, heterocromía espiral/estrella, colmillos, cuernos de carnero segmentados y traje con
   líneas de circuito rojas + anillos violeta.
Regla de coherencia: nunca los dos a la vez; el fundido entre estados sólo ocurre en la
cinemática de entrada (máquina → demonio) y dura 0,7 s. El rosa del pelo y el ámbar del visor
son los dos únicos colores «cálidos» permitidos en su silueta; todo lo demás sigue la paleta
abisal de v8.

## §11 · v15 — Jerarquía de caras: el visor manda

Orden canónico tras el veredicto del jugador: **cuerpo del concepto 1 + cara del concepto 2**.
- Por defecto, en TODOS los contextos de juego, Nyx es máquina: visor con pulso y puntos.
- La cara sin visor es un **premio de curiosidad**: sólo existe en la ficha («Sin visor · sólo
  en esta ficha»). Si en la ficha dice algo rabiosa, el visor baja incluso allí: coherencia.
- El pulso es el lenguaje facial: amplitud, frecuencia, ruido y color cuentan la emoción; el
  guiño se dibuja apagando un ojo del electro.
- La mano enguantada saludando es parte de la silueta canónica (concepto 1) salvo en mini/vigía.
