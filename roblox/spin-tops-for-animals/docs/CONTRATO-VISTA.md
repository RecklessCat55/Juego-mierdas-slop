# Contrato del motor para la vista (fase 1)

Remotos: `Launch(fuerza 0..1, foco)` · `Run(userId, peonza, startedAt, zona, startX, perfecto, buffer, semilla, {stats, launch, unlocked, wallHp, focus, mods})`
sin duración · `RunMore({ {userId, buffer}… })` ≤ 10/s · `Steer(paso, volante -16..16 | nil)`, nil devuelve el piloto tras `Config.Drive.release` s;
paso 0..2000 entre ahora ±0,5 s; 10/s · `Dash(x, z, paso?)` 5/s.

`RunSim` (cabecera de `src/shared/Util/RunSim.luau`): `begin{stats, launch, mods, rules?, top, world, now=startedAt, startZone, startX, unlocked,
wallHp, wallHpOf=Economy.wallHp, focus, rng=Rng.new(semilla)}`, con `world` = `inZone(z)`, `get(id)`, `hurt(id, n) -> vida`, `take(clave) -> bool`.
`step(state, t)`, `drain(state)`, `steer(state, paso, -1..1|nil) -> paso`, `wire(w)`, `wheel(n)`, `dash(state, x, z, paso?) -> bool`, `aim(state) -> x, z`,
`at(state, t) -> x, z`, `correct(state, t, x, z) -> error` (desplaza si ≥ 1; por encima de 10, saltar). Campos: `state.tick/t/x/z/heading/spin/charges/done/duration`.

Sucesos `{kind, t, id, x, z, value}`: 1-10 como antes · 11 Miss · 12 Crack · 13 Bumper(índice) · 14 Pickup(clave, clase) · 15 Dash(cargas, ángulo) ·
16 Smash(animal, daño) · 17 Boom(animal o 0, radio) · 18 Roll(animal, ángulo) · 19 Charge(cargas) · 20 Tackle(animal, daño) · 21 Mud(0, 1/0) ·
22 Jump(0, segundos) · 23 Push(animal, `Herding.pack`) · 24 Carom(animal, daño).

- Push ajeno: `Herding.push(seed, zona, value, hora a la que se pinta)`. Los Push confirmados de la peonza propia no se aplican: ya lo hizo la predicción.
- Animal retirado: se sabe por los Knock. Si alguien se va, el resto llega en `RunMore` antes: aplicar lo pendiente en `PlayerRemoving`.
- Campo: `Pickups.turnAt/at/extra/mud/ramp/bumpers/CLASSES`. Las filas de `Herd` llevan un 9.º valor opcional (caparazón que queda).
- Radios: `Contact.animalRadius(especie, talla)`, `Contact.topRadius(id)`.
