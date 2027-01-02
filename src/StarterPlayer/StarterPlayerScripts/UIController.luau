--!strict
-- StarterPlayerScripts/UIController.luau
-- Coordinateur client de l'interface StarBastionTD.
-- Gere un seul panneau ouvert a la fois (PreMatch, Team, Lab, Quests, Leaderboard, PowerCard, EndMatch)
-- et les raccourcis 1..5 pour l'equipe active. Tous les modules sont charges avec WaitForChild.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")

local ConfigFolder = ReplicatedStorage:WaitForChild("Config")
local RemotesFolder = ReplicatedStorage:WaitForChild("Remotes")
local UIFolder = script.Parent:WaitForChild("UI")
local PanelsFolder = UIFolder:WaitForChild("Panels")

local Towers = require(ConfigFolder:WaitForChild("Towers"))
local Localization = require(ConfigFolder:WaitForChild("Localization"))
local Remotes = require(RemotesFolder:WaitForChild("Remotes"))

local Components = require(UIFolder:WaitForChild("Components"))
local HUD = require(UIFolder:WaitForChild("HUD"))
local PreMatchModal = require(PanelsFolder:WaitForChild("PreMatchModal"))
local PowerCardModal = require(PanelsFolder:WaitForChild("PowerCardModal"))
local TeamModal = require(PanelsFolder:WaitForChild("TeamModal"))
local LabModal = require(PanelsFolder:WaitForChild("LabModal"))
local QuestsModal = require(PanelsFolder:WaitForChild("QuestsModal"))
local LeaderboardModal = require(PanelsFolder:WaitForChild("LeaderboardModal"))
local EndMatchModal = require(PanelsFolder:WaitForChild("EndMatchModal"))

local CameraController = require(script.Parent:WaitForChild("CameraController"))
local EffectsController = require(script.Parent:WaitForChild("EffectsController"))
local PlacementController = require(script.Parent:WaitForChild("PlacementController"))

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local UIController = {}

local hudRefs: HUD.HUDRefs? = nil
local playerState: any = nil
local matchState: any = nil

local preMatchRef: any = nil
local powerCardRef: any = nil
local teamRef: any = nil
local labRef: any = nil
local questsRef: any = nil
local leaderboardRef: any = nil
local endMatchRef: any = nil

local preMatchDismissedForReady = false
local lastPhase = ""

function UIController.ShowToast(msg: string, topColor: Color3?, botColor: Color3?)
	if hudRefs then
		hudRefs.ShowToast(msg, topColor, botColor)
	end
end

local function closeAllUserModals()
	if preMatchRef then
		preMatchRef.SetOpen(false)
	end
	if teamRef then
		teamRef.SetOpen(false)
	end
	if labRef then
		labRef.SetOpen(false)
	end
	if questsRef then
		questsRef.SetOpen(false)
	end
	if leaderboardRef then
		leaderboardRef.SetOpen(false)
	end
end

local function openSingleModal(name: string)
	PlacementController.CancelPlacement()
	PlacementController.SelectTowerModel(nil)
	closeAllUserModals()

	if name == "PreMatch" and preMatchRef then
		preMatchRef.Refresh(playerState)
		preMatchRef.SetOpen(true)
	elseif name == "Team" and teamRef then
		teamRef.Refresh(playerState)
		teamRef.SetOpen(true)
	elseif name == "Lab" and labRef then
		labRef.Refresh(playerState)
		labRef.SetOpen(true)
	elseif name == "Quests" and questsRef then
		questsRef.Refresh(playerState)
		questsRef.SetOpen(true)
	elseif name == "Leaderboard" and leaderboardRef then
		leaderboardRef.SetOpen(true)
		task.spawn(function()
			local ok, res = pcall(function()
				return Remotes.Get().ActionRequest:InvokeServer("GetLeaderboards")
			end)
			if ok and typeof(res) == "table" and res.Ok and res.Data then
				leaderboardRef.SetData(res.Data)
			end
		end)
	end
end

