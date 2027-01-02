--!strict
-- ReplicatedStorage/Config/PowerCards.luau
-- 20 cartes de pouvoir reparties sur 3 raretes (Commun, Rare, Legendaire)
-- aux effets qui changent concretement la facon de jouer.

export type CardRarity = "Commun" | "Rare" | "Legendaire"

export type PowerCardDef = {
	Id: string,
	NameFR: string,
	ShortFR: string,
	DescFR: string,
	Rarity: CardRarity,
	MaxStacks: number,
	BadgeColor: Color3,
	TopColor: Color3,
	BotColor: Color3,
}

local PowerCards = {}

PowerCards.RARITY_WEIGHTS = {
	Commun = 58,
	Rare = 30,
	Legendaire = 12,
}

PowerCards.RARITY_COLORS = {
	Commun = { Top = Color3.fromRGB(92, 198, 255), Bot = Color3.fromRGB(46, 138, 224) },
	Rare = { Top = Color3.fromRGB(196, 118, 255), Bot = Color3.fromRGB(134, 58, 214) },
	Legendaire = { Top = Color3.fromRGB(255, 214, 72), Bot = Color3.fromRGB(232, 146, 24) },
}

PowerCards.LIST = {
	-- === LEGENDAIRES (6) ===
	{
		Id = "frost_shatter",
		NameFR = "Éclat Glacial",
		ShortFR = "Éclat",
		DescFR = "Un ennemi gelé qui meurt explose (45 % de ses PV max en zone).",
		Rarity = "Legendaire",
		MaxStacks = 2,
		BadgeColor = Color3.fromRGB(122, 216, 255),
		TopColor = Color3.fromRGB(255, 214, 72),
		BotColor = Color3.fromRGB(232, 146, 24),
	},
	{
		Id = "free_first_tower",
		NameFR = "Bâtisseur Express",
		ShortFR = "Gratuit",
		DescFR = "La 1re tour posée à chaque vague est gratuite (+1 par cumul).",
		Rarity = "Legendaire",
		MaxStacks = 2,
		BadgeColor = Color3.fromRGB(108, 224, 116),
		TopColor = Color3.fromRGB(255, 214, 72),
		BotColor = Color3.fromRGB(232, 146, 24),
	},
	{
		Id = "castle_lightning",
		NameFR = "Château Foudroyant",
		ShortFR = "Foudre",
		DescFR = "Le château tire des éclairs sur les ennemis proches (cumulable).",
		Rarity = "Legendaire",
		MaxStacks = 3,
		BadgeColor = Color3.fromRGB(255, 218, 68),
		TopColor = Color3.fromRGB(255, 214, 72),
		BotColor = Color3.fromRGB(232, 146, 24),
	},
	{
		Id = "mortar_cluster",
		NameFR = "Sous-Munitions",
		ShortFR = "Cluster",
		DescFR = "Les mortiers frappent une 2e cible proche avec un mini-obus (55 % dégâts).",
		Rarity = "Legendaire",
		MaxStacks = 2,
		BadgeColor = Color3.fromRGB(252, 146, 48),
		TopColor = Color3.fromRGB(255, 214, 72),
		BotColor = Color3.fromRGB(232, 146, 24),
	},
	{
		Id = "tesla_stun",
		NameFR = "Arc Paralysant",
		ShortFR = "Stun",
		DescFR = "Les éclairs Tesla figent brièvement les ennemis (0,35 s).",
		Rarity = "Legendaire",
		MaxStacks = 2,
		BadgeColor = Color3.fromRGB(186, 112, 255),
		TopColor = Color3.fromRGB(255, 214, 72),
		BotColor = Color3.fromRGB(232, 146, 24),
	},
	{
		Id = "gold_interest",
		NameFR = "Intérêts Dorés",
		ShortFR = "+8 % Or",
		DescFR = "Gagne 8 % d'intérêts sur ton or gardé en fin de vague (max +180/cumul).",
		Rarity = "Legendaire",
		MaxStacks = 3,
		BadgeColor = Color3.fromRGB(255, 206, 52),
		TopColor = Color3.fromRGB(255, 214, 72),
		BotColor = Color3.fromRGB(232, 146, 24),
	},

	-- === RARES (7) ===
	{
		Id = "laser_pierce",
		NameFR = "Laser Perforant",
		ShortFR = "Perce",
		DescFR = "Les lasers traversent et touchent +1 ennemi derrière la cible.",
		Rarity = "Rare",
		MaxStacks = 3,
		BadgeColor = Color3.fromRGB(64, 178, 252),
		TopColor = Color3.fromRGB(196, 118, 255),
		BotColor = Color3.fromRGB(134, 58, 214),
	},
	{
		Id = "mortar_napalm",
		NameFR = "Mortier Incendiaire",
		ShortFR = "Napalm",
		DescFR = "Les obus de mortier laissent du feu au sol pendant 4 s.",
		Rarity = "Rare",
		MaxStacks = 3,
		BadgeColor = Color3.fromRGB(246, 112, 42),
		TopColor = Color3.fromRGB(196, 118, 255),
		BotColor = Color3.fromRGB(134, 58, 214),
	},
	{
		Id = "tesla_overcharge",
		NameFR = "Surcharge Tesla",
		ShortFR = "+3 Arcs",
		DescFR = "Tesla : +3 rebonds par tir, mais portée réduite de 20 %.",
		Rarity = "Rare",
		MaxStacks = 2,
		BadgeColor = Color3.fromRGB(178, 98, 248),
		TopColor = Color3.fromRGB(196, 118, 255),
		BotColor = Color3.fromRGB(134, 58, 214),
	},
	{
		Id = "sniper_crit",
		NameFR = "Tir Vital",
		ShortFR = "Crit",
		DescFR = "Sniper et Laser : +25 % chance de coup critique (×2,2 dégâts).",
		Rarity = "Rare",
		MaxStacks = 3,
		BadgeColor = Color3.fromRGB(242, 78, 88),
		TopColor = Color3.fromRGB(196, 118, 255),
		BotColor = Color3.fromRGB(134, 58, 214),
	},
	{
		Id = "poison_spread",
		NameFR = "Contagion",
		ShortFR = "Venin+",
		DescFR = "Un ennemi empoisonné qui meurt transmet son poison aux voisins.",
		Rarity = "Rare",
		MaxStacks = 2,
		BadgeColor = Color3.fromRGB(114, 218, 78),
		TopColor = Color3.fromRGB(196, 118, 255),
		BotColor = Color3.fromRGB(134, 58, 214),
	},
	{
		Id = "frost_brittle",
		NameFR = "Glace Fragile",
		ShortFR = "Fragile",
		DescFR = "Les ennemis ralentis subissent +28 % de dégâts de tes tours.",
		Rarity = "Rare",
		MaxStacks = 3,
		BadgeColor = Color3.fromRGB(102, 206, 252),
		TopColor = Color3.fromRGB(196, 118, 255),
		BotColor = Color3.fromRGB(134, 58, 214),
	},
	{
		Id = "banner_turbo",
		NameFR = "Tambours de Guerre",
		ShortFR = "Turbo",
		DescFR = "Les Étendards ajoutent +18 % de cadence aux tours voisines.",
		Rarity = "Rare",
		MaxStacks = 3,
		BadgeColor = Color3.fromRGB(238, 74, 96),
		TopColor = Color3.fromRGB(196, 118, 255),
		BotColor = Color3.fromRGB(134, 58, 214),
	},

	-- === COMMUNS (7) ===
	{
		Id = "farm_harvest",
		NameFR = "Récolte Dorée",
		ShortFR = "Ferme+",
		DescFR = "Chaque Ferme rapporte +45 % d'or et +20 or bonus par vague.",
		Rarity = "Commun",
		MaxStacks = 4,
		BadgeColor = Color3.fromRGB(246, 202, 56),
		TopColor = Color3.fromRGB(92, 198, 255),
		BotColor = Color3.fromRGB(46, 138, 224),
	},
	{
		Id = "boss_slayer",
		NameFR = "Chasseur de Géants",
		ShortFR = "AntiBoss",
		DescFR = "+35 % de dégâts contre les Golems et les Boss (cumulable).",
		Rarity = "Commun",
		MaxStacks = 4,
		BadgeColor = Color3.fromRGB(232, 92, 72),
		TopColor = Color3.fromRGB(92, 198, 255),
		BotColor = Color3.fromRGB(46, 138, 224),
	},
	{
		Id = "upgrade_discount",
		NameFR = "Atelier Économe",
		ShortFR = "-18 % Coût",
		DescFR = "Améliorer tes tours coûte 18 % moins cher (max -50 %).",
		Rarity = "Commun",
		MaxStacks = 3,
		BadgeColor = Color3.fromRGB(92, 208, 122),
		TopColor = Color3.fromRGB(92, 198, 255),
		BotColor = Color3.fromRGB(46, 138, 224),
	},
	{
		Id = "range_optics",
		NameFR = "Optiques Longues",
		ShortFR = "+16 % Port.",
		DescFR = "+16 % de portée sur toutes tes tours (cumulable).",
		Rarity = "Commun",
		MaxStacks = 4,
		BadgeColor = Color3.fromRGB(78, 184, 248),
		TopColor = Color3.fromRGB(92, 198, 255),
		BotColor = Color3.fromRGB(46, 138, 224),
	},
	{
		Id = "rapid_reload",
		NameFR = "Cadence Vive",
		ShortFR = "+15 % Vit.",
		DescFR = "+15 % de cadence de tir sur toutes tes tours (cumulable).",
		Rarity = "Commun",
		MaxStacks = 4,
		BadgeColor = Color3.fromRGB(252, 174, 58),
		TopColor = Color3.fromRGB(92, 198, 255),
		BotColor = Color3.fromRGB(46, 138, 224),
	},
	{
		Id = "bounty_hunter",
		NameFR = "Primes de Chasse",
		ShortFR = "+22 % Butin",
		DescFR = "+22 % d'or sur chaque ennemi vaincu par tes tours.",
		Rarity = "Commun",
		MaxStacks = 4,
		BadgeColor = Color3.fromRGB(250, 208, 66),
		TopColor = Color3.fromRGB(92, 198, 255),
		BotColor = Color3.fromRGB(46, 138, 224),
	},
	{
		Id = "castle_repair",
		NameFR = "Maçons du Bastion",
		ShortFR = "+PV Fort",
		DescFR = "Soigne +20 PV du château tout de suite et +6 PV par vague.",
		Rarity = "Commun",
		MaxStacks = 4,
		BadgeColor = Color3.fromRGB(84, 212, 128),
		TopColor = Color3.fromRGB(92, 198, 255),
		BotColor = Color3.fromRGB(46, 138, 224),
	},
} :: { PowerCardDef }

