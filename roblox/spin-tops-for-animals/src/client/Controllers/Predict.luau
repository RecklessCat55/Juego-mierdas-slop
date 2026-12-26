--!strict
--[[
	La peonza de quien conduce se calcula AQUÍ, con el mismo RunSim que usa el
	servidor y un mundo propio: la vida que enseña el campo menos los golpes ya
	calculados y aún sin pintar. El servidor va por detrás y confirma: lo que ya se
	vio no se repite, y lo que no confirme en 1 s se deshace sin efectos.

	No pinta nada: eso es de RunView.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Economy = require(Shared.Util.Economy)
local Net = require(Shared.Kit.Net)
local Rng = require(Shared.Kit.Rng)
local RunSim = require(Shared.Util.RunSim)
local Species = require(Shared.Species)
local Types = require(Shared.Types)

local Field = require(script.Parent.Field)

--- Un golpe (o un derribo) calculado que el servidor aún no ha confirmado.
type Pending = { id: number, amount: number, knock: Types.Animal?, at: number }

export type Predict = {
	state: RunSim.State,
	--- lo calculado y aún sin confirmar
	pending: { Pending },
	--- daño calculado que todavía no se ha pintado, por animal
	inflight: { [number]: number },
	--- los que esta simulación da por vencidos
	gone: { [number]: boolean },
	shadow: { [number]: Types.Animal },
	lists: { [number]: { Types.Animal } },
	seen: number,
	sent: number?,
	sentAt: number,
}

local Predict = {}

local KIND = RunSim.KIND
local CONFIRM = 1

local function damages(kind: number): boolean
	return kind == KIND.Hit
		or kind == KIND.Crit
		or kind == KIND.Zap
		or kind == KIND.Carom
		or kind == KIND.Smash
		or kind == KIND.Tackle
		or kind == KIND.Air
end

Predict.damages = damages

--- El animal tal como lo ve la simulación.
local function mirror(self: Predict, animal: Types.Animal): Types.Animal
	local copy = self.shadow[animal.id]
	if not copy then
		copy = table.clone(animal)
		self.shadow[animal.id] = copy
	end
	copy.hp = math.max(0, animal.hp - (self.inflight[animal.id] or 0))
	copy.maxHp, copy.mutation = animal.maxHp, animal.mutation
	return copy
end

local function byId(a: Types.Animal, b: Types.Animal): boolean
	return a.id < b.id
end

local function worldOf(self: Predict): RunSim.World
	local taken: { [number]: boolean } = {}
	local function get(id: number): Types.Animal?
		local animal = Field.animals[id]
		if not animal or self.gone[id] then
			return nil
		end
		return mirror(self, animal)
	end
	return {
		get = get,
		flyer = function(zone: number): Types.Animal?
			local id = Field.flyer(zone)
			return if id then get(id) else nil
		end,
		inZone = function(zone: number): { Types.Animal }
			if self.seen ~= Field.version then
				self.seen = Field.version
				table.clear(self.lists)
			end
			local found = self.lists[zone]
			local list: { Types.Animal } = found or {}
			if found then
				for _, copy in list do
					local animal = Field.animals[copy.id]
					if animal then
						mirror(self, animal)
					end
				end
			else
				for id, animal in Field.animals do
					if animal.zone == zone and not self.gone[id] and not Species.list[animal.species].air then
						table.insert(list, mirror(self, animal))
					end
				end
				table.sort(list, byId)
				self.lists[zone] = list
			end
			-- copia: la simulación recorre la lista mientras van cayendo
			return table.clone(list)
		end,
		hurt = function(id: number, amount: number): number
			local copy = get(id)
			if not copy then
				return 0
			end
			self.inflight[id] = (self.inflight[id] or 0) + amount
			copy.hp = math.max(0, copy.hp - amount)
			if copy.hp <= 0 then
				self.gone[id] = true
				self.seen = -1
			end
			return copy.hp
		end,
		take = function(key: number): boolean
			if taken[key] then
				return false
			end
			taken[key] = true
			return true
		end,
	}
end

--- `sim` es la tabla que manda el servidor en `Run`.
function Predict.new(sim: any, seed: number, top: string, startedAt: number, zone: number, startX: number): Predict
	local self: Predict = {
		state = nil :: any,
		pending = {},
		inflight = {},
		gone = {},
		shadow = {},
		lists = {},
		seen = -1,
		sent = nil,
		sentAt = 0,
	}
	self.state = RunSim.begin({
		stats = sim.stats,
		launch = sim.launch,
		unlocked = sim.unlocked,
		wallHp = sim.wallHp,
		focus = sim.focus,
		mods = sim.mods,
		rules = sim.rules,
		top = top,
		now = startedAt,
		startZone = zone,
		startX = startX,
		wallHpOf = Economy.wallHp,
		rng = Rng.new(seed),
		world = worldOf(self),
	})
	return self
end

--- Calcula hasta `untilT` y apunta lo que queda por confirmar. Los sucesos están
--- en `state.events`.
function Predict.step(self: Predict, untilT: number)
	RunSim.step(self.state, untilT)
	for _, event in RunSim.drain(self.state) do
		if damages(event.kind) then
			table.insert(self.pending, { id = event.id, amount = event.value, knock = nil, at = event.t })
		elseif event.kind == KIND.Knock then
			local animal = Field.animals[event.id]
			if animal then
				table.insert(self.pending, { id = event.id, amount = 0, knock = animal, at = event.t })
			end
		end
	end
end

--- Un golpe calculado ya se ve: la vida del campo lo cuenta a partir de ahora.
function Predict.shown(self: Predict, id: number, amount: number)
	self.inflight[id] = math.max(0, (self.inflight[id] or 0) - amount)
end

--- El volante (nil = piloto). Se aplica y se manda a la vez, 10 veces por segundo
--- como mucho, para que servidor y cliente calculen con el mismo paso.
function Predict.steer(self: Predict, wheel: number?)
	local wire = RunSim.wire(wheel)
	if wire == self.sent or os.clock() - self.sentAt < 0.1 then
		return
	end
	self.sent, self.sentAt = wire, os.clock()
	local step = RunSim.steer(self.state, self.state.tick, wheel)
	Net.fire("Steer", step, wire)
end

function Predict.dash(self: Predict, x: number, z: number)
	local step = self.state.tick
	if RunSim.dash(self.state, x, z, step) then
		Net.fire("Dash", x, z, step)
	end
end

--- El especial y el tirón: se piden aquí y al servidor con el mismo paso.
function Predict.special(self: Predict)
	local step = self.state.tick
	if RunSim.special(self.state, step) then
		Net.fire("Special", step)
	end
end

function Predict.pull(self: Predict)
	local step = self.state.tick
	-- antes de tiempo no vale, pero tampoco se pierde: se puede volver a pulsar
	local ring = self.state.ring
	if ring and step * RunSim.STEP - ring >= Config.Pull.early and RunSim.pull(self.state, step) then
		Net.fire("Pull", step)
	end
end

local function take(self: Predict, id: number, knock: boolean): boolean
	for index, entry in self.pending do
		if entry.id == id and (entry.knock ~= nil) == knock then
			table.remove(self.pending, index)
			return true
		end
	end
	return false
end

--- Un lote del servidor sobre esta tirada. Devuelve cuánto se ha corrido lo que
--- se ve en el instante `clock` (para fundirlo).
function Predict.confirm(self: Predict, events: { Types.RunEvent }, clock: number): (number, number)
	local x0, z0 = RunSim.at(self.state, clock)
	for _, event in events do
		RunSim.correct(self.state, event.t, event.x, event.z)
		if damages(event.kind) then
			if not take(self, event.id, false) then
				Field.hurt(event.id, event.value)
			end
		elseif event.kind == KIND.Knock then
			if not take(self, event.id, true) then
				-- cayó sin que aquí se viera venir
				self.gone[event.id] = true
				Field.knock(event.id, true, 0, 1)
			end
		elseif event.kind == KIND.Crack and Field.hasShell(event.id) then
			Field.crack(event.id)
		end
	end
	local x1, z1 = RunSim.at(self.state, clock)
	return x0 - x1, z0 - z1
end

--- Lo que el servidor no ha confirmado a tiempo vuelve a como estaba, sin efectos.
--- Devuelve true cuando ya no queda nada por resolver.
function Predict.expire(self: Predict, clock: number): boolean
	local late = clock - CONFIRM - Config.Run.lag
	while self.pending[1] and self.pending[1].at < late do
		local entry = table.remove(self.pending, 1) :: Pending
		local animal = entry.knock
		if animal then
			self.gone[entry.id] = nil
			self.shadow[entry.id] = nil
			Field.restore(animal)
		else
			Field.hurt(entry.id, -entry.amount)
		end
	end
	return #self.pending == 0
end

return Predict
