--!strict
-- ServerScriptService/SelfTest.luau
-- Auto-test runtime exécuté au démarrage dans Roblox Studio

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local Towers = require(ReplicatedStorage.Config.Towers)
local Remotes = require(ReplicatedStorage.Remotes.Remotes)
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
	check("MapBuilt", Workspace:FindFirstChild("StarBastionMap") ~= nil)
	check("PathClearanceCheck", MapBuilder.DistanceToPath(GameConfig.MAPS[1].Waypoints[1], "emerald_valley") < 0.1)
	check("SixTowersWithFourLevels", #Towers.LIST == 6 and #Towers.LIST[1].Levels == 4)

	local traitWeightSum = 0
	for _, tr in ipairs(Towers.TRAITS) do
		traitWeightSum += tr.Weight
	end
	check("TraitWeightsSum100", traitWeightSum == 100)

	local waveRefsOk = true
	for w = 1, 20 do
		local wd = GameConfig.GetWaveDefinition(w)
		for _, g in ipairs(wd.Groups) do
			if not GameConfig.ENEMIES[g.EnemyId] then
				waveRefsOk = false
			end
		end
	end
	check("All20WavesValid", waveRefsOk)

	print(string.format("[StarBastionTD SelfTest] %s (%d/%d checks)", if passed == total then "PASS" else "PARTIAL", passed, total))
	return passed == total
end

return SelfTest
