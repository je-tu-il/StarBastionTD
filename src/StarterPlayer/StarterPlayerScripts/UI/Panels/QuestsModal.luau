--!strict
-- StarterPlayerScripts/UI/Panels/QuestsModal.luau
-- Menu "Quetes" : 3 quetes du jour avec barre de progression et reclamation + serie de 7 jours croissante.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigFolder = ReplicatedStorage:WaitForChild("Config")
local QuestsConfig = require(ConfigFolder:WaitForChild("QuestsConfig"))
local Components = require(script.Parent.Parent:WaitForChild("Components"))

local QuestsModal = {}

export type QuestsCallbacks = {
	OnClaimQuest: (questId: string) -> (),
	OnClaimStreak: () -> (),
	OnClose: () -> (),
}

function QuestsModal.Create(screenGui: ScreenGui, callbacks: QuestsCallbacks)
	local modal = Components.CreateModalWindow(
		screenGui,
		"QuestsModal",
		"QUÊTES DU JOUR & SÉRIE 7 JOURS",
		Components.COLORS.OrangeTop,
		Components.COLORS.OrangeBot,
		1.55,
		callbacks.OnClose
	)

	local body = modal.Body

	-- === 1. SERIE DE 7 JOURS (haut) ===
	local streakBox = Instance.new("Frame")
	streakBox.Size = UDim2.fromScale(1, 0.34)
	streakBox.Position = UDim2.fromScale(0, 0)
	streakBox.BackgroundColor3 = Color3.fromRGB(255, 246, 224)
	streakBox.BorderSizePixel = 0
	streakBox.ZIndex = 27
	streakBox.Parent = body
	Components.AddCorner(streakBox, UDim.new(0, 14))
	Components.AddStroke(streakBox, 2.4, Components.COLORS.GoldBot)

	local streakTitle = Instance.new("TextLabel")
	streakTitle.Size = UDim2.fromScale(0.62, 0.26)
	streakTitle.Position = UDim2.fromScale(0.03, 0.05)
	streakTitle.BackgroundTransparency = 1
	streakTitle.Font = Enum.Font.FredokaOne
	streakTitle.Text = "SÉRIE QUOTIDIENNE (7 JOURS)"
	streakTitle.TextColor3 = Color3.fromRGB(168, 92, 16)
	streakTitle.TextXAlignment = Enum.TextXAlignment.Left
	streakTitle.TextScaled = true
	streakTitle.ZIndex = 28
	streakTitle.Parent = streakBox

	local streakBtn, streakGrad = Components.CreateActionButton(
		streakBox,
		"RÉCLAMER JOUR 1",
		"Buy",
		UDim2.fromScale(0.32, 0.30),
		UDim2.fromScale(0.97, 0.19),
		Vector2.new(1, 0.5),
		callbacks.OnClaimStreak
	)
	streakBtn.ZIndex = 28

	local daysRow = Instance.new("Frame")
	daysRow.Size = UDim2.fromScale(0.94, 0.56)
	daysRow.Position = UDim2.fromScale(0.03, 0.39)
	daysRow.BackgroundTransparency = 1
	daysRow.ZIndex = 28
	daysRow.Parent = streakBox

	local daysLay = Instance.new("UIListLayout")
	daysLay.FillDirection = Enum.FillDirection.Horizontal
	daysLay.HorizontalAlignment = Enum.HorizontalAlignment.Center
	daysLay.Padding = UDim.new(0.015, 0)
	daysLay.Parent = daysRow

	local dayCards: { { Frame: Frame, Grad: UIGradient, Stroke: UIStroke } } = {}
	for i, reward in ipairs(QuestsConfig.STREAK_REWARDS) do
		local c = Instance.new("Frame")
		c.Size = UDim2.fromScale(0.13, 1)
		c.BackgroundColor3 = Color3.new(1, 1, 1)
		c.BorderSizePixel = 0
		c.ZIndex = 28
		c.Parent = daysRow
		Components.AddCorner(c, UDim.new(0, 10))
		local g = Components.AddGradient(c, Components.COLORS.GreyTop, Components.COLORS.GreyBot)
		local st = Components.AddStroke(c, 2)

		Components.MakeOutlinedLabel(c, "J" .. tostring(i), UDim2.fromScale(0.9, 0.38), UDim2.fromScale(0.05, 0.08)).ZIndex = 29
		Components.MakeOutlinedLabel(c, "+" .. tostring(reward.Stars), UDim2.fromScale(0.9, 0.44), UDim2.fromScale(0.05, 0.48)).ZIndex = 29
		table.insert(dayCards, { Frame = c, Grad = g, Stroke = st })
	end

	-- === 2. QUETES DU JOUR (bas) ===
	local qTitle = Instance.new("TextLabel")
	qTitle.Size = UDim2.fromScale(1, 0.08)
	qTitle.Position = UDim2.fromScale(0, 0.37)
	qTitle.BackgroundTransparency = 1
	qTitle.Font = Enum.Font.FredokaOne
	qTitle.Text = "3 QUÊTES DU JOUR (REMISE À ZÉRO À MINUIT UTC)"
	qTitle.TextColor3 = Components.COLORS.TextDark
	qTitle.TextXAlignment = Enum.TextXAlignment.Left
	qTitle.TextScaled = true
	qTitle.ZIndex = 27
	qTitle.Parent = body

	local qScroll = Instance.new("ScrollingFrame")
	qScroll.Size = UDim2.fromScale(1, 0.53)
	qScroll.Position = UDim2.fromScale(0, 0.46)
	qScroll.BackgroundTransparency = 1
	qScroll.BorderSizePixel = 0
	qScroll.ScrollBarThickness = 6
	qScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	qScroll.CanvasSize = UDim2.fromScale(0, 0)
	qScroll.ZIndex = 27
	qScroll.Parent = body

	local qLay = Instance.new("UIListLayout")
	qLay.Padding = UDim.new(0, 8)
	qLay.Parent = qScroll

	local function refresh(pState: any)
		if not pState then
			return
		end

		-- Serie 7 jours
		local streakDays = pState.StreakDays or 0
		local canClaim = pState.CanClaimStreak == true
		local nextDay = pState.NextStreakDay or 1

		streakTitle.Text = string.format("SÉRIE QUOTIDIENNE : %d / 7 JOURS", streakDays)
		if canClaim then
			local r = QuestsConfig.STREAK_REWARDS[math.clamp(nextDay, 1, 7)]
			Components.SetActionButtonText(streakBtn, string.format("RÉCLAMER J%d (+%d Étoiles)", nextDay, r.Stars))
			Components.SetGradientColors(streakGrad, Components.COLORS.GreenTop, Components.COLORS.GreenBot)
		else
			Components.SetActionButtonText(streakBtn, "RÉCLAMÉ AUJOURD'HUI")
			Components.SetGradientColors(streakGrad, Components.COLORS.GreyTop, Components.COLORS.GreyBot)
		end

		for i, dc in ipairs(dayCards) do
			if i <= streakDays and not (canClaim and nextDay == 1) then
				Components.SetGradientColors(dc.Grad, Components.COLORS.GoldTop, Components.COLORS.GoldBot)
				dc.Stroke.Color = Components.COLORS.Outline
			elseif canClaim and i == nextDay then
				Components.SetGradientColors(dc.Grad, Components.COLORS.GreenTop, Components.COLORS.GreenBot)
				dc.Stroke.Color = Color3.fromRGB(255, 224, 72)
			else
				Components.SetGradientColors(dc.Grad, Components.COLORS.GreyTop, Components.COLORS.GreyBot)
				dc.Stroke.Color = Components.COLORS.Outline
			end
		end

		-- Quetes du jour
		for _, ch in ipairs(qScroll:GetChildren()) do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end

		local quests = pState.DailyQuests or {}
		for _, q in ipairs(quests) do
			local prog = q.Progress or 0
			local target = math.max(1, q.Target or 1)
			local done = prog >= target
			local claimed = q.Claimed == true

			local row = Instance.new("Frame")
			row.Size = UDim2.new(0.98, 0, 0, 68)
			row.BackgroundColor3 = if done and not claimed then Color3.fromRGB(228, 250, 232) else Components.COLORS.CardBg
			row.BorderSizePixel = 0
			row.ZIndex = 28
			row.Parent = qScroll
			Components.AddCorner(row, UDim.new(0, 14))
			Components.AddStroke(row, 2.2)

			local title = Instance.new("TextLabel")
			title.Size = UDim2.fromScale(0.64, 0.40)
			title.Position = UDim2.fromScale(0.03, 0.08)
			title.BackgroundTransparency = 1
			title.Font = Enum.Font.FredokaOne
			title.Text = string.format("%s  (+%d Étoiles, +%d XP)", q.TitleFR, q.RewardStars, q.RewardXP)
			title.TextColor3 = Components.COLORS.TextDark
			title.TextXAlignment = Enum.TextXAlignment.Left
			title.TextScaled = true
			title.ZIndex = 29
			title.Parent = row

			local barBg = Instance.new("Frame")
			barBg.Size = UDim2.fromScale(0.62, 0.34)
			barBg.Position = UDim2.fromScale(0.03, 0.56)
			barBg.BackgroundColor3 = Color3.fromRGB(204, 214, 230)
			barBg.BorderSizePixel = 0
			barBg.ZIndex = 29
			barBg.Parent = row
			Components.AddCorner(barBg, UDim.new(0.45, 0))
			Components.AddStroke(barBg, 1.8)

			local fill = Instance.new("Frame")
			fill.Size = UDim2.fromScale(math.clamp(prog / target, 0, 1), 1)
			fill.BackgroundColor3 = Color3.new(1, 1, 1)
			fill.BorderSizePixel = 0
			fill.ZIndex = 30
			fill.Parent = barBg
			Components.AddCorner(fill, UDim.new(0.45, 0))
			Components.AddGradient(fill, Components.COLORS.GreenTop, Components.COLORS.GreenBot)

			Components.MakeOutlinedLabel(barBg, string.format("%d / %d", prog, target), UDim2.fromScale(1, 0.9), UDim2.fromScale(0, 0.05)).ZIndex = 31

			local style: "Max" | "Buy" | "Disabled" = if claimed then "Max" elseif done then "Buy" else "Disabled"
			local btnTxt = if claimed then "RÉCLAMÉE" elseif done then "RÉCLAMER" else "En cours"
			local claimBtn = Components.CreateActionButton(
				row,
				btnTxt,
				style,
				UDim2.fromScale(0.28, 0.66),
				UDim2.fromScale(0.97, 0.5),
				Vector2.new(1, 0.5),
				function()
					if done and not claimed then
						callbacks.OnClaimQuest(q.Id)
					end
				end
			)
			claimBtn.ZIndex = 29
		end
	end

	return {
		SetOpen = modal.SetOpen,
		IsOpen = modal.IsOpen,
		Refresh = refresh,
	}
end

return QuestsModal
