--!strict
-- The phone: body (styled per model), status bar, home screen, app navigation.
-- Apps live in Phone/Apps and register themselves with Phone.Register.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local PhoneOS = require(ReplicatedStorage.Shared.PhoneOS)
local Phones = require(ReplicatedStorage.Shared.Phones)
local Make = require(script.Parent.Parent.UI.Make)
local Store = require(script.Parent.Parent.Store)
local Boot = require(script.Parent.Boot)

local New, T = Make.New, Make.Theme

local Phone = {}

export type App = {
	id: string,
	icon: string,
	color: Color3,
	order: number,
	visible: ((state: { [string]: any }) -> boolean)?,
	-- builds the app into `container`; may return a function called on every state update
	build: (container: Frame, arg: any) -> ((state: { [string]: any }) -> ())?,
}

local apps: { App } = {}
local appsById: { [string]: App } = {}

local gui = New("ScreenGui", {
	Name = "Phone",
	ResetOnSpawn = false,
	DisplayOrder = 20,
	IgnoreGuiInset = true,
	Enabled = true,
	Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
})

local CLOSED = UDim2.new(1, -16, 1, 700)
local OPEN = UDim2.new(1, -16, 1, -16)
-- PC mode (office PCs in the Admin Tower): a wide monitor in the middle of the screen
local PC_OPEN = UDim2.new(0.5, 0, 0.5, 0)
local pcMode = false
local unfolded = false -- foldable phones: open (wide) or closed (slim cover screen)

local body = New("Frame", {
	Name = "Body",
	AnchorPoint = Vector2.new(1, 1),
	Position = CLOSED,
	Size = UDim2.fromScale(0.36, 0.74),
	SizeConstraint = Enum.SizeConstraint.RelativeYY,
	BackgroundColor3 = Color3.fromRGB(30, 30, 30),
	Visible = false,
	Parent = gui,
}, {
	New("UIAspectRatioConstraint", { Name = "Aspect", AspectRatio = 0.48 }),
	New("UISizeConstraint", { Name = "MaxSize", MaxSize = Vector2.new(360, 750) }),
})

-- PC mode: the phone's screen is shown ON the office monitor (a SurfaceGui on it),
-- the camera looks at the monitor and you tap the apps there.
local pcSurface: SurfaceGui? = nil
local pcExit: ScreenGui? = nil
local pcMonitor: BasePart? = nil
local savedCamera: { [string]: any }? = nil
local savedWalk: { [string]: number }? = nil
local laptopGui: ScreenGui? = nil -- v0.4: the apps on a laptop (landscape, big)

