--!strict
-- ServerScriptService/MapBuilder.luau
-- Construit dynamiquement la carte Tower Defense sélectionnée (chemin balisé, portail d'entrée,
-- Bastion Core avec barre de PV 3D, décors sci-fi/néon, Lighting cosmique et Spawn).

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)

local MapBuilder = {}

local currentMapId = "emerald_valley"
local coreFillFrame: Frame? = nil
local coreHpLabel: TextLabel? = nil

local function makePart(props: {
	Name: string,
	Size: Vector3,
	Color: Color3,
	Material: Enum.Material?,
	Shape: Enum.PartType?,
	CFrame: CFrame?,
	CanCollide: boolean?,
	Transparency: number?,
	Parent: Instance?,
}): Part
	local p = Instance.new("Part")
	p.Name = props.Name
	p.Size = props.Size
	p.Color = props.Color
	p.Material = props.Material or Enum.Material.SmoothPlastic
	if props.Shape then
		p.Shape = props.Shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	p.Transparency = props.Transparency or 0
	if props.CFrame then
		p.CFrame = props.CFrame
	end
	if props.Parent then
		p.Parent = props.Parent
	end
	return p
end

local function configureLighting()
	Lighting.ClockTime = 17.3
	Lighting.Brightness = 2.2
	Lighting.Ambient = Color3.fromRGB(72, 82, 112)
	Lighting.OutdoorAmbient = Color3.fromRGB(98, 108, 138)
	Lighting.GlobalShadows = true

	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atmo = Instance.new("Atmosphere")
		atmo.Density = 0.25
		atmo.Offset = 0.2
		atmo.Color = Color3.fromRGB(125, 175, 235)
		atmo.Decay = Color3.fromRGB(48, 36, 98)
		atmo.Glare = 0.25
		atmo.Haze = 1.6
		atmo.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("BloomEffect") then
		local bloom = Instance.new("BloomEffect")
		bloom.Intensity = 0.65
		bloom.Size = 22
		bloom.Threshold = 1.15
		bloom.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("ColorCorrectionEffect") then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Brightness = 0.03
		cc.Contrast = 0.12
		cc.Saturation = 0.24
		cc.Parent = Lighting
	end
end

-- Calcule la distance minimale d'un point (X, Z) à tous les segments du chemin
function MapBuilder.DistanceToPath(point: Vector3, mapId: string?): number
	local mapDef = GameConfig.MAPS_BY_ID[mapId or currentMapId] or GameConfig.MAPS[1]
	local wps = mapDef.Waypoints
	local minDist = math.huge
	local p2 = Vector2.new(point.X, point.Z)

	for i = 1, #wps - 1 do
		local a = Vector2.new(wps[i].X, wps[i].Z)
		local b = Vector2.new(wps[i + 1].X, wps[i + 1].Z)
		local ab = b - a
		local lenSq = ab:Dot(ab)
		local t = if lenSq > 0.001 then math.clamp((p2 - a):Dot(ab) / lenSq, 0, 1) else 0
		local closest = a + ab * t
		local d = (p2 - closest).Magnitude
		if d < minDist then
			minDist = d
		end
	end
	return minDist
end

function MapBuilder.UpdateCoreHP(hp: number, maxHp: number)
	local ratio = math.clamp(hp / math.max(1, maxHp), 0, 1)
	if coreFillFrame and coreFillFrame.Parent then
		coreFillFrame.Size = UDim2.fromScale(ratio, 1)
	end
	if coreHpLabel and coreHpLabel.Parent then
		coreHpLabel.Text = string.format("🛡️ BASTION CORE : %d / %d", math.max(0, math.floor(hp)), math.floor(maxHp))
	end
end

function MapBuilder.GetCurrentMapId(): string
	return currentMapId
end

