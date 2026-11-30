--!strict
-- ❄️ Snow on the map (Config.SnowCover): the numbers shared by the server (SnowService:
-- how much snow lies, the Streudienst trucks) and the clients (Controllers/SnowCover:
-- painting it near you).

local Snow = {}

Snow.BUILD_SECONDS = 180 -- from nothing to full cover while it snows
Snow.MELT_SECONDS = 600 -- from full to nothing when it has stopped
Snow.REGROW = 240 -- a salted road is fully white again after this (while snow lies)
Snow.SALT_RADIUS = 14 -- road pieces this close to a truck get salted
Snow.TRUCK_SPEED = 38 -- studs per second (about 40 km/h)
Snow.TRUCKS = 4 -- Streudienst trucks per server
Snow.COLOR = Color3.fromRGB(240, 244, 250)

function Snow.NextCover(cover: number, snowing: boolean, dt: number): number
	if snowing then
		return math.min(1, cover + dt / Snow.BUILD_SECONDS)
	end
	return math.max(0, cover - dt / Snow.MELT_SECONDS)
end

-- how white a road piece is: the snow cover, less where the Streudienst salted it
function Snow.RoadCover(cover: number, salted: number?, now: number): number
	if not salted then
		return cover
	end
	local back = math.clamp((now - salted) / Snow.REGROW, 0, 1)
	return cover * back
end

return Snow
