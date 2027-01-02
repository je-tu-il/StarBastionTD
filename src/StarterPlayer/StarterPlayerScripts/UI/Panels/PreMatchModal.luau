--!strict
-- StarterPlayerScripts/UI/Panels/PreMatchModal.luau
-- Ecran d'avant-partie : difficulte (Facile/Normal/Difficile/Cauchemar), equipe de tours,
-- "Defi du jour" et gros bouton "JOUER" sur une seule fenetre claire.
-- Un nouveau joueur peut cliquer JOUER immediatement sans rien regler.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigFolder = ReplicatedStorage:WaitForChild("Config")
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig"))
local Towers = require(ConfigFolder:WaitForChild("Towers"))
local Components = require(script.Parent.Parent:WaitForChild("Components"))

local PreMatchModal = {}

export type PreMatchCallbacks = {
	OnStartMatch: (difficultyId: string, isDaily: boolean) -> (),
	OnOpenTeam: () -> (),
	OnClose: () -> (),
}

function PreMatchModal.Create(screenGui: ScreenGui, callbacks: PreMatchCallbacks)
	local selectedDiff = "normal"
	local latestPlayer: any = nil

	local modal = Components.CreateModalWindow(
		screenGui,
		"PreMatchModal",
		"PRÉPARER LA PARTIE",
		Components.COLORS.BlueTop,
		Components.COLORS.BlueBot,
		1.55,
		callbacks.OnClose
	)

	local body = modal.Body

	-- === 1. SECTION DIFFICULTE (haut) ===
	local diffLabel = Instance.new("TextLabel")
	diffLabel.Size = UDim2.fromScale(1, 0.09)
	diffLabel.Position = UDim2.fromScale(0, 0.01)
	diffLabel.BackgroundTransparency = 1
	diffLabel.Font = Enum.Font.FredokaOne
	diffLabel.Text = "CHOISIS LA DIFFICULTÉ"
	diffLabel.TextColor3 = Components.COLORS.TextDark
	diffLabel.TextXAlignment = Enum.TextXAlignment.Left
	diffLabel.TextScaled = true
	diffLabel.ZIndex = 27
	diffLabel.Parent = body

	local diffRow = Instance.new("Frame")
	diffRow.Size = UDim2.fromScale(1, 0.23)
	diffRow.Position = UDim2.fromScale(0, 0.11)
	diffRow.BackgroundTransparency = 1
	diffRow.ZIndex = 27
	diffRow.Parent = body

	local diffLayout = Instance.new("UIListLayout")
	diffLayout.FillDirection = Enum.FillDirection.Horizontal
	diffLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	diffLayout.SortOrder = Enum.SortOrder.LayoutOrder
	diffLayout.Padding = UDim.new(0.02, 0)
	diffLayout.Parent = diffRow

	local diffCards: { [string]: { Btn: TextButton, Grad: UIGradient, Stroke: UIStroke, Sub: TextLabel } } = {}
	for _, diff in ipairs(GameConfig.DIFFICULTIES) do
		local btn = Instance.new("TextButton")
		btn.Name = "Diff_" .. diff.Id
		btn.LayoutOrder = diff.Order
		btn.Size = UDim2.fromScale(0.235, 1)
		btn.BackgroundColor3 = Color3.new(1, 1, 1)
		btn.AutoButtonColor = false
		btn.Text = ""
		btn.BorderSizePixel = 0
		btn.ZIndex = 27
		btn.Parent = diffRow
		Components.AddCorner(btn, UDim.new(0, 14))
		local grad = Components.AddGradient(btn, diff.ColorTop, diff.ColorBot)
		local stroke = Components.AddStroke(btn, 3)

		local title = Components.MakeOutlinedLabel(btn, diff.NameFR, UDim2.fromScale(0.92, 0.42), UDim2.fromScale(0.04, 0.08))
		title.ZIndex = 28

		local sub = Components.MakeOutlinedLabel(
			btn,
			string.format("Étoiles ×%.2g", diff.StarMult),
			UDim2.fromScale(0.92, 0.36),
			UDim2.fromScale(0.04, 0.54)
		)
		sub.ZIndex = 28

		btn.MouseButton1Click:Connect(function()
			local unlocked = if latestPlayer and latestPlayer.UnlockedDifficulties
				then latestPlayer.UnlockedDifficulties[diff.Id] == true
				else (diff.Id == "easy" or diff.Id == "normal")
			if not unlocked then
				return
			end
			selectedDiff = diff.Id
			for id, card in pairs(diffCards) do
				card.Stroke.Color = if id == selectedDiff then Color3.fromRGB(255, 224, 72) else Components.COLORS.Outline
				card.Stroke.Thickness = if id == selectedDiff then 4.5 else 3
			end
		end)

		diffCards[diff.Id] = { Btn = btn, Grad = grad, Stroke = stroke, Sub = sub }
	end

	-- === 2. SECTION EQUIPE DE TOURS (milieu) ===
	local teamPanel = Instance.new("Frame")
	teamPanel.Size = UDim2.fromScale(1, 0.25)
	teamPanel.Position = UDim2.fromScale(0, 0.38)
	teamPanel.BackgroundColor3 = Components.COLORS.CardBg
	teamPanel.BorderSizePixel = 0
	teamPanel.ZIndex = 27
	teamPanel.Parent = body
	Components.AddCorner(teamPanel, UDim.new(0, 14))
	Components.AddStroke(teamPanel, 2.4)

	local teamTitle = Instance.new("TextLabel")
	teamTitle.Size = UDim2.fromScale(0.58, 0.32)
	teamTitle.Position = UDim2.fromScale(0.03, 0.08)
	teamTitle.BackgroundTransparency = 1
	teamTitle.Font = Enum.Font.FredokaOne
	teamTitle.Text = "TON ÉQUIPE DE TOURS"
	teamTitle.TextColor3 = Components.COLORS.TextDark
	teamTitle.TextXAlignment = Enum.TextXAlignment.Left
	teamTitle.TextScaled = true
	teamTitle.ZIndex = 28
	teamTitle.Parent = teamPanel

	local editTeamBtn = Components.CreateActionButton(
		teamPanel,
		"Modifier l'équipe",
		"Purple",
		UDim2.fromScale(0.32, 0.36),
		UDim2.fromScale(0.97, 0.24),
		Vector2.new(1, 0.5),
		function()
			callbacks.OnOpenTeam()
		end
	)
	editTeamBtn.ZIndex = 28

	local teamSlotsFrame = Instance.new("Frame")
	teamSlotsFrame.Size = UDim2.fromScale(0.94, 0.46)
	teamSlotsFrame.Position = UDim2.fromScale(0.03, 0.48)
	teamSlotsFrame.BackgroundTransparency = 1
	teamSlotsFrame.ZIndex = 28
	teamSlotsFrame.Parent = teamPanel

	local slotLayout = Instance.new("UIListLayout")
	slotLayout.FillDirection = Enum.FillDirection.Horizontal
	slotLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	slotLayout.Padding = UDim.new(0.02, 0)
	slotLayout.Parent = teamSlotsFrame

	-- === 3. BAS : DEFI DU JOUR (gauche) + GROS BOUTON JOUER (droite) ===
	local dailyCard = Instance.new("Frame")
	dailyCard.Size = UDim2.fromScale(0.48, 0.31)
	dailyCard.Position = UDim2.fromScale(0, 0.67)
	dailyCard.BackgroundColor3 = Color3.fromRGB(255, 246, 224)
	dailyCard.BorderSizePixel = 0
	dailyCard.ZIndex = 27
	dailyCard.Parent = body
	Components.AddCorner(dailyCard, UDim.new(0, 14))
	Components.AddStroke(dailyCard, 2.6, Color3.fromRGB(214, 140, 26))

	local dailyTitle = Instance.new("TextLabel")
	dailyTitle.Size = UDim2.fromScale(0.92, 0.28)
	dailyTitle.Position = UDim2.fromScale(0.04, 0.06)
	dailyTitle.BackgroundTransparency = 1
	dailyTitle.Font = Enum.Font.FredokaOne
	dailyTitle.Text = "DÉFI DU JOUR (ÉQUITABLE)"
	dailyTitle.TextColor3 = Color3.fromRGB(168, 92, 16)
	dailyTitle.TextXAlignment = Enum.TextXAlignment.Left
	dailyTitle.TextScaled = true
	dailyTitle.ZIndex = 28
	dailyTitle.Parent = dailyCard

	local dailyDesc = Instance.new("TextLabel")
	dailyDesc.Size = UDim2.fromScale(0.92, 0.28)
	dailyDesc.Position = UDim2.fromScale(0.04, 0.33)
	dailyDesc.BackgroundTransparency = 1
	dailyDesc.Font = Enum.Font.FredokaOne
	dailyDesc.Text = "Même graine, équipe imposée, bonus désactivés."
	dailyDesc.TextColor3 = Components.COLORS.TextDark
	dailyDesc.TextXAlignment = Enum.TextXAlignment.Left
	dailyDesc.TextWrapped = true
	dailyDesc.TextScaled = true
	dailyDesc.ZIndex = 28
	dailyDesc.Parent = dailyCard

	local dailyBtn = Components.CreateActionButton(
		dailyCard,
		"DÉFI DU JOUR",
		"Max",
		UDim2.fromScale(0.88, 0.32),
		UDim2.fromScale(0.5, 0.80),
		Vector2.new(0.5, 0.5),
		function()
			callbacks.OnStartMatch("normal", true)
		end
	)
	dailyBtn.Name = "StartDailyBtn"
	dailyBtn.ZIndex = 28

	local playBtn = Components.CreateActionButton(
		body,
		"JOUER",
		"Buy",
		UDim2.fromScale(0.49, 0.31),
		UDim2.fromScale(1, 0.67),
		Vector2.new(1, 0),
		function()
			callbacks.OnStartMatch(selectedDiff, false)
		end
	)
	playBtn.Name = "StartNormalBtn"
	playBtn.ZIndex = 28

	local function refresh(pState: any)
		latestPlayer = pState
		if not pState then
			return
		end

		local unlockedDiffs = pState.UnlockedDifficulties or { easy = true, normal = true }
		if not unlockedDiffs[selectedDiff] then
			selectedDiff = "normal"
		end

		for _, diff in ipairs(GameConfig.DIFFICULTIES) do
			local card = diffCards[diff.Id]
			if card then
				local isUnlocked = unlockedDiffs[diff.Id] == true
				if isUnlocked then
					Components.SetGradientColors(card.Grad, diff.ColorTop, diff.ColorBot)
					card.Sub.Text = if diff.Id == "easy" then "Hors classement" else string.format("Étoiles ×%.2g", diff.StarMult)
				else
					Components.SetGradientColors(card.Grad, Components.COLORS.GreyTop, Components.COLORS.GreyBot)
					local reqName = if diff.UnlockRequiredId then GameConfig.GetDifficulty(diff.UnlockRequiredId).NameFR else ""
					card.Sub.Text = "Gagne " .. reqName
				end
				card.Stroke.Color = if diff.Id == selectedDiff then Color3.fromRGB(255, 224, 72) else Components.COLORS.Outline
				card.Stroke.Thickness = if diff.Id == selectedDiff then 4.5 else 3
			end
		end

		-- Met a jour la rangee d'equipe
		for _, ch in ipairs(teamSlotsFrame:GetChildren()) do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end
		local loadout: { string } = pState.Loadout or Towers.STARTER_IDS
		local maxSlots = pState.MaxTeamSize or 4
		for i = 1, maxSlots do
			local tid = loadout[i]
			local tDef = if tid then Towers.BY_ID[tid] else nil
			local pill = Instance.new("Frame")
			pill.Size = UDim2.fromScale(math.min(0.23, 0.92 / maxSlots), 1)
			pill.BackgroundColor3 = Color3.new(1, 1, 1)
			pill.BorderSizePixel = 0
			pill.ZIndex = 28
			pill.Parent = teamSlotsFrame
			Components.AddCorner(pill, UDim.new(0, 10))
			if tDef then
				Components.AddGradient(pill, tDef.CardTopColor, tDef.CardBotColor)
				Components.AddStroke(pill, 2.2)
				Components.MakeOutlinedLabel(pill, tDef.ShortNameFR, UDim2.fromScale(0.92, 0.8), UDim2.fromScale(0.04, 0.1)).ZIndex = 29
			else
				Components.AddGradient(pill, Components.COLORS.GreyTop, Components.COLORS.GreyBot)
				Components.AddStroke(pill, 2)
				Components.MakeOutlinedLabel(pill, "Libre", UDim2.fromScale(0.9, 0.75), UDim2.fromScale(0.05, 0.12)).ZIndex = 29
			end
		end

		local dailyTeam = pState.DailyTeam or {}
		local names: { string } = {}
		for _, id in ipairs(dailyTeam) do
			local td = Towers.BY_ID[id]
			if td then
				table.insert(names, td.ShortNameFR)
			end
		end
		dailyDesc.Text = "Équipe : " .. table.concat(names, ", ") .. " (bonus désactivés)"
	end

	return {
		SetOpen = modal.SetOpen,
		IsOpen = modal.IsOpen,
		Refresh = refresh,
	}
end

return PreMatchModal
