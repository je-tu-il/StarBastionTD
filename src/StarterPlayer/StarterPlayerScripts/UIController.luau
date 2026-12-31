--!strict
-- StarterPlayerScripts/UIController.luau
-- HUD tactique complet de StarBastionTD (PC + Mobile, FR/EN, Hotbar 6 Tours,
-- Inspecteur de Tour, Boutique Tours & Reroll Traits, Quêtes, Cadeaux/Codes,
-- Sélecteur Carte & Difficulté, Mode Infini, 1×/2×, Auto-Skip et Frappe Orbitale).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local Towers = require(ReplicatedStorage.Config.Towers)
local Localization = require(ReplicatedStorage.Config.Localization)
local FormatNumber = require(ReplicatedStorage.Modules.FormatNumber)
local Remotes = require(ReplicatedStorage.Remotes.Remotes)

local EffectsController = require(script.Parent.EffectsController)
local PlacementController = require(script.Parent.PlacementController)

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local UIController = {}

local playerState: any = nil
local matchState: any = nil
local currentLang = "FR"
local activeModal: string? = nil -- "Shop" | "Quests" | "Gifts" | "Match" | nil
local giftsTab = "Session"
local selectedMapDraft = "emerald_valley"
local selectedDiffDraft = "normal"
local selectedTowerModel: Model? = nil

local stateAnchor = os.clock()
local sessionBase = 0
local orbitalBase = 0

-- Références UI
local screenGui: ScreenGui = nil :: any
local goldLabel: TextLabel = nil :: any
local gemsLabel: TextLabel = nil :: any
local waveLabel: TextLabel = nil :: any
local hpLabel: TextLabel = nil :: any
local speedBtn: TextButton = nil :: any
local autoSkipBtn: TextButton = nil :: any
local skipWaveBtn: TextButton = nil :: any
local langBtn: TextButton = nil :: any
local muteBtn: TextButton = nil :: any
local orbitalBtn: TextButton = nil :: any
local placeBanner: Frame = nil :: any
local placeBannerLbl: TextLabel = nil :: any

local hotbarFrame: Frame = nil :: any
local inspectorFrame: Frame = nil :: any
local endOverlay: Frame = nil :: any
local modalBackdrop: Frame = nil :: any
local modalTitle: TextLabel = nil :: any
local modalTabBar: Frame = nil :: any
local modalContent: ScrollingFrame = nil :: any
local toastContainer: Frame = nil :: any
local dockButtons: { [string]: TextButton } = {}

local function t(key: string): string
	return Localization.Get(currentLang, key)
end

