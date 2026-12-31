--!strict
-- ReplicatedStorage/Config/GameConfig.luau
-- Configuration globale de StarBastionTD (2 cartes, 3 difficultés, ennemis, 15 vagues + Endless, quêtes, codes, cadeaux)

export type MapDef = {
	Id: string,
	NameFR: string,
	NameEN: string,
	RewardMult: number,
	GroundColor: Color3,
	PathColor: Color3,
	AccentColor: Color3,
	CliffColor: Color3,
	Waypoints: { Vector3 },
}

export type DifficultyDef = {
	Id: string,
	NameFR: string,
	NameEN: string,
	HealthMult: number,
	RewardMult: number,
	StartGold: number,
	BaseHealth: number,
	Color: Color3,
}

export type EnemyDef = {
	Id: string,
	NameFR: string,
	NameEN: string,
	BaseHealth: number,
	Speed: number,
	GoldReward: number,
	CoreDamage: number,
	Scale: number,
	Color: Color3,
	AccentColor: Color3,
	IsBoss: boolean?,
	CustomModelName: string?,
}

export type WaveGroup = {
	EnemyId: string,
	Count: number,
	Interval: number,
}

export type WaveDef = {
	Wave: number,
	BonusGold: number,
	BonusGems: number,
	Groups: { WaveGroup },
}

export type QuestDef = {
	Id: string,
	TitleFR: string,
	TitleEN: string,
	StatKey: string,
	Target: number,
	RewardGems: number,
}

export type GiftDef = {
	Id: string,
	Index: number,
	RequiredSeconds: number,
	RewardGems: number,
	LabelFR: string,
	LabelEN: string,
}

export type PromoCodeDef = {
	Code: string,
	Gems: number,
	DescFR: string,
	DescEN: string,
}

local GameConfig = {}

GameConfig.GAME_NAME = "StarBastionTD"
GameConfig.GAME_VERSION = "1.0.0"
GameConfig.DATASTORE_NAME = "StarBastionTD_PlayerData_v1"
GameConfig.AUTOSAVE_INTERVAL = 90

GameConfig.MATCH = {
	MaxTowersPerPlayer = 14,
	MinTowerSpacing = 6.2,
	PathHalfWidth = 5.4,
	PlacementMaxRadius = 86,
	SellRefundRatio = 0.70,
	IntermissionSeconds = 8,
	OrbitalStrikeCooldown = 35,
	OrbitalStrikeBaseDamage = 140,
	VictoryBonusGems = 120,
	MaxWaveBeforeEndless = 15,
}

GameConfig.MAPS = {
	{
		Id = "emerald_valley",
		NameFR = "Vallée d'Émeraude",
		NameEN = "Emerald Valley",
		RewardMult = 1.0,
		GroundColor = Color3.fromRGB(48, 128, 86),
		PathColor = Color3.fromRGB(30, 41, 59),
		AccentColor = Color3.fromRGB(34, 211, 238),
		CliffColor = Color3.fromRGB(51, 65, 85),
		Waypoints = {
			Vector3.new(-68, 2, -48),
			Vector3.new(-22, 2, -48),
			Vector3.new(-22, 2, 18),
			Vector3.new(24, 2, 18),
			Vector3.new(24, 2, -32),
			Vector3.new(66, 2, -32),
			Vector3.new(66, 2, 34),
			Vector3.new(0, 2, 54),
		},
	},
	{
		Id = "obsidian_citadel",
		NameFR = "Citadelle d'Obsidienne",
		NameEN = "Obsidian Citadel",
		RewardMult = 1.25,
		GroundColor = Color3.fromRGB(30, 24, 48),
		PathColor = Color3.fromRGB(15, 23, 42),
		AccentColor = Color3.fromRGB(244, 63, 94),
		CliffColor = Color3.fromRGB(68, 28, 56),
		Waypoints = {
			Vector3.new(-68, 2, 42),
			Vector3.new(-36, 2, 42),
			Vector3.new(-36, 2, -36),
			Vector3.new(0, 2, -36),
			Vector3.new(0, 2, 26),
			Vector3.new(38, 2, 26),
			Vector3.new(38, 2, -42),
			Vector3.new(68, 2, -42),
			Vector3.new(68, 2, 48),
		},
	},
} :: { MapDef }

