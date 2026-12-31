--!strict
-- StarterPlayerScripts/EffectsController.luau
-- Effets visuels & sonores TD : lasers, ondes de givre, explosions mortier, éclairs Tesla,
-- rayons Railgun, Frappe Orbitale céleste, nombres flottants, camera shake et Mute.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Sounds = require(ReplicatedStorage.Config.Sounds)
local FormatNumber = require(ReplicatedStorage.Modules.FormatNumber)

local EffectsController = {}

local isMuted = false
local shakeMagnitude = 0

function EffectsController.SetMuted(muted: boolean)
	isMuted = muted
end

function EffectsController.IsMuted(): boolean
	return isMuted
end

function EffectsController.PlaySound(soundName: string, pitchOffset: number?)
	if isMuted then
		return
	end
	local def = Sounds[soundName]
	if not def or def.Id == "" then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = def.Id
	s.Volume = def.Volume
	s.PlaybackSpeed = math.clamp(def.Pitch + (pitchOffset or 0), 0.5, 2.2)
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
	shakeMagnitude = math.min(1.2, math.max(shakeMagnitude, amount))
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
	beam.Material = Enum.Material.Neon
	beam.Color = color
	beam.Size = Vector3.new(thickness, thickness, dist)
	beam.CFrame = CFrame.lookAt((fromPos + toPos) * 0.5, toPos)
	beam.Parent = Workspace

	TweenService:Create(
		beam,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Transparency = 1, Size = Vector3.new(0.05, 0.05, dist) }
	):Play()
	task.delay(duration + 0.04, function()
		if beam.Parent then
			beam:Destroy()
		end
	end)
end

local function spawnExplosionSphere(pos: Vector3, color: Color3, radius: number, duration: number)
	local sphere = Instance.new("Part")
	sphere.Name = "TDExplosion"
	sphere.Shape = Enum.PartType.Ball
	sphere.Anchored = true
	sphere.CanCollide = false
	sphere.Material = Enum.Material.Neon
	sphere.Color = color
	sphere.Transparency = 0.25
	sphere.Size = Vector3.new(1, 1, 1)
	sphere.Position = pos + Vector3.new(0, 1.5, 0)
	sphere.Parent = Workspace

	local targetD = math.max(4, radius * 1.8)
	TweenService:Create(
		sphere,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(targetD, targetD, targetD), Transparency = 1 }
	):Play()
	task.delay(duration + 0.05, function()
		if sphere.Parent then
			sphere:Destroy()
		end
	end)
end