local function setPcMode(on: boolean, monitor: BasePart?)
	pcMode = on
	local aspect = body:FindFirstChild("Aspect") :: UIAspectRatioConstraint
	local max = body:FindFirstChild("MaxSize") :: UISizeConstraint
	local camera = workspace.CurrentCamera
	local hum = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
	if on and monitor then
		pcMonitor = monitor
		-- hide the monitor's own "NVDR OS" picture while the phone is on it
		for _, g in monitor:GetChildren() do
			if g:IsA("SurfaceGui") then
				g.Enabled = false
			end
		end
		local face = Enum.NormalId[(monitor:GetAttribute("ScreenFace") or "Front") :: string]
		local surface = New("SurfaceGui", {
			Name = "PCScreen",
			Adornee = monitor,
			Face = face,
			SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
			PixelsPerStud = 230, -- a real screen resolution, so all apps fit
			LightInfluence = 0,
			ResetOnSpawn = false,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
		})
		pcSurface = surface
		body.Parent = surface
		body.AnchorPoint = Vector2.new(0.5, 0.5)
		body.SizeConstraint = Enum.SizeConstraint.RelativeXY
		body.Size = UDim2.fromScale(1, 1)
		aspect.AspectRatio = monitor.Size.X / monitor.Size.Y
		max.MaxSize = Vector2.new(5000, 5000) -- fill the whole monitor
		-- camera in front of the screen, filling the view
		local normal = monitor.CFrame:VectorToWorldSpace(Vector3.FromNormalId(face))
		local center = monitor.Position + normal * (monitor.Size.Z / 2)
		savedCamera = { type = camera.CameraType, fov = camera.FieldOfView, cf = camera.CFrame }
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = 40
		local distance = (monitor.Size.Y / 2) / math.tan(math.rad(20)) * 1.12
		camera.CFrame = CFrame.lookAt(center + normal * distance, center)
		-- no "PC benutzen" prompts on top of the screen while you use it
		ProximityPromptService.Enabled = false
		if hum then
			savedWalk = { walk = hum.WalkSpeed, jump = hum.JumpPower }
			hum.WalkSpeed = 0
			hum.JumpPower = 0
		end
		-- a way out (also the phone's own home bar / close)
		local exitGui = New("ScreenGui", {
			Name = "PCExit",
			ResetOnSpawn = false,
			DisplayOrder = 30,
			Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
		})
		pcExit = exitGui
		Make.Button("❌ PC verlassen", T.bad, function()
			Phone.Close()
		end, {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -12),
			Size = UDim2.fromOffset(170, 40),
			TextSize = 16,
			Parent = exitGui,
		})
		return
	end
	-- back to the normal phone
	if laptopGui then
		body.Parent = gui
		laptopGui:Destroy()
		laptopGui = nil
	end
	if pcSurface then
		body.Parent = gui
		pcSurface:Destroy()
		pcSurface = nil
	end
	if pcExit then
		pcExit:Destroy()
		pcExit = nil
	end
	if pcMonitor then
		for _, g in pcMonitor:GetChildren() do
			if g:IsA("SurfaceGui") then
				g.Enabled = true
			end
		end
		pcMonitor = nil
	end
	ProximityPromptService.Enabled = true
	if savedCamera then
		camera.CameraType = savedCamera.type
		camera.FieldOfView = savedCamera.fov
		savedCamera = nil
	end
	if savedWalk and hum then
		hum.WalkSpeed = savedWalk.walk
		hum.JumpPower = savedWalk.jump
	end
	savedWalk = nil
	body.AnchorPoint = Vector2.new(1, 1)
	body.SizeConstraint = Enum.SizeConstraint.RelativeYY
	body.Size = UDim2.fromScale(0.36, 0.74)
	aspect.AspectRatio = 0.48
	max.MaxSize = Vector2.new(360, 750)
end
local bodyCorner = Make.Corner(34)
bodyCorner.Parent = body
local bodyStroke = Make.Stroke(Color3.fromRGB(60, 60, 60), 2)
bodyStroke.Parent = body
local glowStroke: UIStroke? = nil

local screen = New("Frame", {
	Name = "Screen",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.new(1, -14, 1, -14),
	BackgroundColor3 = Color3.new(0, 0, 0),
	ClipsDescendants = true,
	Parent = body,
})
local screenCorner = Make.Corner(28)
screenCorner.Parent = screen
local wallpaper = New("UIGradient", { Rotation = 90, Parent = screen })

-- Status bar
local status = New("Frame", {
	BackgroundTransparency = 1,
	Size = UDim2.new(1, 0, 0, 26),
	ZIndex = 10,
	Parent = screen,
}, { Make.Padding(6) })
local clock = Make.Label(
	"12:00",
	13,
	Color3.new(1, 1, 1),
	T.bold,
	{ Size = UDim2.fromScale(0.5, 1), Parent = status, ZIndex = 10 }
)
local brandLabel = Make.Label("", 12, Color3.new(1, 1, 1), T.bold, {
	Size = UDim2.fromScale(0.5, 1),
	Position = UDim2.fromScale(0.5, 0),
	TextXAlignment = Enum.TextXAlignment.Right,
	Parent = status,
	ZIndex = 10,
})
local _ = clock

