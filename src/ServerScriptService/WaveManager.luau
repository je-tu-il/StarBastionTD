--!strict
-- ServerScriptService/WaveManager.luau
-- Moteur de vagues, déplacement des ennemis le long des waypoints, effets de gel,
-- Boss, Mode Infini (Endless), Frappe Orbitale et synchronisation du match.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local AssetLoader = require(ReplicatedStorage.Modules.AssetLoader)
local FormatNumber = require(ReplicatedStorage.Modules.FormatNumber)
local Remotes = require(ReplicatedStorage.Remotes.Remotes)
local DataManager = require(script.Parent.DataManager)
local MapBuilder = require(script.Parent.MapBuilder)

export type ActiveEnemy = {
	Id: string,
	EnemyId: string,
	Position: Vector3,
	WaypointIndex: number,
	DistanceTraveled: number,
	Health: number,
	MaxHealth: number,
	Speed: number,
	GoldReward: number,
	CoreDamage: number,
	SlowFactor: number,
	SlowUntil: number,
	IsBoss: boolean,
	Model: Model,
	FillFrame: Frame?,
	HpLabel: TextLabel?,
}

local WaveManager = {}

local enemiesFolder: Folder = nil :: any
local activeEnemies: { [string]: ActiveEnemy } = {}
local enemySerial = 1

local matchState = {
	Phase = "Lobby", -- "Lobby" | "Playing" | "Victory" | "Defeat"
	MapId = "emerald_valley",
	DifficultyId = "normal",
	Wave = 0,
	EndlessMode = false,
	BaseHP = 100,
	MaxBaseHP = 100,
	SpeedMult = 1,
	AutoSkip = true,
	WaveSpawning = false,
	Intermission = 0,
}

local onWaveCompletedCallback: ((waveNumber: number) -> ())? = nil
local onMatchResetCallback: (() -> ())? = nil
local matchGeneration = 0

function WaveManager.SetCallbacks(onWaveDone: (number) -> (), onReset: () -> ())
	onWaveCompletedCallback = onWaveDone
	onMatchResetCallback = onReset
end

function WaveManager.GetMatchState(): { [string]: any }
	local count = 0
	for _ in pairs(activeEnemies) do
		count += 1
	end
	return {
		Phase = matchState.Phase,
		MapId = matchState.MapId,
		DifficultyId = matchState.DifficultyId,
		Wave = matchState.Wave,
		EndlessMode = matchState.EndlessMode,
		BaseHP = math.max(0, math.floor(matchState.BaseHP)),
		MaxBaseHP = matchState.MaxBaseHP,
		SpeedMult = matchState.SpeedMult,
		AutoSkip = matchState.AutoSkip,
		EnemiesAlive = count,
		WaveSpawning = matchState.WaveSpawning,
		Intermission = math.max(0, math.ceil(matchState.Intermission)),
	}
end

function WaveManager.BroadcastMatch()
	Remotes.Get().MatchSync:FireAllClients(WaveManager.GetMatchState())
end

function WaveManager.GetActiveEnemies(): { [string]: ActiveEnemy }
	return activeEnemies
end

function WaveManager.GetSpeedMult(): number
	return matchState.SpeedMult
end

function WaveManager.ToggleSpeed()
	matchState.SpeedMult = if matchState.SpeedMult == 1 then 2 else 1
	WaveManager.BroadcastMatch()
end

function WaveManager.ToggleAutoSkip()
	matchState.AutoSkip = not matchState.AutoSkip
	WaveManager.BroadcastMatch()
end

local function clearEnemies()
	for id, e in pairs(activeEnemies) do
		activeEnemies[id] = nil
		if e.Model and e.Model.Parent then
			e.Model:Destroy()
		end
	end
end

local function attachEnemyBillboard(model: Model, def: GameConfig.EnemyDef, maxHp: number): (Frame, TextLabel)
	local anchor = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	local gui = Instance.new("BillboardGui")
	gui.Name = "EnemyHpGui"
	gui.Size = if def.IsBoss then UDim2.new(0, 175, 0, 44) else UDim2.new(0, 105, 0, 26)
	gui.StudsOffset = Vector3.new(0, 4.6 * def.Scale, 0)
	gui.MaxDistance = 95
	gui.AlwaysOnTop = def.IsBoss == true
	gui.Parent = anchor

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	bg.BorderSizePixel = 0
	bg.Parent = gui
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 6)
	c.Parent = bg
	local st = Instance.new("UIStroke")
	st.Color = def.Color
	st.Thickness = 1.6
	st.Parent = bg

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = def.Color
	fill.BorderSizePixel = 0
	fill.Parent = bg
	local fc = Instance.new("UICorner")
	fc.CornerRadius = UDim.new(0, 6)
	fc.Parent = fill

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.Text = FormatNumber.Abbreviate(maxHp)
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.TextStrokeTransparency = 0.25
	lbl.TextScaled = true
	lbl.ZIndex = 3
	lbl.Parent = bg

	return fill, lbl
