--!strict
-- ServerScriptService/DataManager.luau
-- Gestion des donnees joueur avec sauvegarde DataStoreService optionnelle (fallback memoire dans Studio).
-- Regle de securite : si GetAsync echoue, le profil est marque "LoadFailed" et n'est JAMAIS sauvegarde
-- pour ne jamais ecraser une vraie sauvegarde. Reconcile preserve toutes les anciennes sauvegardes.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local Towers = require(ReplicatedStorage.Config.Towers)
local ProgressionConfig = require(ReplicatedStorage.Config.ProgressionConfig)
local Companions = require(ReplicatedStorage.Config.Companions)
local QuestsConfig = require(ReplicatedStorage.Config.QuestsConfig)
local ReplayLogic = require(ReplicatedStorage.Modules.ReplayLogic)
local Remotes = require(ReplicatedStorage.Remotes.Remotes)

export type PlayerData = {
	-- Persistants existants
	Wins: number,
	BestWave: number,
	-- Persistants rejouabilite
	Stars: number,
	Level: number,
	XP: number,
	Rebirths: number,
	BestScore: number,
	BestEndlessEncoded: number,
	BestDailyDay: number,
	BestDailyScore: number,
	UnlockedDifficulties: { [string]: boolean },
	UnlockedTowers: { [string]: boolean },
	Loadout: { string },
	LabLevels: { [string]: number },
	Companions: { [string]: number }, -- [compId] = level (1..10)
	EquippedCompanion: string?,
	CompanionPity: number,
	QuestDayId: number,
	QuestProgress: { [string]: number },
	QuestClaimed: { [string]: boolean },
	StreakDays: number,
	LastStreakClaimDay: number,
	-- Session / Match (non persistants)
	Gold: number,
	TowersPlaced: number,
	TowersUpgraded: number,
	EnemiesDefeated: number,
	MatchScore: number,
	MatchDamage: number,
	MatchKills: number,
	ActiveCards: { [string]: number },
	PendingCardOffer: { string }?,
	FreeTowersLeftThisWave: number,
	LastEndSummary: any?,
}

local DataManager = {}

local profiles: { [number]: PlayerData } = {}
local dirtyFlags: { [number]: boolean } = {}
local loadFailedFlags: { [number]: boolean } = {}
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
		warn("[StarBastionTD DataManager] DataStore indisponible (Studio sans API Services) - fallback memoire actif.")
	end
	return nil
end

local function createDefaultData(): PlayerData
	local unlockedTowers: { [string]: boolean } = {}
	for _, id in ipairs(Towers.STARTER_IDS) do
		unlockedTowers[id] = true
	end
	local labLevels: { [string]: number } = {}
	for _, upg in ipairs(ProgressionConfig.LAB_UPGRADES) do
		labLevels[upg.Id] = 0
	end
	local dayId = ReplayLogic.GetDayId()
	return {
		Wins = 0,
		BestWave = 0,
		Stars = 0,
		Level = 1,
		XP = 0,
		Rebirths = 0,
		BestScore = 0,
		BestEndlessEncoded = 0,
		BestDailyDay = dayId,
		BestDailyScore = 0,
		UnlockedDifficulties = {
			easy = true,
			normal = true,
			hard = false,
			nightmare = false,
		},
		UnlockedTowers = unlockedTowers,
		Loadout = table.clone(Towers.STARTER_IDS),
		LabLevels = labLevels,
		Companions = {},
		EquippedCompanion = nil,
		CompanionPity = 0,
		QuestDayId = dayId,
		QuestProgress = {},
		QuestClaimed = {},
		StreakDays = 0,
		LastStreakClaimDay = 0,
		-- Session
		Gold = GameConfig.MATCH.StartGold,
		TowersPlaced = 0,
		TowersUpgraded = 0,
		EnemiesDefeated = 0,
		MatchScore = 0,
		MatchDamage = 0,
		MatchKills = 0,
		ActiveCards = {},
		PendingCardOffer = nil,
		FreeTowersLeftThisWave = 0,
		LastEndSummary = nil,
	}
end

