--!strict
-- StarterPlayerScripts/UI/Components.luau
-- Composants UI style simulateur Roblox : formes arrondies genereuses, couleurs vives et claires,
-- UIStroke 3 sombre, degrades legers, texte blanc FredokaOne, icones vectorielles (zero emoji),
-- fenetres modales centrees (Back 0.25s, gros X rouge), boutons de menu avec point rouge, et cartes 3D.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")
local AssetLoader = require(ModulesFolder:WaitForChild("AssetLoader"))

local Components = {}

Components.COLORS = {
	Outline = Color3.fromRGB(32, 38, 54),
	PanelBg = Color3.fromRGB(248, 251, 255),
	CardBg = Color3.fromRGB(232, 241, 252),
	TextDark = Color3.fromRGB(42, 50, 68),
	TextMuted = Color3.fromRGB(98, 110, 132),

	BlueTop = Color3.fromRGB(82, 192, 255),
	BlueBot = Color3.fromRGB(36, 136, 232),

	GreenTop = Color3.fromRGB(102, 224, 108),
	GreenBot = Color3.fromRGB(48, 174, 68),

	OrangeTop = Color3.fromRGB(255, 184, 64),
	OrangeBot = Color3.fromRGB(236, 126, 28),

	PurpleTop = Color3.fromRGB(196, 124, 255),
	PurpleBot = Color3.fromRGB(138, 66, 218),

	PinkTop = Color3.fromRGB(255, 122, 182),
	PinkBot = Color3.fromRGB(224, 62, 132),

	GoldTop = Color3.fromRGB(255, 222, 76),
	GoldBot = Color3.fromRGB(238, 168, 24),

	RedTop = Color3.fromRGB(252, 98, 98),
	RedBot = Color3.fromRGB(214, 48, 56),

	GreyTop = Color3.fromRGB(182, 190, 204),
	GreyBot = Color3.fromRGB(142, 150, 166),
}

function Components.AddCorner(parent: GuiObject, radius: UDim): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
	return c
end

function Components.AddStroke(parent: GuiObject, thickness: number?, color: Color3?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color or Components.COLORS.Outline
	s.Thickness = thickness or 3
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

function Components.AddTextStroke(parent: TextLabel | TextButton, thickness: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = Components.COLORS.Outline
	s.Thickness = math.min(thickness or 1.8, 2)
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Parent = parent
	return s
end

function Components.AddGradient(parent: GuiObject, topColor: Color3, bottomColor: Color3): UIGradient
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, topColor),
		ColorSequenceKeypoint.new(1, bottomColor),
	})
	g.Parent = parent
	return g
end

function Components.SetGradientColors(grad: UIGradient, topColor: Color3, bottomColor: Color3)
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, topColor),
		ColorSequenceKeypoint.new(1, bottomColor),
	})
end

