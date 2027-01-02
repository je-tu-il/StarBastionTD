--!strict
-- ReplicatedStorage/Modules/AssetLoader.luau
-- Charge les modeles 3D depuis ReplicatedStorage.Assets.<Nom> (pivot au sol)
-- avec replis proceduraux style jouet SmoothPlastic (aucune grande surface Neon)
-- et un warn unique par modele absent.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AssetLoader = {}

local warnedMissing: { [string]: boolean } = {}

local function getAssetsFolder(): Folder?
	local folder = ReplicatedStorage:FindFirstChild("Assets")
	if folder and folder:IsA("Folder") then
		return folder
	end
	return nil
end

local function makePart(props: {
	Name: string,
	Size: Vector3,
	Color: Color3,
	Material: Enum.Material?,
	Shape: Enum.PartType?,
	CFrame: CFrame?,
	Anchored: boolean?,
	CanCollide: boolean?,
	CastShadow: boolean?,
	Transparency: number?,
	Reflectance: number?,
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
	p.Anchored = if props.Anchored ~= nil then props.Anchored else true
	p.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	p.CastShadow = if props.CastShadow ~= nil then props.CastShadow else true
	p.Transparency = props.Transparency or 0
	if props.Reflectance then
		p.Reflectance = props.Reflectance
	end
	if props.CFrame then
		p.CFrame = props.CFrame
	end
	if props.Parent then
		p.Parent = props.Parent
	end
	return p
end

local function makeWedge(props: {
	Name: string,
	Size: Vector3,
	Color: Color3,
	Material: Enum.Material?,
	CFrame: CFrame?,
	Anchored: boolean?,
	CanCollide: boolean?,
	CastShadow: boolean?,
	Parent: Instance?,
}): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = props.Name
	w.Size = props.Size
	w.Color = props.Color
	w.Material = props.Material or Enum.Material.SmoothPlastic
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.Anchored = if props.Anchored ~= nil then props.Anchored else true
	w.CanCollide = if props.CanCollide ~= nil then props.CanCollide else false
	w.CastShadow = if props.CastShadow ~= nil then props.CastShadow else false
	if props.CFrame then
		w.CFrame = props.CFrame
	end
	if props.Parent then
		w.Parent = props.Parent
	end
	return w
end

local function wrapClonedAsset(template: Instance, targetHeight: number, anchored: boolean, canCollide: boolean): Model
	local model = Instance.new("Model")
	model.Name = template.Name

	local clone = template:Clone()
	if clone:IsA("Model") then
		for _, child in ipairs(clone:GetChildren()) do
			child.Parent = model
		end
		clone:Destroy()
	else
		clone.Parent = model
	end

	local hasPart = false
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Anchored = anchored
			desc.CanCollide = canCollide
			if desc:IsA("MeshPart") then
				if desc.TextureID ~= "" or desc:FindFirstChildOfClass("SurfaceAppearance") ~= nil then
					desc.Color = Color3.new(1, 1, 1)
				end
			end
			hasPart = true
		end
	end

	if hasPart then
		local _, bboxSize = model:GetBoundingBox()
		local height = math.max(bboxSize.Y, 0.01)
		if targetHeight > 0 then
			model:ScaleTo(targetHeight / height)
		end
		local pivotCF, newSize = model:GetBoundingBox()
		-- Les modeles glTF importes font face a +Z ; on tourne le pivot de 180 deg vers -Z (convention CFrame.lookAt)
		-- et on place PivotOffset au sol (-newSize.Y/2) pour que le modele repose entierement sur Y = 0.
		local orientedCF = CFrame.new(pivotCF.Position) * CFrame.Angles(0, math.pi, 0)
		local anchor = makePart({
			Name = "RootAnchor",
			Size = Vector3.new(math.max(1.5, newSize.X), math.max(1.5, newSize.Y), math.max(1.5, newSize.Z)),
			Color = Color3.new(1, 1, 1),
			CFrame = orientedCF,
			Anchored = anchored,
			CanCollide = false,
			CastShadow = false,
			Transparency = 1,
			Parent = model,
		})
		anchor.PivotOffset = CFrame.new(0, -newSize.Y * 0.5, 0)
		model.PrimaryPart = anchor
		model.WorldPivot = anchor:GetPivot()
	end

	return model
end

-- Place le pivot d'un repli procedural exactement a l'origine (0, 0, 0) orientee -Z, meme avec PrimaryPart
local function finalizeGroundPivot(model: Model)
	local primary = model.PrimaryPart
	if primary then
		primary.PivotOffset = primary.CFrame:Inverse()
	end
	model.WorldPivot = CFrame.new(0, 0, 0)
end

function AssetLoader.TryCloneAsset(
	modelName: string?,
	targetHeight: number,
	anchored: boolean?,
	canCollide: boolean?
): Model?
	if not modelName or modelName == "" then
		return nil
	end
	local folder = getAssetsFolder()
	local template = if folder then folder:FindFirstChild(modelName) else nil
	if template then
		return wrapClonedAsset(
			template,
			targetHeight,
			if anchored ~= nil then anchored else true,
			if canCollide ~= nil then canCollide else false
		)
	end
	if not warnedMissing[modelName] then
		warnedMissing[modelName] = true
		warn("[AssetLoader] Modele absent dans ReplicatedStorage.Assets : " .. modelName .. " (repli procedural utilise)")
	end
	return nil
end

-- === 8 TOURS (Laser, Givre, Mortier, Tesla + Sniper, Poison, Ferme, Etendard) ===
function AssetLoader.CreateTowerModel(attackKind: string, level: number, modelName: string?): Model
	local lvl = math.clamp(level, 1, 4)
	local scale = 1.0 + (lvl - 1) * 0.06
	local targetH = if attackKind == "Mortar" then 6.0 elseif attackKind == "Laser" then 7.0 else 8.0

	-- Les 4 nouvelles tours (Sniper, Poison, Farm, Banner) sont procedurales sauf si un modele existe deja dans Assets
	local isProceduralFirst = attackKind == "Sniper" or attackKind == "Poison" or attackKind == "Farm" or attackKind == "Banner"
	if not isProceduralFirst then
		local custom = AssetLoader.TryCloneAsset(modelName, targetH * scale, true, false)
		if custom then
			return custom
		end
	elseif modelName and modelName ~= "" then
		local folder = getAssetsFolder()
		local template = if folder then folder:FindFirstChild(modelName) else nil
		if template then
			return wrapClonedAsset(template, targetH * scale, true, false)
		end
	end

	local model = Instance.new("Model")
	model.Name = modelName or ("Tower_" .. attackKind)

	local stoneLight = Color3.fromRGB(224, 228, 236)
	local stoneMid = Color3.fromRGB(162, 170, 184)

	-- Socle rond propre
	local base = makePart({
		Name = "Base",
		Size = Vector3.new(1.1 * scale, 5.0 * scale, 5.0 * scale),
		Color = stoneMid,
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(0, 0.55 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)),
		CanCollide = false,
		Parent = model,
	})
	model.PrimaryPart = base

	makePart({
		Name = "BaseTop",
		Size = Vector3.new(0.55 * scale, 4.1 * scale, 4.1 * scale),
		Color = stoneLight,
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(0, 1.35 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)),
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})

	if attackKind == "Laser" then
		-- Tourelle jouet blanche et bleue avec lentille verre bleu
		makePart({
			Name = "Pedestal",
			Size = Vector3.new(1.9 * scale, 2.4 * scale, 2.4 * scale),
			Color = Color3.fromRGB(242, 246, 252),
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(0, 2.45 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)),
			CanCollide = false,
			Parent = model,
		})
		makePart({
			Name = "HeadBody",
			Size = Vector3.new(2.9 * scale, 2.3 * scale, 3.2 * scale),
			Color = Color3.fromRGB(246, 250, 255),
			CFrame = CFrame.new(0, 4.35 * scale, 0.1 * scale),
			CanCollide = false,
			Parent = model,
		})
		makePart({
			Name = "BlueCap",
			Size = Vector3.new(3.05 * scale, 0.7 * scale, 2.6 * scale),
			Color = Color3.fromRGB(52, 152, 242),
			CFrame = CFrame.new(0, 5.55 * scale, 0.2 * scale),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
		makePart({
			Name = "BarrelHousing",
			Size = Vector3.new(2.6 * scale, 1.15 * scale, 1.15 * scale),
			Color = Color3.fromRGB(58, 158, 246),
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(0, 4.45 * scale, -2.0 * scale) * CFrame.Angles(0, math.rad(90), 0),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
		makePart({
			Name = "LensTip",
			Size = Vector3.new(0.85 * scale, 0.85 * scale, 0.85 * scale),
			Color = Color3.fromRGB(118, 212, 255),
			Material = Enum.Material.Glass,
			Shape = Enum.PartType.Ball,
			CFrame = CFrame.new(0, 4.45 * scale, -3.2 * scale),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})

	elseif attackKind == "Frost" then
		-- Tour de givre : cristal bleu clair facette sur socle pierre blanche
		local iceMain = Color3.fromRGB(122, 212, 252)
		local iceLight = Color3.fromRGB(204, 240, 255)
		makePart({
			Name = "IcePedestal",
			Size = Vector3.new(1.2 * scale, 3.2 * scale, 3.2 * scale),
			Color = Color3.fromRGB(240, 246, 254),
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(0, 2.0 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)),
			CanCollide = false,
			Parent = model,
		})
		makePart({
			Name = "MainCrystal",
			Size = Vector3.new(2.1 * scale, 4.4 * scale, 2.1 * scale),
			Color = iceMain,
			Reflectance = 0.2,
			CFrame = CFrame.new(0, 4.5 * scale, 0) * CFrame.Angles(0, math.rad(45), 0),
			CanCollide = false,
			Parent = model,
		})
		makeWedge({
			Name = "CrystalCrown",
			Size = Vector3.new(1.8 * scale, 1.5 * scale, 1.8 * scale),
			Color = iceLight,
			CFrame = CFrame.new(0, 7.2 * scale, 0) * CFrame.Angles(0, math.rad(45), 0),
			Parent = model,
		})
		for i = 1, 3 do
			local ang = math.rad(i * 120)
			makePart({
				Name = "SideIce_" .. tostring(i),
				Size = Vector3.new(1.0 * scale, 2.6 * scale, 1.0 * scale),
				Color = iceLight,
				Reflectance = 0.15,
				CFrame = CFrame.new(math.cos(ang) * 1.25 * scale, 3.1 * scale, math.sin(ang) * 1.25 * scale)
					* CFrame.Angles(math.rad(14), -ang, math.rad(14)),
				CanCollide = false,
				CastShadow = false,
				Parent = model,
			})
		end

	elseif attackKind == "Mortar" then
		-- Canon mortier trapu orange et gris fonce pointe vers le haut
		local darkGrey = Color3.fromRGB(78, 86, 102)
		local orange = Color3.fromRGB(246, 138, 42)
		makePart({
			Name = "Carriage",
			Size = Vector3.new(3.2 * scale, 1.8 * scale, 3.0 * scale),
			Color = darkGrey,
			CFrame = CFrame.new(0, 2.35 * scale, 0.2 * scale),
			CanCollide = false,
			Parent = model,
		})
		for _, side in ipairs({ -1.75, 1.75 }) do
			makePart({
				Name = "Wheel",
				Size = Vector3.new(0.45 * scale, 1.7 * scale, 1.7 * scale),
				Color = Color3.fromRGB(142, 96, 56),
				Shape = Enum.PartType.Cylinder,
				CFrame = CFrame.new(side * scale, 2.1 * scale, 0.2 * scale),
				CanCollide = false,
				CastShadow = false,
				Parent = model,
			})
		end
		makePart({
			Name = "Barrel",
			Size = Vector3.new(3.7 * scale, 2.1 * scale, 2.1 * scale),
			Color = orange,
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(0, 3.9 * scale, -0.45 * scale) * CFrame.Angles(0, math.rad(90), math.rad(48)),
			CanCollide = false,
			Parent = model,
		})
		makePart({
			Name = "BarrelRim",
			Size = Vector3.new(0.55 * scale, 2.4 * scale, 2.4 * scale),
			Color = darkGrey,
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(0, 5.1 * scale, -1.55 * scale) * CFrame.Angles(0, math.rad(90), math.rad(48)),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})

	elseif attackKind == "Sniper" then
		-- Tour de guet Sniper : piliers en bois, plateforme ronde, tourelle vert foret et long canon a lunette laiton
		local wood = Color3.fromRGB(148, 102, 62)
		local forest = Color3.fromRGB(64, 146, 84)
		local forestDark = Color3.fromRGB(46, 108, 64)
		local brass = Color3.fromRGB(238, 198, 76)
		local gunmetal = Color3.fromRGB(74, 82, 98)

		for i = 1, 4 do
			local ang = math.rad(i * 90 + 45)
			makePart({
				Name = "Leg_" .. tostring(i),
				Size = Vector3.new(3.6 * scale, 0.55 * scale, 0.55 * scale),
				Color = wood,
				Shape = Enum.PartType.Cylinder,
				CFrame = CFrame.new(math.cos(ang) * 1.4 * scale, 2.9 * scale, math.sin(ang) * 1.4 * scale)
					* CFrame.Angles(0, 0, math.rad(90)),
				CanCollide = false,
				Parent = model,
			})
		end
		makePart({
			Name = "Deck",
			Size = Vector3.new(0.65 * scale, 4.4 * scale, 4.4 * scale),
			Color = wood,
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(0, 4.8 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)),
			CanCollide = false,
			Parent = model,
		})
		makePart({
			Name = "TurretDome",
			Size = Vector3.new(2.7 * scale, 2.2 * scale, 2.7 * scale),
			Color = forest,
			Shape = Enum.PartType.Ball,
			CFrame = CFrame.new(0, 5.95 * scale, 0.1 * scale),
			CanCollide = false,
			Parent = model,
		})
		makePart({
			Name = "CamoRing",
			Size = Vector3.new(0.5 * scale, 3.3 * scale, 3.3 * scale),
			Color = forestDark,
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(0, 5.3 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
		makePart({
			Name = "LongBarrel",
			Size = Vector3.new(4.9 * scale, 0.58 * scale, 0.58 * scale),
			Color = gunmetal,
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(0, 6.05 * scale, -2.85 * scale) * CFrame.Angles(0, math.rad(90), 0),
			CanCollide = false,
			Parent = model,
		})
		makePart({
			Name = "MuzzleBrake",
			Size = Vector3.new(0.85 * scale, 0.88 * scale, 0.88 * scale),
			Color = brass,
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(0, 6.05 * scale, -5.25 * scale) * CFrame.Angles(0, math.rad(90), 0),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
		makePart({
			Name = "Scope",
			Size = Vector3.new(1.8 * scale, 0.52 * scale, 0.52 * scale),
			Color = brass,
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(0, 6.75 * scale, -1.3 * scale) * CFrame.Angles(0, math.rad(90), 0),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})

	elseif attackKind == "Poison" then
		-- Tour Alchimiste Poison : chaudron rond violet/pierre, fiole bulle emeraude et diffuseur cuivre
		local cauldronCol = Color3.fromRGB(98, 68, 134)
		local poisonGreen = Color3.fromRGB(112, 224, 72)
		local poisonLight = Color3.fromRGB(178, 252, 128)
		local copper = Color3.fromRGB(218, 142, 62)

		makePart({
			Name = "CauldronBody",
			Size = Vector3.new(3.5 * scale, 3.0 * scale, 3.5 * scale),
			Color = cauldronCol,
			Shape = Enum.PartType.Ball,
			CFrame = CFrame.new(0, 2.9 * scale, 0),
			CanCollide = false,
			Parent = model,
		})
		makePart({
			Name = "CauldronRim",
			Size = Vector3.new(0.55 * scale, 3.1 * scale, 3.1 * scale),
			Color = copper,
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(0, 4.2 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
		makePart({
			Name = "BrewSurface",
			Size = Vector3.new(0.28 * scale, 2.5 * scale, 2.5 * scale),
			Color = poisonGreen,
			Material = Enum.Material.Glass,
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(0, 4.42 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
		-- Fiole ronde d'alchimiste au sommet + 2 petites bulles lumineuses (< 1.4 studs)
		makePart({
			Name = "FlaskSphere",
			Size = Vector3.new(2.0 * scale, 2.0 * scale, 2.0 * scale),
			Color = poisonGreen,
			Material = Enum.Material.Glass,
			Transparency = 0.18,
			Shape = Enum.PartType.Ball,
			CFrame = CFrame.new(0, 5.75 * scale, 0),
			CanCollide = false,
			Parent = model,
		})
		makePart({
			Name = "FlaskNeck",
			Size = Vector3.new(1.0 * scale, 0.85 * scale, 0.85 * scale),
			Color = copper,
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(0, 6.95 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
		for i, off in ipairs({ Vector3.new(0.7, 5.0, -0.6), Vector3.new(-0.75, 6.4, 0.5) }) do
			makePart({
				Name = "Bubble_" .. tostring(i),
				Size = Vector3.new(0.75 * scale, 0.75 * scale, 0.75 * scale),
				Color = poisonLight,
				Material = Enum.Material.Neon,
				Shape = Enum.PartType.Ball,
				CFrame = CFrame.new(off * scale),
				CanCollide = false,
				CastShadow = false,
				Parent = model,
			})
		end
		makePart({
			Name = "Nozzle",
			Size = Vector3.new(2.0 * scale, 0.78 * scale, 0.78 * scale),
			Color = copper,
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(0, 5.65 * scale, -1.65 * scale) * CFrame.Angles(0, math.rad(90), 0),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})

	elseif attackKind == "Farm" then
		-- Ferme Doree : petit moulin rond creme & toit rouge avec pales en bois et tonneau d'or
		local cream = Color3.fromRGB(246, 234, 206)
		local redRoof = Color3.fromRGB(218, 68, 68)
		local wood = Color3.fromRGB(162, 108, 62)
		local wheat = Color3.fromRGB(248, 204, 64)

		makePart({
			Name = "MillTower",
			Size = Vector3.new(4.1 * scale, 3.4 * scale, 3.4 * scale),
			Color = cream,
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(0, 3.4 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)),
			CanCollide = false,
			Parent = model,
		})
		-- Toit conique en gradins arrondis rouges
		for ti, tr in ipairs({
			{ Y = 5.8, R = 4.2, H = 0.9 },
			{ Y = 6.6, R = 3.0, H = 0.9 },
			{ Y = 7.3, R = 1.6, H = 0.8 },
		}) do
			makePart({
				Name = "MillRoof_" .. tostring(ti),
				Size = Vector3.new(tr.H * scale, tr.R * scale, tr.R * scale),
				Color = redRoof,
				Shape = Enum.PartType.Cylinder,
				CFrame = CFrame.new(0, tr.Y * scale, 0) * CFrame.Angles(0, 0, math.rad(90)),
				CanCollide = false,
				CastShadow = ti == 1,
				Parent = model,
			})
		end
		-- Moyeu et 4 pales de moulin sur la face avant
		makePart({
			Name = "SailHub",
			Size = Vector3.new(0.8 * scale, 1.0 * scale, 1.0 * scale),
			Color = wood,
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(0, 4.7 * scale, -1.9 * scale) * CFrame.Angles(0, math.rad(90), 0),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
		for i = 0, 3 do
			local ang = math.rad(i * 90 + 35)
			makePart({
				Name = "Sail_" .. tostring(i),
				Size = Vector3.new(0.72 * scale, 2.35 * scale, 0.16 * scale),
				Color = wheat,
				CFrame = CFrame.new(0, 4.7 * scale, -2.25 * scale)
					* CFrame.Angles(0, 0, ang)
					* CFrame.new(0, 1.35 * scale, 0),
				CanCollide = false,
				CastShadow = false,
				Parent = model,
			})
		end
		-- Tonneau de pieces dorees au pied du moulin
		makePart({
			Name = "GoldBarrel",
			Size = Vector3.new(1.5 * scale, 1.45 * scale, 1.45 * scale),
			Color = wood,
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(1.55 * scale, 2.0 * scale, -1.1 * scale) * CFrame.Angles(0, 0, math.rad(90)),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
		makePart({
			Name = "GoldPile",
			Size = Vector3.new(1.15 * scale, 0.75 * scale, 1.15 * scale),
			Color = wheat,
			Shape = Enum.PartType.Ball,
			CFrame = CFrame.new(1.55 * scale, 2.8 * scale, -1.1 * scale),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})

	elseif attackKind == "Banner" then
		-- Etendard Royal : colonne de pierre doree, lance haute, banniere cramoisie et 2 lanternes
		local crimson = Color3.fromRGB(228, 58, 78)
		local gold = Color3.fromRGB(252, 206, 56)
		local marble = Color3.fromRGB(244, 240, 232)

		makePart({
			Name = "Plinth",
			Size = Vector3.new(1.7 * scale, 3.0 * scale, 3.0 * scale),
			Color = marble,
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(0, 2.35 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)),
			CanCollide = false,
			Parent = model,
		})
		makePart({
			Name = "BannerPole",
			Size = Vector3.new(6.8 * scale, 0.45 * scale, 0.45 * scale),
			Color = gold,
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(0, 5.1 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)),
			CanCollide = false,
			Parent = model,
		})
		makePart({
			Name = "CrossBar",
			Size = Vector3.new(3.5 * scale, 0.35 * scale, 0.35 * scale),
			Color = gold,
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(0, 7.6 * scale, 0),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
		makePart({
			Name = "CrownOrb",
			Size = Vector3.new(1.1 * scale, 1.1 * scale, 1.1 * scale),
			Color = gold,
			Shape = Enum.PartType.Ball,
			CFrame = CFrame.new(0, 8.6 * scale, 0),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
		makePart({
			Name = "ClothMain",
			Size = Vector3.new(2.7 * scale, 3.6 * scale, 0.28 * scale),
			Color = crimson,
			CFrame = CFrame.new(0, 5.7 * scale, -0.35 * scale),
			CanCollide = false,
			Parent = model,
		})
		makePart({
			Name = "CrestEmblem",
			Size = Vector3.new(1.25 * scale, 1.25 * scale, 0.36 * scale),
			Color = gold,
			Shape = Enum.PartType.Ball,
			CFrame = CFrame.new(0, 6.0 * scale, -0.45 * scale),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
		for _, side in ipairs({ -1.75, 1.75 }) do
			makePart({
				Name = "Lantern",
				Size = Vector3.new(0.75 * scale, 0.75 * scale, 0.75 * scale),
				Color = Color3.fromRGB(255, 224, 102),
				Material = Enum.Material.Neon,
				Shape = Enum.PartType.Ball,
				CFrame = CFrame.new(side * scale, 7.15 * scale, 0),
				CanCollide = false,
				CastShadow = false,
				Parent = model,
			})
		end

	else
		-- Bobine Tesla jaune & violet avec anneaux cuivre et boule au sommet
		local purple = Color3.fromRGB(146, 78, 224)
		local copper = Color3.fromRGB(224, 148, 66)
		local yellow = Color3.fromRGB(255, 214, 64)
		makePart({
			Name = "Pylon",
			Size = Vector3.new(4.6 * scale, 1.6 * scale, 1.6 * scale),
			Color = purple,
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(0, 3.8 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)),
			CanCollide = false,
			Parent = model,
		})
		for i = 1, 3 do
			makePart({
				Name = "CopperRing_" .. tostring(i),
				Size = Vector3.new(0.42 * scale, (3.2 - i * 0.35) * scale, (3.2 - i * 0.35) * scale),
				Color = copper,
				Shape = Enum.PartType.Cylinder,
				CFrame = CFrame.new(0, (2.4 + i * 1.15) * scale, 0) * CFrame.Angles(0, 0, math.rad(90)),
				CanCollide = false,
				CastShadow = false,
				Parent = model,
			})
		end
		-- Petite sphere lumineuse < 2.2 studs
		makePart({
			Name = "TeslaOrb",
			Size = Vector3.new(1.85 * scale, 1.85 * scale, 1.85 * scale),
			Color = yellow,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			CFrame = CFrame.new(0, 6.9 * scale, 0),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
	end

	-- Couronne doree discrete pour montrer les ameliorations (Niv. 2 -> 4)
	if lvl >= 2 then
		local trimColor = if lvl == 4
			then Color3.fromRGB(255, 198, 42)
			elseif lvl == 3 then Color3.fromRGB(168, 112, 255)
			else Color3.fromRGB(92, 206, 112)
		makePart({
			Name = "UpgradeRing",
			Size = Vector3.new(0.28, 5.15 * scale, 5.15 * scale),
			Color = trimColor,
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(0, 1.15 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
	end

	finalizeGroundPivot(model)
	return model
end

-- === CHATEAU A DEFENDRE (Castle : echelle 1.3 -> hauteur 26) ===
function AssetLoader.CreateCastleModel(): Model
	local custom = AssetLoader.TryCloneAsset("Castle", 26.0, true, true)
	if custom then
		return custom
	end

	local model = Instance.new("Model")
	model.Name = "Castle"

	local wallBeige = Color3.fromRGB(224, 212, 188)
	local wallTrim = Color3.fromRGB(196, 184, 162)
	local roofBlue = Color3.fromRGB(58, 138, 224)
	local roofDark = Color3.fromRGB(44, 108, 188)
	local wood = Color3.fromRGB(132, 86, 48)
	local gold = Color3.fromRGB(250, 202, 58)

	local keep = makePart({
		Name = "KeepBody",
		Size = Vector3.new(16, 11, 14),
		Color = wallBeige,
		CFrame = CFrame.new(0, 5.5, 0),
		Parent = model,
	})
	model.PrimaryPart = keep

	-- Grande porte en bois (face avant -Z)
	makePart({
		Name = "GateArch",
		Size = Vector3.new(7.4, 7.6, 1.4),
		Color = wallTrim,
		CFrame = CFrame.new(0, 3.8, -7.1),
		Parent = model,
	})
	makePart({
		Name = "WoodenGate",
		Size = Vector3.new(5.6, 6.4, 1.0),
		Color = wood,
		CFrame = CFrame.new(0, 3.2, -7.4),
		Parent = model,
	})
	makePart({
		Name = "GateBar",
		Size = Vector3.new(5.8, 0.5, 0.35),
		Color = Color3.fromRGB(94, 100, 114),
		CFrame = CFrame.new(0, 3.3, -7.95),
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})

	-- Creneaux superieurs
	for x = -6, 6, 3 do
		makePart({
			Name = "MerlonF_" .. tostring(x),
			Size = Vector3.new(1.8, 1.8, 1.4),
			Color = wallTrim,
			CFrame = CFrame.new(x, 11.9, -6.5),
			CastShadow = false,
			Parent = model,
		})
	end

	-- 4 tours d'angle a toits bleus arrondis
	local corners = {
		Vector3.new(-8.5, 0, -7.0),
		Vector3.new(8.5, 0, -7.0),
		Vector3.new(-8.5, 0, 7.0),
		Vector3.new(8.5, 0, 7.0),
	}
	for i, cPos in ipairs(corners) do
		makePart({
			Name = "CornerTower_" .. tostring(i),
			Size = Vector3.new(14.5, 5.4, 5.4),
			Color = wallBeige,
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(cPos + Vector3.new(0, 7.25, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Parent = model,
		})
		makePart({
			Name = "TowerRim_" .. tostring(i),
			Size = Vector3.new(1.0, 6.2, 6.2),
			Color = wallTrim,
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(cPos + Vector3.new(0, 14.5, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			CastShadow = false,
			Parent = model,
		})
		-- Toit bleu en 3 gradins style jouet
		local tiers = {
			{ Y = 15.8, R = 6.2, H = 1.6, Col = roofBlue },
			{ Y = 17.4, R = 4.2, H = 1.6, Col = roofDark },
			{ Y = 18.9, R = 2.1, H = 1.5, Col = roofBlue },
		}
		for tIdx, tr in ipairs(tiers) do
			makePart({
				Name = string.format("Roof_%d_%d", i, tIdx),
				Size = Vector3.new(tr.H, tr.R, tr.R),
				Color = tr.Col,
				Shape = Enum.PartType.Cylinder,
				CFrame = CFrame.new(cPos + Vector3.new(0, tr.Y, 0)) * CFrame.Angles(0, 0, math.rad(90)),
				CastShadow = tIdx == 1,
				Parent = model,
			})
		end
	end

	-- Donjon central + drapeau dore
	makePart({
		Name = "CentralKeep",
		Size = Vector3.new(8.5, 6.0, 8.5),
		Color = wallBeige,
		CFrame = CFrame.new(0, 13.5, 1.0),
		Parent = model,
	})
	makePart({
		Name = "CentralRoof",
		Size = Vector3.new(3.2, 8.8, 8.8),
		Color = roofBlue,
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(0, 17.8, 1.0) * CFrame.Angles(0, 0, math.rad(90)),
		Parent = model,
	})
	makePart({
		Name = "FlagPole",
		Size = Vector3.new(0.35, 3.8, 0.35),
		Color = gold,
		CFrame = CFrame.new(0, 20.6, 1.0),
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})
	makePart({
		Name = "FlagBanner",
		Size = Vector3.new(2.8, 1.5, 0.2),
		Color = Color3.fromRGB(238, 72, 86),
		CFrame = CFrame.new(1.5, 21.6, 1.0),
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})

	finalizeGroundPivot(model)
	model:ScaleTo(1.3)
	return model
end

-- === PORTAIL ENNEMI (EnemyPortal agrandi -> hauteur 21) ===
function AssetLoader.CreateEnemyPortalModel(): Model
	local custom = AssetLoader.TryCloneAsset("EnemyPortal", 21.0, true, false)
	if custom then
		return custom
	end

	local model = Instance.new("Model")
	model.Name = "EnemyPortal"

	local stone = Color3.fromRGB(142, 148, 164)
	local stoneDark = Color3.fromRGB(112, 118, 136)

	local base = makePart({
		Name = "PortalPlinth",
		Size = Vector3.new(14.5, 1.4, 4.6),
		Color = stoneDark,
		CFrame = CFrame.new(0, 0.7, 0),
		CanCollide = false,
		Parent = model,
	})
	model.PrimaryPart = base

	-- Arche ronde composee de blocs de pierre
	local archBlocks = 9
	for i = 0, archBlocks - 1 do
		local ang = math.rad(i * (180 / (archBlocks - 1)))
		local x = math.cos(ang) * 5.8
		local y = 6.2 + math.sin(ang) * 6.0
		makePart({
			Name = "ArchStone_" .. tostring(i),
			Size = Vector3.new(2.4, 2.8, 3.6),
			Color = if i % 2 == 0 then stone else stoneDark,
			CFrame = CFrame.new(x, y, 0) * CFrame.Angles(0, 0, ang - math.rad(90)),
			CanCollide = false,
			Parent = model,
		})
	end
	for _, side in ipairs({ -5.8, 5.8 }) do
		makePart({
			Name = "Pillar",
			Size = Vector3.new(2.6, 5.6, 3.8),
			Color = stone,
			CFrame = CFrame.new(side, 3.6, 0),
			CanCollide = false,
			Parent = model,
		})
	end

	-- Voile violet translucide (SmoothPlastic/Glass, PAS un gros Neon)
	local swirl = makePart({
		Name = "PortalSwirl",
		Size = Vector3.new(0.8, 10.6, 10.6),
		Color = Color3.fromRGB(142, 74, 224),
		Material = Enum.Material.Glass,
		Transparency = 0.25,
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(0, 6.2, 0) * CFrame.Angles(0, math.rad(90), 0),
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})

	-- Petit coeur brillant (< 2.2 studs) + particules tourbillonnantes
	makePart({
		Name = "PortalCore",
		Size = Vector3.new(2.0, 2.0, 2.0),
		Color = Color3.fromRGB(196, 128, 255),
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Ball,
		CFrame = CFrame.new(0, 6.2, 0),
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})

	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(Color3.fromRGB(186, 114, 255), Color3.fromRGB(118, 62, 206))
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Lifetime = NumberRange.new(0.8, 1.4)
	emitter.Rate = 8
	emitter.Speed = NumberRange.new(2, 5)
	emitter.SpreadAngle = Vector2.new(45, 45)
	emitter.Parent = swirl

	finalizeGroundPivot(model)
	model:ScaleTo(1.45)
	return model
end

-- === 4 ENNEMIS DISTINCTS (EnemySlime, EnemyRunner, EnemyTank, EnemyBoss) ===
local function addCartoonEyes(parent: Instance, yPos: number, zPos: number, spacing: number, size: number)
	for _, side in ipairs({ -spacing, spacing }) do
		makePart({
			Name = "EyeWhite",
			Size = Vector3.new(size, size, size * 0.6),
			Color = Color3.new(1, 1, 1),
			Shape = Enum.PartType.Ball,
			CFrame = CFrame.new(side, yPos, zPos),
			CanCollide = false,
			CastShadow = false,
			Parent = parent,
		})
		makePart({
			Name = "EyePupil",
			Size = Vector3.new(size * 0.52, size * 0.52, size * 0.4),
			Color = Color3.fromRGB(28, 32, 44),
			Shape = Enum.PartType.Ball,
			CFrame = CFrame.new(side, yPos, zPos - size * 0.25),
			CanCollide = false,
			CastShadow = false,
			Parent = parent,
		})
	end
end

function AssetLoader.CreateEnemyModel(enemyId: string, modelName: string?, targetHeight: number): Model
	local custom = AssetLoader.TryCloneAsset(modelName, targetHeight, true, false)
	if custom then
		return custom
	end

	local model = Instance.new("Model")
	model.Name = modelName or ("Enemy_" .. enemyId)

	if enemyId == "slime" then
		-- Slime rouge rond et grognon
		local body = makePart({
			Name = "SlimeBody",
			Size = Vector3.new(3.1, 2.7, 3.1),
			Color = Color3.fromRGB(238, 68, 68),
			Shape = Enum.PartType.Ball,
			CFrame = CFrame.new(0, 1.35, 0),
			CanCollide = false,
			Parent = model,
		})
		model.PrimaryPart = body
		addCartoonEyes(model, 1.55, -1.35, 0.55, 0.65)
		makePart({
			Name = "Brow",
			Size = Vector3.new(1.55, 0.22, 0.25),
			Color = Color3.fromRGB(142, 26, 26),
			CFrame = CFrame.new(0, 1.98, -1.45),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})

	elseif enemyId == "runner" then
		-- Gobelin coureur orange avec grandes oreilles
		local orange = Color3.fromRGB(246, 142, 42)
		local body = makePart({
			Name = "RunnerBody",
			Size = Vector3.new(1.8, 1.9, 1.5),
			Color = Color3.fromRGB(118, 86, 58),
			CFrame = CFrame.new(0, 1.6, 0),
			CanCollide = false,
			Parent = model,
		})
		model.PrimaryPart = body
		makePart({
			Name = "Head",
			Size = Vector3.new(1.9, 1.7, 1.8),
			Color = orange,
			Shape = Enum.PartType.Ball,
			CFrame = CFrame.new(0, 2.9, 0),
			CanCollide = false,
			Parent = model,
		})
		for _, side in ipairs({ -1.25, 1.25 }) do
			makePart({
				Name = "Ear",
				Size = Vector3.new(0.95, 0.45, 0.45),
				Color = orange,
				CFrame = CFrame.new(side, 3.05, 0) * CFrame.Angles(0, 0, math.rad(side > 0 and 24 or -24)),
				CanCollide = false,
				CastShadow = false,
				Parent = model,
			})
			makePart({
				Name = "Leg",
				Size = Vector3.new(0.55, 0.9, 0.55),
				Color = orange,
				CFrame = CFrame.new(side * 0.4, 0.45, 0),
				CanCollide = false,
				CastShadow = false,
				Parent = model,
			})
		end
		addCartoonEyes(model, 3.0, -0.85, 0.42, 0.48)

	elseif enemyId == "tank" then
		-- Golem de roche gris massif avec mousse sur les epaules
		local rock = Color3.fromRGB(142, 148, 162)
		local rockDark = Color3.fromRGB(112, 118, 134)
		local torso = makePart({
			Name = "GolemTorso",
			Size = Vector3.new(3.8, 3.2, 3.0),
			Color = rock,
			CFrame = CFrame.new(0, 2.9, 0),
			CanCollide = false,
			Parent = model,
		})
		model.PrimaryPart = torso
		makePart({
			Name = "GolemHead",
			Size = Vector3.new(2.2, 1.6, 2.0),
			Color = rockDark,
			CFrame = CFrame.new(0, 4.7, -0.2),
			CanCollide = false,
			Parent = model,
		})
		makePart({
			Name = "MossCap",
			Size = Vector3.new(3.4, 0.55, 2.4),
			Color = Color3.fromRGB(118, 188, 82),
			CFrame = CFrame.new(0, 4.65, 0.35),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
		for _, side in ipairs({ -2.4, 2.4 }) do
			makePart({
				Name = "GolemArm",
				Size = Vector3.new(1.3, 2.9, 1.4),
				Color = rockDark,
				CFrame = CFrame.new(side, 2.6, 0),
				CanCollide = false,
				Parent = model,
			})
		end
		for _, side in ipairs({ -1.0, 1.0 }) do
			makePart({
				Name = "GolemLeg",
				Size = Vector3.new(1.3, 1.4, 1.5),
				Color = rockDark,
				CFrame = CFrame.new(side, 0.7, 0),
				CanCollide = false,
				CastShadow = false,
				Parent = model,
			})
		end
		addCartoonEyes(model, 4.75, -1.2, 0.5, 0.52)

	else
		-- Boss violet a cornes (EnemyBoss : 9x10x8)
		local purple = Color3.fromRGB(142, 66, 208)
		local purpleDark = Color3.fromRGB(108, 46, 168)
		local hornGold = Color3.fromRGB(252, 212, 82)

		local torso = makePart({
			Name = "BossTorso",
			Size = Vector3.new(5.8, 5.2, 4.6),
			Color = purple,
			CFrame = CFrame.new(0, 4.8, 0),
			CanCollide = false,
			Parent = model,
		})
		model.PrimaryPart = torso

		makePart({
			Name = "BossHead",
			Size = Vector3.new(4.2, 3.4, 3.8),
			Color = purpleDark,
			CFrame = CFrame.new(0, 8.2, -0.3),
			CanCollide = false,
			Parent = model,
		})
		for _, side in ipairs({ -1.7, 1.7 }) do
			makePart({
				Name = "Horn",
				Size = Vector3.new(0.9, 2.6, 0.9),
				Color = hornGold,
				CFrame = CFrame.new(side, 10.2, -0.3) * CFrame.Angles(0, 0, math.rad(side > 0 and -26 or 26)),
				CanCollide = false,
				CastShadow = false,
				Parent = model,
			})
		end
		for _, side in ipairs({ -3.9, 3.9 }) do
			makePart({
				Name = "BossArm",
				Size = Vector3.new(2.1, 4.8, 2.2),
				Color = purpleDark,
				CFrame = CFrame.new(side, 4.6, -0.4) * CFrame.Angles(math.rad(-14), 0, 0),
				CanCollide = false,
				Parent = model,
			})
		end
		for _, side in ipairs({ -1.6, 1.6 }) do
			makePart({
				Name = "BossLeg",
				Size = Vector3.new(2.1, 2.4, 2.4),
				Color = purpleDark,
				CFrame = CFrame.new(side, 1.2, 0),
				CanCollide = false,
				Parent = model,
			})
		end
		addCartoonEyes(model, 8.4, -2.2, 0.95, 0.95)
		makePart({
			Name = "BossBrow",
			Size = Vector3.new(3.2, 0.45, 0.4),
			Color = Color3.fromRGB(58, 22, 92),
			CFrame = CFrame.new(0, 9.15, -2.28),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
	end

	finalizeGroundPivot(model)
	return model
end

-- === ARBRE ROND (TreeRound : 11x15x11) ===
function AssetLoader.CreateTreeRound(scale: number, leafColor: Color3?): Model
	local custom = AssetLoader.TryCloneAsset("TreeRound", 15.0 * scale, true, true)
	if custom then
		return custom
	end

	local col = leafColor or Color3.fromRGB(98, 192, 74)
	local model = Instance.new("Model")
	model.Name = "TreeRound"

	local trunk = makePart({
		Name = "Trunk",
		Size = Vector3.new(7.2 * scale, 2.2 * scale, 2.2 * scale),
		Color = Color3.fromRGB(142, 98, 62),
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(0, 3.6 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Parent = model,
	})
	model.PrimaryPart = trunk

	for i = 1, 3 do
		local ang = math.rad(i * 120)
		makePart({
			Name = "Root" .. tostring(i),
			Size = Vector3.new(1.6 * scale, 1.1 * scale, 1.1 * scale),
			Color = Color3.fromRGB(128, 86, 54),
			CFrame = CFrame.new(math.cos(ang) * 0.95 * scale, 0.5 * scale, math.sin(ang) * 0.95 * scale)
				* CFrame.Angles(0, -ang, math.rad(22)),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
	end

	local puffs = {
		{ Pos = Vector3.new(0, 9.2, 0), Size = Vector3.new(7.0, 5.5, 7.0), Col = col },
		{ Pos = Vector3.new(2.4, 8.1, 1.5), Size = Vector3.new(5.1, 4.3, 5.1), Col = col:Lerp(Color3.fromRGB(58, 138, 52), 0.25) },
		{ Pos = Vector3.new(-2.5, 8.3, 0.9), Size = Vector3.new(5.3, 4.4, 5.3), Col = col:Lerp(Color3.fromRGB(154, 218, 92), 0.18) },
		{ Pos = Vector3.new(0.4, 8.0, -2.5), Size = Vector3.new(5.0, 4.2, 5.0), Col = col:Lerp(Color3.fromRGB(58, 138, 52), 0.18) },
		{ Pos = Vector3.new(-0.4, 11.4, 0.2), Size = Vector3.new(4.9, 3.8, 4.9), Col = col:Lerp(Color3.fromRGB(182, 232, 108), 0.28) },
	}
	for i, pf in ipairs(puffs) do
		makePart({
			Name = "LeafPuff" .. tostring(i),
			Size = pf.Size * scale,
			Color = pf.Col,
			Shape = Enum.PartType.Ball,
			CFrame = CFrame.new(pf.Pos * scale),
			CanCollide = false,
			CastShadow = i == 1,
			Parent = model,
		})
	end

	finalizeGroundPivot(model)
	return model
end

-- === ROCHER MOUSSEUX (RockLarge : 9x7x8) ===
function AssetLoader.CreateRockLarge(scale: number, rockColor: Color3?): Model
	local custom = AssetLoader.TryCloneAsset("RockLarge", 7.0 * scale, true, true)
	if custom then
		return custom
	end

	local col = rockColor or Color3.fromRGB(150, 156, 170)
	local model = Instance.new("Model")
	model.Name = "RockLarge"

	local main = makePart({
		Name = "MainRock",
		Size = Vector3.new(5.2 * scale, 3.8 * scale, 4.5 * scale),
		Color = col,
		CFrame = CFrame.new(0, 1.7 * scale, 0) * CFrame.Angles(math.rad(6), math.rad(14), math.rad(-5)),
		Parent = model,
	})
	model.PrimaryPart = main

	makePart({
		Name = "MossTop",
		Size = Vector3.new(4.2 * scale, 0.75 * scale, 3.4 * scale),
		Color = Color3.fromRGB(124, 194, 82),
		CFrame = CFrame.new(0, 3.55 * scale, 0) * CFrame.Angles(math.rad(6), math.rad(14), math.rad(-5)),
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})

	makePart({
		Name = "SideRockA",
		Size = Vector3.new(3.2 * scale, 2.5 * scale, 2.9 * scale),
		Color = col:Lerp(Color3.fromRGB(110, 116, 130), 0.25),
		CFrame = CFrame.new(2.3 * scale, 1.1 * scale, 1.0 * scale) * CFrame.Angles(math.rad(-10), math.rad(38), math.rad(12)),
		CastShadow = false,
		Parent = model,
	})

	makePart({
		Name = "SideRockB",
		Size = Vector3.new(2.7 * scale, 1.9 * scale, 2.7 * scale),
		Color = col:Lerp(Color3.new(1, 1, 1), 0.12),
		CFrame = CFrame.new(-2.1 * scale, 0.85 * scale, -0.9 * scale) * CFrame.Angles(math.rad(12), math.rad(-25), math.rad(-8)),
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})

	finalizeGroundPivot(model)
	return model
end

-- === BUISSON FLEURI (decor leger) ===
function AssetLoader.CreateBushFlower(scale: number, flowerColor: Color3?): Model
	local fCol = flowerColor or Color3.fromRGB(252, 126, 174)
	local model = Instance.new("Model")
	model.Name = "BushFlower"

	local main = makePart({
		Name = "BushCenter",
		Size = Vector3.new(3.2 * scale, 2.2 * scale, 3.0 * scale),
		Color = Color3.fromRGB(88, 178, 74),
		Shape = Enum.PartType.Ball,
		CFrame = CFrame.new(0, 1.0 * scale, 0),
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})
	model.PrimaryPart = main

	makePart({
		Name = "BushSide1",
		Size = Vector3.new(2.2 * scale, 1.7 * scale, 2.2 * scale),
		Color = Color3.fromRGB(108, 194, 82),
		Shape = Enum.PartType.Ball,
		CFrame = CFrame.new(1.1 * scale, 0.8 * scale, 0.5 * scale),
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})

	local flowerOffsets = {
		Vector3.new(0.4, 2.0, 0.3),
		Vector3.new(-0.8, 1.6, 0.5),
		Vector3.new(1.1, 1.5, -0.3),
	}
	for i, off in ipairs(flowerOffsets) do
		makePart({
			Name = "Flower" .. tostring(i),
			Size = Vector3.new(0.55 * scale, 0.55 * scale, 0.55 * scale),
			Color = if i % 2 == 0 then Color3.fromRGB(255, 224, 92) else fCol,
			Shape = Enum.PartType.Ball,
			CFrame = CFrame.new(off * scale),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
	end

	finalizeGroundPivot(model)
	return model
end

-- === COMPAGNONS FLOTTANTS (PetFox, PetSlime, PetDragon si presents dans Assets, sinon replis mignons) ===
function AssetLoader.CreateCompanionModel(
	shapeKind: string,
	bodyColor: Color3,
	accentColor: Color3,
	modelName: string?
): Model
	if modelName and modelName ~= "" then
		local folder = getAssetsFolder()
		local template = if folder then folder:FindFirstChild(modelName) else nil
		if template then
			return wrapClonedAsset(template, 2.4, true, false)
		end
	end

	local model = Instance.new("Model")
	model.Name = "Companion_" .. shapeKind

	local bodyShape = if shapeKind == "Cube" then Enum.PartType.Block else Enum.PartType.Ball
	local bodySize = if shapeKind == "Cube"
		then Vector3.new(1.8, 1.8, 1.8)
		elseif shapeKind == "Slime" then Vector3.new(2.1, 1.65, 2.1)
		else Vector3.new(1.9, 1.8, 2.1)

	local body = makePart({
		Name = "Body",
		Size = bodySize,
		Color = bodyColor,
		Shape = bodyShape,
		CFrame = CFrame.new(0, 1.1, 0),
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})
	model.PrimaryPart = body

	if shapeKind == "Fox" or shapeKind == "Cat" or shapeKind == "Dragon" then
		for _, side in ipairs({ -0.58, 0.58 }) do
			makePart({
				Name = "Ear",
				Size = Vector3.new(0.45, 0.72, 0.42),
				Color = accentColor,
				CFrame = CFrame.new(side, 2.05, 0.05) * CFrame.Angles(0, 0, math.rad(side > 0 and -16 or 16)),
				CanCollide = false,
				CastShadow = false,
				Parent = model,
			})
		end
	end
	if shapeKind == "Bird" or shapeKind == "Dragon" then
		for _, side in ipairs({ -1.15, 1.15 }) do
			makePart({
				Name = "Wing",
				Size = Vector3.new(0.95, 0.28, 0.95),
				Color = accentColor,
				CFrame = CFrame.new(side, 1.25, 0.1) * CFrame.Angles(0, 0, math.rad(side > 0 and 20 or -20)),
				CanCollide = false,
				CastShadow = false,
				Parent = model,
			})
		end
	elseif shapeKind == "Orb" then
		makePart({
			Name = "HaloRing",
			Size = Vector3.new(0.22, 2.55, 2.55),
			Color = accentColor,
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(0, 1.1, 0) * CFrame.Angles(math.rad(22), 0, math.rad(90)),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
	end

	-- Yeux ronds expressifs
	for _, side in ipairs({ -0.38, 0.38 }) do
		makePart({
			Name = "Eye",
			Size = Vector3.new(0.32, 0.32, 0.22),
			Color = Color3.fromRGB(28, 34, 48),
			Shape = Enum.PartType.Ball,
			CFrame = CFrame.new(side, 1.28, -0.92),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
	end

	finalizeGroundPivot(model)
	return model
end

return AssetLoader
