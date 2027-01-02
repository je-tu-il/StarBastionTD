--!strict
-- ServerScriptService/Main.server.luau
-- Point d'entree serveur de StarBastionTD.
-- Reutilise Workspace.Map s'il a ete construit en mode Edit, sinon construit la carte.
-- Initialise classements, progression, quetes, cartes de pouvoir, votes, vagues et tours.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage.Remotes.Remotes)
local DataManager = require(script.Parent.DataManager)
local MapBuilder = require(script.Parent.MapBuilder)
local LeaderboardManager = require(script.Parent.LeaderboardManager)
local ProgressionManager = require(script.Parent.ProgressionManager)
local WaveManager = require(script.Parent.WaveManager)
local TowerManager = require(script.Parent.TowerManager)
local VoteManager = require(script.Parent.VoteManager)
local Economy = require(script.Parent.Economy)
local SelfTest = require(script.Parent.SelfTest)

Remotes.Get()
MapBuilder.Build(Workspace)
DataManager.Init()
LeaderboardManager.Init()
WaveManager.Init()
TowerManager.Init()
Economy.Init()

WaveManager.SetCallbacks(
	function()
		TowerManager.ClearAll()
	end,
	function(waveNum: number, isDaily: boolean)
		TowerManager.PayFarms(waveNum, isDaily)
	end
)

SelfTest.Run()

local function onPlayerAdded(player: Player)
	local d = DataManager.LoadPlayer(player)
	-- Un joueur qui arrive en cours de partie recoit un or de depart adapte a la vague
	WaveManager.NotePlayerJoined(player)
	local currentWave = math.max(1, WaveManager.GetCurrentWave())
	d.Gold = WaveManager.ComputeStartGoldForPlayer(player, currentWave)

	ProgressionManager.RefreshCastlePrestige()
	task.defer(function()
		DataManager.SyncClient(player)
		WaveManager.BroadcastMatch()
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(function(player: Player)
	WaveManager.OnPlayerLeaving(player)
	TowerManager.RemovePlayerTowers(player.UserId)
	VoteManager.OnPlayerLeaving(player)
	DataManager.UnloadPlayer(player)
	ProgressionManager.RefreshCastlePrestige()
	WaveManager.BroadcastMatch()
end)

for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, p)
end