function Components.MakeOutlinedLabel(
	parent: Instance,
	text: string,
	size: UDim2,
	pos: UDim2?,
	alignX: Enum.TextXAlignment?
): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Size = size
	lbl.Position = pos or UDim2.fromScale(0, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.Text = text
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.TextScaled = true
	lbl.TextXAlignment = alignX or Enum.TextXAlignment.Center
	lbl.Parent = parent
	Components.AddTextStroke(lbl, 1.8)
	return lbl
end

-- Icones geometriques propres construites en Frames (zero emoji)
function Components.CreateIcon(parent: Instance, kind: string, size: UDim2, pos: UDim2?, anchor: Vector2?): Frame
	local holder = Instance.new("Frame")
	holder.Name = "Icon_" .. kind
	holder.Size = size
	holder.Position = pos or UDim2.fromScale(0.5, 0.5)
	holder.AnchorPoint = anchor or Vector2.new(0.5, 0.5)
	holder.BackgroundTransparency = 1
	holder.Parent = parent

	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 1
	ar.Parent = holder

	if kind == "Coin" then
		local outer = Instance.new("Frame")
		outer.Size = UDim2.fromScale(0.86, 0.86)
		outer.Position = UDim2.fromScale(0.5, 0.5)
		outer.AnchorPoint = Vector2.new(0.5, 0.5)
		outer.BackgroundColor3 = Color3.new(1, 1, 1)
		outer.BorderSizePixel = 0
		outer.Parent = holder
		Components.AddCorner(outer, UDim.new(1, 0))
		Components.AddGradient(outer, Components.COLORS.GoldTop, Components.COLORS.GoldBot)
		Components.AddStroke(outer, 2.2)

		local inner = Instance.new("Frame")
		inner.Size = UDim2.fromScale(0.54, 0.54)
		inner.Position = UDim2.fromScale(0.5, 0.5)
		inner.AnchorPoint = Vector2.new(0.5, 0.5)
		inner.BackgroundColor3 = Color3.fromRGB(255, 240, 148)
		inner.BorderSizePixel = 0
		inner.Parent = outer
		Components.AddCorner(inner, UDim.new(1, 0))

	elseif kind == "Star" then
		-- Etoile brillante (deux losanges croises)
		for _, rot in ipairs({ 0, 45 }) do
			local d = Instance.new("Frame")
			d.Size = UDim2.fromScale(0.64, 0.64)
			d.Position = UDim2.fromScale(0.5, 0.5)
			d.AnchorPoint = Vector2.new(0.5, 0.5)
			d.Rotation = rot
			d.BackgroundColor3 = Color3.new(1, 1, 1)
			d.BorderSizePixel = 0
			d.Parent = holder
			Components.AddCorner(d, UDim.new(0.18, 0))
			Components.AddGradient(d, Components.COLORS.GoldTop, Components.COLORS.OrangeBot)
			Components.AddStroke(d, 1.8)
		end
		local core = Instance.new("Frame")
		core.Size = UDim2.fromScale(0.36, 0.36)
		core.Position = UDim2.fromScale(0.5, 0.5)
		core.AnchorPoint = Vector2.new(0.5, 0.5)
		core.BackgroundColor3 = Color3.fromRGB(255, 248, 178)
		core.BorderSizePixel = 0
		core.ZIndex = 3
		core.Parent = holder
		Components.AddCorner(core, UDim.new(1, 0))

	elseif kind == "Shield" then
		local body = Instance.new("Frame")
		body.Size = UDim2.fromScale(0.76, 0.84)
		body.Position = UDim2.fromScale(0.5, 0.5)
		body.AnchorPoint = Vector2.new(0.5, 0.5)
		body.BackgroundColor3 = Color3.new(1, 1, 1)
		body.BorderSizePixel = 0
		body.Parent = holder
		Components.AddCorner(body, UDim.new(0.32, 0))
		Components.AddGradient(body, Color3.fromRGB(122, 224, 148), Color3.fromRGB(48, 174, 86))
		Components.AddStroke(body, 2.2)

		local crossH = Instance.new("Frame")
		crossH.Size = UDim2.fromScale(0.52, 0.16)
		crossH.Position = UDim2.fromScale(0.5, 0.48)
		crossH.AnchorPoint = Vector2.new(0.5, 0.5)
		crossH.BackgroundColor3 = Color3.new(1, 1, 1)
		crossH.BorderSizePixel = 0
		crossH.Parent = body
		Components.AddCorner(crossH, UDim.new(0.5, 0))

		local crossV = Instance.new("Frame")
		crossV.Size = UDim2.fromScale(0.16, 0.54)
		crossV.Position = UDim2.fromScale(0.5, 0.48)
		crossV.AnchorPoint = Vector2.new(0.5, 0.5)
		crossV.BackgroundColor3 = Color3.new(1, 1, 1)
		crossV.BorderSizePixel = 0
		crossV.Parent = body
		Components.AddCorner(crossV, UDim.new(0.5, 0))

	elseif kind == "Speed" then
		for i, xPos in ipairs({ 0.36, 0.66 }) do
			local bar = Instance.new("Frame")
			bar.Name = "Chevron_" .. tostring(i)
			bar.Size = UDim2.fromScale(0.24, 0.64)
			bar.Position = UDim2.fromScale(xPos, 0.5)
			bar.AnchorPoint = Vector2.new(0.5, 0.5)
			bar.Rotation = 16
			bar.BackgroundColor3 = Color3.new(1, 1, 1)
			bar.BorderSizePixel = 0
			bar.Parent = holder
			Components.AddCorner(bar, UDim.new(0.35, 0))
			Components.AddStroke(bar, 1.8)
		end

	elseif kind == "Camera" then
		local topTab = Instance.new("Frame")
		topTab.Size = UDim2.fromScale(0.34, 0.18)
		topTab.Position = UDim2.fromScale(0.38, 0.22)
		topTab.AnchorPoint = Vector2.new(0.5, 0.5)
		topTab.BackgroundColor3 = Color3.new(1, 1, 1)
		topTab.BorderSizePixel = 0
		topTab.Parent = holder
		Components.AddCorner(topTab, UDim.new(0.35, 0))
		Components.AddStroke(topTab, 1.8)

		local body = Instance.new("Frame")
		body.Size = UDim2.fromScale(0.84, 0.56)
		body.Position = UDim2.fromScale(0.5, 0.56)
		body.AnchorPoint = Vector2.new(0.5, 0.5)
		body.BackgroundColor3 = Color3.new(1, 1, 1)
		body.BorderSizePixel = 0
		body.ZIndex = 2
		body.Parent = holder
		Components.AddCorner(body, UDim.new(0.25, 0))
		Components.AddStroke(body, 2.0)

		local lens = Instance.new("Frame")
		lens.Size = UDim2.fromScale(0.42, 0.62)
		lens.Position = UDim2.fromScale(0.5, 0.5)
		lens.AnchorPoint = Vector2.new(0.5, 0.5)
		lens.BackgroundColor3 = Color3.fromRGB(68, 152, 242)
		lens.BorderSizePixel = 0
		lens.ZIndex = 3
		lens.Parent = body
		local lensAR = Instance.new("UIAspectRatioConstraint")
		lensAR.AspectRatio = 1
		lensAR.Parent = lens
		Components.AddCorner(lens, UDim.new(1, 0))
		Components.AddStroke(lens, 1.8)

	elseif kind == "Team" then
		-- Tour stylisee (creneaux + corps)
		local base = Instance.new("Frame")
		base.Size = UDim2.fromScale(0.56, 0.58)
		base.Position = UDim2.fromScale(0.5, 0.62)
		base.AnchorPoint = Vector2.new(0.5, 0.5)
		base.BackgroundColor3 = Color3.new(1, 1, 1)
		base.BorderSizePixel = 0
		base.Parent = holder
		Components.AddCorner(base, UDim.new(0.18, 0))
		Components.AddStroke(base, 1.8)

		for _, xPos in ipairs({ 0.28, 0.50, 0.72 }) do
			local merlon = Instance.new("Frame")
			merlon.Size = UDim2.fromScale(0.18, 0.24)
			merlon.Position = UDim2.fromScale(xPos, 0.24)
			merlon.AnchorPoint = Vector2.new(0.5, 0.5)
			merlon.BackgroundColor3 = Color3.new(1, 1, 1)
			merlon.BorderSizePixel = 0
			merlon.Parent = holder
			Components.AddCorner(merlon, UDim.new(0.25, 0))
			Components.AddStroke(merlon, 1.6)
		end

	elseif kind == "Lab" then
		-- Fiole d'alchimie / Labo
		local neck = Instance.new("Frame")
		neck.Size = UDim2.fromScale(0.28, 0.34)
		neck.Position = UDim2.fromScale(0.5, 0.26)
		neck.AnchorPoint = Vector2.new(0.5, 0.5)
		neck.BackgroundColor3 = Color3.new(1, 1, 1)
		neck.BorderSizePixel = 0
		neck.Parent = holder
		Components.AddCorner(neck, UDim.new(0.25, 0))
		Components.AddStroke(neck, 1.8)

		local bulb = Instance.new("Frame")
		bulb.Size = UDim2.fromScale(0.68, 0.58)
		bulb.Position = UDim2.fromScale(0.5, 0.64)
		bulb.AnchorPoint = Vector2.new(0.5, 0.5)
		bulb.BackgroundColor3 = Color3.fromRGB(142, 238, 178)
		bulb.BorderSizePixel = 0
		bulb.ZIndex = 2
		bulb.Parent = holder
		Components.AddCorner(bulb, UDim.new(0.45, 0))
		Components.AddStroke(bulb, 2.0)

	elseif kind == "Quest" then
		-- Parchemin / liste de quetes
		local page = Instance.new("Frame")
		page.Size = UDim2.fromScale(0.72, 0.84)
		page.Position = UDim2.fromScale(0.5, 0.5)
		page.AnchorPoint = Vector2.new(0.5, 0.5)
		page.BackgroundColor3 = Color3.new(1, 1, 1)
		page.BorderSizePixel = 0
		page.Parent = holder
		Components.AddCorner(page, UDim.new(0.22, 0))
		Components.AddStroke(page, 2.0)

		for _, yPos in ipairs({ 0.30, 0.52, 0.74 }) do
			local line = Instance.new("Frame")
			line.Size = UDim2.fromScale(0.62, 0.10)
			line.Position = UDim2.fromScale(0.5, yPos)
			line.AnchorPoint = Vector2.new(0.5, 0.5)
			line.BackgroundColor3 = Color3.fromRGB(238, 142, 42)
			line.BorderSizePixel = 0
			line.Parent = page
			Components.AddCorner(line, UDim.new(0.5, 0))
		end

	elseif kind == "Trophy" then
		-- Coupe de classement
		local cup = Instance.new("Frame")
		cup.Size = UDim2.fromScale(0.64, 0.52)
		cup.Position = UDim2.fromScale(0.5, 0.36)
		cup.AnchorPoint = Vector2.new(0.5, 0.5)
		cup.BackgroundColor3 = Color3.fromRGB(255, 224, 86)
		cup.BorderSizePixel = 0
		cup.Parent = holder
		Components.AddCorner(cup, UDim.new(0.35, 0))
		Components.AddStroke(cup, 2.0)

		local stem = Instance.new("Frame")
		stem.Size = UDim2.fromScale(0.20, 0.24)
		stem.Position = UDim2.fromScale(0.5, 0.68)
		stem.AnchorPoint = Vector2.new(0.5, 0.5)
		stem.BackgroundColor3 = Color3.fromRGB(238, 168, 28)
		stem.BorderSizePixel = 0
		stem.Parent = holder
		Components.AddStroke(stem, 1.6)

		local foot = Instance.new("Frame")
		foot.Size = UDim2.fromScale(0.56, 0.16)
		foot.Position = UDim2.fromScale(0.5, 0.84)
		foot.AnchorPoint = Vector2.new(0.5, 0.5)
		foot.BackgroundColor3 = Color3.fromRGB(238, 168, 28)
		foot.BorderSizePixel = 0
		foot.Parent = holder
		Components.AddCorner(foot, UDim.new(0.4, 0))
		Components.AddStroke(foot, 1.8)
	end

	return holder
end

function Components.SetActionButtonText(btn: TextButton, newText: string)
	local lbl = btn:FindFirstChild("ButtonLabel")
	if lbl and lbl:IsA("TextLabel") then
		lbl.Text = newText
	else
		btn.Text = newText
	end
end

function Components.CreateActionButton(
	parent: Instance,
	text: string,
	style: "Buy" | "Disabled" | "Max" | "Blue" | "Danger" | "Purple",
	size: UDim2,
	pos: UDim2,
	anchor: Vector2,
	onClick: (() -> ())?
): (TextButton, UIGradient)
	local topCol = Components.COLORS.GreenTop
	local botCol = Components.COLORS.GreenBot
	if style == "Disabled" then
		topCol = Components.COLORS.GreyTop
		botCol = Components.COLORS.GreyBot
	elseif style == "Blue" then
		topCol = Components.COLORS.BlueTop
		botCol = Components.COLORS.BlueBot
	elseif style == "Max" then
		topCol = Components.COLORS.GoldTop
		botCol = Components.COLORS.GoldBot
	elseif style == "Danger" then
		topCol = Components.COLORS.RedTop
		botCol = Components.COLORS.RedBot
	elseif style == "Purple" then
		topCol = Components.COLORS.PurpleTop
		botCol = Components.COLORS.PurpleBot
	end

	local btn = Instance.new("TextButton")
	btn.Size = size
	btn.Position = pos
	btn.AnchorPoint = anchor
	btn.BackgroundColor3 = Color3.new(1, 1, 1)
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.BorderSizePixel = 0
	btn.Parent = parent

	Components.AddCorner(btn, UDim.new(0.24, 0))
	local grad = Components.AddGradient(btn, topCol, botCol)
	Components.AddStroke(btn, 2.6)

	local lbl = Instance.new("TextLabel")
	lbl.Name = "ButtonLabel"
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.Text = text
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.TextScaled = true
	lbl.ZIndex = 2
	lbl.Parent = btn
	Components.AddTextStroke(lbl, 1.8)

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.08, 0)
	pad.PaddingRight = UDim.new(0.08, 0)
	pad.PaddingTop = UDim.new(0.10, 0)
	pad.PaddingBottom = UDim.new(0.10, 0)
	pad.Parent = lbl

	if onClick then
		btn.MouseButton1Click:Connect(onClick)
	end

	return btn, grad
