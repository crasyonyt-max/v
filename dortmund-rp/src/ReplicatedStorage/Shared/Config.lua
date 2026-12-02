--!strict
-- Central game configuration. Safe to read from both server and client:
-- nothing in here is secret, and the server never trusts the client's copy.

local Config = {}

Config.GameName = "Emergency Dortmund"
Config.Version = "1.0.0"

-- v0.4 (servers, houses, Swedea furniture, laptops): built but switched off until
-- the release. true = everything of v0.4 is in the game.
Config.V04 = true
-- V1.0 (crime: robberies, weapons, prison; admin freecam; Creator Store cars with
-- liveries): built but switched off until the release. true = all of V1.0 in the game.
Config.V10 = true
-- Real-body cars (cleaned Creator Store bodies, VehicleConfig V10_CARS): ARCHIVED.
-- false = the generated ("blocky") cars are the fleet; the real-body list, bodies
-- (group assets) and code stay in the game, switched off. true = real-body cars again.
Config.RealCars = false

-- Admin testing server: one reserved server of this game (Admin app → "🧪 Testserver").
-- Config.Testing is true only there: the server finds out when it starts (Sandbox) and
-- tells the clients with the workspace attribute "TestServer". There every save and
-- cross-server message stays inside the server.
-- New updates are built behind a switch set to "test" (= only on the testing server)
-- until the owner's OK; then the switch becomes true (= everywhere). Check: Config.On(x).
Config.Testing = false
pcall(function()
	if game:GetService("RunService"):IsClient() then
		Config.Testing = workspace:GetAttribute("TestServer") == true
	end
end)
function Config.On(switch: any): boolean
	return switch == true or (switch == "test" and Config.Testing == true)
end

-- Parlament (Bundestag-style, on the Klinikum grounds): "test" = only on the testing server
Config.Parliament = true
Config.ParliamentSite = { x = -610, z = 3905 } -- centre; the entrance stairs face north (-Z)

-- Bigger map (50 % more city on every side, with its markets, gas stations, bus stops
-- and traffic lights): "test" = only on the testing server.
-- Data: CityDataXL / CityMetaXL / LocationsXL / BusStopDataXL / TrafficDataXL.
Config.BigMap = true

-- Weapons 2: real gun models in the hand (shots from the muzzle), AK-47, sniper rifle,
-- grenades at the black market: "test" = only on the testing server.
Config.Guns2 = true

-- The end of the map: sand dunes instead of the bare baseplate, and an invisible wall
-- behind them (nobody gets out or looks behind the map): "test" = testing server only.
Config.Dunes = true

-- Bus lines: the driver picks a real line (OSM routes, Shared/BusLineData), "Leerfahrt"
-- or a dark display; on a line, checkpoints lead from stop to stop (like the Maps app)
-- and only the next stop of the line pays. "test" = testing server only.
Config.BusLines = true
-- Repainting cars only at the ADMC paint shop (next to the plate service), not from
-- the Garage app: "test" = testing server only.
Config.AdmcPaint = true

-- Update 2 ("test" = testing server only): fires, patients, breakdowns and towing, taxi
-- job, police traffic stops and fines, daily reward + tasks, job ranks, tuning,
-- contacts + voice calls, night bonus + night buses, snow and slippery roads.
Config.Update2 = true
Config.TaxiNumber = "22456" -- "TAXI" on a phone keypad: call a taxi

-- Applications app (Admin / Official Content Creator) + review in the Admin app,
-- and flashier dropper events (fireworks, confetti, searchlights, start show):
-- "test" = testing server only.
Config.Applications = true
Config.FlashyEvents = true
-- 🎄 Advent: Adventskalender app (24 doors), Weihnachtsmarkt behind the Parlament,
-- Christmas lights in the city, snow on most December days (Shared/Advent)
Config.Advent = true
-- ❄️ snow lies on the map while it snows; Streudienst NPC trucks clear the roads
Config.SnowCover = true
-- 🔒 LOCKDOWN: only these accounts can lock the game down (this server or all servers),
-- from the Admin app (reason + two confirmations). Game owner + samder_nervt.
Config.LockdownIds = {
	10396317047, -- game owner
	3559943151, -- samder_nervt
}
-- 📱 parody phone operating systems: Two UI, youOS, SuperOS, Androyd, Something OS ...
Config.PhoneOS = true
-- 🏡 several houses per player: only one is built, switch at the Immobilienmakler;
-- furniture stays in its house
Config.MultiHouse = true
-- 🎅 Santa flies over the city and drops 20–50 presents (only in the Advent season)
Config.SantaEvent = "test"
-- 🎟️ Codes tab in the Settings app (the codes are only on the server: CodeService)
Config.Codes = true
-- crime
Config.CriminalSeconds = 300 -- wanted time; every new crime starts it again
Config.JailSeconds = 120
Config.RobberySeconds = 20 -- stay at the till this long
Config.RobberyMoney = { 800, 2500 }
Config.RobberyCooldown = 600 -- per store and server
Config.ArrestReward = 300
Config.BlackMarketPistol = 8000
-- Developer Product for a private server (199 R$). 0 = not created yet.
Config.PrivateServerProductId = 3733968924

-- OWNER: the highest rank. Nobody can kick or ban the owner.
Config.OwnerId = 10396317047