-- Foldables: the fold button in the status bar and the crease of the open screen
local foldButton = New("TextButton", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0),
	Size = UDim2.fromOffset(64, 16),
	BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	BackgroundTransparency = 0.8,
	Text = "",
	TextSize = 11,
	Font = T.bold,
	TextColor3 = Color3.new(1, 1, 1),
	Visible = false,
	ZIndex = 11,
	Parent = status,
}, { Make.Corner(8) })
local crease = New("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0),
	Size = UDim2.new(0, 2, 1, 0),
	BackgroundColor3 = Color3.new(1, 1, 1),
	BackgroundTransparency = 0.88,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 20,
	Parent = screen,
})

-- Home screen
-- (scrolls when there are more apps than fit; icons scale with the phone's width)
local home = New("ScrollingFrame", {
	Name = "Home",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 0, 0, 30),
	Size = UDim2.new(1, 0, 1, -60),
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollingDirection = Enum.ScrollingDirection.Y,
	ScrollBarThickness = 3,
	ScrollBarImageColor3 = Color3.new(1, 1, 1),
	ScrollBarImageTransparency = 0.5,
	Parent = screen,
}, { Make.Padding(10) })
local grid = New("UIGridLayout", {
	CellSize = UDim2.new(0.25, -6, 0, 78),
	CellPadding = UDim2.fromOffset(6, 8),
	SortOrder = Enum.SortOrder.LayoutOrder,
	Parent = home,
}, {
	-- width : height of a cell (icon + name), whatever the phone's width
	New("UIAspectRatioConstraint", { Name = "CellAspect", AspectRatio = 0.78 }),
})
local _ = grid

-- App view
local appView = New("Frame", {
	Name = "AppView",
	BackgroundColor3 = T.bg,
	Position = UDim2.new(0, 0, 0, 26),
	Size = UDim2.new(1, 0, 1, -50),
	Visible = false,
	Parent = screen,
})
local appBar = New("Frame", { BackgroundColor3 = T.panel, Size = UDim2.new(1, 0, 0, 36), Parent = appView })
local appTitle = Make.Label("", 15, T.text, T.bold, {
	Position = UDim2.new(0, 44, 0, 0),
	Size = UDim2.new(1, -50, 1, 0),
	Parent = appBar,
})
local appContent = New("Frame", {
	Name = "Content",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 0, 0, 36),
	Size = UDim2.new(1, 0, 1, -36),
	ClipsDescendants = true,
	Parent = appView,
}, { Make.Padding(8) })

-- Home indicator (tap = home)
local homeBar = New("TextButton", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -6),
	Size = UDim2.new(0.38, 0, 0, 16),
	BackgroundTransparency = 1,
	Text = "",
	ZIndex = 20,
	Parent = screen,
})
New("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.new(1, 0, 0, 5),
	BackgroundColor3 = Color3.new(1, 1, 1),
	BackgroundTransparency = 0.2,
	ZIndex = 20,
	Parent = homeBar,
}, { Make.Corner(3) })