local function invokeAction(action: string, payload: any)
	EffectsController.PlaySound("Click")
	local ok, res = pcall(function()
		return Remotes.Get().ActionRequest:InvokeServer(action, payload)
	end)
	if not ok or typeof(res) ~= "table" then
		return
	end

	if res.Ok then
		if res.Code == "Placed" then
			UIController.ShowToast(Localization.Get("ToastPlaced"), Components.COLORS.GreenTop, Components.COLORS.GreenBot)
			PlacementController.CancelPlacement()
		elseif res.Code == "Upgraded" then
			UIController.ShowToast(Localization.Get("ToastUpgraded"), Components.COLORS.BlueTop, Components.COLORS.BlueBot)
			task.delay(0.05, PlacementController.RefreshSelectedTower)
		elseif res.Code == "Sold" then
			UIController.ShowToast(Localization.Get("ToastSold"), Components.COLORS.GoldTop, Components.COLORS.GoldBot)
			PlacementController.SelectTowerModel(nil)
		elseif res.Code == "TargetUpdated" then
			task.delay(0.05, PlacementController.RefreshSelectedTower)
		elseif res.Code == "MatchReset" or res.Code == "Executed" then
			PlacementController.CancelPlacement()
			PlacementController.SelectTowerModel(nil)
		elseif res.Code == "VoteStarted" then
			UIController.ShowToast("Vote lancé !", Components.COLORS.BlueTop, Components.COLORS.BlueBot)
		elseif res.Code == "TowerUnlocked" then
			EffectsController.PlaySound("Upgrade")
			UIController.ShowToast("Nouvelle tour débloquée !", Components.COLORS.GoldTop, Components.COLORS.GoldBot)
		elseif res.Code == "LabUpgraded" then
			EffectsController.PlaySound("Upgrade")
			UIController.ShowToast("Amélioration du Labo achetée !", Components.COLORS.PurpleTop, Components.COLORS.PurpleBot)
		elseif res.Code == "RebirthSuccess" then
			EffectsController.PlaySound("Victory")
			UIController.ShowToast("RENAISSANCE ACCOMPLIE !", Components.COLORS.GoldTop, Components.COLORS.OrangeBot)
		elseif res.Code == "CompanionDrawn" and typeof(res.Data) == "table" then
			local d = res.Data
			EffectsController.PlaySound(if d.Rarity == "Epique" then "Victory" else "Upgrade")
			local prefix = if d.IsDuplicate then string.format("%s -> Niv.%d !", d.NameFR, d.Level) else ("Nouveau : " .. d.NameFR .. " !")
			UIController.ShowToast(string.format("[%s] %s", d.Rarity, prefix), Components.COLORS.PurpleTop, Components.COLORS.PurpleBot)
		elseif res.Code == "QuestClaimed" and typeof(res.Data) == "table" then
			EffectsController.PlaySound("Coin")
			UIController.ShowToast(string.format("Quête réclamée ! +%d Étoiles", res.Data.Stars or 0), Components.COLORS.GoldTop, Components.COLORS.GoldBot)
		elseif res.Code == "StreakClaimed" and typeof(res.Data) == "table" then
			EffectsController.PlaySound("Coin")
			UIController.ShowToast(string.format("Série Jour %d ! +%d Étoiles", res.Data.Day or 1, res.Data.Stars or 0), Components.COLORS.GoldTop, Components.COLORS.OrangeBot)
		end
	else
		EffectsController.PlaySound("Error")
		if res.Code == "NotEnoughGold" then
			UIController.ShowToast(Localization.Get("ToastNotEnoughGold"), Components.COLORS.RedTop, Components.COLORS.RedBot)
		elseif res.Code == "NotEnoughStars" then
			UIController.ShowToast(Localization.Get("ToastNotEnoughStars"), Components.COLORS.RedTop, Components.COLORS.RedBot)
		elseif res.Code == "BadPlacement" then
			UIController.ShowToast(Localization.Get("ToastBadPlacement"), Components.COLORS.OrangeTop, Components.COLORS.OrangeBot)
		elseif res.Code == "MaxTowers" then
			UIController.ShowToast(Localization.Get("ToastMaxTowers"), Components.COLORS.OrangeTop, Components.COLORS.OrangeBot)
		elseif res.Code == "MaxFarms" then
			UIController.ShowToast(Localization.Get("ToastMaxFarms"), Components.COLORS.OrangeTop, Components.COLORS.OrangeBot)
		elseif res.Code == "TowerNotInTeam" then
			UIController.ShowToast(Localization.Get("ToastTowerLocked"), Components.COLORS.OrangeTop, Components.COLORS.OrangeBot)
		elseif res.Code == "DifficultyLocked" then
			UIController.ShowToast("Gagne la difficulté précédente d'abord !", Components.COLORS.OrangeTop, Components.COLORS.OrangeBot)
		elseif res.Code == "LevelTooLow" then
			UIController.ShowToast("Niveau 10 requis pour la Renaissance !", Components.COLORS.OrangeTop, Components.COLORS.OrangeBot)
		elseif res.Code == "VoteInProgress" then
			UIController.ShowToast("Un vote est déjà en cours.", Components.COLORS.OrangeTop, Components.COLORS.OrangeBot)
		end
	end
end