PowerCards.BY_ID = {} :: { [string]: PowerCardDef }
for _, c in ipairs(PowerCards.LIST) do
	PowerCards.BY_ID[c.Id] = c
end

function PowerCards.IsCardWave(waveNumber: number): boolean
	return waveNumber >= 2 and ((waveNumber - 2) % 3) == 0
end

local function stepRng(state: number): (number, number)
	local s = (math.max(1, state) * 48271) % 2147483647
	return s, s / 2147483647
end

-- Une carte liee a une tour n'est proposee que si cette tour est dans l'equipe
PowerCards.NEEDS_TOWER = {
	laser_pierce = { "laser_turret" },
	frost_shatter = { "frost_spire" },
	frost_brittle = { "frost_spire" },
	mortar_napalm = { "mortar_cannon" },
	mortar_cluster = { "mortar_cannon" },
	tesla_overcharge = { "tesla_coil" },
	tesla_stun = { "tesla_coil" },
	sniper_crit = { "sniper_tower", "laser_turret" },
	poison_spread = { "poison_alchemist" },
	banner_turbo = { "war_banner" },
	farm_harvest = { "gold_farm" },
} :: { [string]: { string } }

local function cardFitsTeam(cardId: string, team: { string }?): boolean
	local needs = PowerCards.NEEDS_TOWER[cardId]
	if not needs or not team then
		return true
	end
	for _, towerId in ipairs(needs) do
		if table.find(team, towerId) then
			return true
		end
	end
	return false