GameConfig.MAPS_BY_ID = {} :: { [string]: MapDef }
for _, m in ipairs(GameConfig.MAPS) do
	GameConfig.MAPS_BY_ID[m.Id] = m
end

GameConfig.DIFFICULTIES = {
	{
		Id = "normal",
		NameFR = "Normal",
		NameEN = "Normal",
		HealthMult = 1.0,
		RewardMult = 1.0,
		StartGold = 260,
		BaseHealth = 100,
		Color = Color3.fromRGB(74, 222, 128),
	},
	{
		Id = "hard",
		NameFR = "Difficile",
		NameEN = "Hard",
		HealthMult = 1.55,
		RewardMult = 1.6,
		StartGold = 300,
		BaseHealth = 80,
		Color = Color3.fromRGB(249, 115, 22),
	},
	{
		Id = "nightmare",
		NameFR = "Cauchemar",
		NameEN = "Nightmare",
		HealthMult = 2.35,
		RewardMult = 2.5,
		StartGold = 360,
		BaseHealth = 60,
		Color = Color3.fromRGB(244, 63, 94),
	},
} :: { DifficultyDef }

GameConfig.DIFFICULTIES_BY_ID = {} :: { [string]: DifficultyDef }
for _, d in ipairs(GameConfig.DIFFICULTIES) do
	GameConfig.DIFFICULTIES_BY_ID[d.Id] = d
end

GameConfig.ENEMIES = {
	scout = {
		Id = "scout",
		NameFR = "Drone Éclaireur",
		NameEN = "Scout Drone",
		BaseHealth = 38,
		Speed = 12,
		GoldReward = 14,
		CoreDamage = 5,
		Scale = 0.9,
		Color = Color3.fromRGB(248, 113, 113),
		AccentColor = Color3.fromRGB(254, 202, 202),
	},
	soldier = {
		Id = "soldier",
		NameFR = "Soldat Cyber",
		NameEN = "Cyber Trooper",
		BaseHealth = 95,
		Speed = 9.5,
		GoldReward = 22,
		CoreDamage = 8,
		Scale = 1.1,
		Color = Color3.fromRGB(249, 115, 22),
		AccentColor = Color3.fromRGB(253, 186, 116),
	},
	speeder = {
		Id = "speeder",
		NameFR = "Sprinteur Néon",
		NameEN = "Neon Runner",
		BaseHealth = 62,
		Speed = 18.5,
		GoldReward = 24,
		CoreDamage = 10,
		Scale = 0.95,
		Color = Color3.fromRGB(250, 204, 21),
		AccentColor = Color3.fromRGB(254, 249, 195),
	},
	armored = {
		Id = "armored",
		NameFR = "Golem Blindé",
		NameEN = "Armored Brute",
		BaseHealth = 290,
		Speed = 6.8,
		GoldReward = 42,
		CoreDamage = 15,
		Scale = 1.45,
		Color = Color3.fromRGB(168, 85, 247),
		AccentColor = Color3.fromRGB(216, 180, 254),
	},
	shield_drone = {
		Id = "shield_drone",
		NameFR = "Égide Stellaire",
		NameEN = "Star Aegis",
		BaseHealth = 480,
		Speed = 8.2,
		GoldReward = 65,
		CoreDamage = 18,
		Scale = 1.5,
		Color = Color3.fromRGB(56, 189, 248),
		AccentColor = Color3.fromRGB(224, 242, 254),
	},
	mech_boss = {
		Id = "mech_boss",
		NameFR = "BOSS : Mécha de Siège",
		NameEN = "BOSS: Siege Mech",
		BaseHealth = 1850,
		Speed = 5.4,
		GoldReward = 260,
		CoreDamage = 45,
		Scale = 2.4,
		Color = Color3.fromRGB(244, 63, 94),
		AccentColor = Color3.fromRGB(250, 204, 21),
		IsBoss = true,
		CustomModelName = "MechBoss",
	},
} :: { [string]: EnemyDef }

