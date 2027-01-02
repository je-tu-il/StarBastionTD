--!strict
-- StarterPlayerScripts/GuideController.luau
-- Faisceau (Beam) de guidage adapte de CrystalRush :
-- pointe vers le socle de pierre le plus proche du spawn jusqu'a ce que le joueur pose sa 1re tour
-- (ou demarre la partie), pour que l'objectif soit lisible en moins de 5 secondes sans rien lire.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ConfigFolder = ReplicatedStorage:WaitForChild("Config")
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig"))

local localPlayer = Players.LocalPlayer

local GuideController = {}

local towersPlaced = 0
local matchPhase = "Ready"

local guideBeam: Beam? = nil
local startAttachment: Attachment? = nil
local endPart: Part? = nil
local endAttachment: Attachment? = nil
local targetRing: Part? = nil

function GuideController.SetState(pState: any?, mState: any?)
	if typeof(pState) == "table" and typeof(pState.TowersPlaced) == "number" then
		towersPlaced = pState.TowersPlaced
	end
	if typeof(mState) == "table" and typeof(mState.Phase) == "string" then
		matchPhase = mState.Phase
	end
end

local function ensureGuideObjects(): boolean
	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then
		return false
	end

	if not startAttachment or startAttachment.Parent ~= root then
		if startAttachment then
			startAttachment:Destroy()
		end
		local att = Instance.new("Attachment")
		att.Name = "GuideStartAttachment"
		att.Position = Vector3.new(0, 0.4, 0)
		att.Parent = root
		startAttachment = att
	end

	if not endPart or not endPart.Parent then
		local p = Instance.new("Part")
		p.Name = "GuideBeamTarget"
		p.Anchored = true
		p.CanCollide = false
		p.CastShadow = false
		p.Transparency = 1
		p.Size = Vector3.new(0.5, 0.5, 0.5)
		p.Parent = Workspace
		endPart = p

		local att = Instance.new("Attachment")
		att.Name = "GuideEndAttachment"
		att.Parent = p
		endAttachment = att

		local ring = Instance.new("Part")
		ring.Name = "GuideTargetBeacon"
		ring.Shape = Enum.PartType.Cylinder
		ring.Material = Enum.Material.Neon
		ring.Color = Color3.fromRGB(255, 214, 64)
		ring.Size = Vector3.new(0.22, 2.4, 2.4)
		ring.Anchored = true
		ring.CanCollide = false
		ring.CastShadow = false
		ring.Transparency = 0.2
		ring.Parent = p
		targetRing = ring
	end

	if not guideBeam or guideBeam.Parent ~= root then
		if guideBeam then
			guideBeam:Destroy()
		end
		local beam = Instance.new("Beam")
		beam.Name = "FirstTowerGuideBeam"
		beam.Attachment0 = startAttachment
		beam.Attachment1 = endAttachment
		beam.FaceCamera = true
		beam.Width0 = 0.5
		beam.Width1 = 0.5
		beam.Segments = 10
		beam.LightEmission = 0.6
		beam.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 232, 120)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 178, 42)),
		})
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.25),
			NumberSequenceKeypoint.new(0.5, 0.10),
			NumberSequenceKeypoint.new(1, 0.20),
		})
		beam.Enabled = false
		beam.Parent = root
		guideBeam = beam
	end

	return true
end

local function findNearestPad(fromPos: Vector3): Vector3?
	local bestPos: Vector3? = nil
	local bestDist = math.huge
	for _, padPos in ipairs(GameConfig.MAP.TowerPads) do
		local d = (padPos - fromPos).Magnitude
		if d < bestDist then
			bestDist = d
			bestPos = padPos + Vector3.new(0, 1.8, 0)
		end
	end
	return bestPos
end

function GuideController.Init()
	localPlayer.CharacterAdded:Connect(function()
		task.wait(0.3)
		ensureGuideObjects()
	end)

	task.spawn(function()
		while true do
			task.wait(0.35)
			if not ensureGuideObjects() then
				continue
			end
			local char = localPlayer.Character
			local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
			if not root or not root:IsA("BasePart") or not guideBeam or not endPart then
				continue
			end

			if matchPhase == "Ready" and towersPlaced == 0 then
				local targetPos = findNearestPad(root.Position)
				if targetPos then
					endPart.Position = targetPos
					if targetRing then
						targetRing.CFrame = CFrame.new(targetPos.X, 0.52, targetPos.Z) * CFrame.Angles(0, 0, math.rad(90))
						targetRing.Transparency = 0.25
					end
					guideBeam.Enabled = true
				end
			else
				guideBeam.Enabled = false
				if targetRing then
					targetRing.Transparency = 1
				end
			end
		end
	end)
end

return GuideController