-- Les menus ne sont redessines que si une donnee qu'ils montrent a change :
-- sinon chaque ennemi tue recreerait les boutons et avalerait les clics.
local lastMenuSignature = ""
local function menuSignature(s: any): string
	return HttpService:JSONEncode({
		s.Stars, s.Level, s.XP, s.Rebirths, s.Loadout, s.UnlockedTowers, s.UnlockedDifficulties,
		s.LabLevels, s.Companions, s.EquippedCompanion or "", s.CompanionPity, s.DailyQuests,
		s.StreakDays, s.CanClaimStreak, s.DayId,
	})
end

function UIController.UpdatePlayerState(newState: any)
	playerState = newState
	if hudRefs then
		hudRefs.UpdatePlayerState(newState)
	end
	local signature = menuSignature(newState)
	local menusChanged = signature ~= lastMenuSignature
	lastMenuSignature = signature
	if menusChanged and preMatchRef and preMatchRef.IsOpen() then
		preMatchRef.Refresh(newState)
	end
	if menusChanged and teamRef and teamRef.IsOpen() then
		teamRef.Refresh(newState)
	end
	if menusChanged and labRef and labRef.IsOpen() then
		labRef.Refresh(newState)
	end
	if menusChanged and questsRef and questsRef.IsOpen() then
		questsRef.Refresh(newState)
	end
	if powerCardRef then
		powerCardRef.Refresh(newState, matchState)
	end
	if endMatchRef and matchState and (matchState.Phase == "VictoryChoice" or matchState.Phase == "Defeat") then
		endMatchRef.Refresh(newState, matchState)
	end
end

function UIController.UpdateMatchState(newMatch: any)
	matchState = newMatch
	local phase = if newMatch then (newMatch.Phase or "") else ""

	if hudRefs then
		hudRefs.UpdateMatchState(newMatch)
	end
	if powerCardRef then
		powerCardRef.Refresh(playerState, newMatch)
	end
	if endMatchRef then
		endMatchRef.Refresh(playerState, newMatch)
	end

	-- L'ecran de fin et le choix de cartes passent avant les menus ouverts
	if phase ~= lastPhase and (phase == "VictoryChoice" or phase == "Defeat") then
		closeAllUserModals()
	end

	-- Ouvre automatiquement la fenetre d'avant-partie a l'entree en phase Ready
	if phase == "Ready" then
		if lastPhase ~= "Ready" then
			preMatchDismissedForReady = false
		end
		if not preMatchDismissedForReady and not (teamRef and teamRef.IsOpen()) and not (labRef and labRef.IsOpen()) and not (questsRef and questsRef.IsOpen()) and not (leaderboardRef and leaderboardRef.IsOpen()) then
			if preMatchRef then
				preMatchRef.Refresh(playerState)
				preMatchRef.SetOpen(true)
			end
		end
	else
		if preMatchRef and preMatchRef.IsOpen() then
			preMatchRef.SetOpen(false)
		end
	end

	lastPhase = phase
end

