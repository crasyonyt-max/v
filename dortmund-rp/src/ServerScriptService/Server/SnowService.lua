--!strict
-- ❄️ Snow on the map + 🚚 Streudienst (Config.SnowCover, "test" = testing server first):
--   * workspace attribute "SnowDepth" (cm, Shared/Snow): grows while it snows, melts
--     slowly afterwards; "SnowCover" (0..1) is how white it looks.
--   * cars in snow deeper than 30 cm can't drive (attribute "SnowStuck"). Clients paint the snow near them
--     (Controllers/SnowCover): ground, grass, pavements, roofs, trees and roads.
--   * Streudienst: NPC salt trucks drive the streets on their own while there is snow.
--     Every road piece they pass gets the attribute "Salted" (server time): there the
--     road is clear, and the snow that falls afterwards lies there again.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Snow = require(ReplicatedStorage.Shared.Snow)

local SnowService = {}

local function on(): boolean
	return Config.On(Config.SnowCover)
end

-- Road graph ---------------------------------------------------------------------------

export type Graph = {
	nodes: { Vector2 },
	adj: { [number]: { number } }, -- node -> neighbour nodes
	salted: { [string]: number }, -- "a:b" -> when an edge was last salted (pathing)
}

-- the types of roads the trucks drive (no service roads, no footways)
SnowService.DRIVE = {
	motorway = true,
	trunk = true,
	primary = true,
	secondary = true,
	tertiary = true,
	motorway_link = true,
	trunk_link = true,
	primary_link = true,
	secondary_link = true,
	tertiary_link = true,
	residential = true,
	unclassified = true,
	living_street = true,
}

-- builds the graph from road rows { type, width, oneway, crossing, x1, z1, x2, z2, ... }
function SnowService.BuildGraph(rows: { { number } }, roadTypes: { string }): Graph
	local nodes: { Vector2 } = {}
	local index: { [string]: number } = {}
	local adj: { [number]: { number } } = {}
	local function node(x: number, z: number): number
		local key = math.floor(x + 0.5) .. "," .. math.floor(z + 0.5)
		local i = index[key]
		if not i then
			table.insert(nodes, Vector2.new(x, z))
			i = #nodes
			index[key] = i
			adj[i] = {}
		end
		return i
	end
	local function link(a: number, b: number)
		if a ~= b and not table.find(adj[a], b) then
			table.insert(adj[a], b)
			table.insert(adj[b], a)
		end
	end
	for _, row in rows do
		if SnowService.DRIVE[roadTypes[row[1]]] then
			local prev: number? = nil
			for i = 5, #row - 1, 2 do
				local n = node(row[i], row[i + 1])
				if prev then
					link(prev, n)
				end
				prev = n
			end
		end
	end
	return { nodes = nodes, adj = adj, salted = {} }
end

local function edgeKey(a: number, b: number): string
	return if a < b then a .. ":" .. b else b .. ":" .. a
end

-- where to go from `at` (came from `from`): the neighbour whose road was salted longest
-- ago; never straight back unless it is a dead end
function SnowService.NextNode(g: Graph, at: number, from: number?, rng: Random): number?
	local best, bestT = nil, math.huge
	for _, n in g.adj[at] or {} do
		if n ~= from then
			local t = (g.salted[edgeKey(at, n)] or 0) + rng:NextNumber() * 5
			if t < bestT then
				best, bestT = n, t
			end
		end
	end
	return best or from
end

local function loadGraph(): Graph?
	local xl = Config.On(Config.BigMap) and ServerStorage:FindFirstChild("CityDataXL") ~= nil
	local folder = ServerStorage:FindFirstChild(if xl then "CityDataXL" else "CityData")
	local metaModule = ServerStorage:FindFirstChild(if xl then "CityMetaXL" else "CityMeta")
	if not folder or not metaModule then
		return nil
	end
	local meta = require(metaModule :: ModuleScript) :: any
	local rows = {}
	for _, m in folder:GetChildren() do
		if m:IsA("ModuleScript") then
			for _, r in (require(m) :: any).r do
				table.insert(rows, r)
			end
		end
	end
	return SnowService.BuildGraph(rows, meta.roadTypes)
end

-- Truck model ------------------------------------------------------------------------------

local ORANGE = Color3.fromRGB(245, 130, 20)

local function part(
	m: Model,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?
): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false -- it drives through, nobody gets stuck
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = m
	return p
end