end

-- Bouton carre arrondi pour les 4 menus du HUD avec point rouge de notification
export type MenuButtonRef = {
	Button: TextButton,
	SetBadge: (visible: boolean) -> (),
}

function Components.CreateMenuButton(
	parent: Instance,
	name: string,
	label: string,
	iconKind: string,
	topCol: Color3,
	botCol: Color3,
	layoutOrder: number,
	onClick: () -> ()
): MenuButtonRef
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.LayoutOrder = layoutOrder
	btn.Size = UDim2.fromScale(1, 1)
	btn.BackgroundColor3 = Color3.new(1, 1, 1)
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.BorderSizePixel = 0
	btn.Parent = parent

	Components.AddCorner(btn, UDim.new(0.24, 0))
	Components.AddGradient(btn, topCol, botCol)
	Components.AddStroke(btn, 3)

	local shine = Instance.new("Frame")
	shine.Size = UDim2.fromScale(0.84, 0.22)
	shine.Position = UDim2.fromScale(0.5, 0.06)
	shine.AnchorPoint = Vector2.new(0.5, 0)
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.BackgroundTransparency = 0.72
	shine.BorderSizePixel = 0
	shine.Parent = btn
	Components.AddCorner(shine, UDim.new(0.5, 0))

	Components.CreateIcon(btn, iconKind, UDim2.fromScale(0.50, 0.50), UDim2.fromScale(0.5, 0.37)).ZIndex = 2

	local lbl = Components.MakeOutlinedLabel(btn, label, UDim2.fromScale(0.92, 0.26), UDim2.fromScale(0.04, 0.69))
	lbl.ZIndex = 3

	-- Point rouge de notification (quetes/serie a reclamer)
	local dot = Instance.new("Frame")
	dot.Name = "RedDot"
	dot.Size = UDim2.fromScale(0.26, 0.26)
	dot.Position = UDim2.fromScale(0.92, 0.08)
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.BackgroundColor3 = Color3.fromRGB(248, 52, 62)
	dot.BorderSizePixel = 0
	dot.Visible = false
	dot.ZIndex = 6
	dot.Parent = btn
	Components.AddCorner(dot, UDim.new(1, 0))
	Components.AddStroke(dot, 2, Color3.new(1, 1, 1))
	local dotAR = Instance.new("UIAspectRatioConstraint")
	dotAR.AspectRatio = 1
	dotAR.Parent = dot

	btn.MouseButton1Click:Connect(onClick)

	return {
		Button = btn,
		SetBadge = function(visible: boolean)
			dot.Visible = visible
		end,
	}