-- 📱 Parody OS look (Config.PhoneOS): camera cutout, home widget, dock, search pill
local osOn = Config.On(Config.PhoneOS)
local cutout = New("Frame", {
	Name = "Cutout",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 6),
	Size = UDim2.fromOffset(12, 12),
	BackgroundColor3 = Color3.new(0, 0, 0),
	Visible = false,
	ZIndex = 12,
	Parent = screen,
}, { New("UICorner", { Name = "Round", CornerRadius = UDim.new(0.5, 0) }) })
local widget = New(
	"Frame",
	{
		Name = "Widget",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 14, 0, 34),
		Size = UDim2.new(1, -28, 0, 0),
		Visible = false,
		Parent = screen,
	},
	{
		New("UICorner", { CornerRadius = UDim.new(0, 20) }),
		New(
			"UIPadding",
			{ PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 4) }
		),
	}
)
local widgetBig = Make.Label("", 40, Color3.new(1, 1, 1), T.black, {
	Size = UDim2.new(1, 0, 0, 52),
	TextXAlignment = Enum.TextXAlignment.Center,
	Parent = widget,
})
local widgetSmall = Make.Label("", 13, Color3.new(1, 1, 1), T.bold, {
	Position = UDim2.fromOffset(0, 52),
	Size = UDim2.new(1, 0, 0, 20),
	TextXAlignment = Enum.TextXAlignment.Center,
	Parent = widget,
})
local dock = New("Frame", {
	Name = "Dock",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -26),
	Size = UDim2.new(1, -16, 0, 78),
	BackgroundColor3 = Color3.new(1, 1, 1),
	BackgroundTransparency = 1,
	Visible = false,
	Parent = screen,
}, {
	New("UICorner", { CornerRadius = UDim.new(0, 24) }),
	New("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})
local searchPill = Make.Label("  🔍  Goggle", 13, Color3.fromRGB(60, 60, 70), T.bold, {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -108),
	Size = UDim2.new(1, -28, 0, 34),
	BackgroundTransparency = 0,
	BackgroundColor3 = Color3.fromRGB(235, 238, 245),
	Visible = false,
	Parent = screen,
})
Make.Corner(17).Parent = searchPill

local function currentOS(): PhoneOS.OS?
	if not osOn then
		return nil
	end
	local p = Phones.ById[Store.Get().phone or Phones.StarterId] or Phones.ById[Phones.StarterId]
	return PhoneOS.For(p.brand)
end

local WEEKDAYS = { "So.", "Mo.", "Di.", "Mi.", "Do.", "Fr.", "Sa." }
local MONTHS = { "Jan.", "Feb.", "März", "Apr.", "Mai", "Juni", "Juli", "Aug.", "Sep.", "Okt.", "Nov.", "Dez." }
local WEATHER = { Clear = "☀️", Cloudy = "☁️", Rain = "🌧️", Fog = "🌫️", Snow = "❄️" }

local function updateWidget()
	local sys = currentOS()
	if not sys or not sys.widget then
		return
	end
	local h = Lighting.ClockTime
	local time = string.format("%02d:%02d", math.floor(h), math.floor((h % 1) * 60))
	local d = os.date("*t") :: any
	local date = ("%s %d. %s"):format(WEEKDAYS[d.wday], d.day, MONTHS[d.month])
	local w = WEATHER[tostring(workspace:GetAttribute("Weather"))] or "☀️"
	if sys.widget == "clock" then
		widgetBig.Text = time
		widgetSmall.Text = date .. "  " .. w
	elseif sys.widget == "dots" then
		widgetBig.Text = time
		widgetSmall.Text = string.upper(date)
	elseif sys.widget == "glance" then
		widgetBig.Text = date
		widgetSmall.Text = w .. "  " .. (if workspace:GetAttribute("Weather") == "Snow" then "Schnee" else "Dortmund")
	else -- "date"
		widgetBig.Text = date
		widgetSmall.Text = w .. "  Dortmund"
	end
end

-- the OS look; returns the space the widget takes at the top and the dock at the bottom
local function applyOS(): (number, number)
	local sys = currentOS()
	cutout.Visible = sys ~= nil
	widget.Visible = sys ~= nil and sys.widget ~= nil
	dock.Visible = sys ~= nil
	searchPill.Visible = sys ~= nil and sys.search == true
	if not sys then
		return 0, 0
	end
	-- the camera: a pill (island) or a hole in the middle
	local round = cutout:FindFirstChild("Round") :: UICorner
	if sys.cutout == "island" then
		cutout.Size = UDim2.fromOffset(84, 22)
		cutout.Position = UDim2.new(0.5, 0, 0, 4)
	else
		cutout.Size = UDim2.fromOffset(12, 12)
		cutout.Position = UDim2.new(0.5, 0, 0, 7)
	end
	round.CornerRadius = UDim.new(0.5, 0)
	clock.Font = sys.font
	brandLabel.Font = sys.font
	brandLabel.Text = sys.statusRight
	searchPill.Text = if sys.id == "androyd"
		then "  🔍  Goggle"
		elseif sys.id == "youos" then "🔍 Suchen"
		else "  🔍  Suche"
	-- youOS: a small pill in the middle; Androyd & co: the wide search bar
	local small = sys.id == "youos"
	searchPill.Size = if small then UDim2.new(0.36, 0, 0, 24) else UDim2.new(1, -28, 0, 34)
	searchPill.Position = UDim2.new(0.5, 0, 1, if small then -110 else -108)
	searchPill.BackgroundColor3 = if small then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(235, 238, 245)
	searchPill.BackgroundTransparency = if small then 0.75 else 0
	searchPill.TextColor3 = if small then Color3.new(1, 1, 1) else Color3.fromRGB(60, 60, 70)
	searchPill.TextXAlignment = if small then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
	-- the widget's card
	widget.BackgroundColor3 = Color3.fromRGB(20, 20, 30)
	widget.BackgroundTransparency = if sys.card then 0.55 else 1
	-- the widget
	local big = sys.widget == "clock" or sys.widget == "dots"
	widgetBig.Font = if sys.widget == "dots" then Enum.Font.Arcade else sys.font
	widgetBig.TextSize = if big then 44 else 22
	widgetBig.TextColor3 = if sys.accent and sys.widget == "dots" then Color3.new(1, 1, 1) else sys.labelColor
	widgetBig.TextXAlignment = if sys.widget == "glance" then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
	widgetSmall.TextXAlignment = widgetBig.TextXAlignment
	widgetSmall.Font = sys.font
	widgetSmall.TextColor3 = sys.accent or Color3.fromRGB(230, 230, 235)
	widgetBig.Size = UDim2.new(1, 0, 0, if big then 52 else 30)
	widgetSmall.Position = UDim2.fromOffset(0, if big then 52 else 30)
	local wh = if sys.widget then (if big then 86 else 62) else 0
	widget.Size = UDim2.new(1, -28, 0, wh)
	updateWidget()
	-- the dock (frosted panel on youOS)
	dock.BackgroundTransparency = if sys.dockPanel then 0.78 else 1
	local bottom = 78 + (if sys.search then 40 else 0) + 6
	return wh, bottom
end

local isOpen = false
local currentApp: App? = nil
local onState: ((state: { [string]: any }) -> ())? = nil
local bootedPhone: string? = nil
local booting = false
local stack: { { id: string, arg: any } } = {}

local backButton = Make.Button("‹", T.card, function()
	Phone.Back()
end, { Size = UDim2.fromOffset(32, 28), Position = UDim2.fromOffset(6, 4), TextSize = 22, Parent = appBar })
local _ = backButton

function Phone.Register(app: App)
	table.insert(apps, app)
	appsById[app.id] = app
end

local function currentPhone()
	return Phones.ById[Store.Get().phone or Phones.StarterId] or Phones.ById[Phones.StarterId]
end

local function styleBody()
	local p = currentPhone()
	body.BackgroundColor3 = p.frame
	bodyCorner.CornerRadius = UDim.new(0, p.corner + 7)
	screenCorner.CornerRadius = UDim.new(0, p.corner)
	-- small (phone) screens get a near full-height phone so apps stay usable
	local camera = workspace.CurrentCamera
	local small = camera ~= nil and camera.ViewportSize.Y < 520
	local height = if small then 0.94 else math.min(0.9, 0.74 * p.screen)
	-- on a PC monitor the screen fills the whole monitor instead
	local open = p.foldable == true and unfolded
	-- foldables: slim cover screen when folded, nearly square inner screen when open
	local ratio = if open then 0.9 elseif p.foldable then 0.42 else 0.48
	body.Size = if pcMode then UDim2.fromScale(1, 1) else UDim2.fromScale(height * ratio, height)
	if not pcMode then
		local aspect = body:FindFirstChild("Aspect") :: UIAspectRatioConstraint
		local max = body:FindFirstChild("MaxSize") :: UISizeConstraint
		aspect.AspectRatio = ratio
		max.MaxSize = Vector2.new(if open then 680 else 360, 750)
	end
	grid.CellSize = UDim2.new(if open then 1 / 6 else 0.25, -6, 0, 78)
	crease.Visible = open and not pcMode
	foldButton.Visible = p.foldable == true and not pcMode
	foldButton.Text = if open then "▯ Zu" else "▭ Auf"
	brandLabel.Text = p.brand
	if p.id == "nvdr_p1" then
		-- black glass body with the neon green edge from the product shot
		bodyStroke.Color = Color3.fromRGB(57, 255, 20)
		bodyStroke.Thickness = 2.5
		if not glowStroke then
			local glowFrame = New("Frame", {
				Name = "Glow",
				BackgroundTransparency = 1,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.new(1, 6, 1, 6),
				ZIndex = 0,
				Parent = body,
			}, { New("UICorner", { CornerRadius = UDim.new(0, p.corner + 10) }) })
			glowStroke = New(
				"UIStroke",
				{ Color = Color3.fromRGB(57, 255, 20), Thickness = 5, Transparency = 0.7, Parent = glowFrame }
			)
		end
	else
		bodyStroke.Color = p.frame:Lerp(Color3.new(1, 1, 1), 0.25)
		bodyStroke.Thickness = 2
		if glowStroke then
			(glowStroke.Parent :: Instance):Destroy()
			glowStroke = nil
		end
	end
	local wp = Phones.Wallpapers[Store.Get().wallpaper or 1] or Phones.Wallpapers[1]
	wallpaper.Color = ColorSequence.new(wp[1], wp[2])
	-- 📱 the OS look: the home grid fits between the widget and the dock
	local top, bottom = applyOS()
	if top > 0 or bottom > 0 then
		home.Position = UDim2.new(0, 0, 0, 30 + top)
		home.Size = UDim2.new(1, 0, 1, -(30 + top + bottom + 30))
	else
		home.Position = UDim2.new(0, 0, 0, 30)
		home.Size = UDim2.new(1, 0, 1, -60)
	end
	local sys = currentOS()
	appTitle.TextSize = if sys and sys.bigTitle then 19 else 15
	appTitle.Font = if sys then sys.font else T.bold
end

-- fold / unfold (Z Fold): the phone grows to the left, apps get more room
foldButton.Activated:Connect(function()
	unfolded = not unfolded
	styleBody()
end)

local function renderHome()
	Make.Clear(home)
	for _, c in dock:GetChildren() do
		if c:IsA("GuiButton") then
			c:Destroy()
		end
	end
	local s = Store.Get()
	local sys = currentOS()
	table.sort(apps, function(a, b)
		return a.order < b.order
	end)
	for _, app in apps do
		if not app.visible or app.visible(s) then
			local inDock = sys ~= nil and table.find(PhoneOS.Dock, app.id) ~= nil
			local tile = New("TextButton", {
				BackgroundTransparency = 1,
				Text = "",
				LayoutOrder = if inDock then table.find(PhoneOS.Dock, app.id) or 0 else app.order,
				Size = if inDock then UDim2.new(0.22, 0, 1, 0) else nil,
				Parent = if inDock then dock else home,
			})
			-- the icon: a square that scales with the tile (no overlapping on small phones)
			local name = Store.T("app_" .. app.id)
			local mono = sys ~= nil and sys.iconMono == true
			local themed = sys ~= nil and sys.id == "androyd" -- Material-style pastel icons
			local icon = New("TextLabel", {
				AnchorPoint = Vector2.new(0.5, if inDock then 0.5 else 0),
				Position = UDim2.fromScale(0.5, if inDock then 0.5 else 0.02),
				Size = UDim2.fromScale(if inDock then 0.84 else 0.8, if inDock then 0.84 else 0.8),
				SizeConstraint = Enum.SizeConstraint.RelativeXX,
				BackgroundColor3 = if mono
					then Color3.fromRGB(30, 30, 32)
					elseif themed then app.color:Lerp(Color3.new(1, 1, 1), 0.62)
					else app.color,
				-- Something OS: white dot-matrix letters instead of colourful emoji
				Text = if mono then string.upper(string.sub(name, 1, 1)) else app.icon,
				TextScaled = true,
				Font = if mono then Enum.Font.Arcade else T.bold,
				TextColor3 = Color3.new(1, 1, 1),
				Parent = tile,
			}, {
				if sys then New("UICorner", { CornerRadius = UDim.new(sys.iconRound, 0) }) else Make.Corner(14),
				New("UIPadding", {
					PaddingTop = UDim.new(0.2, 0),
					PaddingBottom = UDim.new(0.2, 0),
					PaddingLeft = UDim.new(0.2, 0),
					PaddingRight = UDim.new(0.2, 0),
				}),
			})
			if mono and app.id == "chatsapp" then
				-- the one red dot Something OS is known for
				New("Frame", {
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, 6, 0, -6),
					Size = UDim2.fromOffset(6, 6),
					BackgroundColor3 = Color3.fromRGB(215, 25, 32),
					Parent = icon,
				}, { New("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
			end
			if not inDock then -- dock icons have no names (like on real phones)
				Make.Label(name, 10, if sys then sys.labelColor else Color3.new(1, 1, 1), T.bold, {
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.new(0, 0, 1, 0),
					Size = UDim2.new(1, 0, 0, 14),
					TextXAlignment = Enum.TextXAlignment.Center,
					TextTruncate = Enum.TextTruncate.AtEnd,
					TextWrapped = false,
					Font = if sys then sys.font else T.bold,
					Parent = tile,
				})
			end
			tile.Activated:Connect(function()
				Phone.OpenApp(app.id)
			end)
		end
	end
end

local function showApp(id: string, arg: any)
	local app = appsById[id]
	if not app then
		return
	end
	Make.Clear(appContent)
	currentApp = app
	appTitle.Text = Store.T("app_" .. id)
	home.Visible = false
	widget.Visible, dock.Visible, searchPill.Visible = false, false, false
	appView.Visible = true
	onState = app.build(appContent, arg)
end

function Phone.OpenApp(id: string, arg: any)
	if not isOpen then
		Phone.Open()
	end
	table.insert(stack, { id = id, arg = arg })
	showApp(id, arg)
end

-- Replace the current app view without growing the back stack.
function Phone.Replace(id: string, arg: any)
	if #stack > 0 then
		stack[#stack] = { id = id, arg = arg }
	else
		table.insert(stack, { id = id, arg = arg })
	end
	showApp(id, arg)
end

function Phone.Home()
	stack = {}
	currentApp = nil
	onState = nil
	Make.Clear(appContent)
	appView.Visible = false
	home.Visible = true
	applyOS()
	renderHome()
end

function Phone.Back()
	table.remove(stack)
	local top = stack[#stack]
	if top then
		showApp(top.id, top.arg)
	else
		Phone.Home()
	end
end

function Phone.IsOpen(): boolean
	return isOpen
end

function Phone.Open()
	if isOpen then
		return
	end
	isOpen = true
	styleBody()
	body.Visible = true
	if pcMode then
		body.Position = PC_OPEN -- on the monitor: just there
	else
		body.Position = CLOSED
		TweenService:Create(body, TweenInfo.new(0.35, Enum.EasingStyle.Quint), { Position = OPEN }):Play()
	end
	local p = currentPhone()
	if bootedPhone ~= p.id and not booting then
		booting = true
		bootedPhone = p.id
		if not currentApp then
			Phone.Home()
		end
		task.spawn(function()
			if p.boot == "NVDR" then
				Boot.NVDR(screen)
			elseif osOn then
				Boot.OS(screen, p, PhoneOS.For(p.brand)) -- 📱 the parody boot screen
			else
				Boot.Simple(screen, p.name, p.accent)
			end
			booting = false
		end)
	elseif not currentApp then
		Phone.Home()
	end
end

function Phone.Close()
	if not isOpen then
		return
	end
	isOpen = false
	if pcMode then
		body.Visible = false
		setPcMode(false) -- next time it's the phone again
		return
	end
	local tw = TweenService:Create(body, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { Position = CLOSED })
	tw:Play()
	tw.Completed:Once(function()
		if not isOpen then
			body.Visible = false
		end
	end)
end

-- v0.4: opens all apps on a laptop (big landscape screen in the middle)
function Phone.OpenLaptop(def: { name: string, body: Color3, accent: Color3 })
	if isOpen then
		Phone.Close()
		task.wait(0.35)
	end
	local lg = New("ScreenGui", {
		Name = "Laptop",
		ResetOnSpawn = false,
		DisplayOrder = 25,
		IgnoreGuiInset = true,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	laptopGui = lg
	New(
		"Frame",
		{ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(), BackgroundTransparency = 0.5, Parent = lg }
	)
	local lid = New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.45),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromScale(0.8, 0.8),
		BackgroundColor3 = def.body,
		Parent = lg,
	}, {
		Make.Corner(18),
		New("UIAspectRatioConstraint", { AspectRatio = 1.55 }),
		New("UISizeConstraint", { MaxSize = Vector2.new(1150, 742) }),
	})
	local screenFrame = New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.49),
		Size = UDim2.new(1, -28, 1, -40),
		BackgroundColor3 = Color3.new(),
		ClipsDescendants = true,
		Parent = lid,
	}, { Make.Corner(8) })
	Make.Label(def.name, 11, def.accent, T.bold, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -3),
		Size = UDim2.new(0.6, 0, 0, 14),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = lid,
	})
	-- the keyboard deck under the screen
	New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, 2),
		Size = UDim2.new(1.06, 0, 0, 16),
		BackgroundColor3 = def.body:Lerp(Color3.new(1, 1, 1), 0.15),
		Parent = lid,
	}, { Make.Corner(8) })
	Make.Button("❌ " .. "Laptop zuklappen", T.bad, function()
		Phone.Close()
	end, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -10),
		Size = UDim2.fromOffset(190, 38),
		TextSize = 15,
		Parent = lg,
	})
	pcMode = true
	local aspect = body:FindFirstChild("Aspect") :: UIAspectRatioConstraint
	local max = body:FindFirstChild("MaxSize") :: UISizeConstraint
	body.Parent = screenFrame
	body.AnchorPoint = Vector2.new(0.5, 0.5)
	body.SizeConstraint = Enum.SizeConstraint.RelativeXY
	body.Size = UDim2.fromScale(1, 1)
	aspect.AspectRatio = 1.6
	max.MaxSize = Vector2.new(5000, 5000)
	Phone.Open()
