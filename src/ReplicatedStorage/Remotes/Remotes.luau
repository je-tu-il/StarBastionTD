--!strict
-- ReplicatedStorage/Remotes/Remotes.luau
-- Définition centralisée des RemoteEvents & RemoteFunctions de StarBastionTD

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

export type RemoteSet = {
	Folder: Folder,
	StateSync: RemoteEvent,
	MatchSync: RemoteEvent,
	EffectBroadcast: RemoteEvent,
	ActionRequest: RemoteFunction,
}

local Remotes = {}
local cached: RemoteSet? = nil

local function ensureEvent(parent: Folder, name: string): RemoteEvent
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("RemoteEvent") then
		return existing
	end
	local ev = Instance.new("RemoteEvent")
	ev.Name = name
	ev.Parent = parent
	return ev
end

local function ensureFunction(parent: Folder, name: string): RemoteFunction
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("RemoteFunction") then
		return existing
	end
	local fn = Instance.new("RemoteFunction")
	fn.Name = name
	fn.Parent = parent
	return fn
end

function Remotes.Get(): RemoteSet
	if cached then
		return cached
	end

	if RunService:IsServer() then
		local folder = ReplicatedStorage:FindFirstChild("RemoteEvents")
		if not folder or not folder:IsA("Folder") then
			folder = Instance.new("Folder")
			folder.Name = "RemoteEvents"
			folder.Parent = ReplicatedStorage
		end

		local set: RemoteSet = {
			Folder = folder :: Folder,
			StateSync = ensureEvent(folder :: Folder, "StateSync"),
			MatchSync = ensureEvent(folder :: Folder, "MatchSync"),
			EffectBroadcast = ensureEvent(folder :: Folder, "EffectBroadcast"),
			ActionRequest = ensureFunction(folder :: Folder, "ActionRequest"),
		}
		cached = set
		return set
	else
		local folder = ReplicatedStorage:WaitForChild("RemoteEvents") :: Folder
		local set: RemoteSet = {
			Folder = folder,
			StateSync = folder:WaitForChild("StateSync") :: RemoteEvent,
			MatchSync = folder:WaitForChild("MatchSync") :: RemoteEvent,
			EffectBroadcast = folder:WaitForChild("EffectBroadcast") :: RemoteEvent,
			ActionRequest = folder:WaitForChild("ActionRequest") :: RemoteFunction,
		}
		cached = set
		return set
	end
end

return Remotes