function EffectsController.SpawnFloatingText(worldPos: Vector3, text: string, color: Color3)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Position = worldPos + Vector3.new(0, 3.8, 0)
	anchor.Parent = Workspace

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.new(0, 120, 0, 34)
	gui.AlwaysOnTop = true
	gui.Parent = anchor

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.Text = text
	lbl.TextColor3 = color
	lbl.TextStrokeTransparency = 0.2
	lbl.TextScaled = true
	lbl.Parent = gui

	TweenService:Create(anchor, TweenInfo.new(0.75), { Position = anchor.Position + Vector3.new(0, 3.8, 0) }):Play()
	TweenService:Create(lbl, TweenInfo.new(0.75), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(0.8, function()
		if anchor.Parent then
			anchor:Destroy()
		end
	end)
end

function EffectsController.HandleBroadcast(eventType: string, payload: any)
	if eventType == "TowerAttack" and typeof(payload) == "table" then
		local kind: string = payload.Kind or "Laser"
		local fromPos: Vector3 = payload.From
		local targets: { Vector3 } = payload.Targets or {}
		local color: Color3 = payload.Color or Color3.fromRGB(34, 211, 238)

		if kind == "Laser" then
			EffectsController.PlaySound("LaserShot", (math.random() - 0.5) * 0.15)
			for _, tPos in ipairs(targets) do
				spawnBeam(fromPos, tPos + Vector3.new(0, 2, 0), color, 0.32, 0.16)
			end
		elseif kind == "Railgun" then
			EffectsController.PlaySound("RailgunBlast", 0)
			EffectsController.AddShake(0.22)
			for _, tPos in ipairs(targets) do
				spawnBeam(fromPos, tPos + Vector3.new(0, 2.2, 0), color, 0.95, 0.32)
				spawnExplosionSphere(tPos, color, 4, 0.28)
			end
		elseif kind == "Mortar" then
			EffectsController.PlaySound("MortarBoom", (math.random() - 0.5) * 0.1)
			EffectsController.AddShake(0.18)
			for _, tPos in ipairs(targets) do
				spawnBeam(fromPos, tPos + Vector3.new(0, 1.5, 0), Color3.fromRGB(250, 204, 21), 0.45, 0.22)
				spawnExplosionSphere(tPos, color, payload.SplashRadius or 10, 0.38)
			end
		elseif kind == "Frost" then
			EffectsController.PlaySound("FrostCast", 0)
			for _, tPos in ipairs(targets) do
				spawnBeam(fromPos, tPos + Vector3.new(0, 1.5, 0), color, 0.4, 0.22)
				spawnExplosionSphere(tPos, color, payload.SplashRadius or 10, 0.42)
			end
		elseif kind == "Tesla" then
			EffectsController.PlaySound("TeslaZap", (math.random() - 0.5) * 0.15)
			local prev = fromPos
			for _, tPos in ipairs(targets) do
				local pt = tPos + Vector3.new(0, 2.2, 0)
				spawnBeam(prev, pt, color, 0.35, 0.20)
				prev = pt
			end
		end

	elseif eventType == "EnemyKilled" and typeof(payload) == "table" then
		if typeof(payload.Position) == "Vector3" then
			spawnExplosionSphere(payload.Position, if payload.IsBoss then Color3.fromRGB(244, 63, 94) else Color3.fromRGB(250, 204, 21), if payload.IsBoss then 12 else 3.2, 0.35)
			EffectsController.SpawnFloatingText(
				payload.Position,
				"+" .. FormatNumber.Abbreviate(payload.Gold or 0) .. " 💰",
				Color3.fromRGB(250, 204, 21)
			)
			if payload.IsBoss then
				EffectsController.AddShake(0.65)
			end
		end

	elseif eventType == "FarmIncome" and typeof(payload) == "table" then
		if typeof(payload.Position) == "Vector3" then
			EffectsController.SpawnFloatingText(
				payload.Position,
				"+" .. FormatNumber.Abbreviate(payload.Gold or 0) .. " ☀️",
				Color3.fromRGB(250, 204, 21)
			)
		end

	elseif eventType == "OrbitalStrike" and typeof(payload) == "table" then
		EffectsController.PlaySound("OrbitalStrike", 0)
		EffectsController.AddShake(0.85)
		local targets: { Vector3 } = payload.Targets or {}
		for i = 1, math.min(12, #targets) do
			local pt = targets[i]
			spawnBeam(pt + Vector3.new(0, 95, 0), pt, Color3.fromRGB(56, 189, 248), 2.4, 0.55)
			spawnExplosionSphere(pt, Color3.fromRGB(56, 189, 248), 8, 0.5)
		end

	elseif eventType == "WaveStarted" then
		EffectsController.PlaySound("WaveStart", 0)

	elseif eventType == "BossSpawned" then
		EffectsController.PlaySound("OrbitalStrike", 0.25)
		EffectsController.AddShake(0.5)

	elseif eventType == "Victory" then
		EffectsController.PlaySound("Victory", 0)
		EffectsController.AddShake(0.45)
	end
end

function EffectsController.Init()
	RunService.RenderStepped:Connect(function(dt: number)
		if shakeMagnitude > 0.005 then
			local cam = Workspace.CurrentCamera
			if cam then
				local rx = (math.random() - 0.5) * shakeMagnitude * 0.65
				local ry = (math.random() - 0.5) * shakeMagnitude * 0.65
				cam.CFrame = cam.CFrame * CFrame.new(rx, ry, 0)
			end
			shakeMagnitude = math.max(0, shakeMagnitude - dt * 2.5)
		end
	end)
end

return EffectsController
