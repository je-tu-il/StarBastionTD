--!strict
-- ServerScriptService/PowerCardManager.luau
-- Gere les tirages de Cartes de Pouvoir par joueur (3 cartes, ou 4 avec Labo, deterministe en Defi du jour),
-- la selection, l'auto-selection a la fin de la pause de 15s, et le calcul des modificateurs de cartes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PowerCards = require(ReplicatedStorage.Config.PowerCards)
local Remotes = require(ReplicatedStorage.Remotes.Remotes)
local DataManager = require(script.Parent.DataManager)
local ProgressionManager = require(script.Parent.ProgressionManager)
local QuestManager = require(script.Parent.QuestManager)

export type CardModifiers = {
	LaserPierce: number,
	FrostShatterStacks: number,
	MortarNapalmStacks: number,
	MortarClusterStacks: number,
	TeslaBonusChains: number,
	TeslaRangeMult: number,
	TeslaStunDuration: number,
	FreeTowersPerWave: number,
	CastleLightningStacks: number,
	GoldInterestStacks: number,
	FrostBrittlePct: number,
	SniperLaserCritChance: number,
	PoisonSpreadStacks: number,
	BannerTurboPct: number,
	FarmHarvestStacks: number,
	BossSlayerPct: number,
	UpgradeDiscountPct: number,
	RangePct: number,
	AttackSpeedPct: number,
	BountyGoldPct: number,
	CastleRepairStacks: number,
}

local PowerCardManager = {}

local onCardAppliedCallback: ((player: Player, cardId: string) -> ())? = nil

function PowerCardManager.SetOnCardApplied(cb: (player: Player, cardId: string) -> ())
	onCardAppliedCallback = cb
end

function PowerCardManager.GetCardStacks(player: Player?, cardId: string): number
	if not player then
		return 0
	end
	local d = DataManager.Get(player)
	if not d then
		return 0
	end
	return d.ActiveCards[cardId] or 0
end

function PowerCardManager.GetPlayerModifiers(player: Player?): CardModifiers
	local d = if player then DataManager.Get(player) else nil
	local c: { [string]: number } = if d then d.ActiveCards else {}

	local teslaOver = c.tesla_overcharge or 0
	local discountStacks = c.upgrade_discount or 0

	return {
		LaserPierce = c.laser_pierce or 0,
		FrostShatterStacks = c.frost_shatter or 0,
		MortarNapalmStacks = c.mortar_napalm or 0,
		MortarClusterStacks = c.mortar_cluster or 0,
		TeslaBonusChains = teslaOver * 3,
		TeslaRangeMult = if teslaOver > 0 then math.max(0.64, 1 - 0.20 * teslaOver) else 1.0,
		TeslaStunDuration = (c.tesla_stun or 0) * 0.35,
		FreeTowersPerWave = c.free_first_tower or 0,
		CastleLightningStacks = c.castle_lightning or 0,
		GoldInterestStacks = c.gold_interest or 0,
		FrostBrittlePct = (c.frost_brittle or 0) * 0.28,
		SniperLaserCritChance = math.min(0.75, (c.sniper_crit or 0) * 0.25),
		PoisonSpreadStacks = c.poison_spread or 0,
		BannerTurboPct = (c.banner_turbo or 0) * 0.18,
		FarmHarvestStacks = c.farm_harvest or 0,
		BossSlayerPct = (c.boss_slayer or 0) * 0.35,
		UpgradeDiscountPct = math.min(0.50, discountStacks * 0.18),
		RangePct = (c.range_optics or 0) * 0.16,
		AttackSpeedPct = (c.rapid_reload or 0) * 0.15,
		BountyGoldPct = (c.bounty_hunter or 0) * 0.22,
		CastleRepairStacks = c.castle_repair or 0,
	}
end

-- Propose un choix de cartes a chaque joueur apres les vagues 2, 5, 8, 11, 14, 17...
function PowerCardManager.OfferCardsToAll(matchSeed: number, waveNumber: number, isDaily: boolean, dailyTeam: { string }?): boolean
	if not PowerCards.IsCardWave(waveNumber) then
		return false
	end
	local offeredAny = false
	for _, p in ipairs(Players:GetPlayers()) do
		local d = DataManager.Get(p)
		if d then
			local perm = ProgressionManager.GetPlayerPermanentModifiers(p, isDaily)
			local count = if isDaily then 3 else perm.CardOfferCount
			-- En Defi du jour, meme graine pour tous ; sinon petite variation par joueur
			local playerSeed = if isDaily then matchSeed else (matchSeed + p.UserId * 131)
			local cards = PowerCards.DrawCards(playerSeed, waveNumber, count, d.ActiveCards, if isDaily then dailyTeam else d.Loadout)
			if #cards > 0 then
				local ids: { string } = {}
				for _, card in ipairs(cards) do
					table.insert(ids, card.Id)
				end
				d.PendingCardOffer = ids
				offeredAny = true
				DataManager.SyncClient(p)
			end
		end
	end
	return offeredAny
end

function PowerCardManager.HasPendingOffers(): boolean
	for _, p in ipairs(Players:GetPlayers()) do
		local d = DataManager.Get(p)
		if d and d.PendingCardOffer and #d.PendingCardOffer > 0 then
			return true
		end
	end
	return false
end

function PowerCardManager.PickCard(player: Player, cardId: string): (boolean, string)
	local d = DataManager.Get(player)
	if not d or not d.PendingCardOffer or #d.PendingCardOffer == 0 then
		return false, "NoPendingCard"
	end

	local valid = false
	for _, cid in ipairs(d.PendingCardOffer) do
		if cid == cardId then
			valid = true
			break
		end
	end
	if not valid then
		return false, "InvalidCard"
	end

	local cardDef = PowerCards.BY_ID[cardId]
	if not cardDef then
		return false, "InvalidCard"
	end

	local cur = d.ActiveCards[cardId] or 0
	d.ActiveCards[cardId] = math.min(cardDef.MaxStacks, cur + 1)
	d.PendingCardOffer = nil

	if cardId == "free_first_tower" then
		d.FreeTowersLeftThisWave += 1
	end

	QuestManager.RecordEvent(player, "CardPicked", 1)
	DataManager.SyncClient(player)

	Remotes.Get().EffectBroadcast:FireClient(player, "CardPicked", {
		CardId = cardId,
		NameFR = cardDef.NameFR,
		Rarity = cardDef.Rarity,
	})

	if onCardAppliedCallback then
		onCardAppliedCallback(player, cardId)
	end

	return true, "CardPicked"
end

-- Auto-selectionne la premiere carte pour les joueurs qui n'ont pas choisi a la fin de la pause
function PowerCardManager.AutoPickRemaining()
	for _, p in ipairs(Players:GetPlayers()) do
		local d = DataManager.Get(p)
		if d and d.PendingCardOffer and #d.PendingCardOffer > 0 then
			PowerCardManager.PickCard(p, d.PendingCardOffer[1])
		end
	end
end

function PowerCardManager.ClearAll()
	for _, p in ipairs(Players:GetPlayers()) do
		local d = DataManager.Get(p)
		if d then
			d.ActiveCards = {}
			d.PendingCardOffer = nil
			d.FreeTowersLeftThisWave = 0
		end
	end
end

return PowerCardManager
