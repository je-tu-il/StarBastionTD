--!strict
-- ReplicatedStorage/Modules/AssetLoader.luau
-- Charge les modèles 3D importés dans ReplicatedStorage/CustomModels/<Nom>
-- avec fallbacks procéduraux Sci-Fi / Neon stylisés pour chaque Tour & Ennemi.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AssetLoader = {}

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

function AssetLoader.TryLoadCustomModel(modelName: string?, targetHeight: number, canCollide: boolean?): Model?
	if not modelName or modelName == "" then
		return nil
	end
	local folder = ReplicatedStorage:FindFirstChild("CustomModels")
	if not folder or not folder:IsA("Folder") then
		return nil
	end
	local template = folder:FindFirstChild(modelName)
	if not template then
		return nil
	end

	local model = Instance.new("Model")
	model.Name = modelName
	local clone = template:Clone()
	local coll = if canCollide ~= nil then canCollide else false

	if clone:IsA("BasePart") then
		clone.Anchored = true
		clone.CanCollide = coll
		clone.Parent = model
	elseif clone:IsA("Model") then
		for _, ch in ipairs(clone:GetChildren()) do
			ch.Parent = model
		end
		clone:Destroy()
	else
		clone.Parent = model
	end

	local hasParts = false
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = coll
			hasParts = true
		end
	end
	if not hasParts then
		model:Destroy()
		return nil
	end

	local _, bbox = model:GetBoundingBox()
	local maxDim = math.max(bbox.X, bbox.Y, bbox.Z)
	if maxDim > 0.01 and targetHeight > 0 then
		model:ScaleTo(targetHeight / maxDim)
	end
	local newCF, newSize = model:GetBoundingBox()
	local anchor = makePart({
		Name = "RootAnchor",
		Size = Vector3.new(math.max(2, newSize.X), math.max(2, newSize.Y), math.max(2, newSize.Z)),
		Color = Color3.new(1, 1, 1),
		CFrame = newCF,
		CanCollide = false,
		Transparency = 1,
		Parent = model,
	})
	model.PrimaryPart = anchor
	model.WorldPivot = CFrame.new(newCF.Position.X, newCF.Position.Y - newSize.Y * 0.5, newCF.Position.Z)
	return model
end

-- Création du modèle 3D d'une Tour (custom ou fallback stylisé par AttackKind)
function AssetLoader.CreateTowerModel(
	attackKind: string,
	primaryColor: Color3,
	accentColor: Color3,
	level: number,
	customModelName: string?
): Model
	local scale = 1.0 + (level - 1) * 0.08
	local custom = AssetLoader.TryLoadCustomModel(customModelName, 5.8 * scale, false)
	if custom then
		local basePad = makePart({
			Name = "TowerPad",
			Size = Vector3.new(0.6, 5.4, 5.4),
			Color = primaryColor,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Cylinder,
			CFrame = custom.WorldPivot * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.rad(90)),
			CanCollide = false,
			Parent = custom,
		})
		basePad.Transparency = 0.25
		return custom
	end

	local model = Instance.new("Model")
	model.Name = "Tower_" .. attackKind

	local base = makePart({
		Name = "Base",
		Size = Vector3.new(1.2, 5.2, 5.2),
		Color = Color3.fromRGB(30, 41, 59),
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Parent = model,
	})
	model.PrimaryPart = base

	makePart({
		Name = "GlowRing",
		Size = Vector3.new(0.35, 5.5, 5.5),
		Color = primaryColor,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(0, 1.25, 0) * CFrame.Angles(0, 0, math.rad(90)),
		CanCollide = false,
		Parent = model,
	})

	if attackKind == "Frost" then
		makePart({
			Name = "CrystalSpire",
			Size = Vector3.new(2.0 * scale, 5.2 * scale, 2.0 * scale),
			Color = primaryColor,
			Material = Enum.Material.Neon,
			CFrame = CFrame.new(0, 3.6 * scale, 0) * CFrame.Angles(0, math.rad(45), 0),
			Parent = model,
		})
		makePart({
			Name = "FrostOrb",
			Size = Vector3.new(1.8 * scale, 1.8 * scale, 1.8 * scale),
			Color = accentColor,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			CFrame = CFrame.new(0, 6.8 * scale, 0),
			CanCollide = false,
			Parent = model,
		})
	elseif attackKind == "Mortar" then
		makePart({
			Name = "Mount",
			Size = Vector3.new(3.2 * scale, 2.2 * scale, 3.2 * scale),
			Color = Color3.fromRGB(51, 65, 85),
			Material = Enum.Material.Metal,
			CFrame = CFrame.new(0, 2.3 * scale, 0),
			Parent = model,
		})
		makePart({
			Name = "Barrel",
			Size = Vector3.new(4.2 * scale, 1.9 * scale, 1.9 * scale),
			Color = primaryColor,
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(0, 4.4 * scale, -0.5) * CFrame.Angles(0, math.rad(90), math.rad(42)),
			Parent = model,
		})
		makePart({
			Name = "MuzzleGlow",
			Size = Vector3.new(1.4 * scale, 1.4 * scale, 1.4 * scale),
			Color = accentColor,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			CFrame = CFrame.new(0, 5.7 * scale, -1.6),
			CanCollide = false,
			Parent = model,
		})
	elseif attackKind == "Tesla" then
		makePart({
			Name = "CoilColumn",
			Size = Vector3.new(4.8 * scale, 1.4 * scale, 1.4 * scale),
			Color = Color3.fromRGB(51, 65, 85),
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(0, 3.6 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Parent = model,
		})
		for i = 1, 2 do
			makePart({
				Name = "Ring" .. tostring(i),
				Size = Vector3.new(0.45, 3.2 * scale, 3.2 * scale),
				Color = accentColor,
				Material = Enum.Material.Neon,
				Shape = Enum.PartType.Cylinder,
				CFrame = CFrame.new(0, (2.5 + i * 1.4) * scale, 0) * CFrame.Angles(0, 0, math.rad(90)),
				CanCollide = false,
				Parent = model,
			})
		end
		makePart({
			Name = "TeslaOrb",
			Size = Vector3.new(2.2 * scale, 2.2 * scale, 2.2 * scale),
			Color = primaryColor,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			CFrame = CFrame.new(0, 6.4 * scale, 0),
			CanCollide = false,
			Parent = model,
		})
	elseif attackKind == "Farm" then
		makePart({
			Name = "ReactorCore",
			Size = Vector3.new(2.6 * scale, 3.6 * scale, 2.6 * scale),
			Color = primaryColor,
			Material = Enum.Material.Neon,
			CFrame = CFrame.new(0, 3.2 * scale, 0) * CFrame.Angles(0, math.rad(30), 0),
			Parent = model,
		})
		makePart({
			Name = "Halo",
			Size = Vector3.new(0.4, 4.6 * scale, 4.6 * scale),
			Color = accentColor,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(0, 5.4 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)),
			CanCollide = false,
			Parent = model,
		})
	else
		-- Laser & Void Railgun
		local isRail = attackKind == "Railgun"
		makePart({
			Name = "TurretBody",
			Size = Vector3.new(2.6 * scale, 2.4 * scale, 3.0 * scale),
			Color = Color3.fromRGB(51, 65, 85),
			Material = Enum.Material.Metal,
			CFrame = CFrame.new(0, 2.6 * scale, 0),
			Parent = model,
		})
		local barrelLen = if isRail then 5.2 else 3.4
		makePart({
			Name = "Barrel",
			Size = Vector3.new(0.75 * scale, 0.75 * scale, barrelLen * scale),
			Color = primaryColor,
			Material = Enum.Material.Neon,
			CFrame = CFrame.new(0, 3.1 * scale, -barrelLen * 0.45 * scale),
			Parent = model,
		})
		makePart({
			Name = "Optic",
			Size = Vector3.new(1.1 * scale, 0.8 * scale, 1.1 * scale),
			Color = accentColor,
			Material = Enum.Material.Neon,
			CFrame = CFrame.new(0, 4.0 * scale, -0.3),
			CanCollide = false,
			Parent = model,
		})
	end

	local light = Instance.new("PointLight")
	light.Color = primaryColor
	light.Brightness = 1.6
	light.Range = 14
	light.Parent = base

	model.WorldPivot = CFrame.new(0, 0, 0)
	return model
