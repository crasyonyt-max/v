--!strict
-- 🎟️ Codes (Config.Codes, "test" = testing server first): players type a code in the
-- Settings app ("Codes" tab) and get its reward once. The codes live only here on the
-- server, so nobody can read them out of the game; they are posted on Twitter / X.
--
-- Add a code: { code = "WINTER26", cash = 5000, xp = 500, items = { "kakao" },
--               untilTime = os.time({ year = 2027, month = 1, day = 7, hour = 0 }) }
-- testOnly = true: only works on the testing server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Locale = require(ReplicatedStorage.Shared.Locale)
local DataStoreService = require(script.Parent.Sandbox).DataStoreService -- local only on the testing server
local Economy = require(script.Parent.EconomyService)
local GameLog = require(script.Parent.GameLog)
local Remotes = require(script.Parent.Remotes)
local StoreService = require(script.Parent.StoreService)
local XPService = require(script.Parent.XPService)

local CodeService = {}

export type Code = {
	code: string,
	cash: number?,
	xp: number?,
	items: { string }?,
	house: string?, -- a free house of this type (Shared/Houses)
	testOnly: boolean?,
	untilTime: number?,
}

CodeService.Codes = {
	{ code = "TestCode123", cash = 1000, xp = 100, testOnly = true },
	-- 🎄 Christmas update 2026
	{ code = "HOHOHOO26", house = "weihnachtshaus" }, -- a free house in the HO HO HOOO look
	{ code = "MERRYCHRISTMASV1.2026", cash = 20000 },
	{ code = "CHRISTMAS.MUSIC2026", cash = 50000 },
	{ code = "IMBLINDEDBYSNOW", cash = 25000 },
} :: { Code }

local store: DataStore? = nil
pcall(function()
	store = DataStoreService:GetDataStore(Config.DataStoreName .. "_Codes")
end)
local memory: { [number]: { [string]: number } } = {} -- Studio / tests without DataStores

local function norm(s: string): string
	return string.upper((string.gsub(s, "%s", "")))
end

-- the code that matches what was typed (not case sensitive), if it works here and now
function CodeService.Find(typed: any, testing: boolean?, now: number?): Code?
	if typeof(typed) ~= "string" or #typed == 0 or #typed > 40 then
		return nil
	end
	local want = norm(typed)
	for _, c in CodeService.Codes do
		if norm(c.code) == want then
			if c.testOnly and not testing then
				return nil
			end
			if c.untilTime and (now or os.time()) > c.untilTime then
				return nil
			end
			return c
		end
	end
	return nil
end

-- "new" = redeem it now · "used" = this player already did · "error" = try again
function CodeService.Claim(userId: number, code: string): string
	local key = norm(code)
	if not store then
		local used = memory[userId] or {}
		memory[userId] = used
		if used[key] then
			return "used"
		end
		used[key] = os.time()
		return "new"
	end
	local result = "error"
	local ok = pcall(function()
		(store :: DataStore):UpdateAsync("u_" .. userId, function(old: any)
			local v = if typeof(old) == "table" then old else {}
			if v[key] then
				result = "used"
				return nil
			end
			v[key] = os.time()
			result = "new"
			return v
		end)
	end)
	return if ok then result else "error"
end

function CodeService.Start()
	if not Config.On(Config.Codes) then
		return
	end
	Remotes.Handle("Code.Redeem", function(player, typed: any)
		local c = CodeService.Find(typed, Config.Testing)
		if not c then
			return Remotes.Fail("code_invalid")
		end
		-- a house: only if you don't have one yet (the code is NOT used up then)
		local HouseService = if c.house then require(script.Parent.HouseService) :: any else nil
		if HouseService and not HouseService.GiveFree then
			return Remotes.Fail("error") -- houses are off: keep the code for later
		end
		if HouseService and c.house then
			if Config.On(Config.MultiHouse) then
				-- several houses: only refused when you already own this one
				if HouseService.Owns(player.UserId, c.house) then
					return Remotes.Fail("house_have_type")
				end
			elseif HouseService.Load(player.UserId) then
				return Remotes.Fail("code_house_have")
			end
		end
		local claim = CodeService.Claim(player.UserId, c.code)
		if claim == "used" then
			return Remotes.Fail("code_used")
		elseif claim ~= "new" then
			return Remotes.Fail("error")
		end
		local got = {}
		local reason = "Code " .. c.code
		local cash = c.cash or 0
		for _, id in c.items or {} do
			local it = Items.ById[id]
			if it and StoreService.Give(player, id) then
				table.insert(got, it.name)
			elseif it then
				cash += math.ceil(it.price * 2) -- bag full: cash instead
			end
		end
		local parts = {}
		if cash > 0 then
			Economy.Add(player, cash, reason)
			table.insert(parts, Locale.Euro(cash))
		end
		if (c.xp or 0) > 0 then
			XPService.Add(player, nil, c.xp :: number, reason)
			table.insert(parts, tostring(c.xp) .. " XP")
		end
		for _, name in got do
			table.insert(parts, name)
		end
		if HouseService and c.house then
			local err = HouseService.GiveFree(player, c.house)
			if err then
				warn("[Codes] house for " .. player.Name .. " failed: " .. err)
			else
				table.insert(parts, "🏡 Weihnachtshaus")
			end
		end
		GameLog.Add("money", player, ("code %s: %d € %d XP"):format(c.code, cash, c.xp or 0))
		return Remotes.Ok({ reward = table.concat(parts, " · ") })
	end, { rate = 3 }) -- 3 tries per 10 s: no guessing
end

return CodeService
