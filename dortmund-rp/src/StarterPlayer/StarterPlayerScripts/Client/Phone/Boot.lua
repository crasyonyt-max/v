--!strict
-- Phone boot animations.
-- NVDR P1: recreation of the official boot video – two green light streaks orbit,
-- the ring around "NVDR" lights up, the glow pulses and "P1" fades in.
-- Built entirely from UI (no video upload needed). Tap to skip.

local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Make = require(script.Parent.Parent.UI.Make)

local New = Make.New

local Boot = {}

local GREEN = Color3.fromRGB(57, 255, 20)
local TILT = -10 -- ring tilt in degrees (matches the logo)

local function tween(
	obj: Instance,
	t: number,
	props: { [string]: any },
	style: Enum.EasingStyle?,
	dir: Enum.EasingDirection?
)
	local tw = TweenService:Create(
		obj,
		TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out),
		props
	)
	tw:Play()
	return tw
end

-- Plays the NVDR boot inside `screen`. Yields until finished (or skipped).
function Boot.NVDR(screen: Frame)
	local overlay = New("TextButton", {
		Name = "Boot",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Color3.new(0, 0, 0),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 50,
		Parent = screen,
	})

	local logo = New("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.44),
		Size = UDim2.fromScale(0.86, 0.2),
		ZIndex = 51,
		Parent = overlay,
	}, { New("UIAspectRatioConstraint", { AspectRatio = 2.4 }) })

	local function ring(thickness: number, transparency: number): (Frame, UIStroke)
		local f = New("Frame", {
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.56),
			Size = UDim2.fromScale(1, 0.42),
			Rotation = TILT,
			ZIndex = 52,
			Parent = logo,
		}, { New("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
		local stroke = New("UIStroke", {
			Color = GREEN,
			Thickness = thickness,
			Transparency = transparency,
			Parent = f,
		})
		-- bright at the lower left, fading towards the upper right (like the logo swoosh)
		New("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.55, 0.05),
				NumberSequenceKeypoint.new(0.8, 0.6),
				NumberSequenceKeypoint.new(1, 0.15),
			}),
			Rotation = 20,
			Parent = stroke,
		})
		return f, stroke
	end

	local glowFrame, glow = ring(10, 1)
	local ringFrame, ringStroke = ring(3, 1)
	local _ = glowFrame
	local _ = ringFrame

	local word = New("TextLabel", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.82, 0.5),
		RichText = true,
		Text = '<font color="#F2F2F2">N</font><font color="#39FF14">V</font><font color="#F2F2F2">DR</font>',
		TextScaled = true,
		Font = Enum.Font.GothamBlack,
		TextTransparency = 1,
		ZIndex = 54,
		Parent = logo,
	})
	local wordScale = New("UIScale", { Scale = 0.88, Parent = word })
	New("UIGradient", {
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 205, 200)),
		Rotation = 90,
		Parent = word,
	})

	local p1 = New("TextLabel", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.56),
		Size = UDim2.fromScale(0.2, 0.045),
		Text = "P1",
		TextScaled = true,
		Font = Enum.Font.GothamMedium,
		TextColor3 = Color3.fromRGB(205, 205, 205),
		TextTransparency = 1,
		ZIndex = 54,
		Parent = overlay,
	})

	-- optional boot sound
	if Config.Sounds.NvdrBoot ~= 0 then
		local s =
			New("Sound", { SoundId = "rbxassetid://" .. Config.Sounds.NvdrBoot, Volume = 0.8, Parent = SoundService })
		s:Play()
		s.Ended:Once(function()
			s:Destroy()
		end)
	end

	local skipped = false
	overlay.Activated:Connect(function()
		skipped = true
	end)

	-- Phase 1: two comets travel along the ellipse leaving fading trails.
	local trail: { Frame } = {}
	local start = os.clock()
	local DURATION = 1.4
	local theta = math.rad(TILT)
	local function pointOnRing(a: number): Vector2
		local size = logo.AbsoluteSize
		local rx = size.X * 0.5
		local ry = size.Y * 0.21
		local x = rx * math.cos(a)
		local y = ry * math.sin(a)
		local xr = x * math.cos(theta) - y * math.sin(theta)
		local yr = x * math.sin(theta) + y * math.cos(theta)
		return Vector2.new(size.X * 0.5 + xr, size.Y * 0.56 + yr)
	end
	local comets = {}
	for i = 1, 2 do
		comets[i] = New("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(7, 7),
			BackgroundColor3 = Color3.fromRGB(200, 255, 190),
			ZIndex = 56,
			Parent = logo,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			New("UIStroke", { Color = GREEN, Thickness = 3, Transparency = 0.3 }),
		})
	end
	local conn = RunService.RenderStepped:Connect(function()
		local t = math.clamp((os.clock() - start) / DURATION, 0, 1)
		local eased = 1 - (1 - t) ^ 2
		for i, comet in comets do
			-- start on the right side, sweep half a revolution each
			local a = (if i == 1 then -0.35 else math.pi - 0.35) + eased * math.pi * 1.05
			local p = pointOnRing(a)
			comet.Position = UDim2.fromOffset(p.X, p.Y)
			local dot = New("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(p.X, p.Y),
				Size = UDim2.fromOffset(4, 4),
				BackgroundColor3 = GREEN,
				BorderSizePixel = 0,
				ZIndex = 55,
				Parent = logo,
			}, { New("UICorner", { CornerRadius = UDim.new(1, 0) }) })
			table.insert(trail, dot)
			tween(dot, 0.45, { BackgroundTransparency = 1, Size = UDim2.fromOffset(1, 1) })
		end
	end)

	local function waitOrSkip(seconds: number)
		local untilTime = os.clock() + seconds
		while os.clock() < untilTime and not skipped do
			task.wait()
		end
	end

	waitOrSkip(DURATION)
	conn:Disconnect()
	for _, comet in comets do
		comet:Destroy()
	end

	-- Phase 2: ring lights up, word appears.
	if not skipped then
		tween(ringStroke, 0.45, { Transparency = 0 })
		tween(glow, 0.6, { Transparency = 0.75 })
		waitOrSkip(0.15)
		tween(word, 0.6, { TextTransparency = 0 })
		tween(wordScale, 0.7, { Scale = 1 }, Enum.EasingStyle.Back)
		waitOrSkip(0.8)
	end

	-- Phase 3: glow pulse + P1.
	if not skipped then
		tween(glow, 0.35, { Thickness = 16, Transparency = 0.55 }, Enum.EasingStyle.Sine)
		waitOrSkip(0.35)
		tween(glow, 0.6, { Thickness = 10, Transparency = 0.78 }, Enum.EasingStyle.Sine)
		tween(p1, 0.6, { TextTransparency = 0 })
		waitOrSkip(1.6)
	end

	for _, d in trail do
		d:Destroy()
	end
	-- Fade out.
	tween(overlay, 0.35, { BackgroundTransparency = 1 })
	tween(word, 0.3, { TextTransparency = 1 })
	tween(p1, 0.3, { TextTransparency = 1 })
	tween(ringStroke, 0.3, { Transparency = 1 })
	tween(glow, 0.3, { Transparency = 1 })
	task.wait(0.36)
	overlay:Destroy()