end

-- Fenetre modale centree, gros bouton X rouge, ouverture animee (Back 0.25s), responsive 1563x858 & 844x390
export type ModalRef = {
	Backdrop: Frame,
	Window: Frame,
	Body: Frame,
	TitleLabel: TextLabel,
	HeaderGrad: UIGradient,
	SetOpen: (open: boolean) -> (),
	IsOpen: () -> boolean,
}

function Components.CreateModalWindow(
	screenGui: ScreenGui,
	name: string,
	title: string,
	topCol: Color3,
	botCol: Color3,
	aspectRatio: number,
	onClose: (() -> ())?
): ModalRef
	local backdrop = Instance.new("Frame")
	backdrop.Name = name .. "_Backdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.Position = UDim2.fromScale(0, 0)
	backdrop.BackgroundColor3 = Color3.fromRGB(20, 26, 40)
	backdrop.BackgroundTransparency = 0.45
	backdrop.Active = true
	backdrop.Visible = false
	backdrop.ZIndex = 24
	backdrop.Parent = screenGui

	local win = Instance.new("Frame")
	win.Name = name .. "_Window"
	win.Size = UDim2.fromScale(0.76, 0.80)
	win.Position = UDim2.fromScale(0.5, 0.5)
	win.AnchorPoint = Vector2.new(0.5, 0.5)
	win.BackgroundColor3 = Components.COLORS.PanelBg
	win.BorderSizePixel = 0
	win.ZIndex = 25
	win.Parent = backdrop
	Components.AddCorner(win, UDim.new(0, 22))
	Components.AddStroke(win, 3.5)

	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = aspectRatio
	ar.AspectType = Enum.AspectType.FitWithinMaxSize
	ar.Parent = win

	local sc = Instance.new("UISizeConstraint")
	sc.MinSize = Vector2.new(340, 240)
	sc.MaxSize = Vector2.new(820, 560)
	sc.Parent = win

	local uiScale = Instance.new("UIScale")
	uiScale.Scale = 1
	uiScale.Parent = win

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.fromScale(1, 0.145)
	header.BackgroundColor3 = Color3.new(1, 1, 1)
	header.BorderSizePixel = 0
	header.ZIndex = 26
	header.Parent = win
	Components.AddCorner(header, UDim.new(0, 20))
	local hGrad = Components.AddGradient(header, topCol, botCol)
	Components.AddStroke(header, 3)

	local titleLbl = Components.MakeOutlinedLabel(
		header,
		title,
		UDim2.fromScale(0.82, 0.72),
		UDim2.fromScale(0.04, 0.14),
		Enum.TextXAlignment.Left
	)
	titleLbl.ZIndex = 27

	if onClose then
		local closeBtn = Components.CreateActionButton(
			header,
			"X",
			"Danger",
			UDim2.fromScale(0.10, 0.76),
			UDim2.fromScale(0.98, 0.5),
			Vector2.new(1, 0.5),
			onClose
		)
		closeBtn.Name = "CloseBtn"
		closeBtn.ZIndex = 28
		local closeAR = Instance.new("UIAspectRatioConstraint")
		closeAR.AspectRatio = 1
		closeAR.Parent = closeBtn
	end

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.Size = UDim2.fromScale(0.95, 0.815)
	body.Position = UDim2.fromScale(0.025, 0.165)
	body.BackgroundTransparency = 1
	body.ClipsDescendants = true
	body.ZIndex = 26
	body.Parent = win

	local isOpen = false
	local function setOpen(open: boolean)
		if open == isOpen and backdrop.Visible == open then
			return
		end
		isOpen = open
		backdrop.Visible = open
		if open then
			uiScale.Scale = 0.78
			TweenService:Create(
				uiScale,
				TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Scale = 1 }
			):Play()
		end
	end

	return {
		Backdrop = backdrop,
		Window = win,
		Body = body,
		TitleLabel = titleLbl,
		HeaderGrad = hGrad,
		SetOpen = setOpen,
		IsOpen = function()
			return isOpen
		end,
	}
