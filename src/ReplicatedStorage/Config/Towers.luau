--!strict
-- ReplicatedStorage/Config/Towers.luau
-- Catalogue des 8 tours de StarBastionTD (4 de depart + 4 a debloquer en Etoiles), Niv. 1 -> 4.

export type TowerLevelDef = {
	Damage: number,
	Range: number,
	Cooldown: number,
	UpgradeCost: number,
	SplashRadius: number?,
	SlowFactor: number?,
	SlowDuration: number?,
	ChainCount: number?,
	PoisonDps: number?,
	PoisonDuration: number?,
	GoldPerWave: number?,
	BuffDamagePct: number?,
	BuffRangePct: number?,
}

export type TowerDef = {
	Id: string,
	Order: number,
	NameFR: string,
	ShortNameFR: string,
	RoleFR: string,
	PlaceCost: number,
	StarCost: number,
	MaxCount: number?,
	DefaultTargetMode: ("First" | "Strongest" | "Closest")?,
	PrimaryColor: Color3,
	AccentColor: Color3,
	CardTopColor: Color3,
	CardBotColor: Color3,
	AttackKind: "Laser" | "Frost" | "Mortar" | "Tesla" | "Sniper" | "Poison" | "Farm" | "Banner",
	ModelName: string,
	SoundName: string,
	Levels: { TowerLevelDef },
}

local Towers = {}

Towers.STARTER_IDS = { "laser_turret", "frost_spire", "mortar_cannon", "tesla_coil" }

