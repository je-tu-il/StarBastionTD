--!strict
-- ReplicatedStorage/Config/QuestsConfig.luau
-- 14 quetes du jour (3 tirees par jour selon dayId) + serie de 7 jours croissante.

export type QuestDef = {
	Id: string,
	TitleFR: string,
	EventKey: string,
	Target: number,
	RewardStars: number,
	RewardXP: number,
}

local QuestsConfig = {}

QuestsConfig.DAILY_QUEST_COUNT = 3

QuestsConfig.STREAK_REWARDS = {
	{ Day = 1, Stars = 15, XP = 50, LabelFR = "Jour 1" },
	{ Day = 2, Stars = 25, XP = 80, LabelFR = "Jour 2" },
	{ Day = 3, Stars = 35, XP = 110, LabelFR = "Jour 3" },
	{ Day = 4, Stars = 50, XP = 150, LabelFR = "Jour 4" },
	{ Day = 5, Stars = 70, XP = 200, LabelFR = "Jour 5" },
	{ Day = 6, Stars = 95, XP = 260, LabelFR = "Jour 6" },
	{ Day = 7, Stars = 150, XP = 400, LabelFR = "Jour 7" },
}

QuestsConfig.LIST = {
	{ Id = "kill_40", TitleFR = "Vaincre 40 ennemis", EventKey = "EnemyKill", Target = 40, RewardStars = 15, RewardXP = 60 },
	{ Id = "kill_120", TitleFR = "Vaincre 120 ennemis", EventKey = "EnemyKill", Target = 120, RewardStars = 30, RewardXP = 110 },
	{ Id = "place_6", TitleFR = "Poser 6 tours", EventKey = "TowerPlace", Target = 6, RewardStars = 15, RewardXP = 55 },
	{ Id = "place_14", TitleFR = "Poser 14 tours", EventKey = "TowerPlace", Target = 14, RewardStars = 28, RewardXP = 95 },
	{ Id = "upgrade_5", TitleFR = "Améliorer 5 tours", EventKey = "TowerUpgrade", Target = 5, RewardStars = 18, RewardXP = 65 },
	{ Id = "upgrade_12", TitleFR = "Améliorer 12 tours", EventKey = "TowerUpgrade", Target = 12, RewardStars = 32, RewardXP = 115 },
	{ Id = "wave_8", TitleFR = "Atteindre la vague 8", EventKey = "WaveReached", Target = 8, RewardStars = 18, RewardXP = 70 },
	{ Id = "wave_15", TitleFR = "Terminer la vague 15", EventKey = "WaveReached", Target = 15, RewardStars = 35, RewardXP = 140 },
	{ Id = "boss_2", TitleFR = "Vaincre 2 Boss", EventKey = "BossKill", Target = 2, RewardStars = 25, RewardXP = 100 },
	{ Id = "cards_3", TitleFR = "Choisir 3 cartes de pouvoir", EventKey = "CardPicked", Target = 3, RewardStars = 18, RewardXP = 65 },
	{ Id = "trait_2", TitleFR = "Passer 2 vagues à trait", EventKey = "TraitWaveCleared", Target = 2, RewardStars = 24, RewardXP = 90 },
	{ Id = "daily_play", TitleFR = "Jouer 1 Défi du jour", EventKey = "DailyPlayed", Target = 1, RewardStars = 25, RewardXP = 100 },
	{ Id = "damage_15k", TitleFR = "Infliger 15 000 dégâts", EventKey = "DamageDealt", Target = 15000, RewardStars = 26, RewardXP = 95 },
	{ Id = "win_1", TitleFR = "Remporter 1 victoire", EventKey = "MatchVictory", Target = 1, RewardStars = 35, RewardXP = 135 },
} :: { QuestDef }

QuestsConfig.BY_ID = {} :: { [string]: QuestDef }
for _, q in ipairs(QuestsConfig.LIST) do
	QuestsConfig.BY_ID[q.Id] = q
end

local function stepRng(state: number): (number, number)
	local s = (state * 1103515245 + 12345) % 2147483648
	return s, (s % 1000000) / 1000000
end

-- Tire 3 quetes deterministes pour un jour donne (os.time() // 86400)
function QuestsConfig.GetDailyQuests(dayId: number): { QuestDef }
	local pool = table.clone(QuestsConfig.LIST)
	local out: { QuestDef } = {}
	local rng = math.abs(math.floor(dayId * 16807 + 9973)) % 2147483647
	local usedEventKeys: { [string]: boolean } = {}

	for _ = 1, QuestsConfig.DAILY_QUEST_COUNT do
		if #pool == 0 then
			break
		end
		local tries = 0
		local pickedIdx = 1
		repeat
			local r: number
			rng, r = stepRng(rng)
			pickedIdx = math.clamp(math.floor(r * #pool) + 1, 1, #pool)
			tries += 1
		until (not usedEventKeys[pool[pickedIdx].EventKey]) or tries > 10

		local q = pool[pickedIdx]
		usedEventKeys[q.EventKey] = true
		table.insert(out, q)
		table.remove(pool, pickedIdx)
	end

	return out
end

return QuestsConfig
