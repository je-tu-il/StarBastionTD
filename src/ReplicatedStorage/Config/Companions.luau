--!strict
-- ReplicatedStorage/Config/Companions.luau
-- 12 compagnons repartis sur 3 raretes (Commun 65%, Rare 27%, Epique 8%),
-- tirage en Etoiles (40), doublon = compagnon plus fort, garantie Epique tous les 20 tirages.

export type CompanionRarity = "Commun" | "Rare" | "Epique"

export type CompanionBonus = {
	DamagePct: number?,
	RangePct: number?,
	SpeedPct: number?,
	GoldKillPct: number?,
	StartGoldPct: number?,
	CastleHpFlat: number?,
	StarPct: number?,
	XpPct: number?,
}

export type CompanionDef = {
	Id: string,
	NameFR: string,
	Rarity: CompanionRarity,
	DescFR: string,
	ModelName: string?,
	BodyColor: Color3,
	AccentColor: Color3,
	ShapeKind: "Slime" | "Orb" | "Cube" | "Fox" | "Bird" | "Dragon" | "Cat",
	Bonus: CompanionBonus,
}

local Companions = {}

Companions.DRAW_COST_STARS = 40
Companions.PITY_EPIC_THRESHOLD = 20
Companions.MAX_LEVEL = 10
Companions.DUPLICATE_BONUS_PER_LEVEL = 0.15 -- +15% par niveau supplementaire

Companions.ODDS = {
	Commun = 65,
	Rare = 27,
	Epique = 8,
}

Companions.RARITY_COLORS = {
	Commun = { Top = Color3.fromRGB(98, 206, 132), Bot = Color3.fromRGB(48, 162, 86) },
	Rare = { Top = Color3.fromRGB(92, 186, 255), Bot = Color3.fromRGB(44, 126, 224) },
	Epique = { Top = Color3.fromRGB(204, 114, 255), Bot = Color3.fromRGB(136, 52, 214) },
}

Companions.LIST = {
	-- === COMMUNS (5) ===
	{
		Id = "slime_buddy",
		NameFR = "Mini Slime",
		Rarity = "Commun",
		DescFR = "+6 % d'or de départ",
		ModelName = "PetSlime",
		BodyColor = Color3.fromRGB(108, 222, 114),
		AccentColor = Color3.fromRGB(232, 255, 224),
		ShapeKind = "Slime",
		Bonus = { StartGoldPct = 0.06 },
	},
	{
		Id = "spark_orb",
		NameFR = "Luciole Éclair",
		Rarity = "Commun",
		DescFR = "+4 % dégâts des tours",
		BodyColor = Color3.fromRGB(255, 216, 72),
		AccentColor = Color3.fromRGB(255, 246, 186),
		ShapeKind = "Orb",
		Bonus = { DamagePct = 0.04 },
	},
	{
		Id = "frost_cube",
		NameFR = "Glaçon Rieur",
		Rarity = "Commun",
		DescFR = "+4 % portée des tours",
		BodyColor = Color3.fromRGB(122, 216, 255),
		AccentColor = Color3.fromRGB(232, 248, 255),
		ShapeKind = "Cube",
		Bonus = { RangePct = 0.04 },
	},
	{
		Id = "pebble_golem",
		NameFR = "Petit Caillou",
		Rarity = "Commun",
		DescFR = "+8 PV au château",
		BodyColor = Color3.fromRGB(156, 162, 176),
		AccentColor = Color3.fromRGB(118, 194, 86),
		ShapeKind = "Cube",
		Bonus = { CastleHpFlat = 8 },
	},
	{
		Id = "coin_bird",
		NameFR = "Poussin Doré",
		Rarity = "Commun",
		DescFR = "+5 % d'or par ennemi",
		BodyColor = Color3.fromRGB(255, 196, 62),
		AccentColor = Color3.fromRGB(246, 128, 42),
		ShapeKind = "Bird",
		Bonus = { GoldKillPct = 0.05 },
	},

	-- === RARES (4) ===
	{
		Id = "star_fox",
		NameFR = "Renard Stellaire",
		Rarity = "Rare",
		DescFR = "+7 % dégâts des tours",
		ModelName = "PetFox",
		BodyColor = Color3.fromRGB(246, 138, 52),
		AccentColor = Color3.fromRGB(255, 238, 206),
		ShapeKind = "Fox",
		Bonus = { DamagePct = 0.07 },
	},
	{
		Id = "emerald_slime",
		NameFR = "Slime Émeraude",
		Rarity = "Rare",
		DescFR = "+8 % d'or par ennemi",
		ModelName = "PetSlime",
		BodyColor = Color3.fromRGB(58, 206, 136),
		AccentColor = Color3.fromRGB(214, 255, 232),
		ShapeKind = "Slime",
		Bonus = { GoldKillPct = 0.08 },
	},
	{
		Id = "crystal_owl",
		NameFR = "Hibou Cristal",
		Rarity = "Rare",
		DescFR = "+7 % portée des tours",
		BodyColor = Color3.fromRGB(108, 186, 252),
		AccentColor = Color3.fromRGB(238, 246, 255),
		ShapeKind = "Bird",
		Bonus = { RangePct = 0.07 },
	},
	{
		Id = "iron_beetle",
		NameFR = "Scarabée Blindé",
		Rarity = "Rare",
		DescFR = "+14 PV au château",
		BodyColor = Color3.fromRGB(92, 128, 186),
		AccentColor = Color3.fromRGB(252, 204, 72),
		ShapeKind = "Cube",
		Bonus = { CastleHpFlat = 14 },
	},

	-- === EPIQUES (3) ===
	{
		Id = "astro_dragon",
		NameFR = "Dragon Astral",
		Rarity = "Epique",
		DescFR = "+10 % dégâts et +6 % portée",
		ModelName = "PetDragon",
		BodyColor = Color3.fromRGB(168, 86, 242),
		AccentColor = Color3.fromRGB(255, 214, 72),
		ShapeKind = "Dragon",
		Bonus = { DamagePct = 0.10, RangePct = 0.06 },
	},
	{
		Id = "solar_phoenix",
		NameFR = "Phénix Solaire",
		Rarity = "Epique",
		DescFR = "+10 % or et +12 % Étoiles",
		BodyColor = Color3.fromRGB(252, 114, 52),
		AccentColor = Color3.fromRGB(255, 224, 78),
		ShapeKind = "Bird",
		Bonus = { GoldKillPct = 0.10, StarPct = 0.12 },
	},
	{
		Id = "chronos_cat",
		NameFR = "Chat Chronos",
		Rarity = "Epique",
		DescFR = "+8 % cadence et +12 % XP",
		BodyColor = Color3.fromRGB(122, 142, 248),
		AccentColor = Color3.fromRGB(255, 228, 118),
		ShapeKind = "Cat",
		Bonus = { SpeedPct = 0.08, XpPct = 0.12 },
	},
} :: { CompanionDef }