-- front = -Z, pivot = on the road under the middle
function SnowService.BuildTruck(): Model
	local m = Instance.new("Model")
	m.Name = "Streudienst"
	local o = CFrame.new()
	local base = part(m, "Chassis", Vector3.new(8, 1.2, 26), o * CFrame.new(0, 2.2, 0), Color3.fromRGB(40, 40, 42))
	m.PrimaryPart = base
	-- cab
	part(m, "Cab", Vector3.new(8, 6, 7), o * CFrame.new(0, 5.8, -8.5), ORANGE)
	part(
		m,
		"Windshield",
		Vector3.new(7.4, 2.6, 0.2),
		o * CFrame.new(0, 7, -12.05),
		Color3.fromRGB(40, 60, 80),
		Enum.Material.Glass
	)
	-- salt body (hopper) with a stripe and the lettering
	local body = part(m, "Hopper", Vector3.new(8, 6, 15), o * CFrame.new(0, 5.8, 3), ORANGE)
	part(m, "Stripe", Vector3.new(8.05, 0.8, 15.05), o * CFrame.new(0, 4.2, 3), Color3.fromRGB(240, 240, 240))
	for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
		local g = Instance.new("SurfaceGui")
		g.Face = face
		g.CanvasSize = Vector2.new(300, 120)
		g.Parent = body
		local l = Instance.new("TextLabel")
		l.Size = UDim2.fromScale(1, 1)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.GothamBlack
		l.TextScaled = true
		l.TextColor3 = Color3.fromRGB(30, 30, 30)
		l.Text = "STREUDIENST"
		l.Parent = g
	end
	-- plough in front, spreader at the back
	part(
		m,
		"Plough",
		Vector3.new(11, 2.6, 0.8),
		o * CFrame.new(0, 1.6, -14) * CFrame.Angles(0, math.rad(12), 0),
		Color3.fromRGB(250, 200, 0),
		Enum.Material.Metal
	)
	local spreader = part(
		m,
		"Spreader",
		Vector3.new(2.4, 0.6, 2.4),
		o * CFrame.new(0, 2.2, 13.6),
		Color3.fromRGB(60, 60, 60),
		Enum.Material.Metal
	)
	local salt = Instance.new("ParticleEmitter")
	salt.Name = "Salt"
	salt.Color = ColorSequence.new(Color3.fromRGB(240, 240, 240))
	salt.Size = NumberSequence.new(0.25)
	salt.Lifetime = NumberRange.new(0.5, 0.9)
	salt.Rate = 60
	salt.Speed = NumberRange.new(6, 10)
	salt.SpreadAngle = Vector2.new(70, 70)
	salt.EmissionDirection = Enum.NormalId.Bottom
	salt.Acceleration = Vector3.new(0, -30, 0)
	salt.Parent = spreader
	-- wheels
	for _, z in { -8.5, 6, 10 } do
		for _, x in { -4.2, 4.2 } do
			local w = part(
				m,
				"Wheel",
				Vector3.new(1.2, 3.2, 3.2),
				o * CFrame.new(x, 1.6, z) * CFrame.Angles(0, 0, math.pi / 2),
				Color3.fromRGB(25, 25, 25)
			)
			w.Shape = Enum.PartType.Cylinder
		end
	end
	-- orange beacons on the cab roof
	for _, x in { -2.8, 2.8 } do
		local b = part(m, "Beacon", Vector3.new(1, 0.8, 1), o * CFrame.new(x, 9.2, -8.5), ORANGE, Enum.Material.Neon)
		local light = Instance.new("PointLight")
		light.Color = ORANGE
		light.Range = 22
		light.Brightness = 2
		light.Parent = b
	end
	return m
end

-- every part's place relative to the truck's pivot (the road under its middle: the
-- truck is built at the origin), to move it without physics
local function offsets(m: Model): { [BasePart]: CFrame }
	local out = {}
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			out[p] = p.CFrame
		end
	end
	return out
end

-- Trucks ----------------------------------------------------------------------------------

type Truck = {
	model: Model,
	parts: { [BasePart]: CFrame },
	from: number,
	to: number,
	t: number,
	y: number,
}

local trucks: { Truck } = {}
local graph: Graph? = nil
local rng = Random.new()

local CityBuilder = require(script.Parent.CityBuilder)

