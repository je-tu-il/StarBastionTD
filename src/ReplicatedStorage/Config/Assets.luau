--!strict
-- ReplicatedStorage/Config/Assets.luau
-- Registre des 12 modeles attendus dans ReplicatedStorage.Assets (tmp/liste_StarBastionTD.json)
-- Pivot au sol pour tous les modeles.

export type AssetSpec = {
	Name: string,
	Size: Vector3,
}

local Assets = {}

Assets.FOLDER_NAME = "Assets"

Assets.SPECS = {
	TowerLaser = { Name = "TowerLaser", Size = Vector3.new(5, 7, 5) },
	TowerFrost = { Name = "TowerFrost", Size = Vector3.new(5, 8, 5) },
	TowerMortar = { Name = "TowerMortar", Size = Vector3.new(5, 6, 5) },
	TowerTesla = { Name = "TowerTesla", Size = Vector3.new(5, 8, 5) },
	Castle = { Name = "Castle", Size = Vector3.new(22, 20, 18) },
	EnemyPortal = { Name = "EnemyPortal", Size = Vector3.new(14, 14, 4) },
	EnemySlime = { Name = "EnemySlime", Size = Vector3.new(3, 3, 3) },
	EnemyRunner = { Name = "EnemyRunner", Size = Vector3.new(3, 3.5, 3) },
	EnemyTank = { Name = "EnemyTank", Size = Vector3.new(5, 5, 5) },
	EnemyBoss = { Name = "EnemyBoss", Size = Vector3.new(9, 10, 8) },
	TreeRound = { Name = "TreeRound", Size = Vector3.new(11, 15, 11) },
	RockLarge = { Name = "RockLarge", Size = Vector3.new(9, 7, 8) },
} :: { [string]: AssetSpec }

return Assets
