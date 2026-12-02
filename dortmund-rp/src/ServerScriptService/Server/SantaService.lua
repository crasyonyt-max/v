--!strict
-- 🎅 Santa's flight (Config.SantaEvent, "test" = testing server first; rules in
-- Shared/Santa): during the Advent season Santa flies his sleigh with 4 reindeer (Rudolph
-- in front) over the city about every 30 minutes and drops 20–50 presents per server.
-- They float down on parachutes onto streets and parks; the first player there opens
-- one for a random reward. AA can send him right away ("aa_santa" in the Admin app).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Advent = require(ReplicatedStorage.Shared.Advent)
local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Locale = require(ReplicatedStorage.Shared.Locale)
local Santa = require(ReplicatedStorage.Shared.Santa)
local Economy = require(script.Parent.EconomyService)
local GameLog = require(script.Parent.GameLog)
local Remotes = require(script.Parent.Remotes)
local StoreService = require(script.Parent.StoreService)
local XPService = require(script.Parent.XPService)

local SantaService = {}

local rng = Random.new()
local flying = false
local stopFlight = false -- set by SantaService.Stop: the sleigh leaves at once
local presents: { [Model]: number } = {} -- present -> disappears at (os.time)

local function on(): boolean
	return Config.On(Config.SantaEvent) and Advent.Season(nil, Config.Testing)
end

local function folder(): Folder
	local f = Workspace:FindFirstChild("SantaPresents")
	if not f then
		f = Instance.new("Folder")
		f.Name = "SantaPresents"
		f.Parent = Workspace
	end
	return f :: Folder
end

-- Models ----------------------------------------------------------------------------------

local function part(
	m: Model,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?
): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = m
	return p
end

local RED = Color3.fromRGB(190, 20, 30)
local WHITE = Color3.fromRGB(250, 250, 250)
local GOLD = Color3.fromRGB(240, 190, 60)
local BROWN = Color3.fromRGB(120, 80, 45)
local BALL = Enum.PartType.Ball

