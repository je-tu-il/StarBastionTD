--!strict
-- ReplicatedStorage/Config/Assets.luau
-- Registre des 4 Hero Assets 3D IA de StarBastionTD

export type ModelRegistryEntry = {
	FolderName: string,
	SourceFile: string,
	TargetStudSize: number,
	Role: string,
}

local Assets = {}

Assets.CUSTOM_MODELS_FOLDER = "CustomModels"

Assets.HERO_MODELS = {
	LaserTurret = {
		FolderName = "LaserTurret",
		SourceFile = "assets/3d/laser_turret_roblox.glb",
		TargetStudSize = 5.5,
		Role = "Tourelle Laser & Canon Railgun",
	},
	FrostTower = {
		FolderName = "FrostTower",
		SourceFile = "assets/3d/frost_tower_roblox.glb",
		TargetStudSize = 6.2,
		Role = "Flèche de Givre AoE",
	},
	MortarCannon = {
		FolderName = "MortarCannon",
		SourceFile = "assets/3d/mortar_cannon_roblox.glb",
		TargetStudSize = 5.8,
		Role = "Canon Mortier Lourd",
	},
	MechBoss = {
		FolderName = "MechBoss",
		SourceFile = "assets/3d/mech_boss_roblox.glb",
		TargetStudSize = 9.5,
		Role = "Méga-Boss Mécha de Siège (Vagues 5, 10, 15 & Infini)",
	},
} :: { [string]: ModelRegistryEntry }

return Assets