Towers.LIST = {
	{
		Id = "laser_turret",
		Order = 1,
		NameFR = "Tourelle Laser",
		ShortNameFR = "Laser",
		RoleFR = "Tir rapide et précis",
		PlaceCost = 100,
		StarCost = 0,
		PrimaryColor = Color3.fromRGB(56, 168, 248),
		AccentColor = Color3.fromRGB(238, 246, 255),
		CardTopColor = Color3.fromRGB(82, 192, 255),
		CardBotColor = Color3.fromRGB(36, 136, 232),
		AttackKind = "Laser",
		ModelName = "TowerLaser",
		SoundName = "Laser",
		Levels = {
			{ Damage = 24, Range = 32, Cooldown = 0.50, UpgradeCost = 0 },
			{ Damage = 44, Range = 36, Cooldown = 0.44, UpgradeCost = 110 },
			{ Damage = 80, Range = 40, Cooldown = 0.38, UpgradeCost = 210 },
			{ Damage = 145, Range = 44, Cooldown = 0.32, UpgradeCost = 380 },
		},
	},
	{
		Id = "frost_spire",
		Order = 2,
		NameFR = "Tour de Givre",
		ShortNameFR = "Givre",
		RoleFR = "Ralentit en zone",
		PlaceCost = 130,
		StarCost = 0,
		PrimaryColor = Color3.fromRGB(112, 206, 252),
		AccentColor = Color3.fromRGB(236, 248, 255),
		CardTopColor = Color3.fromRGB(116, 214, 255),
		CardBotColor = Color3.fromRGB(58, 164, 224),
		AttackKind = "Frost",
		ModelName = "TowerFrost",
		SoundName = "Frost",
		Levels = {
			{ Damage = 16, Range = 29, Cooldown = 0.95, UpgradeCost = 0, SplashRadius = 12, SlowFactor = 0.40, SlowDuration = 3.0 },
			{ Damage = 30, Range = 33, Cooldown = 0.85, UpgradeCost = 130, SplashRadius = 14, SlowFactor = 0.46, SlowDuration = 3.4 },
			{ Damage = 54, Range = 37, Cooldown = 0.76, UpgradeCost = 240, SplashRadius = 16, SlowFactor = 0.52, SlowDuration = 3.8 },
			{ Damage = 95, Range = 41, Cooldown = 0.66, UpgradeCost = 420, SplashRadius = 18, SlowFactor = 0.58, SlowDuration = 4.2 },
		},
	},
	{
		Id = "mortar_cannon",
		Order = 3,
		NameFR = "Canon Mortier",
		ShortNameFR = "Mortier",
		RoleFR = "Explosions de zone",
		PlaceCost = 180,
		StarCost = 0,
		PrimaryColor = Color3.fromRGB(246, 138, 42),
		AccentColor = Color3.fromRGB(255, 216, 92),
		CardTopColor = Color3.fromRGB(255, 184, 64),
		CardBotColor = Color3.fromRGB(236, 126, 28),
		AttackKind = "Mortar",
		ModelName = "TowerMortar",
		SoundName = "Mortar",
		Levels = {
			{ Damage = 56, Range = 38, Cooldown = 1.55, UpgradeCost = 0, SplashRadius = 13 },
			{ Damage = 104, Range = 42, Cooldown = 1.42, UpgradeCost = 190, SplashRadius = 15 },
			{ Damage = 185, Range = 46, Cooldown = 1.28, UpgradeCost = 340, SplashRadius = 17 },
			{ Damage = 330, Range = 50, Cooldown = 1.15, UpgradeCost = 580, SplashRadius = 19 },
		},
	},
	{
		Id = "tesla_coil",
		Order = 4,
		NameFR = "Bobine Tesla",
		ShortNameFR = "Tesla",
		RoleFR = "Éclairs en chaîne",
		PlaceCost = 240,
		StarCost = 0,
		PrimaryColor = Color3.fromRGB(168, 92, 242),
		AccentColor = Color3.fromRGB(255, 218, 72),
		CardTopColor = Color3.fromRGB(196, 124, 255),
		CardBotColor = Color3.fromRGB(138, 66, 218),
		AttackKind = "Tesla",
		ModelName = "TowerTesla",
		SoundName = "Tesla",
		Levels = {
			{ Damage = 34, Range = 31, Cooldown = 0.78, UpgradeCost = 0, ChainCount = 3 },
			{ Damage = 62, Range = 35, Cooldown = 0.70, UpgradeCost = 230, ChainCount = 4 },
			{ Damage = 110, Range = 39, Cooldown = 0.62, UpgradeCost = 400, ChainCount = 5 },
			{ Damage = 195, Range = 43, Cooldown = 0.54, UpgradeCost = 660, ChainCount = 6 },
		},
	},
	-- === 4 NOUVELLES TOURS A DEBLOQUER EN ETOILES ===
	{
		Id = "sniper_tower",
		Order = 5,
		NameFR = "Tour Sniper",
		ShortNameFR = "Sniper",
		RoleFR = "Très longue portée, vise le plus fort",
		PlaceCost = 190,
		StarCost = 65,
		DefaultTargetMode = "Strongest",
		PrimaryColor = Color3.fromRGB(78, 152, 92),
		AccentColor = Color3.fromRGB(246, 212, 96),
		CardTopColor = Color3.fromRGB(112, 204, 124),
		CardBotColor = Color3.fromRGB(52, 138, 72),
		AttackKind = "Sniper",
		ModelName = "TowerSniper",
		SoundName = "Laser",
		Levels = {
			{ Damage = 82, Range = 58, Cooldown = 1.85, UpgradeCost = 0 },
			{ Damage = 155, Range = 66, Cooldown = 1.68, UpgradeCost = 190 },
			{ Damage = 285, Range = 74, Cooldown = 1.50, UpgradeCost = 350 },
			{ Damage = 520, Range = 84, Cooldown = 1.32, UpgradeCost = 600 },
		},
	},
	{
		Id = "poison_alchemist",
		Order = 6,
		NameFR = "Tour Poison",
		ShortNameFR = "Poison",
		RoleFR = "Venin cumulable dans la durée",
		PlaceCost = 160,
		StarCost = 85,
		PrimaryColor = Color3.fromRGB(108, 212, 72),
		AccentColor = Color3.fromRGB(172, 96, 224),
		CardTopColor = Color3.fromRGB(134, 228, 92),
		CardBotColor = Color3.fromRGB(64, 166, 54),
		AttackKind = "Poison",
		ModelName = "TowerPoison",
		SoundName = "Frost",
		Levels = {
			{ Damage = 14, Range = 31, Cooldown = 1.05, UpgradeCost = 0, SplashRadius = 10, PoisonDps = 14, PoisonDuration = 4.5 },
			{ Damage = 24, Range = 34, Cooldown = 0.96, UpgradeCost = 160, SplashRadius = 11.5, PoisonDps = 26, PoisonDuration = 5.0 },
			{ Damage = 42, Range = 38, Cooldown = 0.88, UpgradeCost = 290, SplashRadius = 13, PoisonDps = 48, PoisonDuration = 5.5 },
			{ Damage = 72, Range = 42, Cooldown = 0.78, UpgradeCost = 490, SplashRadius = 14.5, PoisonDps = 88, PoisonDuration = 6.0 },
		},
	},
	{
		Id = "gold_farm",
		Order = 7,
		NameFR = "Ferme Dorée",
		ShortNameFR = "Ferme",
		RoleFR = "Donne de l'or chaque vague (3 max)",
		PlaceCost = 210,
		StarCost = 110,
		MaxCount = 3,
		PrimaryColor = Color3.fromRGB(246, 198, 56),
		AccentColor = Color3.fromRGB(218, 76, 68),
		CardTopColor = Color3.fromRGB(255, 222, 82),
		CardBotColor = Color3.fromRGB(228, 160, 26),
		AttackKind = "Farm",
		ModelName = "TowerFarm",
		SoundName = "Coin",
		Levels = {
			{ Damage = 0, Range = 10, Cooldown = 99, UpgradeCost = 0, GoldPerWave = 85 },
			{ Damage = 0, Range = 10, Cooldown = 99, UpgradeCost = 220, GoldPerWave = 165 },
			{ Damage = 0, Range = 10, Cooldown = 99, UpgradeCost = 390, GoldPerWave = 295 },
			{ Damage = 0, Range = 10, Cooldown = 99, UpgradeCost = 650, GoldPerWave = 490 },
		},
	},
	{
		Id = "war_banner",
		Order = 8,
		NameFR = "Étendard Royal",
		ShortNameFR = "Étendard",
		RoleFR = "Renforce les tours voisines",
		PlaceCost = 220,
		StarCost = 140,
		PrimaryColor = Color3.fromRGB(232, 68, 86),
		AccentColor = Color3.fromRGB(255, 214, 72),
		CardTopColor = Color3.fromRGB(252, 102, 118),
		CardBotColor = Color3.fromRGB(198, 44, 66),
		AttackKind = "Banner",
		ModelName = "TowerBanner",
		SoundName = "Upgrade",
		Levels = {
			{ Damage = 0, Range = 22, Cooldown = 99, UpgradeCost = 0, BuffDamagePct = 0.20, BuffRangePct = 0.10 },
			{ Damage = 0, Range = 25, Cooldown = 99, UpgradeCost = 210, BuffDamagePct = 0.30, BuffRangePct = 0.14 },
			{ Damage = 0, Range = 29, Cooldown = 99, UpgradeCost = 360, BuffDamagePct = 0.42, BuffRangePct = 0.18 },
			{ Damage = 0, Range = 34, Cooldown = 99, UpgradeCost = 580, BuffDamagePct = 0.56, BuffRangePct = 0.24 },
		},
	},
} :: { TowerDef }

