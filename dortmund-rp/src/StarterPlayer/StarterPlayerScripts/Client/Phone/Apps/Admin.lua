--!strict
-- Admin app (Server Admins + Game Admins). The server checks every action again.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Certificates = require(ReplicatedStorage.Shared.Certificates)
local Config = require(ReplicatedStorage.Shared.Config)
local DropEvents = require(ReplicatedStorage.Shared.DropEvents)
local Items = require(ReplicatedStorage.Shared.Items)
local Jobs = require(ReplicatedStorage.Shared.Jobs)
local Locale = require(ReplicatedStorage.Shared.Locale)
local Phones = require(ReplicatedStorage.Shared.Phones)
local Vehicles = require(ReplicatedStorage.Shared.Vehicles)
local Freecam = require(script.Parent.Parent.Parent.UI.Freecam)
local IDCard = require(script.Parent.Parent.Parent.UI.IDCard)
local Make = require(script.Parent.Parent.Parent.UI.Make)
local MapPicker = require(script.Parent.Parent.Parent.UI.MapPicker)
local Notify = require(script.Parent.Parent.Parent.UI.Notify)
local Net = require(script.Parent.Parent.Parent.Net)
local Store = require(script.Parent.Parent.Parent.Store)
local Phone = require(script.Parent.Parent.Phone)
local News = require(script.Parent.News) :: any

local New, T = Make.New, Make.Theme

local OWNER = 6
local GAME_ADMIN = 3
local SERVER_OWNER = 2

local Admin = {}

local function act(action: string, args: { [string]: any }?): { [string]: any }
	local r = Net.Request("Admin.Do", action, args or {})
	if r.ok then
		Notify.Show(Store.T("done"))
	else
		Notify.Error(r.err)
	end
	return r
end

-- Spectate support (camera only, client side)
local spectating = false
function Admin.Spectate(userId: number?)
	local camera = Workspace.CurrentCamera
	local target = userId and Players:GetPlayerByUserId(userId)
	local hum = target and target.Character and target.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		camera.CameraSubject = hum
		spectating = true
	else
		local mine = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
		if mine then
			camera.CameraSubject = mine
		end
		spectating = false
	end
end

local function section(root: Instance, order: number, title: string): Frame
	local card = Make.Card({ LayoutOrder = order, Parent = root })
	Make.Label(title, 14, T.text, T.bold, { Parent = card })
	return card
end

local function half(text: string, color: Color3, fn: () -> ()): TextButton
	return Make.Button(text, color, fn, { Size = UDim2.new(0.5, -3, 1, 0) })
end

-- Tabs -------------------------------------------------------------------------
local idTab: (ScrollingFrame) -> ()
local function playerDetail(root: ScrollingFrame, info: { [string]: any }, back: () -> ())
	Make.Clear(root)
	local isGA = Store.Rank() >= GAME_ADMIN
	Make.Button("‹ " .. Store.T("admin_players"), T.panel, back, { LayoutOrder = 0, Parent = root })
	local head = section(root, 1, string.format("%s (@%s)", info.display, info.name))
	Make.Label(
		string.format(
			"ID %d · %s%s",
			info.userId,
			Jobs.Name(info.job, Store.Lang()),
			if info.bank then " · " .. Locale.Euro(info.bank) else ""
		),
		12,
		T.sub,
		T.font,
		{ Parent = head }
	)

	local id = info.userId
	local moves = section(root, 2, "🧭")
	Make.Row({
		half("TP →", T.accent, function()
			act("tp_to", { userId = id })
		end),
		half("← Bring", T.accent, function()
			act("bring", { userId = id })
		end),
	}).Parent =
		moves
	Make.Row({
		half("👁 Spectate", T.panel, function()
			local r = act("spectate", { userId = id })
			if r.ok then
				Admin.Spectate(id)
			end
		end),
		half("👁 Stop", T.panel, function()
			Admin.Spectate(nil)
		end),
	}).Parent =
		moves
	if isGA then
		Make.Row({
			half("🚔 " .. Store.T("detain"), T.bad, function()
				act("detain", { userId = id })
			end),
			half("✅ " .. Store.T("release"), T.good, function()
				act("release", { userId = id })
			end),
		}).Parent =
			moves
	end
	Make.Row({
		half("🧊 Freeze", T.panel, function()
			act("freeze", { userId = id })
		end),
		half("🛡 God", T.panel, function()
			act("god", { userId = id })
		end),
	}).Parent =
		moves
	if Store.Rank() >= SERVER_OWNER then
		Make.Button(if info.appointed then "Server-Admin entfernen" else "Zum Server-Admin machen", T.panel, function()
			act("appoint", { userId = id })
		end, { Parent = moves })
	end

	local mod = section(root, 3, "⚖️")
	local reason = Make.TextBox(Store.T("reason"), { Parent = mod })
	local minutes = Make.TextBox(Store.T("minutes"), { Parent = mod })
	Make.Row({
		half("Kick", T.warn, function()
			act("kick", { userId = id, reason = reason.Text })
		end),
		half(if isGA then "Ban (global)" else "Ban (Server)", T.bad, function()
			act("ban", { userId = id, reason = reason.Text, minutes = math.floor(tonumber(minutes.Text) or 0) })
		end),
	}).Parent =
		mod

	if isGA then
		local give = section(root, 4, "🎁 Game Admin")
		local amount = Make.TextBox(Store.T("amount"), { Parent = give })
		local jobIndex = 1
		local jobBtn: TextButton
		jobBtn = Make.Button("XP: " .. Jobs.List[1].id, T.panel, function()
			jobIndex = jobIndex % #Jobs.List + 1
			jobBtn.Text = "XP: " .. Jobs.List[jobIndex].id
		end, { Parent = give })
		Make.Row({
			half("€ geben", T.good, function()
				act("give_money", { userId = id, amount = math.floor(tonumber(amount.Text) or 0) })
			end),
			half("XP geben", T.good, function()
				local job = Jobs.List[jobIndex].id
				act("give_xp", {
					userId = id,
					amount = math.floor(tonumber(amount.Text) or 0),
					job = if job == "Unemployed" then nil else job,
				})
			end),
		}).Parent =
			give
	end
