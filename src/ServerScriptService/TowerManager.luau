--!strict
-- ServerScriptService/TowerManager.luau
-- Placement serveur autoritaire, améliorations Niv. 1->4, vente (70%), ciblage (First/Strongest/Closest),
-- tir temps réel (Laser, Frost AoE, Mortar AoE, Tesla Chain, Void Railgun) & revenus Star Farm.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local Towers = require(ReplicatedStorage.Config.Towers)
local AssetLoader = require(ReplicatedStorage.Modules.AssetLoader)
local Remotes = require(ReplicatedStorage.Remotes.Remotes)
local DataManager = require(script.Parent.DataManager)
local MapBuilder = require(script.Parent.MapBuilder)
local WaveManager = require(script.Parent.WaveManager)

export type PlacedTower = {
	Uid: string,
	TowerId: string,
	OwnerUserId: number,
	Position: Vector3,
	Level: number,
	TotalSpent: number,
	TargetMode: "First" | "Strongest" | "Closest",
	TraitId: string,
	CooldownTimer: number,
	Model: Model,
}

local TowerManager = {}

local towersFolder: Folder = nil :: any
local placedTowers: { [string]: PlacedTower } = {}

function TowerManager.ClearAll()
	for uid, tInst in pairs(placedTowers) do
		placedTowers[uid] = nil
		if tInst.Model and tInst.Model.Parent then
			tInst.Model:Destroy()
		end
	end
end

function TowerManager.GetPlayerTowerCount(userId: number): number
	local n = 0
	for _, tInst in pairs(placedTowers) do
		if tInst.OwnerUserId == userId then
			n += 1
		end
	end
	return n
end

local function createTowerVisual(tInst: PlacedTower)
	if tInst.Model and tInst.Model.Parent then
		tInst.Model:Destroy()
	end
	local def = Towers.BY_ID[tInst.TowerId]
	if not def then
		return
	end
	local model = AssetLoader.CreateTowerModel(def.AttackKind, def.PrimaryColor, def.AccentColor, tInst.Level, def.CustomModelName)
	model.Name = tInst.Uid
	model:SetAttribute("TowerUid", tInst.Uid)
	model:SetAttribute("TowerId", tInst.TowerId)
	model:SetAttribute("OwnerUserId", tInst.OwnerUserId)
	model:SetAttribute("Level", tInst.Level)
	model:SetAttribute("TargetMode", tInst.TargetMode)
	model:SetAttribute("TraitId", tInst.TraitId)
	model:SetAttribute("TotalSpent", tInst.TotalSpent)
	model:PivotTo(CFrame.new(tInst.Position))
	model.Parent = towersFolder

	-- Petit badge de niveau au-dessus de la tour
	local anchor = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	if anchor then
		local gui = Instance.new("BillboardGui")
		gui.Name = "TowerTag"
		gui.Size = UDim2.new(0, 120, 0, 26)
		gui.StudsOffset = Vector3.new(0, 7.6, 0)
		gui.MaxDistance = 70
		gui.Parent = anchor

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
		lbl.BackgroundTransparency = 0.25
		lbl.Font = Enum.Font.FredokaOne
		lbl.Text = string.format("Lv.%d %s", tInst.Level, def.NameFR)
		lbl.TextColor3 = def.PrimaryColor
		lbl.TextScaled = true
		lbl.Parent = gui
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 8)
		c.Parent = lbl
	end

	tInst.Model = model
end

function TowerManager.IsValidPlacement(pos: Vector3): boolean
	if math.abs(pos.X) > 84 or math.abs(pos.Z) > 68 then
		return false
	end
	if MapBuilder.DistanceToPath(pos, MapBuilder.GetCurrentMapId()) < (GameConfig.MATCH.PathHalfWidth + 2.2) then
		return false
	end
	for _, other in pairs(placedTowers) do
		local dx = other.Position.X - pos.X
		local dz = other.Position.Z - pos.Z
		if math.sqrt(dx * dx + dz * dz) < GameConfig.MATCH.MinTowerSpacing then
			return false
		end
	end
	return true
end

function TowerManager.PlaceTower(player: Player, towerId: string, rawPos: Vector3): (boolean, string, any?)
	local d = DataManager.Get(player)
	if not d then
		return false, "NoData", nil
	end
	local def = Towers.BY_ID[towerId]
	if not def or not d.UnlockedTowers[towerId] then
		return false, "LockedTower", nil
	end
	if TowerManager.GetPlayerTowerCount(player.UserId) >= GameConfig.MATCH.MaxTowersPerPlayer then
		return false, "MaxTowers", nil
	end
	if d.Gold < def.PlaceCost then
		return false, "NotEnoughGold", nil
	end

	local pos = Vector3.new(rawPos.X, 2.0, rawPos.Z)
	if not TowerManager.IsValidPlacement(pos) then
		return false, "BadPlacement", nil
	end

	d.Gold -= def.PlaceCost
	d.TowersPlaced += 1
	DataManager.MarkDirty(player)

	local uid = "Tower_" .. HttpService:GenerateGUID(false)
	local traitId = d.TowerTraits[towerId] or "none"
	local tInst: PlacedTower = {
		Uid = uid,
		TowerId = towerId,
		OwnerUserId = player.UserId,
		Position = pos,
		Level = 1,
		TotalSpent = def.PlaceCost,
		TargetMode = "First",
		TraitId = traitId,
		CooldownTimer = 0.2,
		Model = nil :: any,
	}
	placedTowers[uid] = tInst
	createTowerVisual(tInst)
	DataManager.SyncClient(player)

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
	if tInst.Level >= #def.Levels then
		return false, "MaxLevel"
	end

	local nextLvl = def.Levels[tInst.Level + 1]
	if d.Gold < nextLvl.UpgradeCost then
		return false, "NotEnoughGold"
	end

	d.Gold -= nextLvl.UpgradeCost
	d.TowersUpgraded += 1
	tInst.Level += 1
	tInst.TotalSpent += nextLvl.UpgradeCost
	createTowerVisual(tInst)

	DataManager.MarkDirty(player)
	DataManager.SyncClient(player)
	return true, "Upgraded"