-- the sleigh, Santa and the reindeer; front = -Z, built around the origin
function SantaService.BuildSleigh(): Model
	local m = Instance.new("Model")
	m.Name = "Weihnachtsmann"
	local o = CFrame.new()
	-- sleigh: red body, gold runners curling up at the front
	local body = part(m, "Sleigh", Vector3.new(7, 4, 12), o * CFrame.new(0, 3, 0), RED, Enum.Material.SmoothPlastic)
	m.PrimaryPart = body
	part(m, "Back", Vector3.new(7, 4, 1.4), o * CFrame.new(0, 6, 5.4), RED)
	part(m, "Trim", Vector3.new(7.2, 0.6, 12.2), o * CFrame.new(0, 5, 0), GOLD, Enum.Material.Metal)
	for _, x in { -3.2, 3.2 } do
		part(m, "Runner", Vector3.new(0.5, 0.5, 14), o * CFrame.new(x, 0.3, -0.5), GOLD, Enum.Material.Metal)
		part(m, "RunnerCurl", Vector3.new(0.5, 3, 0.5), o * CFrame.new(x, 1.5, -7.4), GOLD, Enum.Material.Metal)
	end
	-- the sack full of presents
	part(m, "Sack", Vector3.new(5, 5, 5), o * CFrame.new(0, 7, 3), BROWN, Enum.Material.Fabric, BALL)
	for i, c in { Color3.fromRGB(30, 90, 170), Color3.fromRGB(40, 140, 70), GOLD } do
		part(m, "Present", Vector3.new(1.6, 1.6, 1.6), o * CFrame.new(-2 + i * 1.1, 9.2, 3), c)
	end
	-- Santa: red coat, belt, white beard, face, hat with pompom
	part(m, "Coat", Vector3.new(3.4, 3.6, 2.6), o * CFrame.new(0, 6.8, -1), RED, Enum.Material.Fabric)
	part(m, "Belt", Vector3.new(3.5, 0.6, 2.7), o * CFrame.new(0, 6.2, -1), Color3.fromRGB(25, 25, 25))
	part(m, "Face", Vector3.new(2.2, 2.2, 2.2), o * CFrame.new(0, 9.5, -1), Color3.fromRGB(255, 205, 170), nil, BALL)
	part(m, "Beard", Vector3.new(2.4, 2, 1.2), o * CFrame.new(0, 8.8, -1.9), WHITE, Enum.Material.Fabric, BALL)
	part(m, "HatRim", Vector3.new(2.6, 0.6, 2.6), o * CFrame.new(0, 10.5, -1), WHITE, Enum.Material.Fabric)
	part(m, "Hat", Vector3.new(2, 2, 2), o * CFrame.new(0, 11.5, -0.6), RED, Enum.Material.Fabric)
	part(m, "Pompom", Vector3.new(0.8, 0.8, 0.8), o * CFrame.new(0, 12.4, 0.2), WHITE, Enum.Material.Fabric, BALL)
	-- reins and 4 reindeer in 2 pairs, Rudolph alone in front
	local deer = {
		{ x = -2.2, z = -15 },
		{ x = 2.2, z = -15 },
		{ x = -2.2, z = -22 },
		{ x = 2.2, z = -22 },
		{ x = 0, z = -29, rudolph = true },
	}
	for _, d in deer do
		local c = o * CFrame.new(d.x, 3, d.z)
		part(m, "Deer", Vector3.new(1.8, 2, 4.5), c, BROWN, Enum.Material.Fabric)
		part(m, "DeerHead", Vector3.new(1.4, 1.4, 1.8), c * CFrame.new(0, 1.8, -2.6), BROWN, Enum.Material.Fabric)
		for _, s in { -1, 1 } do
			part(
				m,
				"Antler",
				Vector3.new(0.25, 1.6, 0.25),
				c * CFrame.new(s * 0.6, 3.1, -2.4) * CFrame.Angles(0, 0, -s * 0.4),
				Color3.fromRGB(90, 60, 35)
			)
		end
		for _, lx in { -0.6, 0.6 } do
			for _, lz in { -1.6, 1.6 } do
				part(
					m,
					"Leg",
					Vector3.new(0.4, 2, 0.4),
					c * CFrame.new(lx, -1.8, lz) * CFrame.Angles(lz > 0 and 0.4 or -0.4, 0, 0),
					Color3.fromRGB(90, 60, 35)
				)
			end
		end
		if d.rudolph then
			local nose = part(
				m,
				"Nose",
				Vector3.new(0.6, 0.6, 0.6),
				c * CFrame.new(0, 1.7, -3.6),
				Color3.fromRGB(255, 30, 30),
				Enum.Material.Neon,
				BALL
			)
			local l = Instance.new("PointLight")
			l.Color = Color3.fromRGB(255, 40, 40)
			l.Range = 30
			l.Brightness = 4
			l.Parent = nose
		end
	end
	part(m, "Reins", Vector3.new(0.15, 0.15, 24), o * CFrame.new(0, 5, -14), GOLD, Enum.Material.Metal)
	-- sparkles behind the sleigh, a warm light on Santa
	local trail = part(m, "Sparkles", Vector3.new(1, 1, 1), o * CFrame.new(0, 2, 8), GOLD, Enum.Material.Neon)
	trail.Transparency = 1
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(GOLD, WHITE)
	e.LightEmission = 1
	e.Size = NumberSequence.new(1.6, 0)
	e.Lifetime = NumberRange.new(1.5, 2.5)
	e.Rate = 80
	e.Speed = NumberRange.new(1, 3)
	e.SpreadAngle = Vector2.new(30, 30)
	e.Parent = trail
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 220, 160)
	glow.Range = 40
	glow.Brightness = 2
	glow.Parent = body
	-- a name tag that can be seen from far away
	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.fromOffset(220, 50)
	tag.StudsOffset = Vector3.new(0, 16, 0)
	tag.AlwaysOnTop = true
	tag.MaxDistance = 2500
	tag.Parent = body
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBlack
	t.TextScaled = true
	t.TextColor3 = WHITE
	t.TextStrokeTransparency = 0.3
	t.Text = "🎅 HO HO HO!"
	t.Parent = tag

	-- ✨ crazy effects --------------------------------------------------------------
	-- a rainbow trail from both runners
	local rainbow = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 60, 60)),
		ColorSequenceKeypoint.new(0.2, Color3.fromRGB(255, 170, 40)),
		ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 240, 60)),
		ColorSequenceKeypoint.new(0.6, Color3.fromRGB(60, 220, 90)),
		ColorSequenceKeypoint.new(0.8, Color3.fromRGB(60, 140, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 80, 255)),
	})
	for _, x in { -3.2, 3.2 } do
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(x, -2.4, 6)
		a0.Parent = body
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(x, -1.2, 6)
		a1.Parent = body
		local tr = Instance.new("Trail")
		tr.Attachment0 = a0
		tr.Attachment1 = a1
		tr.Color = rainbow
		tr.LightEmission = 1
		tr.Lifetime = 3.5
		tr.MinLength = 0.5
		tr.WidthScale = NumberSequence.new(1, 0)
		tr.Transparency = NumberSequence.new(0.1, 1)
		tr.FaceCamera = true
		tr.Parent = body
	end
	-- coloured stars and snowflakes around the sleigh
	local stars = Instance.new("ParticleEmitter")
	stars.Name = "Stars"
	stars.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	stars.Color = rainbow
	stars.LightEmission = 1
	stars.Size = NumberSequence.new(2.4, 0)
	stars.Lifetime = NumberRange.new(1, 2)
	stars.Rate = 60
	stars.Speed = NumberRange.new(4, 10)
	stars.SpreadAngle = Vector2.new(180, 180)
	stars.Rotation = NumberRange.new(0, 360)
	stars.RotSpeed = NumberRange.new(-200, 200)
	stars.Parent = trail
	local snow = Instance.new("ParticleEmitter")
	snow.Name = "Snow"
	snow.Color = ColorSequence.new(WHITE)
	snow.LightEmission = 0.4
	snow.Size = NumberSequence.new(0.5)
	snow.Lifetime = NumberRange.new(3, 5)
	snow.Rate = 50
	snow.Speed = NumberRange.new(2, 6)
	snow.Acceleration = Vector3.new(0, -8, 0)
	snow.SpreadAngle = Vector2.new(60, 60)
	snow.Parent = trail
	-- blinking light bulbs along the sleigh (they change colour in flight)
	for k = 0, 9 do
		local z = -5.5 + k * 1.2
		for _, x in { -3.6, 3.6 } do
			local b =
				part(m, "Bulb", Vector3.new(0.5, 0.5, 0.5), o * CFrame.new(x, 5.2, z), GOLD, Enum.Material.Neon, BALL)
			b:SetAttribute("Blink", k)
		end
	end
	-- the speech bubble ("HO HO HOOO!"), shown from time to time
	local speech = Instance.new("BillboardGui")
	speech.Name = "Speech"
	speech.Size = UDim2.fromOffset(300, 80)
	speech.StudsOffset = Vector3.new(0, 26, 0)
	speech.AlwaysOnTop = true
	speech.MaxDistance = 3000
	speech.Enabled = false
	speech.Parent = body
	local bubble = Instance.new("TextLabel")
	bubble.Name = "Bubble"
	bubble.AnchorPoint = Vector2.new(0.5, 0.5)
	bubble.Position = UDim2.fromScale(0.5, 0.5)
	bubble.Size = UDim2.fromScale(1, 1)
	bubble.BackgroundColor3 = WHITE
	bubble.Font = Enum.Font.GothamBlack
	bubble.TextScaled = true
	bubble.TextColor3 = RED
	bubble.Text = "HO HO HOOO! 🎅"
	bubble.Parent = speech
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.4, 0)
	corner.Parent = bubble
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.06, 0)
	pad.PaddingRight = UDim.new(0.06, 0)
	pad.PaddingTop = UDim.new(0.12, 0)
	pad.PaddingBottom = UDim.new(0.12, 0)
	pad.Parent = bubble
	local scale = Instance.new("UIScale")
	scale.Parent = bubble
	return m
