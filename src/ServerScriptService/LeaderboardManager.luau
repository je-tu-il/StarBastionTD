--!strict
-- ServerScriptService/LeaderboardManager.luau
-- Classements "Aujourd'hui" (Defi du jour) et "Record infini" (vague + score en un entier)
-- via OrderedDataStore avec fallback memoire Studio, cache lecture 120s, ecriture max 120s / fin de partie,
-- UpdateAsync gardant le max, rivaux IA honnetes (jamais ecrits en DataStore), et mise a jour du panneau 3D.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local FormatNumber = require(ReplicatedStorage.Modules.FormatNumber)
local ReplayLogic = require(ReplicatedStorage.Modules.ReplayLogic)
local DataManager = require(script.Parent.DataManager)

local LeaderboardManager = {}

local REFRESH_INTERVAL = 120
local WRITE_THROTTLE = 120

local dailyCache: { ReplayLogic.LeaderboardEntry } = {}
local endlessCache: { ReplayLogic.LeaderboardEntry } = {}
local dailyRealMem: { [number]: { Name: string, Score: number } } = {}
local endlessRealMem: { [number]: { Name: string, Score: number } } = {}
local cachedDayId = ReplayLogic.GetDayId()
local lastReadAt = 0
local lastWritePerPlayer: { [string]: number } = {}
local nameCache: { [number]: string } = {}
local warnedStore = false

local function getOrderedStore(storeName: string): OrderedDataStore?
	local ok, res = pcall(function()
		return DataStoreService:GetOrderedDataStore(storeName)
	end)
	if ok and res then
		return res
	end
	if not warnedStore then
		warnedStore = true
		warn("[StarBastionTD LeaderboardManager] OrderedDataStore indisponible - mode memoire Studio actif.")
	end
	return nil
end

local function resolveUserName(userId: number): string
	if nameCache[userId] then
		return nameCache[userId]
	end
	local p = Players:GetPlayerByUserId(userId)
	if p then
		nameCache[userId] = p.DisplayName ~= "" and p.DisplayName or p.Name
		return nameCache[userId]
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	if ok and typeof(name) == "string" and name ~= "" then
		nameCache[userId] = name
		return name
	end
	return "Joueur #" .. tostring(userId)
end

local function rebuildCachesFromMemory()
	local dailyReals: { ReplayLogic.LeaderboardEntry } = {}
	for uid, rec in pairs(dailyRealMem) do
		table.insert(dailyReals, {
			UserId = uid,
			Name = rec.Name,
			Score = rec.Score,
			Wave = nil,
			IsAI = false,
			Rank = 0,
		})
	end
	dailyCache = ReplayLogic.MergeWithAIRivals(dailyReals, "Daily")

	local endlessReals: { ReplayLogic.LeaderboardEntry } = {}
	for uid, rec in pairs(endlessRealMem) do
		local w = ReplayLogic.DecodeEndlessRecord(rec.Score)
		table.insert(endlessReals, {
			UserId = uid,
			Name = rec.Name,
			Score = rec.Score,
			Wave = w,
			IsAI = false,
			Rank = 0,
		})
	end
	endlessCache = ReplayLogic.MergeWithAIRivals(endlessReals, "Endless")
end

-- Met a jour le grand panneau 3D pres du Chateau dans Workspace.Map
function LeaderboardManager.UpdateWorldBoard()
	local mapFolder = Workspace:FindFirstChild("Map")
	if not mapFolder then
		return
	end
	local board = mapFolder:FindFirstChild("LeaderboardBoard", true)
	if not board then
		return
	end
	local screen = board:FindFirstChild("BoardSurfaceGui", true)
	if not screen or not screen:IsA("SurfaceGui") then
		return
	end

	local endlessCol = screen:FindFirstChild("EndlessRows", true)
	if endlessCol then
		for i = 1, 5 do
			local lbl = endlessCol:FindFirstChild("Row_" .. tostring(i))
			if lbl and lbl:IsA("TextLabel") then
				local entry = endlessCache[i]
				if entry then
					local w, sc = ReplayLogic.DecodeEndlessRecord(entry.Score)
					lbl.Text = string.format("#%d  %s  -  V.%d (%s)", i, entry.Name, w, FormatNumber.Abbreviate(sc))
				else
					lbl.Text = string.format("#%d  ---", i)
				end
			end
		end
	end

	local dailyCol = screen:FindFirstChild("DailyRows", true)
	if dailyCol then
		for i = 1, 5 do
			local lbl = dailyCol:FindFirstChild("Row_" .. tostring(i))
			if lbl and lbl:IsA("TextLabel") then
				local entry = dailyCache[i]
				if entry then
					lbl.Text = string.format("#%d  %s  -  %s pts", i, entry.Name, FormatNumber.Abbreviate(entry.Score))
				else
					lbl.Text = string.format("#%d  ---", i)
				end
			end
		end
	end
