--!strict
-- ServerScriptService/Main.server.luau
-- Point d'entrée serveur de StarBastionTD

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Remotes.Remotes)
local DataManager = require(script.Parent.DataManager)
local MapBuilder = require(script.Parent.MapBuilder)
local WaveManager = require(script.Parent.WaveManager)
local TowerManager = require(script.Parent.TowerManager)
local Economy = require(script.Parent.Economy)
local SelfTest = require(script.Parent.SelfTest)

Remotes.Get()
MapBuilder.Build("emerald_valley")
DataManager.Init()
WaveManager.Init()
TowerManager.Init()
Economy.Init()

WaveManager.SetCallbacks(
	function(_waveNum: number)
		TowerManager.GrantWaveFarmIncome()
	end,
	function()
		TowerManager.ClearAll()
	end
)

SelfTest.Run()

local function onPlayerAdded(player: Player)
	DataManager.LoadPlayer(player)
	task.defer(function()
		DataManager.SyncClient(player)
		WaveManager.BroadcastMatch()
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(function(player: Player)
	DataManager.UnloadPlayer(player)
end)

for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, p)
end

-- Démarre automatiquement une partie sur Vallée d'Émeraude en Normal dès qu'un joueur rejoint (action immédiate !)
task.spawn(function()
	while #Players:GetPlayers() == 0 do
		task.wait(0.5)
	end
	task.wait(1.0)
	if WaveManager.GetMatchState().Phase == "Lobby" then
		WaveManager.StartMatch("emerald_valley", "normal")
	end
end)

print("[StarBastionTD] Serveur prêt — 2 cartes, 3 difficultés, Mode Infini & 6 Tours actifs !")