end

local function spawnEnemy(enemyId: string)
	local def = GameConfig.ENEMIES[enemyId] or GameConfig.ENEMIES.scout
	local mapDef = GameConfig.MAPS_BY_ID[matchState.MapId] or GameConfig.MAPS[1]
	local diffDef = GameConfig.DIFFICULTIES_BY_ID[matchState.DifficultyId] or GameConfig.DIFFICULTIES[1]

	local waveScale = 1 + (math.max(0, matchState.Wave - 1) * 0.16)
	if matchState.Wave > GameConfig.MATCH.MaxWaveBeforeEndless then
		waveScale *= (1.14 ^ (matchState.Wave - GameConfig.MATCH.MaxWaveBeforeEndless))
	end

	local maxHp = math.max(10, math.floor(def.BaseHealth * diffDef.HealthMult * waveScale))
	local startPos = mapDef.Waypoints[1]

	local model = AssetLoader.CreateEnemyModel(def.Color, def.AccentColor, def.Scale, def.IsBoss == true, def.CustomModelName)
	local id = "Enemy_" .. tostring(enemySerial)
	enemySerial += 1
	model.Name = id
	model:SetAttribute("EnemyUid", id)
	model:PivotTo(CFrame.new(startPos))
	model.Parent = enemiesFolder

	local fill, lbl = attachEnemyBillboard(model, def, maxHp)

	activeEnemies[id] = {
		Id = id,
		EnemyId = def.Id,
		Position = startPos,
		WaypointIndex = 2,
		DistanceTraveled = 0,
		Health = maxHp,
		MaxHealth = maxHp,
		Speed = def.Speed,
		GoldReward = def.GoldReward,
		CoreDamage = def.CoreDamage,
		SlowFactor = 0,
		SlowUntil = 0,
		IsBoss = def.IsBoss == true,
		Model = model,
		FillFrame = fill,
		HpLabel = lbl,
	}

	if def.IsBoss then
		Remotes.Get().EffectBroadcast:FireAllClients("BossSpawned", { Position = startPos })
	end
end

function WaveManager.ApplySlow(enemyId: string, slowFactor: number, duration: number)
	local e = activeEnemies[enemyId]
	if not e then
		return
	end
	local now = os.clock()
	e.SlowFactor = math.max(e.SlowFactor, math.clamp(slowFactor, 0, 0.7))
	e.SlowUntil = math.max(e.SlowUntil, now + duration)
end

function WaveManager.DamageEnemy(enemyId: string, damage: number, killerPlayer: Player?): boolean
	local e = activeEnemies[enemyId]
	if not e then
		return false
	end
	e.Health -= math.max(1, math.floor(damage))

	if e.Health <= 0 then
		local pos = e.Position
		local rewardGold = e.GoldReward
		activeEnemies[enemyId] = nil
		if e.Model and e.Model.Parent then
			e.Model:Destroy()
		end

		for _, p in ipairs(Players:GetPlayers()) do
			local d = DataManager.Get(p)
			if d then
				d.Gold += rewardGold
				d.EnemiesDefeated += 1
				DataManager.MarkDirty(p)
				DataManager.SyncClient(p)
			end
		end

		Remotes.Get().EffectBroadcast:FireAllClients("EnemyKilled", {
			Position = pos,
			Gold = rewardGold,
			IsBoss = e.IsBoss,
			KillerUserId = if killerPlayer then killerPlayer.UserId else 0,
		})
		return true
	else
		local ratio = math.clamp(e.Health / math.max(1, e.MaxHealth), 0, 1)
		if e.FillFrame and e.FillFrame.Parent then
			e.FillFrame.Size = UDim2.fromScale(ratio, 1)
		end
		if e.HpLabel and e.HpLabel.Parent then
			e.HpLabel.Text = FormatNumber.Abbreviate(e.Health)
		end
		return false
	end
end

