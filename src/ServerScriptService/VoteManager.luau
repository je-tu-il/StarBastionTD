--!strict
-- ServerScriptService/VoteManager.luau
-- Vote a la majorite quand il y a 2 joueurs ou plus (vitesse, recommencer, difficulte/defi, infini).
-- En solo (1 joueur), execute directement sans friction.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Remotes.Remotes)

export type ActiveVote = {
	Id: number,
	Kind: string,
	LabelFR: string,
	InitiatorName: string,
	Payload: any,
	Votes: { [number]: boolean },
	ExpiresAt: number,
	OnPass: () -> (),
}

local VoteManager = {}

local VOTE_DURATION = 12
local activeVote: ActiveVote? = nil
local voteSerial = 1
local onStateChanged: (() -> ())? = nil

function VoteManager.SetOnChanged(cb: () -> ())
	onStateChanged = cb
end

local function countVotes(v: ActiveVote): (number, number, number)
	local total = math.max(1, #Players:GetPlayers())
	local yes = 0
	local no = 0
	for _, p in ipairs(Players:GetPlayers()) do
		local choice = v.Votes[p.UserId]
		if choice == true then
			yes += 1
		elseif choice == false then
			no += 1
		end
	end
	return yes, no, total
end

function VoteManager.GetState(): { [string]: any }?
	local v = activeVote
	if not v then
		return nil
	end
	local yes, no, total = countVotes(v)
	local voters: { [string]: boolean } = {}
	for uid, val in pairs(v.Votes) do
		voters[tostring(uid)] = val
	end
	return {
		Id = v.Id,
		Kind = v.Kind,
		LabelFR = v.LabelFR,
		InitiatorName = v.InitiatorName,
		Yes = yes,
		No = no,
		Total = total,
		Needed = math.floor(total / 2) + 1,
		TimeLeft = math.max(0, math.ceil(v.ExpiresAt - os.clock())),
		Voters = voters,
	}
end

local function notifyChanged()
	if onStateChanged then
		onStateChanged()
	end
end

local function finishVote(passed: boolean)
	local v = activeVote
	if not v then
		return
	end
	activeVote = nil
	notifyChanged()
	Remotes.Get().EffectBroadcast:FireAllClients("VoteResolved", {
		LabelFR = v.LabelFR,
		Passed = passed,
	})
	if passed then
		v.OnPass()
	end
end

local function evaluateVote()
	local v = activeVote
	if not v then
		return
	end
	local yes, no, total = countVotes(v)
	local needed = math.floor(total / 2) + 1
	if yes >= needed then
		finishVote(true)
	elseif no >= (total - needed + 1) then
		finishVote(false)
	else
		notifyChanged()
	end
end

-- Propose une action : execution immediate si 1 joueur, sinon vote a la majorite
function VoteManager.RequestOrExecute(
	player: Player,
	kind: string,
	labelFR: string,
	payload: any,
	onPass: () -> ()
): (boolean, string)
	if #Players:GetPlayers() <= 1 then
		onPass()
		return true, "Executed"
	end

	if activeVote then
		if activeVote.Kind == kind then
			return VoteManager.CastVote(player, true)
		end
		return false, "VoteInProgress"
	end

	voteSerial += 1
	local currentId = voteSerial
	activeVote = {
		Id = currentId,
		Kind = kind,
		LabelFR = labelFR,
		InitiatorName = if player.DisplayName ~= "" then player.DisplayName else player.Name,
		Payload = payload,
		Votes = { [player.UserId] = true },
		ExpiresAt = os.clock() + VOTE_DURATION,
		OnPass = onPass,
	}
	notifyChanged()

	task.delay(VOTE_DURATION, function()
		if activeVote and activeVote.Id == currentId then
			local yes, _, total = countVotes(activeVote)
			finishVote(yes >= (math.floor(total / 2) + 1))
		end
	end)

	return true, "VoteStarted"
end

function VoteManager.CastVote(player: Player, approve: boolean): (boolean, string)
	local v = activeVote
	if not v then
		return false, "NoActiveVote"
	end
	v.Votes[player.UserId] = approve == true
	evaluateVote()
	return true, "VoteRecorded"
end

function VoteManager.OnPlayerLeaving(player: Player)
	local v = activeVote
	if not v then
		return
	end
	v.Votes[player.UserId] = nil
	if #Players:GetPlayers() <= 1 then
		finishVote(true)
	else
		evaluateVote()
	end
end

function VoteManager.Cancel()
	if activeVote then
		activeVote = nil
		notifyChanged()
	end
end

return VoteManager