-- Expose reconcile pour SelfTest et compatibilite ascendante des anciennes sauvegardes
function DataManager.Reconcile(raw: any): PlayerData
	local d = createDefaultData()
	if typeof(raw) ~= "table" then
		return d
	end

	d.Wins = if typeof(raw.Wins) == "number" then math.max(0, math.floor(raw.Wins)) else 0
	d.BestWave = if typeof(raw.BestWave) == "number" then math.max(0, math.floor(raw.BestWave)) else 0
	d.Stars = if typeof(raw.Stars) == "number" then math.max(0, math.floor(raw.Stars)) else 0
	d.Level = if typeof(raw.Level) == "number" then math.max(1, math.floor(raw.Level)) else 1
	d.XP = if typeof(raw.XP) == "number" then math.max(0, math.floor(raw.XP)) else 0
	d.Rebirths = if typeof(raw.Rebirths) == "number" then math.max(0, math.floor(raw.Rebirths)) else 0
	d.BestScore = if typeof(raw.BestScore) == "number" then math.max(0, math.floor(raw.BestScore)) else 0
	d.BestEndlessEncoded = if typeof(raw.BestEndlessEncoded) == "number"
		then math.max(0, math.floor(raw.BestEndlessEncoded))
		else ReplayLogic.EncodeEndlessRecord(d.BestWave, d.BestScore)

	local today = ReplayLogic.GetDayId()
	if typeof(raw.BestDailyDay) == "number" and math.floor(raw.BestDailyDay) == today then
		d.BestDailyDay = today
		d.BestDailyScore = if typeof(raw.BestDailyScore) == "number" then math.max(0, math.floor(raw.BestDailyScore)) else 0
	else
		d.BestDailyDay = today
		d.BestDailyScore = 0
	end

	if typeof(raw.UnlockedDifficulties) == "table" then
		for _, diff in ipairs(GameConfig.DIFFICULTIES) do
			if raw.UnlockedDifficulties[diff.Id] == true then
				d.UnlockedDifficulties[diff.Id] = true
			end
		end
	end
	d.UnlockedDifficulties.easy = true
	d.UnlockedDifficulties.normal = true

	if typeof(raw.UnlockedTowers) == "table" then
		for _, tDef in ipairs(Towers.LIST) do
			if raw.UnlockedTowers[tDef.Id] == true then
				d.UnlockedTowers[tDef.Id] = true
			end
		end
	end
	for _, id in ipairs(Towers.STARTER_IDS) do
		d.UnlockedTowers[id] = true
	end

	local maxSlots = ProgressionConfig.GetMaxTeamSize(d.Rebirths)
	if typeof(raw.Loadout) == "table" then
		local clean: { string } = {}
		local seen: { [string]: boolean } = {}
		for _, id in ipairs(raw.Loadout) do
			if typeof(id) == "string" and Towers.BY_ID[id] and d.UnlockedTowers[id] and not seen[id] then
				seen[id] = true
				table.insert(clean, id)
				if #clean >= maxSlots then
					break
				end
			end
		end
		for _, starterId in ipairs(Towers.STARTER_IDS) do
			if #clean >= 4 then
				break
			end
			if not seen[starterId] then
				seen[starterId] = true
				table.insert(clean, starterId)
			end
		end
		if #clean >= 1 then
			d.Loadout = clean
		end
	end

	if typeof(raw.LabLevels) == "table" then
		for _, upg in ipairs(ProgressionConfig.LAB_UPGRADES) do
			local v = raw.LabLevels[upg.Id]
			if typeof(v) == "number" then
				d.LabLevels[upg.Id] = math.clamp(math.floor(v), 0, upg.MaxLevel)
			end
		end
	end

	if typeof(raw.Companions) == "table" then
		for cid, lv in pairs(raw.Companions) do
			if typeof(cid) == "string" and Companions.BY_ID[cid] and typeof(lv) == "number" and lv >= 1 then
				d.Companions[cid] = math.clamp(math.floor(lv), 1, Companions.MAX_LEVEL)
			end
		end
	end
	if typeof(raw.EquippedCompanion) == "string" and d.Companions[raw.EquippedCompanion] then
		d.EquippedCompanion = raw.EquippedCompanion
	end
	d.CompanionPity = if typeof(raw.CompanionPity) == "number"
		then math.clamp(math.floor(raw.CompanionPity), 0, Companions.PITY_EPIC_THRESHOLD)
		else 0

	if typeof(raw.QuestDayId) == "number" and math.floor(raw.QuestDayId) == today then
		d.QuestDayId = today
		if typeof(raw.QuestProgress) == "table" then
			for qid, val in pairs(raw.QuestProgress) do
				if typeof(qid) == "string" and typeof(val) == "number" then
					d.QuestProgress[qid] = math.max(0, math.floor(val))
				end
			end
		end
		if typeof(raw.QuestClaimed) == "table" then
			for qid, flag in pairs(raw.QuestClaimed) do
				if typeof(qid) == "string" and flag == true then
					d.QuestClaimed[qid] = true
				end
			end
		end
	else
		d.QuestDayId = today
		d.QuestProgress = {}
		d.QuestClaimed = {}
	end

	d.StreakDays = if typeof(raw.StreakDays) == "number" then math.clamp(math.floor(raw.StreakDays), 0, 7) else 0
	d.LastStreakClaimDay = if typeof(raw.LastStreakClaimDay) == "number" then math.max(0, math.floor(raw.LastStreakClaimDay)) else 0

	return d
