--!strict
-- ReplicatedStorage/Config/Towers.luau
-- Catalogue des 6 Tours (Niv. 1 -> 4) et des 6 Traits de Reroll

export type TowerLevelDef = {
	Damage: number,
	Range: number,
	Cooldown: number,
	UpgradeCost: number,
	SplashRadius: number?,
	SlowFactor: number?, -- ex: 0.35 = -35% vitesse
	SlowDuration: number?,
	ChainCount: number?,
	WaveIncome: number?,
}

export type TowerDef = {
	Id: string,
	Order: number,
	NameFR: string,
	NameEN: string,
	RoleFR: string,
	RoleEN: string,
	UnlockGems: number,
	PlaceCost: number,
	PrimaryColor: Color3,
	AccentColor: Color3,
	AttackKind: "Laser" | "Frost" | "Mortar" | "Tesla" | "Farm" | "Railgun",
	CustomModelName: string?,
	Levels: { TowerLevelDef },
}

export type TraitDef = {
	Id: string,
	NameFR: string,
	NameEN: string,
	Weight: number,
	DamageMult: number,
	RangeMult: number,
	FireRateMult: number, -- > 1 = tire plus vite
	IncomeMult: number,
	Color: Color3,
}

local Towers = {}

Towers.TRAIT_REROLL_COST = 45

Towers.TRAITS = {
	{
		Id = "none",
		NameFR = "Aucun",
		NameEN = "None",
		Weight = 0,
		DamageMult = 1.0,
		RangeMult = 1.0,
		FireRateMult = 1.0,
		IncomeMult = 1.0,
		Color = Color3.fromRGB(148, 163, 184),
	},
	{
		Id = "swift",
		NameFR = "Rapide (+18% Cadence)",
		NameEN = "Swift (+18% Fire Rate)",
		Weight = 32,
		DamageMult = 1.0,
		RangeMult = 1.0,
		FireRateMult = 1.18,
		IncomeMult = 1.0,
		Color = Color3.fromRGB(56, 189, 248),
	},
	{
		Id = "deadly",
		NameFR = "Létal (+22% Dégâts)",
		NameEN = "Deadly (+22% Damage)",
		Weight = 28,
		DamageMult = 1.22,
		RangeMult = 1.0,
		FireRateMult = 1.0,
		IncomeMult = 1.0,
		Color = Color3.fromRGB(239, 68, 68),
	},
	{
		Id = "sniper",
		NameFR = "Sniper (+25% Portée)",
		NameEN = "Sniper (+25% Range)",
		Weight = 22,
		DamageMult = 1.05,
		RangeMult = 1.25,
		FireRateMult = 1.0,
		IncomeMult = 1.0,
		Color = Color3.fromRGB(74, 222, 128),
	},
	{
		Id = "golden",
		NameFR = "Doré (+25% Or & +12% DMG)",
		NameEN = "Golden (+25% Gold & +12% DMG)",
		Weight = 13,
		DamageMult = 1.12,
		RangeMult = 1.05,
		FireRateMult = 1.05,
		IncomeMult = 1.25,
		Color = Color3.fromRGB(250, 204, 21),
	},
	{
		Id = "overlord",
		NameFR = "★ MYTHIQUE (+35% DMG, +15% All)",
		NameEN = "★ OVERLORD (+35% DMG, +15% All)",
		Weight = 5,
		DamageMult = 1.35,
		RangeMult = 1.15,
		FireRateMult = 1.15,
		IncomeMult = 1.20,
		Color = Color3.fromRGB(244, 63, 94),
	},
} :: { TraitDef }

Towers.TRAITS_BY_ID = {} :: { [string]: TraitDef }
for _, tr in ipairs(Towers.TRAITS) do
	Towers.TRAITS_BY_ID[tr.Id] = tr
end

