--!strict
-- ❄️ Snow on the map (Config.SnowCover): the numbers shared by the server (SnowService:
-- how deep the snow is, the Streudienst trucks, cars stuck in deep snow) and the clients
-- (Controllers/SnowCover: painting it near you).
--
-- Depth in cm (workspace attribute "SnowDepth"): grows while it snows, melts slowly.
-- A spot that was salted (attribute "Salted" = server time, by the Streudienst or with
-- Streusalz) starts again at 0 cm and only has the snow that fell since then.
-- Deeper than STUCK_CM: cars can't drive there (the Streudienst trucks can).

local Snow = {}

Snow.FALL_CM_PER_MIN = 1.5 -- while it snows: 30 cm after 20 minutes of snow
Snow.MELT_CM_PER_MIN = 1 -- when it has stopped
Snow.MAX_CM = 50
Snow.WHITE_CM = 5 -- from this depth on the ground looks fully white (after ~3 min)
Snow.STUCK_CM = 30 -- deeper than this: cars get stuck
Snow.SALT_RADIUS = 14 -- road pieces this close to a truck get salted
Snow.TRUCK_SPEED = 38 -- studs per second (about 40 km/h)
Snow.TRUCKS = 4 -- Streudienst trucks per server
Snow.COLOR = Color3.fromRGB(240, 244, 250)

function Snow.NextDepth(depth: number, snowing: boolean, dt: number): number
	if snowing then
		return math.min(Snow.MAX_CM, depth + dt / 60 * Snow.FALL_CM_PER_MIN)
	end
	return math.max(0, depth - dt / 60 * Snow.MELT_CM_PER_MIN)
end

-- the depth on one spot: everywhere the same, except where it was salted
function Snow.LocalDepth(depth: number, salted: number?, now: number): number
	if not salted then
		return depth
	end
	local fallen = math.max(0, now - salted) / 60 * Snow.FALL_CM_PER_MIN
	return math.min(depth, fallen)
end

-- how white a spot looks (0..1)
function Snow.Cover(localDepth: number): number
	return math.clamp(localDepth / Snow.WHITE_CM, 0, 1)
end

function Snow.Stuck(localDepth: number): boolean
	return localDepth > Snow.STUCK_CM
end

return Snow
