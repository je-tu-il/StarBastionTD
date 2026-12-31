--!strict
-- StarterPlayerScripts/PlacementController.luau
-- Placement 3D interactif (fantôme + anneau de portée vert/rouge) & sélection de tours existantes (PC + Mobile).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local Towers = require(ReplicatedStorage.Config.Towers)

local localPlayer = Players.LocalPlayer

local PlacementController = {}

local placingTowerId: string? = nil
local selectedTowerUid: string? = nil
local currentMapId = "emerald_valley"
local playerTraits: { [string]: string } = {}

local ghostPart: Part? = nil
local rangeRing: Part? = nil
local selectedRangeRing: Part? = nil

local onPlaceConfirm: ((towerId: string, pos: Vector3) -> ())? = nil
local onTowerSelected: ((towerModel: Model?) -> ())? = nil
local onPlacementChanged: ((towerId: string?) -> ())? = nil

function PlacementController.SetHandlers(
	placeFn: (string, Vector3) -> (),
	selectFn: (Model?) -> (),
	modeFn: (string?) -> ()
)
	onPlaceConfirm = placeFn
	onTowerSelected = selectFn
	onPlacementChanged = modeFn
end

function PlacementController.UpdateContext(mapId: string, traits: { [string]: string }?)
	currentMapId = mapId
	if traits then
		playerTraits = traits
	end
end

local function distanceToPathClient(pos: Vector3): number
	local mapDef = GameConfig.MAPS_BY_ID[currentMapId] or GameConfig.MAPS[1]
	local wps = mapDef.Waypoints
	local minDist = math.huge
	local p2 = Vector2.new(pos.X, pos.Z)
	for i = 1, #wps - 1 do
		local a = Vector2.new(wps[i].X, wps[i].Z)
		local b = Vector2.new(wps[i + 1].X, wps[i + 1].Z)
		local ab = b - a
		local lenSq = ab:Dot(ab)
		local t = if lenSq > 0.001 then math.clamp((p2 - a):Dot(ab) / lenSq, 0, 1) else 0
		local d = (p2 - (a + ab * t)).Magnitude
		if d < minDist then
			minDist = d
		end
	end
	return minDist
end

local function isSpotValidClient(pos: Vector3): boolean
	if math.abs(pos.X) > 84 or math.abs(pos.Z) > 68 then
		return false
	end
	if distanceToPathClient(pos) < (GameConfig.MATCH.PathHalfWidth + 2.2) then
		return false
	end
	local folder = Workspace:FindFirstChild("StarBastionTowers")
	if folder then
		for _, m in ipairs(folder:GetChildren()) do
			if m:IsA("Model") then
				local p = m:GetPivot().Position
				local dx = p.X - pos.X
				local dz = p.Z - pos.Z
				if math.sqrt(dx * dx + dz * dz) < GameConfig.MATCH.MinTowerSpacing then
					return false
				end
			end
		end
	end
	return true
end

local function destroyGhost()
	if ghostPart then
		ghostPart:Destroy()
		ghostPart = nil
	end
	if rangeRing then
		rangeRing:Destroy()
		rangeRing = nil
	end
end

function PlacementController.CancelPlacement()
	placingTowerId = nil
	destroyGhost()
	if onPlacementChanged then
		onPlacementChanged(nil)
	end
end

function PlacementController.SelectTowerModel(model: Model?)
	if selectedRangeRing then
		selectedRangeRing:Destroy()
		selectedRangeRing = nil
	end
	if not model or not model.Parent then
		selectedTowerUid = nil
		if onTowerSelected then
			onTowerSelected(nil)
		end
		return
	end

	local uid = model:GetAttribute("TowerUid")
	local towerId = model:GetAttribute("TowerId")
	local level = model:GetAttribute("Level")
	local traitId = model:GetAttribute("TraitId")
	if typeof(uid) ~= "string" or typeof(towerId) ~= "string" or typeof(level) ~= "number" then
		return
	end

	selectedTowerUid = uid
	local _, range = Towers.GetEffectiveStats(towerId, level, if typeof(traitId) == "string" then traitId else "none")
	local ring = Instance.new("Part")
	ring.Name = "SelectedTowerRange"
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(56, 189, 248)
	ring.Transparency = 0.72
	ring.Anchored = true
	ring.CanCollide = false
	ring.Size = Vector3.new(0.25, range * 2, range * 2)
	local pos = model:GetPivot().Position
	ring.CFrame = CFrame.new(pos.X, 2.2, pos.Z) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = Workspace
	selectedRangeRing = ring

	if onTowerSelected then
		onTowerSelected(model)
	end