end

function TowerManager.SellTower(player: Player, towerUid: string): (boolean, string)
	local d = DataManager.Get(player)
	local tInst = placedTowers[towerUid]
	if not d or not tInst or tInst.OwnerUserId ~= player.UserId then
		return false, "InvalidTower"
	end

	local refund = math.floor(tInst.TotalSpent * GameConfig.MATCH.SellRefundRatio)
	d.Gold += refund
	placedTowers[towerUid] = nil
	if tInst.Model and tInst.Model.Parent then
		tInst.Model:Destroy()
	end
	DataManager.SyncClient(player)
	return true, "Sold"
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

function TowerManager.GrantWaveFarmIncome()
	for _, tInst in pairs(placedTowers) do
		local def = Towers.BY_ID[tInst.TowerId]
		if def and def.AttackKind == "Farm" then
			local _, _, _, income = Towers.GetEffectiveStats(tInst.TowerId, tInst.Level, tInst.TraitId)
			if income > 0 then
				local owner = Players:GetPlayerByUserId(tInst.OwnerUserId)
				if owner then
					local d = DataManager.Get(owner)
					if d then
						d.Gold += income
						DataManager.SyncClient(owner)
						Remotes.Get().EffectBroadcast:FireAllClients("FarmIncome", {
							Position = tInst.Position,
							Gold = income,
						})
					end
				end
			end
		end
	end
end

local function pickTarget(tInst: PlacedTower, range: number): WaveManager.ActiveEnemy?
	local enemies = WaveManager.GetActiveEnemies()
	local best: WaveManager.ActiveEnemy? = nil
	local bestScore = -math.huge

	for _, e in pairs(enemies) do
		local dist = (e.Position - tInst.Position).Magnitude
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
		local speed = WaveManager.GetSpeedMult()
		local scaledDt = dt * speed

		for _, tInst in pairs(placedTowers) do
			local def = Towers.BY_ID[tInst.TowerId]
			if not def or def.AttackKind == "Farm" then
				continue
			end

			tInst.CooldownTimer -= scaledDt
			if tInst.CooldownTimer > 0 then
				continue
			end

			local dmg, range, cooldown = Towers.GetEffectiveStats(tInst.TowerId, tInst.Level, tInst.TraitId)
			local lvlDef = def.Levels[tInst.Level]
			local target = pickTarget(tInst, range)
			if not target then
				continue
			end

			tInst.CooldownTimer = cooldown
			local owner = Players:GetPlayerByUserId(tInst.OwnerUserId)

			-- Oriente la tour vers sa cible (en gardant l'axe Y horizontal)
			if tInst.Model and tInst.Model.Parent then
				local lookPt = Vector3.new(target.Position.X, tInst.Position.Y, target.Position.Z)
				if (lookPt - tInst.Position).Magnitude > 0.1 then
					tInst.Model:PivotTo(CFrame.lookAt(tInst.Position, lookPt))
				end
			end

			local hitPositions: { Vector3 } = { target.Position }

			if def.AttackKind == "Mortar" or def.AttackKind == "Frost" then
				local splash = lvlDef.SplashRadius or 10
				local targetCenter = target.Position
				local enemies = WaveManager.GetActiveEnemies()
				local victimIds: { string } = {}
				for eid, e in pairs(enemies) do
					if (e.Position - targetCenter).Magnitude <= splash then
						table.insert(victimIds, eid)
					end
				end
				for _, eid in ipairs(victimIds) do
					if def.AttackKind == "Frost" and lvlDef.SlowFactor and lvlDef.SlowDuration then
						WaveManager.ApplySlow(eid, lvlDef.SlowFactor, lvlDef.SlowDuration)
					end
					WaveManager.DamageEnemy(eid, dmg, owner)
				end

			elseif def.AttackKind == "Tesla" then
				local maxChains = lvlDef.ChainCount or 3
				local enemies = WaveManager.GetActiveEnemies()
				local inRange: { WaveManager.ActiveEnemy } = {}
				for _, e in pairs(enemies) do
					if (e.Position - tInst.Position).Magnitude <= range then
						table.insert(inRange, e)
					end
				end
				table.sort(inRange, function(a, b)
					return a.DistanceTraveled > b.DistanceTraveled
				end)
				hitPositions = {}
				for i = 1, math.min(maxChains, #inRange) do
					table.insert(hitPositions, inRange[i].Position)
					WaveManager.DamageEnemy(inRange[i].Id, dmg, owner)
				end
			else
				WaveManager.DamageEnemy(target.Id, dmg, owner)
			end

			Remotes.Get().EffectBroadcast:FireAllClients("TowerAttack", {
				Kind = def.AttackKind,
				From = tInst.Position + Vector3.new(0, 4.2, 0),
				Targets = hitPositions,
				Color = def.PrimaryColor,
				SplashRadius = lvlDef.SplashRadius or 0,
				Damage = dmg,
			})
		end
	end)
end

return TowerManager