Towers.BY_ID = {} :: { [string]: TowerDef }
for _, tDef in ipairs(Towers.LIST) do
	Towers.BY_ID[tDef.Id] = tDef
end

local overCache: { [string]: TowerLevelDef } = {}

function Towers.GetLevelStats(towerId: string, level: number): TowerLevelDef?
	local def = Towers.BY_ID[towerId]
	if not def then
		return nil
	end
	local maxLevel = #def.Levels
	if level <= maxLevel then
		return def.Levels[math.max(1, level)]
	end
	-- Surcharge (mode infini) : degats x1,25 par niveau au-dela du 4e
	local key = towerId .. level
	local cached = overCache[key]
	if not cached then
		local over = level - maxLevel
		cached = table.clone(def.Levels[maxLevel])
		cached.Damage = math.floor(cached.Damage * 1.25 ^ over + 0.5)
		if cached.PoisonDps then
			cached.PoisonDps = math.floor(cached.PoisonDps * 1.25 ^ over + 0.5)
		end
		if cached.GoldPerWave then
			cached.GoldPerWave = math.floor(cached.GoldPerWave * (1 + 0.15 * over))
		end
		if cached.BuffDamagePct then
			cached.BuffDamagePct += 0.08 * over
		end
		overCache[key] = cached
	end
	return cached
end

-- Cout de l'amelioration suivante, ou nil si la tour est au maximum (surcharge reservee au mode infini)
function Towers.GetUpgradeCost(towerId: string, level: number, isEndless: boolean): number?
	local def = Towers.BY_ID[towerId]
	if not def then
		return nil
	end
	local maxLevel = #def.Levels
	if level < maxLevel then
		return def.Levels[level + 1].UpgradeCost
	elseif isEndless then
		return math.floor(def.Levels[maxLevel].UpgradeCost * 1.45 ^ (level - maxLevel + 1))
	end
	return nil
end

return Towers
