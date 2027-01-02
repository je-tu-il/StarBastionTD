--!strict
-- ReplicatedStorage/Config/GameConfig.luau
-- Configuration globale de StarBastionTD : carte Prairie du Bastion, 4 ennemis,
-- 4 difficultes, 5 traits de vagues, 15 vagues + generation deterministe infinie (plafond 60 ennemis).

export type EnemyDef = {
	Id: string,
	NameFR: string,
	BaseHealth: number,
	Speed: number,
	GoldReward: number,
	ScoreValue: number,
	CoreDamage: number,
	ModelName: string,
	Height: number,
	Color: Color3,
	AccentColor: Color3,
	WalkStyle: "Hop" | "Run" | "Stomp",
	IsBoss: boolean?,
}

export type WaveGroup = {
	EnemyId: string,
	Count: number,
	Interval: number,
}

export type WaveTraitDef = {
	Id: string,
	NameFR: string,
	DescFR: string,
	BadgeColor: Color3,
	SpeedMult: number,
	HpMult: number,
	GoldMult: number,
	ScoreMult: number,
	CountMult: number,
	IntervalMult: number,
	LaserDamageMult: number,
	RegenPctPerSec: number,
}

export type WaveDef = {
	Wave: number,
	BonusGold: number,
	HasBoss: boolean?,
	TraitId: string?,
	HpMultiplier: number,
	SpeedMultiplier: number,
	Groups: { WaveGroup },
}

export type DifficultyDef = {
	Id: string,
	Order: number,
	NameFR: string,
	DescFR: string,
	ColorTop: Color3,
	ColorBot: Color3,
	HpMult: number,
	SpeedMult: number,
	StartGold: number,
	BaseHP: number,
	StarMult: number,
	ScoreMult: number,
	UnlockRequiredId: string?,
}

local GameConfig = {}

GameConfig.GAME_NAME = "StarBastionTD"
GameConfig.DATASTORE_NAME = "StarBastionTD_PlayerData_v2"
GameConfig.AUTOSAVE_INTERVAL = 90
GameConfig.MAX_ENEMIES_PER_WAVE = 60

GameConfig.MATCH = {
	StartGold = 250,
	BaseHealth = 100,
	MaxWaves = 15,
	MaxTowersPerPlayer = 18,
	MinTowerSpacing = 6.0,
	PathHalfWidth = 5.2,
	PadSnapRadius = 5.5,
	IslandRadius = 88,
	PlacementMaxRadius = 78,
	SellRefundRatio = 0.70,
	IntermissionSeconds = 15,
	CardPauseMinSeconds = 15,
}

-- Carte unique : Prairie du Bastion sur ile flottante lumineuse (surface Y = 0)
GameConfig.MAP = {
	Id = "bastion_meadow",
	NameFR = "Prairie du Bastion",
	GrassColor = Color3.fromRGB(118, 190, 82),
	DirtColor = Color3.fromRGB(150, 104, 66),
	PathColor = Color3.fromRGB(232, 205, 150),
	RockColor = Color3.fromRGB(150, 156, 170),
	SpawnPosition = Vector3.new(36, 0, 42),
	CastlePosition = Vector3.new(56, 0, 31),
	LeaderboardPosition = Vector3.new(48, 0, 52),
	PondPosition = Vector3.new(-54, 0, 42),
	Waypoints = {
		Vector3.new(-60, 0, -34), -- Portail ennemi (Nord-Ouest)
		Vector3.new(-22, 0, -34),
		Vector3.new(-22, 0, 22),
		Vector3.new(18, 0, 22),
		Vector3.new(18, 0, -24),
		Vector3.new(56, 0, -24),
		Vector3.new(56, 0, 18),   -- Porte du Chateau (Est)
	},
	-- 16 socles de pierre places aux virages strategiques (>= 12 studs du chemin)
	TowerPads = {
		Vector3.new(-4, 0, 34),
		Vector3.new(-4, 0, 10),
		Vector3.new(-24, 0, 34),
		Vector3.new(18, 0, 34),
		Vector3.new(-8, 0, -6),
		Vector3.new(5, 0, -10),
		Vector3.new(-35, 0, -20),
		Vector3.new(-35, 0, 4),
		Vector3.new(-42, 0, -47),
		Vector3.new(-14, 0, -47),
		Vector3.new(-4, 0, -28),
		Vector3.new(36, 0, -11),
		Vector3.new(36, 0, 6),
		Vector3.new(36, 0, -37),
		Vector3.new(69, 0, -16),
		Vector3.new(69, 0, 4),
	},
}