end

local function playersTab(root: ScrollingFrame)
	local function list()
		Make.Clear(root)
		local r = Net.Request("Admin.Players")
		if not r.ok then
			Notify.Error(r.err)
			return
		end
		for i, info in r.players do
			local badge = if info.rank >= 6
				then " 👑"
				elseif info.rank >= 5 then " 💠"
				elseif info.rank >= 4 then " 🔷"
				elseif info.rank >= GAME_ADMIN then " 🛡️"
				elseif info.rank >= 1 then " ⭐"
				else ""
			Make.CardButton({ LayoutOrder = i, Parent = root }, {
				Make.Label(info.display .. badge, 14, T.text, T.bold),
				Make.Label("@" .. info.name .. " · " .. Jobs.Name(info.job, Store.Lang()), 12, T.sub, T.font),
			}, function()
				playerDetail(root, info, list)
			end)
		end
	end
	list()
end

local function selfTab(root: ScrollingFrame)
	local card = section(root, 1, Store.T("admin_self"))
	Make.Row({
		half("🕊 Fly (F)", T.accent, function()
			act("fly")
		end),
		half("👻 Noclip", T.accent, function()
			act("noclip")
		end),
	}).Parent =
		card
	Make.Button("🛡 God", T.panel, function()
		act("god", { userId = Players.LocalPlayer.UserId })
	end, { Parent = card })
	if spectating then
		Make.Button("👁 Stop spectating", T.panel, function()
			Admin.Spectate(nil)
		end, { Parent = card })
	end
	-- V1.0 freecam: free flying, or around the player you are spectating
	if Config.V10 then
		Make.Button(if spectating then "🎥 Freecam (um Spieler)" else "🎥 Freecam", T.accent, function()
			local subject = Workspace.CurrentCamera.CameraSubject
			local target = if spectating and subject and subject:IsA("Humanoid") then subject.Parent :: Model else nil
			Phone.Close()
			Freecam.Start(target)
		end, { Parent = card })
	end
end

local function number(text: string): number?
	return tonumber((string.gsub(text, ",", ".")))
end

-- Votes on this server: question, 2-4 answers, time limit
local function voteSection(root: ScrollingFrame, order: number)
	local card = section(root, order, "🗳️ " .. Store.T("vote") .. " (" .. Store.T("all_servers") .. ")")
	local question = Make.TextBox(Store.T("vote_question"), { Parent = card })
	local answers = {}
	for i = 1, 4 do
		answers[i] = Make.TextBox(Store.T("vote_answer", i), { Parent = card })
	end
	local minutes = Make.TextBox(Store.T("duration_min") .. " (5)", { Parent = card })
	Make.Row({
		half(Store.T("vote_start"), T.good, function()
			local options = {}
			for i = 1, 4 do
				table.insert(options, answers[i].Text)
			end
			act("vote_start", {
				question = question.Text,
				options = options,
				minutes = math.floor(number(minutes.Text) or 5),
			})
		end),
		half(Store.T("vote_end"), T.bad, function()
			act("vote_end")
		end),
	}).Parent =
		card
end

local function serverTab(root: ScrollingFrame)
	if Store.Rank() >= GAME_ADMIN then
		voteSection(root, 20) -- votes run on every server
	end
	local isGA = Store.Rank() >= GAME_ADMIN
	local ann = section(root, 1, "📢")
	local text = Make.TextBox(Store.T("announce_text"), { Parent = ann })
	if isGA then
		Make.Row({
			half(Store.T("this_server"), T.accent, function()
				act("announce", { text = text.Text })
			end),
			half(Store.T("global"), T.warn, function()
				act("announce", { text = text.Text, global = true })
			end),
		}).Parent =
			ann
	else
		Make.Button(Store.T("send"), T.accent, function()
			act("announce", { text = text.Text })
		end, { Parent = ann })
	end

	local world = section(root, 2, "🌦")
	Make.Row({
		Make.Button("06:00", T.panel, function()
			act("time", { hour = 6 })
		end, { Size = UDim2.new(0.25, -5, 1, 0) }),
		Make.Button("12:00", T.panel, function()
			act("time", { hour = 12 })
		end, { Size = UDim2.new(0.25, -5, 1, 0) }),
		Make.Button("18:00", T.panel, function()
			act("time", { hour = 18 })
		end, { Size = UDim2.new(0.25, -5, 1, 0) }),
		Make.Button("00:00", T.panel, function()
			act("time", { hour = 0 })
		end, { Size = UDim2.new(0.25, -5, 1, 0) }),
	}).Parent =
		world
	Make.Row({
		Make.Button("☀️", T.panel, function()
			act("weather", { kind = "Clear" })
		end, { Size = UDim2.new(0.25, -5, 1, 0) }),
		Make.Button("☁️", T.panel, function()
			act("weather", { kind = "Cloudy" })
		end, { Size = UDim2.new(0.25, -5, 1, 0) }),
		Make.Button("🌧", T.panel, function()
			act("weather", { kind = "Rain" })
		end, { Size = UDim2.new(0.25, -5, 1, 0) }),
		Make.Button("🌫", T.panel, function()
			act("weather", { kind = "Fog" })
		end, { Size = UDim2.new(0.25, -5, 1, 0) }),
	}).Parent =
		world

	local bans = section(root, 3, "⛔ Ban / Unban")
	local name = Make.TextBox(Store.T("username"), { Parent = bans })
	local reason = Make.TextBox(Store.T("reason"), { Parent = bans })
	local minutes = Make.TextBox(Store.T("minutes"), { Parent = bans })
	Make.Row({
		half("Ban", T.bad, function()
			act("ban", { name = name.Text, reason = reason.Text, minutes = math.floor(tonumber(minutes.Text) or 0) })
		end),
		half("Unban", T.good, function()
			act("unban", { name = name.Text })
		end),
	}).Parent =
		bans

	if table.find(Config.NoShutdown, Players.LocalPlayer.UserId) then
		return -- not allowed to restart servers
	end
	local power = section(root, 4, "⏻ " .. Store.T("shutdown"))
	Make.Button(Store.T("this_server"), T.bad, function()
		act("shutdown")
	end, { Parent = power })
	if isGA then
		Make.Button(Store.T("global"), T.bad, function()
			act("shutdown", { global = true })
		end, { Parent = power })
	end
