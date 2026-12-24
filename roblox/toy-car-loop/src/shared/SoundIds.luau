--!strict
--[[
	Generado por herramientas/sonido.py: no se edita a mano. Los identificadores los pone
	quien publica, al subir audio/*.ogg; mientras valgan 0 suena la reserva de Roblox que
	indica init.client. `regions` es el tramo de cada efecto dentro de efectos.ogg.
]]
return {
	sfx = 0,
	music = 0,
	nyx = 0,
	regions = {
		click = NumberRange.new(0.096, 0.155),
		deny = NumberRange.new(0.346, 0.792),
		open = NumberRange.new(0.946, 1.296),
		reward = NumberRange.new(1.496, 2.465),
		upgrade = NumberRange.new(2.646, 2.94),
		cash = NumberRange.new(3.096, 3.397),
		reveal = NumberRange.new(3.596, 4.657),
		jackpot = NumberRange.new(4.846, 6.921),
		equip = NumberRange.new(7.096, 7.374),
		perfect = NumberRange.new(7.546, 8.28),
		weather = NumberRange.new(8.446, 10.646),
		nyx = NumberRange.new(10.796, 12.35),
		rage = NumberRange.new(12.546, 13.611),
		gate = NumberRange.new(13.796, 14.158),
		lap = NumberRange.new(14.346, 14.749),
		turbo = NumberRange.new(14.946, 16.044),
		burn = NumberRange.new(16.196, 17.203),
		buy = NumberRange.new(17.396, 18.01),
		horn = NumberRange.new(18.196, 18.703),
		place = NumberRange.new(18.896, 19.163),
		swap = NumberRange.new(19.346, 19.75),
		boost = NumberRange.new(19.946, 20.633),
		oil = NumberRange.new(20.796, 21.671),
		count = NumberRange.new(21.846, 22.26),
		go = NumberRange.new(22.446, 23.299),
		finish = NumberRange.new(23.496, 25.476),
		ride = NumberRange.new(25.646, 26.349),
	} :: { [string]: NumberRange },
}
