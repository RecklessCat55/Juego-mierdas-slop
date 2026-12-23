--!strict
--[[ Las 12 zonas: nombre, emoji y paleta. El decorado sale de `props` (ver World). ]]

export type Zone = {
	id: string,
	icon: string,
	ground: Color3,
	ground2: Color3,
	edge: Color3,
	wall: Color3,
	wall2: Color3,
	props: { string },
}

local function c(hex: string): Color3
	return Color3.fromHex(hex)
end

local Zones: { Zone } = {
	{
		id = "meadow", icon = "🌼",
		ground = c("7ED957"), ground2 = c("6CCB47"), edge = c("4DA338"), wall = c("C98B4B"), wall2 = c("8F5B2C"),
		props = { "tree", "flower", "flower", "bush", "hay" },
	},
	{
		id = "forest", icon = "🌲",
		ground = c("4FB04A"), ground2 = c("43A03F"), edge = c("2E7A34"), wall = c("7C5A3A"), wall2 = c("553B24"),
		props = { "pine", "pine", "mushroom", "log", "rock" },
	},
	{
		id = "beach", icon = "🏖️",
		ground = c("FFE29A"), ground2 = c("FAD67F"), edge = c("35C7F0"), wall = c("FF8A5B"), wall2 = c("E8603A"),
		props = { "palm", "umbrella", "shell", "sandcastle", "palm" },
	},
	{
		id = "desert", icon = "🌵",
		ground = c("F2B75E"), ground2 = c("E8A74B"), edge = c("C97F33"), wall = c("D9713C"), wall2 = c("A84E28"),
		props = { "cactus", "cactus", "mesa", "bones", "rock" },
	},
	{
		id = "jungle", icon = "🌴",
		ground = c("35A65A"), ground2 = c("2C9650"), edge = c("1C6B3C"), wall = c("5E8C3A"), wall2 = c("3E6424"),
		props = { "jungletree", "palm", "fern", "totem", "bush" },
	},
	{
		id = "savanna", icon = "🦁",
		ground = c("E3C04F"), ground2 = c("D8B241"), edge = c("A9852B"), wall = c("B8672F"), wall2 = c("84451C"),
		props = { "acacia", "acacia", "grass", "termite", "rock" },
	},
	{
		id = "snow", icon = "❄️",
		ground = c("EAF6FF"), ground2 = c("D8ECFB"), edge = c("9CCBEE"), wall = c("8FD3FF"), wall2 = c("5AAFE6"),
		props = { "snowpine", "snowman", "ice", "snowpine", "igloo" },
	},
	{
		id = "swamp", icon = "🐊",
		ground = c("6E8F4A"), ground2 = c("60803F"), edge = c("3F5A34"), wall = c("6B5B3E"), wall2 = c("483C27"),
		props = { "willow", "lily", "mushroom", "log", "reeds" },
	},
	{
		id = "candy", icon = "🍭",
		ground = c("FFB3DE"), ground2 = c("FF9ED3"), edge = c("FF6FB8"), wall = c("FFF1F8"), wall2 = c("FF5FA8"),
		props = { "lollipop", "candycane", "donut", "gumdrop", "lollipop" },
	},
	{
		id = "volcano", icon = "🌋",
		ground = c("4A3B42"), ground2 = c("3F3138"), edge = c("FF5A1F"), wall = c("2E2329"), wall2 = c("FF7A2E"),
		props = { "volcano", "lavarock", "burnttree", "lavarock", "crystalred" },
	},
	{
		id = "space", icon = "🚀",
		ground = c("6C63B8"), ground2 = c("5C53A8"), edge = c("38307C"), wall = c("B9C4E8"), wall2 = c("6FE3FF"),
		props = { "planet", "crater", "rocket", "antenna", "crystalblue" },
	},
	{
		id = "void", icon = "🌌",
		ground = c("2A1F4E"), ground2 = c("231942"), edge = c("B04CFF"), wall = c("1A1233"), wall2 = c("FF4CF0"),
		props = { "monolith", "crystalpurple", "eye", "floatrock", "crystalpurple" },
	},
}

return Zones
