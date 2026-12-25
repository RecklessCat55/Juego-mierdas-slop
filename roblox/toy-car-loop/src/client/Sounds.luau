--!strict
--[[
	Todos los sonidos del juego (sólo datos; los reproduce Kit/Sfx). Cada nombre tiene su tramo
	en el atlas (herramientas/sonido.py) y esta reserva con los archivos que trae el cliente,
	afinados con `volume` y `pitch`. Lo que tiene nota va sin `spread`.
]]

local Sfx = require(script.Parent.Kit.Sfx)

local S = "rbxasset://sounds/"

local list: { [string]: Sfx.Def } = {
	click = { builtin = S .. "volume_slider.ogg", volume = 0.4, pitch = 1.6, spread = 0 },
	deny = { builtin = S .. "ouch.ogg", volume = 0.25, pitch = 0.7 },
	open = { builtin = S .. "action_jump.mp3", volume = 0.3, pitch = 1.5, spread = 0 },
	reward = { builtin = S .. "action_get_up.mp3", volume = 0.7, pitch = 1.4, spread = 0 },
	upgrade = { builtin = S .. "action_jump.mp3", volume = 0.5, pitch = 1.2, spread = 0 },
	cash = {
		variants = {
			{ builtin = S .. "volume_slider.ogg", volume = 0.3, pitch = 2 },
			{ builtin = S .. "volume_slider.ogg", volume = 0.3, pitch = 2.4 },
			{
				builtin = S .. "volume_slider.ogg",
				volume = 0.25,
				pitch = 1.8,
				layers = { { builtin = S .. "volume_slider.ogg", volume = 0.2, pitch = 2.7, delay = 0.05 } },
			},
		},
	},
	reveal = { builtin = S .. "action_get_up.mp3", volume = 0.6, pitch = 1.3, spread = 0 },
	jackpot = { builtin = S .. "impact_water.mp3", volume = 0.6, spread = 0 },
	equip = { builtin = S .. "action_jump_land.mp3", volume = 0.5, pitch = 1.3 },
	perfect = { builtin = S .. "action_get_up.mp3", volume = 0.7, pitch = 1.7, spread = 0 },
	weather = { builtin = S .. "action_swim.mp3", volume = 0.3, pitch = 0.8 },
	nyx = { builtin = S .. "impact_explosion_03.mp3", volume = 0.6, pitch = 0.6, spread = 0 },
	rage = { builtin = S .. "impact_explosion_03.mp3", volume = 0.7, pitch = 0.7 },
	gate = {
		variants = {
			{ builtin = S .. "volume_slider.ogg", volume = 0.3, pitch = 1.3, spread = 0 },
			{
				builtin = S .. "volume_slider.ogg",
				volume = 0.3,
				pitch = 1.3,
				spread = 0,
				layers = { { builtin = S .. "volume_slider.ogg", volume = 0.12, pitch = 2.6, spread = 0 } },
			},
			{
				builtin = S .. "volume_slider.ogg",
				volume = 0.3,
				pitch = 1.3,
				spread = 0,
				layers = { { builtin = S .. "action_jump_land.mp3", volume = 0.12, pitch = 2.2, spread = 0.06 } },
			},
		},
	},
	lap = { builtin = S .. "action_get_up.mp3", volume = 0.25, pitch = 2, spread = 0 },
	turbo = { builtin = S .. "action_falling.ogg", volume = 0.3, pitch = 1.8, spread = 0.03 },
	burn = { builtin = S .. "impact_explosion_03.mp3", volume = 0.4, pitch = 1.3 },
	buy = { builtin = S .. "action_get_up.mp3", volume = 0.6, pitch = 1.1, spread = 0 },
	horn = { builtin = S .. "ouch.ogg", volume = 0.35, pitch = 1.8, spread = 0.02 },
	place = { builtin = S .. "action_jump_land.mp3", volume = 0.6, pitch = 1.1 },
	swap = { builtin = S .. "action_jump.mp3", volume = 0.45, pitch = 1.8, spread = 0 },
	boost = { builtin = S .. "action_jump.mp3", volume = 0.6, pitch = 0.8, spread = 0 },
	oil = { builtin = S .. "impact_water.mp3", volume = 0.4, pitch = 0.7 },
	count = { builtin = S .. "volume_slider.ogg", volume = 0.6, pitch = 1, spread = 0 },
	go = { builtin = S .. "volume_slider.ogg", volume = 0.8, pitch = 2, spread = 0 },
	finish = { builtin = S .. "action_get_up.mp3", volume = 0.8, pitch = 0.9, spread = 0 },
	ride = { builtin = S .. "action_swim.mp3", volume = 0.4, pitch = 1.4 },
}

--- el presentador: sólo existe grabado (atlas propio)
for _, what in { "combo", "multikill", "flawless", "highscore", "levelup", "powerup" } do
	list[`announce_{what}`] = {}
end

--- lo que va por debajo en la mezcla del atlas y de la biblioteca (los demás, a 1)
for name, volume in
	{
		click = 0.45,
		open = 0.6,
		deny = 0.6,
		cash = 0.55,
		gate = 0.6,
		lap = 0.6,
		count = 0.7,
		place = 0.8,
		swap = 0.6,
		ride = 0.6,
		burn = 0.7,
		horn = 0.7,
		weather = 0.4,
	} :: { [string]: number }
do
	list[name].mix = volume
end

list.cash.rise = true
list.jackpot.announce = "highscore"

return { list = list }
