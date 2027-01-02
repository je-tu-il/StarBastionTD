--!strict
-- ServerScriptService/QuestManager.luau
-- Quetes du jour (3 par jour dans 14, verifiees cote serveur) + serie de 7 jours croissante.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local QuestsConfig = require(ReplicatedStorage.Config.QuestsConfig)
local ReplayLogic = require(ReplicatedStorage.Modules.ReplayLogic)
local DataManager = require(script.Parent.DataManager)
local ProgressionManager = require(script.Parent.ProgressionManager)

local QuestManager = {}

local function ensureToday(d: DataManager.PlayerData): number
	local today = ReplayLogic.GetDayId()
	if d.QuestDayId ~= today then
		d.QuestDayId = today
		d.QuestProgress = {}
		d.QuestClaimed = {}
	end
	return today
end

-- Enregistre une progression de quete cote serveur (additif ou max pour WaveReached)
function QuestManager.RecordEvent(player: Player, eventKey: string, amount: number, isMaxMetric: boolean?)
	local d = DataManager.Get(player)
	if not d or amount <= 0 then
		return
	end
	local today = ensureToday(d)
	local daily = QuestsConfig.GetDailyQuests(today)
	local changed = false
	for _, q in ipairs(daily) do
		if q.EventKey == eventKey and not d.QuestClaimed[q.Id] then
			local cur = d.QuestProgress[q.Id] or 0
			local nextVal = if isMaxMetric then math.max(cur, math.floor(amount)) else (cur + math.floor(amount))
			nextVal = math.min(q.Target, nextVal)
			if nextVal ~= cur then
				d.QuestProgress[q.Id] = nextVal
				changed = true
			end
		end
	end
	if changed then
		DataManager.MarkDirty(player)
		DataManager.SyncClient(player)
	end
end

-- Recompense de quete verifiee et reclamee une seule fois par jour
function QuestManager.ClaimQuest(player: Player, questId: string): (boolean, string, any?)
	local d = DataManager.Get(player)
	if not d then
		return false, "NoData", nil
	end
	local today = ensureToday(d)
	local daily = QuestsConfig.GetDailyQuests(today)
	local found: QuestsConfig.QuestDef? = nil
	for _, q in ipairs(daily) do
		if q.Id == questId then
			found = q
			break
		end
	end
	if not found then
		return false, "InvalidQuest", nil
	end
	if d.QuestClaimed[questId] then
		return false, "AlreadyClaimed", nil
	end
	local prog = d.QuestProgress[questId] or 0
	if prog < found.Target then
		return false, "NotCompleted", nil
	end

	d.QuestClaimed[questId] = true
	ProgressionManager.GrantStarsAndXP(player, found.RewardStars, found.RewardXP)
	return true, "QuestClaimed", { Stars = found.RewardStars, XP = found.RewardXP }
end

-- Serie de 7 jours : reclamee une seule fois par jour (os.time() // 86400)
function QuestManager.ClaimStreak(player: Player): (boolean, string, any?)
	local d = DataManager.Get(player)
	if not d then
		return false, "NoData", nil
	end
	local today = ReplayLogic.GetDayId()
	if d.LastStreakClaimDay >= today then
		return false, "AlreadyClaimed", nil
	end

	local nextDay: number
	if d.LastStreakClaimDay == today - 1 then
		nextDay = if d.StreakDays >= 7 then 1 else (d.StreakDays + 1)
	else
		nextDay = 1
	end

	d.StreakDays = nextDay
	d.LastStreakClaimDay = today
	local reward = QuestsConfig.STREAK_REWARDS[math.clamp(nextDay, 1, #QuestsConfig.STREAK_REWARDS)]
	ProgressionManager.GrantStarsAndXP(player, reward.Stars, reward.XP)
	return true, "StreakClaimed", { Day = nextDay, Stars = reward.Stars, XP = reward.XP }
end

return QuestManager
