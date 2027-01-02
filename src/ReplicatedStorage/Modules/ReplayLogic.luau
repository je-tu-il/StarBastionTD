--!strict
-- ReplicatedStorage/Modules/ReplayLogic.luau
-- Fonctions pures et testables : graine du jour, equipe du defi, encodage du record infini,
-- calcul des Etoiles/XP, score neutre face a la vitesse 2x, rivaux IA honnetes et prochain deblocage.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigFolder = ReplicatedStorage:WaitForChild("Config")
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig"))
local Towers = require(ConfigFolder:WaitForChild("Towers"))
local ProgressionConfig = require(ConfigFolder:WaitForChild("ProgressionConfig"))
local Companions = require(ConfigFolder:WaitForChild("Companions"))

export type LeaderboardEntry = {
	UserId: number,
	Name: string,
	Score: number,
	Wave: number?,
	IsAI: boolean,
	Rank: number,
}

export type RewardBreakdown = {
	WaveStars: number,
	VictoryStars: number,
	EndlessStars: number,
	DiffMult: number,
	RebirthMult: number,
	CompanionMult: number,
	TotalStars: number,
	TotalXP: number,
}

local ReplayLogic = {}

ReplayLogic.ENDLESS_WAVE_MULT = 1000000

-- Jour UTC cote serveur : os.time() // 86400
function ReplayLogic.GetDayId(unixSeconds: number?): number
	local t = unixSeconds or os.time()
	return math.floor(t / 86400)
end

-- Graine deterministe du Defi du jour
function ReplayLogic.GetDailySeed(dayId: number): number
	return ((math.abs(math.floor(dayId)) * 48271) + 1234567) % 2147483647
end