-- 15 Vagues structurées + génération infinie au-delà de la vague 15 (Endless Mode)
GameConfig.WAVES = {
	{ Wave = 1, BonusGold = 60, BonusGems = 6, Groups = { { EnemyId = "scout", Count = 6, Interval = 1.05 } } },
	{ Wave = 2, BonusGold = 70, BonusGems = 7, Groups = { { EnemyId = "scout", Count = 10, Interval = 0.85 } } },
	{ Wave = 3, BonusGold = 85, BonusGems = 8, Groups = { { EnemyId = "scout", Count = 7, Interval = 0.8 }, { EnemyId = "soldier", Count = 4, Interval = 1.0 } } },
	{ Wave = 4, BonusGold = 95, BonusGems = 10, Groups = { { EnemyId = "speeder", Count = 8, Interval = 0.65 }, { EnemyId = "soldier", Count = 6, Interval = 0.9 } } },
	{ Wave = 5, BonusGold = 160, BonusGems = 20, Groups = { { EnemyId = "soldier", Count = 6, Interval = 0.8 }, { EnemyId = "mech_boss", Count = 1, Interval = 2.0 } } },
	{ Wave = 6, BonusGold = 115, BonusGems = 12, Groups = { { EnemyId = "armored", Count = 5, Interval = 1.2 }, { EnemyId = "speeder", Count = 8, Interval = 0.6 } } },
	{ Wave = 7, BonusGold = 130, BonusGems = 14, Groups = { { EnemyId = "soldier", Count = 12, Interval = 0.65 }, { EnemyId = "armored", Count = 6, Interval = 1.1 } } },
	{ Wave = 8, BonusGold = 145, BonusGems = 16, Groups = { { EnemyId = "speeder", Count = 14, Interval = 0.45 }, { EnemyId = "shield_drone", Count = 4, Interval = 1.2 } } },
	{ Wave = 9, BonusGold = 165, BonusGems = 18, Groups = { { EnemyId = "armored", Count = 10, Interval = 0.85 }, { EnemyId = "shield_drone", Count = 6, Interval = 1.0 } } },
	{ Wave = 10, BonusGold = 260, BonusGems = 32, Groups = { { EnemyId = "armored", Count = 6, Interval = 0.8 }, { EnemyId = "mech_boss", Count = 2, Interval = 2.8 } } },
	{ Wave = 11, BonusGold = 190, BonusGems = 22, Groups = { { EnemyId = "speeder", Count = 18, Interval = 0.38 }, { EnemyId = "shield_drone", Count = 8, Interval = 0.9 } } },
	{ Wave = 12, BonusGold = 215, BonusGems = 24, Groups = { { EnemyId = "armored", Count = 14, Interval = 0.7 }, { EnemyId = "shield_drone", Count = 8, Interval = 0.8 } } },
	{ Wave = 13, BonusGold = 240, BonusGems = 26, Groups = { { EnemyId = "speeder", Count = 20, Interval = 0.32 }, { EnemyId = "mech_boss", Count = 1, Interval = 2.0 }, { EnemyId = "shield_drone", Count = 8, Interval = 0.75 } } },
	{ Wave = 14, BonusGold = 280, BonusGems = 30, Groups = { { EnemyId = "armored", Count = 14, Interval = 0.6 }, { EnemyId = "shield_drone", Count = 12, Interval = 0.65 } } },
	{ Wave = 15, BonusGold = 420, BonusGems = 55, Groups = { { EnemyId = "shield_drone", Count = 10, Interval = 0.6 }, { EnemyId = "mech_boss", Count = 3, Interval = 2.5 } } },
} :: { WaveDef }

function GameConfig.GetWaveDefinition(waveNumber: number): WaveDef
	if waveNumber <= #GameConfig.WAVES then
		return GameConfig.WAVES[waveNumber]
	end
	local extra = waveNumber - #GameConfig.WAVES
	local groups: { WaveGroup } = {
		{ EnemyId = "speeder", Count = 10 + extra * 2, Interval = 0.32 },
		{ EnemyId = "armored", Count = 8 + extra * 2, Interval = 0.55 },
		{ EnemyId = "shield_drone", Count = 6 + extra * 2, Interval = 0.65 },
	}
	if waveNumber % 5 == 0 then
		table.insert(groups, { EnemyId = "mech_boss", Count = 2 + math.floor(extra / 5), Interval = 2.2 })
	else
		table.insert(groups, { EnemyId = "mech_boss", Count = 1, Interval = 2.5 })
	end
	return {
		Wave = waveNumber,
		BonusGold = 320 + extra * 60,
		BonusGems = 30 + extra * 8,
		Groups = groups,
	}
