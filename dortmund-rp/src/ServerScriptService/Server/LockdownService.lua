--!strict
-- 🔒 LOCKDOWN: an emergency stop for when the game is under attack. Only the accounts in
-- Config.LockdownIds (game owner + samder_nervt) can start or end it, from the Admin
-- app on the phone (a reason and two confirmations). This server or ALL servers
-- (global: kept in a DataStore, so servers that start later are locked too).
--
-- While locked (workspace attributes "Lockdown", "LockdownReason", "LockdownGlobal"):
--   * everyone else sees a full, solid screen with the warning and the reason (the
--     world behind it can't be seen) — also everyone who joins. The 📱 phone stays
--     usable above it (it's our own GUI)
--   * every action in the world is refused (Remotes.Gate; phone actions still work),
--     the chat delivers nothing
--   * characters are frozen, nobody can drive
-- The two lockdown accounts keep their phone (to end it) and see a red bar instead.

local MessagingService = require(script.Parent.Sandbox).MessagingService -- local on the testing server
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local ChatService = require(script.Parent.ChatService)
local DataStoreService = require(script.Parent.Sandbox).DataStoreService -- local on the testing server
local GameLog = require(script.Parent.GameLog)
local Remotes = require(script.Parent.Remotes)

local LockdownService = {}

LockdownService.TOPIC = "Lockdown"
LockdownService.MIN_REASON = 5
LockdownService.MAX_REASON = 200
LockdownService.CONFIRM = "LOCKDOWN" -- the client sends this after the second confirmation

export type State = { on: boolean, reason: string?, by: string?, global: boolean?, t: number? }

local state: State = { on = false }

function LockdownService.MayLock(userId: number): boolean
	return table.find(Config.LockdownIds, userId) ~= nil
end

function LockdownService.IsOn(): boolean
	return state.on
end

-- 📱 the phone keeps working during a lockdown (it's our own GUI, nothing in the world):
-- chats, calls, contacts, bank, news, settings, codes, ... Everything that does something
-- in the world (moving, cars, shops, jobs, outfits) stays blocked. Admin actions go
-- through, so admins can still kick / ban (AdminService checks their rank itself).
LockdownService.PHONE_PREFIXES = {
	"Chat.",
	"Call.",
	"Contacts.",
	"Voice.",
	"Bank.",
	"Settings.",
	"Daily.",
	"Apply.",
	"Code.",
	"Servers.",
	"TestServer.",
	"Imagine.",
	"Admin.",
}
LockdownService.PHONE_NAMES = {
	["News.List"] = true,
	["ID.Get"] = true,
	["ID.List"] = true,
	["Events.Get"] = true,
	["Advent.Get"] = true,
	["Advent.Open"] = true,
	["Phone.SetWallpaper"] = true,
	["Phone.Equip"] = true,
	["DriveXP.Exchange"] = true,
	["Lockdown.Set"] = true, -- checks MayLock itself
}

function LockdownService.PhoneAction(name: string): boolean
	if LockdownService.PHONE_NAMES[name] then
		return true
	end
	for _, prefix in LockdownService.PHONE_PREFIXES do
		if string.sub(name, 1, #prefix) == prefix then
			return true
		end
	end
	return false
end

-- the requests that still work during a lockdown: the phone's; everything for the
-- lockdown accounts
function LockdownService.Allowed(userId: number, name: string): boolean
	return not state.on or LockdownService.MayLock(userId) or LockdownService.PhoneAction(name)
end

local store: DataStore? = nil
pcall(function()
	store = DataStoreService:GetDataStore(Config.DataStoreName .. "_Lockdown")
end)

-- Freezing ----------------------------------------------------------------------------------

local function freeze(player: Player)
	if not state.on or LockdownService.MayLock(player.UserId) then
		return
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hum then
		hum.Sit = false
		if hum:GetAttribute("LockWalk") == nil then -- remember the speeds to give them back
			hum:SetAttribute("LockWalk", hum.WalkSpeed)
			hum:SetAttribute("LockJump", hum.JumpPower)
			hum:SetAttribute("LockJumpH", hum.JumpHeight)
		end
		hum.WalkSpeed = 0
		hum.JumpPower = 0
		hum.JumpHeight = 0
	end
	if root then
		root.Anchored = true
	end
end

local function unfreeze(player: Player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hum and hum:GetAttribute("LockWalk") ~= nil then
		hum.WalkSpeed = tonumber(hum:GetAttribute("LockWalk")) or 16
		hum.JumpPower = tonumber(hum:GetAttribute("LockJump")) or 50
		hum.JumpHeight = tonumber(hum:GetAttribute("LockJumpH")) or 7.2
		hum:SetAttribute("LockWalk", nil)
		hum:SetAttribute("LockJump", nil)
		hum:SetAttribute("LockJumpH", nil)
	end
	if root then
		root.Anchored = false
	end
end

-- Applying ----------------------------------------------------------------------------------

local function apply(new: State)
	local was = state.on
	state = new
	Workspace:SetAttribute("Lockdown", if new.on then true else nil)
	Workspace:SetAttribute("LockdownReason", if new.on then new.reason else nil)
	Workspace:SetAttribute("LockdownBy", if new.on then new.by else nil)
	Workspace:SetAttribute("LockdownGlobal", if new.on and new.global then true else nil)
	for _, p in Players:GetPlayers() do
		if new.on then
			freeze(p)
		elseif was then
			unfreeze(p)
		end
	end
end

-- start / end; `global` = all servers. Returns an error key or nil.
function LockdownService.Set(actor: Player?, on: boolean, reason: string?, global: boolean): string?
	local by = if actor then actor.DisplayName else "System"
	local new: State = { on = on, reason = reason, by = by, global = global, t = os.time() }
	apply(new)
	if global then
		pcall(function()
			(store :: DataStore):SetAsync("global", new)
		end)
		pcall(function()
			MessagingService:PublishAsync(LockdownService.TOPIC, new)
		end)
	end
	if actor then
		GameLog.Add(
			"admin",
			actor,
			("%s lockdown%s%s"):format(
				if on then "STARTED" else "ENDED",
				if global then " (global)" else " (this server)",
				if reason then ": " .. reason else ""
			)
		)
	end
	return nil
end

function LockdownService.Start()
	-- every request is checked first
	Remotes.Gate = function(player: Player, name: string): string?
		if LockdownService.Allowed(player.UserId, name) then
			return nil
		end
		return "lockdown_active"
	end

	-- the chat delivers nothing while locked (the lockdown accounts can still write)
	local function guard(channel: Instance)
		if channel:IsA("TextChannel") then
			channel.ShouldDeliverCallback = function(message: TextChatMessage, _to: TextSource): boolean
				if not state.on then
					return true
				end
				local from = message.TextSource
				return from ~= nil and LockdownService.MayLock(from.UserId)
			end
		end
	end
	task.spawn(function()
		local channels = TextChatService:WaitForChild("TextChannels", 30)
		if channels then
			for _, c in channels:GetChildren() do
				guard(c)
			end
			channels.ChildAdded:Connect(guard)
		end
	end)

	-- frozen also after respawning / joining
	local function watch(p: Player)
		p.CharacterAdded:Connect(function()
			task.wait(0.5)
			freeze(p)
		end)
		freeze(p)
	end
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
	-- seats: nobody gets in while locked
	task.spawn(function()
		while true do
			task.wait(1)
			if state.on then
				for _, p in Players:GetPlayers() do
					local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
					if hum and hum.SeatPart and not LockdownService.MayLock(p.UserId) then
						hum.Sit = false
					end
				end
			end
		end
	end)

	-- a global lockdown that is still on (this server started during it)
	task.spawn(function()
		local ok, saved = pcall(function()
			return (store :: DataStore):GetAsync("global")
		end)
		if ok and typeof(saved) == "table" and saved.on == true then
			apply(saved :: any)
		end
	end)
	-- the other servers
	pcall(function()
		MessagingService:SubscribeAsync(LockdownService.TOPIC, function(packet: any)
			local d = packet and packet.Data
			if typeof(d) == "table" and typeof(d.on) == "boolean" then
				-- ending a global lockdown also ends a lockdown of only this server
				apply(d :: any)
			end
		end)
	end)

	Remotes.Handle("Lockdown.Set", function(player, on: any, reason: any, global: any, confirm: any)
		if not LockdownService.MayLock(player.UserId) then
			return Remotes.Fail("no_permission")
		end
		if typeof(on) ~= "boolean" or typeof(global) ~= "boolean" then
			return Remotes.Fail("bad_request")
		end
		local why: string? = nil
		if on then
			if confirm ~= LockdownService.CONFIRM then
				return Remotes.Fail("lockdown_confirm")
			end
			if
				typeof(reason) ~= "string"
				or #reason < LockdownService.MIN_REASON
				or #reason > LockdownService.MAX_REASON
			then
				return Remotes.Fail("lockdown_reason")
			end
			-- shown to everyone: filtered like every text
			why = ChatService.Filter(reason, player.UserId)
			if not why then
				return Remotes.Fail("filter_failed")
			end
		end
		local err = LockdownService.Set(player, on, why, global)
		if err then
			return Remotes.Fail(err)
		end
		return Remotes.Ok()
	end, { rate = 4, needsData = false })
end

return LockdownService