end

-- Generic short boot for every other phone: brand name fades in and out.
function Boot.Simple(screen: Frame, brand: string, accent: Color3)
	local overlay = New("Frame", {
		BackgroundColor3 = Color3.new(0, 0, 0),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 50,
		Parent = screen,
	})
	local label = New("TextLabel", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromScale(0.7, 0.08),
		Text = brand,
		TextScaled = true,
		Font = Enum.Font.GothamBold,
		TextColor3 = accent,
		TextTransparency = 1,
		ZIndex = 51,
		Parent = overlay,
	})
	tween(label, 0.4, { TextTransparency = 0 })
	task.wait(0.9)
	tween(overlay, 0.3, { BackgroundTransparency = 1 })
	tween(label, 0.3, { TextTransparency = 1 })
	task.wait(0.32)
	overlay:Destroy()
end

-- 📱 Parody boot screens per brand (Config.PhoneOS): logo, then "powered by <OS>".
-- Everything is drawn from UI (no uploaded images); tap to skip.
function Boot.OS(screen: Frame, phone: any, sys: any)
	local overlay = New("TextButton", {
		Name = "Boot",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Color3.new(0, 0, 0),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 50,
		Parent = screen,
	})
	local skipped = false
	overlay.Activated:Connect(function()
		skipped = true
	end)
	local function wait(t: number)
		local t0 = os.clock()
		while os.clock() - t0 < t and not skipped do
			task.wait()
		end
	end
	local function text(t: string, y: number, h: number, color: Color3, font: Enum.Font, w: number?): TextLabel
		return New("TextLabel", {
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, y),
			Size = UDim2.fromScale(w or 0.8, h),
			Text = t,
			TextScaled = true,
			Font = font,
			TextColor3 = color,
			TextTransparency = 1,
			ZIndex = 52,
			Parent = overlay,
		})
	end
	local function fadeIn(l: TextLabel, t: number?)
		tween(l, t or 0.5, { TextTransparency = 0 })
	end
	local white = Color3.new(1, 1, 1)
	local brand = phone.brand

	if brand == "Samsong" then
		-- the model name in thin letters, then the wide brand wordmark
		local model = text(phone.name, 0.46, 0.05, white, Enum.Font.Gotham)
		fadeIn(model)
		wait(1.1)
		tween(model, 0.3, { TextTransparency = 1 })
		local word = text("S A M S O N G", 0.47, 0.05, white, Enum.Font.GothamBold, 0.86)
		fadeIn(word, 0.4)
		wait(1)
	elseif brand == "Appel" then
		-- a white apple with a leaf (not the real logo: a stem and a round leaf) + progress bar
		local apple = New("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.45),
			Size = UDim2.fromScale(0.22, 0.22),
			SizeConstraint = Enum.SizeConstraint.RelativeXX,
			BackgroundColor3 = white,
			BackgroundTransparency = 1,
			ZIndex = 52,
			Parent = overlay,
		}, { New("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
		local leaf = New("Frame", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.62, -0.02),
			Size = UDim2.fromScale(0.34, 0.2),
			Rotation = -35,
			BackgroundColor3 = white,
			BackgroundTransparency = 1,
			ZIndex = 52,
			Parent = apple,
		}, { New("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
		tween(apple, 0.5, { BackgroundTransparency = 0 })
		tween(leaf, 0.5, { BackgroundTransparency = 0 })
		local track = New("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.66),
			Size = UDim2.new(0.42, 0, 0, 4),
			BackgroundColor3 = Color3.fromRGB(70, 70, 70),
			ZIndex = 52,
			Parent = overlay,
		}, { New("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
		local fill = New("Frame", {
			Size = UDim2.fromScale(0, 1),
			BackgroundColor3 = white,
			ZIndex = 53,
			Parent = track,
		}, { New("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
		tween(fill, 1.8, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Sine)
		wait(2)
	elseif brand == "Xiaomy" or brand == "Poko" then
		-- Xiaomy: orange rounded square "my"; Poko: yellow POKO letters
		if brand == "Xiaomy" then
			local logo = New("TextLabel", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.42),
				Size = UDim2.fromScale(0.24, 0.24),
				SizeConstraint = Enum.SizeConstraint.RelativeXX,
				BackgroundColor3 = Color3.fromRGB(255, 105, 0),
				BackgroundTransparency = 1,
				Text = "my",
				TextScaled = true,
				Font = Enum.Font.GothamBlack,
				TextColor3 = white,
				TextTransparency = 1,
				ZIndex = 52,
				Parent = overlay,
			}, {
				New("UICorner", { CornerRadius = UDim.new(0.3, 0) }),
				New("UIPadding", { PaddingTop = UDim.new(0.18, 0), PaddingBottom = UDim.new(0.18, 0) }),
			})
			tween(logo, 0.5, { BackgroundTransparency = 0, TextTransparency = 0 })
		else
			fadeIn(text("POKO", 0.42, 0.09, Color3.fromRGB(255, 200, 0), Enum.Font.GothamBlack, 0.6))
		end
		wait(0.9)
		local hyper = text(sys.name, 0.6, 0.05, white, Enum.Font.Gotham, 0.5)
		New("UIGradient", {
			Color = ColorSequence.new(Color3.fromRGB(120, 180, 255), Color3.fromRGB(255, 160, 220)),
			Parent = hyper,
		})
		fadeIn(hyper)
		wait(1)
	elseif brand == "Goggle" then
		-- a colourful "G", then four bouncing dots
		local g = text("G", 0.42, 0.14, white, Enum.Font.GothamBold, 0.3)
		New("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(234, 67, 53)),
				ColorSequenceKeypoint.new(0.33, Color3.fromRGB(251, 188, 5)),
				ColorSequenceKeypoint.new(0.66, Color3.fromRGB(52, 168, 83)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(66, 133, 244)),
			}),
			Rotation = 45,
			Parent = g,
		})
		fadeIn(g)
		local colors = {
			Color3.fromRGB(66, 133, 244),
			Color3.fromRGB(234, 67, 53),
			Color3.fromRGB(251, 188, 5),
			Color3.fromRGB(52, 168, 83),
		}
		local dots = {}
		for i, c in colors do
			table.insert(
				dots,
				New("Frame", {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.35 + (i - 1) * 0.1, 0.62),
					Size = UDim2.fromScale(0.05, 0.05),
					SizeConstraint = Enum.SizeConstraint.RelativeXX,
					BackgroundColor3 = c,
					ZIndex = 52,
					Parent = overlay,
				}, { New("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
			)
		end
		local t0 = os.clock()
		while os.clock() - t0 < 1.8 and not skipped do
			for i, d in dots do
				d.Position = UDim2.fromScale(
					0.35 + (i - 1) * 0.1,
					0.62 - math.max(0, math.sin((os.clock() - t0) * 6 - i)) * 0.03
				)
			end
			task.wait()
		end
		fadeIn(text(sys.name .. " " .. sys.version, 0.72, 0.035, Color3.fromRGB(180, 180, 180), Enum.Font.Gotham, 0.5))
		wait(0.5)
	elseif brand == "Something" then
		-- dot-matrix letters and a blinking red dot
		local word = text("SOMETHING", 0.46, 0.06, white, Enum.Font.Arcade, 0.8)
		fadeIn(word, 0.3)
		local dot = New("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.58),
			Size = UDim2.fromScale(0.035, 0.035),
			SizeConstraint = Enum.SizeConstraint.RelativeXX,
			BackgroundColor3 = Color3.fromRGB(215, 25, 32),
			ZIndex = 52,
			Parent = overlay,
		}, { New("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
		for _ = 1, 4 do
			dot.Visible = not dot.Visible
			wait(0.35)
		end
		fadeIn(text(sys.name, 0.66, 0.035, Color3.fromRGB(160, 160, 160), Enum.Font.Code, 0.6))
		wait(0.6)
	else
		-- Fairfone and the rest: the brand in its colour, then the OS
		fadeIn(text(phone.brand, 0.45, 0.07, phone.accent, Enum.Font.GothamBold, 0.7))
		wait(1)
		fadeIn(text("powered by " .. sys.name, 0.56, 0.032, Color3.fromRGB(170, 170, 170), Enum.Font.Gotham, 0.6))
		wait(0.8)
	end
	-- fade out
	for _, d in overlay:GetDescendants() do
		if d:IsA("TextLabel") then
			tween(d, 0.3, { TextTransparency = 1, BackgroundTransparency = 1 })
		elseif d:IsA("Frame") then
			tween(d, 0.3, { BackgroundTransparency = 1 })
		end
	end
	tween(overlay, 0.35, { BackgroundTransparency = 1 })
	task.wait(0.36)
	overlay:Destroy()
end

return Boot
