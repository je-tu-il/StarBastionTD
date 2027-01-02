--!strict
-- StarterPlayerScripts/EffectsController.luau
-- Effets visuels et sonores reactifs (< 0.1s) pour StarBastionTD.
-- Utilise exactement les noms de sons de tmp/liste_StarBastionTD.json :
-- Laser, Frost, Mortar, Tesla, Place, Upgrade, Wave, Victory, Defeat, EnemyDie, Coin, Click, Error, Musique.
-- Si une entree manque ou est vide dans Config/Sounds.luau, aucun son n'est joue.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ConfigFolder = ReplicatedStorage:WaitForChild("Config")
local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")

local Sounds = require(ConfigFolder:WaitForChild("Sounds"))
local FormatNumber = require(ModulesFolder:WaitForChild("FormatNumber"))

local EffectsController = {}

local shakeMagnitude = 0

function EffectsController.PlaySound(soundName: string, pitchOffset: number?)
	local def = Sounds[soundName]
	if not def or typeof(def.Id) ~= "string" or def.Id == "" then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = def.Id
	s.Volume = def.Volume or 0.5
	s.PlaybackSpeed = math.clamp((def.Pitch or 1) + (pitchOffset or 0), 0.5, 2.0)
	s.Parent = SoundService
	s:Play()
	s.Ended:Connect(function()
		s:Destroy()
	end)
	task.delay(4, function()
		if s.Parent then
			s:Destroy()
		end
	end)
end

function EffectsController.AddShake(amount: number)
	shakeMagnitude = math.min(0.8, math.max(shakeMagnitude, amount))
end

local function spawnBurst(worldPos: Vector3, color: Color3, count: number)
	local holder = Instance.new("Part")
	holder.Name = "TDBurst"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CastShadow = false
	holder.Transparency = 1
	holder.Size = Vector3.new(0.5, 0.5, 0.5)
	holder.Position = worldPos + Vector3.new(0, 1.8, 0)
	holder.Parent = Workspace

	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	emitter.LightEmission = 0.25
	emitter.Lifetime = NumberRange.new(0.28, 0.58)
	emitter.Speed = NumberRange.new(8, 17)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Acceleration = Vector3.new(0, -30, 0)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Rate = 0
	emitter.Parent = holder
	emitter:Emit(count)

	task.delay(0.75, function()
		if holder.Parent then
			holder:Destroy()
		end
	end)
end

local function spawnFlash(pos: Vector3, color: Color3, startSize: number, endSize: number, duration: number)
	local orb = Instance.new("Part")
	orb.Name = "TDImpactFlash"
	orb.Shape = Enum.PartType.Ball
	orb.Anchored = true
	orb.CanCollide = false
	orb.CastShadow = false
	orb.Material = Enum.Material.Neon
	orb.Color = color
	orb.Transparency = 0.15
	orb.Size = Vector3.new(startSize, startSize, startSize)
	orb.Position = pos
	orb.Parent = Workspace

	TweenService:Create(
		orb,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(endSize, endSize, endSize), Transparency = 1 }
	):Play()
	task.delay(duration + 0.04, function()
		if orb.Parent then
			orb:Destroy()
		end
	end)
end

local function spawnBeam(fromPos: Vector3, toPos: Vector3, color: Color3, thickness: number, duration: number)
	local dist = (toPos - fromPos).Magnitude
	if dist < 0.2 then
		return
	end
	local beam = Instance.new("Part")
	beam.Name = "TDBeam"
	beam.Anchored = true
	beam.CanCollide = false
	beam.CastShadow = false
	beam.Material = Enum.Material.Neon
	beam.Color = color
	beam.Size = Vector3.new(thickness, thickness, dist)
	beam.CFrame = CFrame.lookAt((fromPos + toPos) * 0.5, toPos)
	beam.Parent = Workspace

	TweenService:Create(
		beam,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Transparency = 1, Size = Vector3.new(0.06, 0.06, dist) }
	):Play()
	task.delay(duration + 0.04, function()
		if beam.Parent then
			beam:Destroy()
		end
	end)
