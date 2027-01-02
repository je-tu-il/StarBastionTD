--!strict
-- StarterPlayerScripts/PlacementController.luau
-- Pose interactive : apercu 3D transparent de la tour, disque de portee discret (vert ou rouge),
-- aimantation sur les socles de pierre, et clic sur une tour posee pour ameliorer / vendre.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ConfigFolder = ReplicatedStorage:WaitForChild("Config")
local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")

local GameConfig = require(ConfigFolder:WaitForChild("GameConfig"))
local Towers = require(ConfigFolder:WaitForChild("Towers"))
local AssetLoader = require(ModulesFolder:WaitForChild("AssetLoader"))

local localPlayer = Players.LocalPlayer

local PlacementController = {}

local placingTowerId: string? = nil
local selectedTowerUid: string? = nil

local ghostModel: Model? = nil
local ghostParts: { BasePart } = {}
local rangeRing: Model? = nil
local rangeRingParts: { BasePart } = {}
local selectedRangeRing: Model? = nil

local onPlaceConfirm: ((towerId: string, pos: Vector3) -> ())? = nil
local onTowerSelected: ((towerModel: Model?) -> ())? = nil
local onPlacementChanged: ((towerId: string?) -> ())? = nil

local VALID_COLOR = Color3.fromRGB(76, 214, 96)
local INVALID_COLOR = Color3.fromRGB(238, 72, 72)
local SELECTED_COLOR = Color3.fromRGB(72, 178, 248)

-- Disque fin de portee : contour circulaire net + voile interieur tres discret (ne teinte pas le terrain)
local function createRangeIndicator(name: string, radius: number, color: Color3): (Model, { BasePart })
	local model = Instance.new("Model")
	model.Name = name
	local coloredParts: { BasePart } = {}

	local root = Instance.new("Part")
	root.Name = "RingCenter"
	root.Size = Vector3.new(0.2, 0.2, 0.2)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CastShadow = false
	root.CFrame = CFrame.new(0, 0, 0)
	root.Parent = model
	model.PrimaryPart = root

	-- Disque interieur ultra-fin sous le niveau du chemin (Y = 0.06) pour ne pas teinter la route ni les socles
	local innerDisc = Instance.new("Part")
	innerDisc.Name = "InnerDisc"
	innerDisc.Shape = Enum.PartType.Cylinder
	innerDisc.Material = Enum.Material.SmoothPlastic
	innerDisc.Color = color
	innerDisc.Transparency = 0.91
	innerDisc.Anchored = true
	innerDisc.CanCollide = false
	innerDisc.CastShadow = false
	innerDisc.Size = Vector3.new(0.04, radius * 2, radius * 2)
	innerDisc.CFrame = CFrame.new(0, 0.06, 0) * CFrame.Angles(0, 0, math.rad(90))
	innerDisc.Parent = model
	table.insert(coloredParts, innerDisc)

	-- Anneau perimetrique fin (36 segments plats) lisible au-dessus du sol et du chemin
	local segments = 36
	local segLen = (2 * math.pi * radius / segments) + 0.14
	for i = 1, segments do
		local ang = (i - 0.5) * (2 * math.pi / segments)
		local seg = Instance.new("Part")
		seg.Name = "Rim_" .. tostring(i)
		seg.Material = Enum.Material.SmoothPlastic
		seg.Color = color
		seg.Transparency = 0.14
		seg.Anchored = true
		seg.CanCollide = false
		seg.CastShadow = false
		seg.Size = Vector3.new(segLen, 0.08, 0.58)
		local cx = math.cos(ang) * radius
		local cz = math.sin(ang) * radius
		seg.CFrame = CFrame.new(cx, 0.34, cz) * CFrame.Angles(0, -ang + math.rad(90), 0)
		seg.Parent = model
		table.insert(coloredParts, seg)
	end

	model.WorldPivot = CFrame.new(0, 0, 0)
	model.Parent = Workspace
	return model, coloredParts
end

function PlacementController.SetHandlers(
	placeFn: (string, Vector3) -> (),
	selectFn: (Model?) -> (),
	modeFn: (string?) -> ()
)
	onPlaceConfirm = placeFn
	onTowerSelected = selectFn
	onPlacementChanged = modeFn
end

local function horizontalDist(a: Vector3, b: Vector3): number
	local dx = a.X - b.X
	local dz = a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

local function distanceToPathClient(pos: Vector3): number
	local wps = GameConfig.MAP.Waypoints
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

local function snapToNearestPad(rawPos: Vector3): Vector3
	local bestPos: Vector3? = nil
	local bestDist = GameConfig.MATCH.PadSnapRadius
	for _, padPos in ipairs(GameConfig.MAP.TowerPads) do
		local d = horizontalDist(rawPos, padPos)
		if d <= bestDist then
			bestDist = d
			bestPos = padPos
		end
	end
	if bestPos then
		return Vector3.new(bestPos.X, 0.35, bestPos.Z)
	end
	return Vector3.new(rawPos.X, 0, rawPos.Z)
