--!strict
-- StarterPlayerScripts/Main.client.luau
-- Point d'entree client de StarBastionTD (WaitForChild systematique sur tous les modules).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RemotesFolder = ReplicatedStorage:WaitForChild("Remotes")
local ConfigFolder = ReplicatedStorage:WaitForChild("Config")
local UIFolder = script.Parent:WaitForChild("UI")

local Remotes = require(RemotesFolder:WaitForChild("Remotes"))
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig"))
local Localization = require(ConfigFolder:WaitForChild("Localization"))
local Components = require(UIFolder:WaitForChild("Components"))

local EffectsController = require(script.Parent:WaitForChild("EffectsController"))
local CameraController = require(script.Parent:WaitForChild("CameraController"))
local PlacementController = require(script.Parent:WaitForChild("PlacementController"))
local GuideController = require(script.Parent:WaitForChild("GuideController"))
local CompanionVisuals = require(script.Parent:WaitForChild("CompanionVisuals"))
local UIController = require(script.Parent:WaitForChild("UIController"))

local remotes = Remotes.Get()

EffectsController.Init()
CameraController.Init()
PlacementController.Init()
CompanionVisuals.Init()
UIController.Init()
GuideController.Init()

remotes.StateSync.OnClientEvent:Connect(function(pState: any)
	if typeof(pState) == "table" then
		UIController.UpdatePlayerState(pState)
		GuideController.SetState(pState, nil)
	end
end)

remotes.MatchSync.OnClientEvent:Connect(function(mState: any)
	if typeof(mState) == "table" then
		UIController.UpdateMatchState(mState)
		GuideController.SetState(nil, mState)
	end
end)

remotes.EffectBroadcast.OnClientEvent:Connect(function(eventType: string, payload: any)
	EffectsController.HandleBroadcast(eventType, payload)
	if eventType == "BossSpawned" then
		UIController.ShowToast(Localization.Get("ToastBossIncoming"), Components.COLORS.PurpleTop, Components.COLORS.PurpleBot)
	elseif eventType == "WaveCleared" and typeof(payload) == "table" then
		local bonus = payload.BonusGold or 0
		local msg = string.format("Vague %d terminée ! +%d pièces", payload.Wave or 1, bonus)
		if typeof(payload.NextTraitId) == "string" then
			local tr = GameConfig.WAVE_TRAITS[payload.NextTraitId]
			if tr then
				msg = msg .. " | Prochaine : " .. tr.NameFR
			end
		end
		UIController.ShowToast(msg, Components.COLORS.GoldTop, Components.COLORS.GoldBot)
	elseif eventType == "RivalPassed" and typeof(payload) == "table" then
		UIController.ShowToast(
			"Rival dépassé : " .. tostring(payload.RivalName or "Rival") .. " !",
			Components.COLORS.GoldTop,
			Components.COLORS.OrangeBot
		)
	elseif eventType == "CardPicked" and typeof(payload) == "table" then
		UIController.ShowToast(
			"Carte activée : " .. tostring(payload.NameFR or ""),
			Components.COLORS.PurpleTop,
			Components.COLORS.PurpleBot
		)
	elseif eventType == "VoteResolved" and typeof(payload) == "table" then
		local passed = payload.Passed == true
		UIController.ShowToast(
			string.format("Vote %s : %s", if passed then "accepté" else "refusé", tostring(payload.LabelFR or "")),
			if passed then Components.COLORS.GreenTop else Components.COLORS.RedTop,
			if passed then Components.COLORS.GreenBot else Components.COLORS.RedBot
		)
	end
end)

-- Demande explicite d'etat initial (zero race condition)
task.spawn(function()
	local ok, res = pcall(function()
		return remotes.ActionRequest:InvokeServer("GetState")
	end)
	if ok and typeof(res) == "table" and res.Ok and res.Data then
		if res.Data.Match then
			UIController.UpdateMatchState(res.Data.Match)
			GuideController.SetState(nil, res.Data.Match)
		end
		if res.Data.Player then
			UIController.UpdatePlayerState(res.Data.Player)
			GuideController.SetState(res.Data.Player, nil)
		end
	end
end)