Companions.BY_ID = {} :: { [string]: CompanionDef }
Companions.BY_RARITY = {
	Commun = {} :: { CompanionDef },
	Rare = {} :: { CompanionDef },
	Epique = {} :: { CompanionDef },
}
for _, c in ipairs(Companions.LIST) do
	Companions.BY_ID[c.Id] = c
	table.insert(Companions.BY_RARITY[c.Rarity], c)
end

function Companions.GetLevelScale(level: number): number
	local l = math.clamp(math.floor(level), 1, Companions.MAX_LEVEL)
	return 1 + (l - 1) * Companions.DUPLICATE_BONUS_PER_LEVEL
end

function Companions.GetScaledBonus(compId: string?, level: number): CompanionBonus
	if not compId then
		return {}
	end
	local def = Companions.BY_ID[compId]
	if not def then
		return {}
	end
	local mult = Companions.GetLevelScale(level)
	local b = def.Bonus
	return {
		DamagePct = if b.DamagePct then b.DamagePct * mult else nil,
		RangePct = if b.RangePct then b.RangePct * mult else nil,
		SpeedPct = if b.SpeedPct then b.SpeedPct * mult else nil,
		GoldKillPct = if b.GoldKillPct then b.GoldKillPct * mult else nil,
		StartGoldPct = if b.StartGoldPct then b.StartGoldPct * mult else nil,
		CastleHpFlat = if b.CastleHpFlat then math.floor(b.CastleHpFlat * mult + 0.5) else nil,
		StarPct = if b.StarPct then b.StarPct * mult else nil,
		XpPct = if b.XpPct then b.XpPct * mult else nil,
	}
end

-- Tirage pur avec garantie Epique tous les 20 tirages (pityCount = nombre de tirages depuis le dernier Epique)
function Companions.RollDraw(pityCount: number, rollUnit1: number, rollUnit2: number): (CompanionDef, number)
	local nextPity = pityCount + 1
	local rarity: CompanionRarity
	if nextPity >= Companions.PITY_EPIC_THRESHOLD then
		rarity = "Epique"
	else
		local pct = math.clamp(rollUnit1, 0, 0.999999) * 100
		if pct < Companions.ODDS.Epique then
			rarity = "Epique"
		elseif pct < (Companions.ODDS.Epique + Companions.ODDS.Rare) then
			rarity = "Rare"
		else
			rarity = "Commun"
		end
	end

	local pool = Companions.BY_RARITY[rarity]
	local idx = math.clamp(math.floor(math.clamp(rollUnit2, 0, 0.999999) * #pool) + 1, 1, #pool)
	local picked = pool[idx]
	local newPity = if rarity == "Epique" then 0 else nextPity
	return picked, newPity
end

return Companions