function WaveManager.CastOrbitalStrike(player: Player): (boolean, string)
	if matchState.Phase ~= "Playing" then
		return false, "NotPlaying"
	end
	local d = DataManager.Get(player)
	if not d then
		return false, "NoData"
	end
	local now = os.clock()
	if (now - d.LastOrbitalAt) < GameConfig.MATCH.OrbitalStrikeCooldown then
		return false, "Cooldown"
	end

	d.LastOrbitalAt = now
	DataManager.SyncClient(player)

	local strikeDmg = math.floor(GameConfig.MATCH.OrbitalStrikeBaseDamage * (1 + matchState.Wave * 0.45))
	local targets: { Vector3 } = {}
	local ids: { string } = {}
	for id, e in pairs(activeEnemies) do
		table.insert(ids, id)
		table.insert(targets, e.Position)
	end

	for _, id in ipairs(ids) do
		WaveManager.DamageEnemy(id, strikeDmg, player)
	end

	Remotes.Get().EffectBroadcast:FireAllClients("OrbitalStrike", {
		Targets = targets,
		Damage = strikeDmg,
	})
	return true, "OrbitalFired"
end

function WaveManager.StartNextWave()
	if matchState.Phase ~= "Playing" or matchState.WaveSpawning then
		return
	end
	matchState.Wave += 1
	matchState.WaveSpawning = true
	matchState.Intermission = 0

	local gen = matchGeneration
	local waveNum = matchState.Wave
	local waveDef = GameConfig.GetWaveDefinition(waveNum)

	Remotes.Get().EffectBroadcast:FireAllClients("WaveStarted", { Wave = waveNum })
	WaveManager.BroadcastMatch()

	task.spawn(function()
		for _, grp in ipairs(waveDef.Groups) do
			for _ = 1, grp.Count do
				if gen ~= matchGeneration or matchState.Phase ~= "Playing" then
					return
				end
				spawnEnemy(grp.EnemyId)
				local waitTime = grp.Interval / math.max(1, matchState.SpeedMult)
				task.wait(waitTime)
			end
		end
		if gen == matchGeneration then
			matchState.WaveSpawning = false
			WaveManager.BroadcastMatch()
		end
	end)
end

local function handleWaveCleared()
	local waveDef = GameConfig.GetWaveDefinition(matchState.Wave)
	local mapDef = GameConfig.MAPS_BY_ID[matchState.MapId] or GameConfig.MAPS[1]
	local diffDef = GameConfig.DIFFICULTIES_BY_ID[matchState.DifficultyId] or GameConfig.DIFFICULTIES[1]
	local mult = mapDef.RewardMult * diffDef.RewardMult

	local goldBonus = math.floor(waveDef.BonusGold * mult)
	local gemBonus = math.max(1, math.floor(waveDef.BonusGems * mult))

	for _, p in ipairs(Players:GetPlayers()) do
		local d = DataManager.Get(p)
		if d then
			d.Gold += goldBonus
			d.Gems += gemBonus
			if matchState.Wave > d.BestWave then
				d.BestWave = matchState.Wave
			end
			DataManager.MarkDirty(p)
			DataManager.SyncClient(p)
		end
	end

	if onWaveCompletedCallback then
		onWaveCompletedCallback(matchState.Wave)
	end

	-- Vérifie Victoire à la Vague 15 (sauf si déjà en Mode Infini)
	if not matchState.EndlessMode and matchState.Wave >= GameConfig.MATCH.MaxWaveBeforeEndless then
		matchState.Phase = "Victory"
		local winGems = math.floor(GameConfig.MATCH.VictoryBonusGems * mult)
		for _, p in ipairs(Players:GetPlayers()) do
			local d = DataManager.Get(p)
			if d then
				d.Wins += 1
				d.Gems += winGems
				DataManager.MarkDirty(p)
				DataManager.SyncClient(p)
			end
		end
		Remotes.Get().EffectBroadcast:FireAllClients("Victory", { Gems = winGems })
		WaveManager.BroadcastMatch()
		return
	end

	matchState.Intermission = GameConfig.MATCH.IntermissionSeconds
	WaveManager.BroadcastMatch()
end

