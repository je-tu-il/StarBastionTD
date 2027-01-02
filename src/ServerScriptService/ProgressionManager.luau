--!strict
-- ServerScriptService/ProgressionManager.luau
-- Autoritaire cote serveur : achats Labo, deblocage des 4 nouvelles tours, equipe (4 ou 5 slots),
-- Renaissance (niveau 10+, couleur prestige du chateau), tirage & equipement des Compagnons.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Towers = require(ReplicatedStorage.Config.Towers)
local ProgressionConfig = require(ReplicatedStorage.Config.ProgressionConfig)
local Companions = require(ReplicatedStorage.Config.Companions)
local DataManager = require(script.Parent.DataManager)
local MapBuilder = require(script.Parent.MapBuilder)

export type PermanentModifiers = {
	StartGoldFlat: number,
	StartGoldPct: number,
	CastleHpFlat: number,
	DamagePct: number,
	RangePct: number,
	SpeedPct: number,
	SellRefundBonus: number,
	GoldKillPct: number,
	StarPct: number,
	XpPct: number,
	CardOfferCount: number,
}

local ProgressionManager = {}

-- Met a jour la couleur prestige du Chateau d'apres le plus haut rang de Renaissance present
function ProgressionManager.RefreshCastlePrestige()
	local maxRebirth = 0
	for _, p in ipairs(Players:GetPlayers()) do
		local d = DataManager.Get(p)
		if d and d.Rebirths > maxRebirth then
			maxRebirth = d.Rebirths
		end
	end
	local tier = ProgressionConfig.GetPrestigeTier(maxRebirth)
	MapBuilder.UpdateCastlePrestige(tier.Color, tier.Accent, maxRebirth)
end

-- Calcule tous les bonus permanents (Labo + Compagnon) — retournent 0 si Defi du jour !
function ProgressionManager.GetPlayerPermanentModifiers(player: Player, isDaily: boolean): PermanentModifiers
	if isDaily then
		return {
			StartGoldFlat = 0,
			StartGoldPct = 0,
			CastleHpFlat = 0,
			DamagePct = 0,
			RangePct = 0,
			SpeedPct = 0,
			SellRefundBonus = 0,
			GoldKillPct = 0,
			StarPct = 0,
			XpPct = 0,
			CardOfferCount = 3,
		}
	end

	local d = DataManager.Get(player)
	if not d then
		return {
			StartGoldFlat = 0,
			StartGoldPct = 0,
			CastleHpFlat = 0,
			DamagePct = 0,
			RangePct = 0,
			SpeedPct = 0,
			SellRefundBonus = 0,
			GoldKillPct = 0,
			StarPct = 0,
			XpPct = 0,
			CardOfferCount = 3,
		}
	end

	local lab = d.LabLevels
	local compLevel = if d.EquippedCompanion then (d.Companions[d.EquippedCompanion] or 0) else 0
	local cb = if compLevel > 0 then Companions.GetScaledBonus(d.EquippedCompanion, compLevel) else {}

	return {
		StartGoldFlat = (lab.start_gold or 0) * 25,
		StartGoldPct = cb.StartGoldPct or 0,
		CastleHpFlat = (lab.castle_hp or 0) * 15 + (cb.CastleHpFlat or 0),
		DamagePct = (lab.tower_damage or 0) * 0.06 + (cb.DamagePct or 0),
		RangePct = (lab.tower_range or 0) * 0.04 + (cb.RangePct or 0),
		SpeedPct = cb.SpeedPct or 0,
		SellRefundBonus = (lab.sell_refund or 0) * 0.04,
		GoldKillPct = cb.GoldKillPct or 0,
		StarPct = cb.StarPct or 0,
		XpPct = cb.XpPct or 0,
		CardOfferCount = if (lab.fourth_card or 0) >= 1 then 4 else 3,
	}
end

function ProgressionManager.GrantStarsAndXP(player: Player, stars: number, xp: number)
	local d = DataManager.Get(player)
	if not d then
		return
	end
	if stars > 0 then
		d.Stars += math.floor(stars)
	end
	if xp > 0 then
		local newLvl, newXp = ProgressionConfig.ApplyXp(d.Level, d.XP, xp)
		d.Level = newLvl
		d.XP = newXp
	end
	DataManager.MarkDirty(player)
	DataManager.SyncClient(player)
end

-- Acheter une tour debloquable en Etoiles (gardee a travers les Renaissances)
function ProgressionManager.UnlockTower(player: Player, towerId: string): (boolean, string)
	local d = DataManager.Get(player)
	local def = Towers.BY_ID[towerId]
	if not d or not def then
		return false, "InvalidTower"
	end
	if d.UnlockedTowers[towerId] then
		return false, "AlreadyUnlocked"
	end
	if def.StarCost <= 0 then
		d.UnlockedTowers[towerId] = true
		DataManager.MarkDirty(player)
		DataManager.SyncClient(player)
		return true, "Unlocked"
	end
	if d.Stars < def.StarCost then
		return false, "NotEnoughStars"
	end
	d.Stars -= def.StarCost
	d.UnlockedTowers[towerId] = true

	-- Si un emplacement d'equipe est libre (ex. 5e slot de Renaissance), on l'equipe automatiquement
	local maxSlots = ProgressionConfig.GetMaxTeamSize(d.Rebirths)
	if #d.Loadout < maxSlots then
		table.insert(d.Loadout, towerId)
	end

	DataManager.MarkDirty(player)
	DataManager.SyncClient(player)
	return true, "TowerUnlocked"
