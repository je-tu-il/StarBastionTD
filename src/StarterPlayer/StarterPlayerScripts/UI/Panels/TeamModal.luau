--!strict
-- StarterPlayerScripts/UI/Panels/TeamModal.luau
-- Menu "Equipe" : 2 onglets (Tours + Compagnons).
-- Onglet Tours : debloquer les 4 nouvelles tours en Etoiles + composer son equipe (4 ou 5 slots).
-- Onglet Compagnons : tirage en Etoiles (chances affichees, garantie Epique / 20), collection & equipement.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigFolder = ReplicatedStorage:WaitForChild("Config")
local Towers = require(ConfigFolder:WaitForChild("Towers"))
local Companions = require(ConfigFolder:WaitForChild("Companions"))
local AssetLoader = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("AssetLoader"))
local Components = require(script.Parent.Parent:WaitForChild("Components"))

local TeamModal = {}

export type TeamCallbacks = {
	OnUnlockTower: (towerId: string) -> (),
	OnSetLoadout: (loadout: { string }) -> (),
	OnDrawCompanion: () -> (),
	OnEquipCompanion: (compId: string?) -> (),
	OnClose: () -> (),
}

function TeamModal.Create(screenGui: ScreenGui, callbacks: TeamCallbacks)
	local activeTab = "Towers" -- "Towers" | "Companions"
	local latestState: any = nil

	local modal = Components.CreateModalWindow(
		screenGui,
		"TeamModal",
		"ÉQUIPE & COMPAGNONS",
		Components.COLORS.BlueTop,
		Components.COLORS.BlueBot,
		1.52,
		callbacks.OnClose
	)

	local body = modal.Body

	-- Barre d'onglets en haut
	local tabBar = Instance.new("Frame")
	tabBar.Size = UDim2.fromScale(1, 0.11)
	tabBar.Position = UDim2.fromScale(0, 0)
	tabBar.BackgroundTransparency = 1
	tabBar.ZIndex = 27
	tabBar.Parent = body

	local tabTowersBtn, tabTowersGrad = Components.CreateActionButton(
		tabBar,
		"TOURS (Équipe)",
		"Blue",
		UDim2.fromScale(0.48, 0.90),
		UDim2.fromScale(0, 0.5),
		Vector2.new(0, 0.5),
		nil
	)
	tabTowersBtn.ZIndex = 28

	local tabCompBtn, tabCompGrad = Components.CreateActionButton(
		tabBar,
		"COMPAGNONS",
		"Disabled",
		UDim2.fromScale(0.48, 0.90),
		UDim2.fromScale(1, 0.5),
		Vector2.new(1, 0.5),
		nil
	)
	tabCompBtn.ZIndex = 28

	-- === CONTENU ONGLET TOURS ===
	local towersPane = Instance.new("Frame")
	towersPane.Size = UDim2.fromScale(1, 0.87)
	towersPane.Position = UDim2.fromScale(0, 0.13)
	towersPane.BackgroundTransparency = 1
	towersPane.ZIndex = 27
	towersPane.Parent = body

	local teamInfoLbl = Instance.new("TextLabel")
	teamInfoLbl.Size = UDim2.fromScale(1, 0.09)
	teamInfoLbl.BackgroundTransparency = 1
	teamInfoLbl.Font = Enum.Font.FredokaOne
	teamInfoLbl.Text = "Équipe active : 4 / 4 tours"
	teamInfoLbl.TextColor3 = Components.COLORS.TextDark
	teamInfoLbl.TextXAlignment = Enum.TextXAlignment.Left
	teamInfoLbl.TextScaled = true
	teamInfoLbl.ZIndex = 28
	teamInfoLbl.Parent = towersPane

	local towersScroll = Instance.new("ScrollingFrame")
	towersScroll.Size = UDim2.fromScale(1, 0.89)
	towersScroll.Position = UDim2.fromScale(0, 0.11)
	towersScroll.BackgroundTransparency = 1
	towersScroll.BorderSizePixel = 0
	towersScroll.ScrollBarThickness = 6
	towersScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	towersScroll.CanvasSize = UDim2.fromScale(0, 0)
	towersScroll.ZIndex = 27
	towersScroll.Parent = towersPane

	local tGrid = Instance.new("UIGridLayout")
	tGrid.CellSize = UDim2.new(0.485, 0, 0, 96)
	tGrid.CellPadding = UDim2.new(0.02, 0, 0, 10)
	tGrid.SortOrder = Enum.SortOrder.LayoutOrder
	tGrid.Parent = towersScroll

	-- === CONTENU ONGLET COMPAGNONS ===
	local compPane = Instance.new("Frame")
	compPane.Size = UDim2.fromScale(1, 0.87)
	compPane.Position = UDim2.fromScale(0, 0.13)
	compPane.BackgroundTransparency = 1
	compPane.Visible = false
	compPane.ZIndex = 27
	compPane.Parent = body

	local summonBox = Instance.new("Frame")
	summonBox.Size = UDim2.fromScale(1, 0.24)
	summonBox.BackgroundColor3 = Components.COLORS.CardBg
	summonBox.BorderSizePixel = 0
	summonBox.ZIndex = 27
	summonBox.Parent = compPane
	Components.AddCorner(summonBox, UDim.new(0, 14))
	Components.AddStroke(summonBox, 2.4)

	local oddsLbl = Instance.new("TextLabel")
	oddsLbl.Size = UDim2.fromScale(0.60, 0.84)
	oddsLbl.Position = UDim2.fromScale(0.03, 0.08)
	oddsLbl.BackgroundTransparency = 1
	oddsLbl.Font = Enum.Font.FredokaOne
	oddsLbl.Text = "Chances : Commun 65% | Rare 27% | Épique 8%\nDoublon = +15% bonus | Garantie Épique : 0/20"
	oddsLbl.TextColor3 = Components.COLORS.TextDark
	oddsLbl.TextXAlignment = Enum.TextXAlignment.Left
	oddsLbl.TextWrapped = true
	oddsLbl.TextScaled = true
	oddsLbl.ZIndex = 28
	oddsLbl.Parent = summonBox

	local drawBtn, drawGrad = Components.CreateActionButton(
		summonBox,
		string.format("TIRER (%d Étoiles)", Companions.DRAW_COST_STARS),
		"Buy",
		UDim2.fromScale(0.33, 0.72),
		UDim2.fromScale(0.97, 0.5),
		Vector2.new(1, 0.5),
		callbacks.OnDrawCompanion
	)
	drawBtn.ZIndex = 28

	local compScroll = Instance.new("ScrollingFrame")
	compScroll.Size = UDim2.fromScale(1, 0.73)
	compScroll.Position = UDim2.fromScale(0, 0.27)
	compScroll.BackgroundTransparency = 1
	compScroll.BorderSizePixel = 0
	compScroll.ScrollBarThickness = 6
	compScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	compScroll.CanvasSize = UDim2.fromScale(0, 0)
	compScroll.ZIndex = 27
	compScroll.Parent = compPane

	local cGrid = Instance.new("UIGridLayout")
	cGrid.CellSize = UDim2.new(0.485, 0, 0, 84)
	cGrid.CellPadding = UDim2.new(0.02, 0, 0, 8)
	cGrid.SortOrder = Enum.SortOrder.LayoutOrder
	cGrid.Parent = compScroll

	local function updateTabVisuals()
		towersPane.Visible = (activeTab == "Towers")
		compPane.Visible = (activeTab == "Companions")
		if activeTab == "Towers" then
			Components.SetGradientColors(tabTowersGrad, Components.COLORS.BlueTop, Components.COLORS.BlueBot)
			Components.SetGradientColors(tabCompGrad, Components.COLORS.GreyTop, Components.COLORS.GreyBot)
		else
			Components.SetGradientColors(tabTowersGrad, Components.COLORS.GreyTop, Components.COLORS.GreyBot)
			Components.SetGradientColors(tabCompGrad, Components.COLORS.PurpleTop, Components.COLORS.PurpleBot)
		end
	end

	tabTowersBtn.MouseButton1Click:Connect(function()
		activeTab = "Towers"
		updateTabVisuals()
	end)
	tabCompBtn.MouseButton1Click:Connect(function()
		activeTab = "Companions"
		updateTabVisuals()
	end)

	local function refresh(pState: any)
		latestState = pState
		if not pState then
			return
		end
		local stars = pState.Stars or 0
		local unlocked = pState.UnlockedTowers or {}
		local loadout: { string } = pState.Loadout or Towers.STARTER_IDS
		local maxSlots = pState.MaxTeamSize or 4

		local inLoadout: { [string]: boolean } = {}
		for _, id in ipairs(loadout) do
			inLoadout[id] = true
		end

		teamInfoLbl.Text = string.format(
			"Équipe active : %d / %d tours   |   Tes Étoiles : %d",
			#loadout,
			maxSlots,
			stars
		)

		-- Reconstruit les cartes de tours
		for _, ch in ipairs(towersScroll:GetChildren()) do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end

		for idx, tDef in ipairs(Towers.LIST) do
			local isUnlocked = unlocked[tDef.Id] == true or tDef.StarCost == 0
			local isEquipped = inLoadout[tDef.Id] == true

			local card = Instance.new("Frame")
			card.LayoutOrder = idx
			card.BackgroundColor3 = if isEquipped then Color3.fromRGB(224, 248, 228) else Components.COLORS.CardBg
			card.BorderSizePixel = 0
			card.ZIndex = 28
			card.Parent = towersScroll
			Components.AddCorner(card, UDim.new(0, 14))
			Components.AddStroke(card, 2.4, if isEquipped then Color3.fromRGB(48, 174, 68) else Components.COLORS.Outline)

			local badge = Instance.new("Frame")
			badge.Size = UDim2.fromScale(0.16, 0.72)
			badge.Position = UDim2.fromScale(0.03, 0.14)
			badge.BackgroundColor3 = Color3.new(1, 1, 1)
			badge.BorderSizePixel = 0
			badge.ZIndex = 29
			badge.Parent = card
			Components.AddCorner(badge, UDim.new(0, 10))
			Components.AddGradient(badge, tDef.CardTopColor, tDef.CardBotColor)
			Components.AddStroke(badge, 2)
			Components.CreateModelPreview(badge, AssetLoader.CreateTowerModel(tDef.AttackKind, 1, tDef.ModelName)).ZIndex = 30

			local title = Instance.new("TextLabel")
			title.Size = UDim2.fromScale(0.46, 0.34)
			title.Position = UDim2.fromScale(0.22, 0.08)
			title.BackgroundTransparency = 1
			title.Font = Enum.Font.FredokaOne
			title.Text = tDef.NameFR
			title.TextColor3 = Components.COLORS.TextDark
			title.TextXAlignment = Enum.TextXAlignment.Left
			title.TextScaled = true
			title.ZIndex = 29
			title.Parent = card

			local role = Instance.new("TextLabel")
			role.Size = UDim2.fromScale(0.46, 0.46)
			role.Position = UDim2.fromScale(0.22, 0.44)
			role.BackgroundTransparency = 1
			role.Font = Enum.Font.FredokaOne
			role.Text = string.format("%s (%d or)", tDef.RoleFR, tDef.PlaceCost)
			role.TextColor3 = Components.COLORS.TextMuted
			role.TextXAlignment = Enum.TextXAlignment.Left
			role.TextWrapped = true
			role.TextScaled = true
			role.ZIndex = 29
			role.Parent = card

			if not isUnlocked then
				local canBuy = stars >= tDef.StarCost
				local buyBtn = Components.CreateActionButton(
					card,
					string.format("%d Étoiles", tDef.StarCost),
					if canBuy then "Buy" else "Disabled",
					UDim2.fromScale(0.28, 0.64),
					UDim2.fromScale(0.97, 0.5),
					Vector2.new(1, 0.5),
					function()
						callbacks.OnUnlockTower(tDef.Id)
					end
				)
				buyBtn.ZIndex = 29
			else
				local btnStyle: "Danger" | "Buy" | "Disabled" = if isEquipped
					then "Danger"
					elseif #loadout < maxSlots then "Buy"
					else "Disabled"
				local btnText = if isEquipped then "Retirer" elseif #loadout < maxSlots then "Équiper" else "Plein"
				local eqBtn = Components.CreateActionButton(
					card,
					btnText,
					btnStyle,
					UDim2.fromScale(0.28, 0.64),
					UDim2.fromScale(0.97, 0.5),
					Vector2.new(1, 0.5),
					function()
						local nextList = table.clone(loadout)
						if isEquipped then
							if #nextList <= 1 then
								return
							end
							for i, id in ipairs(nextList) do
								if id == tDef.Id then
									table.remove(nextList, i)
									break
								end
							end
						else
							if #nextList >= maxSlots then
								return
							end
							table.insert(nextList, tDef.Id)
						end
						callbacks.OnSetLoadout(nextList)
					end
				)
				eqBtn.ZIndex = 29
			end
		end

		-- === ONGLET COMPAGNONS ===
		local pity = pState.CompanionPity or 0
		oddsLbl.Text = string.format(
			"Chances : Commun 65%% | Rare 27%% | Épique 8%%\nDoublon = +15%% bonus | Garantie Épique : %d / %d",
			pity,
			Companions.PITY_EPIC_THRESHOLD
		)
		if stars >= Companions.DRAW_COST_STARS then
			Components.SetGradientColors(drawGrad, Components.COLORS.GreenTop, Components.COLORS.GreenBot)
		else
			Components.SetGradientColors(drawGrad, Components.COLORS.GreyTop, Components.COLORS.GreyBot)
		end

		for _, ch in ipairs(compScroll:GetChildren()) do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end

		local owned: { [string]: number } = pState.Companions or {}
		local equippedId: string? = pState.EquippedCompanion

		for idx, cDef in ipairs(Companions.LIST) do
			local lv = owned[cDef.Id] or 0
			local isOwned = lv > 0
			local isEq = equippedId == cDef.Id
			local rCols = Companions.RARITY_COLORS[cDef.Rarity] or Companions.RARITY_COLORS.Commun

			local card = Instance.new("Frame")
			card.LayoutOrder = idx
			card.BackgroundColor3 = if isEq then Color3.fromRGB(236, 224, 255) elseif isOwned then Components.COLORS.CardBg else Color3.fromRGB(224, 228, 236)
			card.BorderSizePixel = 0
			card.ZIndex = 28
			card.Parent = compScroll
			Components.AddCorner(card, UDim.new(0, 12))
			Components.AddStroke(card, 2.2, if isEq then Components.COLORS.PurpleBot else Components.COLORS.Outline)

			local orb = Instance.new("Frame")
			orb.Size = UDim2.fromScale(0.14, 0.66)
			orb.Position = UDim2.fromScale(0.03, 0.17)
			orb.BackgroundColor3 = if isOwned then cDef.BodyColor else Color3.fromRGB(148, 154, 168)
			orb.BorderSizePixel = 0
			orb.ZIndex = 29
			orb.Parent = card
			Components.AddCorner(orb, UDim.new(0.45, 0))
			Components.AddStroke(orb, 2)
			local pv = Components.CreateModelPreview(orb, AssetLoader.CreateCompanionModel(cDef.ShapeKind, cDef.BodyColor, cDef.AccentColor, cDef.ModelName))
			pv.ZIndex = 30
			if isOwned then
				orb.BackgroundColor3 = rCols.Top
			else
				-- Silhouette mystere tant qu'il n'est pas obtenu
				pv.ImageColor3 = Color3.fromRGB(40, 44, 56)
			end

			local nameStr = if isOwned
				then string.format("%s (Niv.%d)", cDef.NameFR, lv)
				else string.format("%s [%s]", cDef.NameFR, cDef.Rarity)
			local title = Instance.new("TextLabel")
			title.Size = UDim2.fromScale(0.52, 0.36)
			title.Position = UDim2.fromScale(0.20, 0.08)
			title.BackgroundTransparency = 1
			title.Font = Enum.Font.FredokaOne
			title.Text = nameStr
			title.TextColor3 = if isOwned then Components.COLORS.TextDark else Components.COLORS.TextMuted
			title.TextXAlignment = Enum.TextXAlignment.Left
			title.TextScaled = true
			title.ZIndex = 29
			title.Parent = card

			local desc = Instance.new("TextLabel")
			desc.Size = UDim2.fromScale(0.52, 0.44)
			desc.Position = UDim2.fromScale(0.20, 0.48)
			desc.BackgroundTransparency = 1
			desc.Font = Enum.Font.FredokaOne
			desc.Text = string.format("[%s] %s", cDef.Rarity, cDef.DescFR)
			desc.TextColor3 = if isOwned then rCols.Bot else Components.COLORS.TextMuted
			desc.TextXAlignment = Enum.TextXAlignment.Left
			desc.TextWrapped = true
			desc.TextScaled = true
			desc.ZIndex = 29
			desc.Parent = card

			if isOwned then
				local btn = Components.CreateActionButton(
					card,
					if isEq then "Retirer" else "Équiper",
					if isEq then "Danger" else "Buy",
					UDim2.fromScale(0.24, 0.60),
					UDim2.fromScale(0.97, 0.5),
					Vector2.new(1, 0.5),
					function()
						callbacks.OnEquipCompanion(if isEq then nil else cDef.Id)
					end
				)
				btn.ZIndex = 29
			end
		end
	end

	updateTabVisuals()

	return {
		SetOpen = modal.SetOpen,
		IsOpen = modal.IsOpen,
		Refresh = refresh,
	}
end

return TeamModal
