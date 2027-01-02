--!strict
-- StarterPlayerScripts/UI/Panels/EndMatchModal.luau
-- Ecran de fin de partie / Victoire vague 15 :
-- Vague, score, Etoiles detaillees, record battu, barre vers prochain deblocage,
-- podium multijoueur (si 2+ joueurs), boutons "Continuer en infini" / "Nouvelle partie" ou "Rejouer".

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigFolder = ReplicatedStorage:WaitForChild("Config")
local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig"))
local FormatNumber = require(ModulesFolder:WaitForChild("FormatNumber"))
local Components = require(script.Parent.Parent:WaitForChild("Components"))

local EndMatchModal = {}

export type EndMatchCallbacks = {
	OnContinueEndless: () -> (),
	OnRestartMatch: () -> (),
}

function EndMatchModal.Create(screenGui: ScreenGui, callbacks: EndMatchCallbacks)
	local modal = Components.CreateModalWindow(
		screenGui,
		"EndMatchModal",
		"VICTOIRE !",
		Components.COLORS.GoldTop,
		Components.COLORS.GoldBot,
		1.42,
		nil
	)
	modal.Backdrop.ZIndex = 34
	modal.Window.ZIndex = 35

	local body = modal.Body

	-- Badge "NOUVEAU RECORD !"
	local recordPill = Instance.new("Frame")
	recordPill.Size = UDim2.fromScale(0.42, 0.10)
	recordPill.Position = UDim2.fromScale(0.5, 0.01)
	recordPill.AnchorPoint = Vector2.new(0.5, 0)
	recordPill.BackgroundColor3 = Color3.new(1, 1, 1)
	recordPill.BorderSizePixel = 0
	recordPill.Visible = false
	recordPill.ZIndex = 36
	recordPill.Parent = body
	Components.AddCorner(recordPill, UDim.new(0.45, 0))
	Components.AddGradient(recordPill, Components.COLORS.GoldTop, Components.COLORS.OrangeBot)
	Components.AddStroke(recordPill, 2.2)
	Components.MakeOutlinedLabel(recordPill, "NOUVEAU RECORD !", UDim2.fromScale(0.92, 0.84), UDim2.fromScale(0.04, 0.08)).ZIndex = 37

	-- Resume stats + Etoiles detaillees
	local statsCard = Instance.new("Frame")
	statsCard.Size = UDim2.fromScale(1, 0.36)
	statsCard.Position = UDim2.fromScale(0, 0.13)
	statsCard.BackgroundColor3 = Components.COLORS.CardBg
	statsCard.BorderSizePixel = 0
	statsCard.ZIndex = 36
	statsCard.Parent = body
	Components.AddCorner(statsCard, UDim.new(0, 14))
	Components.AddStroke(statsCard, 2.2)

	local summaryLbl = Instance.new("TextLabel")
	summaryLbl.Size = UDim2.fromScale(0.94, 0.88)
	summaryLbl.Position = UDim2.fromScale(0.03, 0.06)
	summaryLbl.BackgroundTransparency = 1
	summaryLbl.Font = Enum.Font.FredokaOne
	summaryLbl.Text = ""
	summaryLbl.TextColor3 = Components.COLORS.TextDark
	summaryLbl.TextWrapped = true
	summaryLbl.TextScaled = true
	summaryLbl.ZIndex = 37
	summaryLbl.Parent = statsCard

	-- Barre vers le prochain deblocage (boucle de session)
	local unlockBox = Instance.new("Frame")
	unlockBox.Size = UDim2.fromScale(1, 0.15)
	unlockBox.Position = UDim2.fromScale(0, 0.52)
	unlockBox.BackgroundColor3 = Color3.fromRGB(255, 248, 232)
	unlockBox.BorderSizePixel = 0
	unlockBox.ZIndex = 36
	unlockBox.Parent = body
	Components.AddCorner(unlockBox, UDim.new(0, 12))
	Components.AddStroke(unlockBox, 2, Components.COLORS.GoldBot)

	local unlockLbl = Instance.new("TextLabel")
	unlockLbl.Size = UDim2.fromScale(0.94, 0.42)
	unlockLbl.Position = UDim2.fromScale(0.03, 0.06)
	unlockLbl.BackgroundTransparency = 1
	unlockLbl.Font = Enum.Font.FredokaOne
	unlockLbl.Text = "Prochain déblocage :"
	unlockLbl.TextColor3 = Components.COLORS.TextDark
	unlockLbl.TextXAlignment = Enum.TextXAlignment.Left
	unlockLbl.TextScaled = true
	unlockLbl.ZIndex = 37
	unlockLbl.Parent = unlockBox

	local unlockBarBg = Instance.new("Frame")
	unlockBarBg.Size = UDim2.fromScale(0.94, 0.36)
	unlockBarBg.Position = UDim2.fromScale(0.03, 0.54)
	unlockBarBg.BackgroundColor3 = Color3.fromRGB(214, 224, 238)
	unlockBarBg.BorderSizePixel = 0
	unlockBarBg.ZIndex = 37
	unlockBarBg.Parent = unlockBox
	Components.AddCorner(unlockBarBg, UDim.new(0.45, 0))
	Components.AddStroke(unlockBarBg, 1.8)

	local unlockFill = Instance.new("Frame")
	unlockFill.Size = UDim2.fromScale(0, 1)
	unlockFill.BackgroundColor3 = Color3.new(1, 1, 1)
	unlockFill.BorderSizePixel = 0
	unlockFill.ZIndex = 38
	unlockFill.Parent = unlockBarBg
	Components.AddCorner(unlockFill, UDim.new(0.45, 0))
	Components.AddGradient(unlockFill, Components.COLORS.GoldTop, Components.COLORS.OrangeBot)

	local unlockBarTxt = Components.MakeOutlinedLabel(unlockBarBg, "0 / 40", UDim2.fromScale(1, 0.9), UDim2.fromScale(0, 0.05))
	unlockBarTxt.ZIndex = 39

	-- Podium multijoueur (visible si 2+ joueurs)
	local podiumLbl = Instance.new("TextLabel")
	podiumLbl.Size = UDim2.fromScale(1, 0.12)
	podiumLbl.Position = UDim2.fromScale(0, 0.69)
	podiumLbl.BackgroundTransparency = 1
	podiumLbl.Font = Enum.Font.FredokaOne
	podiumLbl.Text = ""
	podiumLbl.TextColor3 = Components.COLORS.TextDark
	podiumLbl.TextWrapped = true
	podiumLbl.TextScaled = true
	podiumLbl.ZIndex = 36
	podiumLbl.Parent = body

	-- Boutons d'action en bas
	local endlessBtn = Components.CreateActionButton(
		body,
		"CONTINUER EN INFINI",
		"Purple",
		UDim2.fromScale(0.48, 0.16),
		UDim2.fromScale(0, 0.98),
		Vector2.new(0, 1),
		callbacks.OnContinueEndless
	)
	endlessBtn.Name = "ContinueEndlessBtn"
	endlessBtn.ZIndex = 37

	local replayBtn = Components.CreateActionButton(
		body,
		"REJOUER",
		"Buy",
		UDim2.fromScale(0.48, 0.16),
		UDim2.fromScale(1, 0.98),
		Vector2.new(1, 1),
		callbacks.OnRestartMatch
	)
	replayBtn.Name = "ReplayBtn"
	replayBtn.ZIndex = 37

	local function refresh(pState: any, mState: any)
		if not mState then
			return
		end
		local phase = mState.Phase
		if phase ~= "VictoryChoice" and phase ~= "Defeat" then
			modal.SetOpen(false)
			return
		end

		local summary = if pState then pState.LastEndSummary else nil
		local isWinChoice = (phase == "VictoryChoice")

		if isWinChoice then
			modal.TitleLabel.Text = "VICTOIRE — VAGUE 15 TERMINÉE !"
			Components.SetGradientColors(modal.HeaderGrad, Components.COLORS.GoldTop, Components.COLORS.GoldBot)
			endlessBtn.Visible = true
			replayBtn.Size = UDim2.fromScale(0.48, 0.16)
			replayBtn.Position = UDim2.fromScale(1, 0.98)
			replayBtn.AnchorPoint = Vector2.new(1, 1)
			Components.SetActionButtonText(replayBtn, "NOUVELLE PARTIE")
		else
			modal.TitleLabel.Text = if mState.IsEndless then "FIN DU MODE INFINI" else "CHÂTEAU TOMBÉ"
			Components.SetGradientColors(modal.HeaderGrad, Components.COLORS.RedTop, Components.COLORS.RedBot)
			endlessBtn.Visible = false
			replayBtn.Size = UDim2.fromScale(0.66, 0.16)
			replayBtn.Position = UDim2.fromScale(0.5, 0.98)
			replayBtn.AnchorPoint = Vector2.new(0.5, 1)
			Components.SetActionButtonText(replayBtn, "REJOUER")
		end

		if summary then
			recordPill.Visible = summary.NewRecord == true
			local br = summary.Breakdown or {}
			local diffName = if summary.IsDaily then "Défi du jour" else GameConfig.GetDifficulty(summary.DifficultyId).NameFR
			local starDetail = string.format(
				"Vagues +%d%s%s | Diff ×%.2g | Ren. ×%.1f  =>  +%d Étoiles (+%d XP)",
				br.WaveStars or 0,
				if (br.VictoryStars or 0) > 0 then string.format(" + Victoire +%d", br.VictoryStars) else "",
				if (br.EndlessStars or 0) > 0 then string.format(" + Infini +%d", br.EndlessStars) else "",
				br.DiffMult or 1,
				br.RebirthMult or 1,
				br.TotalStars or 0,
				br.TotalXP or 0
			)
			summaryLbl.Text = string.format(
				"Mode : %s   |   Vague atteinte : %d   |   Score : %s\nEnnemis vaincus : %d   |   Tours : %d\n%s",
				diffName,
				summary.Wave or 0,
				FormatNumber.Abbreviate(summary.TeamScore or 0),
				summary.EnemiesKilled or 0,
				summary.TowersBuilt or 0,
				starDetail
			)

			local nu = summary.NextUnlock
			if nu then
				unlockBox.Visible = true
				unlockLbl.Text = string.format("Prochain déblocage : %s", nu.Label)
				local ratio = math.clamp((nu.Current or 0) / math.max(1, nu.Target or 1), 0, 1)
				unlockFill.Size = UDim2.fromScale(ratio, 1)
				unlockBarTxt.Text = if ratio >= 1 then "Disponible maintenant !" else string.format("%d / %d Étoiles", nu.Current or 0, nu.Target or 1)
			else
				unlockBox.Visible = false
			end

			local podium = summary.Podium or {}
			if #podium >= 2 then
				local parts: { string } = {}
				for i = 1, math.min(3, #podium) do
					local entry = podium[i]
					table.insert(parts, string.format("#%d %s (%s dég.)", i, entry.Name, FormatNumber.Abbreviate(entry.Damage or 0)))
				end
				podiumLbl.Text = "Podium : " .. table.concat(parts, "   |   ")
				podiumLbl.Visible = true
			else
				podiumLbl.Visible = false
			end
		else
			recordPill.Visible = false
			summaryLbl.Text = string.format("Vague atteinte : %d   |   Score : %s", mState.Wave or 0, FormatNumber.Abbreviate(mState.TeamScore or 0))
			unlockBox.Visible = false
			podiumLbl.Visible = false
		end

		modal.SetOpen(true)
	end

	return {
		Refresh = refresh,
		IsOpen = modal.IsOpen,
		SetOpen = modal.SetOpen,
	}
end

return EndMatchModal