end

-- 10 Quêtes persistantes de progression
GameConfig.QUESTS = {
	{ Id = "q1_place_2", TitleFR = "Place 2 tourelles", TitleEN = "Place 2 towers", StatKey = "TowersPlaced", Target = 2, RewardGems = 45 },
	{ Id = "q2_kill_20", TitleFR = "Élimine 20 ennemis", TitleEN = "Defeat 20 enemies", StatKey = "EnemiesDefeated", Target = 20, RewardGems = 65 },
	{ Id = "q3_wave_5", TitleFR = "Atteins la Vague 5", TitleEN = "Reach Wave 5", StatKey = "BestWave", Target = 5, RewardGems = 90 },
	{ Id = "q4_upgrade_5", TitleFR = "Améliore 5 tours", TitleEN = "Upgrade 5 towers", StatKey = "TowersUpgraded", Target = 5, RewardGems = 110 },
	{ Id = "q5_reroll_1", TitleFR = "Reroll un Trait de Tour", TitleEN = "Reroll a Tower Trait", StatKey = "TraitRerolls", Target = 1, RewardGems = 120 },
	{ Id = "q6_wave_10", TitleFR = "Atteins la Vague 10", TitleEN = "Reach Wave 10", StatKey = "BestWave", Target = 10, RewardGems = 180 },
	{ Id = "q7_kill_150", TitleFR = "Élimine 150 ennemis", TitleEN = "Defeat 150 enemies", StatKey = "EnemiesDefeated", Target = 150, RewardGems = 240 },
	{ Id = "q8_win_1", TitleFR = "Remporte 1 Victoire (Vague 15)", TitleEN = "Win 1 Match (Wave 15)", StatKey = "Wins", Target = 1, RewardGems = 320 },
	{ Id = "q9_endless_20", TitleFR = "Atteins la Vague 20 (Infini)", TitleEN = "Reach Wave 20 (Endless)", StatKey = "BestWave", Target = 20, RewardGems = 480 },
	{ Id = "q10_kill_500", TitleFR = "Élimine 500 ennemis", TitleEN = "Defeat 500 enemies", StatKey = "EnemiesDefeated", Target = 500, RewardGems = 650 },
} :: { QuestDef }

GameConfig.PLAYTIME_GIFTS = {
	{ Id = "gift_1", Index = 1, RequiredSeconds = 60, RewardGems = 35, LabelFR = "1 min", LabelEN = "1 min" },
	{ Id = "gift_2", Index = 2, RequiredSeconds = 180, RewardGems = 90, LabelFR = "3 min", LabelEN = "3 min" },
	{ Id = "gift_3", Index = 3, RequiredSeconds = 360, RewardGems = 200, LabelFR = "6 min", LabelEN = "6 min" },
	{ Id = "gift_4", Index = 4, RequiredSeconds = 600, RewardGems = 420, LabelFR = "10 min", LabelEN = "10 min" },
} :: { GiftDef }

GameConfig.PROMO_CODES = {
	BASTION2026 = { Code = "BASTION2026", Gems = 150, DescFR = "+150 Gemmes de bienvenue !", DescEN = "+150 Welcome Gems!" },
	TOWER = { Code = "TOWER", Gems = 120, DescFR = "+120 Gemmes !", DescEN = "+120 Gems!" },
	LASER = { Code = "LASER", Gems = 100, DescFR = "+100 Gemmes !", DescEN = "+100 Gems!" },
	VOID = { Code = "VOID", Gems = 220, DescFR = "+220 Gemmes du Néant !", DescEN = "+220 Void Gems!" },
	ENDLESS = { Code = "ENDLESS", Gems = 180, DescFR = "+180 Gemmes Mode Infini !", DescEN = "+180 Endless Gems!" },
} :: { [string]: PromoCodeDef }

return GameConfig