end

-- Carte carree de tour pour la barre du bas : Nom en haut, Modele 3D au milieu, Prix vert/gris en bas
export type TowerCardRef = {
	Button: TextButton,
	SetAffordable: (affordable: boolean, isFree: boolean?) -> (),
	SetSelected: (selected: boolean) -> (),
}

-- Apercu 3D d'un modele dans un cadre (cartes de tours, equipe, compagnons)
function Components.CreateModelPreview(parent: Instance, model: Model): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.fromScale(1, 1)
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(190, 196, 210)
	vp.LightColor = Color3.fromRGB(255, 252, 244)
	vp.LightDirection = Vector3.new(-1, -1.2, -1)
	vp.Parent = parent

	local worldModel = Instance.new("WorldModel")
	worldModel.Parent = vp
	model:PivotTo(CFrame.Angles(0, math.rad(200), 0))
	model.Parent = worldModel

	local bboxCF, bboxSize = model:GetBoundingBox()
	local maxDim = math.max(bboxSize.X, bboxSize.Y, bboxSize.Z, 1)
	local cam = Instance.new("Camera")
	cam.FieldOfView = 34
	cam.CFrame = CFrame.lookAt(
		bboxCF.Position + Vector3.new(maxDim * 0.88, maxDim * 0.52, maxDim * 1.32),
		bboxCF.Position + Vector3.new(0, 0.1, 0)
	)
	cam.Parent = vp
	vp.CurrentCamera = cam
	return vp