end

-- Eclair brise multi-segments bien lisible en plongee pour la Bobine Tesla
local function spawnLightningBolt(fromPos: Vector3, toPos: Vector3, coreColor: Color3, haloColor: Color3, duration: number)
	local segments = 4
	local prev = fromPos
	for i = 1, segments do
		local t = i / segments
		local nextPt = fromPos:Lerp(toPos, t)
		if i < segments then
			nextPt += Vector3.new((math.random() - 0.5) * 3.0, (math.random() - 0.5) * 1.6, (math.random() - 0.5) * 3.0)
		end
		spawnBeam(prev, nextPt, haloColor, 0.64, duration)
		spawnBeam(prev, nextPt, coreColor, 0.34, duration * 0.85)
		prev = nextPt
	end
end

local function spawnGroundRing(pos: Vector3, color: Color3, radius: number, duration: number)
	local ring = Instance.new("Part")
	ring.Name = "TDAoERing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CastShadow = false
	ring.Material = Enum.Material.SmoothPlastic
	ring.Color = color
	ring.Transparency = 0.28
	ring.Size = Vector3.new(0.24, 3, 3)
	ring.CFrame = CFrame.new(pos.X, 0.36, pos.Z) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = Workspace

	local targetD = math.max(5, radius * 1.9)
	TweenService:Create(
		ring,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(0.18, targetD, targetD), Transparency = 1 }
	):Play()
	task.delay(duration + 0.05, function()
		if ring.Parent then
			ring:Destroy()
		end
	end)
end

-- Projectile de givre rapide et brillant
local function spawnFrostProjectile(fromPos: Vector3, toPos: Vector3, splashRadius: number)
	task.spawn(function()
		local bolt = Instance.new("Part")
		bolt.Name = "FrostBolt"
		bolt.Shape = Enum.PartType.Ball
		bolt.Material = Enum.Material.Neon
		bolt.Color = Color3.fromRGB(164, 232, 255)
		bolt.Size = Vector3.new(1.5, 1.5, 1.5)
		bolt.Anchored = true
		bolt.CanCollide = false
		bolt.CastShadow = false
		bolt.Position = fromPos
		bolt.Parent = Workspace

		local targetPos = toPos + Vector3.new(0, 1.6, 0)
		local duration = 0.17
		local elapsed = 0
		while elapsed < duration and bolt.Parent do
			local dt = RunService.RenderStepped:Wait()
			elapsed += dt
			local t = math.clamp(elapsed / duration, 0, 1)
			bolt.Position = fromPos:Lerp(targetPos, t)
		end

		if bolt.Parent then
			bolt:Destroy()
		end
		spawnFlash(targetPos, Color3.fromRGB(196, 242, 255), 1.4, 3.6, 0.22)
		spawnGroundRing(toPos, Color3.fromRGB(132, 218, 255), splashRadius, 0.44)
		spawnBurst(toPos, Color3.fromRGB(196, 242, 255), 12)
	end)
end

-- Obus courbe bien visible pour le Mortier
local function spawnMortarShell(fromPos: Vector3, toPos: Vector3, color: Color3, splashRadius: number)
	task.spawn(function()
		local shell = Instance.new("Part")
		shell.Name = "MortarShell"
		shell.Shape = Enum.PartType.Ball
		shell.Material = Enum.Material.Neon
		shell.Color = Color3.fromRGB(255, 168, 52)
		shell.Size = Vector3.new(1.9, 1.9, 1.9)
		shell.Anchored = true
		shell.CanCollide = false
		shell.CastShadow = false
		shell.Position = fromPos
		shell.Parent = Workspace

		local mid = (fromPos + toPos) * 0.5 + Vector3.new(0, 15, 0)
		local duration = 0.30
		local elapsed = 0
		while elapsed < duration and shell.Parent do
			local dt = RunService.RenderStepped:Wait()
			elapsed += dt
			local t = math.clamp(elapsed / duration, 0, 1)
			local p1 = fromPos:Lerp(mid, t)
			local p2 = mid:Lerp(toPos + Vector3.new(0, 1.2, 0), t)
			shell.Position = p1:Lerp(p2, t)
		end

		if shell.Parent then
			shell:Destroy()
		end
		spawnFlash(toPos + Vector3.new(0, 1.6, 0), Color3.fromRGB(255, 186, 68), 2.2, 5.2, 0.24)
		spawnGroundRing(toPos, color, splashRadius, 0.42)
		spawnBurst(toPos, color, 16)
	end)