local function addCorner(p: GuiObject, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = p
end

local function addStroke(p: GuiObject, col: Color3, thick: number, tr: number?)
	local s = Instance.new("UIStroke")
	s.Color = col
	s.Thickness = thick
	s.Transparency = tr or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = p
end

function UIController.ShowToast(msg: string, accent: Color3?)
	if not toastContainer then
		return
	end
	local toast = Instance.new("Frame")
	toast.Size = UDim2.new(0, 380, 0, 40)
	toast.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	toast.BackgroundTransparency = 0.1
	toast.Parent = toastContainer
	addCorner(toast, 10)
	addStroke(toast, accent or Color3.fromRGB(56, 189, 248), 2)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -18, 1, 0)
	lbl.Position = UDim2.new(0, 9, 0, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.Text = msg
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.TextScaled = true
	lbl.Parent = toast

	task.delay(2.4, function()
		if toast.Parent then
			TweenService:Create(toast, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
			TweenService:Create(lbl, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
			task.delay(0.35, function()
				if toast.Parent then
					toast:Destroy()
				end
			end)
		end
	end)
end

local function invokeAction(action: string, payload: any)
	EffectsController.PlaySound("UIClick")
	local ok, res = pcall(function()
		return Remotes.Get().ActionRequest:InvokeServer(action, payload)
	end)
	if not ok or typeof(res) ~= "table" then
		return
	end

	if res.Ok then
		if res.Code == "Placed" then
			EffectsController.PlaySound("TowerPlace")
			UIController.ShowToast(t("ToastPlaced"), Color3.fromRGB(74, 222, 128))
			PlacementController.CancelPlacement()
		elseif res.Code == "Upgraded" then
			EffectsController.PlaySound("TowerUpgrade")
			UIController.ShowToast(t("ToastUpgraded"), Color3.fromRGB(56, 189, 248))
			task.delay(0.05, PlacementController.RefreshSelectedTower)
		elseif res.Code == "Sold" then
			EffectsController.PlaySound("TowerPlace", -0.15)
			UIController.ShowToast(t("ToastSold"), Color3.fromRGB(250, 204, 21))
			PlacementController.SelectTowerModel(nil)
		elseif res.Code == "TargetUpdated" then
			task.delay(0.05, PlacementController.RefreshSelectedTower)
		elseif res.Code == "TowerUnlocked" then
			EffectsController.PlaySound("TowerUpgrade")
			UIController.ShowToast(t("ToastTowerUnlocked"), Color3.fromRGB(74, 222, 128))
		elseif res.Code == "TraitRolled" and res.Data then
			EffectsController.PlaySound("TowerUpgrade", 0.15)
			local trName = if currentLang == "EN" then res.Data.NameEN else res.Data.NameFR
			UIController.ShowToast(t("ToastTraitRolled") .. trName, Color3.fromRGB(250, 204, 21))
		elseif res.Code == "OrbitalFired" then
			UIController.ShowToast(t("ToastOrbital"), Color3.fromRGB(56, 189, 248))
		elseif res.Code == "QuestClaimed" then
			EffectsController.PlaySound("TowerUpgrade")
			UIController.ShowToast(t("ToastQuestClaimed"), Color3.fromRGB(250, 204, 21))
		elseif res.Code == "GiftClaimed" then
			EffectsController.PlaySound("TowerUpgrade")
			UIController.ShowToast(t("ToastGiftClaimed"), Color3.fromRGB(250, 204, 21))
		elseif res.Code == "CodeRedeemed" and res.Data then
			EffectsController.PlaySound("TowerUpgrade", 0.2)
			UIController.ShowToast("🎁 " .. (if currentLang == "EN" then res.Data.DescEN else res.Data.DescFR), Color3.fromRGB(74, 222, 128))
		end
	else
		EffectsController.PlaySound("Error")
		if res.Code == "NotEnoughGold" then
			UIController.ShowToast(t("ToastNotEnoughGold"), Color3.fromRGB(239, 68, 68))
		elseif res.Code == "NotEnoughGems" then
			UIController.ShowToast(t("ToastNotEnoughGems"), Color3.fromRGB(239, 68, 68))
		elseif res.Code == "BadPlacement" then
			UIController.ShowToast(t("ToastBadPlacement"), Color3.fromRGB(249, 115, 22))
		elseif res.Code == "MaxTowers" then
			UIController.ShowToast(t("ToastMaxTowers"), Color3.fromRGB(249, 115, 22))
		elseif res.Code == "CodeInvalid" then
			UIController.ShowToast(t("ToastCodeInvalid"), Color3.fromRGB(239, 68, 68))
		elseif res.Code == "CodeUsed" then
			UIController.ShowToast(t("ToastCodeUsed"), Color3.fromRGB(249, 115, 22))
		end
	end
end

local function createRow(parent: Instance, h: number, accent: Color3): Frame
	local r = Instance.new("Frame")
	r.Size = UDim2.new(1, -8, 0, h)
	r.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
	r.BorderSizePixel = 0
	r.Parent = parent
	addCorner(r, 12)
	addStroke(r, accent, 1.8, 0.2)
	return r
end

local function renderHotbar()
	if not hotbarFrame or not playerState then
		return
	end
	for _, c in ipairs(hotbarFrame:GetChildren()) do
		if not c:IsA("UIListLayout") then
			c:Destroy()
		end
	end

	for idx, tDef in ipairs(Towers.LIST) do
		local unlocked = playerState.UnlockedTowers and playerState.UnlockedTowers[tDef.Id] == true
		local traitId = if playerState.TowerTraits then (playerState.TowerTraits[tDef.Id] or "none") else "none"
		local traitDef = Towers.TRAITS_BY_ID[traitId] or Towers.TRAITS_BY_ID.none

		local card = Instance.new("TextButton")
		card.Name = "Hotbar_" .. tDef.Id
		card.Size = UDim2.new(0, 96, 0, 74)
		card.BackgroundColor3 = if unlocked then Color3.fromRGB(15, 23, 42) else Color3.fromRGB(30, 41, 59)
		card.Text = ""
		card.Parent = hotbarFrame
		addCorner(card, 12)
		addStroke(card, if traitId ~= "none" then traitDef.Color else tDef.PrimaryColor, 2.2)

		local keyTag = Instance.new("TextLabel")
		keyTag.Size = UDim2.new(0, 18, 0, 18)
		keyTag.Position = UDim2.new(0, 4, 0, 3)
		keyTag.BackgroundTransparency = 1
		keyTag.Font = Enum.Font.GothamBold
		keyTag.Text = tostring(idx)
		keyTag.TextColor3 = Color3.fromRGB(148, 163, 184)
		keyTag.TextSize = 11
		keyTag.Parent = card

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(1, -8, 0, 30)
		nameLbl.Position = UDim2.new(0, 4, 0, 16)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.FredokaOne
		nameLbl.Text = if currentLang == "EN" then tDef.NameEN else tDef.NameFR
		nameLbl.TextColor3 = if unlocked then tDef.PrimaryColor else Color3.fromRGB(148, 163, 184)
		nameLbl.TextWrapped = true
		nameLbl.TextScaled = true
		nameLbl.Parent = card

		local costLbl = Instance.new("TextLabel")
		costLbl.Size = UDim2.new(1, -8, 0, 20)
		costLbl.Position = UDim2.new(0, 4, 1, -22)
		costLbl.BackgroundTransparency = 1
		costLbl.Font = Enum.Font.GothamBold
		costLbl.Text = if unlocked then "💰 " .. tostring(tDef.PlaceCost) else "🔒 💎" .. tostring(tDef.UnlockGems)
		costLbl.TextColor3 = if unlocked then Color3.fromRGB(250, 204, 21) else Color3.fromRGB(192, 132, 252)
		costLbl.TextSize = 12
		costLbl.Parent = card

		card.MouseButton1Click:Connect(function()
			EffectsController.PlaySound("UIClick")
			if unlocked then
				PlacementController.StartPlacement(tDef.Id)
			else
				UIController.OpenModal("Shop")
			end
		end)
	end
end

local function renderInspector()
	if not inspectorFrame then
		return
	end
	inspectorFrame:ClearAllChildren()
	if not selectedTowerModel or not selectedTowerModel.Parent then
		inspectorFrame.Visible = false
		return
	end

	local uid = selectedTowerModel:GetAttribute("TowerUid")
	local towerId = selectedTowerModel:GetAttribute("TowerId")
	local level = selectedTowerModel:GetAttribute("Level")
	local targetMode = selectedTowerModel:GetAttribute("TargetMode")
	local traitId = selectedTowerModel:GetAttribute("TraitId")
	local totalSpent = selectedTowerModel:GetAttribute("TotalSpent")
	if typeof(uid) ~= "string" or typeof(towerId) ~= "string" or typeof(level) ~= "number" then
		inspectorFrame.Visible = false
		return
	end

	local def = Towers.BY_ID[towerId]
	if not def then
		inspectorFrame.Visible = false
		return
	end

	inspectorFrame.Visible = true
	addCorner(inspectorFrame, 16)
	addStroke(inspectorFrame, def.PrimaryColor, 2.5)

	local traitDef = Towers.TRAITS_BY_ID[if typeof(traitId) == "string" then traitId else "none"] or Towers.TRAITS_BY_ID.none
	local dmg, rng, cd, income = Towers.GetEffectiveStats(towerId, level, traitDef.Id)

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -44, 0, 28)
	title.Position = UDim2.new(0, 12, 0, 8)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Text = string.format("%s (%s %d/%d)", if currentLang == "EN" then def.NameEN else def.NameFR, t("Level"), level, #def.Levels)
	title.TextColor3 = def.PrimaryColor
	title.TextScaled = true
	title.Parent = inspectorFrame

	local closeB = Instance.new("TextButton")
	closeB.Size = UDim2.new(0, 28, 0, 28)
	closeB.AnchorPoint = Vector2.new(1, 0)
	closeB.Position = UDim2.new(1, -8, 0, 8)
	closeB.BackgroundColor3 = Color3.fromRGB(239, 68, 68)
	closeB.Font = Enum.Font.FredokaOne
	closeB.Text = "✕"
	closeB.TextColor3 = Color3.new(1, 1, 1)
	closeB.TextSize = 14
	closeB.Parent = inspectorFrame
	addCorner(closeB, 8)
	closeB.MouseButton1Click:Connect(function()
		PlacementController.SelectTowerModel(nil)
	end)

	local statsText = if def.AttackKind == "Farm"
		then string.format("☀️ %s: +%d 💰", t("Income"), income)
		else string.format("⚔️ %s: %d  •  🎯 %s: %.0f  •  ⏱ %.2fs", t("Damage"), dmg, t("Range"), rng, cd)

	local statsLbl = Instance.new("TextLabel")
	statsLbl.Size = UDim2.new(1, -24, 0, 42)
	statsLbl.Position = UDim2.new(0, 12, 0, 40)
	statsLbl.BackgroundTransparency = 1
	statsLbl.Font = Enum.Font.GothamBold
	statsLbl.TextWrapped = true
	statsLbl.TextXAlignment = Enum.TextXAlignment.Left
	statsLbl.Text = statsText .. "\n" .. t("TraitLabel") .. ": " .. (if currentLang == "EN" then traitDef.NameEN else traitDef.NameFR)
	statsLbl.TextColor3 = Color3.fromRGB(226, 232, 240)
	statsLbl.TextSize = 12
	statsLbl.Parent = inspectorFrame

	-- Bouton Améliorer
	local isMax = level >= #def.Levels
	local upgBtn = Instance.new("TextButton")
	upgBtn.Size = UDim2.new(1, -24, 0, 36)
	upgBtn.Position = UDim2.new(0, 12, 0, 92)
	upgBtn.Font = Enum.Font.FredokaOne
	upgBtn.TextSize = 15
	upgBtn.Parent = inspectorFrame
	addCorner(upgBtn, 10)
	if isMax then
		upgBtn.BackgroundColor3 = Color3.fromRGB(71, 85, 105)
		upgBtn.TextColor3 = Color3.fromRGB(203, 213, 225)
		upgBtn.Text = "✓ " .. t("MaxLevel")
	else
		local nextCost = def.Levels[level + 1].UpgradeCost
		upgBtn.BackgroundColor3 = Color3.fromRGB(74, 222, 128)
		upgBtn.TextColor3 = Color3.fromRGB(15, 23, 42)
		upgBtn.Text = string.format("⬆ %s (💰 %d)", t("Upgrade"), nextCost)
		upgBtn.MouseButton1Click:Connect(function()
			invokeAction("UpgradeTower", uid)
		end)
	end

	-- Bouton Ciblage
	local modeStr = if targetMode == "Strongest" then t("TargetStrongest") elseif targetMode == "Closest" then t("TargetClosest") else t("TargetFirst")
	local tgtBtn = Instance.new("TextButton")
	tgtBtn.Size = UDim2.new(0.52, -14, 0, 34)
	tgtBtn.Position = UDim2.new(0, 12, 0, 136)
	tgtBtn.BackgroundColor3 = Color3.fromRGB(56, 189, 248)
	tgtBtn.Font = Enum.Font.FredokaOne
	tgtBtn.Text = "🎯 " .. modeStr
	tgtBtn.TextColor3 = Color3.fromRGB(15, 23, 42)
	tgtBtn.TextSize = 13
	tgtBtn.Parent = inspectorFrame
	addCorner(tgtBtn, 10)
	tgtBtn.MouseButton1Click:Connect(function()
		invokeAction("CycleTargetMode", uid)
	end)

	-- Bouton Vendre
	local refund = math.floor((if typeof(totalSpent) == "number" then totalSpent else def.PlaceCost) * GameConfig.MATCH.SellRefundRatio)
	local sellBtn = Instance.new("TextButton")
	sellBtn.Size = UDim2.new(0.48, -14, 0, 34)
	sellBtn.AnchorPoint = Vector2.new(1, 0)
	sellBtn.Position = UDim2.new(1, -12, 0, 136)
	sellBtn.BackgroundColor3 = Color3.fromRGB(239, 68, 68)
	sellBtn.Font = Enum.Font.FredokaOne
	sellBtn.Text = string.format("%s (+%d)", t("Sell"), refund)
	sellBtn.TextColor3 = Color3.new(1, 1, 1)
	sellBtn.TextSize = 13
	sellBtn.Parent = inspectorFrame
	addCorner(sellBtn, 10)
	sellBtn.MouseButton1Click:Connect(function()
		invokeAction("SellTower", uid)
	end)
end

local function renderModal()
	if not activeModal or not playerState or not modalContent then
		return
	end
	for _, c in ipairs(modalContent:GetChildren()) do
		if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then
			c:Destroy()
		end
	end
	modalTabBar:ClearAllChildren()

	if activeModal == "Shop" then
		modalTitle.Text = "🔧 " .. t("Shop")
		modalTabBar.Visible = false
		for _, tDef in ipairs(Towers.LIST) do
			local unlocked = playerState.UnlockedTowers[tDef.Id] == true
			local traitId = playerState.TowerTraits[tDef.Id] or "none"
			local traitDef = Towers.TRAITS_BY_ID[traitId] or Towers.TRAITS_BY_ID.none
			local row = createRow(modalContent, 78, tDef.PrimaryColor)

			local title = Instance.new("TextLabel")
			title.Size = UDim2.new(0.56, 0, 0, 26)
			title.Position = UDim2.new(0, 14, 0, 8)
			title.BackgroundTransparency = 1
			title.Font = Enum.Font.FredokaOne
			title.TextXAlignment = Enum.TextXAlignment.Left
			title.Text = if currentLang == "EN" then tDef.NameEN else tDef.NameFR
			title.TextColor3 = tDef.PrimaryColor
			title.TextSize = 18
			title.Parent = row

			local desc = Instance.new("TextLabel")
			desc.Size = UDim2.new(0.56, 0, 0, 36)
			desc.Position = UDim2.new(0, 14, 0, 36)
			desc.BackgroundTransparency = 1
			desc.Font = Enum.Font.GothamBold
			desc.TextXAlignment = Enum.TextXAlignment.Left
			desc.TextWrapped = true
			desc.Text = (if currentLang == "EN" then tDef.RoleEN else tDef.RoleFR)
				.. "\n"
				.. t("TraitLabel")
				.. ": "
				.. (if currentLang == "EN" then traitDef.NameEN else traitDef.NameFR)
			desc.TextColor3 = if traitId ~= "none" then traitDef.Color else Color3.fromRGB(148, 163, 184)
			desc.TextSize = 12
			desc.Parent = row

			local btn = Instance.new("TextButton")
			btn.Size = UDim2.new(0, 150, 0, 42)
			btn.AnchorPoint = Vector2.new(1, 0.5)
			btn.Position = UDim2.new(1, -12, 0.5, 0)
			btn.Font = Enum.Font.FredokaOne
			btn.TextSize = 14
			btn.Parent = row
			addCorner(btn, 10)

			if unlocked then
				btn.BackgroundColor3 = Color3.fromRGB(168, 85, 247)
				btn.TextColor3 = Color3.new(1, 1, 1)
				btn.Text = string.format("🎲 %s (💎%d)", t("RerollTrait"), Towers.TRAIT_REROLL_COST)
				btn.MouseButton1Click:Connect(function()
					invokeAction("RerollTrait", tDef.Id)
				end)
			else
				btn.BackgroundColor3 = Color3.fromRGB(250, 204, 21)
				btn.TextColor3 = Color3.fromRGB(15, 23, 42)
				btn.Text = string.format("%s (💎 %d)", t("Unlock"), tDef.UnlockGems)
				btn.MouseButton1Click:Connect(function()
					invokeAction("UnlockTower", tDef.Id)
				end)
			end
		end

	elseif activeModal == "Quests" then
		modalTitle.Text = "🎯 " .. t("Quests")
		modalTabBar.Visible = false
		for _, q in ipairs(GameConfig.QUESTS) do
			local claimed = playerState.ClaimedQuests[q.Id] == true
			local prog = 0
			if q.StatKey == "TowersPlaced" then prog = playerState.TowersPlaced or 0
			elseif q.StatKey == "EnemiesDefeated" then prog = playerState.EnemiesDefeated or 0
			elseif q.StatKey == "BestWave" then prog = playerState.BestWave or 0
			elseif q.StatKey == "TowersUpgraded" then prog = playerState.TowersUpgraded or 0
			elseif q.StatKey == "TraitRerolls" then prog = playerState.TraitRerolls or 0
			elseif q.StatKey == "Wins" then prog = playerState.Wins or 0
			end
			local done = prog >= q.Target
			local row = createRow(modalContent, 64, if done and not claimed then Color3.fromRGB(74, 222, 128) else Color3.fromRGB(56, 189, 248))

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(0.62, 0, 0, 26)
			lbl.Position = UDim2.new(0, 14, 0, 8)
			lbl.BackgroundTransparency = 1
			lbl.Font = Enum.Font.FredokaOne
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.Text = if currentLang == "EN" then q.TitleEN else q.TitleFR
			lbl.TextColor3 = Color3.new(1, 1, 1)
			lbl.TextSize = 16
			lbl.Parent = row

			local sub = Instance.new("TextLabel")
			sub.Size = UDim2.new(0.62, 0, 0, 20)
			sub.Position = UDim2.new(0, 14, 0, 36)
			sub.BackgroundTransparency = 1
			sub.Font = Enum.Font.GothamBold
			sub.TextXAlignment = Enum.TextXAlignment.Left
			sub.Text = string.format("%d / %d   •   💎 +%d", math.min(prog, q.Target), q.Target, q.RewardGems)
			sub.TextColor3 = Color3.fromRGB(192, 132, 252)
			sub.TextSize = 13
			sub.Parent = row

			local btn = Instance.new("TextButton")
			btn.Size = UDim2.new(0, 120, 0, 36)
			btn.AnchorPoint = Vector2.new(1, 0.5)
			btn.Position = UDim2.new(1, -12, 0.5, 0)
			btn.Font = Enum.Font.FredokaOne
			btn.TextSize = 14
			btn.Parent = row
			addCorner(btn, 10)
			if claimed then
				btn.BackgroundColor3 = Color3.fromRGB(71, 85, 105)
				btn.TextColor3 = Color3.fromRGB(203, 213, 225)
				btn.Text = t("Claimed")
			elseif done then
				btn.BackgroundColor3 = Color3.fromRGB(74, 222, 128)
				btn.TextColor3 = Color3.fromRGB(15, 23, 42)
				btn.Text = t("Claim")
				btn.MouseButton1Click:Connect(function()
					invokeAction("ClaimQuest", q.Id)
				end)
			else
				btn.BackgroundColor3 = Color3.fromRGB(51, 65, 85)
				btn.TextColor3 = Color3.fromRGB(148, 163, 184)
				btn.Text = string.format("%d%%", math.floor((prog / math.max(1, q.Target)) * 100))
			end
		end

	elseif activeModal == "Gifts" then
		modalTitle.Text = "🎁 " .. t("Gifts")
		modalTabBar.Visible = true
		local tl = Instance.new("UIListLayout")
		tl.FillDirection = Enum.FillDirection.Horizontal
		tl.HorizontalAlignment = Enum.HorizontalAlignment.Center
		tl.Padding = UDim.new(0, 10)
		tl.Parent = modalTabBar

		for _, tb in ipairs({ { Id = "Session", Label = t("GiftsTab") }, { Id = "Codes", Label = t("CodesTab") } }) do
			local b = Instance.new("TextButton")
			b.Size = UDim2.new(0, 180, 0, 32)
			b.BackgroundColor3 = if giftsTab == tb.Id then Color3.fromRGB(56, 189, 248) else Color3.fromRGB(30, 41, 59)
			b.Font = Enum.Font.FredokaOne
			b.Text = tb.Label
			b.TextColor3 = if giftsTab == tb.Id then Color3.fromRGB(15, 23, 42) else Color3.new(1, 1, 1)
			b.TextSize = 15
			b.Parent = modalTabBar
			addCorner(b, 10)
			b.MouseButton1Click:Connect(function()
				giftsTab = tb.Id
				renderModal()
			end)
		end

		if giftsTab == "Session" then
			local elapsed = sessionBase + math.floor(os.clock() - stateAnchor)
			for _, g in ipairs(GameConfig.PLAYTIME_GIFTS) do
				local claimed = playerState.ClaimedGiftsSession[g.Id] == true
				local ready = (not claimed) and (elapsed >= g.RequiredSeconds)
				local row = createRow(modalContent, 64, if ready then Color3.fromRGB(74, 222, 128) else Color3.fromRGB(168, 85, 247))

				local lbl = Instance.new("TextLabel")
				lbl.Size = UDim2.new(0.6, 0, 1, 0)
				lbl.Position = UDim2.new(0, 14, 0, 0)
				lbl.BackgroundTransparency = 1
				lbl.Font = Enum.Font.FredokaOne
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.Text = string.format("🎁 #%d (%s)  •  💎 +%d", g.Index, if currentLang == "EN" then g.LabelEN else g.LabelFR, g.RewardGems)
				lbl.TextColor3 = Color3.new(1, 1, 1)
				lbl.TextSize = 16
				lbl.Parent = row

				local btn = Instance.new("TextButton")
				btn.Size = UDim2.new(0, 124, 0, 36)
				btn.AnchorPoint = Vector2.new(1, 0.5)
				btn.Position = UDim2.new(1, -12, 0.5, 0)
				btn.Font = Enum.Font.FredokaOne
				btn.TextSize = 14
				btn.Parent = row
				addCorner(btn, 10)
				if claimed then
					btn.BackgroundColor3 = Color3.fromRGB(71, 85, 105)
					btn.TextColor3 = Color3.fromRGB(203, 213, 225)
					btn.Text = t("Claimed")
				elseif ready then
					btn.BackgroundColor3 = Color3.fromRGB(74, 222, 128)
					btn.TextColor3 = Color3.fromRGB(15, 23, 42)
					btn.Text = t("Claim")
					btn.MouseButton1Click:Connect(function()
						invokeAction("ClaimGift", g.Id)
					end)
				else
					btn.BackgroundColor3 = Color3.fromRGB(51, 65, 85)
					btn.TextColor3 = Color3.fromRGB(148, 163, 184)
					btn.Text = "⏱ " .. FormatNumber.FormatTime(g.RequiredSeconds - elapsed)
				end
			end
		else
			local card = createRow(modalContent, 170, Color3.fromRGB(56, 189, 248))
			local box = Instance.new("TextBox")
			box.Size = UDim2.new(1, -28, 0, 44)
			box.Position = UDim2.new(0, 14, 0, 16)
			box.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
			box.Font = Enum.Font.FredokaOne
			box.PlaceholderText = t("CodePlaceholder")
			box.Text = ""
			box.TextColor3 = Color3.new(1, 1, 1)
			box.TextSize = 16
			box.ClearTextOnFocus = false
			box.Parent = card
			addCorner(box, 10)
			addStroke(box, Color3.fromRGB(56, 189, 248), 2)

			local btn = Instance.new("TextButton")
			btn.Size = UDim2.new(0, 190, 0, 42)
			btn.AnchorPoint = Vector2.new(0.5, 0)
			btn.Position = UDim2.new(0.5, 0, 0, 72)
			btn.BackgroundColor3 = Color3.fromRGB(74, 222, 128)
			btn.Font = Enum.Font.FredokaOne
			btn.Text = "🔑 " .. t("CodeRedeem")
			btn.TextColor3 = Color3.fromRGB(15, 23, 42)
			btn.TextSize = 17
			btn.Parent = card
			addCorner(btn, 10)
			btn.MouseButton1Click:Connect(function()
				if box.Text ~= "" then
					invokeAction("RedeemCode", box.Text)
					box.Text = ""
				end
			end)

			local hint = Instance.new("TextLabel")
			hint.Size = UDim2.new(1, -20, 0, 32)
			hint.Position = UDim2.new(0, 10, 1, -40)
			hint.BackgroundTransparency = 1
			hint.Font = Enum.Font.GothamBold
			hint.TextWrapped = true
			hint.Text = t("CodeHint")
			hint.TextColor3 = Color3.fromRGB(250, 204, 21)
			hint.TextSize = 12
			hint.Parent = card
		end

	elseif activeModal == "Match" then
		modalTitle.Text = "🗺️ " .. t("Match")
		modalTabBar.Visible = false

		local mapCard = createRow(modalContent, 94, Color3.fromRGB(56, 189, 248))
		local mHdr = Instance.new("TextLabel")
		mHdr.Size = UDim2.new(1, -20, 0, 26)
		mHdr.Position = UDim2.new(0, 12, 0, 8)
		mHdr.BackgroundTransparency = 1
		mHdr.Font = Enum.Font.FredokaOne
		mHdr.TextXAlignment = Enum.TextXAlignment.Left
		mHdr.Text = t("MapSelect")
		mHdr.TextColor3 = Color3.new(1, 1, 1)
		mHdr.TextSize = 16
		mHdr.Parent = mapCard

		for i, m in ipairs(GameConfig.MAPS) do
			local b = Instance.new("TextButton")
			b.Size = UDim2.new(0.48, -10, 0, 44)
			b.Position = UDim2.new(if i == 1 then 0 else 0.52, if i == 1 then 12 else -2, 0, 40)
			b.BackgroundColor3 = if selectedMapDraft == m.Id then m.AccentColor else Color3.fromRGB(15, 23, 42)
			b.Font = Enum.Font.FredokaOne
			b.Text = (if currentLang == "EN" then m.NameEN else m.NameFR) .. string.format(" (×%.2f)", m.RewardMult)
			b.TextColor3 = if selectedMapDraft == m.Id then Color3.fromRGB(15, 23, 42) else Color3.new(1, 1, 1)
			b.TextSize = 13
			b.Parent = mapCard
			addCorner(b, 10)
			b.MouseButton1Click:Connect(function()
				selectedMapDraft = m.Id
				renderModal()
			end)
		end

		local diffCard = createRow(modalContent, 94, Color3.fromRGB(249, 115, 22))
		local dHdr = Instance.new("TextLabel")
		dHdr.Size = UDim2.new(1, -20, 0, 26)
		dHdr.Position = UDim2.new(0, 12, 0, 8)
		dHdr.BackgroundTransparency = 1
		dHdr.Font = Enum.Font.FredokaOne
		dHdr.TextXAlignment = Enum.TextXAlignment.Left
		dHdr.Text = t("DiffSelect")
		dHdr.TextColor3 = Color3.new(1, 1, 1)
		dHdr.TextSize = 16
		dHdr.Parent = diffCard

		for i, d in ipairs(GameConfig.DIFFICULTIES) do
			local b = Instance.new("TextButton")
			b.Size = UDim2.new(0.31, 0, 0, 44)
			b.Position = UDim2.new((i - 1) * 0.33 + 0.02, 0, 0, 40)
			b.BackgroundColor3 = if selectedDiffDraft == d.Id then d.Color else Color3.fromRGB(15, 23, 42)
			b.Font = Enum.Font.FredokaOne
			b.Text = (if currentLang == "EN" then d.NameEN else d.NameFR) .. string.format("\n×%.1f", d.RewardMult)
			b.TextColor3 = if selectedDiffDraft == d.Id then Color3.fromRGB(15, 23, 42) else Color3.new(1, 1, 1)
			b.TextSize = 13
			b.Parent = diffCard
			addCorner(b, 10)
			b.MouseButton1Click:Connect(function()
				selectedDiffDraft = d.Id
				renderModal()
			end)
		end

		local startBtn = Instance.new("TextButton")
		startBtn.Size = UDim2.new(1, -8, 0, 50)
		startBtn.BackgroundColor3 = Color3.fromRGB(74, 222, 128)
		startBtn.Font = Enum.Font.FredokaOne
		startBtn.Text = t("StartMatch")
		startBtn.TextColor3 = Color3.fromRGB(15, 23, 42)
		startBtn.TextSize = 20
		startBtn.Parent = modalContent
		addCorner(startBtn, 14)
		startBtn.MouseButton1Click:Connect(function()
			invokeAction("StartMatch", { MapId = selectedMapDraft, DifficultyId = selectedDiffDraft })
			UIController.CloseModal()
		end)
	end
end

function UIController.OpenModal(name: string)
	if activeModal == name then
		UIController.CloseModal()
		return
	end
	activeModal = name
	modalBackdrop.Visible = true
	renderModal()
end

function UIController.CloseModal()
	activeModal = nil
	if modalBackdrop then
		modalBackdrop.Visible = false
	end
end

local function refreshEndOverlay()
	if not endOverlay or not matchState then
		return
	end
	endOverlay:ClearAllChildren()
	if matchState.Phase ~= "Victory" and matchState.Phase ~= "Defeat" then
		endOverlay.Visible = false
		return
	end

	endOverlay.Visible = true
	local isWin = matchState.Phase == "Victory"
	local card = Instance.new("Frame")
	card.Size = UDim2.new(0, 380, 0, 230)
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	card.Parent = endOverlay
	addCorner(card, 20)
	addStroke(card, if isWin then Color3.fromRGB(250, 204, 21) else Color3.fromRGB(244, 63, 94), 4)

	local hdr = Instance.new("TextLabel")
	hdr.Size = UDim2.new(1, -20, 0, 48)
	hdr.Position = UDim2.new(0, 10, 0, 16)
	hdr.BackgroundTransparency = 1
	hdr.Font = Enum.Font.FredokaOne
	hdr.Text = if isWin then t("VictoryTitle") else t("DefeatTitle")
	hdr.TextColor3 = if isWin then Color3.fromRGB(250, 204, 21) else Color3.fromRGB(244, 63, 94)
	hdr.TextScaled = true
	hdr.Parent = card

	local sum = Instance.new("TextLabel")
	sum.Size = UDim2.new(1, -20, 0, 30)
	sum.Position = UDim2.new(0, 10, 0, 74)
	sum.BackgroundTransparency = 1
	sum.Font = Enum.Font.GothamBold
	sum.Text = t("MatchSummary") .. tostring(matchState.Wave or 0)
	sum.TextColor3 = Color3.new(1, 1, 1)
	sum.TextSize = 18
	sum.Parent = card

	if isWin then
		local endBtn = Instance.new("TextButton")
		endBtn.Size = UDim2.new(0, 165, 0, 46)
		endBtn.Position = UDim2.new(0, 18, 1, -64)
		endBtn.BackgroundColor3 = Color3.fromRGB(168, 85, 247)
		endBtn.Font = Enum.Font.FredokaOne
		endBtn.Text = t("ContinueEndless")
		endBtn.TextColor3 = Color3.new(1, 1, 1)
		endBtn.TextSize = 16
		endBtn.Parent = card
		addCorner(endBtn, 12)
		endBtn.MouseButton1Click:Connect(function()
			invokeAction("ContinueEndless", nil)
		end)
	end

	local reBtn = Instance.new("TextButton")
	reBtn.Size = UDim2.new(0, if isWin then 165 else 240, 0, 46)
	reBtn.AnchorPoint = Vector2.new(if isWin then 1 else 0.5, 1)
	reBtn.Position = if isWin then UDim2.new(1, -18, 1, -18) else UDim2.new(0.5, 0, 1, -18)
	reBtn.BackgroundColor3 = Color3.fromRGB(74, 222, 128)
	reBtn.Font = Enum.Font.FredokaOne
	reBtn.Text = t("RestartMatch")
	reBtn.TextColor3 = Color3.fromRGB(15, 23, 42)
	reBtn.TextSize = 17
	reBtn.Parent = card
	addCorner(reBtn, 12)
	reBtn.MouseButton1Click:Connect(function()
		invokeAction("StartMatch", { MapId = matchState.MapId, DifficultyId = matchState.DifficultyId })
	end)
end

local function refreshAll()
	if not screenGui then
		return
	end
	if playerState then
		currentLang = if playerState.Language == "EN" then "EN" else "FR"
		goldLabel.Text = "💰 " .. FormatNumber.Abbreviate(playerState.Gold or 0)
		gemsLabel.Text = "💎 " .. FormatNumber.Abbreviate(playerState.Gems or 0)
		langBtn.Text = if currentLang == "FR" then "🇫🇷 FR" else "🇬🇧 EN"
		muteBtn.Text = if EffectsController.IsMuted() then "🔇" else "🔊"

		if dockButtons.Shop then dockButtons.Shop.Text = "🔧 " .. t("Shop") end
		if dockButtons.Quests then dockButtons.Quests.Text = "🎯 " .. t("Quests") end
		if dockButtons.Gifts then dockButtons.Gifts.Text = "🎁 " .. t("Gifts") end
		if dockButtons.Match then dockButtons.Match.Text = "🗺️ " .. t("Match") end

		renderHotbar()
	end
	if matchState then
		local waveCap = if matchState.EndlessMode then "∞" else tostring(GameConfig.MATCH.MaxWaveBeforeEndless)
		waveLabel.Text = string.format("🌊 %s %d/%s", t("Wave"), matchState.Wave or 0, waveCap)
		hpLabel.Text = string.format("🛡️ %d/%d", matchState.BaseHP or 0, matchState.MaxBaseHP or 100)
		speedBtn.Text = if matchState.SpeedMult == 2 then "⚡ " .. t("Speed2x") else "⚡ " .. t("Speed1x")
		speedBtn.BackgroundColor3 = if matchState.SpeedMult == 2 then Color3.fromRGB(250, 204, 21) else Color3.fromRGB(30, 41, 59)
		speedBtn.TextColor3 = if matchState.SpeedMult == 2 then Color3.fromRGB(15, 23, 42) else Color3.new(1, 1, 1)

		autoSkipBtn.Text = if matchState.AutoSkip then t("AutoSkipOn") else t("AutoSkipOff")
		skipWaveBtn.Text = "⏭ " .. t("SkipWave")
		skipWaveBtn.Visible = matchState.Phase == "Playing" and not matchState.WaveSpawning

		refreshEndOverlay()
	end
	renderInspector()
	if activeModal then
		renderModal()
	end
end

function UIController.UpdatePlayerState(newState: any)
	playerState = newState
	stateAnchor = os.clock()
	sessionBase = newState.SessionElapsed or 0
	orbitalBase = newState.OrbitalCooldown or 0
	if matchState then
		PlacementController.UpdateContext(matchState.MapId, newState.TowerTraits)
	end
	refreshAll()
end

function UIController.UpdateMatchState(newMatch: any)
	matchState = newMatch
	if newMatch.MapId then
		selectedMapDraft = newMatch.MapId
		PlacementController.UpdateContext(newMatch.MapId, if playerState then playerState.TowerTraits else nil)
	end
	if newMatch.DifficultyId then
		selectedDiffDraft = newMatch.DifficultyId
	end
	refreshAll()
end

local function makePill(parent: Instance, color: Color3, w: number): TextLabel
	local p = Instance.new("Frame")
	p.Size = UDim2.new(0, w, 0, 36)
	p.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	p.BackgroundTransparency = 0.1
	p.Parent = parent
	addCorner(p, 10)
	addStroke(p, color, 2)
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(1, -10, 1, 0)
	l.Position = UDim2.new(0, 5, 0, 0)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.Text = "..."
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextScaled = true
	l.Parent = p
	return l
end

function UIController.Init()
	local old = playerGui:FindFirstChild("StarBastionHUD")
	if old then
		old:Destroy()
	end

	screenGui = Instance.new("ScreenGui")
	screenGui.Name = "StarBastionHUD"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = playerGui

	-- === TOP BAR ===
	local topBar = Instance.new("Frame")
	topBar.Size = UDim2.new(1, -20, 0, 42)
	topBar.Position = UDim2.new(0, 10, 0, 8)
	topBar.BackgroundTransparency = 1
	topBar.Parent = screenGui

	local tl = Instance.new("UIListLayout")
	tl.FillDirection = Enum.FillDirection.Horizontal
	tl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	tl.VerticalAlignment = Enum.VerticalAlignment.Center
	tl.Padding = UDim.new(0, 7)
	tl.Parent = topBar

	goldLabel = makePill(topBar, Color3.fromRGB(250, 204, 21), 112)
	gemsLabel = makePill(topBar, Color3.fromRGB(168, 85, 247), 108)
	waveLabel = makePill(topBar, Color3.fromRGB(56, 189, 248), 132)
	hpLabel = makePill(topBar, Color3.fromRGB(74, 222, 128), 118)

	speedBtn = Instance.new("TextButton")
	speedBtn.Size = UDim2.new(0, 96, 0, 36)
	speedBtn.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
	speedBtn.Font = Enum.Font.FredokaOne
	speedBtn.Text = "⚡ 1×"
	speedBtn.TextColor3 = Color3.new(1, 1, 1)
	speedBtn.TextSize = 14
	speedBtn.Parent = topBar
	addCorner(speedBtn, 10)
	addStroke(speedBtn, Color3.fromRGB(250, 204, 21), 2)
	speedBtn.MouseButton1Click:Connect(function()
		invokeAction("ToggleSpeed", nil)
	end)

	autoSkipBtn = Instance.new("TextButton")
	autoSkipBtn.Size = UDim2.new(0, 114, 0, 36)
	autoSkipBtn.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
	autoSkipBtn.Font = Enum.Font.FredokaOne
	autoSkipBtn.Text = "Auto-Skip: ON"
	autoSkipBtn.TextColor3 = Color3.new(1, 1, 1)
	autoSkipBtn.TextSize = 13
	autoSkipBtn.Parent = topBar
	addCorner(autoSkipBtn, 10)
	addStroke(autoSkipBtn, Color3.fromRGB(56, 189, 248), 2)
	autoSkipBtn.MouseButton1Click:Connect(function()
		invokeAction("ToggleAutoSkip", nil)
	end)

	skipWaveBtn = Instance.new("TextButton")
	skipWaveBtn.Size = UDim2.new(0, 118, 0, 36)
	skipWaveBtn.BackgroundColor3 = Color3.fromRGB(74, 222, 128)
	skipWaveBtn.Font = Enum.Font.FredokaOne
	skipWaveBtn.Text = "⏭ Vague"
	skipWaveBtn.TextColor3 = Color3.fromRGB(15, 23, 42)
	skipWaveBtn.TextSize = 14
	skipWaveBtn.Visible = false
	skipWaveBtn.Parent = topBar
	addCorner(skipWaveBtn, 10)
	skipWaveBtn.MouseButton1Click:Connect(function()
		invokeAction("SkipWave", nil)
	end)

	langBtn = Instance.new("TextButton")
	langBtn.Size = UDim2.new(0, 72, 0, 36)
	langBtn.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
	langBtn.Font = Enum.Font.FredokaOne
	langBtn.Text = "🇫🇷 FR"
	langBtn.TextColor3 = Color3.new(1, 1, 1)
	langBtn.TextSize = 13
	langBtn.Parent = topBar
	addCorner(langBtn, 10)
	addStroke(langBtn, Color3.fromRGB(148, 163, 184), 2)
	langBtn.MouseButton1Click:Connect(function()
		invokeAction("SetLanguage", if currentLang == "FR" then "EN" else "FR")
	end)

	muteBtn = Instance.new("TextButton")
	muteBtn.Size = UDim2.new(0, 40, 0, 36)
	muteBtn.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
	muteBtn.Font = Enum.Font.FredokaOne
	muteBtn.Text = "🔊"
	muteBtn.TextColor3 = Color3.new(1, 1, 1)
	muteBtn.TextSize = 17
	muteBtn.Parent = topBar
	addCorner(muteBtn, 10)
	addStroke(muteBtn, Color3.fromRGB(148, 163, 184), 2)
	muteBtn.MouseButton1Click:Connect(function()
		EffectsController.SetMuted(not EffectsController.IsMuted())
		muteBtn.Text = if EffectsController.IsMuted() then "🔇" else "🔊"
	end)

	-- === LEFT DOCK ===
	local leftDock = Instance.new("Frame")
	leftDock.Size = UDim2.new(0, 140, 0, 220)
	leftDock.AnchorPoint = Vector2.new(0, 0.5)
	leftDock.Position = UDim2.new(0, 12, 0.5, -10)
	leftDock.BackgroundTransparency = 1
	leftDock.Parent = screenGui

	local dl = Instance.new("UIListLayout")
	dl.Padding = UDim.new(0, 8)
	dl.Parent = leftDock

	for _, d in ipairs({
		{ Id = "Shop", Col = Color3.fromRGB(168, 85, 247), Lbl = "🔧 Tours & Traits" },
		{ Id = "Quests", Col = Color3.fromRGB(56, 189, 248), Lbl = "🎯 Quêtes" },
		{ Id = "Gifts", Col = Color3.fromRGB(244, 114, 182), Lbl = "🎁 Cadeaux" },
		{ Id = "Match", Col = Color3.fromRGB(74, 222, 128), Lbl = "🗺️ Partie" },
	}) do
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(1, 0, 0, 44)
		b.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
		b.Font = Enum.Font.FredokaOne
		b.Text = d.Lbl
		b.TextColor3 = Color3.new(1, 1, 1)
		b.TextSize = 14
		b.Parent = leftDock
		addCorner(b, 12)
		addStroke(b, d.Col, 2.2)
		b.MouseButton1Click:Connect(function()
			EffectsController.PlaySound("UIClick")
			UIController.OpenModal(d.Id)
		end)
		dockButtons[d.Id] = b
	end

	-- === BANNIÈRE MODE PLACEMENT ===
	placeBanner = Instance.new("Frame")
	placeBanner.Size = UDim2.new(0, 460, 0, 38)
	placeBanner.AnchorPoint = Vector2.new(0.5, 0)
	placeBanner.Position = UDim2.new(0.5, 0, 0, 56)
	placeBanner.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	placeBanner.Visible = false
	placeBanner.Parent = screenGui
	addCorner(placeBanner, 10)
	addStroke(placeBanner, Color3.fromRGB(74, 222, 128), 2)

	placeBannerLbl = Instance.new("TextLabel")
	placeBannerLbl.Size = UDim2.new(1, -100, 1, 0)
	placeBannerLbl.Position = UDim2.new(0, 10, 0, 0)
	placeBannerLbl.BackgroundTransparency = 1
	placeBannerLbl.Font = Enum.Font.GothamBold
	placeBannerLbl.Text = t("PlaceHint")
	placeBannerLbl.TextColor3 = Color3.new(1, 1, 1)
	placeBannerLbl.TextScaled = true
	placeBannerLbl.Parent = placeBanner

	local cancelP = Instance.new("TextButton")
	cancelP.Size = UDim2.new(0, 82, 0, 28)
	cancelP.AnchorPoint = Vector2.new(1, 0.5)
	cancelP.Position = UDim2.new(1, -6, 0.5, 0)
	cancelP.BackgroundColor3 = Color3.fromRGB(239, 68, 68)
	cancelP.Font = Enum.Font.FredokaOne
	cancelP.Text = t("CancelPlace")
	cancelP.TextColor3 = Color3.new(1, 1, 1)
	cancelP.TextSize = 13
	cancelP.Parent = placeBanner
	addCorner(cancelP, 8)
	cancelP.MouseButton1Click:Connect(function()
		PlacementController.CancelPlacement()
	end)

	-- === INSPECTEUR DE TOUR (DROITE) ===
	inspectorFrame = Instance.new("Frame")
	inspectorFrame.Name = "TowerInspector"
	inspectorFrame.Size = UDim2.new(0, 250, 0, 182)
	inspectorFrame.AnchorPoint = Vector2.new(1, 0.5)
	inspectorFrame.Position = UDim2.new(1, -14, 0.5, 0)
	inspectorFrame.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	inspectorFrame.Visible = false
	inspectorFrame.Parent = screenGui

	-- === BOUTON FRAPPE ORBITALE + HOTBAR 6 TOURS (BAS) ===
	orbitalBtn = Instance.new("TextButton")
	orbitalBtn.Size = UDim2.new(0, 210, 0, 38)
	orbitalBtn.AnchorPoint = Vector2.new(0.5, 1)
	orbitalBtn.Position = UDim2.new(0.5, 0, 1, -94)
	orbitalBtn.BackgroundColor3 = Color3.fromRGB(56, 189, 248)
	orbitalBtn.Font = Enum.Font.FredokaOne
	orbitalBtn.Text = "☄️ FRAPPE ORBITALE"
	orbitalBtn.TextColor3 = Color3.fromRGB(15, 23, 42)
	orbitalBtn.TextSize = 15
	orbitalBtn.Parent = screenGui
	addCorner(orbitalBtn, 12)
	addStroke(orbitalBtn, Color3.new(1, 1, 1), 2)
	orbitalBtn.MouseButton1Click:Connect(function()
		invokeAction("CastOrbitalStrike", nil)
	end)

	hotbarFrame = Instance.new("Frame")
	hotbarFrame.Name = "TowerHotbar"
	hotbarFrame.Size = UDim2.new(0, 620, 0, 78)
	hotbarFrame.AnchorPoint = Vector2.new(0.5, 1)
	hotbarFrame.Position = UDim2.new(0.5, 0, 1, -10)
	hotbarFrame.BackgroundTransparency = 1
	hotbarFrame.Parent = screenGui

	local hl = Instance.new("UIListLayout")
	hl.FillDirection = Enum.FillDirection.Horizontal
	hl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	hl.Padding = UDim.new(0, 7)
	hl.Parent = hotbarFrame

	-- === MODAL UNIFIÉ ===
	modalBackdrop = Instance.new("Frame")
	modalBackdrop.Size = UDim2.fromScale(1, 1)
	modalBackdrop.BackgroundColor3 = Color3.fromRGB(2, 6, 23)
	modalBackdrop.BackgroundTransparency = 0.45
	modalBackdrop.Visible = false
	modalBackdrop.ZIndex = 10
	modalBackdrop.Parent = screenGui

	local win = Instance.new("Frame")
	win.Size = UDim2.new(0, 520, 0, 420)
	win.AnchorPoint = Vector2.new(0.5, 0.5)
	win.Position = UDim2.fromScale(0.5, 0.5)
	win.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	win.ZIndex = 11
	win.Parent = modalBackdrop
	addCorner(win, 20)
	addStroke(win, Color3.fromRGB(56, 189, 248), 3)

	modalTitle = Instance.new("TextLabel")
	modalTitle.Size = UDim2.new(1, -70, 0, 42)
	modalTitle.Position = UDim2.new(0, 16, 0, 10)
	modalTitle.BackgroundTransparency = 1
	modalTitle.Font = Enum.Font.FredokaOne
	modalTitle.TextXAlignment = Enum.TextXAlignment.Left
	modalTitle.Text = "Modal"
	modalTitle.TextColor3 = Color3.new(1, 1, 1)
	modalTitle.TextSize = 24
	modalTitle.ZIndex = 12
	modalTitle.Parent = win

	local closeM = Instance.new("TextButton")
	closeM.Size = UDim2.new(0, 36, 0, 36)
	closeM.AnchorPoint = Vector2.new(1, 0)
	closeM.Position = UDim2.new(1, -12, 0, 12)
	closeM.BackgroundColor3 = Color3.fromRGB(239, 68, 68)
	closeM.Font = Enum.Font.FredokaOne
	closeM.Text = "✕"
	closeM.TextColor3 = Color3.new(1, 1, 1)
	closeM.TextSize = 18
	closeM.ZIndex = 12
	closeM.Parent = win
	addCorner(closeM, 10)
	closeM.MouseButton1Click:Connect(function()
		UIController.CloseModal()
	end)

	modalTabBar = Instance.new("Frame")
	modalTabBar.Size = UDim2.new(1, -24, 0, 36)
	modalTabBar.Position = UDim2.new(0, 12, 0, 56)
	modalTabBar.BackgroundTransparency = 1
	modalTabBar.ZIndex = 12
	modalTabBar.Parent = win

	modalContent = Instance.new("ScrollingFrame")
	modalContent.Size = UDim2.new(1, -24, 1, -108)
	modalContent.Position = UDim2.new(0, 12, 0, 96)
	modalContent.BackgroundTransparency = 1
	modalContent.BorderSizePixel = 0
	modalContent.ScrollBarThickness = 6
	modalContent.AutomaticCanvasSize = Enum.AutomaticSize.Y
	modalContent.CanvasSize = UDim2.new(0, 0, 0, 0)
	modalContent.ZIndex = 12
	modalContent.Parent = win
	local ml = Instance.new("UIListLayout")
	ml.Padding = UDim.new(0, 8)
	ml.Parent = modalContent

	-- === OVERLAY VICTOIRE / DÉFAITE ===
	endOverlay = Instance.new("Frame")
	endOverlay.Size = UDim2.fromScale(1, 1)
	endOverlay.BackgroundColor3 = Color3.fromRGB(2, 6, 23)
	endOverlay.BackgroundTransparency = 0.45
	endOverlay.Visible = false
	endOverlay.ZIndex = 18
	endOverlay.Parent = screenGui

	-- === TOASTS ===
	toastContainer = Instance.new("Frame")
	toastContainer.Size = UDim2.new(0, 400, 0, 160)
	toastContainer.AnchorPoint = Vector2.new(0.5, 0)
	toastContainer.Position = UDim2.new(0.5, 0, 0, 100)
	toastContainer.BackgroundTransparency = 1
	toastContainer.ZIndex = 25
	toastContainer.Parent = screenGui
	local tLay = Instance.new("UIListLayout")
	tLay.HorizontalAlignment = Enum.HorizontalAlignment.Center
	tLay.Padding = UDim.new(0, 6)
	tLay.Parent = toastContainer

	-- Branche PlacementController -> UIController
	PlacementController.SetHandlers(
		function(towerId: string, pos: Vector3)
			invokeAction("PlaceTower", { TowerId = towerId, Position = pos })
		end,
		function(model: Model?)
			selectedTowerModel = model
			renderInspector()
		end,
		function(activeTowerId: string?)
			placeBanner.Visible = activeTowerId ~= nil
			placeBannerLbl.Text = t("PlaceHint")
		end
	)

	-- Raccourcis clavier 1..6 pour placer vite
	local numKeys = {
		Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three,
		Enum.KeyCode.Four, Enum.KeyCode.Five, Enum.KeyCode.Six,
	}
	UserInputService.InputBegan:Connect(function(input: InputObject, gp: boolean)
		if gp or not playerState then
			return
		end
		for idx, kc in ipairs(numKeys) do
			if input.KeyCode == kc then
				local def = Towers.LIST[idx]
				if def and playerState.UnlockedTowers[def.Id] then
					PlacementController.StartPlacement(def.Id)
				end
			end
		end
	end)

	-- Mise à jour chaque seconde du cooldown Frappe Orbitale
	task.spawn(function()
		while true do
			task.wait(1)
			if playerState and orbitalBtn then
				local rem = math.max(0, orbitalBase - math.floor(os.clock() - stateAnchor))
				if rem <= 0 then
					orbitalBtn.BackgroundColor3 = Color3.fromRGB(56, 189, 248)
					orbitalBtn.TextColor3 = Color3.fromRGB(15, 23, 42)
					orbitalBtn.Text = t("OrbitalReady")
				else
					orbitalBtn.BackgroundColor3 = Color3.fromRGB(51, 65, 85)
					orbitalBtn.TextColor3 = Color3.fromRGB(148, 163, 184)
					orbitalBtn.Text = t("OrbitalWait") .. FormatNumber.FormatTime(rem)
				end
			end
		end
	end)
end

return UIController