end

function Components.CreateTowerCard(
	parent: Instance,
	index: number,
	towerDef: any,
	onClick: () -> ()
): TowerCardRef
	local btn = Instance.new("TextButton")
	btn.Name = string.format("TowerCard_%d_%s", index, towerDef.Id)
	btn.LayoutOrder = index
	btn.Size = UDim2.fromScale(0.185, 1)
	btn.BackgroundColor3 = Color3.new(1, 1, 1)
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.BorderSizePixel = 0
	btn.Parent = parent

	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 1
	ar.DominantAxis = Enum.DominantAxis.Height
	ar.Parent = btn

	Components.AddCorner(btn, UDim.new(0.18, 0))
	Components.AddGradient(btn, towerDef.CardTopColor, towerDef.CardBotColor)
	local cardStroke = Components.AddStroke(btn, 3)

	local shine = Instance.new("Frame")
	shine.Size = UDim2.fromScale(0.86, 0.22)
	shine.Position = UDim2.fromScale(0.5, 0.04)
	shine.AnchorPoint = Vector2.new(0.5, 0)
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.BackgroundTransparency = 0.74
	shine.BorderSizePixel = 0
	shine.Parent = btn
	Components.AddCorner(shine, UDim.new(0.5, 0))

	local keyBadge = Instance.new("Frame")
	keyBadge.Size = UDim2.fromScale(0.21, 0.21)
	keyBadge.Position = UDim2.fromScale(0.05, 0.05)
	keyBadge.BackgroundColor3 = Color3.fromRGB(36, 44, 62)
	keyBadge.BorderSizePixel = 0
	keyBadge.ZIndex = 4
	keyBadge.Parent = btn
	Components.AddCorner(keyBadge, UDim.new(0.35, 0))
	Components.MakeOutlinedLabel(keyBadge, tostring(index), UDim2.fromScale(0.9, 0.9), UDim2.fromScale(0.05, 0.05)).ZIndex = 5

	local nameLbl = Components.MakeOutlinedLabel(
		btn,
		towerDef.ShortNameFR,
		UDim2.fromScale(0.68, 0.21),
		UDim2.fromScale(0.28, 0.05),
		Enum.TextXAlignment.Left
	)
	nameLbl.ZIndex = 4

	local vp = Components.CreateModelPreview(btn, AssetLoader.CreateTowerModel(towerDef.AttackKind, 1, towerDef.ModelName))
	vp.Name = "TowerPreview"
	vp.Size = UDim2.fromScale(0.86, 0.46)
	vp.Position = UDim2.fromScale(0.5, 0.26)
	vp.AnchorPoint = Vector2.new(0.5, 0)
	vp.ZIndex = 2

	local pricePill = Instance.new("Frame")
	pricePill.Name = "PricePill"
	pricePill.Size = UDim2.fromScale(0.88, 0.22)
	pricePill.Position = UDim2.fromScale(0.5, 0.95)
	pricePill.AnchorPoint = Vector2.new(0.5, 1)
	pricePill.BackgroundColor3 = Color3.new(1, 1, 1)
	pricePill.BorderSizePixel = 0
	pricePill.ZIndex = 4
	pricePill.Parent = btn
	Components.AddCorner(pricePill, UDim.new(0.38, 0))
	local priceGrad = Components.AddGradient(pricePill, Components.COLORS.GreenTop, Components.COLORS.GreenBot)
	Components.AddStroke(pricePill, 2)

	Components.CreateIcon(pricePill, "Coin", UDim2.fromScale(0.76, 0.76), UDim2.fromScale(0.20, 0.5)).ZIndex = 5
	local priceLbl = Components.MakeOutlinedLabel(
		pricePill,
		tostring(towerDef.PlaceCost),
		UDim2.fromScale(0.62, 0.86),
		UDim2.fromScale(0.34, 0.07),
		Enum.TextXAlignment.Left
	)
	priceLbl.ZIndex = 5

	btn.MouseButton1Down:Connect(function()
		TweenService:Create(btn, TweenInfo.new(0.07), { Size = UDim2.fromScale(0.17, 0.92) }):Play()
	end)
	btn.MouseButton1Up:Connect(function()
		TweenService:Create(btn, TweenInfo.new(0.10, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromScale(0.185, 1) }):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(btn, TweenInfo.new(0.10), { Size = UDim2.fromScale(0.185, 1) }):Play()
	end)
	btn.MouseButton1Click:Connect(onClick)

	return {
		Button = btn,
		SetAffordable = function(affordable: boolean, isFree: boolean?)
			if isFree then
				priceLbl.Text = "GRATUIT"
				Components.SetGradientColors(priceGrad, Components.COLORS.GoldTop, Components.COLORS.GoldBot)
				btn.BackgroundTransparency = 0
			elseif affordable then
				priceLbl.Text = tostring(towerDef.PlaceCost)
				Components.SetGradientColors(priceGrad, Components.COLORS.GreenTop, Components.COLORS.GreenBot)
				btn.BackgroundTransparency = 0
			else
				priceLbl.Text = tostring(towerDef.PlaceCost)
				Components.SetGradientColors(priceGrad, Components.COLORS.GreyTop, Components.COLORS.GreyBot)
				btn.BackgroundTransparency = 0.08
			end
		end,
		SetSelected = function(selected: boolean)
			if selected then
				cardStroke.Color = Color3.fromRGB(255, 224, 72)
				cardStroke.Thickness = 4.2
			else
				cardStroke.Color = Components.COLORS.Outline
				cardStroke.Thickness = 3
			end
		end,
	}
end

return Components