-- Equipe imposee du Defi du jour : 4 tours deterministes (toujours au moins 1 DPS principal + 1 zone)
function ReplayLogic.GetDailyTeam(dayId: number): { string }
	local seed = ReplayLogic.GetDailySeed(dayId)
	local primaryPool = { "laser_turret", "sniper_tower", "tesla_coil" }
	local aoePool = { "mortar_cannon", "frost_spire", "poison_alchemist" }
	local supportPool = { "gold_farm", "war_banner", "frost_spire", "laser_turret", "tesla_coil", "sniper_tower", "poison_alchemist", "mortar_cannon" }

	local team: { string } = {}
	local used: { [string]: boolean } = {}
	local function addUnique(id: string)
		if not used[id] and Towers.BY_ID[id] then
			used[id] = true
			table.insert(team, id)
		end
	end

	addUnique(primaryPool[(seed % #primaryPool) + 1])
	addUnique(aoePool[(math.floor(seed / 7) % #aoePool) + 1])

	local rng = seed
	local guard = 0
	while #team < 4 and guard < 40 do
		rng = (rng * 48271) % 2147483647
		local pick = supportPool[math.floor(rng / 2147483647 * #supportPool) + 1]
		addUnique(pick)
		guard += 1
	end

	return team
end

-- Encodage/Decodage du record infini en un entier unique pour OrderedDataStore
function ReplayLogic.EncodeEndlessRecord(wave: number, score: number): number
	local w = math.clamp(math.floor(wave), 0, 9999)
	local s = math.clamp(math.floor(score), 0, ReplayLogic.ENDLESS_WAVE_MULT - 1)
	return w * ReplayLogic.ENDLESS_WAVE_MULT + s
end

function ReplayLogic.DecodeEndlessRecord(encoded: number): (number, number)
	local v = math.max(0, math.floor(encoded))
	local wave = math.floor(v / ReplayLogic.ENDLESS_WAVE_MULT)
	local score = v % ReplayLogic.ENDLESS_WAVE_MULT
	return wave, score
end

-- Bonus de score de fin de vague base sur le temps SIMULE (vitesse 2x = ZERO avantage)
function ReplayLogic.ComputeWaveClearScore(wave: number, waveSimSeconds: number, diffId: string): number
	local diff = GameConfig.GetDifficulty(diffId)
	local baseWavePts = 140 + wave * 35
	-- Plus on nettoie vite en temps simule, plus on a un bonus (plafonne a 120)
	local parSeconds = 26 + wave * 1.4
	local speedBonus = math.clamp(math.floor((parSeconds - waveSimSeconds) * 4), 0, 120)
	return math.floor((baseWavePts + speedBonus) * diff.ScoreMult)
end

-- Calcul detaille des Etoiles et XP gagnes en fin de partie (meme perdue !)
-- Cible : ~15 Etoiles pour vague 8 perdue en Normal, ~60 pour une victoire vague 15 en Normal
function ReplayLogic.CalculateMatchRewards(
	waveReached: number,
	isVictory: boolean,
	diffId: string,
	rebirths: number,
	companionStarPct: number?,
	companionXpPct: number?,
	isDaily: boolean?,
	victoryAlreadyPaid: boolean?
): RewardBreakdown
	local w = math.max(0, math.floor(waveReached))
	local diff = GameConfig.GetDifficulty(if isDaily then "normal" else diffId)
	local baseWaves = math.min(w, GameConfig.MATCH.MaxWaves)
	local endlessWaves = math.max(0, w - GameConfig.MATCH.MaxWaves)

	local waveStars = math.floor(baseWaves * 1.9 + 0.5) -- 8 -> 15, 15 -> 29
	local victoryStars = if isVictory then 31 else 0     -- 29 + 31 = 60 en Normal
	local endlessStars = math.floor(endlessWaves * 4.0)

	local rebirthMult = if isDaily then 1.0 else ProgressionConfig.GetRebirthMultiplier(rebirths)
	local compStarMult = if isDaily then 1.0 else (1 + (companionStarPct or 0))
	local compXpMult = if isDaily then 1.0 else (1 + (companionXpPct or 0))

	-- En infini, les 15 premieres vagues ont deja ete payees a la victoire
	if victoryAlreadyPaid then
		waveStars = 0
		victoryStars = 0
	end

	local rawStars = waveStars + victoryStars + endlessStars
	local totalStars = if w > 0 then math.max(3, math.floor(rawStars * diff.StarMult * rebirthMult * compStarMult + 0.5)) else 0

	local rawXp = (if victoryAlreadyPaid then endlessWaves else w) * 26 + (if isVictory then 130 else 0) + endlessWaves * 18
	local totalXp = if w > 0 then math.max(10, math.floor(rawXp * diff.StarMult * rebirthMult * compXpMult + 0.5)) else 0

	return {
		WaveStars = waveStars,
		VictoryStars = victoryStars,
		EndlessStars = endlessStars,
		DiffMult = diff.StarMult,
		RebirthMult = rebirthMult,
		CompanionMult = compStarMult,
		TotalStars = totalStars,
		TotalXP = totalXp,
	}
end

-- Rivaux IA fixes et honnetes (toujours affiches avec " (IA)", jamais ecrits dans le DataStore)
ReplayLogic.AI_DAILY_RIVALS = {
	{ Name = "Léo (IA)", Score = 900 },
	{ Name = "Mina (IA)", Score = 2200 },
	{ Name = "Tarek (IA)", Score = 4100 },
	{ Name = "Nova (IA)", Score = 6800 },
	{ Name = "Kira (IA)", Score = 10500 },
	{ Name = "Orson (IA)", Score = 15000 },
	{ Name = "Lyra (IA)", Score = 21000 },
	{ Name = "Soren (IA)", Score = 30000 },
	{ Name = "Vega (IA)", Score = 43000 },
	{ Name = "Astrid (IA)", Score = 62000 },
}

ReplayLogic.AI_ENDLESS_RIVALS = {
	{ Name = "Léo (IA)", Wave = 4, Score = 1250 },
	{ Name = "Mina (IA)", Wave = 7, Score = 3500 },
	{ Name = "Tarek (IA)", Wave = 10, Score = 7900 },
	{ Name = "Nova (IA)", Wave = 13, Score = 13000 },
	{ Name = "Kira (IA)", Wave = 15, Score = 17500 },
	{ Name = "Orson (IA)", Wave = 18, Score = 25500 },
	{ Name = "Lyra (IA)", Wave = 22, Score = 41000 },
	{ Name = "Soren (IA)", Wave = 26, Score = 60000 },
	{ Name = "Vega (IA)", Wave = 31, Score = 86000 },
	{ Name = "Astrid (IA)", Wave = 38, Score = 128000 },
}

-- Fusionne les vrais joueurs avec les rivaux IA si moins de 10 vrais joueurs
function ReplayLogic.MergeWithAIRivals(realEntries: { LeaderboardEntry }, mode: "Daily" | "Endless"): { LeaderboardEntry }
	local merged: { LeaderboardEntry } = {}
	for _, entry in ipairs(realEntries) do
		table.insert(merged, {
			UserId = entry.UserId,
			Name = entry.Name,
			Score = entry.Score,
			Wave = entry.Wave,
			IsAI = false,
			Rank = 0,
		})
	end

	if #merged < 10 then
		if mode == "Daily" then
			for i, ai in ipairs(ReplayLogic.AI_DAILY_RIVALS) do
				table.insert(merged, {
					UserId = -i,
					Name = ai.Name,
					Score = ai.Score,
					Wave = nil,
					IsAI = true,
					Rank = 0,
				})
			end
		else
			for i, ai in ipairs(ReplayLogic.AI_ENDLESS_RIVALS) do
				table.insert(merged, {
					UserId = -100 - i,
					Name = ai.Name,
					Score = ReplayLogic.EncodeEndlessRecord(ai.Wave, ai.Score),
					Wave = ai.Wave,
					IsAI = true,
					Rank = 0,
				})
			end
		end
	end

	table.sort(merged, function(a, b)
		if a.Score ~= b.Score then
			return a.Score > b.Score
		end
		return (not a.IsAI) and b.IsAI
	end)

	local top: { LeaderboardEntry } = {}
	for i = 1, math.min(20, #merged) do
		local item = merged[i]
		item.Rank = i
		table.insert(top, item)
	end
	return top
end

-- Trouve le prochain rival a depasser (plus petit score strictement superieur au joueur)
function ReplayLogic.FindNextRival(entries: { LeaderboardEntry }, currentScore: number, selfUserId: number?): LeaderboardEntry?
	local best: LeaderboardEntry? = nil
	for _, e in ipairs(entries) do
		if e.UserId ~= selfUserId and e.Score > currentScore then
			if not best or e.Score < best.Score then
				best = e
			end
		end
	end
	return best
end

-- Calcule le prochain deblocage proche pour la barre de fin de partie (boucle de session)
function ReplayLogic.GetNextUnlockHint(
	stars: number,
	unlockedTowers: { [string]: boolean },
	labLevels: { [string]: number }
): { Label: string, Current: number, Target: number }
	local bestLabel = "Tirage Compagnon"
	local bestCost = Companions.DRAW_COST_STARS

	-- Cherche la tour bloquee la moins chere
	for _, tDef in ipairs(Towers.LIST) do
		if tDef.StarCost > 0 and not unlockedTowers[tDef.Id] then
			if tDef.StarCost < bestCost or bestLabel == "Tirage Compagnon" then
				bestLabel = "Tour : " .. tDef.NameFR
				bestCost = tDef.StarCost
			end
			break
		end
	end

	-- Compare avec l'amelioration Labo la moins chere disponible
	for _, upg in ipairs(ProgressionConfig.LAB_UPGRADES) do
		local lv = labLevels[upg.Id] or 0
		if lv < upg.MaxLevel then
			local cost = upg.Costs[lv + 1]
			if cost < bestCost then
				bestLabel = "Labo : " .. upg.NameFR
				bestCost = cost
			end
		end
	end

	return {
		Label = bestLabel,
		Current = math.min(stars, bestCost),
		Target = bestCost,
	}
end

return ReplayLogic
