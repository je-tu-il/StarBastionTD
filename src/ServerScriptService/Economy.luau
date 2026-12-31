--!strict
-- ServerScriptService/Economy.luau
-- Gestionnaire central des ActionRequest client -> serveur pour StarBastionTD

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local Towers = require(ReplicatedStorage.Config.Towers)
local Remotes = require(ReplicatedStorage.Remotes.Remotes)
local DataManager = require(script.Parent.DataManager)
local TowerManager = require(script.Parent.TowerManager)
local WaveManager = require(script.Parent.WaveManager)

local Economy = {}

local function rollWeightedTrait(): Towers.TraitDef
	local total = 0
	for _, tr in ipairs(Towers.TRAITS) do
		total += tr.Weight
	end
	local roll = math.random() * total
	local acc = 0
	for _, tr in ipairs(Towers.TRAITS) do
		if tr.Weight > 0 then
			acc += tr.Weight
			if roll <= acc then
				return tr
			end
		end
	end
	return Towers.TRAITS_BY_ID.swift
end

local function handleAction(player: Player, action: string, payload: any): { Ok: boolean, Code: string, Data: any? }
	local d = DataManager.Get(player)
	if not d then
		return { Ok = false, Code = "NoData" }
	end
	if typeof(action) ~= "string" then
		return { Ok = false, Code = "InvalidAction" }
	end

	if action == "GetState" then
		return {
			Ok = true,
			Code = "OK",
			Data = {
				Player = DataManager.BuildClientPayload(player),
				Match = WaveManager.GetMatchState(),
			},
		}

	elseif action == "PlaceTower" and typeof(payload) == "table" then
		local towerId = if typeof(payload.TowerId) == "string" then payload.TowerId else ""
		local pos = if typeof(payload.Position) == "Vector3" then payload.Position else Vector3.zero
		local ok, code, data = TowerManager.PlaceTower(player, towerId, pos)
		return { Ok = ok, Code = code, Data = data }

	elseif action == "UpgradeTower" then
		local uid = if typeof(payload) == "string" then payload else ""
		local ok, code = TowerManager.UpgradeTower(player, uid)
		return { Ok = ok, Code = code }

	elseif action == "SellTower" then
		local uid = if typeof(payload) == "string" then payload else ""
		local ok, code = TowerManager.SellTower(player, uid)
		return { Ok = ok, Code = code }

	elseif action == "CycleTargetMode" then
		local uid = if typeof(payload) == "string" then payload else ""
		local ok, code, newMode = TowerManager.CycleTargetMode(player, uid)
		return { Ok = ok, Code = code, Data = newMode }

	elseif action == "StartMatch" and typeof(payload) == "table" then
		local mapId = if typeof(payload.MapId) == "string" then payload.MapId else "emerald_valley"
		local diffId = if typeof(payload.DifficultyId) == "string" then payload.DifficultyId else "normal"
		WaveManager.StartMatch(mapId, diffId)
		return { Ok = true, Code = "MatchStarted" }

	elseif action == "ContinueEndless" then
		WaveManager.ContinueEndless()
		return { Ok = true, Code = "EndlessStarted" }

	elseif action == "SkipWave" then
		WaveManager.SkipIntermission()
		return { Ok = true, Code = "Skipped" }

	elseif action == "ToggleSpeed" then
		WaveManager.ToggleSpeed()
		return { Ok = true, Code = "SpeedToggled" }

	elseif action == "ToggleAutoSkip" then
		WaveManager.ToggleAutoSkip()
		return { Ok = true, Code = "AutoSkipToggled" }

	elseif action == "CastOrbitalStrike" then
		local ok, code = WaveManager.CastOrbitalStrike(player)
		return { Ok = ok, Code = code }

	elseif action == "UnlockTower" then
		local towerId = if typeof(payload) == "string" then payload else ""
		local def = Towers.BY_ID[towerId]
		if not def then
			return { Ok = false, Code = "InvalidTower" }
		end
		if d.UnlockedTowers[towerId] then
			return { Ok = true, Code = "AlreadyUnlocked" }
		end
		if d.Gems < def.UnlockGems then
			return { Ok = false, Code = "NotEnoughGems" }
		end
		d.Gems -= def.UnlockGems
		d.UnlockedTowers[towerId] = true
		d.TowerTraits[towerId] = d.TowerTraits[towerId] or "none"
		DataManager.MarkDirty(player)
		DataManager.SyncClient(player)
		return { Ok = true, Code = "TowerUnlocked" }

	elseif action == "RerollTrait" then
		local towerId = if typeof(payload) == "string" then payload else ""
		if not Towers.BY_ID[towerId] or not d.UnlockedTowers[towerId] then
			return { Ok = false, Code = "LockedTower" }
		end
		if d.Gems < Towers.TRAIT_REROLL_COST then
			return { Ok = false, Code = "NotEnoughGems" }
		end
		d.Gems -= Towers.TRAIT_REROLL_COST
		local rolled = rollWeightedTrait()
		d.TowerTraits[towerId] = rolled.Id
		d.TraitRerolls += 1
		DataManager.MarkDirty(player)
		DataManager.SyncClient(player)
		return {
			Ok = true,
			Code = "TraitRolled",
			Data = { TraitId = rolled.Id, NameFR = rolled.NameFR, NameEN = rolled.NameEN },
		}

	elseif action == "ClaimQuest" then
		local qId = if typeof(payload) == "string" then payload else ""
		local qDef: GameConfig.QuestDef? = nil
		for _, q in ipairs(GameConfig.QUESTS) do
			if q.Id == qId then
				qDef = q
				break
			end
		end
		if not qDef or d.ClaimedQuests[qId] then
			return { Ok = false, Code = "InvalidQuest" }
		end
		local prog = 0
		if qDef.StatKey == "TowersPlaced" then
			prog = d.TowersPlaced
		elseif qDef.StatKey == "EnemiesDefeated" then
			prog = d.EnemiesDefeated
		elseif qDef.StatKey == "BestWave" then
			prog = d.BestWave
		elseif qDef.StatKey == "TowersUpgraded" then
			prog = d.TowersUpgraded
		elseif qDef.StatKey == "TraitRerolls" then
			prog = d.TraitRerolls
		elseif qDef.StatKey == "Wins" then
			prog = d.Wins
		end
		if prog < qDef.Target then
			return { Ok = false, Code = "NotCompleted" }
		end
		d.ClaimedQuests[qId] = true
		d.Gems += qDef.RewardGems
		DataManager.MarkDirty(player)
		DataManager.SyncClient(player)
		return { Ok = true, Code = "QuestClaimed" }

	elseif action == "ClaimGift" then
		local gId = if typeof(payload) == "string" then payload else ""
		local gDef: GameConfig.GiftDef? = nil
		for _, g in ipairs(GameConfig.PLAYTIME_GIFTS) do
			if g.Id == gId then
				gDef = g
				break
			end
		end
		if not gDef or d.ClaimedGiftsSession[gId] then
			return { Ok = false, Code = "InvalidGift" }
		end
		if (os.clock() - d.SessionStartTime) < gDef.RequiredSeconds then
			return { Ok = false, Code = "NotReady" }
		end
		d.ClaimedGiftsSession[gId] = true
		d.Gems += gDef.RewardGems
		DataManager.MarkDirty(player)
		DataManager.SyncClient(player)
		return { Ok = true, Code = "GiftClaimed" }

	elseif action == "RedeemCode" then
		local raw = if typeof(payload) == "string" then payload else ""
		local code = string.upper((string.gsub(raw, "^%s*(.-)%s*$", "%1")))
		local cDef = GameConfig.PROMO_CODES[code]
		if not cDef then
			return { Ok = false, Code = "CodeInvalid" }
		end
		if d.RedeemedCodes[code] then
			return { Ok = false, Code = "CodeUsed" }
		end
		d.RedeemedCodes[code] = true
		d.Gems += cDef.Gems
		DataManager.MarkDirty(player)
		DataManager.SyncClient(player)
		return { Ok = true, Code = "CodeRedeemed", Data = { DescFR = cDef.DescFR, DescEN = cDef.DescEN } }

	elseif action == "SetLanguage" then
		d.Language = if payload == "EN" then "EN" else "FR"
		DataManager.MarkDirty(player)
		DataManager.SyncClient(player)
		return { Ok = true, Code = "LangUpdated" }
	end

	return { Ok = false, Code = "UnknownAction" }
end

function Economy.Init()
	Remotes.Get().ActionRequest.OnServerInvoke = handleAction
end

return Economy
