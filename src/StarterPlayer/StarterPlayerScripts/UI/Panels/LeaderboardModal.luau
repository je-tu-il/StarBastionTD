--!strict
-- StarterPlayerScripts/UI/Panels/LeaderboardModal.luau
-- Menu "Classement" : onglets "Aujourd'hui" (Defi du jour) et "Record infini" (meilleure vague + score).
-- Etiquette [IA] visible sur tous les rivaux IA (regle d'honnetete). ScrollingFrame adaptatif.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")
local FormatNumber = require(ModulesFolder:WaitForChild("FormatNumber"))
local Components = require(script.Parent.Parent:WaitForChild("Components"))

local LeaderboardModal = {}

function LeaderboardModal.Create(screenGui: ScreenGui, onClose: () -> ())
	local activeTab = "Endless" -- "Endless" | "Daily"
	local latestData: any = nil

	local modal = Components.CreateModalWindow(
		screenGui,
		"LeaderboardModal",
		"CLASSEMENTS MONDIAUX",
		Components.COLORS.GoldTop,
		Components.COLORS.GoldBot,
		1.48,
		onClose
	)

	local body = modal.Body

	local tabBar = Instance.new("Frame")
	tabBar.Size = UDim2.fromScale(1, 0.11)
	tabBar.BackgroundTransparency = 1
	tabBar.ZIndex = 27
	tabBar.Parent = body

	local tabEndlessBtn, tabEndlessGrad = Components.CreateActionButton(
		tabBar,
		"RECORD INFINI",
		"Purple",
		UDim2.fromScale(0.48, 0.90),
		UDim2.fromScale(0, 0.5),
		Vector2.new(0, 0.5),
		nil
	)
	tabEndlessBtn.ZIndex = 28

	local tabDailyBtn, tabDailyGrad = Components.CreateActionButton(
		tabBar,
		"AUJOURD'HUI (DÉFI)",
		"Disabled",
		UDim2.fromScale(0.48, 0.90),
		UDim2.fromScale(1, 0.5),
		Vector2.new(1, 0.5),
		nil
	)
	tabDailyBtn.ZIndex = 28

	local infoLbl = Instance.new("TextLabel")
	infoLbl.Size = UDim2.fromScale(1, 0.08)
	infoLbl.Position = UDim2.fromScale(0, 0.12)
	infoLbl.BackgroundTransparency = 1
	infoLbl.Font = Enum.Font.FredokaOne
	infoLbl.Text = "Les rivaux marqués (IA) complètent le classement lorsqu'il y a moins de 10 joueurs."
	infoLbl.TextColor3 = Components.COLORS.TextMuted
	infoLbl.TextScaled = true
	infoLbl.ZIndex = 27
	infoLbl.Parent = body

	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.fromScale(1, 0.77)
	scroll.Position = UDim2.fromScale(0, 0.22)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.fromScale(0, 0)
	scroll.ZIndex = 27
	scroll.Parent = body

	local lay = Instance.new("UIListLayout")
	lay.Padding = UDim.new(0, 6)
	lay.Parent = scroll

	local function renderRows()
		for _, ch in ipairs(scroll:GetChildren()) do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end
		if not latestData then
			return
		end
		local list = if activeTab == "Daily" then (latestData.Daily or {}) else (latestData.Endless or {})
		for _, entry in ipairs(list) do
			local isSelf = entry.IsSelf == true
			local isAI = entry.IsAI == true

			local row = Instance.new("Frame")
			row.Size = UDim2.new(0.98, 0, 0, 44)
			row.BackgroundColor3 = if isSelf
				then Color3.fromRGB(224, 248, 228)
				elseif entry.Rank == 1 then Color3.fromRGB(255, 244, 206)
				else Components.COLORS.CardBg
			row.BorderSizePixel = 0
			row.ZIndex = 28
			row.Parent = scroll
			Components.AddCorner(row, UDim.new(0, 12))
			Components.AddStroke(row, 2, if isSelf then Components.COLORS.GreenBot else Components.COLORS.Outline)

			local rankLbl = Instance.new("TextLabel")
			rankLbl.Size = UDim2.fromScale(0.12, 0.76)
			rankLbl.Position = UDim2.fromScale(0.02, 0.12)
			rankLbl.BackgroundTransparency = 1
			rankLbl.Font = Enum.Font.FredokaOne
			rankLbl.Text = "#" .. tostring(entry.Rank)
			rankLbl.TextColor3 = if entry.Rank <= 3 then Color3.fromRGB(214, 134, 18) else Components.COLORS.TextDark
			rankLbl.TextScaled = true
			rankLbl.ZIndex = 29
			rankLbl.Parent = row

			local nameLbl = Instance.new("TextLabel")
			nameLbl.Size = UDim2.fromScale(0.46, 0.76)
			nameLbl.Position = UDim2.fromScale(0.15, 0.12)
			nameLbl.BackgroundTransparency = 1
			nameLbl.Font = Enum.Font.FredokaOne
			nameLbl.Text = entry.Name
			nameLbl.TextColor3 = Components.COLORS.TextDark
			nameLbl.TextXAlignment = Enum.TextXAlignment.Left
			nameLbl.TextScaled = true
			nameLbl.ZIndex = 29
			nameLbl.Parent = row

			if isAI then
				local aiTag = Instance.new("Frame")
				aiTag.Size = UDim2.fromScale(0.09, 0.62)
				aiTag.Position = UDim2.fromScale(0.62, 0.19)
				aiTag.BackgroundColor3 = Color3.fromRGB(142, 152, 170)
				aiTag.BorderSizePixel = 0
				aiTag.ZIndex = 29
				aiTag.Parent = row
				Components.AddCorner(aiTag, UDim.new(0.4, 0))
				Components.MakeOutlinedLabel(aiTag, "IA", UDim2.fromScale(0.9, 0.85), UDim2.fromScale(0.05, 0.08)).ZIndex = 30
			end

			local valTxt = if activeTab == "Daily"
				then (FormatNumber.Abbreviate(entry.Score or 0) .. " pts")
				else string.format("Vague %d  •  %s pts", entry.Wave or 0, FormatNumber.Abbreviate(entry.Score or 0))
			local scoreLbl = Instance.new("TextLabel")
			scoreLbl.Size = UDim2.fromScale(0.26, 0.76)
			scoreLbl.Position = UDim2.fromScale(0.72, 0.12)
			scoreLbl.BackgroundTransparency = 1
			scoreLbl.Font = Enum.Font.FredokaOne
			scoreLbl.Text = valTxt
			scoreLbl.TextColor3 = Color3.fromRGB(48, 126, 214)
			scoreLbl.TextXAlignment = Enum.TextXAlignment.Right
			scoreLbl.TextScaled = true
			scoreLbl.ZIndex = 29
			scoreLbl.Parent = row
		end
	end

	local function updateTabs()
		if activeTab == "Endless" then
			Components.SetGradientColors(tabEndlessGrad, Components.COLORS.PurpleTop, Components.COLORS.PurpleBot)
			Components.SetGradientColors(tabDailyGrad, Components.COLORS.GreyTop, Components.COLORS.GreyBot)
		else
			Components.SetGradientColors(tabEndlessGrad, Components.COLORS.GreyTop, Components.COLORS.GreyBot)
			Components.SetGradientColors(tabDailyGrad, Components.COLORS.OrangeTop, Components.COLORS.OrangeBot)
		end
		renderRows()
	end

	tabEndlessBtn.MouseButton1Click:Connect(function()
		activeTab = "Endless"
		updateTabs()
	end)
	tabDailyBtn.MouseButton1Click:Connect(function()
		activeTab = "Daily"
		updateTabs()
	end)

	updateTabs()

	return {
		SetOpen = modal.SetOpen,
		IsOpen = modal.IsOpen,
		SetData = function(data: any)
			latestData = data
			renderRows()
		end,
	}
end

return LeaderboardModal
