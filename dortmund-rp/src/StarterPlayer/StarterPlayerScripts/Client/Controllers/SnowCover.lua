--!strict
-- ❄️ Snow on the map (Config.SnowCover, testing server first): paints the snow that lies
-- (workspace attribute "SnowDepth", cm) onto the city near you: ground, grass,
-- pavements, flat roofs, tree crowns and roads. Roads the Streudienst salted (attribute
-- "Salted") are clear and slowly turn white again. Only here on your screen and only
-- near you; everything goes back to normal when the snow has melted.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Snow = require(ReplicatedStorage.Shared.Snow)

local SnowCover = {}

if not Config.On(Config.SnowCover) then
	return SnowCover
end

local RADIUS = 380 -- paint this far around you
local KEEP = 600 -- give the original look back beyond this

type Orig = { color: Color3, material: Enum.Material, kind: string, last: number }
local orig: { [BasePart]: Orig } = {}

-- what kind of surface a part is (nil = leave it alone)
local function kindOf(p: BasePart, folder: string): string?
	if p.Material == Enum.Material.Glass or p.Material == Enum.Material.Neon then
		return nil -- water, lights
	end
	if folder == "Estate" then
		return ESTATE_KIND[p.Name]
	elseif folder == "Roads" then
		return "road"
	elseif folder == "Buildings" then
		return if p.Material == Enum.Material.Slate then "roof" else nil
	elseif folder == "Trees" then
		return if p.Material == Enum.Material.LeafyGrass then "tree" else nil
	elseif folder == "Ground" or folder == "Areas" or folder == "Pavements" then
		return "ground"
	end
	return nil
end

-- the houses' area (Wohngebiet): no Streudienst there, so streets, driveways and paths
-- stay white unless someone uses Streusalz
local ESTATE_KIND = {
	Street = "road",
	MainStreet = "road",
	Driveway = "road",
	Path = "road",
	Terrace = "road",
	EstateGround = "ground",
	Lawn = "ground",
	Roof = "roof",
}

-- how white each kind gets at full cover, and from when it looks like snow
local AMOUNT = { ground = 0.95, roof = 1, tree = 0.55, road = 0.9 }

local function paint(p: BasePart, o: Orig, depth: number, now: number)
	-- salted (Streudienst or Streusalz): clear, then only the snow that fell since
	local salted = p:GetAttribute("Salted")
	local here = Snow.LocalDepth(depth, if typeof(salted) == "number" then salted else nil, now)
	local c = Snow.Cover(here) * (AMOUNT[o.kind] or 0)
	if math.abs(c - o.last) < 0.02 then
		return -- no visible change: leave it
	end
	o.last = c
	if c <= 0.01 then
		p.Color = o.color
		p.Material = o.material
		return
	end
	p.Color = o.color:Lerp(Snow.COLOR, c)
	p.Material = if c > 0.5 and o.kind ~= "tree" then Enum.Material.Snow else o.material
end

local function restore(p: BasePart)
	local o = orig[p]
	if o then
		p.Color = o.color
		p.Material = o.material
		orig[p] = nil
	end
end

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include

task.spawn(function()
	local city: Instance? = nil
	while true do
		task.wait(2)
		city = city or Workspace:FindFirstChild("City")
		local depth = tonumber(Workspace:GetAttribute("SnowDepth")) or 0
		if not city then
			continue
		end
		if depth <= 0 then
			if next(orig) then
				for p in orig do
					restore(p)
				end
			end
			continue
		end
		local cam = Workspace.CurrentCamera
		local char = Players.LocalPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local center = if root then root.Position elseif cam then cam.CFrame.Position else nil
		if not center then
			continue
		end
		local folders = {}
		for _, name in { "Ground", "Areas", "Pavements", "Roads", "Buildings", "Trees" } do
			local f = (city :: Instance):FindFirstChild(name)
			if f then
				table.insert(folders, f)
			end
		end
		local estate = Workspace:FindFirstChild("Wohngebiet")
		if estate then
			table.insert(folders, estate)
		end
		overlap.FilterDescendantsInstances = folders
		local now = Workspace:GetServerTimeNow()
		local n = 0
		for _, p in Workspace:GetPartBoundsInRadius(center, RADIUS, overlap) do
			local o = orig[p]
			if not o then
				local folder = ""
				if estate and p:IsDescendantOf(estate) then
					folder = "Estate"
				else
					-- walk up to the city folder's child (Roads, Buildings, ...)
					local up: Instance? = p.Parent
					while up and up.Parent and up.Parent ~= city do
						up = up.Parent
					end
					folder = if up then up.Name else ""
				end
				local kind = kindOf(p, folder)
				if kind then
					o = { color = p.Color, material = p.Material, kind = kind, last = 0 }
					orig[p] = o
				end
			end
			if o then
				paint(p, o, depth, now)
				n += 1
				if n % 1500 == 0 then
					task.wait() -- spread the work over frames
				end
			end
		end
		-- far away again: back to normal (keeps the list short)
		for p in orig do
			if not p.Parent then
				orig[p] = nil
			elseif (p.Position - center).Magnitude > KEEP + p.Size.Magnitude / 2 then
				restore(p)
			end
		end
	end
end)

return SnowCover
