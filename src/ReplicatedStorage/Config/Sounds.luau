--!strict
-- Sons verifies dans Studio (chargement et duree). Genere par ROBLOX_ATELIER/integrer.py
export type SoundEntry = { Id: string, Volume: number, Pitch: number }

local Sounds: { [string]: SoundEntry } = {
	Laser = { Id = "rbxassetid://6603571443", Volume = 0.5, Pitch = 1 },
	Frost = { Id = "rbxassetid://15749927835", Volume = 0.5, Pitch = 1 },
	Mortar = { Id = "rbxassetid://138533090376585", Volume = 0.5, Pitch = 1 },
	Tesla = { Id = "rbxassetid://92090867642655", Volume = 0.5, Pitch = 1 },
	Place = { Id = "rbxassetid://135549838877133", Volume = 0.5, Pitch = 1 },
	Upgrade = { Id = "rbxassetid://112485797063762", Volume = 0.5, Pitch = 1 },
	Wave = { Id = "rbxassetid://8255757586", Volume = 0.5, Pitch = 1 },
	Victory = { Id = "rbxassetid://12222253", Volume = 0.5, Pitch = 1 },
	Defeat = { Id = "rbxassetid://129285831966291", Volume = 0.5, Pitch = 1 },
	EnemyDie = { Id = "rbxassetid://140323850218372", Volume = 0.5, Pitch = 1 },
	Coin = { Id = "rbxassetid://135483737426662", Volume = 0.5, Pitch = 1 },
	Click = { Id = "rbxassetid://88442833509532", Volume = 0.5, Pitch = 1 },
	Error = { Id = "rbxassetid://91501650514390", Volume = 0.5, Pitch = 1 },
	Musique = { Id = "rbxassetid://113554213644551", Volume = 0.18, Pitch = 1 },
}

return Sounds