function MapBuilder.Build(mapId: string?): Folder
	configureLighting()

	local targetId = if mapId and GameConfig.MAPS_BY_ID[mapId] then mapId else "emerald_valley"
	currentMapId = targetId
	local mapDef = GameConfig.MAPS_BY_ID[targetId]

	for _, child in ipairs(Workspace:GetChildren()) do
		if child:IsA("SpawnLocation") or child.Name == "Baseplate" or child.Name == "StarBastionMap" then
			child:Destroy()
		end
	end

	local mapFolder = Instance.new("Folder")
	mapFolder.Name = "StarBastionMap"
	mapFolder:SetAttribute("MapId", targetId)
	mapFolder.Parent = Workspace

	-- 1. Plateau de jeu principal (zone de placement des tours)
	local ground = makePart({
		Name = "PlacementGround",
		Size = Vector3.new(178, 4, 146),
		Color = mapDef.GroundColor,
		Material = if targetId == "emerald_valley" then Enum.Material.Grass else Enum.Material.Slate,
		CFrame = CFrame.new(0, 0, 0),
		Parent = mapFolder,
	})
	ground:SetAttribute("IsPlacementSurface", true)

	-- Bordure lumineuse d'arène
	local borderSpecs = {
		{ Pos = Vector3.new(0, 4, -74), Size = Vector3.new(182, 8, 4) },
		{ Pos = Vector3.new(0, 4, 74), Size = Vector3.new(182, 8, 4) },
		{ Pos = Vector3.new(-90, 4, 0), Size = Vector3.new(4, 8, 152) },
		{ Pos = Vector3.new(90, 4, 0), Size = Vector3.new(4, 8, 152) },
	}
	for i, b in ipairs(borderSpecs) do
		makePart({
			Name = "ArenaWall_" .. tostring(i),
			Size = b.Size,
			Color = mapDef.CliffColor,
			Material = Enum.Material.Slate,
			CFrame = CFrame.new(b.Pos),
			Parent = mapFolder,
		})
	end

	-- 2. Construction du chemin ennemi + rails néon
	local pathFolder = Instance.new("Folder")
	pathFolder.Name = "EnemyPath"
	pathFolder.Parent = mapFolder

	local wps = mapDef.Waypoints
	local pathWidth = GameConfig.MATCH.PathHalfWidth * 2
	for i = 1, #wps - 1 do
		local a = wps[i]
		local b = wps[i + 1]
		local segLen = (b - a).Magnitude
		local mid = (a + b) * 0.5
		local cf = CFrame.lookAt(mid, b)

		makePart({
			Name = "PathSeg_" .. tostring(i),
			Size = Vector3.new(pathWidth, 0.5, segLen + pathWidth * 0.65),
			Color = mapDef.PathColor,
			Material = Enum.Material.SmoothPlastic,
			CFrame = cf * CFrame.new(0, 0.25, 0),
			CanCollide = false,
			Parent = pathFolder,
		})

		-- Ligne guide lumineuse centrale
		makePart({
			Name = "PathLine_" .. tostring(i),
			Size = Vector3.new(0.6, 0.58, segLen),
			Color = mapDef.AccentColor,
			Material = Enum.Material.Neon,
			CFrame = cf * CFrame.new(0, 0.28, 0),
			CanCollide = false,
			Parent = pathFolder,
		})
	end

	-- 3. Portail d'entrée ennemi (Waypoint 1)
	local startPos = wps[1]
	local portalBase = makePart({
		Name = "EnemyPortal",
		Size = Vector3.new(12, 12, 2.5),
		Color = Color3.fromRGB(244, 63, 94),
		Material = Enum.Material.Neon,
		CFrame = CFrame.lookAt(startPos + Vector3.new(0, 6, 0), wps[2] + Vector3.new(0, 6, 0)),
		CanCollide = false,
		Transparency = 0.25,
		Parent = mapFolder,
	})
	local portalLight = Instance.new("PointLight")
	portalLight.Color = Color3.fromRGB(244, 63, 94)
	portalLight.Brightness = 2.5
	portalLight.Range = 22
	portalLight.Parent = portalBase

	-- 4. Bastion Core protégé (Dernier Waypoint)
	local endPos = wps[#wps]
	local corePedestal = makePart({
		Name = "BastionCorePedestal",
		Size = Vector3.new(2.5, 11, 11),
		Color = Color3.fromRGB(30, 41, 59),
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(endPos + Vector3.new(0, 1.25, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Parent = mapFolder,
	})
	local coreCrystal = makePart({
		Name = "BastionCoreCrystal",
		Size = Vector3.new(5.5, 8.5, 5.5),
		Color = Color3.fromRGB(34, 211, 238),
		Material = Enum.Material.Neon,
		CFrame = CFrame.new(endPos + Vector3.new(0, 7.2, 0)) * CFrame.Angles(math.rad(12), math.rad(45), math.rad(12)),
		CanCollide = false,
		Parent = mapFolder,
	})
	local coreLight = Instance.new("PointLight")
	coreLight.Color = Color3.fromRGB(34, 211, 238)
	coreLight.Brightness = 3.0
	coreLight.Range = 28
	coreLight.Parent = coreCrystal

	local gui = Instance.new("BillboardGui")
	gui.Name = "BastionCoreGui"
	gui.Size = UDim2.new(0, 230, 0, 56)
	gui.StudsOffset = Vector3.new(0, 7.5, 0)
	gui.AlwaysOnTop = true
	gui.Parent = coreCrystal

	local barBg = Instance.new("Frame")
	barBg.Size = UDim2.fromScale(1, 0.72)
	barBg.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	barBg.BorderSizePixel = 0
	barBg.Parent = gui
	local bc = Instance.new("UICorner")
	bc.CornerRadius = UDim.new(0, 10)
	bc.Parent = barBg
	local bs = Instance.new("UIStroke")
	bs.Color = Color3.fromRGB(34, 211, 238)
	bs.Thickness = 2.5
	bs.Parent = barBg

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(34, 211, 238)
	fill.BorderSizePixel = 0
	fill.Parent = barBg
	local fc = Instance.new("UICorner")
	fc.CornerRadius = UDim.new(0, 10)
	fc.Parent = fill
	coreFillFrame = fill

	local hpLbl = Instance.new("TextLabel")
	hpLbl.Size = UDim2.fromScale(1, 1)
	hpLbl.BackgroundTransparency = 1
	hpLbl.Font = Enum.Font.FredokaOne
	hpLbl.Text = "🛡️ BASTION CORE : 100 / 100"
	hpLbl.TextColor3 = Color3.new(1, 1, 1)
	hpLbl.TextStrokeTransparency = 0.25
	hpLbl.TextScaled = true
	hpLbl.ZIndex = 3
	hpLbl.Parent = barBg
	coreHpLabel = hpLbl

	-- 5. Décors périphériques (cristaux & pylônes hors du chemin)
	local decorSpots = {
		Vector3.new(-76, 2, -62), Vector3.new(76, 2, -62),
		Vector3.new(-76, 2, 62), Vector3.new(76, 2, 62),
		Vector3.new(-46, 2, -62), Vector3.new(46, 2, -62),
		Vector3.new(-46, 2, 62), Vector3.new(46, 2, 62),
	}
	for i, dPos in ipairs(decorSpots) do
		makePart({
			Name = "DecorPylon_" .. tostring(i),
			Size = Vector3.new(4.2, 11, 4.2),
			Color = mapDef.CliffColor,
			Material = Enum.Material.Slate,
			CFrame = CFrame.new(dPos + Vector3.new(0, 5.5, 0)) * CFrame.Angles(0, math.rad(25 * i), 0),
			Parent = mapFolder,
		})
		makePart({
			Name = "DecorCrystal_" .. tostring(i),
			Size = Vector3.new(2.5, 4.2, 2.5),
			Color = mapDef.AccentColor,
			Material = Enum.Material.Neon,
			CFrame = CFrame.new(dPos + Vector3.new(0, 12.2, 0)) * CFrame.Angles(math.rad(15), math.rad(45), math.rad(15)),
			CanCollide = false,
			Parent = mapFolder,
		})
	end

	-- 6. SpawnLocation panoramique (centre sud de l'arène)
	local spawnPad = Instance.new("SpawnLocation")
	spawnPad.Name = "StarBastionSpawn"
	spawnPad.Size = Vector3.new(12, 1, 12)
	spawnPad.CFrame = CFrame.new(0, 2.5, 62)
	spawnPad.Anchored = true
	spawnPad.Color = mapDef.AccentColor
	spawnPad.Material = Enum.Material.SmoothPlastic
	spawnPad.Duration = 0
	spawnPad.Parent = mapFolder

	-- Évite warning variable non utilisée
	local _ = corePedestal
	return mapFolder
end

return MapBuilder