end

local function vehiclesTab(root: ScrollingFrame)
	local isGA = Store.Rank() >= GAME_ADMIN
	local order = 0
	for _, category in { "Admin", "Starter", "CarStarter", "Job", "Dealer", "Pack" } do
		order += 1
		local card = section(root, order, category)
		for _, v in Vehicles.ByCategory(category) do
			local hidden = (v.adminLevel == "Game" and not isGA) or (v.adminLevel == "Owner" and Store.Rank() < 5)
			if not hidden then
				local color = if v.adminLevel == "Owner"
					then Color3.fromRGB(10, 92, 255)
					elseif v.category == "Admin" then Color3.fromRGB(230, 110, 0)
					else T.panel
				Make.Button(v.name, color, function()
					local r = act("spawn_vehicle", { vehicleId = v.id })
					if r.ok then
						Phone.Close()
					end
				end, { Size = UDim2.new(1, 0, 0, 30), TextSize = 12, Parent = card })
			end
		end
	end
end

-- News app posts (Game Admins): write a new one, delete old ones
local function newsTab(root: ScrollingFrame)
	local form = section(root, 1, "📰 " .. Store.T("news_new"))
	local title = Make.TextBox(Store.T("news_title"), { Parent = form })
	local text = Make.TextBox(Store.T("news_text"), {
		Size = UDim2.new(1, 0, 0, 96),
		MultiLine = true,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = form,
	})
	Make.Button(Store.T("news_post"), T.good, function()
		local r = act("news_post", { title = title.Text, text = text.Text })
		if r.ok then
			Phone.Replace("admin", "admin_news")
		end
	end, { Parent = form })
	local list = Make.Card({ LayoutOrder = 2, BackgroundTransparency = 1, Parent = root })
	local function show()
		Make.Clear(list)
		News.RenderPosts(list, function(id: string)
			local r = act("news_delete", { id = id })
			if r.ok then
				Phone.Replace("admin", "admin_news")
			end
		end, 0)
	end
	task.spawn(function()
		News.Load()
		if list.Parent then
			show()
		end
	end)
end

-- AA (Owner + Co-Owners): boosts, gifts and pickups on every server ----------------------
local REWARD_KINDS = { "cash", "xp", "item", "phone" }
local REWARD_ICON = { cash = "💶", xp = "⭐", item = "🍕", phone = "📱" }
local itemChoices = {}
for _, it in Items.List do
	table.insert(itemChoices, { id = it.id, name = it.name })
end
local phoneChoices = {}
for _, ph in Phones.List do
	if ph.shop and not ph.adminOnly then
		table.insert(phoneChoices, { id = ph.id, name = ph.name })
	end
end

-- A reward chooser (kind + amount / item / phone). Returns a getter.
local function rewardPicker(parent: Instance): () -> (string, any)
	local kindIndex, itemIndex, phoneIndex = 1, 1, 1
	local holder = New("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = parent,
	}, { Make.List(6) })
	local amount = Make.TextBox(Store.T("amount"), { LayoutOrder = 2, Parent = holder })
	local choice: TextButton
	local kindButton: TextButton
	local function show()
		local kind = REWARD_KINDS[kindIndex]
		kindButton.Text = REWARD_ICON[kind] .. " " .. Store.T("reward_" .. kind) .. "  🔄"
		amount.Visible = kind == "cash" or kind == "xp"
		choice.Visible = kind == "item" or kind == "phone"
		if kind == "item" then
			choice.Text = itemChoices[itemIndex].name .. "  🔄"
		elseif kind == "phone" then
			choice.Text = phoneChoices[phoneIndex].name .. "  🔄"
		end
	end
	kindButton = Make.Button("", T.panel, function()
		kindIndex = kindIndex % #REWARD_KINDS + 1
		show()
	end, { LayoutOrder = 1, Parent = holder })
	choice = Make.Button("", T.card, function()
		if REWARD_KINDS[kindIndex] == "item" then
			itemIndex = itemIndex % #itemChoices + 1
		else
			phoneIndex = phoneIndex % #phoneChoices + 1
		end
		show()
	end, { LayoutOrder = 3, Parent = holder })
	show()
	return function()
		local kind = REWARD_KINDS[kindIndex]
		if kind == "item" then
			return kind, itemChoices[itemIndex].id
		elseif kind == "phone" then
			return kind, phoneChoices[phoneIndex].id
		end
		return kind, math.floor(number(amount.Text) or 0)
	end
end

