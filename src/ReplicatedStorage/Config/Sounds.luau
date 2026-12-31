--!strict
-- ReplicatedStorage/Config/Sounds.luau
-- Table centralisée des SFX de StarBastionTD

export type SoundEntry = {
	Id: string,
	Volume: number,
	Pitch: number,
}

local Sounds: { [string]: SoundEntry } = {
	LaserShot = { Id = "rbxassetid://9114221895", Volume = 0.30, Pitch = 1.35 },
	FrostCast = { Id = "rbxassetid://9114221735", Volume = 0.32, Pitch = 1.50 },
	MortarBoom = { Id = "rbxassetid://9114225012", Volume = 0.48, Pitch = 0.85 },
	TeslaZap = { Id = "rbxassetid://9114222045", Volume = 0.34, Pitch = 1.40 },
	RailgunBlast = { Id = "rbxassetid://9114224609", Volume = 0.55, Pitch = 0.78 },
	OrbitalStrike = { Id = "rbxassetid://9114225012", Volume = 0.78, Pitch = 0.68 },
	TowerPlace = { Id = "rbxassetid://9114224721", Volume = 0.55, Pitch = 1.15 },
	TowerUpgrade = { Id = "rbxassetid://9114224810", Volume = 0.62, Pitch = 1.20 },
	Victory = { Id = "rbxassetid://9114224899", Volume = 0.80, Pitch = 1.05 },
	WaveStart = { Id = "rbxassetid://9114224609", Volume = 0.48, Pitch = 1.0 },
	UIClick = { Id = "rbxassetid://6895079853", Volume = 0.35, Pitch = 1.1 },
	Error = { Id = "rbxassetid://9114221580", Volume = 0.45, Pitch = 0.85 },
}

return Sounds
