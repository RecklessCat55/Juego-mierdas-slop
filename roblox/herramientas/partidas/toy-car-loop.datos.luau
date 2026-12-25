--!nocheck
--[[ Lo que las partidas comunes necesitan saber de este juego. ]]
return {
	ventanas = { "shop", "quests", "gifts", "daily", "settings", "index", "tracks", "rebirth", "perks", "offline" },
	gemas = "gems_s",
	codigo = "RELEASE",
	codigoGemas = 20,
	--- lo que puede ganar alguien en un rato sin hacer trampas (el premio diario da 500)
	dineroNormal = 1500,
	validas = {
		Upgrade = { "engine", true },
		AddGate = { "mult" },
		SwapGates = { 1, 2 },
		BuyCar = { 1 },
		Pedal = { true, 0.5 },
		SetSetting = { "music", true },
	},
}