end

function LeaderboardManager.Refresh(force: boolean?)
	local now = os.clock()
	local today = ReplayLogic.GetDayId()
	if today ~= cachedDayId then
		cachedDayId = today
		table.clear(dailyRealMem)
		force = true
	end
	if not force and (now - lastReadAt) < REFRESH_INTERVAL and #endlessCache > 0 then
		return
	end
	lastReadAt = now

	local dailyStore = getOrderedStore("StarBastionTD_Daily_" .. tostring(today))
	local endlessStore = getOrderedStore("StarBastionTD_Endless_v1")

	if dailyStore then
		local ok, pages = pcall(function()
			return dailyStore:GetSortedAsync(false, 15)
		end)
		if ok and pages then
			local list = pages:GetCurrentPage()
			for _, item in ipairs(list) do
				local uid = tonumber(string.match(tostring(item.key), "%d+"))
				if uid and typeof(item.value) == "number" then
					local prev = dailyRealMem[uid]
					if not prev or item.value > prev.Score then
						dailyRealMem[uid] = { Name = resolveUserName(uid), Score = math.floor(item.value) }
					end
				end
			end
		end
	end

	if endlessStore then
		local ok, pages = pcall(function()
			return endlessStore:GetSortedAsync(false, 15)
		end)
		if ok and pages then
			local list = pages:GetCurrentPage()
			for _, item in ipairs(list) do
				local uid = tonumber(string.match(tostring(item.key), "%d+"))
				if uid and typeof(item.value) == "number" then
					local prev = endlessRealMem[uid]
					if not prev or item.value > prev.Score then
						endlessRealMem[uid] = { Name = resolveUserName(uid), Score = math.floor(item.value) }
					end
				end
			end
		end
	end

	rebuildCachesFromMemory()
	LeaderboardManager.UpdateWorldBoard()
end

local function writeMaxOrdered(store: OrderedDataStore?, key: string, newScore: number)
	if not store or newScore <= 0 then
		return
	end
	pcall(function()
		store:UpdateAsync(key, function(oldVal: any)
			local oldNum = if typeof(oldVal) == "number" then oldVal else 0
			if newScore > oldNum then
				return math.floor(newScore)
			end
			return nil
		end)
	end)
end

-- Soumet un score (en fin de partie force=true, ou periodiquement max 1 fois / 120s si le score a monte)
function LeaderboardManager.SubmitEndless(player: Player, wave: number, score: number, force: boolean?)
	if wave <= 0 then
		return
	end
	local encoded = ReplayLogic.EncodeEndlessRecord(wave, score)
	local d = DataManager.Get(player)
	if d and encoded > d.BestEndlessEncoded then
		d.BestEndlessEncoded = encoded
		if wave > d.BestWave then
			d.BestWave = wave
		end
		if score > d.BestScore then
			d.BestScore = math.floor(score)
		end
		DataManager.MarkDirty(player)
	end

	local prev = endlessRealMem[player.UserId]
	local improved = (not prev) or (encoded > prev.Score)
	if improved then
		endlessRealMem[player.UserId] = {
			Name = if player.DisplayName ~= "" then player.DisplayName else player.Name,
			Score = encoded,
		}
		rebuildCachesFromMemory()
		LeaderboardManager.UpdateWorldBoard()
	end

	if not improved and not force then
		return
	end

	local throttleKey = "E_" .. tostring(player.UserId)
	local now = os.clock()
	if not force and (now - (lastWritePerPlayer[throttleKey] or 0)) < WRITE_THROTTLE then
		return
	end
	lastWritePerPlayer[throttleKey] = now

	task.spawn(function()
		local store = getOrderedStore("StarBastionTD_Endless_v1")
		writeMaxOrdered(store, "U_" .. tostring(player.UserId), encoded)
	end)