end

local function syncPlayerAttributes(player: Player, d: PlayerData)
	player:SetAttribute("EquippedCompanion", d.EquippedCompanion or "")
	player:SetAttribute("RebirthRank", d.Rebirths)
	player:SetAttribute("PlayerLevel", d.Level)
end

local function updateLeaderstats(player: Player, d: PlayerData)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		ls = Instance.new("Folder")
		ls.Name = "leaderstats"
		ls.Parent = player

		local w = Instance.new("IntValue")
		w.Name = "Victoires"
		w.Parent = ls

		local bw = Instance.new("IntValue")
		bw.Name = "MeilleureVague"
		bw.Parent = ls

		local rb = Instance.new("IntValue")
		rb.Name = "Renaissances"
		rb.Parent = ls
	end
	local w = ls:FindFirstChild("Victoires")
	if w and w:IsA("IntValue") then
		w.Value = d.Wins
	end
	local bw = ls:FindFirstChild("MeilleureVague")
	if bw and bw:IsA("IntValue") then
		bw.Value = d.BestWave
	end
	local rb = ls:FindFirstChild("Renaissances")
	if rb and rb:IsA("IntValue") then
		rb.Value = d.Rebirths
	end
end

function DataManager.Get(player: Player): PlayerData?
	return profiles[player.UserId]
end

function DataManager.IsLoadFailed(userId: number): boolean
	return loadFailedFlags[userId] == true
end

function DataManager.MarkDirty(player: Player)
	dirtyFlags[player.UserId] = true
end

-- Verifie si le joueur a au moins 1 quete ou 1 recompense de serie a reclamer (point rouge HUD)
function DataManager.HasClaimableQuests(d: PlayerData): boolean
	local today = ReplayLogic.GetDayId()
	if d.LastStreakClaimDay < today then
		return true
	end
	local dailyQuests = QuestsConfig.GetDailyQuests(today)
	for _, q in ipairs(dailyQuests) do
		local prog = d.QuestProgress[q.Id] or 0
		if prog >= q.Target and not d.QuestClaimed[q.Id] then
			return true
		end
	end
	return false
end

function DataManager.ResetMatchStats(player: Player, startGold: number?)
	local d = profiles[player.UserId]
	if not d then
		return
	end
	d.Gold = startGold or GameConfig.MATCH.StartGold
	d.TowersPlaced = 0
	d.TowersUpgraded = 0
	d.EnemiesDefeated = 0
	d.MatchScore = 0
	d.MatchDamage = 0
	d.MatchKills = 0
	d.ActiveCards = {}
	d.PendingCardOffer = nil
	d.FreeTowersLeftThisWave = 0
	d.LastEndSummary = nil
	DataManager.SyncClient(player)
end

