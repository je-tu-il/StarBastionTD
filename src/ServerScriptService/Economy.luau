--!strict
-- ServerScriptService/Economy.luau
-- Routeur serveur autoritaire des ActionRequest client -> serveur pour StarBastionTD.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local Remotes = require(ReplicatedStorage.Remotes.Remotes)
local DataManager = require(script.Parent.DataManager)
local TowerManager = require(script.Parent.TowerManager)
local WaveManager = require(script.Parent.WaveManager)
local ProgressionManager = require(script.Parent.ProgressionManager)
local QuestManager = require(script.Parent.QuestManager)
local LeaderboardManager = require(script.Parent.LeaderboardManager)
local PowerCardManager = require(script.Parent.PowerCardManager)
local VoteManager = require(script.Parent.VoteManager)

local Economy = {}

local function handleAction(player: Player, action: string, payload: any): { Ok: boolean, Code: string, Data: any? }
	local d = DataManager.Get(player)
	if not d then
		return { Ok = false, Code = "NoData" }
	end
	if typeof(action) ~= "string" then
		return { Ok = false, Code = "InvalidAction" }
	end

	if action == "GetState" then
		return {
			Ok = true,
			Code = "OK",
			Data = {
				Player = DataManager.BuildClientPayload(player),
				Match = WaveManager.GetMatchState(),
			},
		}

	elseif action == "PlaceTower" and typeof(payload) == "table" then
		local towerId = if typeof(payload.TowerId) == "string" then payload.TowerId else ""
		local pos = if typeof(payload.Position) == "Vector3" then payload.Position else Vector3.zero
		local ok, code, data = TowerManager.PlaceTower(player, towerId, pos)
		return { Ok = ok, Code = code, Data = data }

	elseif action == "UpgradeTower" then
		local uid = if typeof(payload) == "string" then payload else ""
		local ok, code = TowerManager.UpgradeTower(player, uid)
		return { Ok = ok, Code = code }

	elseif action == "SellTower" then
		local uid = if typeof(payload) == "string" then payload else ""
		local ok, code, refund = TowerManager.SellTower(player, uid)
		return { Ok = ok, Code = code, Data = refund }

	elseif action == "CycleTargetMode" then
		local uid = if typeof(payload) == "string" then payload else ""
		local ok, code, newMode = TowerManager.CycleTargetMode(player, uid)
		return { Ok = ok, Code = code, Data = newMode }

	elseif action == "StartWaves" then
		local started = WaveManager.BeginWaves()
		return { Ok = started, Code = if started then "WavesStarted" else "AlreadyRunning" }

	elseif action == "StartMatch" and typeof(payload) == "table" then
		local diffId = if typeof(payload.DifficultyId) == "string" then payload.DifficultyId else "normal"
		local isDaily = payload.IsDaily == true
		if not isDaily and not d.UnlockedDifficulties[diffId] then
			return { Ok = false, Code = "DifficultyLocked" }
		end
		local label = if isDaily
			then "Lancer le Défi du jour"
			else ("Lancer en " .. GameConfig.GetDifficulty(diffId).NameFR)
		local ok, code = VoteManager.RequestOrExecute(player, "StartMatch", label, payload, function()
			WaveManager.StartConfiguredMatch(diffId, isDaily)
		end)
		return { Ok = ok, Code = code }

	elseif action == "ContinueEndless" then
		local ok, code = VoteManager.RequestOrExecute(player, "ContinueEndless", "Continuer en mode Infini", nil, function()
			WaveManager.ContinueEndless()
		end)
		return { Ok = ok, Code = code }

	elseif action == "SkipWave" then
		WaveManager.SkipIntermission()
		return { Ok = true, Code = "Skipped" }

	elseif action == "ToggleSpeed" then
		local targetLabel = if WaveManager.GetSpeedMult() == 1 then "Vitesse 2x" else "Vitesse 1x"
		local ok, code = VoteManager.RequestOrExecute(player, "ToggleSpeed", targetLabel, nil, function()
			WaveManager.ToggleSpeed()
		end)
		return { Ok = ok, Code = code }

	elseif action == "RestartMatch" then
		local ok, code = VoteManager.RequestOrExecute(player, "RestartMatch", "Nouvelle partie", nil, function()
			WaveManager.ResetMatch()
		end)
		return { Ok = ok, Code = code }

	elseif action == "CastVote" then
		local approve = payload == true
		local ok, code = VoteManager.CastVote(player, approve)
		return { Ok = ok, Code = code }

	elseif action == "PickCard" then
		local cardId = if typeof(payload) == "string" then payload else ""
		local ok, code = PowerCardManager.PickCard(player, cardId)
		return { Ok = ok, Code = code }

	-- === PROGRESSION : TOURS, EQUIPE, LABO, RENAISSANCE, COMPAGNONS ===
	elseif action == "UnlockTower" then
		local towerId = if typeof(payload) == "string" then payload else ""
		local ok, code = ProgressionManager.UnlockTower(player, towerId)
		return { Ok = ok, Code = code }

	elseif action == "SetLoadout" then
		local ok, code = ProgressionManager.SetLoadout(player, payload)
		return { Ok = ok, Code = code }

	elseif action == "BuyLabUpgrade" then
		local upgradeId = if typeof(payload) == "string" then payload else ""
		local ok, code = ProgressionManager.BuyLabUpgrade(player, upgradeId)
		return { Ok = ok, Code = code }

	elseif action == "DoRebirth" then
		local ok, code = ProgressionManager.DoRebirth(player)
		return { Ok = ok, Code = code }

	elseif action == "DrawCompanion" then
		local ok, code, data = ProgressionManager.DrawCompanion(player)
		return { Ok = ok, Code = code, Data = data }

	elseif action == "EquipCompanion" then
		local compId = if typeof(payload) == "string" then payload else nil
		local ok, code = ProgressionManager.EquipCompanion(player, compId)
		return { Ok = ok, Code = code }

	-- === QUETES & SERIE ===
	elseif action == "ClaimQuest" then
		local qid = if typeof(payload) == "string" then payload else ""
		local ok, code, data = QuestManager.ClaimQuest(player, qid)
		return { Ok = ok, Code = code, Data = data }

	elseif action == "ClaimStreak" then
		local ok, code, data = QuestManager.ClaimStreak(player)
		return { Ok = ok, Code = code, Data = data }

	-- === CLASSEMENTS ===
	elseif action == "GetLeaderboards" then
		return {
			Ok = true,
			Code = "OK",
			Data = LeaderboardManager.GetPayload(player),
		}
	end

	return { Ok = false, Code = "UnknownAction" }
end

function Economy.Init()
	Remotes.Get().ActionRequest.OnServerInvoke = handleAction
end

return Economy
