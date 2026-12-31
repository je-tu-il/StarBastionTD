--!strict
-- ServerScriptService/DataManager.luau
-- Sauvegarde persistante DataStoreService (Gemmes, Victoires, Meilleure Vague, Tours débloquées,
-- Traits par tour, Quêtes, Codes Promo, Cadeaux de session, Langue) + Or en match.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local Towers = require(ReplicatedStorage.Config.Towers)
local Remotes = require(ReplicatedStorage.Remotes.Remotes)

export type PlayerData = {
	Gems: number,
	Wins: number,
	BestWave: number,
	UnlockedTowers: { [string]: boolean },
	TowerTraits: { [string]: string }, -- [towerId] = traitId
	TowersPlaced: number,
	TowersUpgraded: number,
	EnemiesDefeated: number,
	TraitRerolls: number,
	ClaimedQuests: { [string]: boolean },
	RedeemedCodes: { [string]: boolean },
	Language: string,
	-- Session / Match (non persistés)
	Gold: number,
	ClaimedGiftsSession: { [string]: boolean },
	SessionStartTime: number,
	LastOrbitalAt: number,
}

local DataManager = {}

local profiles: { [number]: PlayerData } = {}
local dirtyFlags: { [number]: boolean } = {}
local dataStore: DataStore? = nil
local warned = false

local function getStore(): DataStore?
	if dataStore then
		return dataStore
	end
	local ok, res = pcall(function()
		return DataStoreService:GetDataStore(GameConfig.DATASTORE_NAME)
	end)
	if ok and res then
		dataStore = res
		return dataStore
	end
	if not warned then
		warned = true
		warn("[StarBastionTD DataManager] DataStore indisponible (Studio sans API Services) — fallback mémoire actif.")
	end
	return nil
end

local function createDefaultData(): PlayerData
	return {
		Gems = 120, -- Petit capital de départ pour tester un reroll de Trait ou économiser pour le Mortier !
		Wins = 0,
		BestWave = 0,
		UnlockedTowers = {
			laser_turret = true,
			frost_spire = true,
		},
		TowerTraits = {
			laser_turret = "none",
			frost_spire = "none",
		},
		TowersPlaced = 0,
		TowersUpgraded = 0,
		EnemiesDefeated = 0,
		TraitRerolls = 0,
		ClaimedQuests = {},
		RedeemedCodes = {},
		Language = "FR",
		Gold = GameConfig.DIFFICULTIES_BY_ID.normal.StartGold,
		ClaimedGiftsSession = {},
		SessionStartTime = os.clock(),
		LastOrbitalAt = -999,
	}
end

local function reconcile(raw: any): PlayerData
	local d = createDefaultData()
	if typeof(raw) ~= "table" then
		return d
	end
	d.Gems = if typeof(raw.Gems) == "number" then math.max(0, math.floor(raw.Gems)) else d.Gems
	d.Wins = if typeof(raw.Wins) == "number" then math.max(0, math.floor(raw.Wins)) else 0
	d.BestWave = if typeof(raw.BestWave) == "number" then math.max(0, math.floor(raw.BestWave)) else 0

	if typeof(raw.UnlockedTowers) == "table" then
		for k, v in pairs(raw.UnlockedTowers) do
			if typeof(k) == "string" and v == true and Towers.BY_ID[k] then
				d.UnlockedTowers[k] = true
			end
		end
	end
	if typeof(raw.TowerTraits) == "table" then
		for k, tr in pairs(raw.TowerTraits) do
			if typeof(k) == "string" and typeof(tr) == "string" and Towers.BY_ID[k] and Towers.TRAITS_BY_ID[tr] then
				d.TowerTraits[k] = tr
			end
		end
	end

	d.TowersPlaced = if typeof(raw.TowersPlaced) == "number" then math.max(0, math.floor(raw.TowersPlaced)) else 0
	d.TowersUpgraded = if typeof(raw.TowersUpgraded) == "number" then math.max(0, math.floor(raw.TowersUpgraded)) else 0
	d.EnemiesDefeated = if typeof(raw.EnemiesDefeated) == "number" then math.max(0, math.floor(raw.EnemiesDefeated)) else 0
	d.TraitRerolls = if typeof(raw.TraitRerolls) == "number" then math.max(0, math.floor(raw.TraitRerolls)) else 0

	if typeof(raw.ClaimedQuests) == "table" then
		for k, v in pairs(raw.ClaimedQuests) do
			if typeof(k) == "string" and v == true then
				d.ClaimedQuests[k] = true
			end
		end
	end
	if typeof(raw.RedeemedCodes) == "table" then
		for k, v in pairs(raw.RedeemedCodes) do
			if typeof(k) == "string" and v == true then
				d.RedeemedCodes[k] = true
			end
		end
	end
	if raw.Language == "EN" or raw.Language == "FR" then
		d.Language = raw.Language
	end
	return d
