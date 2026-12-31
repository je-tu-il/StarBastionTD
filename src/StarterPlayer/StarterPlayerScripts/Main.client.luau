--!strict
-- StarterPlayerScripts/Main.client.luau
-- Point d'entrée client de StarBastionTD

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Remotes.Remotes)
local EffectsController = require(script.Parent.EffectsController)
local PlacementController = require(script.Parent.PlacementController)
local UIController = require(script.Parent.UIController)

local remotes = Remotes.Get()

EffectsController.Init()
PlacementController.Init()
UIController.Init()

remotes.StateSync.OnClientEvent:Connect(function(pState: any)
	if typeof(pState) == "table" then
		UIController.UpdatePlayerState(pState)
	end
end)

remotes.MatchSync.OnClientEvent:Connect(function(mState: any)
	if typeof(mState) == "table" then
		UIController.UpdateMatchState(mState)
	end
end)

remotes.EffectBroadcast.OnClientEvent:Connect(function(eventType: string, payload: any)
	EffectsController.HandleBroadcast(eventType, payload)
	if eventType == "BossSpawned" then
		UIController.ShowToast("⚠️ BOSS : MÉCHA DE SIÈGE EN APPROCHE !", Color3.fromRGB(244, 63, 94))
	end
end)

-- Demande explicite d'état initial (zéro race condition)
task.spawn(function()
	local ok, res = pcall(function()
		return remotes.ActionRequest:InvokeServer("GetState")
	end)
	if ok and typeof(res) == "table" and res.Ok and res.Data then
		if res.Data.Match then
			UIController.UpdateMatchState(res.Data.Match)
		end
		if res.Data.Player then
			UIController.UpdatePlayerState(res.Data.Player)
		end
	end
end)

print("[StarBastionTD] Client initialisé — défends le Bastion !")