-- 4 difficultes : Normal = reglage actuel ; Difficile/Cauchemar se debloquent en gagnant la precedente
GameConfig.DIFFICULTIES = {
	{
		Id = "easy",
		Order = 1,
		NameFR = "Facile",
		DescFR = "Ennemis -22% PV, +50 or, récompenses ×0,75",
		ColorTop = Color3.fromRGB(102, 224, 108),
		ColorBot = Color3.fromRGB(48, 174, 68),
		HpMult = 0.78,
		SpeedMult = 0.92,
		StartGold = 300,
		BaseHP = 120,
		StarMult = 0.75,
		ScoreMult = 0.80,
		UnlockRequiredId = nil,
	},
	{
		Id = "normal",
		Order = 2,
		NameFR = "Normal",
		DescFR = "Équilibrage classique, récompenses ×1,0",
		ColorTop = Color3.fromRGB(82, 192, 255),
		ColorBot = Color3.fromRGB(36, 136, 232),
		HpMult = 1.0,
		SpeedMult = 1.0,
		StartGold = 250,
		BaseHP = 100,
		StarMult = 1.0,
		ScoreMult = 1.0,
		UnlockRequiredId = nil,
	},
	{
		Id = "hard",
		Order = 3,
		NameFR = "Difficile",
		DescFR = "Ennemis +38% PV, récompenses ×1,5",
		ColorTop = Color3.fromRGB(255, 184, 64),
		ColorBot = Color3.fromRGB(236, 126, 28),
		HpMult = 1.38,
		SpeedMult = 1.08,
		StartGold = 250,
		BaseHP = 90,
		StarMult = 1.50,
		ScoreMult = 1.40,
		UnlockRequiredId = "normal",
	},
	{
		Id = "nightmare",
		Order = 4,
		NameFR = "Cauchemar",
		DescFR = "Ennemis +90% PV, rapides, récompenses ×2,2",
		ColorTop = Color3.fromRGB(236, 78, 102),
		ColorBot = Color3.fromRGB(168, 36, 62),
		HpMult = 1.90,
		SpeedMult = 1.16,
		StartGold = 240,
		BaseHP = 75,
		StarMult = 2.20,
		ScoreMult = 2.00,
		UnlockRequiredId = "hard",
	},
} :: { DifficultyDef }

GameConfig.DIFFICULTY_BY_ID = {} :: { [string]: DifficultyDef }
for _, diff in ipairs(GameConfig.DIFFICULTIES) do
	GameConfig.DIFFICULTY_BY_ID[diff.Id] = diff
end

function GameConfig.GetDifficulty(diffId: string?): DifficultyDef
	if diffId and GameConfig.DIFFICULTY_BY_ID[diffId] then
		return GameConfig.DIFFICULTY_BY_ID[diffId]
	end
	return GameConfig.DIFFICULTY_BY_ID.normal
end

-- 5 traits de vagues annonces pendant la pause (des la vague 6, 1 vague sur 3)
GameConfig.WAVE_TRAIT_LIST = {
	{
		Id = "fast",
		NameFR = "Rapides",
		DescFR = "Vitesse +35 %",
		BadgeColor = Color3.fromRGB(246, 146, 44),
		SpeedMult = 1.35,
		HpMult = 0.92,
		GoldMult = 1.0,
		ScoreMult = 1.15,
		CountMult = 1.0,
		IntervalMult = 0.88,
		LaserDamageMult = 1.0,
		RegenPctPerSec = 0,
	},
	{
		Id = "armored",
		NameFR = "Blindés",
		DescFR = "Lasers réduits de moitié",
		BadgeColor = Color3.fromRGB(118, 134, 162),
		SpeedMult = 0.94,
		HpMult = 1.18,
		GoldMult = 1.1,
		ScoreMult = 1.20,
		CountMult = 1.0,
		IntervalMult = 1.0,
		LaserDamageMult = 0.50,
		RegenPctPerSec = 0,
	},
	{
		Id = "swarm",
		NameFR = "Nuée",
		DescFR = "Très nombreux, moins de PV",
		BadgeColor = Color3.fromRGB(186, 88, 232),
		SpeedMult = 1.08,
		HpMult = 0.55,
		GoldMult = 0.78,
		ScoreMult = 1.15,
		CountMult = 1.65,
		IntervalMult = 0.62,
		LaserDamageMult = 1.0,
		RegenPctPerSec = 0,
	},
	{
		Id = "regen",
		NameFR = "Régénérants",
		DescFR = "Soignent 3,5 % PV / s",
		BadgeColor = Color3.fromRGB(68, 198, 108),
		SpeedMult = 1.0,
		HpMult = 1.05,
		GoldMult = 1.1,
		ScoreMult = 1.20,
		CountMult = 1.0,
		IntervalMult = 1.0,
		LaserDamageMult = 1.0,
		RegenPctPerSec = 0.035,
	},
	{
		Id = "golden",
		NameFR = "Dorés",
		DescFR = "Double or !",
		BadgeColor = Color3.fromRGB(244, 192, 36),
		SpeedMult = 1.05,
		HpMult = 1.12,
		GoldMult = 2.0,
		ScoreMult = 1.25,
		CountMult = 1.0,
		IntervalMult = 1.0,
		LaserDamageMult = 1.0,
		RegenPctPerSec = 0,
	},
} :: { WaveTraitDef }