end

local function updateLeaderstats(player: Player, d: PlayerData)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		ls = Instance.new("Folder")
		ls.Name = "leaderstats"
		ls.Parent = player

		local g = Instance.new("NumberValue")
		g.Name = "Gems"
		g.Parent = ls

		local w = Instance.new("IntValue")
		w.Name = "Wins"
		w.Parent = ls

		local bw = Instance.new("IntValue")
		bw.Name = "BestWave"
		bw.Parent = ls
	end
	local g = ls:FindFirstChild("Gems")
	if g and g:IsA("NumberValue") then g.Value = d.Gems end
	local w = ls:FindFirstChild("Wins")
	if w and w:IsA("IntValue") then w.Value = d.Wins end
	local bw = ls:FindFirstChild("BestWave")
	if bw and bw:IsA("IntValue") then bw.Value = d.BestWave end
end

function DataManager.Get(player: Player): PlayerData?
	return profiles[player.UserId]
end

function DataManager.MarkDirty(player: Player)
	dirtyFlags[player.UserId] = true
end

function DataManager.BuildClientPayload(player: Player): { [string]: any }?
	local d = profiles[player.UserId]
	if not d then
		return nil
	end
	updateLeaderstats(player, d)
	local now = os.clock()
	local orbitalRem = math.max(0, math.ceil((d.LastOrbitalAt + GameConfig.MATCH.OrbitalStrikeCooldown) - now))
	return {
		Gold = math.floor(d.Gold),
		Gems = math.floor(d.Gems),
		Wins = d.Wins,
		BestWave = d.BestWave,
		UnlockedTowers = d.UnlockedTowers,
		TowerTraits = d.TowerTraits,
		TowersPlaced = d.TowersPlaced,
		TowersUpgraded = d.TowersUpgraded,
		EnemiesDefeated = d.EnemiesDefeated,
		TraitRerolls = d.TraitRerolls,
		ClaimedQuests = d.ClaimedQuests,
		RedeemedCodes = d.RedeemedCodes,
		ClaimedGiftsSession = d.ClaimedGiftsSession,
		SessionElapsed = math.floor(now - d.SessionStartTime),
		OrbitalCooldown = orbitalRem,
		Language = d.Language,
	}
end

function DataManager.SyncClient(player: Player)
	local payload = DataManager.BuildClientPayload(player)
	if payload then
		Remotes.Get().StateSync:FireClient(player, payload)
	end
end

function DataManager.LoadPlayer(player: Player): PlayerData
	local store = getStore()
	local raw: any = nil
	if store then
		for attempt = 1, 3 do
			local ok, res = pcall(function()
				return store:GetAsync("Player_" .. tostring(player.UserId))
			end)
			if ok then
				raw = res
				break
			end
			task.wait(0.5 * attempt)
		end
	end
	local d = reconcile(raw)
	profiles[player.UserId] = d
	dirtyFlags[player.UserId] = false
	updateLeaderstats(player, d)
	return d
end

function DataManager.SavePlayer(player: Player, force: boolean?)
	local uid = player.UserId
	local d = profiles[uid]
	if not d or (not force and not dirtyFlags[uid]) then
		return
	end
	local store = getStore()
	if not store then
		return
	end
	local toSave = {
		Gems = d.Gems,
		Wins = d.Wins,
		BestWave = d.BestWave,
		UnlockedTowers = d.UnlockedTowers,
		TowerTraits = d.TowerTraits,
		TowersPlaced = d.TowersPlaced,
		TowersUpgraded = d.TowersUpgraded,
		EnemiesDefeated = d.EnemiesDefeated,
		TraitRerolls = d.TraitRerolls,
		ClaimedQuests = d.ClaimedQuests,
		RedeemedCodes = d.RedeemedCodes,
		Language = d.Language,
	}
	for attempt = 1, 3 do
		local ok = pcall(function()
			store:SetAsync("Player_" .. tostring(uid), toSave)
		end)
		if ok then
			dirtyFlags[uid] = false
			return
		end
		task.wait(0.5 * attempt)
	end
end

function DataManager.UnloadPlayer(player: Player)
	DataManager.SavePlayer(player, true)
	profiles[player.UserId] = nil
	dirtyFlags[player.UserId] = nil
end

function DataManager.Init()
	task.spawn(function()
		while true do
			task.wait(GameConfig.AUTOSAVE_INTERVAL)
			for _, p in ipairs(Players:GetPlayers()) do
				DataManager.SavePlayer(p, false)
			end
		end
	end)
	game:BindToClose(function()
		if RunService:IsStudio() then
			task.wait(0.2)
		end
		for _, p in ipairs(Players:GetPlayers()) do
			DataManager.SavePlayer(p, true)
		end
	end)
end

return DataManager