local function spawnTruck(g: Graph)
	-- start on a random junction (a node with 3+ roads), so it doesn't sit in a dead end
	local start = 1
	for _ = 1, 50 do
		local n = rng:NextInteger(1, #g.nodes)
		if #(g.adj[n] or {}) >= 3 then
			start = n
			break
		end
	end
	local nextNode = SnowService.NextNode(g, start, nil, rng)
	if not nextNode then
		return
	end
	local m = SnowService.BuildTruck()
	local folder = Workspace:FindFirstChild("Streudienst") or Instance.new("Folder")
	folder.Name = "Streudienst"
	folder.Parent = Workspace
	m.Parent = folder
	local at = g.nodes[start]
	local y = CityBuilder.GroundY(at.X, at.Y) -- the city is flat: the road's height
	table.insert(trucks, { model = m, parts = offsets(m), from = start, to = nextNode, t = 0, y = y })
end

local function place(tr: Truck, cf: CFrame)
	for p, off in tr.parts do
		p.CFrame = cf * off
	end
end

local overlap: OverlapParams? = nil

local function saltAt(pos: Vector3)
	local city = Workspace:FindFirstChild("City")
	local roads = city and city:FindFirstChild("Roads")
	if not roads then
		return
	end
	if not overlap then
		local o = OverlapParams.new()
		o.FilterType = Enum.RaycastFilterType.Include
		overlap = o
	end
	local params = overlap :: OverlapParams
	params.FilterDescendantsInstances = { roads }
	local now = Workspace:GetServerTimeNow()
	for _, p in Workspace:GetPartBoundsInRadius(pos, Snow.SALT_RADIUS, params) do
		p:SetAttribute("Salted", now)
	end
end

local saltAcc = 0
local function step(dt: number)
	local g = graph
	if not g then
		return
	end
	saltAcc += dt
	local doSalt = saltAcc >= 0.3
	if doSalt then
		saltAcc = 0
	end
	for _, tr in trucks do
		local a, b = g.nodes[tr.from], g.nodes[tr.to]
		local len = math.max((b - a).Magnitude, 0.01)
		tr.t += dt * Snow.TRUCK_SPEED / len
		while tr.t >= 1 do
			g.salted[edgeKey(tr.from, tr.to)] = os.clock()
			local nxt = SnowService.NextNode(g, tr.to, tr.from, rng) or tr.from
			tr.from, tr.to = tr.to, nxt
			tr.t -= 1
			a, b = g.nodes[tr.from], g.nodes[tr.to]
			len = math.max((b - a).Magnitude, 0.01)
		end
		local p = a:Lerp(b, tr.t)
		local pos = Vector3.new(p.X, tr.y, p.Y)
		local dir = Vector3.new(b.X - a.X, 0, b.Y - a.Y)
		if dir.Magnitude > 0.01 then
			place(tr, CFrame.lookAt(pos, pos + dir.Unit))
		end
		if doSalt then
			saltAt(pos)
		end
	end
end

-- the snow depth under a point (cm): the ground piece's "Salted" counts
local groundParams: RaycastParams? = nil
function SnowService.DepthAt(pos: Vector3, depth: number): number
	local folders = {}
	local city = Workspace:FindFirstChild("City")
	for _, name in { "Roads", "Pavements", "Areas", "Ground" } do
		local f = city and city:FindFirstChild(name)
		if f then
			table.insert(folders, f)
		end
	end
	local estate = Workspace:FindFirstChild("Wohngebiet")
	if estate then
		table.insert(folders, estate)
	end
	if not groundParams then
		local r = RaycastParams.new()
		r.FilterType = Enum.RaycastFilterType.Include
		groundParams = r
	end
	local params = groundParams :: RaycastParams
	params.FilterDescendantsInstances = folders
	local hit = Workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -14, 0), params)
	if not hit then
		return 0 -- not on the city ground (inside a building, on a bridge, ...)
	end
	local salted = hit.Instance:GetAttribute("Salted")
	return Snow.LocalDepth(depth, if typeof(salted) == "number" then salted else nil, Workspace:GetServerTimeNow())
end

-- cars in snow deeper than 30 cm can't drive (attribute "SnowStuck": no gas, like an
-- empty tank; braking and steering still work). The Streudienst trucks aren't cars.
local function checkCars(depth: number)
	local vehicles = Workspace:FindFirstChild("Vehicles")
	if not vehicles then
		return
	end
	for _, m in vehicles:GetChildren() do
		if m:IsA("Model") and m.PrimaryPart then
			local stuck = depth > Snow.STUCK_CM and Snow.Stuck(SnowService.DepthAt(m.PrimaryPart.Position, depth))
			if (m:GetAttribute("SnowStuck") == true) ~= stuck then
				m:SetAttribute("SnowStuck", if stuck then true else nil)
			end
		end
	end
end

function SnowService.Start()
	if not on() then
		return
	end
	Workspace:SetAttribute("SnowDepth", 0)
	Workspace:SetAttribute("SnowCover", 0)
	-- snow builds up while it snows, melts otherwise
	task.spawn(function()
		local depth = 0
		while true do
			local dt = task.wait(2)
			local snowing = Workspace:GetAttribute("Weather") == "Snow"
			depth = Snow.NextDepth(depth, snowing, dt)
			Workspace:SetAttribute("SnowDepth", math.floor(depth * 10 + 0.5) / 10)
			Workspace:SetAttribute("SnowCover", math.floor(Snow.Cover(depth) * 50 + 0.5) / 50)
			-- 🧊 after the snowfall, while snow still lies, unsalted roads freeze
			local icy = not snowing and depth > 0
			if (Workspace:GetAttribute("Ice") == true) ~= icy then
				Workspace:SetAttribute("Ice", if icy then true else nil)
			end
			checkCars(depth)
			-- the trucks come out when there is snow, and go home when it has melted
			if depth > 0.3 and #trucks == 0 and #Players:GetPlayers() > 0 then
				graph = graph or loadGraph()
				local g = graph
				if g and #g.nodes > 1 then
					for _ = 1, Snow.TRUCKS do
						spawnTruck(g)
					end
				end
			elseif depth <= 0 and #trucks > 0 then
				for _, tr in trucks do
					tr.model:Destroy()
				end
				trucks = {}
			end
		end
	end)
	RunService.Heartbeat:Connect(step)
end

return SnowService