GameConfig.WAVE_TRAITS = {} :: { [string]: WaveTraitDef }
for _, tr in ipairs(GameConfig.WAVE_TRAIT_LIST) do
	GameConfig.WAVE_TRAITS[tr.Id] = tr
end

-- 4 ennemis distincts relies aux modeles de ReplicatedStorage.Assets
GameConfig.ENEMIES = {
	slime = {
		Id = "slime",
		NameFR = "Slime Rouge",
		BaseHealth = 32,
		Speed = 9.5,
		GoldReward = 18,
		ScoreValue = 12,
		CoreDamage = 4,
		ModelName = "EnemySlime",
		Height = 5.0,
		Color = Color3.fromRGB(238, 72, 72),
		AccentColor = Color3.fromRGB(255, 196, 196),
		WalkStyle = "Hop",
	},
	runner = {
		Id = "runner",
		NameFR = "Gobelin Coureur",
		BaseHealth = 40,
		Speed = 13.5,
		GoldReward = 24,
		ScoreValue = 18,
		CoreDamage = 6,
		ModelName = "EnemyRunner",
		Height = 5.6,
		Color = Color3.fromRGB(246, 146, 44),
		AccentColor = Color3.fromRGB(255, 224, 152),
		WalkStyle = "Run",
	},
	tank = {
		Id = "tank",
		NameFR = "Golem de Roche",
		BaseHealth = 165,
		Speed = 6.5,
		GoldReward = 45,
		ScoreValue = 36,
		CoreDamage = 12,
		ModelName = "EnemyTank",
		Height = 7.5,
		Color = Color3.fromRGB(134, 142, 156),
		AccentColor = Color3.fromRGB(122, 188, 92),
		WalkStyle = "Stomp",
	},
	boss = {
		Id = "boss",
		NameFR = "Roi Monstre",
		BaseHealth = 1100,
		Speed = 5.4,
		GoldReward = 240,
		ScoreValue = 220,
		CoreDamage = 30,
		ModelName = "EnemyBoss",
		Height = 13.0,
		Color = Color3.fromRGB(152, 74, 218),
		AccentColor = Color3.fromRGB(252, 204, 68),
		WalkStyle = "Stomp",
		IsBoss = true,
	},
} :: { [string]: EnemyDef }