end

-- Opens the phone's apps on a PC monitor (Admin Tower offices).
function Phone.OpenPC(monitor: BasePart?)
	if not monitor or not monitor:IsDescendantOf(workspace) then
		return
	end
	if isOpen then
		Phone.Close()
		task.wait(0.35)
	end
	setPcMode(true, monitor)
	Phone.Open()
end

function Phone.Toggle()
	if isOpen then
		Phone.Close()
	else
		Phone.Open()
	end
end

-- Changing phones re-runs the boot animation the next time it opens.
local lastPhoneId: string? = nil
Store.Changed:Connect(function(s)
	if s.phone ~= lastPhoneId then
		if lastPhoneId ~= nil then
			bootedPhone = nil
		end
		lastPhoneId = s.phone
	end
	if isOpen then
		styleBody()
		if currentApp and onState then
			onState(s)
		elseif not currentApp then
			renderHome()
		end
	end
end)

homeBar.Activated:Connect(Phone.Home)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.P then
		Phone.Toggle()
	end
end)

-- Live in-game clock in the status bar.
task.spawn(function()
	while true do
		local h = Lighting.ClockTime
		clock.Text = string.format("%02d:%02d", math.floor(h), math.floor((h % 1) * 60))
		if home.Visible then
			updateWidget()
		end
		task.wait(1)
	end
end)

return Phone
