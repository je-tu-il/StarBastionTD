--!strict
-- StarterPlayerScripts/CameraController.luau
-- Caméra stratégique en plongée (~55 degrés, chemin entier visible) pendant la partie,
-- zoom à la molette, touche C et bouton HUD pour basculer vers la vue personnage.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer

local CameraController = {}

local PITCH_RAD = math.rad(55)
local FOCUS_POINT = Vector3.new(2, 0, -2)
local DEFAULT_DISTANCE = 112
local MIN_DISTANCE = 55
local MAX_DISTANCE = 155
local ZOOM_STEP = 12
local RENDER_STEP_NAME = "StarBastionStrategicCamera"

local isStrategic = true
local currentDistance = DEFAULT_DISTANCE
local targetDistance = DEFAULT_DISTANCE
local onModeChangedCallback: ((boolean) -> ())? = nil
local initialized = false

local function computeStrategicCFrame(dist: number): CFrame
	local offsetY = dist * math.sin(PITCH_RAD)
	local offsetZ = dist * math.cos(PITCH_RAD)
	local camPos = FOCUS_POINT + Vector3.new(0, offsetY, offsetZ)
	return CFrame.lookAt(camPos, FOCUS_POINT)
end

local function applyCharacterCamera()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	cam.CameraType = Enum.CameraType.Custom
	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if hum then
		cam.CameraSubject = hum
	end
end

local function applyStrategicCamera()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = computeStrategicCFrame(currentDistance)
end

function CameraController.IsStrategic(): boolean
	return isStrategic
end

function CameraController.SetModeChangedHandler(handler: ((boolean) -> ())?)
	onModeChangedCallback = handler
	if handler then
		handler(isStrategic)
	end
end

function CameraController.SetStrategic(enabled: boolean)
	isStrategic = enabled
	if isStrategic then
		applyStrategicCamera()
	else
		applyCharacterCamera()
	end
	if onModeChangedCallback then
		onModeChangedCallback(isStrategic)
	end
end

function CameraController.ToggleMode()
	CameraController.SetStrategic(not isStrategic)
end

function CameraController.Init()
	if initialized then
		return
	end
	initialized = true

	RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Camera.Value + 1, function(dt: number)
		if not isStrategic then
			return
		end
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		if cam.CameraType ~= Enum.CameraType.Scriptable then
			cam.CameraType = Enum.CameraType.Scriptable
		end
		local alpha = math.clamp(dt * 12, 0, 1)
		currentDistance += (targetDistance - currentDistance) * alpha
		cam.CFrame = computeStrategicCFrame(currentDistance)
	end)

	UserInputService.InputChanged:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed or not isStrategic then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			targetDistance = math.clamp(targetDistance - input.Position.Z * ZOOM_STEP, MIN_DISTANCE, MAX_DISTANCE)
		end
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		if input.KeyCode == Enum.KeyCode.C then
			CameraController.ToggleMode()
		end
	end)

	localPlayer.CharacterAdded:Connect(function()
		task.defer(function()
			task.wait(0.15)
			if isStrategic then
				applyStrategicCamera()
			else
				applyCharacterCamera()
			end
		end)
	end)

	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		if isStrategic then
			applyStrategicCamera()
		else
			applyCharacterCamera()
		end
	end)

	applyStrategicCamera()
end

return CameraController
