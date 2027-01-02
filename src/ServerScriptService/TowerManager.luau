--!strict
-- ServerScriptService/TowerManager.luau
-- Placement serveur autoritaire des 8 tours (4 depart + Sniper, Poison, Ferme, Etendard),
-- verification de l'equipe active (ou equipe imposee du Defi du jour), limite 3 Fermes,
-- effets des Cartes de Pouvoir, bonus Labo & Compagnon (desactives en Defi du jour),
-- et retrait des tours d'un joueur qui quitte.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local Towers = require(ReplicatedStorage.Config.Towers)
local AssetLoader = require(ReplicatedStorage.Modules.AssetLoader)
local ReplayLogic = require(ReplicatedStorage.Modules.ReplayLogic)
local Remotes = require(ReplicatedStorage.Remotes.Remotes)
local DataManager = require(script.Parent.DataManager)
local MapBuilder = require(script.Parent.MapBuilder)
local WaveManager = require(script.Parent.WaveManager)
local ProgressionManager = require(script.Parent.ProgressionManager)
local QuestManager = require(script.Parent.QuestManager)
local PowerCardManager = require(script.Parent.PowerCardManager)

export type PlacedTower = {
	Uid: string,
	TowerId: string,
	OwnerUserId: number,
	Position: Vector3,
	Level: number,
	TotalSpent: number,
	TargetMode: "First" | "Strongest" | "Closest",
	CooldownTimer: number,
	Model: Model,
}

local TowerManager = {}

local towersFolder: Folder = nil :: any
local placedTowers: { [string]: PlacedTower } = {}

local function horizontalDist(a: Vector3, b: Vector3): number
	local dx = a.X - b.X
	local dz = a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

function TowerManager.ClearAll()
	for uid, tInst in pairs(placedTowers) do
		placedTowers[uid] = nil
		if tInst.Model and tInst.Model.Parent then
			tInst.Model:Destroy()
		end
	end
end

-- Un joueur qui quitte emporte ses tours
function TowerManager.RemovePlayerTowers(userId: number)
	for uid, tInst in pairs(placedTowers) do
		if tInst.OwnerUserId == userId then
			placedTowers[uid] = nil
			if tInst.Model and tInst.Model.Parent then
				tInst.Model:Destroy()
			end
		end
	end
end

function TowerManager.GetPlayerTowerCount(userId: number, filterTowerId: string?): number
	local n = 0
	for _, tInst in pairs(placedTowers) do
		if tInst.OwnerUserId == userId and (filterTowerId == nil or tInst.TowerId == filterTowerId) then
			n += 1
		end
	end
	return n
end

-- Genere l'or des Fermes dorees a la fin de chaque vague
function TowerManager.PayFarms(_waveNum: number, _isDaily: boolean)
	local goldByUser: { [number]: number } = {}
	local farmPops: { { Position: Vector3, Gold: number } } = {}

	for _, tInst in pairs(placedTowers) do
		local def = Towers.BY_ID[tInst.TowerId]
		if def and def.AttackKind == "Farm" then
			local lvlDef = Towers.GetLevelStats(tInst.TowerId, tInst.Level)
			local baseGold = if lvlDef and lvlDef.GoldPerWave then lvlDef.GoldPerWave else 0
			if baseGold > 0 then
				local owner = Players:GetPlayerByUserId(tInst.OwnerUserId)
				local cMods = PowerCardManager.GetPlayerModifiers(owner)
				local harvestMult = 1 + cMods.FarmHarvestStacks * 0.45
				local flatBonus = cMods.FarmHarvestStacks * 20
				local gain = math.floor(baseGold * harvestMult + flatBonus + 0.5)
				goldByUser[tInst.OwnerUserId] = (goldByUser[tInst.OwnerUserId] or 0) + gain
				table.insert(farmPops, { Position = tInst.Position, Gold = gain })
			end
		end
	end

	for uid, amt in pairs(goldByUser) do
		local p = Players:GetPlayerByUserId(uid)
		if p then
			local d = DataManager.Get(p)
			if d then
				d.Gold += amt
				DataManager.SyncClient(p)
			end
		end
	end

	if #farmPops > 0 then
		Remotes.Get().EffectBroadcast:FireAllClients("FarmIncome", {
			Pops = farmPops,
		})
	end
end