end

function LeaderboardManager.SubmitDaily(player: Player, score: number, force: boolean?, matchDay: number?)
	local sc = math.floor(score)
	if sc <= 0 then
		return
	end
	local today = ReplayLogic.GetDayId()
	-- Une partie commencee avant minuit ne compte pas pour le defi du lendemain
	if matchDay and matchDay ~= today then
		return
	end
	if today ~= cachedDayId then
		cachedDayId = today
		table.clear(dailyRealMem)
	end
	local d = DataManager.Get(player)
	if d then
		if d.BestDailyDay ~= today then
			d.BestDailyDay = today
			d.BestDailyScore = 0
		end
		if sc > d.BestDailyScore then
			d.BestDailyScore = sc
			DataManager.MarkDirty(player)
		end
	end

	local prev = dailyRealMem[player.UserId]
	local improved = (not prev) or (sc > prev.Score)
	if improved then
		dailyRealMem[player.UserId] = {
			Name = if player.DisplayName ~= "" then player.DisplayName else player.Name,
			Score = sc,
		}
		rebuildCachesFromMemory()
		LeaderboardManager.UpdateWorldBoard()
	end

	if not improved and not force then
		return
	end

	local throttleKey = "D_" .. tostring(player.UserId)
	local now = os.clock()
	if not force and (now - (lastWritePerPlayer[throttleKey] or 0)) < WRITE_THROTTLE then
		return
	end
	lastWritePerPlayer[throttleKey] = now

	task.spawn(function()
		local store = getOrderedStore("StarBastionTD_Daily_" .. tostring(today))
		writeMaxOrdered(store, "U_" .. tostring(player.UserId), sc)
	end)
end

function LeaderboardManager.GetNextRivalForPlayer(userId: number, mode: "Daily" | "Endless", currentValue: number): { Name: string, Diff: number, TargetWave: number?, IsAI: boolean }?
	local list = if mode == "Daily" then dailyCache else endlessCache
	local nextEntry = ReplayLogic.FindNextRival(list, currentValue, userId)
	if not nextEntry then
		return nil
	end
	if mode == "Daily" then
		return {
			Name = nextEntry.Name,
			Diff = math.max(1, nextEntry.Score - math.floor(currentValue)),
			IsAI = nextEntry.IsAI,
		}
	else
		local targetW, targetS = ReplayLogic.DecodeEndlessRecord(nextEntry.Score)
		local curW, curS = ReplayLogic.DecodeEndlessRecord(currentValue)
		local diff = if targetW > curW then (targetW - curW) else math.max(1, targetS - curS)
		return {
			Name = nextEntry.Name,
			Diff = diff,
			TargetWave = targetW,
			IsAI = nextEntry.IsAI,
		}
	end
end

function LeaderboardManager.GetPayload(player: Player): { [string]: any }
	LeaderboardManager.Refresh(false)
	local endlessFormatted = {}
	for _, e in ipairs(endlessCache) do
		local w, sc = ReplayLogic.DecodeEndlessRecord(e.Score)
		table.insert(endlessFormatted, {
			Rank = e.Rank,
			UserId = e.UserId,
			Name = e.Name,
			Wave = w,
			Score = sc,
			IsAI = e.IsAI,
			IsSelf = e.UserId == player.UserId,
		})
	end
	local dailyFormatted = {}
	for _, e in ipairs(dailyCache) do
		table.insert(dailyFormatted, {
			Rank = e.Rank,
			UserId = e.UserId,
			Name = e.Name,
			Score = e.Score,
			IsAI = e.IsAI,
			IsSelf = e.UserId == player.UserId,
		})
	end
	return {
		DayId = cachedDayId,
		Daily = dailyFormatted,
		Endless = endlessFormatted,
	}
end

function LeaderboardManager.Init()
	rebuildCachesFromMemory()
	LeaderboardManager.UpdateWorldBoard()
	task.spawn(function()
		LeaderboardManager.Refresh(true)
		while true do
			task.wait(REFRESH_INTERVAL)
			LeaderboardManager.Refresh(true)
		end
	end)
end

return LeaderboardManager
