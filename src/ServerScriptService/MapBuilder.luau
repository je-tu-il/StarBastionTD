--!strict
-- ServerScriptService/MapBuilder.luau
-- Construit la carte unique "Prairie du Bastion" sur ile flottante lumineuse.
-- Module autonome sans dependance d'execution, utilisable en mode Edit via MapBuilder.Build(parent).
-- Au lancement, si Workspace.Map existe deja, le serveur la reutilise sans la reconstruire.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local AssetLoader = require(ReplicatedStorage.Modules.AssetLoader)

local MapBuilder = {}

local function makePart(props: {
	Name: string,
	Size: Vector3,
	Color: Color3,
	Material: Enum.Material?,
	Shape: Enum.PartType?,
	CFrame: CFrame?,
	CanCollide: boolean?,
	CastShadow: boolean?,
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
	p.CastShadow = if props.CastShadow ~= nil then props.CastShadow else true
	p.Transparency = props.Transparency or 0
	if props.CFrame then
		p.CFrame = props.CFrame
	end
	if props.Parent then
		p.Parent = props.Parent
	end
	return p
end

-- Panneau clair style simulateur (un seul par point d'interet, MaxDistance <= 38, sans emojis)
local function addLandmarkSign(
	parent: BasePart,
	guiName: string,
	title: string,
	subtitle: string,
	accent: Color3,
	offsetY: number
)
	local gui = Instance.new("BillboardGui")
	gui.Name = guiName
	gui.Size = UDim2.new(0, 176, 0, 56)
	gui.StudsOffset = Vector3.new(0, offsetY, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 38
	gui.Parent = parent

	local bg = Instance.new("Frame")
	bg.Name = "Card"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(252, 253, 255)
	bg.BorderSizePixel = 0
	bg.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = bg

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(36, 44, 62)
	stroke.Thickness = 2.8
	stroke.Parent = bg

	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0.54, 0)
	header.BackgroundColor3 = accent
	header.BorderSizePixel = 0
	header.Parent = bg

	local headerCorner = Instance.new("UICorner")
	headerCorner.CornerRadius = UDim.new(0, 10)
	headerCorner.Parent = header

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "TitleLabel"
	titleLbl.Size = UDim2.new(1, -10, 1, 0)
	titleLbl.Position = UDim2.new(0, 5, 0, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.FredokaOne
	titleLbl.Text = title
	titleLbl.TextColor3 = Color3.new(1, 1, 1)
	titleLbl.TextStrokeColor3 = Color3.fromRGB(30, 36, 52)
	titleLbl.TextStrokeTransparency = 0.2
	titleLbl.TextScaled = true
	titleLbl.Parent = header

	local subLbl = Instance.new("TextLabel")
	subLbl.Name = "SubLabel"
	subLbl.Size = UDim2.new(1, -12, 0.42, 0)
	subLbl.Position = UDim2.new(0, 6, 0.56, 0)
	subLbl.BackgroundTransparency = 1
	subLbl.Font = Enum.Font.FredokaOne
	subLbl.Text = subtitle
	subLbl.TextColor3 = Color3.fromRGB(48, 58, 78)
	subLbl.TextScaled = true
	subLbl.Parent = bg
end

-- Lighting lumineux et doux conforme a REGLES_QUALITE.md
local function configureLighting()
	Lighting.ClockTime = 14
	Lighting.Brightness = 2
	Lighting.Ambient = Color3.fromRGB(140, 140, 150)
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 155, 165)
	Lighting.GlobalShadows = true
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.45

	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmo then
		atmo = Instance.new("Atmosphere")
		atmo.Parent = Lighting
	end
	atmo.Density = 0.22
	atmo.Offset = 0.25
	atmo.Color = Color3.fromRGB(196, 232, 255)
	atmo.Decay = Color3.fromRGB(238, 244, 255)
	atmo.Glare = 0.12
	atmo.Haze = 0.9

	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if not bloom then
		bloom = Instance.new("BloomEffect")
		bloom.Parent = Lighting
	end
	bloom.Intensity = 0.22
	bloom.Size = 18
	bloom.Threshold = 1.85

	local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if not cc then
		cc = Instance.new("ColorCorrectionEffect")
		cc.Parent = Lighting
	end
	cc.Brightness = 0.02
	cc.Contrast = 0.06
	cc.Saturation = 0.08
	cc.TintColor = Color3.fromRGB(255, 253, 248)
end

-- Calcule la distance minimale en (X, Z) entre un point et le chemin des ennemis
function MapBuilder.DistanceToPath(point: Vector3): number
	local wps = GameConfig.MAP.Waypoints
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

-- Trouve le socle de pierre le plus proche (pour aimantation propre au placement)
function MapBuilder.FindNearestTowerPad(point: Vector3, maxDist: number?): (Vector3?, number?)
	local limit = maxDist or GameConfig.MATCH.PadSnapRadius
	local bestPos: Vector3? = nil
	local bestIdx: number? = nil
	local bestDist = limit

	for i, padPos in ipairs(GameConfig.MAP.TowerPads) do
		local dx = point.X - padPos.X
		local dz = point.Z - padPos.Z
		local d = math.sqrt(dx * dx + dz * dz)
		if d <= bestDist then
			bestDist = d
			bestPos = padPos
			bestIdx = i
		end
	end
	return bestPos, bestIdx
end

-- Met a jour le texte de PV sur le panneau du Chateau (meme si la carte vient du mode Edit)
function MapBuilder.UpdateCastleHP(hp: number, maxHp: number)
	local mapFolder = Workspace:FindFirstChild("Map")
	if not mapFolder then
		return
	end
	local sign = mapFolder:FindFirstChild("CastleSign", true)
	if sign and sign:IsA("BillboardGui") then
		local sub = sign:FindFirstChild("SubLabel", true)
		if sub and sub:IsA("TextLabel") then
			sub.Text = string.format("%d / %d PV", math.max(0, math.floor(hp)), math.floor(maxHp))
		end
	end
end

-- Applique la couleur prestige de Renaissance au drapeau/couronne du Chateau (visible des autres joueurs)
function MapBuilder.UpdateCastlePrestige(flagColor: Color3, accentColor: Color3, rebirthRank: number)
	local mapFolder = Workspace:FindFirstChild("Map")
	if not mapFolder then
		return
	end
	local castle = mapFolder:FindFirstChild("Castle")
	if not castle then
		return
	end
	local banner = castle:FindFirstChild("FlagBanner", true)
	if banner and banner:IsA("BasePart") then
		banner.Color = flagColor
	end
	local sign = castle:FindFirstChild("CastleSign", true)
	if sign and sign:IsA("BillboardGui") then
		local card = sign:FindFirstChild("Card")
		local header = if card then card:FindFirstChildOfClass("Frame") else nil
		if header then
			header.BackgroundColor3 = if rebirthRank >= 1 then accentColor else Color3.fromRGB(58, 152, 242)
		end
	end
end

-- Grand panneau 3D des classements pres du Chateau (hors chemin et hors socles)
local function buildLeaderboardBoard(parent: Folder)
	local pos = GameConfig.MAP.LeaderboardPosition
	local lookAt = GameConfig.MAP.SpawnPosition
	local cf = CFrame.lookAt(pos, Vector3.new(lookAt.X, pos.Y, lookAt.Z))

	local board = Instance.new("Model")
	board.Name = "LeaderboardBoard"
	board.Parent = parent

	local woodDark = Color3.fromRGB(116, 78, 48)
	local woodWarm = Color3.fromRGB(168, 118, 72)
	local stone = Color3.fromRGB(164, 170, 184)
	local gold = Color3.fromRGB(252, 206, 56)

	local plinth = makePart({
		Name = "BoardPlinth",
		Size = Vector3.new(13.6, 1.2, 3.2),
		Color = stone,
		CFrame = cf * CFrame.new(0, 0.6, 0),
		Parent = board,
	})
	board.PrimaryPart = plinth

	for _, side in ipairs({ -5.8, 5.8 }) do
		makePart({
			Name = "BoardPost",
			Size = Vector3.new(1.1, 10.6, 1.1),
			Color = woodDark,
			CFrame = cf * CFrame.new(side, 5.8, 0),
			Parent = board,
		})
	end

	makePart({
		Name = "BoardRoof",
		Size = Vector3.new(14.2, 1.0, 2.2),
		Color = woodWarm,
		CFrame = cf * CFrame.new(0, 11.4, 0),
		CastShadow = false,
		Parent = board,
	})
	makePart({
		Name = "BoardCrest",
		Size = Vector3.new(2.2, 1.1, 0.6),
		Color = gold,
		CFrame = cf * CFrame.new(0, 12.2, -0.5),
		CanCollide = false,
		CastShadow = false,
		Parent = board,
	})

	local screenPart = makePart({
		Name = "BoardScreen",
		Size = Vector3.new(11.4, 7.6, 0.6),
		Color = Color3.fromRGB(246, 250, 255),
		CFrame = cf * CFrame.new(0, 6.8, 0),
		CastShadow = false,
		Parent = board,
	})

	local gui = Instance.new("SurfaceGui")
	gui.Name = "BoardSurfaceGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 42
	gui.LightInfluence = 0.25
	gui.Parent = screenPart

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(248, 251, 255)
	bg.BorderSizePixel = 0
	bg.Parent = gui

	local header = Instance.new("Frame")
	header.Size = UDim2.fromScale(1, 0.20)
	header.BackgroundColor3 = Color3.fromRGB(58, 152, 242)
	header.BorderSizePixel = 0
	header.Parent = bg

	local hTitle = Instance.new("TextLabel")
	hTitle.Size = UDim2.fromScale(0.94, 0.82)
	hTitle.Position = UDim2.fromScale(0.03, 0.09)
	hTitle.BackgroundTransparency = 1
	hTitle.Font = Enum.Font.FredokaOne
	hTitle.Text = "CLASSEMENTS DU BASTION"
	hTitle.TextColor3 = Color3.new(1, 1, 1)
	hTitle.TextStrokeColor3 = Color3.fromRGB(28, 34, 48)
	hTitle.TextStrokeTransparency = 0.2
	hTitle.TextScaled = true
	hTitle.Parent = header

	local function makeColumn(colName: string, title: string, accent: Color3, posX: number)
		local col = Instance.new("Frame")
		col.Name = colName
		col.Size = UDim2.fromScale(0.47, 0.74)
		col.Position = UDim2.fromScale(posX, 0.23)
		col.BackgroundColor3 = Color3.fromRGB(234, 242, 252)
		col.BorderSizePixel = 0
		col.Parent = bg

		local cr = Instance.new("UICorner")
		cr.CornerRadius = UDim.new(0, 10)
		cr.Parent = col

		local st = Instance.new("UIStroke")
		st.Color = Color3.fromRGB(36, 44, 62)
		st.Thickness = 2
		st.Parent = col

		local colHdr = Instance.new("TextLabel")
		colHdr.Size = UDim2.fromScale(0.94, 0.20)
		colHdr.Position = UDim2.fromScale(0.03, 0.03)
		colHdr.BackgroundColor3 = accent
		colHdr.Font = Enum.Font.FredokaOne
		colHdr.Text = title
		colHdr.TextColor3 = Color3.new(1, 1, 1)
		colHdr.TextStrokeColor3 = Color3.fromRGB(28, 34, 48)
		colHdr.TextStrokeTransparency = 0.25
		colHdr.TextScaled = true
		colHdr.Parent = col

		local cr2 = Instance.new("UICorner")
		cr2.CornerRadius = UDim.new(0, 8)
		cr2.Parent = colHdr

		local rows = Instance.new("Frame")
		rows.Name = colName .. "Rows"
		rows.Size = UDim2.fromScale(0.94, 0.73)
		rows.Position = UDim2.fromScale(0.03, 0.25)
		rows.BackgroundTransparency = 1
		rows.Parent = col

		local lay = Instance.new("UIListLayout")
		lay.Padding = UDim.new(0.02, 0)
		lay.Parent = rows

		for i = 1, 5 do
			local row = Instance.new("TextLabel")
			row.Name = "Row_" .. tostring(i)
			row.Size = UDim2.fromScale(1, 0.18)
			row.BackgroundTransparency = 1
			row.Font = Enum.Font.FredokaOne
			row.Text = string.format("#%d  ---", i)
			row.TextColor3 = Color3.fromRGB(40, 48, 66)
			row.TextXAlignment = Enum.TextXAlignment.Left
			row.TextScaled = true
			row.Parent = rows
		end
	end

	makeColumn("Endless", "RECORD INFINI", Color3.fromRGB(156, 78, 224), 0.02)
	makeColumn("Daily", "DÉFI DU JOUR", Color3.fromRGB(238, 152, 32), 0.51)

	board.WorldPivot = cf
end

-- Ile flottante principale (surface d'herbe a Y = 0, bordure terre, roche effilee)
local function buildFloatingIsland(parent: Folder)
	local r = GameConfig.MATCH.IslandRadius
	local mapCfg = GameConfig.MAP

	local topDeck = makePart({
		Name = "PlacementGround",
		Size = Vector3.new(3.6, r * 2, r * 2),
		Color = mapCfg.GrassColor,
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(0, -1.8, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Parent = parent,
	})
	topDeck:SetAttribute("IsPlacementSurface", true)

	makePart({
		Name = "RimDirt",
		Size = Vector3.new(4.4, r * 1.94, r * 1.94),
		Color = mapCfg.DirtColor,
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(0, -5.6, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Parent = parent,
	})

	local underLayers = {
		{ Depth = 11.2, Height = 7.2, Ratio = 0.80, Shade = 0.00 },
		{ Depth = 19.0, Height = 8.4, Ratio = 0.58, Shade = 0.14 },
		{ Depth = 27.2, Height = 8.0, Ratio = 0.34, Shade = 0.28 },
	}
	for i, l in ipairs(underLayers) do
		makePart({
			Name = "UnderRock_" .. tostring(i),
			Size = Vector3.new(l.Height, r * 2 * l.Ratio, r * 2 * l.Ratio),
			Color = mapCfg.RockColor:Lerp(Color3.fromRGB(64, 70, 86), l.Shade),
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(0, -l.Depth, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Parent = parent,
		})
	end
end

-- Chemin de terre beige lisible avec virages arrondis et petites pierres de bordure
local function buildEnemyPath(parent: Folder)
	local pathFolder = Instance.new("Folder")
	pathFolder.Name = "EnemyPath"
	pathFolder.Parent = parent

	local wps = GameConfig.MAP.Waypoints
	local pathColor = GameConfig.MAP.PathColor
	local pathInner = Color3.fromRGB(218, 188, 132)
	local curbColor = Color3.fromRGB(184, 180, 172)
	local pathWidth = GameConfig.MATCH.PathHalfWidth * 2

	for i = 1, #wps - 1 do
		local a = wps[i]
		local b = wps[i + 1]
		local delta = b - a
		local len = delta.Magnitude
		local mid = (a + b) * 0.5
		local cf = CFrame.lookAt(mid, b)

		makePart({
			Name = "PathSeg_" .. tostring(i),
			Size = Vector3.new(pathWidth, 0.28, len),
			Color = pathColor,
			CFrame = cf * CFrame.new(0, 0.14, 0),
			CanCollide = false,
			CastShadow = false,
			Parent = pathFolder,
		})

		-- Bande centrale terre douce + petites pierres de bordure espacees
		local steps = math.max(2, math.floor(len / 9))
		for s = 1, steps - 1 do
			local t = s / steps
			local p = a:Lerp(b, t)
			local sCF = CFrame.lookAt(p, b)

			makePart({
				Name = "PathStone_" .. tostring(i) .. "_" .. tostring(s),
				Size = Vector3.new(2.4, 0.16, 1.8),
				Color = pathInner,
				CFrame = sCF * CFrame.new((s % 2 == 0 and 1.1 or -1.1), 0.24, 0),
				CanCollide = false,
				CastShadow = false,
				Parent = pathFolder,
			})

			for _, side in ipairs({ -pathWidth * 0.5 - 0.45, pathWidth * 0.5 + 0.45 }) do
				makePart({
					Name = "PathCurb",
					Size = Vector3.new(0.9, 0.42, 1.7),
					Color = curbColor,
					CFrame = sCF * CFrame.new(side, 0.21, 0),
					CanCollide = false,
					CastShadow = false,
					Parent = pathFolder,
				})
			end
		end
	end

	-- Disques ronds a chaque virage pour des courbes propres sans cassure
	for i, wp in ipairs(wps) do
		makePart({
			Name = "PathCorner_" .. tostring(i),
			Size = Vector3.new(0.28, pathWidth, pathWidth),
			Color = pathColor,
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(wp + Vector3.new(0, 0.14, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			CanCollide = false,
			CastShadow = false,
			Parent = pathFolder,
		})
	end
end

-- 16 socles de pierre pour poser les tours le long des virages
local function buildTowerPads(parent: Folder)
	local padsFolder = Instance.new("Folder")
	padsFolder.Name = "TowerPads"
	padsFolder.Parent = parent

	for i, pos in ipairs(GameConfig.MAP.TowerPads) do
		local padModel = Instance.new("Model")
		padModel.Name = "Pad_" .. tostring(i)
		padModel:SetAttribute("IsTowerPad", true)
		padModel:SetAttribute("PadIndex", i)
		padModel.Parent = padsFolder

		local outer = makePart({
			Name = "StoneOuter",
			Size = Vector3.new(0.46, 7.6, 7.6),
			Color = Color3.fromRGB(168, 174, 186),
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(pos + Vector3.new(0, 0.23, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			CanCollide = false,
			CastShadow = false,
			Parent = padModel,
		})
		outer:SetAttribute("IsTowerPad", true)
		outer:SetAttribute("PadIndex", i)
		padModel.PrimaryPart = outer

		makePart({
			Name = "StoneInner",
			Size = Vector3.new(0.52, 5.8, 5.8),
			Color = Color3.fromRGB(206, 212, 220),
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(pos + Vector3.new(0, 0.26, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			CanCollide = false,
			CastShadow = false,
			Parent = padModel,
		})

		-- 4 petits galets d'angle pour souligner le socle
		for c = 1, 4 do
			local ang = math.rad(c * 90 + 45)
			makePart({
				Name = "RimPebble_" .. tostring(c),
				Size = Vector3.new(1.0, 0.52, 1.0),
				Color = Color3.fromRGB(142, 148, 162),
				CFrame = CFrame.new(pos + Vector3.new(math.cos(ang) * 3.65, 0.26, math.sin(ang) * 3.65))
					* CFrame.Angles(0, ang, 0),
				CanCollide = false,
				CastShadow = false,
				Parent = padModel,
			})
		end

		padModel.WorldPivot = CFrame.new(pos)
	end
end

-- Place du spawn decoree pres du Chateau avec SpawnLocation INVISIBLE oriente vers le champ de bataille
local function buildSpawnPlaza(parent: Folder)
	local pos = GameConfig.MAP.SpawnPosition
	local plazaColor = GameConfig.MAP.PathColor

	makePart({
		Name = "SpawnPlaza",
		Size = Vector3.new(0.32, 14, 14),
		Color = plazaColor,
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(pos + Vector3.new(0, 0.16, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		CanCollide = false,
		CastShadow = false,
		Parent = parent,
	})

	for i = 1, 8 do
		local ang = math.rad(i * 45)
		makePart({
			Name = "PlazaCurb_" .. tostring(i),
			Size = Vector3.new(1.8, 0.40, 1.0),
			Color = Color3.fromRGB(188, 186, 178),
			CFrame = CFrame.new(pos + Vector3.new(math.cos(ang) * 7.3, 0.20, math.sin(ang) * 7.3))
				* CFrame.Angles(0, -ang + math.rad(90), 0),
			CanCollide = false,
			CastShadow = false,
			Parent = parent,
		})
	end

	local spawnPad = Instance.new("SpawnLocation")
	spawnPad.Name = "BastionSpawn"
	spawnPad.Size = Vector3.new(7, 1, 7)
	spawnPad.CFrame = CFrame.lookAt(pos + Vector3.new(0, 0.5, 0), Vector3.new(0, 0.5, -4))
	spawnPad.Anchored = true
	spawnPad.CanCollide = false
	spawnPad.Transparency = 1
	spawnPad.CastShadow = false
	spawnPad.Duration = 0
	spawnPad.Parent = parent
	for _, child in ipairs(spawnPad:GetChildren()) do
		if child:IsA("Decal") then
			child:Destroy()
		end
	end
end

-- Cloture en bois rustique
local function buildFenceRun(parent: Instance, fromPos: Vector3, toPos: Vector3)
	local wood = Color3.fromRGB(154, 108, 68)
	local woodLight = Color3.fromRGB(178, 130, 84)
	local delta = toPos - fromPos
	local len = delta.Magnitude
	if len < 2 then
		return
	end
	local cf = CFrame.lookAt((fromPos + toPos) * 0.5, toPos)
	local postCount = math.max(2, math.floor(len / 5.5) + 1)

	for i = 0, postCount - 1 do
		local t = i / (postCount - 1)
		local p = fromPos:Lerp(toPos, t)
		makePart({
			Name = "FencePost",
			Size = Vector3.new(0.55, 2.5, 0.55),
			Color = wood,
			CFrame = CFrame.new(p + Vector3.new(0, 1.25, 0)),
			CastShadow = false,
			Parent = parent,
		})
	end

	for _, railY in ipairs({ 0.9, 1.85 }) do
		makePart({
			Name = "FenceRail",
			Size = Vector3.new(0.26, 0.30, len),
			Color = woodLight,
			CFrame = cf * CFrame.new(0, railY, 0),
			CastShadow = false,
			Parent = parent,
		})
	end
end

-- Mare lumineuse dans le coin sud-ouest
local function buildMeadowPond(parent: Folder, pos: Vector3)
	local pond = Instance.new("Folder")
	pond.Name = "MeadowPond"
	pond.Parent = parent

	makePart({
		Name = "PondBank",
		Size = Vector3.new(0.42, 20.0, 16.0),
		Color = Color3.fromRGB(216, 196, 154),
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(pos + Vector3.new(0, 0.21, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		CanCollide = false,
		CastShadow = false,
		Parent = pond,
	})
	makePart({
		Name = "PondWater",
		Size = Vector3.new(0.52, 17.2, 13.4),
		Color = Color3.fromRGB(78, 188, 226),
		Material = Enum.Material.Glass,
		Transparency = 0.22,
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(pos + Vector3.new(0, 0.30, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		CanCollide = false,
		CastShadow = false,
		Parent = pond,
	})

	local pads = {
		Vector3.new(-2.8, 0.6, 1.4),
		Vector3.new(2.5, 0.6, -1.8),
		Vector3.new(0.5, 0.6, 2.8),
	}
	for i, off in ipairs(pads) do
		makePart({
			Name = "LilyPad_" .. tostring(i),
			Size = Vector3.new(0.18, 2.1, 2.1),
			Color = Color3.fromRGB(82, 176, 84),
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(pos + off) * CFrame.Angles(0, 0, math.rad(90)),
			CanCollide = false,
			CastShadow = false,
			Parent = pond,
		})
	end
end

-- Ilots flottants a l'horizon (profondeur panoramique style CrystalRush)
local function buildHorizonIslets(parent: Folder)
	local horizon = Instance.new("Folder")
	horizon.Name = "HorizonIslets"
	horizon.Parent = parent

	local islets = {
		{ Pos = Vector3.new(-165, 22, -75), Radius = 24, TopCol = Color3.fromRGB(122, 188, 86), HasTree = true },
		{ Pos = Vector3.new(172, 28, -88), Radius = 28, TopCol = Color3.fromRGB(122, 188, 86), HasTree = true },
		{ Pos = Vector3.new(-152, 34, 82), Radius = 22, TopCol = Color3.fromRGB(118, 186, 84), HasTree = true },
		{ Pos = Vector3.new(164, 24, 96), Radius = 25, TopCol = Color3.fromRGB(118, 186, 84), HasTree = true },
		{ Pos = Vector3.new(-72, 42, -185), Radius = 30, TopCol = Color3.fromRGB(130, 194, 92), HasTree = false },
		{ Pos = Vector3.new(88, 38, -195), Radius = 26, TopCol = Color3.fromRGB(130, 194, 92), HasTree = true },
	}

	for i, isl in ipairs(islets) do
		makePart({
			Name = "HorizonTop_" .. tostring(i),
			Size = Vector3.new(3.6, isl.Radius * 2, isl.Radius * 2),
			Color = isl.TopCol,
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(isl.Pos) * CFrame.Angles(0, 0, math.rad(90)),
			CanCollide = false,
			CastShadow = false,
			Parent = horizon,
		})
		makePart({
			Name = "HorizonRock_" .. tostring(i),
			Size = Vector3.new(14.0, isl.Radius * 1.45, isl.Radius * 1.45),
			Color = Color3.fromRGB(146, 152, 168),
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(isl.Pos - Vector3.new(0, 8.6, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			CanCollide = false,
			CastShadow = false,
			Parent = horizon,
		})
		if isl.HasTree then
			local t = AssetLoader.CreateTreeRound(1.15, Color3.fromRGB(102, 188, 86))
			t:PivotTo(CFrame.new(isl.Pos + Vector3.new(0, 1.8, 0)) * CFrame.Angles(0, math.rad(i * 55), 0))
			t.Parent = horizon
		else
			local r = AssetLoader.CreateRockLarge(1.6, Color3.fromRGB(150, 156, 170))
			r:PivotTo(CFrame.new(isl.Pos + Vector3.new(0, 1.8, 0)) * CFrame.Angles(0, math.rad(i * 40), 0))
			r.Parent = horizon
		end
	end
end

local function populateMapFolder(mapFolder: Folder)
	for _, child in ipairs(Workspace:GetChildren()) do
		if child:IsA("SpawnLocation") or child.Name == "Baseplate" or child.Name == "StarBastionMap" then
			child:Destroy()
		end
	end

	buildFloatingIsland(mapFolder)
	buildEnemyPath(mapFolder)
	buildTowerPads(mapFolder)
	buildSpawnPlaza(mapFolder)
	buildLeaderboardBoard(mapFolder)
	buildMeadowPond(mapFolder, GameConfig.MAP.PondPosition)

	-- Portail ennemi au debut du chemin (oriente vers le 2e waypoint)
	local wps = GameConfig.MAP.Waypoints
	local portalModel = AssetLoader.CreateEnemyPortalModel()
	portalModel.Name = "EnemyPortal"
	portalModel:PivotTo(CFrame.lookAt(wps[1], wps[2]))
	portalModel.Parent = mapFolder
	if portalModel.PrimaryPart then
		local pCF, pSize = portalModel:GetBoundingBox()
		local pOffsetY = (pCF.Position.Y + pSize.Y * 0.5) - portalModel.PrimaryPart.Position.Y + 2.4
		addLandmarkSign(
			portalModel.PrimaryPart,
			"PortalSign",
			"PORTAIL ENNEMI",
			"Départ des vagues",
			Color3.fromRGB(156, 78, 224),
			pOffsetY
		)
	end

	-- Chateau a defendre a la fin du chemin (porte tournee vers l'arrivee des ennemis)
	local castlePos = GameConfig.MAP.CastlePosition
	local castleModel = AssetLoader.CreateCastleModel()
	castleModel.Name = "Castle"
	castleModel:PivotTo(CFrame.lookAt(castlePos, Vector3.new(wps[#wps].X, 0, wps[#wps].Z)))
	castleModel.Parent = mapFolder
	if castleModel.PrimaryPart then
		local cCF, cSize = castleModel:GetBoundingBox()
		local cOffsetY = (cCF.Position.Y + cSize.Y * 0.5) - castleModel.PrimaryPart.Position.Y + 2.6
		addLandmarkSign(
			castleModel.PrimaryPart,
			"CastleSign",
			"CHÂTEAU",
			string.format("%d / %d PV", GameConfig.MATCH.BaseHealth, GameConfig.MATCH.BaseHealth),
			Color3.fromRGB(58, 152, 242),
			cOffsetY
		)
	end

	-- Clotures rustiques encadrant la place du spawn et la prairie
	local decorFolder = Instance.new("Folder")
	decorFolder.Name = "Decor"
	decorFolder.Parent = mapFolder

	buildFenceRun(decorFolder, Vector3.new(-22, 0, 68), Vector3.new(-10, 0, 74))
	buildFenceRun(decorFolder, Vector3.new(10, 0, 74), Vector3.new(24, 0, 68))
	buildFenceRun(decorFolder, Vector3.new(-74, 0, -4), Vector3.new(-74, 0, 14))
	buildFenceRun(decorFolder, Vector3.new(-20, 0, -70), Vector3.new(16, 0, -70))

	-- Arbres ronds varies (0.85 a 1.25) en peripherie, tous hors du chemin et des socles
	local treeSpots = {
		{ Pos = Vector3.new(-72, 0, -14), Scale = 1.15, Rot = 20 },
		{ Pos = Vector3.new(-70, 0, 12), Scale = 0.94, Rot = 75 },
		{ Pos = Vector3.new(-58, 0, -56), Scale = 1.06, Rot = 135 },
		{ Pos = Vector3.new(-32, 0, -68), Scale = 1.20, Rot = 40 },
		{ Pos = Vector3.new(0, 0, -72), Scale = 1.12, Rot = 190 },
		{ Pos = Vector3.new(32, 0, -68), Scale = 0.92, Rot = 250 },
		{ Pos = Vector3.new(62, 0, -52), Scale = 1.18, Rot = 15 },
		{ Pos = Vector3.new(76, 0, -34), Scale = 0.88, Rot = 110 },
		{ Pos = Vector3.new(74, 0, 46), Scale = 1.04, Rot = 305 },
		{ Pos = Vector3.new(42, 0, 62), Scale = 1.15, Rot = 55 },
		{ Pos = Vector3.new(22, 0, 74), Scale = 0.90, Rot = 165 },
		{ Pos = Vector3.new(-24, 0, 74), Scale = 1.08, Rot = 225 },
		{ Pos = Vector3.new(-42, 0, 64), Scale = 0.96, Rot = 35 },
		{ Pos = Vector3.new(-76, 0, 28), Scale = 1.10, Rot = 145 },
	}
	for _, ts in ipairs(treeSpots) do
		local tree = AssetLoader.CreateTreeRound(ts.Scale, Color3.fromRGB(98, 192, 74))
		tree:PivotTo(CFrame.new(ts.Pos) * CFrame.Angles(0, math.rad(ts.Rot), 0))
		tree.Parent = decorFolder
	end

	-- Rochers mousseux (RockLarge) hors du chemin
	local rockSpots = {
		{ Pos = Vector3.new(-68, 0, -48), Scale = 1.10, Rot = 25 },
		{ Pos = Vector3.new(-10, 0, -66), Scale = 0.92, Rot = 120 },
		{ Pos = Vector3.new(52, 0, -58), Scale = 1.15, Rot = 65 },
		{ Pos = Vector3.new(76, 0, 22), Scale = 0.98, Rot = 205 },
		{ Pos = Vector3.new(-66, 0, 50), Scale = 0.88, Rot = 155 },
		{ Pos = Vector3.new(30, 0, 68), Scale = 1.04, Rot = 310 },
	}
	for _, rs in ipairs(rockSpots) do
		local rock = AssetLoader.CreateRockLarge(rs.Scale, GameConfig.MAP.RockColor)
		rock:PivotTo(CFrame.new(rs.Pos) * CFrame.Angles(0, math.rad(rs.Rot), 0))
		rock.Parent = decorFolder
	end

	-- Buissons fleuris pres de la place et des bordures
	local bushSpots = {
		{ Pos = Vector3.new(-15, 0, 56), Scale = 0.95, Col = Color3.fromRGB(252, 126, 174) },
		{ Pos = Vector3.new(15, 0, 56), Scale = 1.05, Col = Color3.fromRGB(255, 204, 72) },
		{ Pos = Vector3.new(-14, 0, 44), Scale = 0.88, Col = Color3.fromRGB(96, 192, 255) },
		{ Pos = Vector3.new(14, 0, 44), Scale = 0.92, Col = Color3.fromRGB(252, 126, 174) },
		{ Pos = Vector3.new(24, 0, 52), Scale = 1.08, Col = Color3.fromRGB(255, 204, 72) },
		{ Pos = Vector3.new(-42, 0, 26), Scale = 0.94, Col = Color3.fromRGB(96, 192, 255) },
		{ Pos = Vector3.new(-54, 0, -14), Scale = 1.02, Col = Color3.fromRGB(252, 126, 174) },
		{ Pos = Vector3.new(54, 0, -40), Scale = 0.96, Col = Color3.fromRGB(255, 204, 72) },
	}
	for i, bs in ipairs(bushSpots) do
		local bush = AssetLoader.CreateBushFlower(bs.Scale, bs.Col)
		bush:PivotTo(CFrame.new(bs.Pos) * CFrame.Angles(0, math.rad(i * 47), 0))
		bush.Parent = decorFolder
	end

	buildHorizonIslets(mapFolder)
end

-- Point d'entree Edit-mode et Runtime :
-- Cree un Folder nomme "Map" ; si Workspace.Map existe deja au lancement, on le reutilise tel quel.
function MapBuilder.Build(parent: Instance?): Instance
	configureLighting()

	local isRunning = RunService:IsRunning()

	if parent == nil or parent == Workspace then
		local existing = Workspace:FindFirstChild("Map")
		if existing and #existing:GetChildren() > 0 then
			if isRunning then
				-- Si la carte vient d'un Map.rbxm anterieur sans panneau 3D, on l'ajoute proprement
				if existing:IsA("Folder") and not existing:FindFirstChild("LeaderboardBoard") then
					buildLeaderboardBoard(existing)
				end
				return existing
			end
			existing:Destroy()
		elseif existing then
			existing:Destroy()
		end

		local mapFolder = Instance.new("Folder")
		mapFolder.Name = "Map"
		mapFolder.Parent = Workspace
		populateMapFolder(mapFolder)
		return mapFolder
	end

	if isRunning and #parent:GetChildren() > 0 then
		return parent
	end

	local targetFolder: Folder
	if parent:IsA("Folder") and parent.Name == "Map" then
		parent:ClearAllChildren()
		targetFolder = parent
	else
		local existing = parent:FindFirstChild("Map")
		if existing then
			existing:Destroy()
		end
		targetFolder = Instance.new("Folder")
		targetFolder.Name = "Map"
		targetFolder.Parent = parent
	end

	populateMapFolder(targetFolder)
	return targetFolder
end

return MapBuilder