-- 15 Vagues rythmees : Boss aux vagues 5, 10 et 15
GameConfig.WAVES = {
	{ Wave = 1, BonusGold = 60, Groups = { { EnemyId = "slime", Count = 6, Interval = 1.35 } } },
	{ Wave = 2, BonusGold = 70, Groups = { { EnemyId = "slime", Count = 7, Interval = 1.15 }, { EnemyId = "runner", Count = 2, Interval = 1.10 } } },
	{ Wave = 3, BonusGold = 80, Groups = { { EnemyId = "slime", Count = 7, Interval = 1.05 }, { EnemyId = "runner", Count = 4, Interval = 0.95 } } },
	{ Wave = 4, BonusGold = 95, Groups = { { EnemyId = "tank", Count = 2, Interval = 2.00 }, { EnemyId = "slime", Count = 7, Interval = 0.95 } } },
	{ Wave = 5, BonusGold = 160, HasBoss = true, Groups = { { EnemyId = "slime", Count = 6, Interval = 0.90 }, { EnemyId = "boss", Count = 1, Interval = 2.0 } } },
	{ Wave = 6, BonusGold = 105, Groups = { { EnemyId = "runner", Count = 10, Interval = 0.58 }, { EnemyId = "tank", Count = 4, Interval = 1.3 } } },
	{ Wave = 7, BonusGold = 120, Groups = { { EnemyId = "slime", Count = 12, Interval = 0.60 }, { EnemyId = "tank", Count = 6, Interval = 1.15 } } },
	{ Wave = 8, BonusGold = 135, Groups = { { EnemyId = "runner", Count = 14, Interval = 0.48 }, { EnemyId = "tank", Count = 5, Interval = 1.1 } } },
	{ Wave = 9, BonusGold = 150, Groups = { { EnemyId = "tank", Count = 8, Interval = 0.95 }, { EnemyId = "runner", Count = 12, Interval = 0.50 } } },
	{ Wave = 10, BonusGold = 240, HasBoss = true, Groups = { { EnemyId = "tank", Count = 5, Interval = 1.0 }, { EnemyId = "boss", Count = 1, Interval = 2.4 }, { EnemyId = "runner", Count = 8, Interval = 0.55 } } },
	{ Wave = 11, BonusGold = 175, Groups = { { EnemyId = "runner", Count = 16, Interval = 0.42 }, { EnemyId = "tank", Count = 8, Interval = 0.95 } } },
	{ Wave = 12, BonusGold = 195, Groups = { { EnemyId = "tank", Count = 12, Interval = 0.82 }, { EnemyId = "slime", Count = 14, Interval = 0.45 } } },
	{ Wave = 13, BonusGold = 215, Groups = { { EnemyId = "runner", Count = 18, Interval = 0.38 }, { EnemyId = "tank", Count = 10, Interval = 0.80 } } },
	{ Wave = 14, BonusGold = 250, Groups = { { EnemyId = "tank", Count = 14, Interval = 0.72 }, { EnemyId = "runner", Count = 16, Interval = 0.40 } } },
	{ Wave = 15, BonusGold = 400, HasBoss = true, Groups = { { EnemyId = "tank", Count = 8, Interval = 0.85 }, { EnemyId = "boss", Count = 2, Interval = 3.2 }, { EnemyId = "runner", Count = 12, Interval = 0.45 } } },
}

-- Petit generateur deterministe pur (sans etat global partage)
local function nextRand(state: number): (number, number)
	local s = (math.max(1, state) * 48271) % 2147483647
	return s, s / 2147483647
end