end

-- Nombre flottant FredokaOne avec contour sombre (lisible depuis la camera strategique)
function EffectsController.SpawnFloatingText(worldPos: Vector3, text: string, color: Color3, isBig: boolean?)
	local anchor = Instance.new("Part")
	anchor.Name = "FloatingTextAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CastShadow = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Position = worldPos + Vector3.new((math.random() - 0.5) * 1.8, 3.6, (math.random() - 0.5) * 1.8)
	anchor.Parent = Workspace

	local gui = Instance.new("BillboardGui")
	gui.Size = if isBig then UDim2.new(0, 130, 0, 36) else UDim2.new(0, 82, 0, 26)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 260
	gui.Parent = anchor

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(0.55, 0.55)
	lbl.AnchorPoint = Vector2.new(0.5, 0.5)
	lbl.Position = UDim2.fromScale(0.5, 0.5)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.Text = text
	lbl.TextColor3 = color
	lbl.TextStrokeColor3 = Color3.fromRGB(28, 34, 48)
	lbl.TextStrokeTransparency = 0.1
	lbl.TextScaled = true
	lbl.Parent = gui

	TweenService:Create(
		lbl,
		TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Size = UDim2.fromScale(1, 1) }
	):Play()
	TweenService:Create(
		anchor,
		TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = anchor.Position + Vector3.new(0, 3.6, 0) }
	):Play()

	task.delay(0.42, function()
		if lbl.Parent then
			TweenService:Create(lbl, TweenInfo.new(0.32), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
	task.delay(0.80, function()
		if anchor.Parent then
			anchor:Destroy()
		end
	end)
end

-- Animation pop-in a la pose d'une tour
local function animateTowerPop(uid: string)
	local folder = Workspace:FindFirstChild("StarBastionTowers")
	if not folder then
		return
	end
	local model = folder:FindFirstChild(uid)
	if not model or not model:IsA("Model") then
		return
	end
	task.spawn(function()
		local baseScale = model:GetScale()
		local steps = { 0.45, 0.85, 1.08, 1.0 }
		for _, s in ipairs(steps) do
			if not model.Parent then
				return
			end
			pcall(function()
				model:ScaleTo(baseScale * s)
			end)
			task.wait(0.035)
		end
	end)
end

function EffectsController.HandleBroadcast(eventType: string, payload: any)
	if eventType == "TowerAttack" and typeof(payload) == "table" then
		local kind: string = payload.Kind or "Laser"
		local soundName: string = payload.SoundName or kind
		local fromPos: Vector3 = payload.From
		local targets: { Vector3 } = payload.Targets or {}
		local hitPositions: { Vector3 } = payload.HitPositions or targets
		local color: Color3 = payload.Color or Color3.fromRGB(56, 168, 248)
		local damage: number = if typeof(payload.Damage) == "number" then math.floor(payload.Damage) else 0

		EffectsController.PlaySound(soundName, (math.random() - 0.5) * 0.14)

		if kind == "Laser" then
			spawnFlash(fromPos, Color3.fromRGB(190, 238, 255), 0.7, 1.5, 0.14)
			for _, tPos in ipairs(targets) do
				local hitPt = tPos + Vector3.new(0, 1.8, 0)
				spawnBeam(fromPos, hitPt, color, 0.58, 0.24)
				spawnBeam(fromPos, hitPt, Color3.fromRGB(240, 250, 255), 0.24, 0.20)
				spawnFlash(hitPt, color, 1.0, 2.2, 0.18)
				spawnBurst(tPos, color, 6)
			end
		elseif kind == "Frost" then
			spawnFlash(fromPos, Color3.fromRGB(196, 242, 255), 0.9, 1.9, 0.18)
			for _, tPos in ipairs(targets) do
				spawnFrostProjectile(fromPos, tPos, payload.SplashRadius or 12)
			end
		elseif kind == "Mortar" then
			EffectsController.AddShake(0.14)
			spawnFlash(fromPos, Color3.fromRGB(255, 206, 92), 1.2, 2.4, 0.18)
			for _, tPos in ipairs(targets) do
				spawnMortarShell(fromPos, tPos, color, payload.SplashRadius or 13)
			end
		elseif kind == "Sniper" then
			spawnFlash(fromPos, Color3.fromRGB(255, 224, 96), 0.9, 2.0, 0.14)
			for _, tPos in ipairs(targets) do
				local hitPt = tPos + Vector3.new(0, 2.0, 0)
				spawnBeam(fromPos, hitPt, Color3.fromRGB(255, 212, 72), 0.42, 0.28)
				spawnBeam(fromPos, hitPt, Color3.new(1, 1, 1), 0.16, 0.22)
				spawnFlash(hitPt, Color3.fromRGB(255, 198, 64), 1.2, 2.8, 0.20)
				spawnBurst(tPos, Color3.fromRGB(255, 214, 72), 9)
			end
		elseif kind == "Poison" then
			spawnFlash(fromPos, Color3.fromRGB(134, 242, 92), 0.8, 1.8, 0.16)
			for _, tPos in ipairs(targets) do
				local hitPt = tPos + Vector3.new(0, 1.6, 0)
				spawnBeam(fromPos, hitPt, Color3.fromRGB(112, 224, 72), 0.44, 0.20)
				spawnGroundRing(tPos, Color3.fromRGB(112, 224, 72), payload.SplashRadius or 10, 0.45)
				spawnBurst(tPos, Color3.fromRGB(142, 246, 98), 10)
			end
		elseif kind == "Tesla" then
			spawnFlash(fromPos, Color3.fromRGB(255, 236, 112), 1.0, 2.2, 0.18)
			local prev = fromPos
			for _, tPos in ipairs(targets) do
				local pt = tPos + Vector3.new(0, 2.0, 0)
				spawnLightningBolt(prev, pt, Color3.fromRGB(255, 242, 128), Color3.fromRGB(186, 108, 255), 0.24)
				spawnFlash(pt, Color3.fromRGB(255, 234, 96), 1.0, 2.2, 0.18)
				spawnBurst(tPos, Color3.fromRGB(255, 224, 72), 8)
				prev = pt
			end
		end

		-- Nombres de degats flottants visibles au-dessus des ennemis touches
		if damage > 0 then
			local isCrit = payload.IsCrit == true
			local dmgColor = if isCrit
				then Color3.fromRGB(255, 92, 92)
				elseif kind == "Frost" then Color3.fromRGB(168, 236, 255)
				elseif kind == "Mortar" then Color3.fromRGB(255, 178, 72)
				elseif kind == "Poison" then Color3.fromRGB(148, 246, 108)
				elseif kind == "Sniper" then Color3.fromRGB(255, 224, 96)
				elseif kind == "Tesla" then Color3.fromRGB(255, 234, 96)
				else Color3.new(1, 1, 1)
			local dmgTxt = if isCrit then ("-" .. tostring(damage) .. " !") else ("-" .. tostring(damage))
			local dmgDelay = if kind == "Mortar" then 0.28 elseif kind == "Frost" then 0.15 else 0
			local maxPopups = math.min(#hitPositions, 6)
			for i = 1, maxPopups do
				local hpPos = hitPositions[i]
				if dmgDelay > 0 then
					task.delay(dmgDelay, function()
						EffectsController.SpawnFloatingText(hpPos, dmgTxt, dmgColor, isCrit)
					end)
				else
					EffectsController.SpawnFloatingText(hpPos, dmgTxt, dmgColor, isCrit)
				end
			end
		end

	elseif eventType == "TowerPlaced" and typeof(payload) == "table" then
		EffectsController.PlaySound("Place", 0)
		if typeof(payload.Position) == "Vector3" then
			spawnBurst(payload.Position, payload.Color or Color3.fromRGB(102, 224, 108), 12)
		end
		if typeof(payload.Uid) == "string" then
			animateTowerPop(payload.Uid)
		end

	elseif eventType == "TowerUpgraded" and typeof(payload) == "table" then
		EffectsController.PlaySound("Upgrade", 0)
		if typeof(payload.Position) == "Vector3" then
			spawnBurst(payload.Position, Color3.fromRGB(255, 214, 64), 18)
			EffectsController.SpawnFloatingText(
				payload.Position,
				"Niv. " .. tostring(payload.Level or 2),
				Color3.fromRGB(255, 224, 84),
				true
			)
		end

	elseif eventType == "TowerSold" and typeof(payload) == "table" then
		EffectsController.PlaySound("Coin", -0.05)
		if typeof(payload.Position) == "Vector3" then
			EffectsController.SpawnFloatingText(
				payload.Position,
				"+" .. FormatNumber.Abbreviate(payload.Gold or 0),
				Color3.fromRGB(255, 218, 68),
				true
			)
		end

	elseif eventType == "EnemyKilled" and typeof(payload) == "table" then
		EffectsController.PlaySound("EnemyDie", (math.random() - 0.5) * 0.16)
		EffectsController.PlaySound("Coin", 0.08)
		if typeof(payload.Position) == "Vector3" then
			local isBoss = payload.IsBoss == true
			spawnBurst(
				payload.Position,
				if isBoss then Color3.fromRGB(186, 98, 255) else Color3.fromRGB(255, 214, 68),
				if isBoss then 26 else 10
			)
			EffectsController.SpawnFloatingText(
				payload.Position,
				"+" .. FormatNumber.Abbreviate(payload.Gold or 0),
				Color3.fromRGB(255, 218, 68),
				isBoss
			)
			if isBoss then
				EffectsController.AddShake(0.45)
			end
		end

	elseif eventType == "CastleDamaged" and typeof(payload) == "table" then
		EffectsController.PlaySound("Error", -0.1)
		EffectsController.AddShake(0.28)
		if typeof(payload.Position) == "Vector3" then
			EffectsController.SpawnFloatingText(
				payload.Position + Vector3.new(0, 6, 0),
				"-" .. tostring(payload.Damage or 0) .. " PV",
				Color3.fromRGB(252, 92, 92),
				true
			)
		end

	elseif eventType == "WaveStarted" then
		EffectsController.PlaySound("Wave", 0)

	elseif eventType == "BossSpawned" then
		EffectsController.PlaySound("Wave", -0.18)
		EffectsController.AddShake(0.35)

	elseif eventType == "FireZone" and typeof(payload) == "table" then
		if typeof(payload.Position) == "Vector3" then
			local radius = payload.Radius or 8
			local dur = payload.Duration or 4
			local pool = Instance.new("Part")
			pool.Name = "NapalmPool"
			pool.Shape = Enum.PartType.Cylinder
			pool.Material = Enum.Material.SmoothPlastic
			pool.Color = Color3.fromRGB(246, 108, 36)
			pool.Transparency = 0.35
			pool.Anchored = true
			pool.CanCollide = false
			pool.CastShadow = false
			pool.Size = Vector3.new(0.18, radius * 1.85, radius * 1.85)
			pool.CFrame = CFrame.new(payload.Position.X, 0.32, payload.Position.Z) * CFrame.Angles(0, 0, math.rad(90))
			pool.Parent = Workspace
			task.delay(dur, function()
				if pool.Parent then
					TweenService:Create(pool, TweenInfo.new(0.35), { Transparency = 1 }):Play()
					task.delay(0.38, function()
						if pool.Parent then
							pool:Destroy()
						end
					end)
				end
			end)
		end

	elseif eventType == "FrostShatter" and typeof(payload) == "table" then
		EffectsController.PlaySound("Frost", 0.18)
		if typeof(payload.Position) == "Vector3" then
			spawnGroundRing(payload.Position, Color3.fromRGB(168, 236, 255), payload.Radius or 12, 0.42)
			spawnBurst(payload.Position, Color3.fromRGB(210, 246, 255), 18)
		end

	elseif eventType == "CastleLightning" and typeof(payload) == "table" then
		EffectsController.PlaySound("Tesla", -0.1)
		if typeof(payload.From) == "Vector3" and typeof(payload.To) == "Vector3" then
			spawnLightningBolt(payload.From, payload.To + Vector3.new(0, 2, 0), Color3.fromRGB(255, 246, 148), Color3.fromRGB(92, 186, 255), 0.28)
			spawnFlash(payload.To + Vector3.new(0, 2, 0), Color3.fromRGB(255, 234, 96), 1.4, 3.0, 0.20)
			if typeof(payload.Damage) == "number" then
				EffectsController.SpawnFloatingText(payload.To, "-" .. tostring(math.floor(payload.Damage)), Color3.fromRGB(255, 234, 96), false)
			end
		end

	elseif eventType == "FarmIncome" and typeof(payload) == "table" and typeof(payload.Pops) == "table" then
		EffectsController.PlaySound("Coin", 0.05)
		for _, pop in ipairs(payload.Pops) do
			if typeof(pop.Position) == "Vector3" then
				EffectsController.SpawnFloatingText(
					pop.Position + Vector3.new(0, 3, 0),
					"+" .. FormatNumber.Abbreviate(pop.Gold or 0),
					Color3.fromRGB(255, 218, 68),
					true
				)
			end
		end

	elseif eventType == "RivalPassed" then
		EffectsController.PlaySound("Upgrade", 0.14)

	elseif eventType == "CardPicked" then
		EffectsController.PlaySound("Upgrade", 0.08)

	elseif eventType == "Victory" then
		EffectsController.PlaySound("Victory", 0)
		EffectsController.AddShake(0.30)

	elseif eventType == "Defeat" then
		EffectsController.PlaySound("Defeat", 0)
		EffectsController.AddShake(0.40)
	end
end

function EffectsController.Init()
	-- Lance la musique de fond en boucle si un ID valide est renseigne dans Config/Sounds.luau
	local musicDef = Sounds.Musique
	if musicDef and typeof(musicDef.Id) == "string" and musicDef.Id ~= "" then
		local existing = SoundService:FindFirstChild("BackgroundMusic")
		if existing then
			existing:Destroy()
		end
		local music = Instance.new("Sound")
		music.Name = "BackgroundMusic"
		music.SoundId = musicDef.Id
		music.Volume = math.min(0.35, musicDef.Volume or 0.25)
		music.PlaybackSpeed = musicDef.Pitch or 1
		music.Looped = true
		music.Parent = SoundService
		music:Play()
	end

	RunService.RenderStepped:Connect(function(dt: number)
		if shakeMagnitude > 0.005 then
			local cam = Workspace.CurrentCamera
			if cam then
				local rx = (math.random() - 0.5) * shakeMagnitude * 0.55
				local ry = (math.random() - 0.5) * shakeMagnitude * 0.55
				cam.CFrame = cam.CFrame * CFrame.new(rx, ry, 0)
			end
			shakeMagnitude = math.max(0, shakeMagnitude - dt * 2.8)
		end
	end)
end

return EffectsController