function UIController.Init()
	local old = playerGui:FindFirstChild("StarBastionHUD")
	if old then
		old:Destroy()
	end

	local screenGui = Instance.new("ScreenGui")
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Name = "StarBastionHUD"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = true
	screenGui.Parent = playerGui

	hudRefs = HUD.Create(screenGui, {
		OnSelectTowerCard = function(towerId: string)
			EffectsController.PlaySound("Click")
			local def = Towers.BY_ID[towerId]
			local gold = if playerState then (playerState.Gold or 0) else 0
			local isFree = playerState and (playerState.FreeTowersLeftThisWave or 0) > 0
			if def and not isFree and gold < def.PlaceCost then
				EffectsController.PlaySound("Error")
				UIController.ShowToast(Localization.Get("ToastNotEnoughGold"), Components.COLORS.RedTop, Components.COLORS.RedBot)
				return
			end
			closeAllUserModals()
			PlacementController.StartPlacement(towerId)
		end,
		OnStartWaves = function()
			if matchState and matchState.Phase == "Ready" then
				openSingleModal("PreMatch")
			else
				invokeAction("StartWaves", nil)
			end
		end,
		OnSkipWave = function()
			invokeAction("SkipWave", nil)
		end,
		OnToggleSpeed = function()
			invokeAction("ToggleSpeed", nil)
		end,
		OnToggleCamera = function()
			EffectsController.PlaySound("Click")
			CameraController.ToggleMode()
		end,
		OnCancelPlacement = function()
			EffectsController.PlaySound("Click")
			PlacementController.CancelPlacement()
		end,
		OnUpgradeTower = function(uid: string)
			invokeAction("UpgradeTower", uid)
		end,
		OnSellTower = function(uid: string)
			invokeAction("SellTower", uid)
		end,
		OnCycleTarget = function(uid: string)
			invokeAction("CycleTargetMode", uid)
		end,
		OnCloseInspector = function()
			EffectsController.PlaySound("Click")
			PlacementController.SelectTowerModel(nil)
		end,
		OnOpenMenu = function(menuName: string)
			EffectsController.PlaySound("Click")
			openSingleModal(menuName)
		end,
		OnCastVote = function(approve: boolean)
			invokeAction("CastVote", approve)
		end,
	})

	preMatchRef = PreMatchModal.Create(screenGui, {
		OnStartMatch = function(diffId: string, isDaily: boolean)
			preMatchDismissedForReady = true
			closeAllUserModals()
			invokeAction("StartMatch", { DifficultyId = diffId, IsDaily = isDaily })
		end,
		OnOpenTeam = function()
			EffectsController.PlaySound("Click")
			openSingleModal("Team")
		end,
		OnClose = function()
			EffectsController.PlaySound("Click")
			preMatchDismissedForReady = true
			closeAllUserModals()
		end,
	})

	powerCardRef = PowerCardModal.Create(screenGui, function(cardId: string)
		invokeAction("PickCard", cardId)
	end)

	teamRef = TeamModal.Create(screenGui, {
		OnUnlockTower = function(towerId: string)
			invokeAction("UnlockTower", towerId)
		end,
		OnSetLoadout = function(loadout: { string })
			invokeAction("SetLoadout", loadout)
		end,
		OnDrawCompanion = function()
			invokeAction("DrawCompanion", nil)
		end,
		OnEquipCompanion = function(compId: string?)
			invokeAction("EquipCompanion", compId)
		end,
		OnClose = function()
			EffectsController.PlaySound("Click")
			closeAllUserModals()
		end,
	})

	labRef = LabModal.Create(screenGui, {
		OnBuyLabUpgrade = function(upgradeId: string)
			invokeAction("BuyLabUpgrade", upgradeId)
		end,
		OnDoRebirth = function()
			invokeAction("DoRebirth", nil)
		end,
		OnClose = function()
			EffectsController.PlaySound("Click")
			closeAllUserModals()
		end,
	})

	questsRef = QuestsModal.Create(screenGui, {
		OnClaimQuest = function(questId: string)
			invokeAction("ClaimQuest", questId)
		end,
		OnClaimStreak = function()
			invokeAction("ClaimStreak", nil)
		end,
		OnClose = function()
			EffectsController.PlaySound("Click")
			closeAllUserModals()
		end,
	})

	leaderboardRef = LeaderboardModal.Create(screenGui, function()
		EffectsController.PlaySound("Click")
		closeAllUserModals()
	end)

	endMatchRef = EndMatchModal.Create(screenGui, {
		OnContinueEndless = function()
			invokeAction("ContinueEndless", nil)
		end,
		OnRestartMatch = function()
			invokeAction("RestartMatch", nil)
		end,
	})

	CameraController.SetModeChangedHandler(function(isStrategic: boolean)
		if hudRefs then
			hudRefs.SetCameraMode(isStrategic)
		end
	end)

	PlacementController.SetHandlers(
		function(towerId: string, pos: Vector3)
			invokeAction("PlaceTower", { TowerId = towerId, Position = pos })
		end,
		function(model: Model?)
			if hudRefs then
				hudRefs.SetSelectedTower(model)
			end
		end,
		function(activeTowerId: string?)
			if hudRefs then
				hudRefs.SetPlacingTower(activeTowerId)
			end
		end
	)

	-- Raccourcis clavier 1..5 pour l'equipe active
	local numKeys = {
		Enum.KeyCode.One,
		Enum.KeyCode.Two,
		Enum.KeyCode.Three,
		Enum.KeyCode.Four,
		Enum.KeyCode.Five,
	}
	UserInputService.InputBegan:Connect(function(input: InputObject, gp: boolean)
		if gp or not playerState or not hudRefs then
			return
		end
		if input.KeyCode == Enum.KeyCode.Escape then
			closeAllUserModals()
			return
		end
		local activeIds = hudRefs.GetActiveLoadoutIds()
		for idx, kc in ipairs(numKeys) do
			if input.KeyCode == kc then
				local tid = activeIds[idx]
				local def = if tid then Towers.BY_ID[tid] else nil
				if def then
					local gold = playerState.Gold or 0
					local isFree = (playerState.FreeTowersLeftThisWave or 0) > 0
					if not isFree and gold < def.PlaceCost then
						EffectsController.PlaySound("Error")
						UIController.ShowToast(Localization.Get("ToastNotEnoughGold"), Components.COLORS.RedTop, Components.COLORS.RedBot)
					else
						EffectsController.PlaySound("Click")
						closeAllUserModals()
						PlacementController.StartPlacement(def.Id)
					end
				end
			end
		end
	end)
end

return UIController