local function aaTab(root: ScrollingFrame)
	local snap: { [string]: any } = { drops = {} }

	-- what is running right now
	local status = section(root, 1, "📊 " .. Store.T("aa_running"))
	local statusList = New("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = status,
	}, { Make.List(6) })
	local function showStatus()
		Make.Clear(statusList)
		local now = workspace:GetServerTimeNow()
		local any = false
		for _, info in { { "cash", "💸 Cash" }, { "xp", "⭐ XP" } } do
			local b = snap[info[1]]
			if typeof(b) == "table" and (b.m or 1) > 1 and (b.ends or 0) > now then
				any = true
				local mins = math.ceil((b.ends - now) / 60)
				Make.Row({
					Make.Label(
						string.format("%s %gx · %d min", info[2], b.m, mins),
						13,
						T.text,
						T.bold,
						{ Size = UDim2.new(0.6, 0, 1, 0) }
					),
					Make.Button("⏹ " .. Store.T("stop"), T.bad, function()
						act("aa_boost_stop", { kind = info[1] })
					end, { Size = UDim2.new(0.4, -6, 1, 0) }),
				}, 30).Parent =
					statusList
			end
		end
		if snap.weekly then
			any = true
			Make.Label("🗓️ " .. Store.T("aa_weekly_now"), 12, T.warn, T.bold, { Parent = statusList })
		end
		for _, d in snap.drops or {} do
			any = true
			local mins = math.ceil((d.ends - now) / 60)
			Make.Row({
				Make.Label(
					string.format("📦 %s · %d min", tostring(d.name), mins),
					13,
					T.text,
					T.bold,
					{ Size = UDim2.new(0.6, 0, 1, 0) }
				),
				Make.Button("🗑", T.bad, function()
					act("aa_drop_remove", { id = d.id })
				end, { Size = UDim2.new(0.4, -6, 1, 0) }),
			}, 30).Parent =
				statusList
		end
		if not any then
			Make.Label(Store.T("aa_nothing"), 12, T.sub, T.font, { Parent = statusList })
		end
	end
	local function refresh()
		local r = Net.Request("Events.Get")
		if r.ok and statusList.Parent then
			snap = r
			showStatus()
		end
	end
	local stopListening = Net.On("Events", function(e)
		if typeof(e) == "table" and statusList.Parent then
			snap = e
			showStatus()
		end
	end)
	root.Destroying:Connect(stopListening)
	task.spawn(refresh)

	-- ?x Cash / ?x XP with a time limit
	for i, info in { { "cash", "💸 ?x Cash" }, { "xp", "⭐ ?x XP" } } do
		local card = section(root, 1 + i, info[2])
		local mult = Make.TextBox(Store.T("aa_multiplier"), { Parent = card })
		local minutes = Make.TextBox(Store.T("duration_min") .. " (30)", { Parent = card })
		Make.Button("▶ " .. Store.T("aa_start"), T.good, function()
			act("aa_boost", {
				kind = info[1],
				mult = number(mult.Text) or 2,
				minutes = math.floor(number(minutes.Text) or 30),
			})
		end, { Parent = card })
	end

	-- free cash / XP / items / phones for everyone online (all servers)
	local gift = section(root, 4, "🎁 " .. Store.T("aa_gift"))
	local getGift = rewardPicker(gift)
	Make.Button(Store.T("aa_gift_all"), T.good, function()
		local kind, value = getGift()
		act("aa_gift", { kind = kind, value = value })
	end, { Parent = gift })

	-- a pickup at a spot on the map, with a time limit
	-- 🎅 Santa now (testing server first)
	if Config.On(Config.SantaEvent) then
		local santa = section(root, 4, "🎅 " .. Store.T("aa_santa"))
		Make.Button(Store.T("aa_santa_now"), Color3.fromRGB(190, 20, 30), function()
			act("aa_santa", {})
		end, { Parent = santa })
		Make.Button(Store.T("aa_santa_stop"), T.panel, function()
			act("aa_santa_stop", {})
		end, { Parent = santa })
	end

	local drop = section(root, 5, "📦 " .. Store.T("aa_drop"))
	local getDrop = rewardPicker(drop)
	local dropMinutes = Make.TextBox(Store.T("duration_min") .. " (15)", { Parent = drop })
	Make.Button("🗺️ " .. Store.T("aa_pick_spot"), T.accent, function()
		MapPicker.Pick(snap.drops or {}, function(x, z)
			local kind, value = getDrop()
			act("aa_drop", {
				x = x,
				z = z,
				kind = kind,
				value = value,
				minutes = math.floor(number(dropMinutes.Text) or 15),
			})
		end)
	end, { Parent = drop })

	-- music on every server (Roblox audio ids), plus a saved song list like a boombox
	-- countdown for everyone (Berlin time)
	local countdown = section(root, 6, "⏳ " .. Store.T("aa_countdown"))
	local countdownState = Make.Label("", 12, T.sub, T.bold, { Parent = countdown })
	local cdTitle = Make.TextBox(Store.T("aa_countdown_title"), { Parent = countdown })
	local cdDate = Make.TextBox(Store.T("aa_countdown_date"), { Parent = countdown })
	local cdTime = Make.TextBox(Store.T("aa_countdown_time"), { Parent = countdown })
	Make.Row({
		half("▶ " .. Store.T("aa_start"), T.good, function()
			act("aa_countdown", {
				title = if cdTitle.Text == "" then "AA" else cdTitle.Text,
				date = cdDate.Text,
				time = cdTime.Text,
			})
		end),
		half("⏹ " .. Store.T("stop"), T.bad, function()
			act("aa_countdown_stop")
		end),
	}).Parent =
		countdown
	local function showCountdown()
		local c = snap.countdown
		countdownState.Text = if typeof(c) == "table"
			then "▶ " .. tostring(c.title) .. " · " .. os.date("%d.%m.%Y %H:%M", c.at) .. " (" .. Store.T(
				"aa_your_time"
			) .. ")"
			else Store.T("aa_countdown_none")
	end
	showCountdown()

	local music = section(root, 7, "🎵 " .. Store.T("aa_music"))
	local nowPlaying = Make.Label("", 12, T.sub, T.bold, { Parent = music })
	-- the 24/7 background playlist (plays whenever no AA music runs)
	local defaultState = Make.Label("", 12, T.sub, T.font, { Parent = music })
	Make.Row({
		half("▶ " .. Store.T("aa_default_start"), T.good, function()
			act("aa_default_music", { on = true })
		end),
		half("⏸ " .. Store.T("aa_default_stop"), T.bad, function()
			act("aa_default_music", { on = false })
		end),
	}).Parent =
		music
	local idBox = Make.TextBox(Store.T("aa_music_id"), { Parent = music })
	local volBox = Make.TextBox(Store.T("aa_music_volume"), { Parent = music })
	local loop = true
	local loopButton: TextButton
	loopButton = Make.Button("", T.panel, function()
		loop = not loop
		loopButton.Text = "🔁 " .. Store.T(if loop then "aa_loop_on" else "aa_loop_off")
	end, { Parent = music })
	loopButton.Text = "🔁 " .. Store.T("aa_loop_on")
	local function playId(id: any)
		act("aa_music_play", {
			id = id,
			volume = math.clamp((number(volBox.Text) or 50) / 100, 0, 1),
			loop = loop,
		})
	end
	Make.Row({
		Make.Button("▶ " .. Store.T("aa_play"), T.good, function()
			playId(idBox.Text)
		end, { Size = UDim2.new(1 / 3, -4, 1, 0) }),
		Make.Button("⏹ " .. Store.T("stop"), T.bad, function()
			act("aa_music_stop")
		end, { Size = UDim2.new(1 / 3, -4, 1, 0) }),
		Make.Button("＋ " .. Store.T("aa_save_song"), T.accent, function()
			act("aa_song_add", { id = idBox.Text })
		end, { Size = UDim2.new(1 / 3, -4, 1, 0) }),
	}).Parent =
		music
	local songList = New("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = music,
	}, { Make.List(4) })
	local function showMusic()
		local m = snap.music
		nowPlaying.Text = if typeof(m) == "table"
			then "▶ " .. tostring(m.name) .. "  (" .. tostring(m.id) .. ")"
			else Store.T("aa_music_off")
		defaultState.Text = "📻 " .. Store.T(if snap.defaultOff then "aa_default_off" else "aa_default_on")
		Make.Clear(songList)
		for _, song in snap.songs or {} do
			Make.Row({
				Make.Label(tostring(song.name), 12, T.text, T.font, {
					Size = UDim2.new(1, -84, 1, 0),
					TextTruncate = Enum.TextTruncate.AtEnd,
					TextWrapped = false,
				}),
				Make.Button("▶", T.good, function()
					playId(song.id)
				end, { Size = UDim2.fromOffset(38, 28) }),
				Make.Button("🗑", T.bad, function()
					act("aa_song_remove", { id = song.id })
				end, { Size = UDim2.fromOffset(38, 28) }),
			}, 28).Parent =
				songList
		end
	end
	local base = showStatus
	showStatus = function()
		base()
		showMusic()
		showCountdown()
	end
	showMusic()

	Make.Label("🗓️ " .. Store.T("aa_weekly_info"), 12, T.sub, T.font, { LayoutOrder = 8, Parent = root })

	-- dropper tycoons + dropper events (every server). Events only run when set here.
	local dropEv = section(root, 9, "🎉 " .. Store.T("aa_drop_events"))
	local droppersState = Make.Label("", 12, T.sub, T.bold, { Parent = dropEv })
	Make.Row({
		half("▶ " .. Store.T("aa_droppers_on"), T.good, function()
			act("aa_droppers", { on = true })
		end),
		half("⏹ " .. Store.T("aa_droppers_off"), T.bad, function()
			act("aa_droppers", { on = false })
		end),
	}).Parent =
		dropEv
	local eventState = Make.Label("", 12, T.sub, T.bold, { Parent = dropEv })
	local evIndex = 1
	local evButton: TextButton
	local function evText()
		local e = DropEvents.List[evIndex]
		return string.format("%s %s · x%s · %s%%  🔄", e.icon, e.name, tostring(e.mult), DropEvents.ChanceText(e))
	end
	evButton = Make.Button(evText(), T.panel, function()
		evIndex = evIndex % #DropEvents.List + 1
		evButton.Text = evText()
	end, { Parent = dropEv })
	local evMinutes = Make.TextBox(Store.T("duration_min") .. " (10)", { Parent = dropEv })
	Make.Row({
		half("▶ " .. Store.T("aa_start"), T.good, function()
			act("aa_drop_event", {
				id = DropEvents.List[evIndex].id,
				minutes = math.floor(number(evMinutes.Text) or 10),
			})
		end),
		half("⏹ " .. Store.T("stop"), T.bad, function()
			act("aa_drop_event", { id = "" })
		end),
	}).Parent =
		dropEv
	local function showDrops()
		droppersState.Text = "🏭 "
			.. Store.T(if snap.droppersOff then "aa_droppers_are_off" else "aa_droppers_are_on")
		local de = snap.dropEvent
		local e = typeof(de) == "table" and DropEvents.ById[de.id]
		eventState.Text = if e
			then string.format(
				"▶ %s %s · %d min",
				e.icon,
				e.name,
				math.ceil((de.ends - workspace:GetServerTimeNow()) / 60)
			)
			else Store.T("aa_no_drop_event")
	end
	showDrops()
	local base2 = showStatus
	showStatus = function()
		base2()
		showDrops()
	end
