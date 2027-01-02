--!strict
-- ReplicatedStorage/Config/ProgressionConfig.luau
-- Arbre "Labo" (ameliorations permanentes en Etoiles), courbe XP/Niveau,
-- et systeme de Renaissance (niveau 10+, +1 emplacement d'equipe, multiplicateur permanent, aura/couleur).

export type LabUpgradeDef = {
	Id: string,
	Order: number,
	NameFR: string,
	DescFR: string,
	MaxLevel: number,
	Costs: { number },
	ValuePerLevel: number,
	FormatValue: (level: number) -> string,
}

export type PrestigeTier = {
	MinRebirth: number,
	NameFR: string,
	Color: Color3,
	Accent: Color3,
}

local ProgressionConfig = {}

ProgressionConfig.REBIRTH_MIN_LEVEL = 10
ProgressionConfig.REBIRTH_BONUS_PER_RANK = 0.50 -- +50% Etoiles & XP par Renaissance (x1.5 des la 1re)
ProgressionConfig.BASE_TEAM_SIZE = 4
ProgressionConfig.REBIRTH_TEAM_SIZE = 5

ProgressionConfig.PRESTIGE_TIERS = {
	{ MinRebirth = 0, NameFR = "Bastion Classique", Color = Color3.fromRGB(238, 72, 86), Accent = Color3.fromRGB(58, 138, 224) },
	{ MinRebirth = 1, NameFR = "Bastion Doré", Color = Color3.fromRGB(255, 206, 52), Accent = Color3.fromRGB(246, 152, 36) },
	{ MinRebirth = 2, NameFR = "Bastion Améthyste", Color = Color3.fromRGB(186, 98, 255), Accent = Color3.fromRGB(132, 56, 214) },
	{ MinRebirth = 3, NameFR = "Bastion Émeraude", Color = Color3.fromRGB(76, 222, 132), Accent = Color3.fromRGB(36, 168, 92) },
	{ MinRebirth = 5, NameFR = "Bastion Solaire", Color = Color3.fromRGB(255, 118, 62), Accent = Color3.fromRGB(255, 222, 82) },
} :: { PrestigeTier }

function ProgressionConfig.GetPrestigeTier(rebirths: number): PrestigeTier
	local best = ProgressionConfig.PRESTIGE_TIERS[1]
	for _, tier in ipairs(ProgressionConfig.PRESTIGE_TIERS) do
		if rebirths >= tier.MinRebirth then
			best = tier
		end
	end
	return best
end

function ProgressionConfig.GetMaxTeamSize(rebirths: number): number
	return if rebirths >= 1 then ProgressionConfig.REBIRTH_TEAM_SIZE else ProgressionConfig.BASE_TEAM_SIZE
end

function ProgressionConfig.GetRebirthMultiplier(rebirths: number): number
	return 1 + math.max(0, math.floor(rebirths)) * ProgressionConfig.REBIRTH_BONUS_PER_RANK
end

-- Courbe XP : Niveau 1 -> 10 atteignable en ~20-30 minutes (~4 a 6 parties)
function ProgressionConfig.GetXpForNextLevel(level: number): number
	local l = math.max(1, math.floor(level))
	return 60 + (l - 1) * 26
end

function ProgressionConfig.ApplyXp(currentLevel: number, currentXp: number, gainedXp: number): (number, number)
	local lvl = math.max(1, math.floor(currentLevel))
	local xp = math.max(0, math.floor(currentXp + gainedXp))
	while true do
		local req = ProgressionConfig.GetXpForNextLevel(lvl)
		if xp >= req then
			xp -= req
			lvl += 1
		else
			break
		end
	end
	return lvl, xp
end

ProgressionConfig.LAB_UPGRADES = {
	{
		Id = "start_gold",
		Order = 1,
		NameFR = "Or de départ",
		DescFR = "Commence chaque partie avec plus d'or.",
		MaxLevel = 5,
		Costs = { 15, 30, 55, 90, 140 },
		ValuePerLevel = 25,
		FormatValue = function(lv: number)
			return string.format("+%d or", lv * 25)
		end,
	},
	{
		Id = "castle_hp",
		Order = 2,
		NameFR = "Remparts du Château",
		DescFR = "Augmente les PV max du château.",
		MaxLevel = 5,
		Costs = { 15, 30, 55, 90, 140 },
		ValuePerLevel = 15,
		FormatValue = function(lv: number)
			return string.format("+%d PV", lv * 15)
		end,
	},
	{
		Id = "tower_damage",
		Order = 3,
		NameFR = "Puissance des Tours",
		DescFR = "Augmente les dégâts de toutes tes tours.",
		MaxLevel = 5,
		Costs = { 20, 40, 70, 110, 165 },
		ValuePerLevel = 0.06,
		FormatValue = function(lv: number)
			return string.format("+%d %%", math.floor(lv * 6))
		end,
	},
	{
		Id = "tower_range",
		Order = 4,
		NameFR = "Optiques de Portée",
		DescFR = "Augmente la portée de toutes tes tours.",
		MaxLevel = 5,
		Costs = { 20, 40, 70, 110, 165 },
		ValuePerLevel = 0.04,
		FormatValue = function(lv: number)
			return string.format("+%d %%", math.floor(lv * 4))
		end,
	},
	{
		Id = "sell_refund",
		Order = 5,
		NameFR = "Revente Avantageuse",
		DescFR = "Récupère plus d'or en vendant une tour.",
		MaxLevel = 4,
		Costs = { 18, 38, 70, 115 },
		ValuePerLevel = 0.04,
		FormatValue = function(lv: number)
			return string.format("%d %%", math.floor((0.70 + lv * 0.04) * 100))
		end,
	},
	{
		Id = "fourth_card",
		Order = 6,
		NameFR = "4e Carte de Pouvoir",
		DescFR = "Propose 4 cartes au lieu de 3 après les vagues bonus.",
		MaxLevel = 1,
		Costs = { 95 },
		ValuePerLevel = 1,
		FormatValue = function(lv: number)
			return if lv >= 1 then "4 cartes" else "3 cartes"
		end,
	},
} :: { LabUpgradeDef }

ProgressionConfig.LAB_BY_ID = {} :: { [string]: LabUpgradeDef }
for _, upg in ipairs(ProgressionConfig.LAB_UPGRADES) do
	ProgressionConfig.LAB_BY_ID[upg.Id] = upg
end

return ProgressionConfig