-- CO-OWNERS: everything a Game Admin can do, and they outrank Game Admins
-- (they can ban everyone except the owner; only the owner can ban them).
Config.CoOwners = {
	3559943151, -- samder_nervt
}

-- SECOND CO-OWNERS: under the Co-Owners, over the Game Admins (Game Admin powers,
-- can ban Game Admins and everyone below; no AA tab).
Config.SecondCoOwners = {}

-- Background music, 24/7 on every server, one song after the other (all in sync).
-- `length` in seconds. The AA music plays instead while it runs; the AA tab can
-- pause this playlist. Roblox music library tracks (allowed in every game).
Config.DefaultMusic = {
	{ id = 9043887091, length = 137, name = "Lo-fi Chill A" },
	{ id = 1848354536, length = 97, name = "Relaxed Scene" },
}
Config.DefaultMusicVolume = 0.2
-- 🎄 Christmas: instead of the playlist above while Config.Advent is on
Config.ChristmasMusic = {
	{ id = 1839945406, length = 116, name = "Jingle Bells" },
} -- 0..1 (20 %)

-- AA tab for these Game Admins too (the Owner and the Co-Owners always have it)
Config.AAExtra = {
	8912131297, -- deniney26548
}

-- Admins who may NOT restart servers (this server or all servers)
Config.NoShutdown = {
	8912131297, -- deniney26548
}

-- GAME ADMINS (whole game). Put Roblox UserIds here.
-- The experience owner (or group owner) is ALWAYS a Game Admin automatically.
Config.GameAdmins = {
	10396317047, -- game owner
	8912131297, -- deniney26548
	3482982410, -- 0312benni
	4510604984, -- kinKerimBOOS
}

-- Special Game Admin phone. Only Game Admins can own / equip it.
Config.AdminPhoneId = "nvdr_p1"

-- ChatsApp number that delivers messages to every Game Admin (online + inbox).
Config.AdminChatNumber = "23646"

-- Emergency numbers -> jobs that receive the call.
Config.EmergencyNumbers = {
	["110"] = { "Police" },
	["112"] = { "Fire", "Rettungsdienst", "Notarzt" },
}

-- Economy
Config.StartingBank = 2500
Config.PaycheckInterval = 600 -- seconds between paychecks
Config.MaxTransfer = 1000000
Config.FuelPricePerLiter = 1.79

-- Dropper tycoon in the apartment (10 max). Cost to buy dropper i, and what it drops
-- every Config.DropInterval seconds (nerfed twice: 50-80 %, then another 80 %).
Config.DropperCosts = { 0, 1000, 3000, 10000, 100000, 200000, 400000, 800000, 1600000, 3200000 }
Config.DropperDrops = { 50, 90, 260, 800, 1500, 2400, 3000, 3500, 3800, 4000 }
Config.DropInterval = 1

-- Vehicles
Config.MaxSpawnedVehicles = 1 -- personal + job vehicles per player at once
Config.StudsPerMeter = 1 / 0.28 -- Roblox convention used for speedometers
Config.DefaultCityCode = "DO"
Config.BusFare = 5 -- € per bus ride (passenger -> bus driver)

-- Gamepass IDs. Create them on create.roblox.com -> your experience -> Monetization -> Passes,
-- then paste the IDs here. 0 = not created yet (pack is locked for everyone except Game Admins).
Config.Gamepasses = {
	Electric = 2089197396,
	Hypercar = 2089095344,
	Offroad = 2088795357,
	Luxury = 2089425357,
	Classic = 2089389319,
}
-- Money for Robux, can be bought again and again: Developer Products
-- (create.roblox.com -> your experience -> Monetization -> Developer Products).
-- id = the product id (0 = not created yet, not shown), cash = € the player gets,
-- robux = shown until Roblox reports the real price.
Config.MoneyProducts = {
	{ id = 3731400455, cash = 18000, robux = 199 },
	{ id = 3731400781, cash = 50000, robux = 299 },
	{ id = 3731401194, cash = 67911, robux = 399 },
	{ id = 3731402264, cash = 72000, robux = 432 },
	{ id = 3731402761, cash = 100000, robux = 572 },
	{ id = 3731404147, cash = 200000, robux = 1000 },
	{ id = 3731404504, cash = 500000, robux = 2000 },
	{ id = 3731407305, cash = 1000000, robux = 3723 },
	{ id = 3731407695, cash = 3000000, robux = 5723 },
	{ id = 3731408497, cash = 5000000, robux = 7273 },
}

Config.GamepassRobux = {
	Electric = 299,
	Hypercar = 799,
	Offroad = 249,
	Luxury = 399,
	Classic = 199,
}

-- Audio asset IDs (0 = none yet). Uploaded later via Open Cloud.
Config.Sounds = {
	Martinshorn = 0,
	NvdrBoot = 0,
	Ringtone = 0,
	Notification = 0,
}

-- Emergency calls
Config.CallCooldown = 120 -- seconds a caller must wait between calls
Config.CallArriveDistance = 40 -- studs from the caller's location to complete a call
Config.CallMinTravel = 120 -- responder must have been this far away when accepting
Config.CallXP = 50
Config.CallBonus = 150 -- € bonus for completing a call

-- World
Config.DayLengthMinutes = 48 -- real minutes per in-game day

-- DataStores (change the suffix to wipe all data)
Config.DataStoreName = "DortmundRP_Players_v1"

return Config
