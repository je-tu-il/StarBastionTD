--!strict
-- StarterPlayerScripts/UI/Panels/PowerCardModal.luau
-- Fenetre de choix de Cartes de Pouvoir (3 cartes, ou 4 avec l'amelioration Labo)
-- affichee pendant la pause (min 15s) apres les vagues 2, 5, 8, 11, 14, 17...

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigFolder = ReplicatedStorage:WaitForChild("Config")
local PowerCards = require(ConfigFolder:WaitForChild("PowerCards"))
local Components = require(script.Parent.Parent:WaitForChild("Components"))

local PowerCardModal = {}

function PowerCardModal.Create(screenGui: ScreenGui, onPickCard: (cardId: string) -> ())
	local modal = Components.CreateModalWindow(
		screenGui,
		"PowerCardModal",
		"CHOISIS UNE CARTE DE POUVOIR",
		Components.COLORS.PurpleTop,
		Components.COLORS.PurpleBot,
		1.68,
		nil
	)
	modal.Backdrop.ZIndex = 30
	modal.Window.ZIndex = 31

	local body = modal.Body
	local timerLbl = Instance.new("TextLabel")
	timerLbl.Size = UDim2.fromScale(1, 0.09)
	timerLbl.Position = UDim2.fromScale(0, 0.01)
	timerLbl.BackgroundTransparency = 1
	timerLbl.Font = Enum.Font.FredokaOne
	timerLbl.Text = "Choisis un pouvoir pour tes tours !"
	timerLbl.TextColor3 = Components.COLORS.TextDark
	timerLbl.TextScaled = true
	timerLbl.ZIndex = 32
	timerLbl.Parent = body

	local row = Instance.new("Frame")
	row.Size = UDim2.fromScale(1, 0.86)
	row.Position = UDim2.fromScale(0, 0.12)
	row.BackgroundTransparency = 1
	row.ZIndex = 32
	row.Parent = body

	local lay = Instance.new("UIListLayout")
	lay.FillDirection = Enum.FillDirection.Horizontal
	lay.HorizontalAlignment = Enum.HorizontalAlignment.Center
	lay.VerticalAlignment = Enum.VerticalAlignment.Center
	lay.Padding = UDim.new(0.025, 0)
	lay.Parent = row

	local lastOfferKey = ""

	local function refresh(pState: any, mState: any)
		local offer: { string }? = if pState then pState.PendingCardOffer else nil
		if not offer or #offer == 0 then
			lastOfferKey = ""
			modal.SetOpen(false)
			return
		end

		local secs = if mState and typeof(mState.Intermission) == "number" then mState.Intermission else 15
		timerLbl.Text = string.format("Choisis 1 carte pour tes tours (%ds restantes)", secs)

		local key = table.concat(offer, ",")
		if key ~= lastOfferKey then
			lastOfferKey = key
			for _, ch in ipairs(row:GetChildren()) do
				if ch:IsA("GuiObject") then
					ch:Destroy()
				end
			end

			local activeStacks: { [string]: number } = if pState and pState.ActiveCards then pState.ActiveCards else {}
			local cardWidth = math.min(0.31, (0.98 - (#offer - 1) * 0.025) / math.max(1, #offer))

			for _, cid in ipairs(offer) do
				local def = PowerCards.BY_ID[cid]
				if not def then
					continue
				end
				local rarityCols = PowerCards.RARITY_COLORS[def.Rarity] or PowerCards.RARITY_COLORS.Commun
				local curStack = activeStacks[cid] or 0

				local card = Instance.new("TextButton")
				card.Name = "Card_" .. cid
				card.Size = UDim2.fromScale(cardWidth, 0.96)
				card.BackgroundColor3 = Color3.new(1, 1, 1)
				card.AutoButtonColor = false
				card.Text = ""
				card.BorderSizePixel = 0
				card.ZIndex = 32
				card.Parent = row
				Components.AddCorner(card, UDim.new(0, 18))
				Components.AddGradient(card, rarityCols.Top, rarityCols.Bot)
				Components.AddStroke(card, 3.2)

				local rarityBadge = Instance.new("Frame")
				rarityBadge.Size = UDim2.fromScale(0.76, 0.13)
				rarityBadge.Position = UDim2.fromScale(0.5, 0.05)
				rarityBadge.AnchorPoint = Vector2.new(0.5, 0)
				rarityBadge.BackgroundColor3 = Color3.fromRGB(36, 44, 62)
				rarityBadge.BorderSizePixel = 0
				rarityBadge.ZIndex = 33
				rarityBadge.Parent = card
				Components.AddCorner(rarityBadge, UDim.new(0.45, 0))
				local rTxt = if def.Rarity == "Legendaire" then "LÉGENDAIRE" elseif def.Rarity == "Rare" then "RARE" else "COMMUN"
				Components.MakeOutlinedLabel(rarityBadge, rTxt, UDim2.fromScale(0.9, 0.82), UDim2.fromScale(0.05, 0.09)).ZIndex = 34

				local nameLbl = Components.MakeOutlinedLabel(card, def.NameFR, UDim2.fromScale(0.90, 0.18), UDim2.fromScale(0.05, 0.21))
				nameLbl.TextWrapped = true
				nameLbl.ZIndex = 33

				local descBox = Instance.new("Frame")
				descBox.Size = UDim2.fromScale(0.88, 0.36)
				descBox.Position = UDim2.fromScale(0.06, 0.42)
				descBox.BackgroundColor3 = Color3.fromRGB(248, 251, 255)
				descBox.BorderSizePixel = 0
				descBox.ZIndex = 33
				descBox.Parent = card
				Components.AddCorner(descBox, UDim.new(0, 12))
				Components.AddStroke(descBox, 2)

				local descLbl = Instance.new("TextLabel")
				descLbl.Size = UDim2.fromScale(0.90, 0.86)
				descLbl.Position = UDim2.fromScale(0.05, 0.07)
				descLbl.BackgroundTransparency = 1
				descLbl.Font = Enum.Font.FredokaOne
				descLbl.Text = def.DescFR
				descLbl.TextColor3 = Components.COLORS.TextDark
				descLbl.TextWrapped = true
				descLbl.TextScaled = true
				descLbl.ZIndex = 34
				descLbl.Parent = descBox

				local stackTxt = if curStack > 0
					then string.format("CHOISIR (Cumul %d -> %d)", curStack, curStack + 1)
					else "CHOISIR"
				local pickBtn = Components.CreateActionButton(
					card,
					stackTxt,
					"Buy",
					UDim2.fromScale(0.86, 0.15),
					UDim2.fromScale(0.5, 0.89),
					Vector2.new(0.5, 0.5),
					function()
						onPickCard(cid)
					end
				)
				pickBtn.ZIndex = 34

				card.MouseButton1Click:Connect(function()
					onPickCard(cid)
				end)
			end
		end

		modal.SetOpen(true)
	end

	return {
		Refresh = refresh,
		IsOpen = modal.IsOpen,
		SetOpen = modal.SetOpen,
	}
end

return PowerCardModal