end

local function inboxTab(root: ScrollingFrame)
	local r = Net.Request("Admin.Inbox")
	if not r.ok then
		Notify.Error(r.err)
		return
	end
	local inbox = r.inbox or {}
	if #inbox == 0 then
		Make.Label(Store.T("no_chats"), 13, T.sub, T.font, { Parent = root })
	end
	for i = #inbox, math.max(1, #inbox - 50), -1 do
		local e = inbox[i]
		local card = Make.Card({ LayoutOrder = #inbox - i, Parent = root })
		Make.Label(
			string.format("%s · %s · %s", e.fromName, e.number, os.date("%d.%m. %H:%M", e.t)),
			12,
			T.sub,
			T.bold,
			{ Parent = card }
		)
		Make.Label(e.text, 14, T.text, T.font, { Parent = card })
		local reply = Make.TextBox(Store.T("reply") .. " …", { Parent = card })
		Make.Button(Store.T("reply"), T.good, function()
			local res = act("reply", { userId = e.fromUserId, text = reply.Text })
			if res.ok then
				reply.Text = ""
			end
		end, { Parent = card })
	end
end

-- The full game log (Owner only): every server, every day. Filter + pages.
local LOG_ICON = {
	join = "🟢",
	leave = "🔴",
	money = "💶",
	xp = "⭐",
	admin = "🛡️",
	chat = "💬",
	call = "🚨",
	job = "💼",
	vehicle = "🏍️",
	traffic = "🚦",
	death = "💀",
	server = "🖥️",
}
local logDay: number? = nil -- days back from today
local logFilter = ""
local logPage = 1
local function fullLogTab(root: ScrollingFrame)
	local back = logDay or 0
	local dayName = os.date("!%Y-%m-%d", os.time() - back * 86400) :: string
	local head = section(root, 1, "📜 " .. Store.T("full_log") .. " · " .. dayName)
	Make.Row({
		Make.Button("◀", T.panel, function()
			logDay, logPage = back + 1, 1
			Phone.Replace("admin", "admin_fulllog")
		end, { Size = UDim2.new(1 / 3, -4, 1, 0) }),
		Make.Button(Store.T("today"), T.panel, function()
			logDay, logPage = 0, 1
			Phone.Replace("admin", "admin_fulllog")
		end, { Size = UDim2.new(1 / 3, -4, 1, 0) }),
		Make.Button("▶", T.panel, function()
			logDay, logPage = math.max(0, back - 1), 1
			Phone.Replace("admin", "admin_fulllog")
		end, { Size = UDim2.new(1 / 3, -4, 1, 0) }),
	}).Parent =
		head
	local filterBox = Make.TextBox(Store.T("log_filter"), { Text = logFilter, Parent = head })
	Make.Button("🔍 " .. Store.T("log_search"), T.accent, function()
		logFilter, logPage = filterBox.Text, 1
		Phone.Replace("admin", "admin_fulllog")
	end, { Parent = head })
	local info = Make.Label("…", 12, T.sub, T.bold, { Parent = head })
	local list = Make.Card({ LayoutOrder = 2, BackgroundTransparency = 1, Parent = root })
	task.spawn(function()
		local r = Net.Request("Admin.FullLog", dayName, logFilter, logPage)
		if not list.Parent then
			return
		end
		if not r.ok then
			Notify.Error(r.err)
			return
		end
		local pages = math.max(1, math.ceil((r.total or 0) / 100))
		info.Text = Store.T("log_count", r.total or 0, logPage, pages)
		for i, e in r.entries or {} do
			Make.Label(
				string.format(
					"%s %s  %s  %s",
					os.date("%H:%M:%S", e.t),
					LOG_ICON[e.k] or "•",
					if e.n then e.n else (if e.u then tostring(e.u) else "Server " .. tostring(e.s)),
					tostring(e.x)
				),
				11,
				T.text,
				T.font,
				{ LayoutOrder = i, Parent = list }
			)
		end
		if pages > 1 then
			local nav = Make.Row({
				Make.Button("‹ " .. Store.T("newer"), T.panel, function()
					logPage = math.max(1, logPage - 1)
					Phone.Replace("admin", "admin_fulllog")
				end, { Size = UDim2.new(0.5, -3, 1, 0) }),
				Make.Button(Store.T("older") .. " ›", T.panel, function()
					logPage = math.min(pages, logPage + 1)
					Phone.Replace("admin", "admin_fulllog")
				end, { Size = UDim2.new(0.5, -3, 1, 0) }),
			})
			nav.LayoutOrder = 1000
			nav.Parent = list
		end
	end)
end

-- ID: every player who ever joined; give / take certificates ---------------------------
local function showId(who: any)
	local r = Net.Request("ID.Get", who)
	if not r.ok then
		Notify.Error(r.err)
		return
	end
	local card = r.card
	IDCard.Show(card, {
		onRemove = function(code)
			local rr = Net.Request("ID.Remove", card.userId, code)
			if rr.ok then
				Notify.Show(Store.T("done"))
				showId(card.userId)
			else
				Notify.Error(rr.err)
			end
		end,
	})
end

function idTab(root: ScrollingFrame)
	local isOwner = Store.Rank() >= OWNER
	local certs = {}
	for _, c in Certificates.List do
		if isOwner or not c.owner then
			table.insert(certs, c)
		end
	end

	-- "Give Certificate" (over all IDs)
	local give = section(root, 1, "🏅 Give Certificate")
	local who = Make.TextBox(Store.T("id_player_name"), { Parent = give })
	local index = 1
	local pick: TextButton
	local function pickText(): string
		local c = certs[index]
		return (if c.owner then "👑 " else "") .. c.name .. "  (" .. c.code .. ")"
	end
	pick = Make.Button(pickText(), certs[1].color, function()
		index = index % #certs + 1
		pick.Text = pickText()
		pick.BackgroundColor3 = certs[index].color
	end, { Parent = give })
	Make.Row({
		half("🏅 Give Certificate", T.good, function()
			local r = Net.Request("ID.Give", who.Text, certs[index].code)
			if r.ok then
				Notify.Show(Store.T("done"))
			else
				Notify.Error(r.err)
			end
		end),
		half("🪪 " .. Store.T("id_show"), T.accent, function()
			showId(who.Text)
		end),
	}).Parent =
		give
	if not isOwner then
		Make.Label(Store.T("id_owner_hint"), 11, T.sub, T.font, { Parent = give })
	end

	-- everyone who ever joined
	local listCard = section(root, 2, "🪪 " .. Store.T("id_all"))
	local rows = New("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = listCard,
	}, { Make.List(4) })
	local more: TextButton
	local cursor: string? = nil
	local n = 0
	local function loadPage()
		more.Text = "…"
		task.spawn(function()
			local r = Net.Request("ID.List", cursor or "")
			if not r.ok then
				Notify.Error(r.err)
				more.Text = Store.T("id_more")
				return
			end
			for _, card in r.rows or {} do
				n += 1
				local row = Make.Card({ LayoutOrder = n, Parent = rows })
				Make.Label(
					("%s (@%s)\n%s · %d 🏅"):format(card.display, card.name, card.number, #(card.certs or {})),
					12,
					T.text,
					T.bold,
					{ Parent = row }
				)
				Make.Row({
					half("🪪 " .. Store.T("id_show"), T.accent, function()
						showId(card.userId)
					end),
					half("🏅", T.good, function()
						who.Text = card.name
						root.CanvasPosition = Vector2.zero
					end),
				}).Parent =
					row
			end
			cursor = r.cursor
			more.Visible = cursor ~= nil
			more.Text = Store.T("id_more")
		end)
	end
	more = Make.Button(Store.T("id_more"), T.panel, loadPage, { Parent = listCard })
	loadPage()
end

-- Applications (Config.Applications): read, accept / decline, with or without reason
-- 🔒 Lockdown (only Config.LockdownIds): a reason, then two confirmations
local function lockdownTab(root: ScrollingFrame)
	local on = workspace:GetAttribute("Lockdown") == true
	local global = workspace:GetAttribute("LockdownGlobal") == true
	local status = Make.Card({ LayoutOrder = 1, Parent = root })
	Make.Label(
		if on
			then Store.T(
				"lockdown_status_on",
				Store.T(if global then "lockdown_scope_global" else "lockdown_scope_server"),
				tostring(workspace:GetAttribute("LockdownReason") or "")
			)
			else Store.T("lockdown_status_off"),
		14,
		if on then Color3.fromRGB(255, 90, 90) else Color3.fromRGB(80, 220, 120),
		T.bold,
		{ Parent = status }
	)
	local function send(...: any)
		local args = { ... }
		task.spawn(function()
			local r = Net.Request("Lockdown.Set", table.unpack(args))
			if r.ok then
				Notify.Show(Store.T(if args[1] then "lockdown_started" else "lockdown_ended"), not args[1], 5)
				task.wait(0.3)
				if root.Parent then
					Make.Clear(root)
					lockdownTab(root)
				end
			else
				Notify.Error(r.err)
			end
		end)
	end
	if on then
		local card = Make.Card({ LayoutOrder = 2, Parent = root })
		Make.Button(Store.T("lockdown_end_server"), T.good, function()
			send(false, nil, false)
		end, { Size = UDim2.new(1, 0, 0, 40), Parent = card })
		Make.Button(Store.T("lockdown_end_global"), T.good, function()
			send(false, nil, true)
		end, { Size = UDim2.new(1, 0, 0, 40), Parent = card })
		return
	end
	local card = Make.Card({ LayoutOrder = 2, Parent = root })
	local reasonBox = Make.TextBox(Store.T("lockdown_reason_ph"), {
		ClearTextOnFocus = false,
		MultiLine = true,
		TextWrapped = true,
		Size = UDim2.new(1, 0, 0, 70),
		Parent = card,
	})
	local confirmCard = Make.Card({ LayoutOrder = 3, Visible = false, Parent = root })
	local function ask(global: boolean)
		local reason = reasonBox.Text
		if #reason < 5 then
			Notify.Error("lockdown_reason")
			return
		end
		local scope = Store.T(if global then "lockdown_scope_global" else "lockdown_scope_server")
		-- confirmation 1
		Make.Clear(confirmCard)
		confirmCard.Visible = true
		Make.Label(
			Store.T("lockdown_confirm1", scope, reason),
			13,
			Color3.fromRGB(255, 200, 90),
			T.bold,
			{ Parent = confirmCard }
		)
		Make.Button(Store.T("lockdown_yes1"), Color3.fromRGB(200, 120, 20), function()
			-- confirmation 2
			Make.Clear(confirmCard)
			Make.Label(
				Store.T("lockdown_confirm2", scope),
				14,
				Color3.fromRGB(255, 80, 80),
				T.black,
				{ Parent = confirmCard }
			)
			Make.Button(Store.T("lockdown_yes2"), T.bad, function()
				confirmCard.Visible = false
				send(true, reason, global, "LOCKDOWN")
			end, { Size = UDim2.new(1, 0, 0, 44), Parent = confirmCard })
			Make.Button(Store.T("lockdown_cancel"), T.panel, function()
				confirmCard.Visible = false
			end, { Parent = confirmCard })
		end, { Size = UDim2.new(1, 0, 0, 40), Parent = confirmCard })
		Make.Button(Store.T("lockdown_cancel"), T.panel, function()
			confirmCard.Visible = false
		end, { Parent = confirmCard })
	end
	Make.Button(Store.T("lockdown_btn_server"), T.bad, function()
		ask(false)
	end, { Size = UDim2.new(1, 0, 0, 42), Parent = card })
	Make.Button(Store.T("lockdown_btn_global"), Color3.fromRGB(120, 0, 10), function()
		ask(true)
	end, { Size = UDim2.new(1, 0, 0, 42), Parent = card })
end

local function appsTab(root: ScrollingFrame)
	local function render()
		Make.Clear(root)
		Make.Label(Store.T("apply_loading"), 12, T.sub, T.font, { Parent = root })
		task.spawn(function()
			local r = Net.Request("Apply.List")
			if not root.Parent then
				return
			end
			Make.Clear(root)
			if not r.ok then
				Notify.Error(r.err)
				return
			end
			if #r.list == 0 then
				Make.Label(Store.T("apply_none_admin"), 13, T.sub, T.font, { Parent = root })
			end
			for i, a in r.list do
				local card = Make.Card({ LayoutOrder = i, Parent = root })
				local roleName = if a.role == "admin" then "🛡️ Admin" else "🎬 Official Content Creator"
				Make.Label(("%s · %s"):format(roleName, a.name), 14, T.text, T.bold, { Parent = card })
				Make.Label(
					("%s · %s"):format(os.date("%d.%m.%Y %H:%M", a.t) :: string, Store.T("apply_status_" .. a.status))
						.. (if a.by then " · " .. a.by else "")
						.. (if a.reason then "\n" .. Store.T("apply_reason", a.reason) else ""),
					12,
					if a.status == "accepted"
						then Color3.fromRGB(80, 220, 120)
						elseif a.status == "declined" then Color3.fromRGB(240, 90, 90)
						else Color3.fromRGB(255, 200, 80),
					T.font,
					{ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = card }
				)
				-- the whole application: the label grows with the text
				Make.Label(a.text, 13, T.text, T.font, {
					TextWrapped = true,
					TextYAlignment = Enum.TextYAlignment.Top,
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					Parent = card,
				})
				if a.status == "open" then
					local reason =
						Make.TextBox(Store.T("apply_reason_box"), { Size = UDim2.new(1, 0, 0, 34), Parent = card })
					local function decide(accept: boolean, withReason: boolean)
						local why = if withReason then reason.Text else nil
						if withReason and (why == nil or why == "") then
							Notify.Error("apply_need_reason")
							return
						end
						task.spawn(function()
							local res = Net.Request("Apply.Decide", a.id, accept, why)
							if res.ok then
								Notify.Show(Store.T("done"))
								render()
							else
								Notify.Error(res.err)
							end
						end)
					end
					Make.Row({
						Make.Button("✅ " .. Store.T("apply_accept"), Color3.fromRGB(40, 160, 70), function()
							decide(true, false)
						end, { Size = UDim2.new(0.5, -3, 1, 0), TextSize = 12 }),
						Make.Button(
							"✅💬 " .. Store.T("apply_accept_reason"),
							Color3.fromRGB(30, 120, 60),
							function()
								decide(true, true)
							end,
							{ Size = UDim2.new(0.5, -3, 1, 0), TextSize = 12 }
						),
					}, 32).Parent =
						card
					Make.Row({
						Make.Button("❌ " .. Store.T("apply_decline"), T.bad, function()
							decide(false, false)
						end, { Size = UDim2.new(0.5, -3, 1, 0), TextSize = 12 }),
						Make.Button(
							"❌💬 " .. Store.T("apply_decline_reason"),
							Color3.fromRGB(150, 30, 30),
							function()
								decide(false, true)
							end,
							{ Size = UDim2.new(0.5, -3, 1, 0), TextSize = 12 }
						),
					}, 32).Parent =
						card
				end
			end
		end)
	end
	render()
end

local function logsTab(root: ScrollingFrame)
	local r = Net.Request("Admin.Logs")
	if not r.ok then
		Notify.Error(r.err)
		return
	end
	for i, e in r.logs or {} do
		Make.Label(
			string.format("%s  %s: %s %s", os.date("%H:%M", e.t), e.actor, e.action, e.detail or ""),
			11,
			T.sub,
			T.font,
			{
				LayoutOrder = i,
				Size = UDim2.new(1, 0, 0, 30),
				Parent = root,
			}
		)
	end
end

Phone.Register({
	id = "admin",
	icon = "🛡️",
	color = Color3.fromRGB(20, 20, 20),
	order = 30,
	visible = function(state)
		return (state.rank or 0) >= 1
	end,
	build = function(container, arg)
		local isGA = Store.Rank() >= GAME_ADMIN
		local tabs = { "admin_players", "admin_self", "admin_server", "admin_vehicles", "admin_logs" }
		if isGA then
			table.insert(tabs, 2, "admin_id")
			table.insert(tabs, 6, "admin_inbox")
			table.insert(tabs, 5, "admin_news")
		end
		if Store.Get().aa == true then -- the server decides (Owner, Co-Owners, Config.AAExtra)
			table.insert(tabs, 1, "admin_aa")
		end
		if Store.Rank() >= OWNER then
			table.insert(tabs, "admin_fulllog")
		end
		-- applications: Owner, Co-Owners and AA (testing server first)
		if Config.On(Config.Applications) and (Store.Rank() >= 5 or Store.Get().aa == true) then
			table.insert(tabs, "admin_apps")
		end
		-- 🔒 Lockdown: only the game owner and samder_nervt (Config.LockdownIds), first
		if table.find(Config.LockdownIds, game:GetService("Players").LocalPlayer.UserId) then
			table.insert(tabs, 1, "admin_lockdown")
		end
		-- testing server: no menu, a click joins it (on the testing server: back to the game)
		if isGA then
			-- first, so it's seen without scrolling the bar
			table.insert(tabs, 1, if Config.Testing then "admin_test_back" else "admin_test")
		end
		local current = if typeof(arg) == "string" then arg else "admin_players"

		local bar = New("ScrollingFrame", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 34),
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.X,
			ScrollingDirection = Enum.ScrollingDirection.X,
			ScrollBarThickness = 3,
			Parent = container,
		}, { Make.List(4, true) })
		-- left-aligned so every tab can be scrolled to (centred, the first ones were cut off)
		local barLayout = bar:FindFirstChildOfClass("UIListLayout") :: UIListLayout
		barLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
		local root =
			Make.Scroll({ Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 1, -40), Parent = container })

		for i, key in tabs do
			local isTest = key == "admin_test" or key == "admin_test_back"
			local color = if key == current
				then Color3.fromRGB(57, 160, 20)
				elseif isTest then Color3.fromRGB(150, 60, 200)
				else T.card
			Make.Button(Store.T(key), color, function()
				if isTest then
					Notify.Show(Store.T(if Config.Testing then "test_leaving" else "test_joining"), false, 4)
					task.spawn(function()
						local r = Net.Request("TestServer.Join")
						if not r.ok then
							Notify.Error(r.err)
						end
					end)
					return
				end
				Phone.Replace("admin", key)
			end, {
				LayoutOrder = i,
				Size = UDim2.fromOffset(
					if key == "admin_aa" then 44 elseif key == "admin_test" or key == "admin_test_back" then 96 else 70,
					30
				),
				TextSize = 12,
				Parent = bar,
			})
		end

		if current == "admin_players" then
			playersTab(root)
		elseif current == "admin_self" then
			selfTab(root)
		elseif current == "admin_server" then
			serverTab(root)
		elseif current == "admin_vehicles" then
			vehiclesTab(root)
		elseif current == "admin_inbox" then
			inboxTab(root)
		elseif current == "admin_news" then
			newsTab(root)
		elseif current == "admin_aa" then
			aaTab(root)
		elseif current == "admin_fulllog" then
			fullLogTab(root)
		elseif current == "admin_logs" then
			logsTab(root)
		elseif current == "admin_id" then
			idTab(root)
		elseif current == "admin_apps" then
			appsTab(root)
		elseif current == "admin_lockdown" then
			lockdownTab(root)
		end
		return nil
	end,
})

-- 23646 messages arriving live for Game Admins.
Net.On("AdminChat", function(entry)
	if typeof(entry) == "table" and Store.Rank() >= GAME_ADMIN then
		Notify.Show(Store.T("admin_chat_new", tostring(entry.fromName)) .. "\n" .. tostring(entry.text), false, 7)
	end
end)

return Admin