end

-- Met a jour l'equipe de tours (4 tours, ou 5 apres la 1re Renaissance)
function ProgressionManager.SetLoadout(player: Player, rawIds: any): (boolean, string)
	local d = DataManager.Get(player)
	if not d or typeof(rawIds) ~= "table" then
		return false, "InvalidLoadout"
	end
	local maxSlots = ProgressionConfig.GetMaxTeamSize(d.Rebirths)
	local clean: { string } = {}
	local seen: { [string]: boolean } = {}
	for _, id in ipairs(rawIds) do
		if typeof(id) == "string" and Towers.BY_ID[id] and d.UnlockedTowers[id] and not seen[id] then
			seen[id] = true
			table.insert(clean, id)
			if #clean >= maxSlots then
				break
			end
		end
	end
	if #clean < 1 then
		return false, "EmptyLoadout"
	end
	d.Loadout = clean
	DataManager.MarkDirty(player)
	DataManager.SyncClient(player)
	return true, "LoadoutUpdated"
end

-- Amelioration permanente du Labo en Etoiles
function ProgressionManager.BuyLabUpgrade(player: Player, upgradeId: string): (boolean, string)
	local d = DataManager.Get(player)
	local def = ProgressionConfig.LAB_BY_ID[upgradeId]
	if not d or not def then
		return false, "InvalidUpgrade"
	end
	local curLv = d.LabLevels[upgradeId] or 0
	if curLv >= def.MaxLevel then
		return false, "MaxLevel"
	end
	local cost = def.Costs[curLv + 1]
	if d.Stars < cost then
		return false, "NotEnoughStars"
	end
	d.Stars -= cost
	d.LabLevels[upgradeId] = curLv + 1
	DataManager.MarkDirty(player)
	DataManager.SyncClient(player)
	return true, "LabUpgraded"
end

-- Renaissance (a partir du niveau 10, sans plafond) :
-- Perd Niveau/XP, Etoiles, Labo ; Garde Tours, Compagnons, Records, Difficultes ; Gagne +50% Etoiles/XP, 5e slot, Aura/Couleur
function ProgressionManager.DoRebirth(player: Player): (boolean, string)
	local d = DataManager.Get(player)
	if not d then
		return false, "NoData"
	end
	if d.Level < ProgressionConfig.REBIRTH_MIN_LEVEL then
		return false, "LevelTooLow"
	end

	d.Rebirths += 1
	d.Level = 1
	d.XP = 0
	d.Stars = 0
	for _, upg in ipairs(ProgressionConfig.LAB_UPGRADES) do
		d.LabLevels[upg.Id] = 0
	end

	DataManager.MarkDirty(player)
	DataManager.SyncClient(player)
	ProgressionManager.RefreshCastlePrestige()
	return true, "RebirthSuccess"
end

-- Tirage Compagnon (40 Etoiles, doublon = niveau +1, garantie Epique tous les 20 tirages)
function ProgressionManager.DrawCompanion(player: Player): (boolean, string, any?)
	local d = DataManager.Get(player)
	if not d then
		return false, "NoData", nil
	end
	if d.Stars < Companions.DRAW_COST_STARS then
		return false, "NotEnoughStars", nil
	end

	d.Stars -= Companions.DRAW_COST_STARS
	local picked, newPity = Companions.RollDraw(d.CompanionPity, math.random(), math.random())
	d.CompanionPity = newPity

	local prevLevel = d.Companions[picked.Id] or 0
	local isDuplicate = prevLevel > 0
	local newLevel = math.min(Companions.MAX_LEVEL, prevLevel + 1)
	d.Companions[picked.Id] = newLevel

	-- Equipe automatiquement le tout premier compagnon obtenu
	if not d.EquippedCompanion then
		d.EquippedCompanion = picked.Id
	end

	DataManager.MarkDirty(player)
	DataManager.SyncClient(player)

	return true, "CompanionDrawn", {
		Id = picked.Id,
		NameFR = picked.NameFR,
		Rarity = picked.Rarity,
		DescFR = picked.DescFR,
		Level = newLevel,
		IsDuplicate = isDuplicate,
		Pity = d.CompanionPity,
	}
end

function ProgressionManager.EquipCompanion(player: Player, compId: string?): (boolean, string)
	local d = DataManager.Get(player)
	if not d then
		return false, "NoData"
	end
	if compId == nil or compId == "" then
		d.EquippedCompanion = nil
		DataManager.MarkDirty(player)
		DataManager.SyncClient(player)
		return true, "CompanionUnequipped"
	end
	if not d.Companions[compId] then
		return false, "CompanionNotOwned"
	end
	d.EquippedCompanion = compId
	DataManager.MarkDirty(player)
	DataManager.SyncClient(player)
	return true, "CompanionEquipped"
end

return ProgressionManager
