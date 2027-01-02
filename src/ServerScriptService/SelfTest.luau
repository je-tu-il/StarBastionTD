--!strict
-- ServerScriptService/SelfTest.luau
-- Verifications automatisees de la logique pure et de la coherence au demarrage serveur
-- (ne remplace pas le test joueur).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local Towers = require(ReplicatedStorage.Config.Towers)
local PowerCards = require(ReplicatedStorage.Config.PowerCards)
local ProgressionConfig = require(ReplicatedStorage.Config.ProgressionConfig)
local Companions = require(ReplicatedStorage.Config.Companions)
local QuestsConfig = require(ReplicatedStorage.Config.QuestsConfig)
local ReplayLogic = require(ReplicatedStorage.Modules.ReplayLogic)
local Remotes = require(ReplicatedStorage.Remotes.Remotes)
local DataManager = require(script.Parent.DataManager)
local MapBuilder = require(script.Parent.MapBuilder)

local SelfTest = {}

function SelfTest.Run(): boolean
	local passed = 0
	local total = 0
	local function check(name: string, cond: boolean)
		total += 1
		if cond then
			passed += 1
		else
			warn("[StarBastionTD SelfTest] FAIL: " .. name)
		end
	end

	local r = Remotes.Get()
	check("RemotesReady", r.StateSync ~= nil and r.MatchSync ~= nil and r.ActionRequest ~= nil)

	local map = Workspace:FindFirstChild("Map")
	check(
		"MapAnd3DLeaderboardReady",
		map ~= nil
			and map:FindFirstChild("PlacementGround") ~= nil
			and map:FindFirstChild("TowerPads") ~= nil
			and map:FindFirstChild("LeaderboardBoard") ~= nil
	)
	check("PathClearanceCheck", MapBuilder.DistanceToPath(GameConfig.MAP.Waypoints[1]) < 0.1)

	-- Panneau 3D hors du chemin et des socles
	local lbPos = GameConfig.MAP.LeaderboardPosition
	local lbClear = MapBuilder.DistanceToPath(lbPos) > (GameConfig.MATCH.PathHalfWidth + 5)
	for _, padPos in ipairs(GameConfig.MAP.TowerPads) do
		if (padPos - lbPos).Magnitude < 10 then
			lbClear = false
		end
	end
	check("LeaderboardBoardOffPathAndPads", lbClear)

	-- 8 tours (4 depart + 4 debloquables) x 4 niveaux
	local allTowers4Levels = #Towers.LIST == 8
	for _, tDef in ipairs(Towers.LIST) do
		if #tDef.Levels ~= 4 then
			allTowers4Levels = false
		end
	end
	check("EightTowersFourLevels", allTowers4Levels)

	-- Socles hors du chemin
	local padsOffPath = true
	for _, padPos in ipairs(GameConfig.MAP.TowerPads) do
		if MapBuilder.DistanceToPath(padPos) < (GameConfig.MATCH.PathHalfWidth + 2.8) then
			padsOffPath = false
			break
		end
	end
	check("TowerPadsClearOfPath", padsOffPath)

	-- Mode infini : vagues 1..50 pures, deterministes, boss /5, traits des v.6 (1/3), plafond <= 60 ennemis, PV croissants
	local wavesOk = true
	local prevHp = 0
	for w = 1, 50 do
		local wd1 = GameConfig.GetWaveDefinition(w, 4242)
		local wd2 = GameConfig.GetWaveDefinition(w, 4242)
		if wd1.TraitId ~= wd2.TraitId or wd1.BonusGold ~= wd2.BonusGold or #wd1.Groups ~= #wd2.Groups then
			wavesOk = false
		end
		if w >= 6 and (w % 3 == 0) and wd1.TraitId == nil then
			wavesOk = false
		end
		if w < 6 and wd1.TraitId ~= nil then
			wavesOk = false
		end
		if (w % 5 == 0) and not wd1.HasBoss then
			wavesOk = false
		end
		local totalEnemies = 0
		for _, g in ipairs(wd1.Groups) do
			if not GameConfig.ENEMIES[g.EnemyId] then
				wavesOk = false
			end
			totalEnemies += g.Count
		end
		if totalEnemies > GameConfig.MAX_ENEMIES_PER_WAVE or totalEnemies <= 0 then
			wavesOk = false
		end
		if w >= 20 and wd1.TraitId == nil and wd1.HpMultiplier <= prevHp then
			wavesOk = false
		end
		if wd1.TraitId == nil then
			prevHp = wd1.HpMultiplier
		end
	end
	check("EndlessWaveGenCap60AndTraits", wavesOk)

	-- 18+ cartes de pouvoir (20), 3 raretes, tirage deterministe
	local c1 = PowerCards.DrawCards(999, 5, 3, nil)
	local c2 = PowerCards.DrawCards(999, 5, 3, nil)
	check(
		"PowerCards20AndDeterministic",
		#PowerCards.LIST >= 18 and #c1 == 3 and #c2 == 3 and c1[1].Id == c2[1].Id and c1[2].Id == c2[2].Id
	)

	-- 4 difficultes
	check("FourDifficulties", #GameConfig.DIFFICULTIES == 4 and GameConfig.GetDifficulty("normal").HpMult == 1.0)

	-- Recompenses Etoiles : ~15 en vague 8 perdue Normal, 60 en victoire vague 15 Normal
	local rLoss8 = ReplayLogic.CalculateMatchRewards(8, false, "normal", 0, 0, 0, false)
	local rWin15 = ReplayLogic.CalculateMatchRewards(15, true, "normal", 0, 0, 0, false)
	check("StarRewardsCalibration", rLoss8.TotalStars >= 13 and rLoss8.TotalStars <= 17 and rWin15.TotalStars == 60)

	-- Renaissance : 5 emplacements, multiplicateur 1.5x au rang 1
	check(
		"RebirthRules",
		ProgressionConfig.GetMaxTeamSize(0) == 4
			and ProgressionConfig.GetMaxTeamSize(1) == 5
			and ProgressionConfig.GetRebirthMultiplier(1) == 1.5
	)

	-- 10+ compagnons (12) + garantie Epique au 20e tirage
	local pityComp, pityReset = Companions.RollDraw(19, 0.99, 0.5)
	check("Companions12AndPity20", #Companions.LIST >= 10 and pityComp.Rarity == "Epique" and pityReset == 0)

	-- 12+ quetes (14), 3 par jour deterministes, serie 7 jours croissante
	local dq1 = QuestsConfig.GetDailyQuests(20800)
	local dq2 = QuestsConfig.GetDailyQuests(20800)
	local streakRising = #QuestsConfig.STREAK_REWARDS == 7
		and QuestsConfig.STREAK_REWARDS[7].Stars > QuestsConfig.STREAK_REWARDS[1].Stars
	check("Quests14Daily3Streak7", #QuestsConfig.LIST >= 12 and #dq1 == 3 and dq1[1].Id == dq2[1].Id and streakRising)

	-- Defi du jour deterministe + Score neutre 2x
	local teamA = ReplayLogic.GetDailyTeam(20800)
	local teamB = ReplayLogic.GetDailyTeam(20800)
	check("DailyTeamDeterministic", #teamA == 4 and teamA[1] == teamB[1] and teamA[4] == teamB[4])

	-- Encodage record infini + rivaux IA honnetes
	local enc = ReplayLogic.EncodeEndlessRecord(24, 15432)
	local decW, decS = ReplayLogic.DecodeEndlessRecord(enc)
	local merged = ReplayLogic.MergeWithAIRivals({}, "Daily")
	local allAITagged = #merged >= 10
	for _, entry in ipairs(merged) do
		if entry.IsAI and not string.find(entry.Name, "(IA)", 1, true) then
			allAITagged = false
		end
	end
	check("LeaderboardEncodeAndHonestAI", decW == 24 and decS == 15432 and allAITagged)

	-- Compatibilite ancienne sauvegarde dans DataManager.Reconcile
	local oldRec = DataManager.Reconcile({ Wins = 3, BestWave = 12 })
	check(
		"ReconcilePreservesLegacySave",
		oldRec.Wins == 3
			and oldRec.BestWave == 12
			and oldRec.Level == 1
			and #oldRec.Loadout == 4
			and oldRec.UnlockedDifficulties.normal == true
	)

	print(string.format("[StarBastionTD SelfTest] %s (%d/%d checks)", if passed == total then "PASS" else "PARTIAL", passed, total))
	return passed == total
end

return SelfTest