end

function PlacementController.RefreshSelectedTower()
	if not selectedTowerUid then
		return
	end
	local folder = Workspace:FindFirstChild("StarBastionTowers")
	if not folder then
		PlacementController.SelectTowerModel(nil)
		return
	end
	local model = folder:FindFirstChild(selectedTowerUid)
	if model and model:IsA("Model") then
		PlacementController.SelectTowerModel(model)
	else
		PlacementController.SelectTowerModel(nil)
	end
end

function PlacementController.StartPlacement(towerId: string)
	local def = Towers.BY_ID[towerId]
	if not def then
		return
	end
	PlacementController.SelectTowerModel(nil)
	destroyGhost()
	placingTowerId = towerId

	local _, range = Towers.GetEffectiveStats(towerId, 1, playerTraits[towerId] or "none")

	local g = Instance.new("Part")
	g.Name = "TowerGhost"
	g.Shape = Enum.PartType.Cylinder
	g.Material = Enum.Material.Neon
	g.Color = Color3.fromRGB(74, 222, 128)
	g.Transparency = 0.35
	g.Anchored = true
	g.CanCollide = false
	g.Size = Vector3.new(4.2, 5.2, 5.2)
	g.Parent = Workspace
	ghostPart = g

	local r = Instance.new("Part")
	r.Name = "TowerGhostRange"
	r.Shape = Enum.PartType.Cylinder
	r.Material = Enum.Material.Neon
	r.Color = Color3.fromRGB(74, 222, 128)
	r.Transparency = 0.78
	r.Anchored = true
	r.CanCollide = false
	r.Size = Vector3.new(0.22, range * 2, range * 2)
	r.Parent = Workspace
	rangeRing = r

	if onPlacementChanged then
		onPlacementChanged(towerId)
	end
end

local function raycastGround(screenPos: Vector2): Vector3?
	local cam = Workspace.CurrentCamera
	local mapFolder = Workspace:FindFirstChild("StarBastionMap")
	if not cam or not mapFolder then
		return nil
	end
	local ground = mapFolder:FindFirstChild("PlacementGround")
	if not ground then
		return nil
	end
	local ray = cam:ViewportPointToRay(screenPos.X, screenPos.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { ground }
	local res = Workspace:Raycast(ray.Origin, ray.Direction * 400, params)
	if res then
		return Vector3.new(res.Position.X, 2.0, res.Position.Z)
	end
	return nil
end

local function raycastTower(screenPos: Vector2): Model?
	local cam = Workspace.CurrentCamera
	local towersFolder = Workspace:FindFirstChild("StarBastionTowers")
	if not cam or not towersFolder then
		return nil
	end
	local ray = cam:ViewportPointToRay(screenPos.X, screenPos.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { towersFolder }
	local res = Workspace:Raycast(ray.Origin, ray.Direction * 400, params)
	if res and res.Instance then
		local cur: Instance? = res.Instance
		while cur and cur.Parent ~= towersFolder do
			cur = cur.Parent
		end
		if cur and cur:IsA("Model") and cur:GetAttribute("OwnerUserId") == localPlayer.UserId then
			return cur
		end
	end
	return nil
end

function PlacementController.Init()
	RunService.RenderStepped:Connect(function()
		if not placingTowerId or not ghostPart or not rangeRing then
			return
		end
		local mouseLoc = UserInputService:GetMouseLocation()
		local pos = raycastGround(mouseLoc)
		if pos then
			local valid = isSpotValidClient(pos)
			local col = if valid then Color3.fromRGB(74, 222, 128) else Color3.fromRGB(239, 68, 68)
			ghostPart.Color = col
			rangeRing.Color = col
			ghostPart.CFrame = CFrame.new(pos.X, 4.1, pos.Z) * CFrame.Angles(0, 0, math.rad(90))
			rangeRing.CFrame = CFrame.new(pos.X, 2.2, pos.Z) * CFrame.Angles(0, 0, math.rad(90))
		end
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton2 or input.KeyCode == Enum.KeyCode.Escape then
			PlacementController.CancelPlacement()
			PlacementController.SelectTowerModel(nil)
			return
		end

		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			local screenPos = Vector2.new(input.Position.X, input.Position.Y)
			if placingTowerId then
				local pos = raycastGround(screenPos)
				if pos and onPlaceConfirm then
					onPlaceConfirm(placingTowerId, pos)
				end
			else
				local clickedTower = raycastTower(screenPos)
				PlacementController.SelectTowerModel(clickedTower)
			end
		end
	end)
end

return PlacementController
