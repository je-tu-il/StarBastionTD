--!strict
-- ReplicatedStorage/Config/Localization.luau
-- Textes FR propres avec accents (sans emojis) pour StarBastionTD

local Localization = {}

local STRINGS: { [string]: string } = {
	Play = "JOUER",
	NextWave = "Vague suivante",
	Wave = "Vague",
	BossWave = "BOSS - Vague",
	EndlessWave = "Infini - Vague",
	ReadyHint = "Configure ta partie ou clique sur Jouer",
	Speed1x = "Vitesse 1x",
	Speed2x = "Vitesse 2x",
	CamToChar = "Vue Perso (C)",
	CamToMap = "Vue Carte (C)",
	PlaceHint = "Clique sur un socle ou l'herbe pour poser",
	Cancel = "Annuler",
	Upgrade = "Améliorer",
	Sell = "Vendre",
	MaxLevel = "NIVEAU MAX",
	TargetFirst = "Premier",
	TargetStrongest = "Plus fort",
	TargetClosest = "Plus proche",
	Level = "Niv.",
	Damage = "Dégâts",
	Range = "Portée",
	Cooldown = "Cadence",
	VictoryTitle = "VICTOIRE !",
	DefeatTitle = "CHÂTEAU TOMBÉ",
	EndlessEndTitle = "FIN DU MODE INFINI",
	Restart = "REJOUER",
	ContinueEndless = "CONTINUER EN INFINI",
	NewMatch = "NOUVELLE PARTIE",
	DailyChallenge = "Défi du jour",
	ToastPlaced = "Tour posée !",
	ToastUpgraded = "Tour améliorée !",
	ToastSold = "Tour vendue !",
	ToastNotEnoughGold = "Pas assez de pièces !",
	ToastNotEnoughStars = "Pas assez d'Étoiles !",
	ToastBadPlacement = "Emplacement invalide !",
	ToastMaxTowers = "Limite de tours atteinte !",
	ToastMaxFarms = "3 Fermes maximum !",
	ToastTowerLocked = "Tour non équipée !",
	ToastBossIncoming = "BOSS en approche !",
	ToastWaveClear = "Vague terminée !",
}

function Localization.Get(key: string): string
	return STRINGS[key] or key
end

return Localization
