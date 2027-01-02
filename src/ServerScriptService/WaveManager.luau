--!strict
-- ServerScriptService/WaveManager.luau
-- Moteur de vagues : Difficultes (Facile/Normal/Difficile/Cauchemar), Mode Infini apres vague 15,
-- Traits de vagues annonces avant la vague (des v.6, 1/3), Defi du jour deterministe (bonus off),
-- Poison cumulable + Contagion, Flaques de feu (Napalm), Eclat glacial, Foudre du chateau,
-- PV adaptes au nombre de joueurs, score independant de la vitesse 2x, podium et suivi des rivaux.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local PowerCards = require(ReplicatedStorage.Config.PowerCards)
local AssetLoader = require(ReplicatedStorage.Modules.AssetLoader)
local FormatNumber = require(ReplicatedStorage.Modules.FormatNumber)
local ReplayLogic = require(ReplicatedStorage.Modules.ReplayLogic)
local Remotes = require(ReplicatedStorage.Remotes.Remotes)
local DataManager = require(script.Parent.DataManager)
local MapBuilder = require(script.Parent.MapBuilder)
local ProgressionManager = require(script.Parent.ProgressionManager)
local QuestManager = require(script.Parent.QuestManager)
local LeaderboardManager = require(script.Parent.LeaderboardManager)
local PowerCardManager = require(script.Parent.PowerCardManager)
local VoteManager = require(script.Parent.VoteManager)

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
	ScoreValue: number,
	CoreDamage: number,
	LaserDamageMult: number,
	RegenPctPerSec: number,
	SlowFactor: number,
	SlowUntil: number,
	StunUntil: number,
	PoisonStacks: number,
	PoisonDpsPerStack: number,
	PoisonUntil: number,
	PoisonOwnerUserId: number,
	WalkStyle: "Hop" | "Run" | "Stomp",
	WalkPhase: number,
	IsBoss: boolean,
	Model: Model,
	HpGui: BillboardGui?,
	FillFrame: Frame?,
	HpLabel: TextLabel?,
}

type FireZone = {
	Position: Vector3,
	Radius: number,
	Dps: number,
	ExpiresAt: number,
	OwnerUserId: number,
}

local WaveManager = {}

local enemiesFolder: Folder = nil :: any
local activeEnemies: { [string]: ActiveEnemy } = {}
local activeFireZones: { FireZone } = {}
local enemySerial = 1

local matchState = {
	Phase = "Ready", -- "Ready" | "Playing" | "VictoryChoice" | "Defeat"
	Wave = 0,
	MaxWaves = GameConfig.MATCH.MaxWaves,
	IsEndless = false,
	IsDaily = false,
	DifficultyId = "normal",
	Seed = 1337,
	DayId = ReplayLogic.GetDayId(),
	BaseHP = GameConfig.MATCH.BaseHealth,
	MaxBaseHP = GameConfig.MATCH.BaseHealth,
	SpeedMult = 1,
	WaveSpawning = false,
	Intermission = 0,
	WaveTotal = 0,
	WaveRemaining = 0,
	CurrentTraitId = nil :: string?,
	NextTraitId = nil :: string?,
	TeamScore = 0,
	MatchSimTime = 0,
	WaveStartSimTime = 0,
	PendingCardPause = false,
}

local onMatchResetCallback: (() -> ())? = nil
local onWaveClearedCallback: ((wave: number, isDaily: boolean) -> ())? = nil
local onWaveStartedCallback: ((wave: number) -> ())? = nil
local matchGeneration = 0
local castleLightningCooldown = 0
local statusTickAcc = 0
local damageQuestBuffer: { [number]: number } = {}
local rivalTracker: { [number]: string } = {}
local lastLiveLbSubmit = 0
-- Vague d'arrivee de chaque joueur (1 = present depuis le debut) : sert aux recompenses et aux records
local joinWave: { [number]: number } = {}

function WaveManager.NotePlayerJoined(player: Player)
	joinWave[player.UserId] = math.max(1, matchState.Wave)
end

local function canRecord(player: Player): boolean
	return (joinWave[player.UserId] or 1) <= 3
end

function WaveManager.SetCallbacks(
	onReset: () -> (),
	onWaveCleared: ((wave: number, isDaily: boolean) -> ())?,
	onWaveStarted: ((wave: number) -> ())?
)
	onMatchResetCallback = onReset
	onWaveClearedCallback = onWaveCleared
	onWaveStartedCallback = onWaveStarted
end

function WaveManager.GetPhase(): string
	return matchState.Phase
end

function WaveManager.IsDailyChallenge(): boolean
	return matchState.IsDaily
end

function WaveManager.IsEndless(): boolean
	return matchState.IsEndless
end

function WaveManager.GetMatchDayId(): number
	return matchState.DayId
end

function WaveManager.GetDifficultyId(): string
	return matchState.DifficultyId
end

function WaveManager.GetCurrentWave(): number
	return matchState.Wave
end

function WaveManager.GetActiveEnemies(): { [string]: ActiveEnemy }
	return activeEnemies
end

function WaveManager.GetSpeedMult(): number
	return matchState.SpeedMult
end