end

-- Création du modèle 3D d'un Ennemi (custom MechBoss ou fallback stylisé)
function AssetLoader.CreateEnemyModel(
	color: Color3,
	accentColor: Color3,
	scale: number,
	isBoss: boolean,
	customModelName: string?
): Model
	local custom = AssetLoader.TryLoadCustomModel(customModelName, 4.2 * scale, false)
	if custom then
		return custom
	end

	local model = Instance.new("Model")
	model.Name = if isBoss then "BossEnemy" else "EnemyUnit"

	local body = makePart({
		Name = "Body",
		Size = Vector3.new(2.2 * scale, 2.4 * scale, 2.2 * scale),
		Color = color,
		Material = Enum.Material.SmoothPlastic,
		CFrame = CFrame.new(0, 2.0 * scale, 0),
		CanCollide = false,
		Parent = model,
	})
	model.PrimaryPart = body

	makePart({
		Name = "Head",
		Size = Vector3.new(1.6 * scale, 1.4 * scale, 1.6 * scale),
		Color = Color3.fromRGB(30, 41, 59),
		CFrame = CFrame.new(0, 3.8 * scale, 0),
		CanCollide = false,
		Parent = model,
	})

	makePart({
		Name = "Visor",
		Size = Vector3.new(1.3 * scale, 0.45 * scale, 0.3 * scale),
		Color = accentColor,
		Material = Enum.Material.Neon,
		CFrame = CFrame.new(0, 3.85 * scale, -0.82 * scale),
		CanCollide = false,
		Parent = model,
	})

	if isBoss then
		for _, side in ipairs({ -1.7, 1.7 }) do
			makePart({
				Name = "ShoulderCannon",
				Size = Vector3.new(1.0 * scale, 1.1 * scale, 2.4 * scale),
				Color = accentColor,
				Material = Enum.Material.Neon,
				CFrame = CFrame.new(side * scale, 3.4 * scale, -0.4 * scale),
				CanCollide = false,
				Parent = model,
			})
		end
		local light = Instance.new("PointLight")
		light.Color = color
		light.Brightness = 2.4
		light.Range = 22
		light.Parent = body
	end

	model.WorldPivot = CFrame.new(0, 0, 0)
	return model
end

return AssetLoader