end

-- Tirage pur et deterministe de N cartes distinctes (3 ou 4) respectant raretes et MaxStacks
function PowerCards.DrawCards(seed: number, waveNumber: number, count: number, existingStacks: { [string]: number }?, team: { string }?): { PowerCardDef }
	local pool: { PowerCardDef } = {}
	for _, card in ipairs(PowerCards.LIST) do
		local cur = if existingStacks then (existingStacks[card.Id] or 0) else 0
		if cur < card.MaxStacks and cardFitsTeam(card.Id, team) then
			table.insert(pool, card)
		end
	end

	local chosen: { PowerCardDef } = {}
	local rng = math.abs(math.floor(seed + waveNumber * 9187 + 31337)) % 2147483647
	for _ = 1, 3 do
		rng = stepRng(rng)
	end
	local target = math.min(count, #pool)

	for _ = 1, target do
		local totalW = 0
		for _, c in ipairs(pool) do
			totalW += PowerCards.RARITY_WEIGHTS[c.Rarity] or 30
		end
		local r: number
		rng, r = stepRng(rng)
		local pick = r * totalW
		local acc = 0
		local pickedIdx = 1
		for i, c in ipairs(pool) do
			acc += PowerCards.RARITY_WEIGHTS[c.Rarity] or 30
			if pick <= acc then
				pickedIdx = i
				break
			end
		end
		table.insert(chosen, pool[pickedIdx])
		table.remove(pool, pickedIdx)
	end

	return chosen
end

return PowerCards