function WaveManager.GetMatchState(): { [string]: any }
	local aliveCount = 0
	for _ in pairs(activeEnemies) do
		aliveCount += 1
	end

	-- Classement live des joueurs dans le serveur (pour multijoueur)
	local serverPlayers = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local d = DataManager.Get(p)
		if d then
			table.insert(serverPlayers, {
				UserId = p.UserId,
				Name = if p.DisplayName ~= "" then p.DisplayName else p.Name,
				Score = math.floor(d.MatchScore),
				Damage = math.floor(d.MatchDamage),
				Kills = d.MatchKills,
			})
		end
	end
	table.sort(serverPlayers, function(a, b)
		if a.Score ~= b.Score then
			return a.Score > b.Score
		end
		return a.Damage > b.Damage
	end)

	-- Prochain rival global/quotidien pour le joueur ou l'equipe
	local rivalMode: "Daily" | "Endless" = if matchState.IsDaily then "Daily" else "Endless"
	local refVal = if matchState.IsDaily
		then matchState.TeamScore
		else ReplayLogic.EncodeEndlessRecord(matchState.Wave, matchState.TeamScore)
	local firstPlayer = Players:GetPlayers()[1]
	local nextRival = if matchState.DifficultyId == "easy" and not matchState.IsDaily then nil else LeaderboardManager.GetNextRivalForPlayer(
		if firstPlayer then firstPlayer.UserId else 0,
		rivalMode,
		refVal
	)

	return {
		Phase = matchState.Phase,
		Wave = matchState.Wave,
		MaxWaves = matchState.MaxWaves,
		IsEndless = matchState.IsEndless,
		IsDaily = matchState.IsDaily,
		DifficultyId = matchState.DifficultyId,
		BaseHP = math.max(0, math.floor(matchState.BaseHP)),
		MaxBaseHP = matchState.MaxBaseHP,
		SpeedMult = matchState.SpeedMult,
		EnemiesAlive = aliveCount,
		WaveSpawning = matchState.WaveSpawning,
		Intermission = math.max(0, math.ceil(matchState.Intermission)),
		WaveTotal = matchState.WaveTotal,
		WaveRemaining = math.max(0, matchState.WaveRemaining),
		CurrentTraitId = matchState.CurrentTraitId,
		NextTraitId = matchState.NextTraitId,
		TeamScore = math.floor(matchState.TeamScore),
		PendingCardPause = matchState.PendingCardPause,
		PlayerCount = #Players:GetPlayers(),
		ServerLeaderboard = serverPlayers,
		NextRival = nextRival,
		ActiveVote = VoteManager.GetState(),
	}
end

function WaveManager.BroadcastMatch()
	Remotes.Get().MatchSync:FireAllClients(WaveManager.GetMatchState())
end

function WaveManager.ToggleSpeed()
	matchState.SpeedMult = if matchState.SpeedMult == 1 then 2 else 1
	WaveManager.BroadcastMatch()
end

-- Or de depart d'un joueur selon difficulte, Labo, Compagnon et vague en cours (arrivee en cours de partie)
function WaveManager.ComputeStartGoldForPlayer(player: Player, waveNumber: number): number
	local diff = GameConfig.GetDifficulty(if matchState.IsDaily then "normal" else matchState.DifficultyId)
	local perm = ProgressionManager.GetPlayerPermanentModifiers(player, matchState.IsDaily)
	local base = math.floor((diff.StartGold + perm.StartGoldFlat) * (1 + perm.StartGoldPct))
	local lateJoinBonus = math.max(0, waveNumber - 1) * 110
	return base + lateJoinBonus
end

-- Calcule les PV max du chateau selon la difficulte et la moyenne des bonus permanents (desactives en Defi du jour)
local function computeMatchBaseHP(): number
	local diff = GameConfig.GetDifficulty(if matchState.IsDaily then "normal" else matchState.DifficultyId)
	local base = diff.BaseHP
	if matchState.IsDaily then
		return base
	end
	local bonusMax = 0
	for _, p in ipairs(Players:GetPlayers()) do
		local perm = ProgressionManager.GetPlayerPermanentModifiers(p, false)
		if perm.CastleHpFlat > bonusMax then
			bonusMax = perm.CastleHpFlat
		end
	end
	return base + bonusMax
end

function WaveManager.HealCastle(amount: number)
	if amount <= 0 or matchState.Phase ~= "Playing" then
		return
	end
	matchState.BaseHP = math.min(matchState.MaxBaseHP, matchState.BaseHP + math.floor(amount))
	MapBuilder.UpdateCastleHP(matchState.BaseHP, matchState.MaxBaseHP)
	WaveManager.BroadcastMatch()
end

-- Verifie si un joueur vient de depasser son prochain rival en direct -> annonce + son !
local function checkRivalSurpassed()
	if matchState.DifficultyId == "easy" and not matchState.IsDaily then
		return
	end
	local mode: "Daily" | "Endless" = if matchState.IsDaily then "Daily" else "Endless"
	local currentVal = if matchState.IsDaily
		then matchState.TeamScore
		else ReplayLogic.EncodeEndlessRecord(matchState.Wave, matchState.TeamScore)

	for _, p in ipairs(Players:GetPlayers()) do
		local nextRival = LeaderboardManager.GetNextRivalForPlayer(p.UserId, mode, currentVal)
		local newName = if nextRival then nextRival.Name else ""
		local prevName = rivalTracker[p.UserId]
		if prevName and prevName ~= "" and prevName ~= newName then
			Remotes.Get().EffectBroadcast:FireClient(p, "RivalPassed", {
				RivalName = prevName,
			})
		end
		rivalTracker[p.UserId] = newName
	end
end

local function clearEnemies()
	for id, e in pairs(activeEnemies) do
		activeEnemies[id] = nil
		if e.Model and e.Model.Parent then
			e.Model:Destroy()
		end
	end
	table.clear(activeFireZones)
end

-- Barre de PV compacte, masquee par defaut (Enabled = false) et visible uniquement apres un degat
local function attachEnemyHealthBar(model: Model, def: GameConfig.EnemyDef, maxHp: number): (BillboardGui?, Frame?, TextLabel?)
	local anchor = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	if not anchor then
		return nil, nil, nil
	end

	local bboxCF, bboxSize = model:GetBoundingBox()
	local topY = bboxCF.Position.Y + bboxSize.Y * 0.5
	local offsetY = math.max(1.6, (topY - anchor.Position.Y) + 1.1)

	local gui = Instance.new("BillboardGui")
	gui.Name = "EnemyHpGui"
	gui.Size = if def.IsBoss then UDim2.new(0, 108, 0, 22) else UDim2.new(0, 42, 0, 8)
	gui.StudsOffset = Vector3.new(0, offsetY, 0)
	gui.MaxDistance = 320
	gui.AlwaysOnTop = false
	gui.Enabled = false
	gui.Parent = anchor

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(36, 42, 58)
	bg.BorderSizePixel = 0
	bg.Parent = gui

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.45, 0)
	c.Parent = bg

	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(24, 28, 40)
	st.Thickness = 2
	st.Parent = bg

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(92, 214, 98)
	fill.BorderSizePixel = 0
	fill.Parent = bg

	local fc = Instance.new("UICorner")
	fc.CornerRadius = UDim.new(0.45, 0)
	fc.Parent = fill

	local lbl = Instance.new("TextLabel")
	lbl.Visible = def.IsBoss == true
	lbl.Size = UDim2.fromScale(1, 0.9)
	lbl.Position = UDim2.fromScale(0, 0.05)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.Text = FormatNumber.Abbreviate(maxHp)
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.TextStrokeColor3 = Color3.fromRGB(24, 28, 40)
	lbl.TextStrokeTransparency = 0.15
	lbl.TextScaled = true
	lbl.ZIndex = 3
	lbl.Parent = bg

	return gui, fill, lbl
