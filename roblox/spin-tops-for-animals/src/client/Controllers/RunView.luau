--!strict
--[[
	Pinta las tiradas. Cada una es una lista de sucesos con hora que va creciendo:
	entre suceso y suceso la peonza va recta y a ras de suelo (salvo cuando salta) y al
	cruzar uno se dispara su efecto. Aquí no se decide nada.

	La propia la calcula Predict al momento (se conduce sin retraso) y `RunMore` sólo
	la corrige. Las demás llegan hechas: si un lote tarda, la peonza frena sin pasarse
	de lo sabido y luego recupera; nunca salta de sitio.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Cheer = require(Shared.Util.Cheer)
local Config = require(Shared.Config)
local Contact = require(Shared.Util.Contact)
local Economy = require(Shared.Util.Economy)
local Fmt = require(Shared.Kit.Fmt)
local Layout = require(Shared.Util.Layout)
local Loc = require(Shared.Kit.Loc)
local Make = require(Shared.Kit.Make)
local Net = require(Shared.Kit.Net)
local Pickups = require(Shared.Util.Pickups)
local RunSim = require(Shared.Util.RunSim)
local Signal = require(Shared.Kit.Signal)
local Timeline = require(Shared.Util.Timeline)
local TopArt = require(Shared.Art.TopArt)
local Tops = require(Shared.Tops)
local Traits = require(Shared.Traits)
local Types = require(Shared.Types)
local Voices = require(Shared.Voices)
local Zones = require(Shared.Zones)

local Kit = script.Parent.Parent.Kit
local Fx = require(Kit.Fx)
local Loot = require(Kit.Loot)
local Show = require(Kit.Show)
local Pop = require(Kit.Pop)
local Sfx = require(Kit.Sfx)
local Store = require(Kit.Store)
local Tips = require(Kit.Tips)
local Ui = require(Kit.Ui)

local CameraRig = require(script.Parent.CameraRig)
local FeverView = require(script.Parent.FeverView)
local Field = require(script.Parent.Field)
local Herding = require(Shared.Util.Herding)
local PickupsView = require(script.Parent.PickupsView)
local PowerView = require(script.Parent.PowerView)
local Predict = require(script.Parent.Predict)
local Stage = require(script.Parent.Stage)
local Walls = require(script.Parent.Walls)

--- Una peonza pintada.
type Body = { model: Model, root: BasePart, trail: Trail, base: ColorSequence, long: number }
type Clone = { model: Model, root: BasePart }

type Run = {
	mine: boolean,
	--- la simulación propia (sólo en la de quien mira)
	--- (`any`: el analizador antiguo no sabe comparar `State` consigo mismo por el Rng genérico)
	predict: any,
	startedAt: number,
	--- lo que le falta por corregir a lo que se ve
	ox: number,
	oz: number,
	--- de dónde sale y cuándo toca el suelo
	fromX: number,
	fromZ: number,
	launchT: number,
	--- en el barro; salto de rampa (cuándo empezó y cuánto dura)
	mud: boolean,
	jumpAt: number,
	jumpFor: number,
	--- contra un volador: cuándo embistió hacia arriba y cuándo cayó con él
	riseAt: number,
	dropAt: number,
	puff: number,
	turn: number,
	top: string,
	color: Color3,
	body: Body,
	giant: Body?,
	clones: { Clone },
	disc: Part?,
	--- flecha de rumbo (dos brazos), sólo en la propia
	tip: { Part },
	events: { Types.RunEvent },
	--- ya ha llegado el suceso End
	closed: boolean,
	at: number,
	--- reloj que se pinta, reloj que debería ir y micropausa que queda
	clock: number,
	ideal: number,
	pause: number,
	--- último suceso cruzado
	px: number,
	pz: number,
	pt: number,
	--- donde se ha pintado y a qué velocidad va
	x: number,
	z: number,
	vx: number,
	vz: number,
	lean: Vector3,
	spin: number,
	ending: number,
	--- el tramo actual es un salto por encima
	leap: boolean,
	dashing: boolean,
	heading: number,
	giantUntil: number,
	clonesUntil: number,
	hits: number,
	--- dirección del último golpe (hacia dónde salen volando)
	hx: number,
	hz: number,
	--- dónde cayó cada animal (para las explosiones)
	downs: { [number]: Vector3 },
	--- vencidos casi a la vez (un golpe que tumba a varios)
	volley: number,
	volleyAt: number,
	--- ha cogido el volante o ha embestido (cuenta como jugada)
	driven: boolean,
	--- veinteavos de muro que quedaban en pie
	tenth: number?,
	--- lanzamiento de oro
	gold: boolean,
	--- el especial en marcha: desde cuándo, hasta cuándo y el próximo pintado
	cast: { at: number, till: number, next: number }?,
	--- hasta cuándo va bajo tierra y hasta cuándo caen rayos del cielo
	underUntil: number,
	boltUntil: number,
	--- cuándo se abrió el aro del último tirón
	ringAt: number?,
}

local RunView = {}

--- Empieza / acaba la tirada propia
RunView.Started = Signal.new() :: Signal.Signal<number>
RunView.Ended = Signal.new() :: Signal.Signal<>
RunView.Combo = Signal.new() :: Signal.Signal<number>
RunView.Zone = Signal.new() :: Signal.Signal<number>
--- Cargas de embestida que quedan en la tirada propia
RunView.Charges = Signal.new() :: Signal.Signal<number>
--- Se ha ganado una embestida
RunView.Charged = Signal.new() :: Signal.Signal<>
--- En el aire con un volador a tiro (o ya no): el botón pasa a 🪽
RunView.Airborne = Signal.new() :: Signal.Signal<>
--- Ha cambiado la carga del especial (o ya no hay tirada)
RunView.Power = Signal.new() :: Signal.Signal<>
--- Se abre o se cierra el aro del último tirón
RunView.Pulling = Signal.new() :: Signal.Signal<>

local KIND = RunSim.KIND
local SCALE = Contact.TOP_SCALE
local GIANT = Config.Pickups.giantRadius
local LAUNCH_HEIGHT = 9
local CONE = math.rad(Config.Run.cone)
local GOLD = Color3.fromRGB(255, 200, 30)

local playing: { [number]: Run } = {}
--- última peonza vista de cada jugador (en el estadio se usa la misma)
local lastTop: { [number]: string } = {}
local folder: Folder
local roots: { BasePart } = {}
local frames: { CFrame } = {}
local charges = 0
local airborne = false
--- el especial de la tirada propia (nil = no hay) y si está abierto el aro del tirón
local meter: number? = nil
local pulling = false
--- el volante de quien mira (nil = piloto)
local wheel: number? = nil
--- la tirada propia ya pintada que aún espera confirmaciones
local settling: Run? = nil

local DIRT = Color3.fromRGB(120, 85, 55)
--- dónde cayeron los que aún no ha pagado el servidor
local drops: { Vector3 } = {}

local function me(): number
	return (Players.LocalPlayer :: Player).UserId
end

--- Tramos de fuerza y de giro que lleva la peonza de alguien.
local function tiers(userId: number): (number, number)
	if userId == me() then
		local up = Store.get("up") or {}
		return math.min(5, (up.power or 0) // 10), math.min(5, (up.spin or 0) // 10)
	end
	local player = Players:GetPlayerByUserId(userId)
	local power = player and player:GetAttribute("PowerTier")
	local spin = player and player:GetAttribute("SpinTier")
	return if type(power) == "number" then power else 0, if type(spin) == "number" then spin else 0
end

local function buildBody(topId: string, scale: number, mine: boolean, userId: number, gold: boolean): Body
	local top = Tops.byId[topId] or Tops.byId.wood
	local power, spin = tiers(userId)
	scale *= (1 + TopArt.GROW * power) * (if gold then Config.Gold.radius else 1)
	local model, root = Make.rig("Top_" .. topId, TopArt.grown(topId, power), scale)
	local a0: Attachment = Ui.new("Attachment", { Position = Vector3.new(0, 0.5, 0), Parent = root })
	local a1: Attachment = Ui.new("Attachment", { Position = Vector3.new(0, 2.6 * scale, 0), Parent = root })
	local trail: Trail = Ui.new("Trail", {
		Attachment0 = a0,
		Attachment1 = a1,
		Lifetime = 0.3,
		LightEmission = 0.6,
		LightInfluence = 0,
		Color = if gold
			then ColorSequence.new(Ui.WHITE, GOLD)
			else ColorSequence.new(Color3.fromHex(top.colors[2]), Color3.fromHex(top.colors[1])),
		Transparency = NumberSequence.new(if mine then 0.25 else 0.55, 1),
		Parent = root,
	})
	if mine then
		-- contorno blanco: la propia no se pierde ni detrás de un animal enorme
		Ui.new("Highlight", {
			FillTransparency = 1,
			OutlineColor = if gold then GOLD else Ui.WHITE,
			OutlineTransparency = 0,
			DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
			Parent = model,
		})
	end
	return { model = model, root = root, trail = trail, base = trail.Color, long = 0.07 * spin }
end

local function setAirborne(value: boolean)
	if airborne ~= value then
		airborne = value
		RunView.Airborne:Fire()
	end
end

local function setPower(value: number?)
	if meter ~= value then
		meter = value
		RunView.Power:Fire()
	end
end

local function setPulling(value: boolean)
	if pulling ~= value then
		pulling = value
		RunView.Pulling:Fire()
	end
end

--- Se acaba de pintar una tirada (la propia devuelve la pantalla).
local function close(userId: number, run: Run)
	playing[userId] = nil
	run.body.model:Destroy()
	if run.giant then
		run.giant.model:Destroy()
	end
	for _, clone in run.clones do
		clone.model:Destroy()
	end
	if run.disc then
		run.disc:Destroy()
	end
	for _, arm in run.tip do
		arm:Destroy()
	end
	if run.mine then
		Show.mark(1, "fell")
		settling = if run.predict then run else nil
		PickupsView.setExtra(false)
		Field.setRun(nil)
		PickupsView.setRun(nil)
		Walls.setRunning(false)
		CameraRig.release()
		setAirborne(false)
		setPower(nil)
		setPulling(false)
		PowerView.hoop(nil, 0, false)
		Pop.avoid(nil)
		RunView.Ended:Fire()
	end
end

--- Corta una tirada aplicando sin efectos lo que quedaba: el servidor ya lo ha
--- contado y no vuelve a avisar.
local function cut(userId: number)
	local run = playing[userId]
	if not run then
		return
	end
	if run.predict then
		Predict.step(run.predict, math.huge)
	end
	for index = run.at, #run.events do
		local event = run.events[index]
		local kind = event.kind
		if Predict.damages(kind) then
			if run.predict then
				Predict.shown(run.predict, event.id, event.value)
			end
			Field.hurt(event.id, event.value)
		elseif kind == KIND.Knock then
			Field.drop(event.id)
		elseif kind == KIND.Push and not run.predict then
			Field.push(event.id, event.value)
		elseif kind == KIND.Crack then
			Field.crack(event.id)
		end
	end
	close(userId, run)
end

local function radiusOf(run: Run): number
	local base = Contact.topRadius(run.top) * (if run.gold then Config.Gold.radius else 1)
	return if run.clock < run.giantUntil then base * GIANT else base
end

--- Voz y golpe según de qué está hecho el animal.
local function hitSound(run: Run, id: number)
	local animal = Field.animals[id]
	if not animal then
		return
	end
	local voice = Voices.of(animal.species, animal.size)
	-- el tono sube con cada golpe de la tirada
	Sfx.play(Voices.HIT[voice.material], 0.85 + math.min(run.hits, 30) * 0.022)
	if run.hits % 3 == 0 then
		Sfx.voice("voice_" .. voice.family, voice.pitch)
	end
end

--- Dirección de la peonza a un animal y punto donde se tocan sus bordes.
local function contact(run: Run, id: number, event: Types.RunEvent): (number, number, Vector3)
	local target = Field.positionOf(id)
	local dx, dz = run.hx, run.hz
	if target then
		local ox, oz = target.X - event.x, target.Z - event.z
		local d = math.sqrt(ox * ox + oz * oz)
		if d > 0.05 then
			dx, dz = ox / d, oz / d
		end
	end
	local r = radiusOf(run)
	return dx, dz, Vector3.new(event.x + dx * r, 2.4, event.z + dz * r)
end

--- Con el automático y sin nadie al volante, los carteles son pequeños.
local function quiet(): boolean
	return Store.get("auto") == true and wheel == nil
end

local function signSize(size: number): number
	return if quiet() then size * 0.65 else size
end

local function setCharges(value: number)
	if charges ~= value then
		charges = value
		RunView.Charges:Fire(value)
	end
end

--- El toque en el aire: se ve arriba, donde está el volador.
local function airHit(run: Run, event: Types.RunEvent)
	local animal = Field.animals[event.id]
	local at = Field.positionOf(event.id) or Vector3.new(event.x, 0, event.z)
	at += Vector3.new(0, Config.Air.height, 0)
	run.dropAt, run.jumpAt, run.riseAt = event.t, -10, -10
	run.dashing = false
	if run.predict then
		Predict.shown(run.predict, event.id, event.value)
	end
	Field.hurt(event.id, event.value)
	Fx.burst(at, Ui.RARITY.Flyer, if run.mine then 30 else 10, 1.8)
	Stage.ring(at, 1, 12, Ui.WHITE, 0.3)
	if run.mine and animal then
		run.hits += 1
		hitSound(run, event.id)
		Sfx.play("smash")
		Fx.shake(0.8)
		CameraRig.burst(8)
		run.pause = 0.1
		-- cuántos toques lleva de los que aguanta
		local taken = animal.maxHp - animal.hp
		Pop.world(at + Vector3.new(0, 5, 0), `{Loc.t("pop_air")} {taken}/{animal.maxHp}`, "smash", signSize(1.1))
	end
end

--- Un golpe de cualquier clase (normal, crítico, salpicadura, carambola, golpazo o
--- placaje).
local function struck(run: Run, event: Types.RunEvent)
	local kind = event.kind
	local id = event.id
	local dx, dz, point = contact(run, id, event)
	local tackle = kind == KIND.Tackle
	local smash = tackle or kind == KIND.Smash
	if run.predict then
		Predict.shown(run.predict, id, event.value)
	end
	local power = if smash then 1.5 elseif kind == KIND.Crit then 1.25 elseif kind == KIND.Zap then 0.7 else 1
	if kind ~= KIND.Zap and kind ~= KIND.Carom then
		run.hx, run.hz = dx, dz
		run.hits += 1
		-- un saltarín la lanza por encima
		local animal = Field.animals[id]
		if animal and not run.dashing and Traits.of(animal.species) == "bouncy" then
			run.leap = true
		end
	end
	if run.mine then
		Show.mark(if tackle then 2 else 1, "hit")
		local level = FeverView.level()
		if level >= 1 then
			Fx.burst(point, if level >= 4 then Color3.fromHSV(math.random(), 0.8, 1) else Ui.YELLOW, 3 + level, 0.6)
		end
		if kind ~= KIND.Zap then
			hitSound(run, id)
		end
		local text = Fmt.short(event.value)
		local above = point + Vector3.new(0, 3.5, 0)
		if smash then
			Fx.number(above, text .. "!", Ui.ORANGE, 1.7, event.value)
			Fx.burst(point, Ui.WHITE, 16, 1.3)
			Fx.burst(point + Vector3.new(dx, 0, dz), Ui.ORANGE, 14, 1.1)
			Stage.ring(point, 1, 11, Ui.ORANGE)
			if tackle then
				-- la habilidad que se aprende: la que más ruido hace
				Pop.world(above + Vector3.new(0, 4, 0), Loc.t("pop_tackle"), "smash", signSize(1))
				Stage.ring(point, 2, 20, Ui.YELLOW, 0.45)
				Fx.burst(above, Ui.YELLOW, 30, 1.8)
				CameraRig.burst(8)
			else
				Pop.world(above + Vector3.new(0, 4, 0), Loc.t("pop_smash"), "smash", signSize(1.1))
				CameraRig.impact(1)
			end
			Sfx.play("smash", if tackle then 0.8 else 1)
			Fx.shake(if tackle then 0.9 else 0.65)
			run.pause = if tackle then 0.1 else 0.07
		elseif kind == KIND.Crit then
			Fx.number(above, text .. "!", Ui.YELLOW, 1.45, event.value)
			Fx.burst(point, Ui.YELLOW, 14, 1.1)
			Stage.ring(point, 0.5, 6, Ui.YELLOW, 0.25)
			Sfx.play("crit")
			Fx.shake(0.4)
			CameraRig.impact(0.9)
			run.pause = 0.04
		elseif kind == KIND.Zap then
			Fx.number(above, text, Ui.TEAL, 0.8, event.value)
			Fx.burst(point, Ui.TEAL, 7)
			Sfx.play("zap")
		else
			Fx.number(above, text, Ui.WHITE, 0.95, event.value)
			-- las chispas salen hacia donde empuja
			Fx.burst(point + Vector3.new(dx, 0.2, dz), run.color, 6, 0.7)
			CameraRig.impact(0.5)
			if kind == KIND.Carom then
				Pop.world(above + Vector3.new(0, 3, 0), Loc.t("pop_carom"), "good", signSize(0.8))
			end
		end
	elseif smash then
		Fx.burst(point, Ui.WHITE, 6)
	end
	Field.hit(id, event.value, dx, dz, power)
end

local function knocked(run: Run, event: Types.RunEvent)
	local animal = Field.animals[event.id]
	local voice = if animal then Voices.of(animal.species, animal.size) else nil
	local where = Field.knock(event.id, run.mine, run.hx, run.hz)
	if where then
		run.downs[event.id] = where
	end
	if run.mine then
		RunView.Combo:Fire(event.value)
		run.volley = if event.t - run.volleyAt < 0.15 then run.volley + 1 else 1
		run.volleyAt = event.t
		if where then
			table.insert(drops, where)
			while #drops > 24 do
				table.remove(drops, 1)
			end
		end
		Show.mark(2, "knock")
		if animal and Cheer.rare(animal) then
			Show.big(4, 1, function(small: boolean)
				Show.mark(4, "rare")
				if where then
					Stage.ring(where, 2, 22, Ui.YELLOW, 0.6)
					Fx.burst(where + Vector3.new(0, 6, 0), Ui.YELLOW, if small then 14 else 40, 2)
				end
			end)
		end
		if run.volley >= 5 then
			-- el último del grupo: se ve despacio y saltan todos
			local after = run.events[run.at]
			local index = run.at
			while after and after.t - event.t < 0.15 and after.kind ~= KIND.Knock do
				index += 1
				after = run.events[index]
			end
			if not after or after.t - event.t >= 0.15 then
				Show.slow(0.25)
				Show.big(3, 1, function()
					Sfx.announce("combo")
					for _, down in run.downs do
						Fx.burst(down + Vector3.new(0, 3, 0), Ui.WHITE, 8, 1.4)
					end
				end)
			end
		end
		if run.volley >= 3 then
			Pop.word(`{Loc.t("pop_smash")} ×{run.volley}`, "smash", { quiet = quiet() or Show.busy() })
		end
		if voice then
			Sfx.voice("faint_" .. voice.family, voice.pitch)
		end
		Sfx.play("knock", 0.9 + math.min(event.value, 12) * 0.06)
		Fx.shake(0.25)
	end
end

local function boom(run: Run, event: Types.RunEvent)
	local where = run.downs[event.id] or Vector3.new(event.x, 0, event.z)
	Stage.ring(where, 2, event.value, Ui.ORANGE, 0.45)
	Fx.burst(where + Vector3.new(0, 3, 0), Ui.ORANGE, if run.mine then 34 else 10, 2)
	Fx.burst(where + Vector3.new(0, 5, 0), Ui.YELLOW, if run.mine then 20 else 4, 1.4)
	if run.mine then
		Pop.world(where + Vector3.new(0, 8, 0), Loc.t("pop_boom"), "boom", signSize(1.3))
		Sfx.play("boom")
		Fx.shake(0.8)
		CameraRig.burst(6)
	end
end

local function makeClones(run: Run)
	if #run.clones > 0 then
		return
	end
	for _ = 1, 2 do
		local model, root = Make.rig("Clone", TopArt.pieces(run.top), SCALE * 0.75)
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") and part ~= root then
				part.Transparency = math.max(part.Transparency, 0.45)
			end
		end
		table.insert(run.clones, { model = model, root = root :: BasePart })
	end
end

local function picked(run: Run, event: Types.RunEvent)
	local userId = if run.mine then me() else 0
	local name = Pickups.CLASSES[event.value]
	if not name then
		return
	end
	if name == "giant" then
		run.giantUntil = run.clock + Config.Pickups.giantTime
		if not run.giant then
			run.giant = buildBody(run.top, SCALE * GIANT, run.mine, userId, run.gold)
		end
		Stage.ring(Vector3.new(event.x, 0, event.z), 2, 16, Ui.PURPLE)
	elseif name == "clones" then
		run.clonesUntil = run.clock + Config.Pickups.cloneTime
		makeClones(run)
	end
	if run.mine then
		PickupsView.take(event.id)
		local style = if name == "giant" then "giant" elseif name == "bomb" then "boom" else "reward"
		Pop.world(Vector3.new(event.x, 9, event.z), Loc.t("pop_" .. name), style, signSize(1))
		Sfx.play("pickup_" .. name)
	end
end

--- El muro: el cartel sólo asoma al darle y los ladrillos se hunden según la fuerza.
local function rammed(run: Run, event: Types.RunEvent)
	run.hits += 1
	if not run.mine then
		return
	end
	local hard = run.dashing
	local where = Vector3.new(event.x, 3, event.z + radiusOf(run))
	Walls.hit(event.id, event.value, where, if hard then 3 else 1)
	-- cada veinteava parte de muro tumbada se canta
	local state = run.predict and run.predict.state
	if state then
		local max = Economy.wallHp(event.id)
		local tenth = math.ceil(20 * math.max(0, state.wallHp) / max)
		if run.tenth and tenth < run.tenth and tenth > 0 then
			Pop.world(where + Vector3.new(0, 11, -2), `🧱 {tenth * 5}%`, "crack", signSize(1.1))
			Sfx.play("crack", 0.8 + (20 - tenth) * 0.035)
			Show.mark(2, "wall_tenth")
		end
		run.tenth = tenth
	end
	local at = where + Vector3.new(0, 5, -2)
	Fx.number(at, Fmt.short(event.value), Ui.ORANGE, if hard then 1.6 else 1.1, event.value)
	Fx.burst(where, Ui.ORANGE, if hard then 22 else 7, if hard then 1.6 else 1)
	Sfx.play("wall", 0.8 + math.min(run.hits, 30) * 0.018)
	Fx.shake(if hard then 0.8 else 0.25)
	CameraRig.impact(if hard then 1 else 0.4)
	if hard then
		run.pause = 0.07
	end
end

--- Tamaño del estímulo (docs/DOPAMINA.md §7) de lo que no se apunta en otro sitio.
local STIMULUS = {
	[KIND.Wall] = 1,
	[KIND.Push] = 1,
	[KIND.Zone] = 1,
	[KIND.Miss] = 1,
	[KIND.Mud] = 1,
	[KIND.Jump] = 1,
	[KIND.Bumper] = 1,
	[KIND.Dash] = 1,
	[KIND.Rise] = 1,
	[KIND.Charge] = 1,
	[KIND.End] = 1,
	[KIND.Crack] = 2,
	[KIND.Boom] = 2,
	[KIND.Roll] = 2,
	[KIND.Revive] = 2,
	[KIND.Pickup] = 2,
	[KIND.Special] = 3,
	[KIND.Quake] = 2,
	[KIND.Ring] = 1,
	[KIND.Pull] = 2,
}

--- Efectos de un suceso.
local function trigger(run: Run, event: Types.RunEvent)
	local kind = event.kind
	local mine = run.mine
	if mine then
		FeverView.event(event, Field.animals[event.id], run.driven)
		if STIMULUS[kind] then
			Show.mark(STIMULUS[kind], "run")
		end
	end
	local where = Vector3.new(event.x, 3, event.z)
	if kind == KIND.Zap and event.t <= run.boltUntil then
		local target = Field.positionOf(event.id)
		if target then
			PowerView.bolt(target)
		end
	end
	if kind == KIND.Special then
		local time = event.value
		local floor = Vector3.new(event.x, 0, event.z)
		run.cast = { at = event.t, till = event.t + time, next = event.t }
		run.leap = false
		PowerView.cast(run.top, floor, time, mine)
		if run.top == "rubber" then
			run.jumpAt, run.jumpFor = event.t, time
		elseif run.top == "drill" then
			run.underUntil = event.t + time
		elseif run.top == "storm" then
			run.boltUntil = event.t + 0.05
		elseif run.top == "twin" then
			run.clonesUntil = math.max(run.clonesUntil, event.t + time)
			makeClones(run)
		end
		if mine then
			Pop.word(Loc.t("special_" .. run.top), "giant", { quiet = quiet() })
			CameraRig.burst(8)
		end
	elseif kind == KIND.Star then
		local dx, dz = Herding.unpack(event.value)
		PowerView.star(Vector3.new(event.x + dx, 0, event.z + dz), event.id)
	elseif kind == KIND.Quake then
		PowerView.quake(Vector3.new(event.x, 0, event.z), event.value, mine)
	elseif kind == KIND.Ring then
		if mine then
			run.ringAt = event.t
			Sfx.play("charge", 1.3)
			Tips.offer("pull", Loc.t("tip_pull"))
		end
	elseif kind == KIND.Pull then
		run.ringAt = nil
		Fx.burst(where, Ui.GREEN, if mine then 40 else 12, 2)
		Stage.ring(where, 1, 16, Ui.GREEN, 0.5)
		if mine then
			Pop.world(where + Vector3.new(0, 9, 0), Loc.t("pop_pull"), "reward", signSize(1.2))
			Sfx.play("revive", 1.3)
			Fx.shake(0.6)
		end
	elseif kind == KIND.Air then
		airHit(run, event)
	elseif Predict.damages(kind) then
		struck(run, event)
	elseif kind == KIND.Push then
		-- la simulación propia ya lo ha empujado: sólo falta verlo derrapar
		if run.predict then
			Field.skid(event.id, event.value)
		else
			Field.push(event.id, event.value)
		end
	elseif kind == KIND.Mud then
		run.mud = event.value > 0
		if run.mud then
			Fx.burst(where, DIRT, 24, 1.4)
			if mine then
				Pop.world(where + Vector3.new(0, 7, 0), Loc.t("pop_mud"), "weak", signSize(0.9))
				Sfx.play("hit_jelly", 0.6)
			end
		end
	elseif kind == KIND.Jump then
		run.jumpAt, run.jumpFor = event.t, event.value
		run.mud = false
		if mine then
			Pop.world(where + Vector3.new(0, 10, 0), Loc.t("pop_jump"), "boing", signSize(1))
			Sfx.play("bumper", 1.3)
			CameraRig.burst(6)
		end
	elseif kind == KIND.Knock then
		knocked(run, event)
	elseif kind == KIND.Wall then
		rammed(run, event)
	elseif kind == KIND.Break then
		if mine then
			Walls.shatter(event.id, true)
			CameraRig.burst(8)
			Show.slow(0.35)
			local zone = event.id
			Show.big(4, 1.4, function(small: boolean)
				Show.mark(4, "wall")
				local at = Vector3.new(event.x, 0, Layout.wallZ(zone))
				local after = Zones[zone + 1] or Zones[zone]
				-- la zona nueva entra en color de fuera adentro
				Stage.ring(at, if small then 30 else 90, 4, after.wall, 0.7)
				Fx.burst(at + Vector3.new(0, 14, 6), Ui.WHITE, 30, 3)
			end)
		end
	elseif kind == KIND.Zone then
		if mine then
			RunView.Zone:Fire(event.id)
		end
	elseif kind == KIND.Miss then
		Field.dodge(event.id)
		local position = Field.positionOf(event.id)
		if mine and position then
			Pop.world(position + Vector3.new(0, 11, 0), Loc.t("pop_dodge"), "dodge", signSize(0.9))
			Sfx.play("miss")
		end
	elseif kind == KIND.Crack then
		Field.crack(event.id)
		local position = Field.positionOf(event.id)
		if mine and position then
			Pop.world(position + Vector3.new(0, 10, 0), Loc.t("pop_crack"), "crack", signSize(1.1))
			Sfx.play("crack")
		end
	elseif kind == KIND.Bumper then
		PickupsView.bump(event.id)
		run.leap = true
		if mine then
			Pop.world(where + Vector3.new(0, 7, 0), Loc.t("pop_boing"), "boing", signSize(0.9))
			Sfx.play("bumper")
			CameraRig.impact(0.3)
		end
	elseif kind == KIND.Pickup then
		picked(run, event)
	elseif kind == KIND.Dash then
		run.dashing = true
		run.leap = false
		run.heading = event.value
		Stage.ring(where, 1, 9, run.color, 0.25)
		if mine then
			Sfx.play("dash")
			CameraRig.burst(10)
		end
	elseif kind == KIND.Rise then
		run.riseAt = event.t
		run.heading = event.value
		if mine then
			Sfx.play("dash", 1.3)
			CameraRig.burst(10)
		end
	elseif kind == KIND.Charge then
		if mine then
			RunView.Charged:Fire()
			Sfx.play("dash_ready")
		end
	elseif kind == KIND.Boom then
		boom(run, event)
	elseif kind == KIND.Roll then
		Field.roll(event.id, math.sin(event.value), math.cos(event.value))
		if mine then
			Sfx.play("roll")
			Fx.shake(0.5)
		end
	elseif kind == KIND.Move then
		run.dashing = false
	elseif kind == KIND.Revive then
		Fx.burst(where, Ui.ORANGE, 40, 2)
		Stage.ring(where, 1, 12, Ui.ORANGE)
		if mine then
			Sfx.play("revive")
			Fx.shake(0.6)
		end
	elseif kind == KIND.End then
		run.ending = 0.0001
		if mine then
			Sfx.play("fall")
		end
	end
end

--- Avanza el reloj (la micropausa lo para y luego recupera).
local function tick(run: Run, dt: number)
	if run.predict then
		run.ideal = workspace:GetServerTimeNow() - run.startedAt
		run.driven = run.driven or wheel ~= nil
		Predict.steer(run.predict, wheel)
		Predict.step(run.predict, run.ideal)
		Predict.expire(run.predict, run.ideal)
		setCharges(run.predict.state.charges)
		local state = run.predict.state
		setPower(if state.input.stats.special and not state.done then state.meter else nil)
		setPulling(RunSim.pulling(state))
		local flight = state.flight
		local flyer = Field.flyer(state.zone)
		setAirborne(flyer ~= nil and flight ~= nil and flight.ramp == true and not flight.tried)
		if flyer and not Tips.seen("flyer") then
			Tips.offer("flyer", Loc.t("tip_flyer"))
		end
	else
		run.ideal = math.min(run.ideal + dt, run.clock + 0.7)
	end
	if run.pause > 0 then
		run.pause -= dt
		return
	end
	local lag = run.ideal - run.clock
	if lag <= 0 then
		run.clock = if run.predict then run.ideal else run.clock + math.max(0, lag + dt)
		return
	end
	-- la cámara lenta sólo frena lo pintado: el reloj de sucesos se recupera después
	local step = math.min(lag, dt * (1 + math.clamp(lag / 0.12, 0, 2))) * (if run.mine then Show.pace() else 1)
	local last = run.events[#run.events]
	if not run.predict and not run.closed and last then
		-- al acercarse al final de lo que ha llegado, frena en vez de clavarse
		local room = math.max(0, last.t - run.clock)
		step = math.min(step * math.clamp(room / 0.1, 0.25, 1), room)
	end
	run.clock += step
end

--- Dispara los sucesos que el reloj ya ha alcanzado.
local function cross(run: Run)
	local events = run.events
	local event = events[run.at]
	while event and event.t <= run.clock do
		local dx, dz = event.x - run.px, event.z - run.pz
		if dx * dx + dz * dz > 0.25 then
			run.leap = false
		end
		run.px, run.pz, run.pt = event.x, event.z, event.t
		run.at += 1
		trigger(run, event)
		-- la micropausa nunca se come más que un trozo de lo que falta para el siguiente
		local after = events[run.at]
		if run.pause > 0 and after then
			run.pause = math.min(run.pause, math.max(0, after.t - event.t) * 0.4)
		end
		event = events[run.at]
	end
end

--- Dónde está la peonza en este instante (en el suelo) y a qué altura.
local function locate(run: Run): (number, number, number)
	local clock = run.clock
	if clock < run.launchT and run.events[1] then
		-- sale de los pies del jugador y cae en el campo
		local goal = run.events[1]
		local k = math.clamp(clock / run.launchT, 0, 1)
		return run.fromX + (goal.x - run.fromX) * k,
			run.fromZ + (goal.z - run.fromZ) * k,
			math.sin(math.pi * k) * LAUNCH_HEIGHT
	end
	local x, z, y = run.px, run.pz, 0
	local nextEvent = run.events[run.at]
	local span, dx, dz = 0, 0, 0
	if nextEvent then
		span, dx, dz = nextEvent.t - run.pt, nextEvent.x - run.px, nextEvent.z - run.pz
	end
	local alpha = if span > 0 then math.clamp((clock - run.pt) / span, 0, 1) else 0
	if run.predict then
		x, z = RunSim.at(run.predict.state, clock)
	else
		x += dx * alpha
		z += dz * alpha
	end
	if run.leap then
		y = math.sin(math.pi * alpha) * math.min(7, math.sqrt(dx * dx + dz * dz) * 0.3)
	end
	local jump = (clock - run.jumpAt) / math.max(0.01, run.jumpFor)
	if jump >= 0 and jump < 1 then
		y = math.max(y, math.sin(math.pi * jump) * 12)
	end
	-- embestida hacia arriba: sube hasta el volador y, si falla, vuelve a su salto
	local rise = clock - run.riseAt
	if rise >= 0 and rise < 0.6 then
		local up = math.sin(math.min(1, rise / 0.18) * math.pi / 2)
		y = math.max(y, Config.Air.height * up * math.clamp((0.6 - rise) / 0.3, 0, 1))
	end
	-- cae con él: a plomo hasta el suelo
	local drop = (clock - run.dropAt) / Config.Air.drop
	if drop >= 0 and drop < 1 then
		y = math.max(y, Config.Air.height * (1 - drop * drop))
	end
	return x, z, y
end

local function pose(userId: number, run: Run, dt: number)
	tick(run, dt)
	cross(run)
	local x, z, y = locate(run)
	-- la corrección del servidor se funde en 0,3 s
	local keep = math.exp(-dt * 10)
	run.ox *= keep
	run.oz *= keep
	x += run.ox
	z += run.oz
	if dt > 0 then
		local k = math.min(1, dt * 14)
		run.vx += ((x - run.x) / dt - run.vx) * k
		run.vz += ((z - run.z) / dt - run.vz) * k
	end
	run.x, run.z = x, z
	local cast = run.cast
	if cast and run.ending == 0 and run.clock < cast.till then
		if run.clock >= cast.next then
			cast.next = run.clock + PowerView.every(run.top)
			PowerView.during(run.top, Vector3.new(x, 0, z), run.clock - cast.at, run.heading)
		end
	end
	-- el topo va por debajo
	if run.clock < run.underUntil then
		y = -3
	end
	local speed = math.sqrt(run.vx * run.vx + run.vz * run.vz)
	local before = run.heading
	if speed > 6 then
		run.heading = math.atan2(run.vx, run.vz)
	end
	if dt > 0 then
		run.turn += (math.abs(run.heading - before) / dt - run.turn) * math.min(1, dt * 10)
	end
	-- se inclina hacia donde va (más cuanto más rápido) y, al instante, hacia donde giras
	local want = Vector3.zero
	if speed > 2 then
		local tilt = math.min(0.3, speed * 0.0035) + (if run.dashing then 0.18 else 0)
		want = Vector3.new(run.vx / speed * tilt, 0, run.vz / speed * tilt)
	end
	run.lean = run.lean:Lerp(want, math.min(1, dt * 12))
	local lean = run.lean
	if run.mine and wheel then
		lean += Vector3.new(math.cos(run.heading), 0, -math.sin(run.heading)) * wheel * 0.3
	end
	-- polvo al girar fuerte o chapotear en el barro
	run.puff -= dt
	if run.puff <= 0 and y < 0.5 and (run.mud or (run.turn > 1.6 and speed > 25)) then
		run.puff = 0.07
		Fx.burst(Vector3.new(x, 0.5, z), if run.mud then DIRT else Ui.WHITE, if run.mine then 5 else 2, 0.8)
	end
	run.spin += dt * (if run.dashing then 40 elseif run.mud then 12 else 24)
	local wobble = 0.05
	local tip = 0
	if run.ending > 0 then
		run.ending += dt
		local t = math.min(1, run.ending / Config.Run.endTime)
		wobble = 0.1 + t * 0.35
		tip = t * t * 1.3
		run.spin -= dt * 18 * t
		if t >= 1 then
			close(userId, run)
			return
		end
	end
	local frame = CFrame.new(x, y + 0.2, z)
	local angle = lean.Magnitude
	if angle > 0.01 then
		frame *= CFrame.fromAxisAngle(Vector3.yAxis:Cross(lean.Unit), angle)
	end
	frame *= CFrame.Angles(wobble * math.cos(run.clock * 11) + tip, 0, wobble * math.sin(run.clock * 11)) * CFrame.Angles(
		0,
		run.spin,
		0
	)

	local big = run.clock < run.giantUntil
	local body = if big then run.giant or run.body else run.body
	local other = if big then run.body else run.giant
	if other and other ~= body and other.model.Parent then
		other.model.Parent = nil
	end
	if body.model.Parent ~= folder then
		body.root.CFrame = frame
		body.model.Parent = folder
		body.trail:Clear()
	end
	local level = if run.mine then FeverView.level() else 0
	if not run.mine then
		local owner = Players:GetPlayerByUserId(userId)
		level = if owner and owner:GetAttribute("Hype") == 5 then 5 else 0
	end
	local color = FeverView.trail(level, body.base)
	if body.trail.Color ~= color then
		body.trail.Color = color
	end
	local life = (if run.dashing then 0.6 else 0.34) + body.long + 0.06 * math.min(2, level)
	if body.trail.Lifetime ~= life then
		body.trail.Lifetime = life
		body.trail.LightEmission = if run.dashing then 1 else 0.6
	end
	table.insert(roots, body.root)
	table.insert(frames, frame)
	if run.mine then
		local opened = run.ringAt
		local age = if opened then run.clock - opened else 0
		local open = opened ~= nil and age <= Config.Pull.time and run.ending == 0
		PowerView.hoop(if open then Vector3.new(x, 1, z) else nil, 1 - age / Config.Pull.time, age >= Config.Pull.early)
	end

	local radius = radiusOf(run)
	local disc = run.disc
	if disc then
		-- en el aire la huella se queda abajo, encogida: es su sombra
		local shadow = radius * math.max(0.4, 1 - y / 20)
		disc.Size = Vector3.new(0.15, shadow * 2, shadow * 2)
		disc.Color = if y > 1 then Ui.INK else run.color
		table.insert(roots, disc)
		table.insert(frames, CFrame.new(x, 0.25, z) * CFrame.Angles(0, 0, math.pi / 2))
	end
	-- adónde va (o adónde le pides ir): celeste si mandas tú
	local course = if wheel then wheel * CONE else run.heading
	local ahead = CFrame.new(x, 0.6, z) * CFrame.Angles(0, course, 0) * CFrame.new(0, 0, radius + 10.5)
	for index, arm in run.tip do
		local side = if index == 1 then 1 else -1
		arm.Color = if wheel then Color3.fromRGB(70, 230, 255) else Ui.WHITE
		arm.Transparency = if run.ending > 0 or run.clock < run.launchT then 1 else 0.2
		table.insert(roots, arm)
		table.insert(frames, ahead * CFrame.Angles(0, side * math.rad(45), 0) * CFrame.new(0, 0, -2.3))
	end
	local cloned = run.clock < run.clonesUntil and run.ending == 0
	for index, clone in run.clones do
		clone.model.Parent = if cloned then folder else nil
		if cloned then
			local side = if index == 1 then 1 else -1
			-- las del especial Gemelas van donde pegan
			local twin = run.top == "twin" and run.cast ~= nil and run.clock < run.cast.till
			local apart = if twin then Config.Special.twin.side else radius + 1.8
			local reach = apart + math.sin(run.clock * 8 + index) * 0.5
			local cx = x + math.cos(run.heading) * reach * side - math.sin(run.heading) * 2
			local cz = z - math.sin(run.heading) * reach * side - math.cos(run.heading) * 2
			table.insert(roots, clone.root)
			table.insert(frames, CFrame.new(cx, y + 0.2, cz) * CFrame.Angles(0, -run.spin * 1.3, 0))
		end
	end
	if run.mine then
		local position = Vector3.new(x, 0, z)
		CameraRig.follow(position, run.heading, speed)
		Pop.avoid(Vector3.new(x, y + 1.5, z))
		Field.setRun(position)
		PickupsView.setRun(position)
	end
end

local function play(
	userId: number,
	topId: string,
	startedAt: number,
	zone: number,
	startX: number,
	data: buffer,
	seed: number,
	sim: any
)
	cut(userId)
	local mine = userId == me()
	local top = Tops.byId[topId] or Tops.byId.wood
	lastTop[userId] = top.id
	-- la propia la calcula Predict al momento; las demás llegan hechas y con retraso
	local predict: any = nil
	local events: { Types.RunEvent }
	if mine then
		settling = nil
		local mods: Types.Mods = sim.mods or {}
		PickupsView.setExtra((mods.coins or 0) > 0)
		local made = Predict.new(sim, seed, top.id, startedAt, zone, startX)
		predict = made
		events = made.state.events
	else
		events = Timeline.decode(data)
	end
	local late = if mine then 0 else -(Config.Run.lag + 0.1)
	-- sale de los pies del jugador
	local origin = Vector3.new(startX, 0, (if events[1] then events[1].z else 0) - 14)
	local owner = Players:GetPlayerByUserId(userId)
	local character = owner and owner.Character
	local feet = character and character:FindFirstChild("HumanoidRootPart")
	if feet and feet:IsA("BasePart") and math.abs(feet.Position.Z - origin.Z) < 60 then
		origin = feet.Position
	end
	local color = Color3.fromHex(top.colors[2])
	local gold = sim ~= nil and sim.stats ~= nil and sim.stats.gold == true
	local body = buildBody(top.id, SCALE, mine, userId, gold)
	local disc: Part? = nil
	if mine then
		-- la huella: justo lo que toca
		disc = Make.part({
			name = "Halo",
			shape = "cyl",
			size = Vector3.new(0.15, 1, 1),
			cframe = CFrame.new(0, -60, 0),
			color = color,
			material = Enum.Material.Neon,
			transparency = 0.5,
			shadow = false,
			parent = folder,
		})
	end
	local tip: { Part } = {}
	if mine then
		for index = 1, 2 do
			tip[index] = Make.part({
				name = "Heading",
				size = Vector3.new(1.5, 0.2, 5.4),
				cframe = CFrame.new(0, -60, 0),
				color = Ui.WHITE,
				material = Enum.Material.Neon,
				transparency = 0.2,
				shadow = false,
				parent = folder,
			})
		end
	end
	body.root.CFrame = CFrame.new(origin.X, 0.2, origin.Z)
	body.model.Parent = folder
	local run: Run = {
		tip = tip,
		mine = mine,
		predict = predict,
		startedAt = startedAt,
		ox = 0,
		oz = 0,
		fromX = origin.X,
		fromZ = origin.Z,
		launchT = Config.Run.launchTime / (top.speed or 1),
		mud = false,
		jumpAt = -10,
		jumpFor = 0,
		riseAt = -10,
		dropAt = -10,
		puff = 0,
		turn = 0,
		top = top.id,
		color = color,
		body = body,
		giant = nil,
		clones = {},
		disc = disc,
		events = events,
		closed = false,
		at = 1,
		clock = late,
		ideal = late,
		pause = 0,
		px = origin.X,
		pz = origin.Z,
		pt = 0,
		x = origin.X,
		z = origin.Z,
		vx = 0,
		vz = 0,
		lean = Vector3.zero,
		spin = 0,
		ending = 0,
		leap = false,
		dashing = false,
		heading = 0,
		giantUntil = 0,
		clonesUntil = 0,
		hits = 0,
		hx = 0,
		hz = 1,
		downs = {},
		volley = 0,
		volleyAt = -1,
		driven = false,
		tenth = if predict
			then math.ceil(20 * predict.state.wallHp / Economy.wallHp(math.max(1, predict.state.unlocked)))
			else nil,
		gold = gold,
		cast = nil,
		underUntil = 0,
		boltUntil = -1,
		ringAt = nil,
	}
	for _, event in events do
		run.closed = run.closed or event.kind == KIND.End
	end
	playing[userId] = run
	Sfx.play("launch", nil, if mine then 1 else 0.25)
	if gold then
		local at = Vector3.new(origin.X, 0, origin.Z)
		Stage.ring(at, 2, 22, GOLD, 0.6)
		Fx.burst(at + Vector3.new(0, 4, 0), GOLD, if mine then 50 else 14, 2)
		if mine then
			Pop.word(Loc.t("gold_launch"), "reward")
			Sfx.play("jackpot")
			Fx.confetti(40)
		end
	end
	if mine then
		Show.mark(1, "launch")
	end
	if mine then
		Walls.setRunning(true)
		RunView.Started:Fire(0)
	end
end

--- Más sucesos de una tirada que ya se está viendo. De la propia, sólo confirman.
local function extend(userId: number, data: buffer)
	local run = playing[userId]
	if not run then
		local old = settling
		if userId == me() and old and old.predict then
			Predict.confirm(old.predict, Timeline.decode(data), old.clock)
		end
		return
	end
	local predict = run.predict
	if predict then
		local dx, dz = Predict.confirm(predict, Timeline.decode(data), run.clock)
		run.ox += dx
		run.oz += dz
		-- demasiado lejos para fundirlo: salta
		if run.ox * run.ox + run.oz * run.oz > Config.Drive.snap ^ 2 then
			run.ox, run.oz = 0, 0
		end
		return
	end
	for _, event in Timeline.decode(data) do
		table.insert(run.events, event)
		run.closed = run.closed or event.kind == KIND.End
	end
end

--- Cierra la tirada propia sin más efectos (la ha cobrado el servidor: un duelo).
function RunView.stop()
	cut(me())
end

function RunView.topOf(userId: number): string
	return lastTop[userId] or "wood"
end

function RunView.isPlaying(): boolean
	return playing[me()] ~= nil
end

function RunView.charges(): number
	return charges
end

--- La carga del especial en la tirada propia (nil = sin especial o sin tirada).
function RunView.power(): number?
	return meter
end

--- La peonza de la tirada propia (para el botón del especial).
function RunView.top(): string
	return lastTop[me()] or "wood"
end

--- Suelta el especial (si está cargado).
function RunView.special()
	local run = playing[me()]
	local predict = run and run.predict
	if not run or not predict or (meter or 0) < Config.Special.combo then
		return
	end
	run.driven = true
	Predict.special(predict)
end

--- ¿Está abierto el aro del último tirón?
function RunView.pulling(): boolean
	return pulling
end

function RunView.pull()
	local run = playing[me()]
	local predict = run and run.predict
	if run and predict then
		run.driven = true
		Predict.pull(predict)
	end
end

--- ¿En pleno salto con un volador en la zona?
function RunView.airborne(): boolean
	return airborne
end

--- Dónde se ve la peonza propia y con qué rumbo (nil sin tirada).
function RunView.pose(): (Vector3?, number)
	local run = playing[me()]
	if not run then
		return nil, 0
	end
	return Vector3.new(run.x, 0, run.z), run.heading
end

--- ¿Hay alguien al volante ahora mismo?
function RunView.steering(): boolean
	return wheel ~= nil
end

--- El volante de quien mira (-1 izquierda del mundo … 1; nil = piloto automático).
function RunView.steer(value: number?)
	wheel = value
end

--- A qué embestiría alguien con buen ojo (nil sin tirada).
function RunView.aim(): (number?, number)
	local run = playing[me()]
	if not run or not run.predict then
		return nil, 0
	end
	return RunSim.aim(run.predict.state)
end

--- Pide una embestida hacia (x, z): se ve en este mismo fotograma.
function RunView.dash(x: number, z: number)
	local run = playing[me()]
	local predict = run and run.predict
	if not run or not predict or predict.state.done or predict.state.charges <= 0 then
		return
	end
	run.driven = true
	Predict.dash(predict, x, z)
	local here = Vector3.new(run.x, 0, run.z)
	Stage.ring(here, radiusOf(run) * 2.6, radiusOf(run), Ui.WHITE, 0.25)
	Fx.burst(here + Vector3.new(0, 2, 0), run.color, 14, 0.9)
	Sfx.play("charge", 1.8)
	-- adónde va: recortado al cono de delante, como lo hará la simulación
	local dx, dz = x - run.x, z - run.z
	local angle = math.clamp(math.atan2(dx, math.max(0, dz)), -CONE, CONE)
	local d = Config.Dash
	local far = math.clamp(math.sqrt(dx * dx + dz * dz) + d.follow, d.min, d.reach)
	Stage.arrow(here, here + Vector3.new(math.sin(angle) * far, 0, math.cos(angle) * far), run.color)
end

function RunView.start()
	local function mine(): Vector3?
		local run = playing[me()]
		return if run then Vector3.new(run.x, 0, run.z) else nil
	end
	Loot.setSink(mine)
	FeverView.follow(RunView.pose)
	FeverView.others(function(userId: number): Vector3?
		local run = playing[userId]
		return if run then Vector3.new(run.x, 0, run.z) else nil
	end)
	Net.on(
		"Catch",
		function(_species: number, _size: number, _mutation: number, _kept: boolean, cash: number, isNew: boolean)
			local at = table.remove(drops, 1) or mine()
			if isNew then
				Show.mark(3, "new")
			end
			if not at or cash <= 0 then
				return
			end
			local level = FeverView.level()
			local tier = Loot.tier(cash, Store.number("cps"))
			Loot.burst(at, cash, tier, level >= 5)
			-- en Locura, monedas dobles a la vista
			if level >= 4 then
				Loot.burst(at + Vector3.new(2, 0, 2), cash, tier, level >= 5)
			end
			Show.mark(1, "loot")
		end
	)
	folder = Instance.new("Folder")
	folder.Name = "Tops"
	folder.Parent = workspace
	Net.on(
		"Run",
		function(
			userId: number,
			topId: string,
			startedAt: number,
			zone: number,
			startX: number,
			_perfect: boolean,
			data: buffer,
			seed: number,
			sim: any
		)
			play(userId, topId, startedAt, zone, startX, data, seed, sim)
		end
	)
	Net.on("RunMore", function(batch: { { any } })
		for _, entry in batch do
			extend(entry[1], entry[2])
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastTop[player.UserId] = nil
		-- un respiro: el último lote del servidor puede llegar después que la marcha
		task.delay(0.5, cut, player.UserId)
	end)
	-- al renacer, la tirada en curso ya está cobrada y sus muros vuelven a estar en pie
	Store.on("rebirths", function(value: number, old: number?)
		if old and value > old then
			cut(me())
		end
	end)
	RunService.Heartbeat:Connect(function(dt: number)
		local old = settling
		if old and old.predict then
			old.ideal += dt
			if Predict.expire(old.predict, old.ideal) then
				settling = nil
			end
		end
		if next(playing) == nil then
			return
		end
		table.clear(roots)
		table.clear(frames)
		for userId, run: Run in playing do
			pose(userId, run, dt)
		end
		Make.move(roots, frames)
	end)
end

return RunView