end

-- 🎆 a firework burst at `pos` in random colours
local FIREWORK = {
	Color3.fromRGB(255, 60, 60),
	Color3.fromRGB(255, 210, 60),
	Color3.fromRGB(60, 220, 90),
	Color3.fromRGB(60, 160, 255),
	Color3.fromRGB(220, 90, 255),
	Color3.fromRGB(255, 255, 255),
}
function SantaService.Firework(pos: Vector3)
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.CFrame = CFrame.new(pos)
	local c1 = FIREWORK[rng:NextInteger(1, #FIREWORK)]
	local c2 = FIREWORK[rng:NextInteger(1, #FIREWORK)]
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(c1, c2)
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(1.4, 2.2)
	e.Speed = NumberRange.new(40, 70)
	e.Drag = 2
	e.Acceleration = Vector3.new(0, -14, 0)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 0
	e.Parent = holder
	local light = Instance.new("PointLight")
	light.Color = c1
	light.Range = 90
	light.Brightness = 8
	light.Parent = holder
	holder.Parent = Workspace
	e:Emit(160)
	TweenService:Create(light, TweenInfo.new(1.5), { Brightness = 0 }):Play()
	task.delay(3, function()
		holder:Destroy()
	end)
end

-- a burst + a shock ring where a present lands
local function landingFx(pos: Vector3)
	local ring = Instance.new("Part")
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.Neon
	ring.Color = GOLD
	ring.Transparency = 0.2
	ring.Size = Vector3.new(0.2, 2, 2)
	ring.CFrame = CFrame.new(pos + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	ring.Parent = Workspace
	TweenService
		:Create(ring, TweenInfo.new(0.8, Enum.EasingStyle.Quad), { Size = Vector3.new(0.2, 26, 26), Transparency = 1 })
		:Play()
	task.delay(0.9, function()
		ring:Destroy()
	end)
	SantaService.Firework(pos + Vector3.new(0, 4, 0))
end

-- a present: box + ribbon + bow; pivot = bottom centre
function SantaService.BuildPresent(): Model
	local m = Instance.new("Model")
	m.Name = "Geschenk"
	local colors = {
		Color3.fromRGB(200, 30, 40),
		Color3.fromRGB(30, 90, 170),
		Color3.fromRGB(40, 140, 70),
		Color3.fromRGB(150, 60, 180),
		GOLD,
	}
	local c = colors[rng:NextInteger(1, #colors)]
	local box = part(m, "Box", Vector3.new(2.4, 2.4, 2.4), CFrame.new(0, 1.2, 0), c)
	box.CanQuery = true
	m.PrimaryPart = box
	local ribbon = if c == GOLD then RED else GOLD
	part(m, "RibbonA", Vector3.new(2.45, 2.45, 0.5), CFrame.new(0, 1.2, 0), ribbon)
	part(m, "RibbonB", Vector3.new(0.5, 2.45, 2.45), CFrame.new(0, 1.2, 0), ribbon)
	for _, s in { -1, 1 } do
		part(
			m,
			"Bow",
			Vector3.new(0.9, 0.6, 0.6),
			CFrame.new(s * 0.45, 2.65, 0) * CFrame.Angles(0, 0, s * 0.5),
			ribbon,
			nil,
			BALL
		)
	end
	return m
end

-- Presents --------------------------------------------------------------------------------

local function move(m: Model, cf: CFrame)
	local base = m.PrimaryPart :: BasePart
	local rel: { [BasePart]: CFrame } = {}
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			rel[p] = base.CFrame:ToObjectSpace(p.CFrame)
		end
	end
	for p, r in rel do
		p.CFrame = cf * r
	end
end

local function open(player: Player, present: Model)
	if presents[present] == nil or present:GetAttribute("Opened") then
		return
	end
	present:SetAttribute("Opened", true)
	presents[present] = nil
	local kind, value = Santa.Pick(rng:NextNumber(), function(a, b)
		return rng:NextInteger(a, b)
	end)
	local text = ""
	if kind == "item" then
		local it = Items.ById[value]
		if it and StoreService.Give(player, value) then
			text = it.name
		else
			kind, value = "cash", 1000 -- bag full: cash instead
		end
	end
	if kind == "cash" or kind == "jackpot" then
		Economy.Add(player, value, "Geschenk vom Weihnachtsmann")
		text = Locale.Euro(value) .. (if kind == "jackpot" then " 🌟" else "")
	elseif kind == "xp" then
		XPService.Add(player, nil, value, "Geschenk vom Weihnachtsmann")
		text = value .. " XP"
	end
	Remotes.Push(player, "Notify", { key = "santa_opened", args = { text } })
	if kind == "jackpot" then
		Remotes.PushAll("Notify", { key = "santa_jackpot", args = { player.DisplayName, text } })
	end
	GameLog.Add("money", player, ("santa present: %s %s"):format(kind, tostring(value)))
	-- a little burst, then it's gone
	local box = present.PrimaryPart
	if box then
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(GOLD, WHITE)
		e.LightEmission = 1
		e.Size = NumberSequence.new(1, 0)
		e.Lifetime = NumberRange.new(0.6, 1)
		e.Speed = NumberRange.new(8, 14)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Rate = 0
		e.Parent = box
		e:Emit(60)
	end
	for _, p in present:GetDescendants() do
		if p:IsA("BasePart") and p.Name ~= "Box" then
			p.Transparency = 1
		end
	end
	task.delay(1.2, function()
		present:Destroy()
	end)
end

-- drops a present from `from` down to `ground`, with a parachute
local function drop(from: Vector3, ground: Vector3)
	local m = SantaService.BuildPresent()
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	m.Parent = folder()
	move(m, CFrame.new(from))
	local box = m.PrimaryPart :: BasePart
	local chute = part(
		m,
		"Parachute",
		Vector3.new(1, 6, 6),
		CFrame.new(from + Vector3.new(0, 7, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		WHITE,
		Enum.Material.Fabric,
		Enum.PartType.Cylinder
	)
	chute.Transparency = 0.1
	-- fall: move the whole present step by step (anchored, no physics)
	task.spawn(function()
		local t0 = os.clock()
		while true do
			local f = math.min(1, (os.clock() - t0) / Santa.FALL_SECONDS)
			local pos = from:Lerp(ground, f)
			local sway = math.sin(f * 12) * 2 * (1 - f)
			move(m, CFrame.new(pos + Vector3.new(sway, 0, 0)))
			if f >= 1 then
				break
			end
			task.wait()
		end
		chute:Destroy()
		landingFx(ground)
		-- landed: a light beam and the prompt
		local beam = part(
			m,
			"Beam",
			Vector3.new(0.5, 80, 0.5),
			CFrame.new(ground + Vector3.new(0, 40, 0)),
			GOLD,
			Enum.Material.Neon
		)
		beam.Transparency = 0.55
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Geschenk öffnen"
		prompt.ObjectText = "🎁 vom Weihnachtsmann"
		prompt.HoldDuration = 0.4
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.Parent = box
		prompt.Triggered:Connect(function(player)
			open(player, m)
		end)
		presents[m] = os.time() + Santa.LIFETIME
	end)
end

-- Flight ----------------------------------------------------------------------------------

-- where the presents land: a street or a park near (x, z)
local spotParams: RaycastParams? = nil
function SantaService.SpotNear(x: number, z: number, radius: number): Vector3?
	local city = Workspace:FindFirstChild("City")
	if not city then
		return nil
	end
	local roads, walks, areas =
		city:FindFirstChild("Roads"), city:FindFirstChild("Pavements"), city:FindFirstChild("Areas")
	local list = {}
	for _, f in { roads, walks, areas, city:FindFirstChild("Buildings") } do
		if f then
			table.insert(list, f)
		end
	end
	if not spotParams then
		local r = RaycastParams.new()
		r.FilterType = Enum.RaycastFilterType.Include
		spotParams = r
	end
	local params = spotParams :: RaycastParams
	params.FilterDescendantsInstances = list
	for _ = 1, 14 do
		local px, pz = x + rng:NextNumber(-radius, radius), z + rng:NextNumber(-radius, radius)
		local hit = Workspace:Raycast(Vector3.new(px, 1500, pz), Vector3.new(0, -3000, 0), params)
		local inst = hit and hit.Instance
		if inst and hit.Normal.Y > 0.8 then
			local street = (roads and inst:IsDescendantOf(roads)) or (walks and inst:IsDescendantOf(walks))
			local park = areas and inst:IsDescendantOf(areas) and inst.Material == Enum.Material.Grass
			if street or park then
				return hit.Position
			end
		end
	end
	return nil
end

-- Santa flies once in a straight line over the city now (false: already flying / no spots)
function SantaService.Fly(): boolean
	if flying then
		return false
	end
	local Locations = require(ReplicatedStorage.Shared.Locations) :: any
	local b = Locations.Bounds
	local center = Vector3.new(
		rng:NextNumber(b[1] + (b[3] - b[1]) * 0.3, b[3] - (b[3] - b[1]) * 0.3),
		0,
		rng:NextNumber(b[2] + (b[4] - b[2]) * 0.3, b[4] - (b[4] - b[2]) * 0.3)
	)
	local a = rng:NextNumber(0, math.pi * 2)
	local dir = Vector3.new(math.cos(a), 0, math.sin(a))
	local side = Vector3.new(-dir.Z, 0, dir.X)
	local half = math.min(b[3] - b[1], b[4] - b[2]) * 0.45 -- the line over the city
	-- 20–50 landing spots spread along the line (up to 450 studs to the side)
	local want = rng:NextInteger(Santa.MIN, Santa.MAX)
	local landing: { { pos: Vector3, t: number } } = {}
	for k = 1, want do
		local t = -half + (k - 0.5) / want * half * 2
		local p = center + dir * t + side * rng:NextNumber(-450, 450)
		local spot = SantaService.SpotNear(p.X, p.Z, 120)
		if spot then
			table.insert(landing, { pos = spot, t = (spot - center):Dot(dir) })
		end
	end
	if #landing == 0 then
		return false
	end
	table.sort(landing, function(x, y)
		return x.t < y.t
	end)
	flying = true
	local y = 0
	for _, l in landing do
		y = math.max(y, l.pos.Y)
	end
	y += Santa.ALTITUDE
	local from = center - dir * (half + 1200) + Vector3.new(0, y, 0)
	local to = center + dir * (half + 1200) + Vector3.new(0, y, 0)

	local sleigh = SantaService.BuildSleigh()
	sleigh.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	-- one anchored part (the sleigh body) carries everything: the rest is welded to it,
	-- so only one part moves every frame (smooth, little network traffic)
	local root = sleigh.PrimaryPart :: BasePart
	local rootRel = root.CFrame -- built at the origin
	for _, p in sleigh:GetDescendants() do
		if p:IsA("BasePart") and p ~= root then
			p.Anchored = false
			p.Massless = true
			local w = Instance.new("WeldConstraint")
			w.Part0 = root
			w.Part1 = p
			w.Parent = p
		end
	end
	sleigh.Parent = Workspace
	Remotes.PushAll("Notify", { key = "santa_coming", args = { #landing } })

	task.spawn(function()
		local length = (to - from).Magnitude
		local travelled, bob, nextDrop = 0, 0, 1
		local body = sleigh.PrimaryPart :: BasePart
		local speech = body:FindFirstChild("Speech") :: BillboardGui
		local bubble = speech and speech:FindFirstChild("Bubble") :: TextLabel
		local bubbleScale = bubble and bubble:FindFirstChildOfClass("UIScale")
		local bulbs = {}
		for _, p in sleigh:GetChildren() do
			if p.Name == "Bulb" and p:IsA("BasePart") then
				table.insert(bulbs, p)
			end
		end
		local nextBlink, nextFirework, nextHo = 0, 2, 1.5
		local HO = { "HO HO HOOO! 🎅", "HO HO HOOO!!", "🎁 HO HO HOOO! 🎁", "Frohe Weihnachten! HO HO HOOO!" }
		stopFlight = false
		while travelled < length and not stopFlight do
			local dt = RunService.Heartbeat:Wait()
			travelled += Santa.SPEED * dt
			bob += dt
			local pos = from + (to - from).Unit * math.min(travelled, length)
			local cf = CFrame.lookAt(pos, pos + dir) * CFrame.new(0, math.sin(bob * 2) * 1.5, 0)
			root.CFrame = cf * rootRel
			-- ✨ blinking bulbs, fireworks, and Santa shouting from time to time
			if bob >= nextBlink then
				nextBlink = bob + 0.25
				for _, b in bulbs do
					b.Color =
						FIREWORK[(math.floor(bob * 4) + (b:GetAttribute("Blink") :: number? or 0)) % #FIREWORK + 1]
				end
			end
			if bob >= nextFirework then
				nextFirework = bob + rng:NextNumber(1.5, 3.5)
				SantaService.Firework(
					pos + Vector3.new(rng:NextNumber(-40, 40), rng:NextNumber(10, 40), rng:NextNumber(-40, 40))
				)
			end
			if speech and bubble and bubbleScale and bob >= nextHo then
				nextHo = bob + rng:NextNumber(6, 10)
				bubble.Text = HO[rng:NextInteger(1, #HO)]
				speech.Enabled = true
				bubbleScale.Scale = 0.2
				TweenService
					:Create(
						bubbleScale,
						TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
						{ Scale = 1 }
					)
					:Play()
				task.delay(2.6, function()
					if speech.Parent then
						speech.Enabled = false
					end
				end)
			end
			-- passing a spot: its present drops (and drifts to it on the way down)
			local along = (pos - center):Dot(dir)
			while nextDrop <= #landing and landing[nextDrop].t <= along do
				drop(pos - Vector3.new(0, 4, 0), landing[nextDrop].pos)
				nextDrop += 1
			end
		end
		sleigh:Destroy()
		flying = false
		stopFlight = false
		Remotes.PushAll("Notify", { key = "santa_gone" })
	end)
	return true
end

-- ends the flight right now (the presents that already fell stay); false if not flying
function SantaService.Stop(): boolean
	if not flying then
		return false
	end
	stopFlight = true
	return true
end

function SantaService.Start()
	if not Config.On(Config.SantaEvent) then
		return
	end
	-- the schedule: first flight a few minutes after the start, then every ~30 minutes
	task.spawn(function()
		task.wait(Santa.FIRST)
		while true do
			if on() and #Players:GetPlayers() > 0 then
				SantaService.Fly()
			end
			local range = if Config.Testing then Santa.TEST_EVERY else Santa.EVERY
			task.wait(rng:NextInteger(range[1], range[2]))
		end
	end)
	-- unopened presents disappear after a while
	task.spawn(function()
		while true do
			task.wait(15)
			local now = os.time()
			for m, t in presents do
				if now > t then
					presents[m] = nil
					m:Destroy()
				end
			end
		end
	end)
end

return SantaService