end

local function spawnEnemy(enemyId: string, waveDef: GameConfig.WaveDef)
	local def = GameConfig.ENEMIES[enemyId] or GameConfig.ENEMIES.slime
	local wps = GameConfig.MAP.Waypoints
	local startPos = wps[1]

	local diff = GameConfig.GetDifficulty(if matchState.IsDaily then "normal" else matchState.DifficultyId)
	local trait = if waveDef.TraitId then GameConfig.WAVE_TRAITS[waveDef.TraitId] else nil

	-- PV adaptes au nombre de joueurs (1 joueur = 1.0x, +45% par joueur supplementaire)
	local playerCount = math.max(1, #Players:GetPlayers())
	local mpHpMult = 1 + (playerCount - 1) * 0.45

	local maxHp = math.max(12, math.floor(def.BaseHealth * waveDef.HpMultiplier * diff.HpMult * mpHpMult))
	local speed = def.Speed * waveDef.SpeedMultiplier * diff.SpeedMult
	local baseGold = if matchState.Wave <= 4 then def.GoldReward else math.floor(def.GoldReward * 0.62)
	local goldReward = math.max(4, math.floor(baseGold * (if trait then trait.GoldMult else 1.0)))
	local scoreVal = math.max(5, math.floor((def.ScoreValue + matchState.Wave * 2) * (if trait then trait.ScoreMult else 1.0) * diff.ScoreMult))

	local model = AssetLoader.CreateEnemyModel(def.Id, def.ModelName, def.Height)
	local id = "Enemy_" .. tostring(enemySerial)
	enemySerial += 1
	model.Name = id
	model:SetAttribute("EnemyUid", id)
	if waveDef.TraitId then
		model:SetAttribute("WaveTrait", waveDef.TraitId)
	end
	model:PivotTo(CFrame.lookAt(startPos, Vector3.new(wps[2].X, startPos.Y, wps[2].Z)))
	model.Parent = enemiesFolder

	local hpGui, fill, lbl = attachEnemyHealthBar(model, def, maxHp)

	activeEnemies[id] = {
		Id = id,
		EnemyId = def.Id,
		Position = startPos,
		WaypointIndex = 2,
		DistanceTraveled = 0,
		Health = maxHp,
		MaxHealth = maxHp,
		Speed = speed,
		GoldReward = goldReward,
		ScoreValue = scoreVal,
		CoreDamage = def.CoreDamage,
		LaserDamageMult = if trait then trait.LaserDamageMult else 1.0,
		RegenPctPerSec = if trait then trait.RegenPctPerSec else 0,
		SlowFactor = 0,
		SlowUntil = 0,
		StunUntil = 0,
		PoisonStacks = 0,
		PoisonDpsPerStack = 0,
		PoisonUntil = 0,
		PoisonOwnerUserId = 0,
		WalkStyle = def.WalkStyle,
		WalkPhase = math.random() * math.pi * 2,
		IsBoss = def.IsBoss == true,
		Model = model,
		HpGui = hpGui,
		FillFrame = fill,
		HpLabel = lbl,
	}

	if def.IsBoss then
		Remotes.Get().EffectBroadcast:FireAllClients("BossSpawned", {
			Position = startPos,
			Wave = matchState.Wave,
		})
	end
end

function WaveManager.ApplySlow(enemyId: string, slowFactor: number, duration: number)
	local e = activeEnemies[enemyId]
	if not e then
		return
	end
	local now = matchState.MatchSimTime
	e.SlowFactor = math.max(e.SlowFactor, math.clamp(slowFactor, 0, 0.68))
	e.SlowUntil = math.max(e.SlowUntil, now + duration)
end

function WaveManager.ApplyStun(enemyId: string, duration: number)
	local e = activeEnemies[enemyId]
	if not e or duration <= 0 then
		return
	end
	local actual = if e.IsBoss then duration * 0.45 else duration
	e.StunUntil = math.max(e.StunUntil, matchState.MatchSimTime + actual)
end

function WaveManager.ApplyPoison(enemyId: string, dps: number, duration: number, owner: Player?, addStacks: number?)
	local e = activeEnemies[enemyId]
	if not e or dps <= 0 then
		return
	end
	e.PoisonStacks = math.min(8, e.PoisonStacks + (addStacks or 1))
	e.PoisonDpsPerStack = math.max(e.PoisonDpsPerStack, dps)
	e.PoisonUntil = math.max(e.PoisonUntil, matchState.MatchSimTime + duration)
	if owner then
		e.PoisonOwnerUserId = owner.UserId
	end
end

function WaveManager.SpawnFireZone(pos: Vector3, radius: number, dps: number, duration: number, owner: Player?)
	if #activeFireZones >= 14 then
		table.remove(activeFireZones, 1)
	end
	table.insert(activeFireZones, {
		Position = Vector3.new(pos.X, 0, pos.Z),
		Radius = radius,
		Dps = dps,
		ExpiresAt = matchState.MatchSimTime + duration,
		OwnerUserId = if owner then owner.UserId else 0,
	})
	Remotes.Get().EffectBroadcast:FireAllClients("FireZone", {
		Position = Vector3.new(pos.X, 0, pos.Z),
		Radius = radius,
		Duration = duration / matchState.SpeedMult,
	})
end

local function updateEnemyHpVisual(e: ActiveEnemy)
	if e.HpGui and e.HpGui.Parent and not e.HpGui.Enabled and e.Health < e.MaxHealth then
		e.HpGui.Enabled = true
	end
	local ratio = math.clamp(e.Health / math.max(1, e.MaxHealth), 0, 1)
	if e.FillFrame and e.FillFrame.Parent then
		e.FillFrame.Size = UDim2.fromScale(ratio, 1)
		if ratio > 0.5 then
			e.FillFrame.BackgroundColor3 = Color3.fromRGB(92, 214, 98)
		elseif ratio > 0.25 then
			e.FillFrame.BackgroundColor3 = Color3.fromRGB(252, 188, 52)
		else
			e.FillFrame.BackgroundColor3 = Color3.fromRGB(238, 72, 72)
		end
	end
	if e.HpLabel and e.HpLabel.Parent then
		e.HpLabel.Text = FormatNumber.Abbreviate(math.max(1, math.floor(e.Health)))
	end
end

function WaveManager.DamageEnemy(
	enemyId: string,
	damage: number,
	killerPlayer: Player?,
	damageKind: string?,
	isReaction: boolean?
): (boolean, number)
	local e = activeEnemies[enemyId]
	if not e then
		return false, 0
	end

	local now = matchState.MatchSimTime
	local finalDmg = math.max(1, damage)

	-- Trait Blindes : laser divise par 2
	if damageKind == "Laser" and e.LaserDamageMult < 1.0 then
		finalDmg *= e.LaserDamageMult
	end

	-- Modificateurs de cartes du proprietaire
	local cardMods = PowerCardManager.GetPlayerModifiers(killerPlayer)
	if now < e.SlowUntil and cardMods.FrostBrittlePct > 0 then
		finalDmg *= (1 + cardMods.FrostBrittlePct)
	end
	if (e.IsBoss or e.EnemyId == "tank") and cardMods.BossSlayerPct > 0 then
		finalDmg *= (1 + cardMods.BossSlayerPct)
	end

	local applied = math.max(1, math.floor(finalDmg + 0.5))
	e.Health -= applied

	if killerPlayer then
		local kd = DataManager.Get(killerPlayer)
		if kd then
			kd.MatchDamage += applied
		end
		damageQuestBuffer[killerPlayer.UserId] = (damageQuestBuffer[killerPlayer.UserId] or 0) + applied
	end

	if e.Health <= 0 then
		local pos = e.Position
		local rewardGold = e.GoldReward
		local scoreVal = e.ScoreValue
		local isBoss = e.IsBoss
		local maxHp = e.MaxHealth
		local wasFrozen = now < e.SlowUntil
		local hadPoisonStacks = e.PoisonStacks
		local poisonDps = e.PoisonDpsPerStack

		activeEnemies[enemyId] = nil
		matchState.WaveRemaining = math.max(0, matchState.WaveRemaining - 1)
		if e.Model and e.Model.Parent then
			e.Model:Destroy()
		end

		-- Carte Eclat Glacial : ennemi gele qui meurt explose !
		if not isReaction and wasFrozen and cardMods.FrostShatterStacks > 0 then
			local blastDmg = math.floor(maxHp * 0.45 * cardMods.FrostShatterStacks)
			local blastRadius = 12.5
			local victims: { string } = {}
			for otherId, other in pairs(activeEnemies) do
				local dx = other.Position.X - pos.X
				local dz = other.Position.Z - pos.Z
				if (dx * dx + dz * dz) <= blastRadius * blastRadius then
					table.insert(victims, otherId)
				end
			end
			for _, vid in ipairs(victims) do
				WaveManager.DamageEnemy(vid, blastDmg, killerPlayer, "Frost", true)
			end
			Remotes.Get().EffectBroadcast:FireAllClients("FrostShatter", {
				Position = pos,
				Radius = blastRadius,
			})
		end

		-- Carte Contagion : propage le poison aux voisins
		if not isReaction and hadPoisonStacks > 0 and cardMods.PoisonSpreadStacks > 0 then
			local spreadRad = 12 + cardMods.PoisonSpreadStacks * 2
			for otherId, other in pairs(activeEnemies) do
				local dx = other.Position.X - pos.X
				local dz = other.Position.Z - pos.Z
				if (dx * dx + dz * dz) <= spreadRad * spreadRad then
					WaveManager.ApplyPoison(otherId, poisonDps, 4.5, killerPlayer, hadPoisonStacks)
				end
			end
		end

		matchState.TeamScore += scoreVal

		for _, p in ipairs(Players:GetPlayers()) do
			local d = DataManager.Get(p)
			if d then
				local perm = ProgressionManager.GetPlayerPermanentModifiers(p, matchState.IsDaily)
				local pCardMods = PowerCardManager.GetPlayerModifiers(p)
				local isKiller = (killerPlayer ~= nil and p == killerPlayer)
				local goldMult = 1 + perm.GoldKillPct + (if isKiller then pCardMods.BountyGoldPct else 0)
				d.Gold += math.floor(rewardGold * goldMult + 0.5)
				d.EnemiesDefeated += 1
				if isKiller or #Players:GetPlayers() == 1 then
					d.MatchKills += 1
					d.MatchScore += scoreVal
				else
					d.MatchScore += math.floor(scoreVal * 0.45)
				end
				QuestManager.RecordEvent(p, "EnemyKill", 1)
				if isBoss then
					QuestManager.RecordEvent(p, "BossKill", 1)
				end
				DataManager.SyncClient(p)
			end
		end

		checkRivalSurpassed()

		Remotes.Get().EffectBroadcast:FireAllClients("EnemyKilled", {
			Position = pos,
			Gold = rewardGold,
			IsBoss = isBoss,
			KillerUserId = if killerPlayer then killerPlayer.UserId else 0,
		})
		WaveManager.BroadcastMatch()
		return true, applied
	else
		updateEnemyHpVisual(e)
		return false, applied
	end
end

-- Distribue les recompenses de fin de partie (Etoiles, XP, records, classements, resume)
local function finalizeMatchRewards(isVictory: boolean, phaseAfter: string, onlyPlayer: Player?)
	-- Abandon ou depart : seules les vagues terminees comptent
	local waveReached = if phaseAfter == "Abandon" then matchState.Wave - 1 else matchState.Wave
	if waveReached < 1 then
		return
	end
	local podium = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local d = DataManager.Get(p)
		if d then
			table.insert(podium, {
				UserId = p.UserId,
				Name = if p.DisplayName ~= "" then p.DisplayName else p.Name,
				Score = math.floor(d.MatchScore),
				Damage = math.floor(d.MatchDamage),
				Kills = d.MatchKills,
			})
		end
	end
	table.sort(podium, function(a, b)
		if a.Score ~= b.Score then
			return a.Score > b.Score
		end
		return a.Damage > b.Damage
	end)

	for _, p in ipairs(if onlyPlayer then { onlyPlayer } else Players:GetPlayers()) do
		local d = DataManager.Get(p)
		if d then
			-- Un joueur arrive en cours de route est paye pour les vagues qu'il a jouees
			local share = math.clamp((waveReached - (joinWave[p.UserId] or 1) + 1) / waveReached, 0, 1)
			local perm = ProgressionManager.GetPlayerPermanentModifiers(p, matchState.IsDaily)
			local breakdown = ReplayLogic.CalculateMatchRewards(
				waveReached,
				isVictory,
				matchState.DifficultyId,
				d.Rebirths,
				perm.StarPct,
				perm.XpPct,
				matchState.IsDaily,
				matchState.IsEndless
			)
			breakdown.TotalStars = math.floor(breakdown.TotalStars * share + 0.5)
			breakdown.TotalXP = math.floor(breakdown.TotalXP * share + 0.5)

			local prevBestWave = d.BestWave
			local prevBestDaily = d.BestDailyScore
			local newRecord = false

			if not canRecord(p) then
				newRecord = false
			elseif matchState.IsDaily then
				local finalScore = math.floor(matchState.TeamScore)
				if finalScore > prevBestDaily then
					newRecord = true
				end
				LeaderboardManager.SubmitDaily(p, finalScore, true, matchState.DayId)
			elseif matchState.DifficultyId ~= "easy" then
				local encoded = ReplayLogic.EncodeEndlessRecord(waveReached, math.floor(matchState.TeamScore))
				if encoded > d.BestEndlessEncoded or waveReached > prevBestWave then
					newRecord = true
				end
				LeaderboardManager.SubmitEndless(p, waveReached, math.floor(matchState.TeamScore), true)
			end

			if isVictory and share >= 0.5 then
				d.Wins += 1
				if not matchState.IsDaily then
					if matchState.DifficultyId == "normal" then
						d.UnlockedDifficulties.hard = true
					elseif matchState.DifficultyId == "hard" then
						d.UnlockedDifficulties.nightmare = true
					end
				end
				QuestManager.RecordEvent(p, "MatchVictory", 1)
			end

			ProgressionManager.GrantStarsAndXP(p, breakdown.TotalStars, breakdown.TotalXP)

			local nextUnlock = ReplayLogic.GetNextUnlockHint(d.Stars, d.UnlockedTowers, d.LabLevels)
			d.LastEndSummary = {
				Phase = phaseAfter,
				Wave = waveReached,
				IsEndless = matchState.IsEndless,
				IsDaily = matchState.IsDaily,
				DifficultyId = matchState.DifficultyId,
				TeamScore = math.floor(matchState.TeamScore),
				PlayerScore = math.floor(d.MatchScore),
				PlayerDamage = math.floor(d.MatchDamage),
				EnemiesKilled = d.EnemiesDefeated,
				TowersBuilt = d.TowersPlaced,
				Breakdown = breakdown,
				NewRecord = newRecord,
				NextUnlock = nextUnlock,
				Podium = podium,
				CanContinueEndless = (phaseAfter == "VictoryChoice"),
			}

			DataManager.MarkDirty(p)
			DataManager.SyncClient(p)
		end
	end
end

function WaveManager.StartNextWave()
	if matchState.Phase ~= "Playing" or matchState.WaveSpawning then
		return
	end
	if not matchState.IsEndless and matchState.Wave >= GameConfig.MATCH.MaxWaves then
		return
	end

	-- Auto-selection des cartes non choisies a la fin de la pause
	if matchState.PendingCardPause then
		PowerCardManager.AutoPickRemaining()
		matchState.PendingCardPause = false
	end

	matchState.Wave += 1
	matchState.WaveSpawning = true
	matchState.Intermission = 0
	matchState.WaveStartSimTime = matchState.MatchSimTime

	local gen = matchGeneration
	local waveNum = matchState.Wave
	local waveDef = GameConfig.GetWaveDefinition(waveNum, matchState.Seed)
	matchState.CurrentTraitId = waveDef.TraitId
	matchState.NextTraitId = GameConfig.GetWaveTraitId(waveNum + 1, matchState.Seed)

	local totalCount = 0
	for _, grp in ipairs(waveDef.Groups) do
		totalCount += grp.Count
	end
	matchState.WaveTotal = totalCount
	matchState.WaveRemaining = totalCount

	-- Reinitialise les tours gratuites par vague (carte Batisseur Express)
	for _, p in ipairs(Players:GetPlayers()) do
		local d = DataManager.Get(p)
		if d then
			d.FreeTowersLeftThisWave = PowerCardManager.GetCardStacks(p, "free_first_tower")
			DataManager.SyncClient(p)
		end
	end

	if onWaveStartedCallback then
		onWaveStartedCallback(waveNum)
	end

	Remotes.Get().EffectBroadcast:FireAllClients("WaveStarted", {
		Wave = waveNum,
		HasBoss = waveDef.HasBoss == true,
		TraitId = waveDef.TraitId,
	})
	WaveManager.BroadcastMatch()

	task.spawn(function()
		task.wait(0.45)
		for _, grp in ipairs(waveDef.Groups) do
			for _ = 1, grp.Count do
				if gen ~= matchGeneration or matchState.Phase ~= "Playing" then
					return
				end
				spawnEnemy(grp.EnemyId, waveDef)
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

-- Configure et demarre une partie (Normal/Difficulte ou Defi du jour)
function WaveManager.StartConfiguredMatch(difficultyId: string?, isDaily: boolean?): boolean
	if matchState.Phase ~= "Ready" then
		return false
	end

	local daily = isDaily == true
	local diffId = if daily then "normal" else (if GameConfig.DIFFICULTY_BY_ID[difficultyId or ""] then (difficultyId :: string) else "normal")
	local today = ReplayLogic.GetDayId()

	matchState.IsDaily = daily
	matchState.DifficultyId = diffId
	matchState.DayId = today
	matchState.IsEndless = false
	matchState.Seed = if daily then ReplayLogic.GetDailySeed(today) else math.random(10000, 9999999)
	matchState.TeamScore = 0
	matchState.MatchSimTime = 0
	matchState.WaveStartSimTime = 0
	matchState.CurrentTraitId = nil
	matchState.NextTraitId = GameConfig.GetWaveTraitId(1, matchState.Seed)
	matchState.PendingCardPause = false

	local baseHp = computeMatchBaseHP()
	matchState.BaseHP = baseHp
	matchState.MaxBaseHP = baseHp
	MapBuilder.UpdateCastleHP(matchState.BaseHP, matchState.MaxBaseHP)

	-- Ajuste l'or de depart des joueurs si aucune tour n'a encore ete posee
	for _, p in ipairs(Players:GetPlayers()) do
		local d = DataManager.Get(p)
		if d then
			if d.TowersPlaced == 0 then
				d.Gold = WaveManager.ComputeStartGoldForPlayer(p, 1)
			end
			if daily then
				QuestManager.RecordEvent(p, "DailyPlayed", 1)
			end
			DataManager.SyncClient(p)
		end
	end

	table.clear(rivalTracker)
	matchState.Phase = "Playing"
	WaveManager.StartNextWave()
	return true
end

function WaveManager.BeginWaves(): boolean
	return WaveManager.StartConfiguredMatch(matchState.DifficultyId, matchState.IsDaily)
end

-- Continuer en mode infini apres la victoire vague 15 (on garde tours, or, cartes et score !)
function WaveManager.ContinueEndless(): boolean
	if matchState.Phase ~= "VictoryChoice" then
		return false
	end
	matchState.IsEndless = true
	matchState.Phase = "Playing"
	matchState.Intermission = GameConfig.MATCH.IntermissionSeconds
	matchState.NextTraitId = GameConfig.GetWaveTraitId(matchState.Wave + 1, matchState.Seed)
	for _, p in ipairs(Players:GetPlayers()) do
		local d = DataManager.Get(p)
		if d then
			d.LastEndSummary = nil
			DataManager.SyncClient(p)
		end
	end
	WaveManager.BroadcastMatch()
	return true
end

function WaveManager.SkipIntermission()
	if matchState.Phase == "Ready" then
		WaveManager.BeginWaves()
		return
	end
	if matchState.Phase == "Playing" and not matchState.WaveSpawning and matchState.WaveRemaining == 0 then
		-- Pendant un choix de cartes, on attend que tous aient choisi (ou clic "Vague suivante" auto-valide)
		WaveManager.StartNextWave()
	end
end

local function handleWaveCleared()
	local waveNum = matchState.Wave
	local waveDef = GameConfig.GetWaveDefinition(waveNum, matchState.Seed)
	local goldBonus = waveDef.BonusGold

	-- Score de vague neutre par rapport a la vitesse 2x (temps simule)
	local waveSimDur = math.max(1, matchState.MatchSimTime - matchState.WaveStartSimTime)
	local waveScore = ReplayLogic.ComputeWaveClearScore(waveNum, waveSimDur, if matchState.IsDaily then "normal" else matchState.DifficultyId)
	matchState.TeamScore += waveScore

	-- Soin du chateau (carte Macons du Bastion)
	local totalRepair = 0
	for _, p in ipairs(Players:GetPlayers()) do
		local mods = PowerCardManager.GetPlayerModifiers(p)
		if mods.CastleRepairStacks > 0 then
			totalRepair += mods.CastleRepairStacks * 6
		end
	end
	if totalRepair > 0 then
		matchState.BaseHP = math.min(matchState.MaxBaseHP, matchState.BaseHP + totalRepair)
		MapBuilder.UpdateCastleHP(matchState.BaseHP, matchState.MaxBaseHP)
	end

	-- Fermes dorees
	if onWaveClearedCallback then
		onWaveClearedCallback(waveNum, matchState.IsDaily)
	end

	-- Or de fin de vague + Interets dores + quetes
	for _, p in ipairs(Players:GetPlayers()) do
		local d = DataManager.Get(p)
		if d then
			local mods = PowerCardManager.GetPlayerModifiers(p)
			local interest = 0
			if mods.GoldInterestStacks > 0 then
				interest = math.min(180 * mods.GoldInterestStacks, math.floor(d.Gold * 0.08 * mods.GoldInterestStacks))
			end
			d.Gold += goldBonus + interest
			d.MatchScore += waveScore

			if waveNum > d.BestWave and canRecord(p) and matchState.DifficultyId ~= "easy" then
				d.BestWave = waveNum
				DataManager.MarkDirty(p)
			end
			QuestManager.RecordEvent(p, "WaveReached", waveNum, true)
			if waveDef.TraitId then
				QuestManager.RecordEvent(p, "TraitWaveCleared", 1)
			end
			DataManager.SyncClient(p)
		end
	end

	checkRivalSurpassed()

	-- Soumission periodique du classement (throttle 120s gere par LeaderboardManager)
	local now = os.clock()
	if (now - lastLiveLbSubmit) >= 120 then
		lastLiveLbSubmit = now
		for _, p in ipairs(Players:GetPlayers()) do
			if not canRecord(p) then
				continue
			elseif matchState.IsDaily then
				LeaderboardManager.SubmitDaily(p, matchState.TeamScore, false, matchState.DayId)
			elseif matchState.DifficultyId ~= "easy" then
				LeaderboardManager.SubmitEndless(p, waveNum, matchState.TeamScore, false)
			end
		end
	end

	-- Victoire a la vague 15 (si pas deja en infini) -> choix Continuer en infini / Nouvelle partie !
	if not matchState.IsEndless and waveNum >= GameConfig.MATCH.MaxWaves then
		matchState.Phase = "VictoryChoice"
		finalizeMatchRewards(true, "VictoryChoice")
		Remotes.Get().EffectBroadcast:FireAllClients("Victory", {
			Wave = waveNum,
		})
		WaveManager.BroadcastMatch()
		return
	end

	-- Prochain trait annonce AVANT pendant la pause !
	local nextTraitId = GameConfig.GetWaveTraitId(waveNum + 1, matchState.Seed)
	matchState.NextTraitId = nextTraitId

	-- Cartes de pouvoir apres vagues 2, 5, 8, 11, 14, 17, 20...
	local offeredCards = PowerCardManager.OfferCardsToAll(matchState.Seed, waveNum, matchState.IsDaily, ReplayLogic.GetDailyTeam(matchState.DayId))
	matchState.PendingCardPause = offeredCards

	Remotes.Get().EffectBroadcast:FireAllClients("WaveCleared", {
		Wave = waveNum,
		BonusGold = goldBonus,
		NextTraitId = nextTraitId,
	})

	local pauseSecs = if offeredCards
		then math.max(GameConfig.MATCH.IntermissionSeconds, GameConfig.MATCH.CardPauseMinSeconds)
		else GameConfig.MATCH.IntermissionSeconds
	matchState.Intermission = pauseSecs
	WaveManager.BroadcastMatch()
end

-- Reinitialise une partie en etat "Ready" (ouvre l'ecran d'avant-partie)
-- Un joueur qui part garde ce qu'il a gagne dans la partie en cours
function WaveManager.OnPlayerLeaving(player: Player)
	if matchState.Phase == "Playing" then
		finalizeMatchRewards(false, "Abandon", player)
	end
	joinWave[player.UserId] = nil
end

function WaveManager.ResetMatch()
	if matchState.Phase == "Playing" then
		finalizeMatchRewards(false, "Abandon")
	end
	table.clear(joinWave)
	matchGeneration += 1
	clearEnemies()
	PowerCardManager.ClearAll()
	VoteManager.Cancel()

	matchState.Phase = "Ready"
	matchState.Wave = 0
	matchState.IsEndless = false
	matchState.IsDaily = false
	matchState.DifficultyId = "normal"
	matchState.BaseHP = computeMatchBaseHP()
	matchState.MaxBaseHP = matchState.BaseHP
	matchState.SpeedMult = 1
	matchState.WaveSpawning = false
	matchState.Intermission = 0
	matchState.WaveTotal = 0
	matchState.WaveRemaining = 0
	matchState.CurrentTraitId = nil
	matchState.NextTraitId = nil
	matchState.TeamScore = 0
	matchState.MatchSimTime = 0
	matchState.WaveStartSimTime = 0
	matchState.PendingCardPause = false

	table.clear(rivalTracker)
	MapBuilder.UpdateCastleHP(matchState.BaseHP, matchState.MaxBaseHP)

	if onMatchResetCallback then
		onMatchResetCallback()
	end

	for _, p in ipairs(Players:GetPlayers()) do
		local startGold = WaveManager.ComputeStartGoldForPlayer(p, 1)
		DataManager.ResetMatchStats(p, startGold)
	end

	WaveManager.BroadcastMatch()
end

function WaveManager.Init()
	local existing = Workspace:FindFirstChild("StarBastionEnemies")
	if existing then
		existing:Destroy()
	end
	enemiesFolder = Instance.new("Folder")
	enemiesFolder.Name = "StarBastionEnemies"
	enemiesFolder.Parent = Workspace

	MapBuilder.UpdateCastleHP(matchState.BaseHP, matchState.MaxBaseHP)

	PowerCardManager.SetOnCardApplied(function(_player: Player, cardId: string)
		if cardId == "castle_repair" then
			WaveManager.HealCastle(20)
		end
	end)

	VoteManager.SetOnChanged(function()
		WaveManager.BroadcastMatch()
	end)

	local waveClearedGuard = false
	local intermissionTickAcc = 0

	RunService.Heartbeat:Connect(function(dt: number)
		if matchState.Phase ~= "Playing" then
			return
		end

		local wps = GameConfig.MAP.Waypoints
		local scaledDt = dt * matchState.SpeedMult
		matchState.MatchSimTime += scaledDt
		local now = matchState.MatchSimTime
		statusTickAcc += scaledDt
		castleLightningCooldown -= scaledDt

		-- Tick Poison, Feu (Napalm) et Regeneration toutes les 0.5s simulees
		if statusTickAcc >= 0.5 then
			local tickDt = statusTickAcc
			statusTickAcc = 0

			-- Flaques de feu actives
			for i = #activeFireZones, 1, -1 do
				local fz = activeFireZones[i]
				if now >= fz.ExpiresAt then
					table.remove(activeFireZones, i)
				else
					local owner = Players:GetPlayerByUserId(fz.OwnerUserId)
					local victims: { string } = {}
					for eid, e in pairs(activeEnemies) do
						local dx = e.Position.X - fz.Position.X
						local dz = e.Position.Z - fz.Position.Z
						if (dx * dx + dz * dz) <= fz.Radius * fz.Radius then
							table.insert(victims, eid)
						end
					end
					for _, vid in ipairs(victims) do
						WaveManager.DamageEnemy(vid, fz.Dps * tickDt, owner, "Fire", true)
					end
				end
			end

			-- Poison & Regen sur ennemis vivants
			local enemyIds: { string } = {}
			for eid in pairs(activeEnemies) do
				table.insert(enemyIds, eid)
			end
			for _, eid in ipairs(enemyIds) do
				local e = activeEnemies[eid]
				if not e then
					continue
				end
				if e.RegenPctPerSec > 0 and e.Health < e.MaxHealth then
					e.Health = math.min(e.MaxHealth, e.Health + e.MaxHealth * e.RegenPctPerSec * tickDt)
					updateEnemyHpVisual(e)
				end
				if e.PoisonStacks > 0 then
					if now >= e.PoisonUntil then
						e.PoisonStacks = 0
						e.PoisonDpsPerStack = 0
					else
						local owner = Players:GetPlayerByUserId(e.PoisonOwnerUserId)
						WaveManager.DamageEnemy(eid, e.PoisonStacks * e.PoisonDpsPerStack * tickDt, owner, "Poison", true)
					end
				end
			end

			-- Flush buffer quete degats sans spammer SyncClient
			for uid, dmgAmt in pairs(damageQuestBuffer) do
				if dmgAmt >= 250 then
					damageQuestBuffer[uid] = 0
					local p = Players:GetPlayerByUserId(uid)
					if p then
						QuestManager.RecordEvent(p, "DamageDealt", dmgAmt)
					end
				end
			end
		end

		-- Carte Chateau Foudroyant : le chateau tire des eclairs sur les ennemis proches !
		if castleLightningCooldown <= 0 then
			local totalStacks = 0
			local bestOwner: Player? = nil
			for _, p in ipairs(Players:GetPlayers()) do
				local st = PowerCardManager.GetCardStacks(p, "castle_lightning")
				if st > 0 then
					totalStacks += st
					bestOwner = bestOwner or p
				end
			end
			if totalStacks > 0 then
				local castlePos = GameConfig.MAP.CastlePosition
				local closest: ActiveEnemy? = nil
				local bestDist = 48
				for _, e in pairs(activeEnemies) do
					local dx = e.Position.X - castlePos.X
					local dz = e.Position.Z - castlePos.Z
					local d = math.sqrt(dx * dx + dz * dz)
					if d <= bestDist then
						bestDist = d
						closest = e
					end
				end
				if closest then
					castleLightningCooldown = 1.35
					local dmg = math.floor((95 + matchState.Wave * 14) * totalStacks)
					local targetPos = closest.Position
					WaveManager.DamageEnemy(closest.Id, dmg, bestOwner, "Tesla", true)
					Remotes.Get().EffectBroadcast:FireAllClients("CastleLightning", {
						From = castlePos + Vector3.new(0, 18, 0),
						To = targetPos,
						Damage = dmg,
					})
				end
			end
		end

		local aliveCount = 0
		for id, e in pairs(activeEnemies) do
			aliveCount += 1
			local isStunned = now < e.StunUntil
			local slowMult = if isStunned then 0 elseif now < e.SlowUntil then (1 - e.SlowFactor) else 1.0
			local step = e.Speed * slowMult * scaledDt

			local targetWP = wps[e.WaypointIndex]
			if not targetWP then
				activeEnemies[id] = nil
				matchState.WaveRemaining = math.max(0, matchState.WaveRemaining - 1)
				if e.Model and e.Model.Parent then
					e.Model:Destroy()
				end

				matchState.BaseHP = math.max(0, matchState.BaseHP - e.CoreDamage)
				MapBuilder.UpdateCastleHP(matchState.BaseHP, matchState.MaxBaseHP)
				Remotes.Get().EffectBroadcast:FireAllClients("CastleDamaged", {
					Damage = e.CoreDamage,
					BaseHP = matchState.BaseHP,
					Position = GameConfig.MAP.CastlePosition,
				})
				WaveManager.BroadcastMatch()

				if matchState.BaseHP <= 0 then
					matchState.Phase = "Defeat"
					clearEnemies()
					finalizeMatchRewards(false, "Defeat")
					Remotes.Get().EffectBroadcast:FireAllClients("Defeat", {
						Wave = matchState.Wave,
					})
					WaveManager.BroadcastMatch()
					return
				end
				continue
			end

			local delta = targetWP - e.Position
			local dist = delta.Magnitude
			local faceTarget = targetWP
			if step > 0 then
				if dist <= step then
					e.Position = targetWP
					e.DistanceTraveled += dist
					e.WaypointIndex += 1
					if wps[e.WaypointIndex] then
						faceTarget = wps[e.WaypointIndex]
					end
				else
					local dir = delta / dist
					e.Position = e.Position + dir * step
					e.DistanceTraveled += step
				end
			end

			if e.Model and e.Model.Parent then
				local t = now * slowMult
				local bobY = 0
				local roll = 0
				local pitch = 0
				if e.WalkStyle == "Hop" then
					local cycle = math.sin(t * 7.2 + e.WalkPhase)
					bobY = math.abs(cycle) * 0.72
					pitch = cycle * 0.10
				elseif e.WalkStyle == "Run" then
					local cycle = math.sin(t * 11.5 + e.WalkPhase)
					bobY = math.abs(cycle) * 0.42
					roll = cycle * 0.15
				else
					local cycle = math.sin(t * 4.6 + e.WalkPhase)
					bobY = math.abs(cycle) * 0.28
					roll = cycle * 0.08
				end

				local flatTarget = Vector3.new(faceTarget.X, e.Position.Y, faceTarget.Z)
				if (flatTarget - e.Position).Magnitude > 0.05 then
					local lookCF = CFrame.lookAt(e.Position, flatTarget)
					e.Model:PivotTo(lookCF * CFrame.new(0, bobY, 0) * CFrame.Angles(pitch, 0, roll))
				end
			end
		end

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
			intermissionTickAcc += dt
			if matchState.Intermission <= 0 then
				matchState.Intermission = 0
				intermissionTickAcc = 0
				WaveManager.StartNextWave()
			elseif intermissionTickAcc >= 1.0 then
				intermissionTickAcc = 0
				WaveManager.BroadcastMatch()
			end
		end
	end)
end

return WaveManager