function WaveManager.StartMatch(mapId: string?, difficultyId: string?)
	matchGeneration += 1
	clearEnemies()

	local targetMap = if mapId and GameConfig.MAPS_BY_ID[mapId] then mapId else matchState.MapId
	local targetDiff = if difficultyId and GameConfig.DIFFICULTIES_BY_ID[difficultyId] then difficultyId else matchState.DifficultyId
	local diffDef = GameConfig.DIFFICULTIES_BY_ID[targetDiff]

	matchState.MapId = targetMap
	matchState.DifficultyId = targetDiff
	matchState.Phase = "Playing"
	matchState.Wave = 0
	matchState.EndlessMode = false
	matchState.BaseHP = diffDef.BaseHealth
	matchState.MaxBaseHP = diffDef.BaseHealth
	matchState.WaveSpawning = false
	matchState.Intermission = 4

	MapBuilder.Build(targetMap)
	MapBuilder.UpdateCoreHP(matchState.BaseHP, matchState.MaxBaseHP)

	if onMatchResetCallback then
		onMatchResetCallback()
	end

	for _, p in ipairs(Players:GetPlayers()) do
		local d = DataManager.Get(p)
		if d then
			d.Gold = diffDef.StartGold
			d.LastOrbitalAt = -999
			DataManager.SyncClient(p)
		end
		local char = p.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if root and root:IsA("BasePart") then
			root.CFrame = CFrame.new(0, 6, 62)
		end
	end

	WaveManager.BroadcastMatch()
end

function WaveManager.ContinueEndless()
	if matchState.Phase ~= "Victory" then
		return
	end
	matchState.EndlessMode = true
	matchState.Phase = "Playing"
	matchState.Intermission = 4
	WaveManager.BroadcastMatch()
end

function WaveManager.SkipIntermission()
	if matchState.Phase == "Playing" and not matchState.WaveSpawning then
		WaveManager.StartNextWave()
	end
end

function WaveManager.Init()
	local existing = Workspace:FindFirstChild("StarBastionEnemies")
	if existing then
		existing:Destroy()
	end
	enemiesFolder = Instance.new("Folder")
	enemiesFolder.Name = "StarBastionEnemies"
	enemiesFolder.Parent = Workspace

	local waveClearedGuard = false

	RunService.Heartbeat:Connect(function(dt: number)
		if matchState.Phase ~= "Playing" then
			return
		end

		local mapDef = GameConfig.MAPS_BY_ID[matchState.MapId] or GameConfig.MAPS[1]
		local wps = mapDef.Waypoints
		local now = os.clock()
		local scaledDt = dt * matchState.SpeedMult
		local aliveCount = 0

		for id, e in pairs(activeEnemies) do
			aliveCount += 1
			local slowMult = if now < e.SlowUntil then (1 - e.SlowFactor) else 1.0
			local step = e.Speed * slowMult * scaledDt

			local targetWP = wps[e.WaypointIndex]
			if not targetWP then
				-- Atteint le Bastion Core !
				activeEnemies[id] = nil
				if e.Model and e.Model.Parent then
					e.Model:Destroy()
				end
				matchState.BaseHP = math.max(0, matchState.BaseHP - e.CoreDamage)
				MapBuilder.UpdateCoreHP(matchState.BaseHP, matchState.MaxBaseHP)
				WaveManager.BroadcastMatch()

				if matchState.BaseHP <= 0 then
					matchState.Phase = "Defeat"
					clearEnemies()
					WaveManager.BroadcastMatch()
					return
				end
				continue
			end

			local delta = targetWP - e.Position
			local dist = delta.Magnitude
			if dist <= step then
				e.Position = targetWP
				e.DistanceTraveled += dist
				e.WaypointIndex += 1
			else
				local dir = delta / dist
				e.Position = e.Position + dir * step
				e.DistanceTraveled += step
				if e.Model and e.Model.Parent then
					e.Model:PivotTo(CFrame.lookAt(e.Position, targetWP))
				end
			end
		end

		-- Gestion intermission & passage à la vague suivante
		if matchState.Wave > 0 and not matchState.WaveSpawning and aliveCount == 0 and matchState.Intermission <= 0 then
			if not waveClearedGuard then
				waveClearedGuard = true
				handleWaveCleared()
			end
		elseif matchState.WaveSpawning or aliveCount > 0 then
			waveClearedGuard = false
		end

		if matchState.Intermission > 0 and not matchState.WaveSpawning and aliveCount == 0 then
			matchState.Intermission -= dt
			if matchState.Intermission <= 0 then
				matchState.Intermission = 0
				if matchState.AutoSkip or matchState.Wave == 0 then
					WaveManager.StartNextWave()
				else
					WaveManager.BroadcastMatch()
				end
			end
		end
	end)
end

return WaveManager