Towers.LIST = {
	{
		Id = "laser_turret",
		Order = 1,
		NameFR = "Tourelle Laser",
		NameEN = "Laser Turret",
		RoleFR = "Tir rapide précis",
		RoleEN = "Fast precision laser",
		UnlockGems = 0,
		PlaceCost = 100,
		PrimaryColor = Color3.fromRGB(34, 211, 238),
		AccentColor = Color3.fromRGB(224, 242, 254),
		AttackKind = "Laser",
		CustomModelName = "LaserTurret",
		Levels = {
			{ Damage = 16, Range = 26, Cooldown = 0.65, UpgradeCost = 0 },
			{ Damage = 30, Range = 30, Cooldown = 0.56, UpgradeCost = 140 },
			{ Damage = 56, Range = 34, Cooldown = 0.48, UpgradeCost = 260 },
			{ Damage = 105, Range = 39, Cooldown = 0.38, UpgradeCost = 480 },
		},
	},
	{
		Id = "frost_spire",
		Order = 2,
		NameFR = "Flèche de Givre",
		NameEN = "Frost Spire",
		RoleFR = "Ralentit en zone (Chill)",
		RoleEN = "AoE frost slow",
		UnlockGems = 0,
		PlaceCost = 130,
		PrimaryColor = Color3.fromRGB(96, 165, 250),
		AccentColor = Color3.fromRGB(219, 234, 254),
		AttackKind = "Frost",
		CustomModelName = "FrostTower",
		Levels = {
			{ Damage = 10, Range = 22, Cooldown = 1.25, UpgradeCost = 0, SplashRadius = 11, SlowFactor = 0.35, SlowDuration = 2.6 },
			{ Damage = 18, Range = 25, Cooldown = 1.15, UpgradeCost = 160, SplashRadius = 13, SlowFactor = 0.42, SlowDuration = 3.0 },
			{ Damage = 32, Range = 28, Cooldown = 1.00, UpgradeCost = 290, SplashRadius = 15, SlowFactor = 0.48, SlowDuration = 3.4 },
			{ Damage = 58, Range = 32, Cooldown = 0.88, UpgradeCost = 520, SplashRadius = 17, SlowFactor = 0.55, SlowDuration = 4.0 },
		},
	},
	{
		Id = "mortar_cannon",
		Order = 3,
		NameFR = "Canon Mortier",
		NameEN = "Mortar Cannon",
		RoleFR = "Explosions de zone (AoE)",
		RoleEN = "Heavy AoE blasts",
		UnlockGems = 150,
		PlaceCost = 190,
		PrimaryColor = Color3.fromRGB(249, 115, 22),
		AccentColor = Color3.fromRGB(250, 204, 21),
		AttackKind = "Mortar",
		CustomModelName = "MortarCannon",
		Levels = {
			{ Damage = 42, Range = 32, Cooldown = 1.9, UpgradeCost = 0, SplashRadius = 11 },
			{ Damage = 78, Range = 36, Cooldown = 1.75, UpgradeCost = 220, SplashRadius = 13 },
			{ Damage = 140, Range = 40, Cooldown = 1.55, UpgradeCost = 390, SplashRadius = 15 },
			{ Damage = 260, Range = 45, Cooldown = 1.35, UpgradeCost = 680, SplashRadius = 17 },
		},
	},
	{
		Id = "tesla_coil",
		Order = 4,
		NameFR = "Bobine Tesla",
		NameEN = "Tesla Coil",
		RoleFR = "Éclairs en chaîne (3-6 cibles)",
		RoleEN = "Chain lightning (3-6 hits)",
		UnlockGems = 350,
		PlaceCost = 240,
		PrimaryColor = Color3.fromRGB(168, 85, 247),
		AccentColor = Color3.fromRGB(233, 213, 255),
		AttackKind = "Tesla",
		Levels = {
			{ Damage = 24, Range = 24, Cooldown = 0.95, UpgradeCost = 0, ChainCount = 3 },
			{ Damage = 44, Range = 27, Cooldown = 0.85, UpgradeCost = 260, ChainCount = 4 },
			{ Damage = 80, Range = 30, Cooldown = 0.75, UpgradeCost = 450, ChainCount = 5 },
			{ Damage = 145, Range = 34, Cooldown = 0.65, UpgradeCost = 760, ChainCount = 6 },
		},
	},
	{
		Id = "star_farm",
		Order = 5,
		NameFR = "Réacteur Solaire",
		NameEN = "Star Farm",
		RoleFR = "Génère de l'Or chaque vague",
		RoleEN = "Generates bonus Gold / wave",
		UnlockGems = 450,
		PlaceCost = 200,
		PrimaryColor = Color3.fromRGB(250, 204, 21),
		AccentColor = Color3.fromRGB(254, 249, 195),
		AttackKind = "Farm",
		Levels = {
			{ Damage = 0, Range = 10, Cooldown = 99, UpgradeCost = 0, WaveIncome = 90 },
			{ Damage = 0, Range = 10, Cooldown = 99, UpgradeCost = 220, WaveIncome = 190 },
			{ Damage = 0, Range = 10, Cooldown = 99, UpgradeCost = 400, WaveIncome = 360 },
			{ Damage = 0, Range = 10, Cooldown = 99, UpgradeCost = 720, WaveIncome = 680 },
		},
	},
	{
		Id = "void_railgun",
		Order = 6,
		NameFR = "Canon Railgun Néant",
		NameEN = "Void Railgun",
		RoleFR = "Rayon anti-Boss dévastateur",
		RoleEN = "Massive anti-Boss beam",
		UnlockGems = 900,
		PlaceCost = 380,
		PrimaryColor = Color3.fromRGB(244, 63, 94),
		AccentColor = Color3.fromRGB(56, 189, 248),
		AttackKind = "Railgun",
		CustomModelName = "LaserTurret",
		Levels = {
			{ Damage = 135, Range = 42, Cooldown = 2.1, UpgradeCost = 0 },
			{ Damage = 250, Range = 47, Cooldown = 1.85, UpgradeCost = 380 },
			{ Damage = 460, Range = 52, Cooldown = 1.65, UpgradeCost = 650 },
			{ Damage = 880, Range = 60, Cooldown = 1.40, UpgradeCost = 1100 },
		},
	},
} :: { TowerDef }

Towers.BY_ID = {} :: { [string]: TowerDef }
for _, tDef in ipairs(Towers.LIST) do
	Towers.BY_ID[tDef.Id] = tDef
end

function Towers.GetEffectiveStats(towerId: string, level: number, traitId: string?): (number, number, number, number)
	local def = Towers.BY_ID[towerId]
	if not def then
		return 0, 10, 1, 0
	end
	local lvlDef = def.Levels[math.clamp(level, 1, #def.Levels)]
	local trait = Towers.TRAITS_BY_ID[traitId or "none"] or Towers.TRAITS_BY_ID.none

	local dmg = math.floor(lvlDef.Damage * trait.DamageMult)
	local rng = lvlDef.Range * trait.RangeMult
	local cd = math.max(0.15, lvlDef.Cooldown / trait.FireRateMult)
	local income = math.floor((lvlDef.WaveIncome or 0) * trait.IncomeMult)
	return dmg, rng, cd, income
end

return Towers