function DataManager.BuildClientPayload(player: Player): { [string]: any }?
	local d = profiles[player.UserId]
	if not d then
		return nil
	end
	updateLeaderstats(player, d)
	syncPlayerAttributes(player, d)

	local today = ReplayLogic.GetDayId()
	if d.QuestDayId ~= today then
		d.QuestDayId = today
		d.QuestProgress = {}
		d.QuestClaimed = {}
	end
	if d.BestDailyDay ~= today then
		d.BestDailyDay = today
		d.BestDailyScore = 0
	end

	local dailyQuests = QuestsConfig.GetDailyQuests(today)
	local questRows = {}
	for _, q in ipairs(dailyQuests) do
		table.insert(questRows, {
			Id = q.Id,
			TitleFR = q.TitleFR,
			Progress = math.min(q.Target, d.QuestProgress[q.Id] or 0),
			Target = q.Target,
			RewardStars = q.RewardStars,
			RewardXP = q.RewardXP,
			Claimed = d.QuestClaimed[q.Id] == true,
		})
	end

	local nextStreakDay = if d.LastStreakClaimDay == today - 1
		then (if d.StreakDays >= 7 then 1 else d.StreakDays + 1)
		elseif d.LastStreakClaimDay == today then d.StreakDays
		else 1

	return {
		Gold = math.floor(d.Gold),
		Stars = d.Stars,
		Level = d.Level,
		XP = d.XP,
		XpForNext = ProgressionConfig.GetXpForNextLevel(d.Level),
		Rebirths = d.Rebirths,
		RebirthMult = ProgressionConfig.GetRebirthMultiplier(d.Rebirths),
		MaxTeamSize = ProgressionConfig.GetMaxTeamSize(d.Rebirths),
		Wins = d.Wins,
		BestWave = d.BestWave,
		BestScore = d.BestScore,
		BestEndlessEncoded = d.BestEndlessEncoded,
		BestDailyScore = d.BestDailyScore,
		UnlockedDifficulties = d.UnlockedDifficulties,
		UnlockedTowers = d.UnlockedTowers,
		Loadout = d.Loadout,
		LabLevels = d.LabLevels,
		Companions = d.Companions,
		EquippedCompanion = d.EquippedCompanion,
		CompanionPity = d.CompanionPity,
		DailyQuests = questRows,
		StreakDays = d.StreakDays,
		NextStreakDay = nextStreakDay,
		CanClaimStreak = d.LastStreakClaimDay < today,
		HasClaimableQuests = DataManager.HasClaimableQuests(d),
		TowersPlaced = d.TowersPlaced,
		TowersUpgraded = d.TowersUpgraded,
		EnemiesDefeated = d.EnemiesDefeated,
		MatchScore = math.floor(d.MatchScore),
		MatchDamage = math.floor(d.MatchDamage),
		MatchKills = d.MatchKills,
		ActiveCards = d.ActiveCards,
		PendingCardOffer = d.PendingCardOffer,
		FreeTowersLeftThisWave = d.FreeTowersLeftThisWave,
		LastEndSummary = d.LastEndSummary,
		DailyTeam = ReplayLogic.GetDailyTeam(today),
		DayId = today,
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
	local readOk = true
	if store then
		readOk = false
		for attempt = 1, 3 do
			local ok, res = pcall(function()
				return store:GetAsync("Player_" .. tostring(player.UserId))
			end)
			if ok then
				raw = res
				readOk = true
				break
			end
			task.wait(0.5 * attempt)
		end
	end

	local d = DataManager.Reconcile(raw)
	profiles[player.UserId] = d
	dirtyFlags[player.UserId] = false
	loadFailedFlags[player.UserId] = not readOk
	if not readOk then
		warn("[StarBastionTD DataManager] Lecture DataStore echouee pour " .. player.Name .. " : profil marque non charge (sauvegarde bloquee).")
	end
	updateLeaderstats(player, d)
	syncPlayerAttributes(player, d)
	return d
end

function DataManager.SavePlayer(player: Player, force: boolean?)
	local uid = player.UserId
	if loadFailedFlags[uid] then
		return
	end
	local d = profiles[uid]
	if not d or (not force and not dirtyFlags[uid]) then
		return
	end
	local store = getStore()
	if not store then
		return
	end
	local toSave = {
		Wins = d.Wins,
		BestWave = d.BestWave,
		Stars = d.Stars,
		Level = d.Level,
		XP = d.XP,
		Rebirths = d.Rebirths,
		BestScore = d.BestScore,
		BestEndlessEncoded = d.BestEndlessEncoded,
		BestDailyDay = d.BestDailyDay,
		BestDailyScore = d.BestDailyScore,
		UnlockedDifficulties = d.UnlockedDifficulties,
		UnlockedTowers = d.UnlockedTowers,
		Loadout = d.Loadout,
		LabLevels = d.LabLevels,
		Companions = d.Companions,
		EquippedCompanion = d.EquippedCompanion,
		CompanionPity = d.CompanionPity,
		QuestDayId = d.QuestDayId,
		QuestProgress = d.QuestProgress,
		QuestClaimed = d.QuestClaimed,
		StreakDays = d.StreakDays,
		LastStreakClaimDay = d.LastStreakClaimDay,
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
	loadFailedFlags[player.UserId] = nil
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
