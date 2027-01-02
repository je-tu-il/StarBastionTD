--!strict
-- StarterPlayerScripts/UI/Panels/LabModal.luau
-- Menu "Labo" : 2 onglets (Ameliorations permanentes en Etoiles + Renaissance a partir du niveau 10).
-- Avant de confirmer une Renaissance, montre clairement ce qu'on perd, ce qu'on garde et ce qu'on gagne.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigFolder = ReplicatedStorage:WaitForChild("Config")
local ProgressionConfig = require(ConfigFolder:WaitForChild("ProgressionConfig"))
local Components = require(script.Parent.Parent:WaitForChild("Components"))

local LabModal = {}

export type LabCallbacks = {
	OnBuyLabUpgrade: (upgradeId: string) -> (),
	OnDoRebirth: () -> (),
	OnClose: () -> (),
}

function LabModal.Create(screenGui: ScreenGui, callbacks: LabCallbacks)
	local activeTab = "Lab" -- "Lab" | "Rebirth"

	local modal = Components.CreateModalWindow(
		screenGui,
		"LabModal",
		"LABO & RENAISSANCE",
		Components.COLORS.PurpleTop,
		Components.COLORS.PurpleBot,
		1.52,
		callbacks.OnClose
	)

	local body = modal.Body

	-- Onglets
	local tabBar = Instance.new("Frame")
	tabBar.Size = UDim2.fromScale(1, 0.11)
	tabBar.BackgroundTransparency = 1
	tabBar.ZIndex = 27
	tabBar.Parent = body

	local tabLabBtn, tabLabGrad = Components.CreateActionButton(
		tabBar,
		"AMÉLIORATIONS LABO",
		"Purple",
		UDim2.fromScale(0.48, 0.90),
		UDim2.fromScale(0, 0.5),
		Vector2.new(0, 0.5),
		nil
	)
	tabLabBtn.ZIndex = 28

	local tabRebirthBtn, tabRebirthGrad = Components.CreateActionButton(
		tabBar,
		"RENAISSANCE (Niv. 10)",
		"Disabled",
		UDim2.fromScale(0.48, 0.90),
		UDim2.fromScale(1, 0.5),
		Vector2.new(1, 0.5),
		nil
	)
	tabRebirthBtn.ZIndex = 28

	-- === ONGLET LABO ===
	local labPane = Instance.new("Frame")
	labPane.Size = UDim2.fromScale(1, 0.87)
	labPane.Position = UDim2.fromScale(0, 0.13)
	labPane.BackgroundTransparency = 1
	labPane.ZIndex = 27
	labPane.Parent = body

	local labHeaderLbl = Instance.new("TextLabel")
	labHeaderLbl.Size = UDim2.fromScale(1, 0.09)
	labHeaderLbl.BackgroundTransparency = 1
	labHeaderLbl.Font = Enum.Font.FredokaOne
	labHeaderLbl.Text = "Améliorations permanentes (désactivées en Défi du jour)"
	labHeaderLbl.TextColor3 = Components.COLORS.TextDark
	labHeaderLbl.TextXAlignment = Enum.TextXAlignment.Left
	labHeaderLbl.TextScaled = true
	labHeaderLbl.ZIndex = 28
	labHeaderLbl.Parent = labPane

	local labScroll = Instance.new("ScrollingFrame")
	labScroll.Size = UDim2.fromScale(1, 0.89)
	labScroll.Position = UDim2.fromScale(0, 0.11)
	labScroll.BackgroundTransparency = 1
	labScroll.BorderSizePixel = 0
	labScroll.ScrollBarThickness = 6
	labScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	labScroll.CanvasSize = UDim2.fromScale(0, 0)
	labScroll.ZIndex = 27
	labScroll.Parent = labPane

	local lList = Instance.new("UIListLayout")
	lList.Padding = UDim.new(0, 8)
	lList.SortOrder = Enum.SortOrder.LayoutOrder
	lList.Parent = labScroll

	-- === ONGLET RENAISSANCE ===
	local rebirthPane = Instance.new("Frame")
	rebirthPane.Size = UDim2.fromScale(1, 0.87)
	rebirthPane.Position = UDim2.fromScale(0, 0.13)
	rebirthPane.BackgroundTransparency = 1
	rebirthPane.Visible = false
	rebirthPane.ZIndex = 27
	rebirthPane.Parent = body

	local statusCard = Instance.new("Frame")
	statusCard.Size = UDim2.fromScale(1, 0.18)
	statusCard.BackgroundColor3 = Color3.fromRGB(255, 246, 224)
	statusCard.BorderSizePixel = 0
	statusCard.ZIndex = 28
	statusCard.Parent = rebirthPane
	Components.AddCorner(statusCard, UDim.new(0, 14))
	Components.AddStroke(statusCard, 2.4, Components.COLORS.GoldBot)

	local rbStatusLbl = Instance.new("TextLabel")
	rbStatusLbl.Size = UDim2.fromScale(0.94, 0.80)
	rbStatusLbl.Position = UDim2.fromScale(0.03, 0.10)
	rbStatusLbl.BackgroundTransparency = 1
	rbStatusLbl.Font = Enum.Font.FredokaOne
	rbStatusLbl.Text = "Renaissances : 0  |  Niveau : 1 / 10"
	rbStatusLbl.TextColor3 = Components.COLORS.TextDark
	rbStatusLbl.TextScaled = true
	rbStatusLbl.ZIndex = 29
	rbStatusLbl.Parent = statusCard

	local function makeInfoCol(title: string, colBg: Color3, titleCol: Color3, posX: number): TextLabel
		local box = Instance.new("Frame")
		box.Size = UDim2.fromScale(0.32, 0.56)
		box.Position = UDim2.fromScale(posX, 0.21)
		box.BackgroundColor3 = colBg
		box.BorderSizePixel = 0
		box.ZIndex = 28
		box.Parent = rebirthPane
		Components.AddCorner(box, UDim.new(0, 14))
		Components.AddStroke(box, 2.2)

		local hdr = Instance.new("TextLabel")
		hdr.Size = UDim2.fromScale(0.90, 0.20)
		hdr.Position = UDim2.fromScale(0.05, 0.05)
		hdr.BackgroundTransparency = 1
		hdr.Font = Enum.Font.FredokaOne
		hdr.Text = title
		hdr.TextColor3 = titleCol
		hdr.TextScaled = true
		hdr.ZIndex = 29
		hdr.Parent = box

		local txt = Instance.new("TextLabel")
		txt.Size = UDim2.fromScale(0.90, 0.70)
		txt.Position = UDim2.fromScale(0.05, 0.26)
		txt.BackgroundTransparency = 1
		txt.Font = Enum.Font.FredokaOne
		txt.Text = ""
		txt.TextColor3 = Components.COLORS.TextDark
		txt.TextWrapped = true
		txt.TextYAlignment = Enum.TextYAlignment.Top
		txt.TextScaled = true
		txt.ZIndex = 29
		txt.Parent = box
		return txt
	end

	local lostLbl = makeInfoCol("TU PERDS", Color3.fromRGB(255, 232, 232), Color3.fromRGB(196, 44, 54), 0)
	local keptLbl = makeInfoCol("TU GARDES", Color3.fromRGB(232, 242, 255), Color3.fromRGB(38, 114, 206), 0.34)
	local gainLbl = makeInfoCol("TU GAGNES", Color3.fromRGB(228, 250, 232), Color3.fromRGB(38, 152, 66), 0.68)

	lostLbl.Text = "• Niveau remis à 1\n• Étoiles remises à 0\n• Améliorations du Labo"
	keptLbl.Text = "• Toutes tes Tours débloquées\n• Tous tes Compagnons\n• Records, Difficultés et Série"

	local rebirthBtn, rebirthGrad = Components.CreateActionButton(
		rebirthPane,
		"RENAÎTRE (Niv. 10 requis)",
		"Disabled",
		UDim2.fromScale(0.64, 0.17),
		UDim2.fromScale(0.5, 0.90),
		Vector2.new(0.5, 0.5),
		callbacks.OnDoRebirth
	)
	rebirthBtn.ZIndex = 29

	local function updateTabs()
		labPane.Visible = (activeTab == "Lab")
		rebirthPane.Visible = (activeTab == "Rebirth")
		if activeTab == "Lab" then
			Components.SetGradientColors(tabLabGrad, Components.COLORS.PurpleTop, Components.COLORS.PurpleBot)
			Components.SetGradientColors(tabRebirthGrad, Components.COLORS.GreyTop, Components.COLORS.GreyBot)
		else
			Components.SetGradientColors(tabLabGrad, Components.COLORS.GreyTop, Components.COLORS.GreyBot)
			Components.SetGradientColors(tabRebirthGrad, Components.COLORS.GoldTop, Components.COLORS.GoldBot)
		end
	end

	tabLabBtn.MouseButton1Click:Connect(function()
		activeTab = "Lab"
		updateTabs()
	end)
	tabRebirthBtn.MouseButton1Click:Connect(function()
		activeTab = "Rebirth"
		updateTabs()
	end)

	local function refresh(pState: any)
		if not pState then
			return
		end
		local stars = pState.Stars or 0
		local level = pState.Level or 1
		local xp = pState.XP or 0
		local xpNext = pState.XpForNext or 100
		local rebirths = pState.Rebirths or 0
		local labLevels = pState.LabLevels or {}

		labHeaderLbl.Text = string.format(
			"Étoiles : %d   |   Niv. %d (%d/%d XP)   |   Bonus Labo désactivés en Défi",
			stars,
			level,
			xp,
			xpNext
		)

		for _, ch in ipairs(labScroll:GetChildren()) do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end

		for _, upg in ipairs(ProgressionConfig.LAB_UPGRADES) do
			local lv = labLevels[upg.Id] or 0
			local isMax = lv >= upg.MaxLevel
			local cost = if isMax then 0 else upg.Costs[lv + 1]
			local canBuy = (not isMax) and (stars >= cost)

			local row = Instance.new("Frame")
			row.LayoutOrder = upg.Order
			row.Size = UDim2.new(0.98, 0, 0, 66)
			row.BackgroundColor3 = Components.COLORS.CardBg
			row.BorderSizePixel = 0
			row.ZIndex = 28
			row.Parent = labScroll
			Components.AddCorner(row, UDim.new(0, 14))
			Components.AddStroke(row, 2.2)

			local nameLbl = Instance.new("TextLabel")
			nameLbl.Size = UDim2.fromScale(0.64, 0.42)
			nameLbl.Position = UDim2.fromScale(0.03, 0.08)
			nameLbl.BackgroundTransparency = 1
			nameLbl.Font = Enum.Font.FredokaOne
			nameLbl.Text = string.format("%s  (Niv. %d/%d) — %s", upg.NameFR, lv, upg.MaxLevel, upg.FormatValue(lv))
			nameLbl.TextColor3 = Components.COLORS.TextDark
			nameLbl.TextXAlignment = Enum.TextXAlignment.Left
			nameLbl.TextScaled = true
			nameLbl.ZIndex = 29
			nameLbl.Parent = row

			local descLbl = Instance.new("TextLabel")
			descLbl.Size = UDim2.fromScale(0.64, 0.40)
			descLbl.Position = UDim2.fromScale(0.03, 0.52)
			descLbl.BackgroundTransparency = 1
			descLbl.Font = Enum.Font.FredokaOne
			descLbl.Text = upg.DescFR
			descLbl.TextColor3 = Components.COLORS.TextMuted
			descLbl.TextXAlignment = Enum.TextXAlignment.Left
			descLbl.TextScaled = true
			descLbl.ZIndex = 29
			descLbl.Parent = row

			local btnStyle: "Max" | "Buy" | "Disabled" = if isMax then "Max" elseif canBuy then "Buy" else "Disabled"
			local btnTxt = if isMax then "MAX" else string.format("%d Étoiles", cost)
			local btn = Components.CreateActionButton(
				row,
				btnTxt,
				btnStyle,
				UDim2.fromScale(0.28, 0.68),
				UDim2.fromScale(0.97, 0.5),
				Vector2.new(1, 0.5),
				function()
					if not isMax then
						callbacks.OnBuyLabUpgrade(upg.Id)
					end
				end
			)
			btn.ZIndex = 29
		end

		-- === RENAISSANCE ===
		local curMult = ProgressionConfig.GetRebirthMultiplier(rebirths)
		local nextMult = ProgressionConfig.GetRebirthMultiplier(rebirths + 1)
		local nextTier = ProgressionConfig.GetPrestigeTier(rebirths + 1)
		local canRebirth = level >= ProgressionConfig.REBIRTH_MIN_LEVEL

		rbStatusLbl.Text = string.format(
			"Renaissances : %d (×%.1f Étoiles & XP)   |   Niveau actuel : %d / %d",
			rebirths,
			curMult,
			level,
			ProgressionConfig.REBIRTH_MIN_LEVEL
		)

		local slotLine = if rebirths == 0
			then "• +1 emplacement d'équipe (5 tours !)\n"
			else "• 5 emplacements d'équipe conservés\n"
		gainLbl.Text = string.format(
			"• Étoiles & XP : ×%.1f -> ×%.1f permanent\n%s• Aura & Château : %s",
			curMult,
			nextMult,
			slotLine,
			nextTier.NameFR
		)

		if canRebirth then
			Components.SetActionButtonText(rebirthBtn, "CONFIRMER LA RENAISSANCE !")
			Components.SetGradientColors(rebirthGrad, Components.COLORS.GreenTop, Components.COLORS.GreenBot)
		else
			Components.SetActionButtonText(
				rebirthBtn,
				string.format("Atteins le niveau %d (actuel : %d)", ProgressionConfig.REBIRTH_MIN_LEVEL, level)
			)
			Components.SetGradientColors(rebirthGrad, Components.COLORS.GreyTop, Components.COLORS.GreyBot)
		end
	end

	updateTabs()

	return {
		SetOpen = modal.SetOpen,
		IsOpen = modal.IsOpen,
		Refresh = refresh,
	}
end

return LabModal
