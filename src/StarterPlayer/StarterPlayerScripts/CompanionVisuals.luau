--!strict
-- StarterPlayerScripts/CompanionVisuals.luau
-- Affiche le compagnon equipe qui flotte a cote du personnage de chaque joueur
-- ainsi qu'une discrete aura de Renaissance (visible des autres joueurs).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ConfigFolder = ReplicatedStorage:WaitForChild("Config")
local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")

local Companions = require(ConfigFolder:WaitForChild("Companions"))
local ProgressionConfig = require(ConfigFolder:WaitForChild("ProgressionConfig"))
local AssetLoader = require(ModulesFolder:WaitForChild("AssetLoader"))

local CompanionVisuals = {}

type VisualEntry = {
	CompId: string,
	Model: Model?,
	RebirthRank: number,
	AuraRing: Part?,
}

local visualsFolder: Folder = nil :: any
local entries: { [number]: VisualEntry } = {}

local function clearVisual(uid: number)
	local e = entries[uid]
	if not e then
		return
	end
	if e.Model and e.Model.Parent then
		e.Model:Destroy()
	end
	if e.AuraRing and e.AuraRing.Parent then
		e.AuraRing:Destroy()
	end
	entries[uid] = nil
end

local function ensureVisual(player: Player)
	local uid = player.UserId
	local compId = player:GetAttribute("EquippedCompanion")
	local compStr = if typeof(compId) == "string" then compId else ""
	local rbAttr = player:GetAttribute("RebirthRank")
	local rbRank = if typeof(rbAttr) == "number" then math.floor(rbAttr) else 0

	local cur = entries[uid]
	if not cur then
		cur = { CompId = "", Model = nil, RebirthRank = -1, AuraRing = nil }
		entries[uid] = cur
	end

	-- Modele du compagnon
	if cur.CompId ~= compStr then
		if cur.Model and cur.Model.Parent then
			cur.Model:Destroy()
			cur.Model = nil
		end
		cur.CompId = compStr
		local def = if compStr ~= "" then Companions.BY_ID[compStr] else nil
		if def then
			local m = AssetLoader.CreateCompanionModel(def.ShapeKind, def.BodyColor, def.AccentColor, def.ModelName)
			m.Name = "Companion_" .. tostring(uid)
			m.Parent = visualsFolder
			cur.Model = m
		end
	end

	-- Aura discrete de Renaissance (< 3 studs, pas de grande surface Neon)
	if cur.RebirthRank ~= rbRank then
		if cur.AuraRing and cur.AuraRing.Parent then
			cur.AuraRing:Destroy()
			cur.AuraRing = nil
		end
		cur.RebirthRank = rbRank
		if rbRank >= 1 then
			local tier = ProgressionConfig.GetPrestigeTier(rbRank)
			local ring = Instance.new("Part")
			ring.Name = "PrestigeAura_" .. tostring(uid)
			ring.Shape = Enum.PartType.Cylinder
			ring.Material = Enum.Material.SmoothPlastic
			ring.Color = tier.Color
			ring.Transparency = 0.42
			ring.Size = Vector3.new(0.16, 4.4, 4.4)
			ring.Anchored = true
			ring.CanCollide = false
			ring.CastShadow = false
			ring.Parent = visualsFolder
			cur.AuraRing = ring
		end
	end
end

local function watchPlayer(player: Player)
	player:GetAttributeChangedSignal("EquippedCompanion"):Connect(function()
		ensureVisual(player)
	end)
	player:GetAttributeChangedSignal("RebirthRank"):Connect(function()
		ensureVisual(player)
	end)
	ensureVisual(player)
end

function CompanionVisuals.Init()
	local old = Workspace:FindFirstChild("StarBastionCompanions")
	if old then
		old:Destroy()
	end
	visualsFolder = Instance.new("Folder")
	visualsFolder.Name = "StarBastionCompanions"
	visualsFolder.Parent = Workspace

	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(function(p: Player)
		clearVisual(p.UserId)
	end)
	for _, p in ipairs(Players:GetPlayers()) do
		watchPlayer(p)
	end

	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		for _, p in ipairs(Players:GetPlayers()) do
			local e = entries[p.UserId]
			if not e then
				continue
			end
			local char = p.Character
			local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
			if not root or not root:IsA("BasePart") then
				continue
			end

			if e.Model and e.Model.Parent then
				local bob = math.sin(now * 3.6 + p.UserId) * 0.45
				local sideOffset = root.CFrame:PointToWorldSpace(Vector3.new(3.2, 1.4 + bob, 1.2))
				local lookDir = root.CFrame.LookVector
				local targetCF = CFrame.lookAt(sideOffset, sideOffset + Vector3.new(lookDir.X, 0, lookDir.Z))
				e.Model:PivotTo(targetCF)
			end

			if e.AuraRing and e.AuraRing.Parent then
				local footPos = root.Position - Vector3.new(0, 2.85, 0)
				e.AuraRing.CFrame = CFrame.new(footPos) * CFrame.Angles(0, now * 1.4, math.rad(90))
			end
		end
	end)
end

return CompanionVisuals
