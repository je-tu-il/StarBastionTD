--!strict
-- StarterPlayerScripts/UI/HUD.luau
-- HUD permanent style simulateur (adaptatif 1563x858 et 844x390, zero chevauchement) :
-- - Gauche milieu : Pieces, Etoiles, PV Chateau, Vitesse 1x/2x, Vue Camera (C)
-- - Haut droite : Carte Vague + Trait de vague + Prochain rival a depasser + bouton Jouer/Vague suivante
-- - Haut centre : Cartes de pouvoir actives + Banniere de vote (multijoueur) + Toasts
-- - Droite milieu : 4 boutons de menu (Equipe, Labo, Quetes avec point rouge, Classement)
-- - Bas centre : Equipe active (4 ou 5 tours, ou equipe Defi du jour)
-- - Droite milieu (a la demande) : Inspecteur de tour (masque les 4 boutons de menu pendant l'inspection)

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local ConfigFolder = ReplicatedStorage:WaitForChild("Config")
local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")

local GameConfig = require(ConfigFolder:WaitForChild("GameConfig"))
local Towers = require(ConfigFolder:WaitForChild("Towers"))
local PowerCards = require(ConfigFolder:WaitForChild("PowerCards"))
local Localization = require(ConfigFolder:WaitForChild("Localization"))
local FormatNumber = require(ModulesFolder:WaitForChild("FormatNumber"))
local Components = require(script.Parent:WaitForChild("Components"))

local HUD = {}

export type HUDCallbacks = {
	OnSelectTowerCard: (towerId: string) -> (),
	OnStartWaves: () -> (),
	OnSkipWave: () -> (),
	OnToggleSpeed: () -> (),
	OnToggleCamera: () -> (),
	OnCancelPlacement: () -> (),
	OnUpgradeTower: (uid: string) -> (),
	OnSellTower: (uid: string) -> (),
	OnCycleTarget: (uid: string) -> (),
	OnCloseInspector: () -> (),
	OnOpenMenu: (menuName: string) -> (),
	OnCastVote: (approve: boolean) -> (),
}

export type HUDRefs = {
	UpdatePlayerState: (pState: any) -> (),
	UpdateMatchState: (mState: any) -> (),
	SetPlacingTower: (towerId: string?) -> (),
	SetSelectedTower: (model: Model?) -> (),
	SetCameraMode: (isStrategic: boolean) -> (),
	ShowToast: (message: string, topColor: Color3?, botColor: Color3?) -> (),
	GetActiveLoadoutIds: () -> { string },
}

local function makeStatPill(
	parent: Instance,
	name: string,
	layoutOrder: number,
	iconKind: string,
	topCol: Color3,
	botCol: Color3,
	initialText: string
): (TextLabel, UIGradient)
	local pill = Instance.new("Frame")
	pill.Name = name
	pill.LayoutOrder = layoutOrder
	pill.Size = UDim2.fromScale(1, 0.175)
	pill.BackgroundColor3 = Color3.new(1, 1, 1)
	pill.BorderSizePixel = 0
	pill.Parent = parent
	Components.AddCorner(pill, UDim.new(0.32, 0))
	local grad = Components.AddGradient(pill, topCol, botCol)
	Components.AddStroke(pill, 2.8)

	Components.CreateIcon(pill, iconKind, UDim2.fromScale(0.74, 0.74), UDim2.fromScale(0.16, 0.5))
	local val = Components.MakeOutlinedLabel(
		pill,
		initialText,
		UDim2.fromScale(0.66, 0.74),
		UDim2.fromScale(0.30, 0.13),
		Enum.TextXAlignment.Left
	)
	return val, grad
end

function HUD.Create(screenGui: ScreenGui, callbacks: HUDCallbacks): HUDRefs
	local latestPlayerState: any = nil
	local latestMatchState: any = nil
	local selectedTowerModel: Model? = nil
	local activePlacingId: string? = nil
	local currentLoadoutKey = ""
	local activeLoadoutIds: { string } = table.clone(Towers.STARTER_IDS)
	local lastCardsKey = ""

	local topLeftInset = GuiService:GetGuiInset()
	local topBarOffset = math.max(topLeftInset.Y, 56) + 6

	-- === 1. MONNAIES (OR + ETOILES), PV CHATEAU, VITESSE & CAMERA (GAUCHE MILIEU) ===
	local leftPanel = Instance.new("Frame")
	leftPanel.Name = "CurrencyPanel"
	leftPanel.Size = UDim2.fromScale(0.155, 0.34)
	leftPanel.Position = UDim2.fromScale(0.012, 0.51)
	leftPanel.AnchorPoint = Vector2.new(0, 0.5)
	leftPanel.BackgroundTransparency = 1
	leftPanel.Parent = screenGui

	local leftSize = Instance.new("UISizeConstraint")
	leftSize.MinSize = Vector2.new(126, 152)
	leftSize.MaxSize = Vector2.new(198, 224)
	leftSize.Parent = leftPanel

	local leftLayout = Instance.new("UIListLayout")
	leftLayout.SortOrder = Enum.SortOrder.LayoutOrder
	leftLayout.Padding = UDim.new(0.025, 0)
	leftLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	leftLayout.Parent = leftPanel

	local coinsLabel = makeStatPill(leftPanel, "CoinsPill", 1, "Coin", Components.COLORS.GoldTop, Components.COLORS.GoldBot, "250")
	local starsLabel = makeStatPill(leftPanel, "StarsPill", 2, "Star", Components.COLORS.PurpleTop, Components.COLORS.PurpleBot, "0")
	local hpLabel, hpGrad = makeStatPill(leftPanel, "CastleHpPill", 3, "Shield", Components.COLORS.BlueTop, Components.COLORS.BlueBot, "100/100")

	local speedBtn = Instance.new("TextButton")
	speedBtn.Name = "SpeedBtn"
	speedBtn.LayoutOrder = 4
	speedBtn.Size = UDim2.fromScale(1, 0.175)
	speedBtn.BackgroundColor3 = Color3.new(1, 1, 1)
	speedBtn.AutoButtonColor = false
	speedBtn.Text = ""
	speedBtn.BorderSizePixel = 0
	speedBtn.Parent = leftPanel
	Components.AddCorner(speedBtn, UDim.new(0.32, 0))
	local speedGrad = Components.AddGradient(speedBtn, Components.COLORS.OrangeTop, Components.COLORS.OrangeBot)
	Components.AddStroke(speedBtn, 2.6)
	Components.CreateIcon(speedBtn, "Speed", UDim2.fromScale(0.66, 0.66), UDim2.fromScale(0.16, 0.5))
	local speedLbl = Components.MakeOutlinedLabel(speedBtn, Localization.Get("Speed1x"), UDim2.fromScale(0.66, 0.74), UDim2.fromScale(0.30, 0.13), Enum.TextXAlignment.Left)
	speedBtn.MouseButton1Click:Connect(callbacks.OnToggleSpeed)

	local camBtn = Instance.new("TextButton")
	camBtn.Name = "CameraBtn"
	camBtn.LayoutOrder = 5
	camBtn.Size = UDim2.fromScale(1, 0.175)
	camBtn.BackgroundColor3 = Color3.new(1, 1, 1)
	camBtn.AutoButtonColor = false
	camBtn.Text = ""
	camBtn.BorderSizePixel = 0
	camBtn.Parent = leftPanel
	Components.AddCorner(camBtn, UDim.new(0.32, 0))
	local camGrad = Components.AddGradient(camBtn, Components.COLORS.PurpleTop, Components.COLORS.PurpleBot)
	Components.AddStroke(camBtn, 2.6)
	Components.CreateIcon(camBtn, "Camera", UDim2.fromScale(0.66, 0.66), UDim2.fromScale(0.16, 0.5))
	local camLbl = Components.MakeOutlinedLabel(camBtn, Localization.Get("CamToChar"), UDim2.fromScale(0.66, 0.74), UDim2.fromScale(0.30, 0.13), Enum.TextXAlignment.Left)
	camBtn.MouseButton1Click:Connect(callbacks.OnToggleCamera)

	-- === 2. CARTE VAGUE / OBJECTIF + TRAIT + PROCHAIN RIVAL (HAUT DROITE) ===
	local waveBox = Instance.new("Frame")
	waveBox.Name = "WaveObjectiveCard"
	waveBox.Size = UDim2.fromScale(0.25, 0.15)
	waveBox.Position = UDim2.new(0.988, 0, 0, topBarOffset)
	waveBox.AnchorPoint = Vector2.new(1, 0)
	waveBox.BackgroundColor3 = Components.COLORS.PanelBg
	waveBox.BorderSizePixel = 0
	waveBox.Parent = screenGui
	Components.AddCorner(waveBox, UDim.new(0, 14))
	Components.AddStroke(waveBox, 3)

	local waveSize = Instance.new("UISizeConstraint")
	waveSize.MinSize = Vector2.new(210, 74)
	waveSize.MaxSize = Vector2.new(330, 108)
	waveSize.Parent = waveBox

	local waveTitle = Instance.new("TextLabel")
	waveTitle.Name = "WaveTitle"
	waveTitle.Size = UDim2.fromScale(0.92, 0.28)
	waveTitle.Position = UDim2.fromScale(0.04, 0.04)
	waveTitle.BackgroundTransparency = 1
	waveTitle.Font = Enum.Font.FredokaOne
	waveTitle.Text = Localization.Get("ReadyHint")
	waveTitle.TextColor3 = Components.COLORS.TextDark
	waveTitle.TextScaled = true
	waveTitle.Parent = waveBox

	-- Pastille Trait de vague (ou prochain trait annonce pendant la pause)
	local traitBadge = Instance.new("TextLabel")
	traitBadge.Name = "WaveTraitBadge"
	traitBadge.Size = UDim2.fromScale(0.92, 0.20)
	traitBadge.Position = UDim2.fromScale(0.04, 0.31)
	traitBadge.BackgroundColor3 = Color3.fromRGB(246, 146, 44)
	traitBadge.BorderSizePixel = 0
	traitBadge.Font = Enum.Font.FredokaOne
	traitBadge.Text = ""
	traitBadge.TextColor3 = Color3.new(1, 1, 1)
	traitBadge.TextScaled = true
	traitBadge.Visible = false
	traitBadge.Parent = waveBox
	Components.AddCorner(traitBadge, UDim.new(0.4, 0))
	Components.AddTextStroke(traitBadge, 1.5)

	local progBg = Instance.new("Frame")
	progBg.Name = "WaveProgressBg"
	progBg.Size = UDim2.fromScale(0.92, 0.25)
	progBg.Position = UDim2.fromScale(0.04, 0.53)
	progBg.BackgroundColor3 = Color3.fromRGB(214, 224, 238)
	progBg.BorderSizePixel = 0
	progBg.Visible = false
	progBg.Parent = waveBox
	Components.AddCorner(progBg, UDim.new(0.4, 0))
	Components.AddStroke(progBg, 1.8)

	local progFill = Instance.new("Frame")
	progFill.Size = UDim2.fromScale(0, 1)
	progFill.BackgroundColor3 = Color3.new(1, 1, 1)
	progFill.BorderSizePixel = 0
	progFill.Parent = progBg
	Components.AddCorner(progFill, UDim.new(0.4, 0))
	Components.AddGradient(progFill, Components.COLORS.GreenTop, Components.COLORS.GreenBot)

	local progText = Components.MakeOutlinedLabel(progBg, "0 / 0", UDim2.fromScale(1, 0.9), UDim2.fromScale(0, 0.05))
	progText.ZIndex = 3

	local waveActionBtn = Components.CreateActionButton(
		waveBox,
		Localization.Get("Play"),
		"Buy",
		UDim2.fromScale(0.86, 0.27),
		UDim2.fromScale(0.5, 0.65),
		Vector2.new(0.5, 0.5),
		function()
			if latestMatchState and latestMatchState.Phase == "Ready" then
				callbacks.OnStartWaves()
			else
				callbacks.OnSkipWave()
			end
		end
	)
	waveActionBtn.Name = "WaveActionBtn"
	waveActionBtn.ZIndex = 5

	-- Petite ligne en bas de la carte : prochain rival a depasser !
	local rivalLbl = Instance.new("TextLabel")
	rivalLbl.Name = "NextRivalLabel"
	rivalLbl.Size = UDim2.fromScale(0.92, 0.17)
	rivalLbl.Position = UDim2.fromScale(0.04, 0.81)
	rivalLbl.BackgroundTransparency = 1
	rivalLbl.Font = Enum.Font.FredokaOne
	rivalLbl.Text = "Prochain rival : ---"
	rivalLbl.TextColor3 = Color3.fromRGB(58, 114, 198)
	rivalLbl.TextScaled = true
	rivalLbl.Parent = waveBox

	-- === 3. 4 BOUTONS DE MENU DU HUD (DROITE MILIEU, GRILLE 2x2) ===
	local menuDock = Instance.new("Frame")
	menuDock.Name = "MenuDock"
	menuDock.Size = UDim2.fromScale(0.125, 0.24)
	menuDock.Position = UDim2.fromScale(0.988, 0.56)
	menuDock.AnchorPoint = Vector2.new(1, 0.5)
	menuDock.BackgroundTransparency = 1
	menuDock.Parent = screenGui

	local menuSize = Instance.new("UISizeConstraint")
	menuSize.MinSize = Vector2.new(124, 124)
	menuSize.MaxSize = Vector2.new(166, 166)
	menuSize.Parent = menuDock

	local menuGrid = Instance.new("UIGridLayout")
	menuGrid.CellSize = UDim2.fromScale(0.47, 0.47)
	menuGrid.CellPadding = UDim2.fromScale(0.06, 0.06)
	menuGrid.SortOrder = Enum.SortOrder.LayoutOrder
	menuGrid.Parent = menuDock

	Components.CreateMenuButton(menuDock, "MenuTeam", "Équipe", "Team", Components.COLORS.BlueTop, Components.COLORS.BlueBot, 1, function()
		callbacks.OnOpenMenu("Team")
	end)
	Components.CreateMenuButton(menuDock, "MenuLab", "Labo", "Lab", Components.COLORS.PurpleTop, Components.COLORS.PurpleBot, 2, function()
		callbacks.OnOpenMenu("Lab")
	end)
	local questsBtnRef = Components.CreateMenuButton(menuDock, "MenuQuests", "Quêtes", "Quest", Components.COLORS.OrangeTop, Components.COLORS.OrangeBot, 3, function()
		callbacks.OnOpenMenu("Quests")
	end)
	Components.CreateMenuButton(menuDock, "MenuLeaderboard", "Rang", "Trophy", Components.COLORS.GreenTop, Components.COLORS.GreenBot, 4, function()
		callbacks.OnOpenMenu("Leaderboard")
	end)

	-- === 4. RANGEE D'ICONES DES CARTES DE POUVOIR ACTIVES (HAUT CENTRE) ===
	local activeCardsBar = Instance.new("Frame")
	activeCardsBar.Name = "ActivePowerCardsBar"
	activeCardsBar.Size = UDim2.new(0.42, 0, 0, 34)
	activeCardsBar.Position = UDim2.new(0.5, 0, 0, topBarOffset)
	activeCardsBar.AnchorPoint = Vector2.new(0.5, 0)
	activeCardsBar.BackgroundTransparency = 1
	activeCardsBar.Parent = screenGui

	local acLay = Instance.new("UIListLayout")
	acLay.FillDirection = Enum.FillDirection.Horizontal
	acLay.HorizontalAlignment = Enum.HorizontalAlignment.Center
	acLay.VerticalAlignment = Enum.VerticalAlignment.Center
	acLay.Padding = UDim.new(0, 6)
	acLay.Parent = activeCardsBar

	-- === 5. BANNIERE DE VOTE MULTIJOUEUR (visible uniquement quand un vote est en cours) ===
	local voteBanner = Instance.new("Frame")
	voteBanner.Name = "VoteBanner"
	voteBanner.Size = UDim2.new(0.38, 0, 0, 44)
	voteBanner.Position = UDim2.new(0.5, 0, 0, topBarOffset + 40)
	voteBanner.AnchorPoint = Vector2.new(0.5, 0)
	voteBanner.BackgroundColor3 = Components.COLORS.PanelBg
	voteBanner.BorderSizePixel = 0
	voteBanner.Visible = false
	voteBanner.ZIndex = 18
	voteBanner.Parent = screenGui
	Components.AddCorner(voteBanner, UDim.new(0, 12))
	Components.AddStroke(voteBanner, 2.8)

	local voteSize = Instance.new("UISizeConstraint")
	voteSize.MinSize = Vector2.new(270, 38)
	voteSize.MaxSize = Vector2.new(440, 46)
	voteSize.Parent = voteBanner

	local voteLbl = Instance.new("TextLabel")
	voteLbl.Size = UDim2.fromScale(0.58, 0.80)
	voteLbl.Position = UDim2.fromScale(0.03, 0.10)
	voteLbl.BackgroundTransparency = 1
	voteLbl.Font = Enum.Font.FredokaOne
	voteLbl.Text = "Vote en cours"
	voteLbl.TextColor3 = Components.COLORS.TextDark
	voteLbl.TextXAlignment = Enum.TextXAlignment.Left
	voteLbl.TextScaled = true
	voteLbl.ZIndex = 19
	voteLbl.Parent = voteBanner

	local voteYesBtn = Components.CreateActionButton(voteBanner, "OUI", "Buy", UDim2.fromScale(0.17, 0.74), UDim2.fromScale(0.79, 0.5), Vector2.new(1, 0.5), function()
		callbacks.OnCastVote(true)
	end)
	voteYesBtn.ZIndex = 19
	local voteNoBtn = Components.CreateActionButton(voteBanner, "NON", "Danger", UDim2.fromScale(0.17, 0.74), UDim2.fromScale(0.98, 0.5), Vector2.new(1, 0.5), function()
		callbacks.OnCastVote(false)
	end)
	voteNoBtn.ZIndex = 19

	-- === 6. MINI CLASSEMENT SERVEUR EN DIRECT (visible uniquement a 2+ joueurs, ne gene pas le solo) ===
	local mpBoard = Instance.new("Frame")
	mpBoard.Name = "MultiplayerBoard"
	mpBoard.Size = UDim2.fromScale(0.155, 0.14)
	mpBoard.Position = UDim2.fromScale(0.012, 0.25)
	mpBoard.AnchorPoint = Vector2.new(0, 0.5)
	mpBoard.BackgroundColor3 = Components.COLORS.PanelBg
	mpBoard.BackgroundTransparency = 0.08
	mpBoard.BorderSizePixel = 0
	mpBoard.Visible = false
	mpBoard.Parent = screenGui
	Components.AddCorner(mpBoard, UDim.new(0, 12))
	Components.AddStroke(mpBoard, 2.4)

	local mpSize = Instance.new("UISizeConstraint")
	mpSize.MinSize = Vector2.new(126, 62)
	mpSize.MaxSize = Vector2.new(198, 92)
	mpSize.Parent = mpBoard

	local mpLbl = Instance.new("TextLabel")
	mpLbl.Size = UDim2.fromScale(0.92, 0.86)
	mpLbl.Position = UDim2.fromScale(0.04, 0.07)
	mpLbl.BackgroundTransparency = 1
	mpLbl.Font = Enum.Font.FredokaOne
	mpLbl.Text = ""
	mpLbl.TextColor3 = Components.COLORS.TextDark
	mpLbl.TextXAlignment = Enum.TextXAlignment.Left
	mpLbl.TextYAlignment = Enum.TextYAlignment.Top
	mpLbl.TextWrapped = true
	mpLbl.TextScaled = true
	mpLbl.Parent = mpBoard

	-- === 7. BANDEAU POSE EN COURS ===
	local placeBanner = Instance.new("Frame")
	placeBanner.Name = "PlaceBanner"
	placeBanner.Size = UDim2.fromScale(0.40, 0.062)
	placeBanner.Position = UDim2.fromScale(0.5, 0.77)
	placeBanner.AnchorPoint = Vector2.new(0.5, 1)
	placeBanner.BackgroundColor3 = Components.COLORS.PanelBg
	placeBanner.BorderSizePixel = 0
	placeBanner.Visible = false
	placeBanner.Parent = screenGui
	Components.AddCorner(placeBanner, UDim.new(0, 12))
	Components.AddStroke(placeBanner, 2.8)

	local pbSize = Instance.new("UISizeConstraint")
	pbSize.MinSize = Vector2.new(250, 30)
	pbSize.MaxSize = Vector2.new(440, 42)
	pbSize.Parent = placeBanner

	local placeBannerLbl = Instance.new("TextLabel")
	placeBannerLbl.Size = UDim2.fromScale(0.72, 0.78)
	placeBannerLbl.Position = UDim2.fromScale(0.03, 0.11)
	placeBannerLbl.BackgroundTransparency = 1
	placeBannerLbl.Font = Enum.Font.FredokaOne
	placeBannerLbl.Text = Localization.Get("PlaceHint")
	placeBannerLbl.TextColor3 = Components.COLORS.TextDark
	placeBannerLbl.TextXAlignment = Enum.TextXAlignment.Left
	placeBannerLbl.TextScaled = true
	placeBannerLbl.Parent = placeBanner

	local cancelBtn = Components.CreateActionButton(placeBanner, Localization.Get("Cancel"), "Danger", UDim2.fromScale(0.22, 0.76), UDim2.fromScale(0.97, 0.5), Vector2.new(1, 0.5), callbacks.OnCancelPlacement)
	cancelBtn.Name = "CancelPlaceBtn"

	-- === 8. BARRE DU BAS : EQUIPE DE TOURS DYNAMIQUE (4 OU 5 CARTES) ===
	local towerDock = Instance.new("Frame")
	towerDock.Name = "TowerDock"
	towerDock.Size = UDim2.fromScale(0.52, 0.17)
	towerDock.Position = UDim2.fromScale(0.5, 0.972)
	towerDock.AnchorPoint = Vector2.new(0.5, 1)
	towerDock.BackgroundTransparency = 1
	towerDock.Parent = screenGui

	local dockSize = Instance.new("UISizeConstraint")
	dockSize.MinSize = Vector2.new(300, 72)
	dockSize.MaxSize = Vector2.new(580, 114)
	dockSize.Parent = towerDock

	local dockLayout = Instance.new("UIListLayout")
	dockLayout.SortOrder = Enum.SortOrder.LayoutOrder
	dockLayout.FillDirection = Enum.FillDirection.Horizontal
	dockLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	dockLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	dockLayout.Padding = UDim.new(0.022, 0)
	dockLayout.Parent = towerDock

	local towerCards: { [string]: Components.TowerCardRef } = {}

	local function rebuildTowerDock(ids: { string })
		local key = table.concat(ids, ",")
		if key == currentLoadoutKey then
			return
		end
		currentLoadoutKey = key
		activeLoadoutIds = table.clone(ids)
		table.clear(towerCards)
		for _, ch in ipairs(towerDock:GetChildren()) do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end
		for idx, tid in ipairs(ids) do
			local tDef = Towers.BY_ID[tid]
			if tDef then
				towerCards[tDef.Id] = Components.CreateTowerCard(towerDock, idx, tDef, function()
					callbacks.OnSelectTowerCard(tDef.Id)
				end)
			end
		end
	end

	rebuildTowerDock(Towers.STARTER_IDS)

	-- === 9. INSPECTEUR DE TOUR A DROITE (masque MenuDock quand ouvert) ===
	local inspector = Instance.new("Frame")
	inspector.Name = "TowerInspector"
	inspector.Size = UDim2.fromScale(0.22, 0.36)
	inspector.Position = UDim2.fromScale(0.988, 0.58)
	inspector.AnchorPoint = Vector2.new(1, 0.5)
	inspector.BackgroundColor3 = Components.COLORS.PanelBg
	inspector.BorderSizePixel = 0
	inspector.Visible = false
	inspector.ZIndex = 8
	inspector.Parent = screenGui
	Components.AddCorner(inspector, UDim.new(0, 18))
	Components.AddStroke(inspector, 3.2)

	local inspSize = Instance.new("UISizeConstraint")
	inspSize.MinSize = Vector2.new(196, 178)
	inspSize.MaxSize = Vector2.new(264, 240)
	inspSize.Parent = inspector

	local inspScale = Instance.new("UIScale")
	inspScale.Scale = 1
	inspScale.Parent = inspector

	local inspHeader = Instance.new("Frame")
	inspHeader.Size = UDim2.fromScale(1, 0.22)
	inspHeader.BackgroundColor3 = Color3.new(1, 1, 1)
	inspHeader.BorderSizePixel = 0
	inspHeader.ZIndex = 9
	inspHeader.Parent = inspector
	Components.AddCorner(inspHeader, UDim.new(0, 16))
	local inspHeaderGrad = Components.AddGradient(inspHeader, Components.COLORS.BlueTop, Components.COLORS.BlueBot)
	Components.AddStroke(inspHeader, 2.8)

	local inspTitle = Components.MakeOutlinedLabel(inspHeader, "Laser Niv. 1/4", UDim2.fromScale(0.76, 0.72), UDim2.fromScale(0.05, 0.14), Enum.TextXAlignment.Left)
	inspTitle.ZIndex = 10

	local inspClose = Components.CreateActionButton(inspHeader, "X", "Danger", UDim2.fromScale(0.16, 0.74), UDim2.fromScale(0.96, 0.5), Vector2.new(1, 0.5), callbacks.OnCloseInspector)
	inspClose.ZIndex = 11
	local inspCloseAR = Instance.new("UIAspectRatioConstraint")
	inspCloseAR.AspectRatio = 1
	inspCloseAR.Parent = inspClose

	local inspStats = Instance.new("TextLabel")
	inspStats.Size = UDim2.fromScale(0.90, 0.25)
	inspStats.Position = UDim2.fromScale(0.05, 0.24)
	inspStats.BackgroundTransparency = 1
	inspStats.Font = Enum.Font.FredokaOne
	inspStats.Text = ""
	inspStats.TextColor3 = Components.COLORS.TextDark
	inspStats.TextXAlignment = Enum.TextXAlignment.Left
	inspStats.TextWrapped = true
	inspStats.TextScaled = true
	inspStats.ZIndex = 9
	inspStats.Parent = inspector

	local upgradeBtn, upgradeGrad = Components.CreateActionButton(inspector, Localization.Get("Upgrade"), "Buy", UDim2.fromScale(0.90, 0.20), UDim2.fromScale(0.5, 0.62), Vector2.new(0.5, 0.5), function()
		if selectedTowerModel then
			local uid = selectedTowerModel:GetAttribute("TowerUid")
			if typeof(uid) == "string" then
				callbacks.OnUpgradeTower(uid)
			end
		end
	end)
	upgradeBtn.ZIndex = 10

	local targetBtn = Components.CreateActionButton(inspector, "Premier", "Blue", UDim2.fromScale(0.47, 0.18), UDim2.fromScale(0.05, 0.85), Vector2.new(0, 0.5), function()
		if selectedTowerModel then
			local uid = selectedTowerModel:GetAttribute("TowerUid")
			if typeof(uid) == "string" then
				callbacks.OnCycleTarget(uid)
			end
		end
	end)
	targetBtn.ZIndex = 10

	local sellBtn = Components.CreateActionButton(inspector, "Vendre", "Danger", UDim2.fromScale(0.41, 0.18), UDim2.fromScale(0.95, 0.85), Vector2.new(1, 0.5), function()
		if selectedTowerModel then
			local uid = selectedTowerModel:GetAttribute("TowerUid")
			if typeof(uid) == "string" then
				callbacks.OnSellTower(uid)
			end
		end
	end)
	sellBtn.ZIndex = 10

	-- === 10. TOASTS (HAUT CENTRE SOUS CARTES ACTIVES) ===
	local toastContainer = Instance.new("Frame")
	toastContainer.Name = "ToastContainer"
	toastContainer.Size = UDim2.new(0.32, 0, 0, 74)
	toastContainer.Position = UDim2.new(0.5, 0, 0, topBarOffset + 42)
	toastContainer.AnchorPoint = Vector2.new(0.5, 0)
	toastContainer.BackgroundTransparency = 1
	toastContainer.ZIndex = 20
	toastContainer.Parent = screenGui

	local toastSize = Instance.new("UISizeConstraint")
	toastSize.MinSize = Vector2.new(220, 34)
	toastSize.MaxSize = Vector2.new(360, 74)
	toastSize.Parent = toastContainer

	local toastLayout = Instance.new("UIListLayout")
	toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	toastLayout.Padding = UDim.new(0, 5)
	toastLayout.Parent = toastContainer

	local function showToast(message: string, topCol: Color3?, botCol: Color3?)
		local toast = Instance.new("Frame")
		toast.Size = UDim2.new(0.95, 0, 0, 32)
		toast.BackgroundColor3 = Color3.new(1, 1, 1)
		toast.BorderSizePixel = 0
		toast.Parent = toastContainer
		Components.AddCorner(toast, UDim.new(0, 12))
		Components.AddGradient(toast, topCol or Components.COLORS.GreenTop, botCol or Components.COLORS.GreenBot)
		Components.AddStroke(toast, 2.4)

		local lbl = Components.MakeOutlinedLabel(toast, message, UDim2.fromScale(0.92, 0.78), UDim2.fromScale(0.04, 0.11))
		task.delay(2.1, function()
			if toast.Parent then
				TweenService:Create(toast, TweenInfo.new(0.28), { BackgroundTransparency = 1 }):Play()
				TweenService:Create(lbl, TweenInfo.new(0.28), { TextTransparency = 1 }):Play()
				task.delay(0.32, function()
					if toast.Parent then
						toast:Destroy()
					end
				end)
			end
		end)
	end

	local function refreshInspector(animateOpen: boolean)
		if not selectedTowerModel or not selectedTowerModel.Parent then
			inspector.Visible = false
			menuDock.Visible = true
			return
		end

		local towerId = selectedTowerModel:GetAttribute("TowerId")
		local level = selectedTowerModel:GetAttribute("Level")
		local targetMode = selectedTowerModel:GetAttribute("TargetMode")
		local totalSpent = selectedTowerModel:GetAttribute("TotalSpent")
		if typeof(towerId) ~= "string" or typeof(level) ~= "number" then
			inspector.Visible = false
			menuDock.Visible = true
			return
		end
		local def = Towers.BY_ID[towerId]
		local lvlDef = Towers.GetLevelStats(towerId, level)
		if not def or not lvlDef then
			inspector.Visible = false
			menuDock.Visible = true
			return
		end

		local wasHidden = not inspector.Visible
		inspector.Visible = true
		menuDock.Visible = false
		if animateOpen and wasHidden then
			inspScale.Scale = 0.80
			TweenService:Create(inspScale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end

		Components.SetGradientColors(inspHeaderGrad, def.CardTopColor, def.CardBotColor)
		inspTitle.Text = if level > #def.Levels
			then string.format("%s - Surcharge +%d", def.ShortNameFR, level - #def.Levels)
			else string.format("%s - %s %d/%d", def.ShortNameFR, Localization.Get("Level"), level, #def.Levels)

		if def.AttackKind == "Farm" then
			inspStats.Text = string.format("Production : +%d or / vague\n(3 Fermes maximum)", lvlDef.GoldPerWave or 0)
			targetBtn.Visible = false
		elseif def.AttackKind == "Banner" then
			inspStats.Text = string.format(
				"Aura (%d studs) : +%d%% Dégâts\n+%d%% Portée aux tours voisines",
				lvlDef.Range,
				math.floor((lvlDef.BuffDamagePct or 0) * 100),
				math.floor((lvlDef.BuffRangePct or 0) * 100)
			)
			targetBtn.Visible = false
		else
			targetBtn.Visible = true
			local extra = ""
			if def.AttackKind == "Frost" and lvlDef.SlowFactor then
				extra = string.format(" | Givre -%d%%", math.floor(lvlDef.SlowFactor * 100))
			elseif def.AttackKind == "Mortar" and lvlDef.SplashRadius then
				extra = string.format(" | Zone %d", lvlDef.SplashRadius)
			elseif def.AttackKind == "Tesla" and lvlDef.ChainCount then
				extra = string.format(" | %d cibles", lvlDef.ChainCount)
			elseif def.AttackKind == "Poison" and lvlDef.PoisonDps then
				extra = string.format(" | Venin %d/s", lvlDef.PoisonDps)
			end
			inspStats.Text = string.format(
				"%s: %d   |   %s: %d\n%s: %.2fs%s",
				Localization.Get("Damage"),
				lvlDef.Damage,
				Localization.Get("Range"),
				lvlDef.Range,
				Localization.Get("Cooldown"),
				lvlDef.Cooldown,
				extra
			)
		end

		local gold = if latestPlayerState then (latestPlayerState.Gold or 0) else 0
		local activeCards = if latestPlayerState and latestPlayerState.ActiveCards then latestPlayerState.ActiveCards else {}
		local discPct = math.min(0.50, (activeCards.upgrade_discount or 0) * 0.18)

		local baseCost = Towers.GetUpgradeCost(towerId, level, latestMatchState ~= nil and latestMatchState.IsEndless == true)
		if not baseCost then
			Components.SetActionButtonText(upgradeBtn, Localization.Get("MaxLevel"))
			Components.SetGradientColors(upgradeGrad, Components.COLORS.GoldTop, Components.COLORS.GoldBot)
		else
			local nextCost = math.max(10, math.floor(baseCost * (1 - discPct) + 0.5))
			Components.SetActionButtonText(upgradeBtn, string.format("%s (%s)", Localization.Get("Upgrade"), FormatNumber.Abbreviate(nextCost)))
			if gold >= nextCost then
				Components.SetGradientColors(upgradeGrad, Components.COLORS.GreenTop, Components.COLORS.GreenBot)
			else
				Components.SetGradientColors(upgradeGrad, Components.COLORS.GreyTop, Components.COLORS.GreyBot)
			end
		end

		local modeText = if targetMode == "Strongest"
			then Localization.Get("TargetStrongest")
			elseif targetMode == "Closest" then Localization.Get("TargetClosest")
			else Localization.Get("TargetFirst")
		Components.SetActionButtonText(targetBtn, modeText)

		local labLevels = if latestPlayerState and latestPlayerState.LabLevels then latestPlayerState.LabLevels else {}
		local isDaily = latestMatchState and latestMatchState.IsDaily == true
		local sellRatio = GameConfig.MATCH.SellRefundRatio + (if isDaily then 0 else (labLevels.sell_refund or 0) * 0.04)
		local spent = if typeof(totalSpent) == "number" then totalSpent else def.PlaceCost
		local refund = math.floor(spent * math.min(0.90, sellRatio))
		Components.SetActionButtonText(sellBtn, string.format("%s (+%d)", Localization.Get("Sell"), refund))
	end

	local function refreshActiveCardsStrip(activeCards: { [string]: number }?)
		local pairsList: { { Id: string, Stacks: number } } = {}
		if activeCards then
			for cid, st in pairs(activeCards) do
				if st > 0 and PowerCards.BY_ID[cid] then
					table.insert(pairsList, { Id = cid, Stacks = st })
				end
			end
		end
		table.sort(pairsList, function(a, b)
			return a.Id < b.Id
		end)
		local keyParts: { string } = {}
		for _, item in ipairs(pairsList) do
			table.insert(keyParts, item.Id .. ":" .. tostring(item.Stacks))
		end
		local key = table.concat(keyParts, "|")
		if key == lastCardsKey then
			return
		end
		lastCardsKey = key

		for _, ch in ipairs(activeCardsBar:GetChildren()) do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end

		for i = 1, math.min(8, #pairsList) do
			local item = pairsList[i]
			local def = PowerCards.BY_ID[item.Id]
			if not def then
				continue
			end
			local pill = Instance.new("TextButton")
			pill.Size = UDim2.new(0, 68, 0, 30)
			pill.BackgroundColor3 = Color3.new(1, 1, 1)
			pill.AutoButtonColor = false
			pill.Text = ""
			pill.BorderSizePixel = 0
			pill.Parent = activeCardsBar
			Components.AddCorner(pill, UDim.new(0, 9))
			Components.AddGradient(pill, def.TopColor, def.BotColor)
			Components.AddStroke(pill, 2)

			local txt = if item.Stacks > 1 then string.format("%s x%d", def.ShortFR, item.Stacks) else def.ShortFR
			Components.MakeOutlinedLabel(pill, txt, UDim2.fromScale(0.92, 0.84), UDim2.fromScale(0.04, 0.08))
			pill.MouseButton1Click:Connect(function()
				showToast(def.NameFR .. " : " .. def.DescFR, def.TopColor, def.BotColor)
			end)
		end
	end

	local function refreshTowerDockAffordability()
		if not latestPlayerState then
			return
		end
		local gold = latestPlayerState.Gold or 0
		local isFree = (latestPlayerState.FreeTowersLeftThisWave or 0) > 0
		for _, tid in ipairs(activeLoadoutIds) do
			local def = Towers.BY_ID[tid]
			local card = towerCards[tid]
			if def and card then
				card.SetAffordable(gold >= def.PlaceCost, isFree)
				card.SetSelected(tid == activePlacingId)
			end
		end
	end

	local function updatePlayerState(pState: any)
		latestPlayerState = pState
		if not pState then
			return
		end
		coinsLabel.Text = FormatNumber.Abbreviate(pState.Gold or 0)
		starsLabel.Text = FormatNumber.Abbreviate(pState.Stars or 0)
		questsBtnRef.SetBadge(pState.HasClaimableQuests == true)

		local isDaily = latestMatchState and latestMatchState.IsDaily == true
		local teamIds = if isDaily and pState.DailyTeam then pState.DailyTeam else (pState.Loadout or Towers.STARTER_IDS)
		rebuildTowerDock(teamIds)
		refreshTowerDockAffordability()
		refreshActiveCardsStrip(pState.ActiveCards)
		refreshInspector(false)
	end

	local function updateMatchState(mState: any)
		latestMatchState = mState
		if not mState then
			return
		end

		if latestPlayerState then
			local teamIds = if mState.IsDaily and latestPlayerState.DailyTeam
				then latestPlayerState.DailyTeam
				else (latestPlayerState.Loadout or Towers.STARTER_IDS)
			rebuildTowerDock(teamIds)
			refreshTowerDockAffordability()
		end

		local hp = mState.BaseHP or 0
		local maxHp = mState.MaxBaseHP or GameConfig.MATCH.BaseHealth
		hpLabel.Text = string.format("%d/%d", hp, maxHp)
		local hpRatio = hp / math.max(1, maxHp)
		if hpRatio > 0.5 then
			Components.SetGradientColors(hpGrad, Components.COLORS.BlueTop, Components.COLORS.BlueBot)
		elseif hpRatio > 0.25 then
			Components.SetGradientColors(hpGrad, Components.COLORS.OrangeTop, Components.COLORS.OrangeBot)
		else
			Components.SetGradientColors(hpGrad, Components.COLORS.RedTop, Components.COLORS.RedBot)
		end

		if mState.SpeedMult == 2 then
			speedLbl.Text = Localization.Get("Speed2x")
			Components.SetGradientColors(speedGrad, Components.COLORS.GoldTop, Components.COLORS.GoldBot)
		else
			speedLbl.Text = Localization.Get("Speed1x")
			Components.SetGradientColors(speedGrad, Components.COLORS.OrangeTop, Components.COLORS.OrangeBot)
		end

		-- Prochain rival dans la carte du haut
		local nextRival = mState.NextRival
		if nextRival then
			if mState.IsDaily then
				rivalLbl.Text = string.format("Prochain : %s (+%s pts)", nextRival.Name, FormatNumber.Abbreviate(nextRival.Diff or 0))
			else
				rivalLbl.Text = string.format("Prochain : %s (V.%d)", nextRival.Name, nextRival.TargetWave or 1)
			end
		else
			rivalLbl.Text = "Tu es #1 du classement !"
		end

		local phase = mState.Phase
		local wave = mState.Wave or 0
		local maxWaves = mState.MaxWaves or GameConfig.MATCH.MaxWaves

		if phase == "Ready" then
			waveTitle.Text = Localization.Get("ReadyHint")
			waveTitle.TextColor3 = Components.COLORS.TextDark
			traitBadge.Visible = false
			progBg.Visible = false
			waveActionBtn.Visible = true
			Components.SetActionButtonText(waveActionBtn, Localization.Get("Play"))
		elseif phase == "Playing" then
			local isBossWave = (wave > 0 and wave % 5 == 0)
			if mState.IsEndless then
				waveTitle.Text = string.format("%s %d  •  %s pts", Localization.Get("EndlessWave"), wave, FormatNumber.Abbreviate(mState.TeamScore or 0))
				waveTitle.TextColor3 = Color3.fromRGB(138, 52, 214)
			elseif isBossWave then
				waveTitle.Text = string.format("%s %d / %d", Localization.Get("BossWave"), wave, maxWaves)
				waveTitle.TextColor3 = Color3.fromRGB(168, 48, 198)
			else
				local tag = if mState.IsDaily then "Défi - " else ""
				waveTitle.Text = string.format("%s%s %d / %d", tag, Localization.Get("Wave"), wave, maxWaves)
				waveTitle.TextColor3 = Components.COLORS.TextDark
			end

			local waitingNext = (not mState.WaveSpawning) and (mState.WaveRemaining == 0) and (mState.Intermission or 0) > 0
			local showTraitId = if waitingNext then mState.NextTraitId else mState.CurrentTraitId
			local traitDef = if showTraitId then GameConfig.WAVE_TRAITS[showTraitId] else nil
			if traitDef then
				traitBadge.Visible = true
				traitBadge.BackgroundColor3 = traitDef.BadgeColor
				local prefix = if waitingNext then "Prochaine vague : " else "Trait : "
				traitBadge.Text = string.format("%s%s (%s)", prefix, traitDef.NameFR, traitDef.DescFR)
			else
				traitBadge.Visible = false
			end

			if waitingNext then
				progBg.Visible = false
				waveActionBtn.Visible = true
				Components.SetActionButtonText(
					waveActionBtn,
					string.format("%s (%ds)", Localization.Get("NextWave"), mState.Intermission)
				)
			else
				waveActionBtn.Visible = false
				progBg.Visible = true
				local total = math.max(1, mState.WaveTotal or 1)
				local rem = math.clamp(mState.WaveRemaining or 0, 0, total)
				local doneRatio = math.clamp((total - rem) / total, 0, 1)
				progText.Text = if rem == 1 then "1 restant" else string.format("%d restants", rem)
				TweenService:Create(progFill, TweenInfo.new(0.18), { Size = UDim2.fromScale(doneRatio, 1) }):Play()
			end
		else
			waveTitle.Text = if phase == "VictoryChoice" then Localization.Get("VictoryTitle") else Localization.Get("DefeatTitle")
			traitBadge.Visible = false
			waveActionBtn.Visible = false
			progBg.Visible = false
		end

		-- Vote multijoueur
		local vote = mState.ActiveVote
		if vote then
			voteBanner.Visible = true
			voteLbl.Text = string.format("Vote : %s (%d/%d) - %ds", vote.LabelFR, vote.Yes or 0, vote.Needed or 1, vote.TimeLeft or 0)
		else
			voteBanner.Visible = false
		end

		-- Classement serveur en direct (uniquement a 2+ joueurs)
		local srvList = mState.ServerLeaderboard or {}
		if #srvList >= 2 and phase == "Playing" then
			mpBoard.Visible = true
			local lines: { string } = { "SERVEUR EN DIRECT" }
			for i = 1, math.min(3, #srvList) do
				local row = srvList[i]
				table.insert(lines, string.format("#%d %s: %s", i, row.Name, FormatNumber.Abbreviate(row.Score or 0)))
			end
			mpLbl.Text = table.concat(lines, "\n")
		else
			mpBoard.Visible = false
		end
	end

	local function setCameraMode(isStrategic: boolean)
		if isStrategic then
			camLbl.Text = Localization.Get("CamToChar")
			Components.SetGradientColors(camGrad, Components.COLORS.PurpleTop, Components.COLORS.PurpleBot)
		else
			camLbl.Text = Localization.Get("CamToMap")
			Components.SetGradientColors(camGrad, Components.COLORS.GreenTop, Components.COLORS.GreenBot)
		end
	end

	local function setPlacingTower(towerId: string?)
		activePlacingId = towerId
		for id, card in pairs(towerCards) do
			card.SetSelected(id == towerId)
		end
		if towerId then
			local def = Towers.BY_ID[towerId]
			placeBannerLbl.Text = if def
				then string.format("%s : %s", def.ShortNameFR, Localization.Get("PlaceHint"))
				else Localization.Get("PlaceHint")
			placeBanner.Visible = true
		else
			placeBanner.Visible = false
		end
	end

	local function setSelectedTower(model: Model?)
		selectedTowerModel = model
		refreshInspector(true)
	end

	return {
		UpdatePlayerState = updatePlayerState,
		UpdateMatchState = updateMatchState,
		SetPlacingTower = setPlacingTower,
		SetSelectedTower = setSelectedTower,
		SetCameraMode = setCameraMode,
		ShowToast = showToast,
		GetActiveLoadoutIds = function()
			return activeLoadoutIds
		end,
	}
end

return HUD