-- Determine le trait d'une vague de maniere pure et deterministe (des la vague 6, 1 vague sur 3)
function GameConfig.GetWaveTraitId(waveNumber: number, seed: number?): string?
	if waveNumber < 6 or (waveNumber % 3) ~= 0 then
		return nil
	end
	local s = math.abs(math.floor((seed or 1337) + waveNumber * 7919)) % 2147483647
	local idx = (s % #GameConfig.WAVE_TRAIT_LIST) + 1
	return GameConfig.WAVE_TRAIT_LIST[idx].Id
end

-- Fonction pure et deterministe : genere les vagues 1..15 et infinies (16+),
-- boss toutes les 5 vagues, traits des la vague 6 (1/3), plafond 60 ennemis avec transfert en PV.
function GameConfig.GetWaveDefinition(waveNumber: number, seed: number?): WaveDef
	local w = math.max(1, math.floor(waveNumber))
	local usedSeed = math.abs(math.floor(seed or 1337))
	local traitId = GameConfig.GetWaveTraitId(w, usedSeed)
	local trait = if traitId then GameConfig.WAVE_TRAITS[traitId] else nil

	local groups: { WaveGroup } = {}
	local bonusGold = 0
	local hasBoss = (w % 5 == 0)

	if w <= #GameConfig.WAVES then
		local baseDef = GameConfig.WAVES[w]
		bonusGold = baseDef.BonusGold
		hasBoss = baseDef.HasBoss == true
		for _, g in ipairs(baseDef.Groups) do
			table.insert(groups, {
				EnemyId = g.EnemyId,
				Count = g.Count,
				Interval = g.Interval,
			})
		end
	else
		-- Generation procedurale deterministe pour les vagues 16+
		local extra = w - 15
		local rng = (usedSeed + w * 48271) % 2147483647
		local r1: number
		rng, r1 = nextRand(rng)
		local r2: number
		rng, r2 = nextRand(rng)

		bonusGold = math.floor(380 + extra * 34 + (if hasBoss then 180 else 0))

		local rawTotal = 34 + math.floor(extra * 2.2)
		local bossCount = if hasBoss then math.min(5, 2 + math.floor(extra / 5)) else 0
		local nonBossRaw = math.max(12, rawTotal - bossCount)

		-- Repartition deterministe entre tank, runner et slime selon la graine
		local pattern = math.floor(r1 * 3)
		local tankShare = if pattern == 0 then 0.45 elseif pattern == 1 then 0.30 else 0.52
		local runnerShare = if pattern == 0 then 0.38 elseif pattern == 1 then 0.52 else 0.28
		local tankCount = math.max(4, math.floor(nonBossRaw * tankShare))
		local runnerCount = math.max(4, math.floor(nonBossRaw * runnerShare))
		local slimeCount = math.max(4, nonBossRaw - tankCount - runnerCount)

		local baseInterval = math.max(0.24, 0.52 - extra * 0.01)
		if r2 < 0.5 then
			table.insert(groups, { EnemyId = "tank", Count = tankCount, Interval = baseInterval * 1.35 })
			if bossCount > 0 then
				table.insert(groups, { EnemyId = "boss", Count = bossCount, Interval = math.max(1.5, 2.8 - extra * 0.04) })
			end
			table.insert(groups, { EnemyId = "runner", Count = runnerCount, Interval = baseInterval * 0.85 })
			table.insert(groups, { EnemyId = "slime", Count = slimeCount, Interval = baseInterval * 0.90 })
		else
			table.insert(groups, { EnemyId = "runner", Count = runnerCount, Interval = baseInterval * 0.82 })
			table.insert(groups, { EnemyId = "tank", Count = tankCount, Interval = baseInterval * 1.30 })
			if bossCount > 0 then
				table.insert(groups, { EnemyId = "boss", Count = bossCount, Interval = math.max(1.5, 2.8 - extra * 0.04) })
			end
			table.insert(groups, { EnemyId = "slime", Count = slimeCount, Interval = baseInterval * 0.88 })
		end
	end

	-- Application du multiplicateur de nombre du trait (ex: Nuee)
	if trait and trait.CountMult ~= 1.0 then
		for _, g in ipairs(groups) do
			if g.EnemyId ~= "boss" then
				g.Count = math.max(1, math.floor(g.Count * trait.CountMult + 0.5))
			end
			g.Interval = math.max(0.18, g.Interval * trait.IntervalMult)
		end
	end

	-- Plafond strict a 60 ennemis : tout depassement augmente les PV a la place
	local totalRaw = 0
	for _, g in ipairs(groups) do
		totalRaw += g.Count
	end

	local overflowHpMult = 1.0
	if totalRaw > GameConfig.MAX_ENEMIES_PER_WAVE then
		local ratio = GameConfig.MAX_ENEMIES_PER_WAVE / totalRaw
		overflowHpMult = totalRaw / GameConfig.MAX_ENEMIES_PER_WAVE
		local adjustedTotal = 0
		for _, g in ipairs(groups) do
			local minC = if g.EnemyId == "boss" then math.min(g.Count, 5) else 1
			g.Count = math.max(minC, math.floor(g.Count * ratio))
			adjustedTotal += g.Count
		end
		-- Trim residual si l'arrondi depasse 60
		local idx = #groups
		while adjustedTotal > GameConfig.MAX_ENEMIES_PER_WAVE and idx >= 1 do
			local g = groups[idx]
			if g.EnemyId ~= "boss" and g.Count > 1 then
				local take = math.min(g.Count - 1, adjustedTotal - GameConfig.MAX_ENEMIES_PER_WAVE)
				g.Count -= take
				adjustedTotal -= take
			end
			idx -= 1
		end
	end

	-- Courbe de PV : vagues 1..4 identiques, 5..15 identiques, 16+ exponentielle (la partie finit toujours par se perdre)
	local baseWaveHp: number
	if w <= 4 then
		baseWaveHp = 1 + (w - 1) * 0.08
	elseif w <= 15 then
		baseWaveHp = 1.24 * (1.34 ^ (w - 4))
	else
		local wave15Hp = 1.24 * (1.34 ^ 11)
		local extra = w - 15
		-- Croissance progressive garantissant la defaite a terme
		baseWaveHp = wave15Hp * (1.30 ^ extra) * (1 + extra * 0.03)
	end

	local hpMult = baseWaveHp * overflowHpMult * (if trait then trait.HpMult else 1.0)
	local speedMult = (if trait then trait.SpeedMult else 1.0)
		* (if w > 15 then (1 + math.min(0.60, (w - 15) * 0.02)) else 1.0)

	return {
		Wave = w,
		BonusGold = bonusGold,
		HasBoss = hasBoss,
		TraitId = traitId,
		HpMultiplier = hpMult,
		SpeedMultiplier = speedMult,
		Groups = groups,
	}
end

return GameConfig
