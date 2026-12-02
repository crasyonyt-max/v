--!strict
-- 🎅 Santa's flight (Config.SantaEvent, testing server first; only in the Advent season):
-- about every 30 minutes Santa flies his sleigh with the reindeer over Dortmund and
-- drops 20–50 presents per server. They float down on little parachutes onto streets
-- and parks; whoever gets there first opens one (random reward). Unopened presents
-- disappear after 10 minutes. AA can also send him right away (Admin app).

local Santa = {}

Santa.MIN, Santa.MAX = 20, 50 -- presents per flight (per server)
Santa.EVERY = { 25 * 60, 35 * 60 } -- seconds between flights
Santa.TEST_EVERY = { 5 * 60, 7 * 60 } -- on the testing server (to test it)
Santa.FIRST = 4 * 60 -- the first flight after a server starts
Santa.ALTITUDE = 220 -- studs above the ground
Santa.SPEED = 160 -- studs per second
Santa.FALL_SECONDS = 6 -- a present floats down this long
Santa.LIFETIME = 10 * 60 -- unopened presents disappear after this

-- what's inside a present: { kind, weight, min, max } (cash €, xp, item, jackpot €)
Santa.Rewards = {
	{ kind = "cash", weight = 55, min = 500, max = 3000 },
	{ kind = "xp", weight = 25, min = 150, max = 1000 },
	{ kind = "item", weight = 15 },
	{ kind = "jackpot", weight = 5, min = 10000, max = 10000 },
}
Santa.ITEMS = { "lebkuchenherz", "gebrannte_mandeln", "kinderpunsch", "kakao", "crepe", "schmalzkuchen" }

-- picks a reward with `roll` in [0, 1) and `pick(min, max)` for the amount
function Santa.Pick(roll: number, pick: (number, number) -> number): (string, any)
	local total = 0
	for _, r in Santa.Rewards do
		total += r.weight
	end
	local at = roll * total
	for _, r in Santa.Rewards do
		at -= r.weight
		if at < 0 then
			if r.kind == "item" then
				return "item", Santa.ITEMS[pick(1, #Santa.ITEMS)]
			end
			return r.kind, pick(r.min :: number, r.max :: number)
		end
	end
	local last = Santa.Rewards[1]
	return last.kind, pick(last.min :: number, last.max :: number)
end

return Santa
