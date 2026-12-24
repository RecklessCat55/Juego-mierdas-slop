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
		deny = NumberRange.new(0.346, 0.812),
		open = NumberRange.new(0.996, 1.364),
		reward = NumberRange.new(1.546, 2.49),
		upgrade = NumberRange.new(2.646, 2.966),
		cash = NumberRange.new(3.146, 3.447),
		reveal = NumberRange.new(3.646, 4.686),
		jackpot = NumberRange.new(4.846, 6.903),
		equip = NumberRange.new(7.096, 7.367),
		perfect = NumberRange.new(7.546, 8.236),
		weather = NumberRange.new(8.396, 10.626),
		nyx = NumberRange.new(10.796, 12.35),
		rage = NumberRange.new(12.546, 13.611),
		launch = NumberRange.new(13.796, 14.45),
		charge = NumberRange.new(14.646, 15.639),
		hit = NumberRange.new(15.796, 15.921),
		crit = NumberRange.new(16.096, 16.47),
		knock = NumberRange.new(16.646, 17.243),
		wall = NumberRange.new(17.396, 17.6),
		["break"] = NumberRange.new(17.796, 19.041),
		zap = NumberRange.new(19.196, 19.483),
		revive = NumberRange.new(19.646, 20.561),
		fall = NumberRange.new(20.746, 21.823),
		target = NumberRange.new(21.996, 22.324),
		mutate = NumberRange.new(22.496, 23.98),
		thunder = NumberRange.new(24.146, 26.436),
		read = NumberRange.new(26.596, 27.439),
	} :: { [string]: NumberRange },
}