end

local function isSpotValidClient(pos: Vector3): boolean
	if horizontalDist(pos, Vector3.zero) > GameConfig.MATCH.PlacementMaxRadius then
		return false
	end
	if distanceToPathClient(pos) < (GameConfig.MATCH.PathHalfWidth + 2.8) then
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

	local folder = Workspace:FindFirstChild("StarBastionTowers")
	if folder then
		for _, m in ipairs(folder:GetChildren()) do
			if m:IsA("Model") then
				if horizontalDist(m:GetPivot().Position, pos) < GameConfig.MATCH.MinTowerSpacing then
					return false
				end
			end
		end
	end
	return true
end

local function destroyGhost()
	if ghostModel then
		ghostModel:Destroy()
		ghostModel = nil
	end
	table.clear(ghostParts)
	if rangeRing then
		rangeRing:Destroy()
		rangeRing = nil
	end
	table.clear(rangeRingParts)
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
	if typeof(uid) ~= "string" or typeof(towerId) ~= "string" or typeof(level) ~= "number" then
		return
	end

	selectedTowerUid = uid
	local lvlDef = Towers.GetLevelStats(towerId, level)
	local range = if lvlDef then lvlDef.Range else 28

	local ring = createRangeIndicator("SelectedTowerRange", range, SELECTED_COLOR)
	local pos = model:GetPivot().Position
	ring:PivotTo(CFrame.new(pos.X, 0, pos.Z))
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
	if placingTowerId == towerId then
		PlacementController.CancelPlacement()
		return
	end

	PlacementController.SelectTowerModel(nil)
	destroyGhost()
	placingTowerId = towerId

	local lvlDef = Towers.GetLevelStats(towerId, 1)
	local range = if lvlDef then lvlDef.Range else 24

	-- Apercu 3D transparent de la tour reelle
	local g = AssetLoader.CreateTowerModel(def.AttackKind, 1, def.ModelName)
	g.Name = "TowerGhostPreview"
	for _, desc in ipairs(g:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CanCollide = false
			desc.CastShadow = false
			desc.Material = Enum.Material.SmoothPlastic
			if desc.Transparency < 0.9 then
				desc.Transparency = 0.45
				desc.Color = VALID_COLOR
				table.insert(ghostParts, desc)
			end
		end
	end
	g.Parent = Workspace
	ghostModel = g

	-- Anneau fin de portee (vert ou rouge, sans teinter le terrain)
	local ring, parts = createRangeIndicator("TowerGhostRange", range, VALID_COLOR)
	rangeRing = ring
	rangeRingParts = parts

	if onPlacementChanged then
		onPlacementChanged(towerId)
	end
end

local function raycastGround(screenPos: Vector2, isScreenPoint: boolean?): Vector3?
	local cam = Workspace.CurrentCamera
	local mapFolder = Workspace:FindFirstChild("Map")
	if not cam or not mapFolder then
		return nil
	end

	local targets: { Instance } = {}
	local ground = mapFolder:FindFirstChild("PlacementGround")
	if ground then
		table.insert(targets, ground)
	end
	local pads = mapFolder:FindFirstChild("TowerPads")
	if pads then
		table.insert(targets, pads)
	end
	if #targets == 0 then
		return nil
	end

	local ray = if isScreenPoint
		then cam:ScreenPointToRay(screenPos.X, screenPos.Y)
		else cam:ViewportPointToRay(screenPos.X, screenPos.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = targets
	local res = Workspace:Raycast(ray.Origin, ray.Direction * 600, params)
	if res then
		return snapToNearestPad(res.Position)
	end
	return nil
end

local function raycastTower(screenPos: Vector2): Model?
	local cam = Workspace.CurrentCamera
	local towersFolder = Workspace:FindFirstChild("StarBastionTowers")
	if not cam or not towersFolder then
		return nil
	end
	local ray = cam:ScreenPointToRay(screenPos.X, screenPos.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { towersFolder }
	local res = Workspace:Raycast(ray.Origin, ray.Direction * 600, params)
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
		if not placingTowerId or not ghostModel or not rangeRing then
			return
		end
		local mouseLoc = UserInputService:GetMouseLocation()
		local pos = raycastGround(mouseLoc, false)
		if pos then
			local valid = isSpotValidClient(pos)
			local col = if valid then VALID_COLOR else INVALID_COLOR
			for _, part in ipairs(ghostParts) do
				if part.Parent then
					part.Color = col
				end
			end
			for _, part in ipairs(rangeRingParts) do
				if part.Parent then
					part.Color = col
				end
			end
			ghostModel:PivotTo(CFrame.new(pos))
			rangeRing:PivotTo(CFrame.new(pos.X, 0, pos.Z))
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
				local pos = raycastGround(screenPos, true)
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