local function nearestPointOnPath(pos: Vector3): Vector3
	local wps = GameConfig.MAP.Waypoints
	local bestPt = wps[1]
	local bestDist = math.huge
	local p2 = Vector2.new(pos.X, pos.Z)
	for i = 1, #wps - 1 do
		local a = Vector2.new(wps[i].X, wps[i].Z)
		local b = Vector2.new(wps[i + 1].X, wps[i + 1].Z)
		local ab = b - a
		local lenSq = ab:Dot(ab)
		local t = if lenSq > 0.001 then math.clamp((p2 - a):Dot(ab) / lenSq, 0, 1) else 0
		local c = a + ab * t
		local d = (p2 - c).Magnitude
		if d < bestDist then
			bestDist = d
			bestPt = Vector3.new(c.X, pos.Y, c.Y)
		end
	end
	return bestPt
end

local function createTowerVisual(tInst: PlacedTower)
	local prevCF: CFrame? = nil
	if tInst.Model and tInst.Model.Parent then
		prevCF = tInst.Model:GetPivot()
		tInst.Model:Destroy()
	end
	local def = Towers.BY_ID[tInst.TowerId]
	if not def then
		return
	end
	local model = AssetLoader.CreateTowerModel(def.AttackKind, math.min(tInst.Level, #def.Levels), def.ModelName)
	model.Name = tInst.Uid
	model:SetAttribute("TowerUid", tInst.Uid)
	model:SetAttribute("TowerId", tInst.TowerId)
	model:SetAttribute("OwnerUserId", tInst.OwnerUserId)
	model:SetAttribute("Level", tInst.Level)
	model:SetAttribute("TargetMode", tInst.TargetMode)
	model:SetAttribute("TotalSpent", tInst.TotalSpent)
	if prevCF then
		model:PivotTo(CFrame.new(tInst.Position) * (prevCF - prevCF.Position))
	else
		local pathPt = nearestPointOnPath(tInst.Position)
		if (pathPt - tInst.Position).Magnitude > 0.1 then
			model:PivotTo(CFrame.lookAt(tInst.Position, pathPt))
		else
			model:PivotTo(CFrame.new(tInst.Position))
		end
	end
	model.Parent = towersFolder

	tInst.Model = model
end

function TowerManager.ResolvePlacementPosition(rawPos: Vector3): Vector3
	local groundPos = Vector3.new(rawPos.X, 0, rawPos.Z)
	local snapPos = MapBuilder.FindNearestTowerPad(groundPos, GameConfig.MATCH.PadSnapRadius)
	if snapPos then
		return Vector3.new(snapPos.X, 0.35, snapPos.Z)
	end
	return groundPos
end

function TowerManager.IsValidPlacement(pos: Vector3): boolean
	if horizontalDist(pos, Vector3.zero) > GameConfig.MATCH.PlacementMaxRadius then
		return false
	end
	if MapBuilder.DistanceToPath(pos) < (GameConfig.MATCH.PathHalfWidth + 2.8) then
		return false
	end
	if horizontalDist(pos, GameConfig.MAP.CastlePosition) < 18.5 then
		return false
	end
	if horizontalDist(pos, GameConfig.MAP.Waypoints[1]) < 14.5 then
		return false
	end
	if horizontalDist(pos, GameConfig.MAP.PondPosition) < 12.5 then
		return false
	end
	if horizontalDist(pos, GameConfig.MAP.SpawnPosition) < 9.5 then
		return false
	end
	if horizontalDist(pos, GameConfig.MAP.LeaderboardPosition) < 8.5 then
		return false
	end
	for _, other in pairs(placedTowers) do
		if horizontalDist(other.Position, pos) < GameConfig.MATCH.MinTowerSpacing then
			return false
		end
	end
	return true
end

local function isTowerInActiveLoadout(player: Player, d: DataManager.PlayerData, towerId: string): boolean
	if WaveManager.IsDailyChallenge() then
		local dailyTeam = ReplayLogic.GetDailyTeam(WaveManager.GetMatchDayId())
		for _, id in ipairs(dailyTeam) do
			if id == towerId then
				return true
			end
		end
		return false
	end
	if not d.UnlockedTowers[towerId] then
		return false
	end
	for _, id in ipairs(d.Loadout) do
		if id == towerId then
			return true
		end
	end
	return false
end

function TowerManager.PlaceTower(player: Player, towerId: string, rawPos: Vector3): (boolean, string, any?)
	local phase = WaveManager.GetPhase()
	if phase ~= "Ready" and phase ~= "Playing" then
		return false, "MatchEnded", nil
	end

	local d = DataManager.Get(player)
	if not d then
		return false, "NoData", nil
	end
	local def = Towers.BY_ID[towerId]
	if not def then
		return false, "InvalidTower", nil
	end
	if not isTowerInActiveLoadout(player, d, towerId) then
		return false, "TowerNotInTeam", nil
	end
	if TowerManager.GetPlayerTowerCount(player.UserId) >= GameConfig.MATCH.MaxTowersPerPlayer then
		return false, "MaxTowers", nil
	end
	if def.MaxCount and TowerManager.GetPlayerTowerCount(player.UserId, towerId) >= def.MaxCount then
		return false, "MaxFarms", nil
	end

	local isFree = d.FreeTowersLeftThisWave > 0
	local actualCost = if isFree then 0 else def.PlaceCost
	if d.Gold < actualCost then
		return false, "NotEnoughGold", nil
	end

	local pos = TowerManager.ResolvePlacementPosition(rawPos)
	if not TowerManager.IsValidPlacement(pos) then
		return false, "BadPlacement", nil
	end

	if isFree then
		d.FreeTowersLeftThisWave -= 1
	else
		d.Gold -= actualCost
	end
	d.TowersPlaced += 1

	local uid = "Tower_" .. HttpService:GenerateGUID(false)
	local tInst: PlacedTower = {
		Uid = uid,
		TowerId = towerId,
		OwnerUserId = player.UserId,
		Position = pos,
		Level = 1,
		TotalSpent = actualCost,
		TargetMode = def.DefaultTargetMode or "First",
		CooldownTimer = 0.15,
		Model = nil :: any,
	}
	placedTowers[uid] = tInst
	createTowerVisual(tInst)
	QuestManager.RecordEvent(player, "TowerPlace", 1)
	DataManager.SyncClient(player)

	Remotes.Get().EffectBroadcast:FireAllClients("TowerPlaced", {
		Uid = uid,
		Position = pos,
		Color = def.PrimaryColor,
	})

	-- La partie demarre des la pose de la premiere tour si en Ready
	if WaveManager.GetPhase() == "Ready" then
		WaveManager.BeginWaves()
	end

	return true, "Placed", { Uid = uid }
end

function TowerManager.UpgradeTower(player: Player, towerUid: string): (boolean, string)
	local d = DataManager.Get(player)
	local tInst = placedTowers[towerUid]
	if not d or not tInst or tInst.OwnerUserId ~= player.UserId then
		return false, "InvalidTower"
	end
	local def = Towers.BY_ID[tInst.TowerId]
	if not def then
		return false, "InvalidTower"
	end
	local baseCost = Towers.GetUpgradeCost(tInst.TowerId, tInst.Level, WaveManager.IsEndless())
	if not baseCost then
		return false, "MaxLevel"
	end

	local cMods = PowerCardManager.GetPlayerModifiers(player)
	local actualCost = math.max(10, math.floor(baseCost * (1 - cMods.UpgradeDiscountPct) + 0.5))
	if d.Gold < actualCost then
		return false, "NotEnoughGold"
	end

	d.Gold -= actualCost
	d.TowersUpgraded += 1
	tInst.Level += 1
	tInst.TotalSpent += actualCost
	createTowerVisual(tInst)
	QuestManager.RecordEvent(player, "TowerUpgrade", 1)

	DataManager.SyncClient(player)
	Remotes.Get().EffectBroadcast:FireAllClients("TowerUpgraded", {
		Uid = tInst.Uid,
		Position = tInst.Position,
		Level = tInst.Level,
		Color = def.PrimaryColor,
	})
	return true, "Upgraded"
end

function TowerManager.SellTower(player: Player, towerUid: string): (boolean, string, number?)
	local d = DataManager.Get(player)
	local tInst = placedTowers[towerUid]
	if not d or not tInst or tInst.OwnerUserId ~= player.UserId then
		return false, "InvalidTower", nil
	end

	local perm = ProgressionManager.GetPlayerPermanentModifiers(player, WaveManager.IsDailyChallenge())
	local ratio = math.min(0.90, GameConfig.MATCH.SellRefundRatio + perm.SellRefundBonus)
	local refund = math.floor(tInst.TotalSpent * ratio)
	local pos = tInst.Position
	d.Gold += refund
	placedTowers[towerUid] = nil
	if tInst.Model and tInst.Model.Parent then
		tInst.Model:Destroy()
	end
	DataManager.SyncClient(player)
	Remotes.Get().EffectBroadcast:FireAllClients("TowerSold", {
		Position = pos,
		Gold = refund,
	})
	return true, "Sold", refund
end

function TowerManager.CycleTargetMode(player: Player, towerUid: string): (boolean, string, string?)
	local tInst = placedTowers[towerUid]
	if not tInst or tInst.OwnerUserId ~= player.UserId then
		return false, "InvalidTower", nil
	end
	if tInst.TargetMode == "First" then
		tInst.TargetMode = "Strongest"
	elseif tInst.TargetMode == "Strongest" then
		tInst.TargetMode = "Closest"
	else
		tInst.TargetMode = "First"
	end
	if tInst.Model and tInst.Model.Parent then
		tInst.Model:SetAttribute("TargetMode", tInst.TargetMode)
	end
	return true, "TargetUpdated", tInst.TargetMode
end

-- Calcule les bonus d'Etendard Royal dans la portee de cette tour (prend le meilleur Etendard voisin)
local function getBannerAuraForTower(tInst: PlacedTower, bannerTurboPct: number): (number, number, number)
	local bestDmg = 0
	local bestRange = 0
	local bestSpeed = 0
	for _, other in pairs(placedTowers) do
		if other.Uid ~= tInst.Uid and other.OwnerUserId == tInst.OwnerUserId and other.TowerId == "war_banner" then
			local bLvl = Towers.GetLevelStats("war_banner", other.Level)
			if bLvl and horizontalDist(other.Position, tInst.Position) <= bLvl.Range then
				bestDmg = math.max(bestDmg, bLvl.BuffDamagePct or 0)
				bestRange = math.max(bestRange, bLvl.BuffRangePct or 0)
				bestSpeed = math.max(bestSpeed, bannerTurboPct)
			end
		end
	end
	return bestDmg, bestRange, bestSpeed
end

local function pickTarget(tInst: PlacedTower, range: number): WaveManager.ActiveEnemy?
	local enemies = WaveManager.GetActiveEnemies()
	local best: WaveManager.ActiveEnemy? = nil
	local bestScore = -math.huge

	for _, e in pairs(enemies) do
		local dist = horizontalDist(e.Position, tInst.Position)
		if dist <= range then
			local score: number
			if tInst.TargetMode == "Strongest" then
				score = e.Health
			elseif tInst.TargetMode == "Closest" then
				score = -dist
			else
				score = e.DistanceTraveled
			end
			if score > bestScore then
				bestScore = score
				best = e
			end
		end
	end
	return best
end

function TowerManager.Init()
	local existing = Workspace:FindFirstChild("StarBastionTowers")
	if existing then
		existing:Destroy()
	end
	towersFolder = Instance.new("Folder")
	towersFolder.Name = "StarBastionTowers"
	towersFolder.Parent = Workspace

	RunService.Heartbeat:Connect(function(dt: number)
		if WaveManager.GetPhase() ~= "Playing" then
			return
		end

		local speed = WaveManager.GetSpeedMult()
		local scaledDt = dt * speed
		local isDaily = WaveManager.IsDailyChallenge()

		for _, tInst in pairs(placedTowers) do
			local def = Towers.BY_ID[tInst.TowerId]
			if not def or def.AttackKind == "Farm" or def.AttackKind == "Banner" then
				continue
			end

			tInst.CooldownTimer -= scaledDt

			local lvlDef = Towers.GetLevelStats(tInst.TowerId, tInst.Level)
			if not lvlDef then
				continue
			end

			local owner = Players:GetPlayerByUserId(tInst.OwnerUserId)
			local perm = if owner then ProgressionManager.GetPlayerPermanentModifiers(owner, isDaily) else nil
			local cMods = PowerCardManager.GetPlayerModifiers(owner)
			local bannerDmg, bannerRange, bannerSpeed = getBannerAuraForTower(tInst, cMods.BannerTurboPct)

			local rangeMult = (1 + (if perm then perm.RangePct else 0) + cMods.RangePct + bannerRange)
			if def.AttackKind == "Tesla" then
				rangeMult *= cMods.TeslaRangeMult
			end
			local effectiveRange = lvlDef.Range * rangeMult

			local target = pickTarget(tInst, effectiveRange)
			if not target then
				continue
			end

			-- Oriente la tour horizontalement vers sa cible en continu
			local lookPt = Vector3.new(target.Position.X, tInst.Position.Y, target.Position.Z)
			local toTarget = lookPt - tInst.Position
			if tInst.Model and tInst.Model.Parent and toTarget.Magnitude > 0.1 then
				local goalCF = CFrame.lookAt(tInst.Position, lookPt)
				if tInst.CooldownTimer <= 0 then
					tInst.Model:PivotTo(goalCF)
				else
					local curCF = tInst.Model:GetPivot()
					tInst.Model:PivotTo(curCF:Lerp(goalCF, math.clamp(dt * 14, 0, 1)))
				end
			end

			if tInst.CooldownTimer > 0 then
				continue
			end

			local speedBonus = 1 + (if perm then perm.SpeedPct else 0) + cMods.AttackSpeedPct + bannerSpeed
			tInst.CooldownTimer = math.max(0.14, lvlDef.Cooldown / speedBonus)

			local dmgMult = 1 + (if perm then perm.DamagePct else 0) + bannerDmg
			local isCrit = false
			if (def.AttackKind == "Sniper" or def.AttackKind == "Laser") and cMods.SniperLaserCritChance > 0 then
				if math.random() < cMods.SniperLaserCritChance then
					dmgMult *= 2.2
					isCrit = true
				end
			end
			local effectiveDmg = math.max(1, math.floor(lvlDef.Damage * dmgMult + 0.5))

			local targetPositions: { Vector3 } = { target.Position }
			local hitPositions: { Vector3 } = { target.Position }

			if def.AttackKind == "Mortar" or def.AttackKind == "Frost" or def.AttackKind == "Poison" then
				local splash = lvlDef.SplashRadius or 12
				local targetCenter = target.Position
				local enemies = WaveManager.GetActiveEnemies()
				local victimIds: { string } = {}
				hitPositions = {}
				for eid, e in pairs(enemies) do
					if horizontalDist(e.Position, targetCenter) <= splash then
						table.insert(victimIds, eid)
						table.insert(hitPositions, e.Position)
					end
				end
				for _, eid in ipairs(victimIds) do
					if def.AttackKind == "Frost" and lvlDef.SlowFactor and lvlDef.SlowDuration then
						WaveManager.ApplySlow(eid, lvlDef.SlowFactor, lvlDef.SlowDuration)
					elseif def.AttackKind == "Poison" and lvlDef.PoisonDps and lvlDef.PoisonDuration then
						local pDps = lvlDef.PoisonDps * dmgMult
						WaveManager.ApplyPoison(eid, pDps, lvlDef.PoisonDuration, owner, 1)
					end
					WaveManager.DamageEnemy(eid, effectiveDmg, owner, def.AttackKind)
				end

				-- Carte Mortier Incendiaire : laisse du feu au sol pendant 4s
				if def.AttackKind == "Mortar" and cMods.MortarNapalmStacks > 0 then
					local fireDps = effectiveDmg * 0.28 * cMods.MortarNapalmStacks
					WaveManager.SpawnFireZone(targetCenter, math.max(8, splash * 0.72), fireDps, 4.0, owner)
				end

				-- Carte Sous-Munitions : 2e mini-obus sur un ennemi voisin
				if def.AttackKind == "Mortar" and cMods.MortarClusterStacks > 0 then
					local secondary: WaveManager.ActiveEnemy? = nil
					for _, e in pairs(WaveManager.GetActiveEnemies()) do
						if e.Id ~= target.Id and horizontalDist(e.Position, targetCenter) <= 22 then
							secondary = e
							break
						end
					end
					if secondary then
						local clusterDmg = math.floor(effectiveDmg * 0.55 * cMods.MortarClusterStacks)
						table.insert(targetPositions, secondary.Position)
						table.insert(hitPositions, secondary.Position)
						WaveManager.DamageEnemy(secondary.Id, clusterDmg, owner, "Mortar")
					end
				end

			elseif def.AttackKind == "Tesla" then
				local maxChains = (lvlDef.ChainCount or 3) + cMods.TeslaBonusChains
				local enemies = WaveManager.GetActiveEnemies()
				local inRange: { WaveManager.ActiveEnemy } = {}
				for _, e in pairs(enemies) do
					if horizontalDist(e.Position, tInst.Position) <= effectiveRange then
						table.insert(inRange, e)
					end
				end
				table.sort(inRange, function(a, b)
					return a.DistanceTraveled > b.DistanceTraveled
				end)
				targetPositions = {}
				hitPositions = {}
				for i = 1, math.min(maxChains, #inRange) do
					local victim = inRange[i]
					table.insert(targetPositions, victim.Position)
					table.insert(hitPositions, victim.Position)
					if cMods.TeslaStunDuration > 0 then
						WaveManager.ApplyStun(victim.Id, cMods.TeslaStunDuration)
					end
					WaveManager.DamageEnemy(victim.Id, effectiveDmg, owner, "Tesla")
				end

			elseif def.AttackKind == "Laser" then
				-- Carte Laser Perforant : traverse et touche +N ennemis alignes derriere la cible
				local hitIds: { string } = { target.Id }
				if cMods.LaserPierce > 0 then
					local dir = Vector2.new(target.Position.X - tInst.Position.X, target.Position.Z - tInst.Position.Z)
					if dir.Magnitude > 0.1 then
						local u = dir.Unit
						local extraTargets: { { Enemy: WaveManager.ActiveEnemy, Proj: number } } = {}
						for _, e in pairs(WaveManager.GetActiveEnemies()) do
							if e.Id ~= target.Id then
								local rel = Vector2.new(e.Position.X - tInst.Position.X, e.Position.Z - tInst.Position.Z)
								local proj = rel:Dot(u)
								if proj > 0 and proj <= effectiveRange + 14 then
									local perp = (rel - u * proj).Magnitude
									if perp <= 4.5 then
										table.insert(extraTargets, { Enemy = e, Proj = proj })
									end
								end
							end
						end
						table.sort(extraTargets, function(a, b)
							return a.Proj < b.Proj
						end)
						for i = 1, math.min(cMods.LaserPierce, #extraTargets) do
							local ex = extraTargets[i].Enemy
							table.insert(hitIds, ex.Id)
							table.insert(hitPositions, ex.Position)
						end
						if #extraTargets > 0 then
							targetPositions = { extraTargets[math.min(cMods.LaserPierce, #extraTargets)].Enemy.Position }
						end
					end
				end
				for _, eid in ipairs(hitIds) do
					WaveManager.DamageEnemy(eid, effectiveDmg, owner, "Laser")
				end

			else
				-- Sniper (tres longue portee, degats eleves)
				WaveManager.DamageEnemy(target.Id, effectiveDmg, owner, def.AttackKind)
			end

			local forwardDir = if toTarget.Magnitude > 0.1 then toTarget.Unit else Vector3.new(0, 0, -1)
			local muzzlePos: Vector3
			if def.AttackKind == "Laser" then
				muzzlePos = tInst.Position + Vector3.new(0, 4.6, 0) + forwardDir * 2.1
			elseif def.AttackKind == "Sniper" then
				muzzlePos = tInst.Position + Vector3.new(0, 6.0, 0) + forwardDir * 4.5
			elseif def.AttackKind == "Poison" then
				muzzlePos = tInst.Position + Vector3.new(0, 5.8, 0) + forwardDir * 1.8
			elseif def.AttackKind == "Frost" then
				muzzlePos = tInst.Position + Vector3.new(0, 6.8, 0)
			elseif def.AttackKind == "Mortar" then
				muzzlePos = tInst.Position + Vector3.new(0, 5.2, 0) + forwardDir * 1.0
			else
				muzzlePos = tInst.Position + Vector3.new(0, 7.2, 0)
			end

			Remotes.Get().EffectBroadcast:FireAllClients("TowerAttack", {
				Kind = def.AttackKind,
				SoundName = def.SoundName,
				From = muzzlePos,
				Targets = targetPositions,
				HitPositions = hitPositions,
				Color = def.PrimaryColor,
				SplashRadius = lvlDef.SplashRadius or 0,
				Damage = effectiveDmg,
				IsCrit = isCrit,
			})
		end
	end)
end

return TowerManager
