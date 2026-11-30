--!strict
-- 🔒 LOCKDOWN on the client (LockdownService): while the workspace attribute "Lockdown"
-- is set, everybody sees a full, solid screen with the warning and the reason. Nothing
-- of the world behind it can be seen and nothing behind it can be clicked. The 📱 phone
-- stays usable above it (button on the screen). The lockdown accounts
-- (Config.LockdownIds) see a red bar instead, so they can still use the phone.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Store = require(script.Parent.Parent.Store)

local Lockdown = {}

local me = Players.LocalPlayer
local exempt = table.find(Config.LockdownIds, me.UserId) ~= nil

local gui = Instance.new("ScreenGui")
gui.Name = "Lockdown"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 19 -- above the HUD and the world, BELOW the phone (20+): it stays usable
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Enabled = false
gui.Parent = me:WaitForChild("PlayerGui")

-- full screen: a solid button that swallows every click and touch
local cover = Instance.new("TextButton")
cover.Name = "Cover"
cover.Size = UDim2.fromScale(1, 1)
cover.BackgroundColor3 = Color3.fromRGB(14, 8, 10)
cover.BorderSizePixel = 0
cover.AutoButtonColor = false
cover.Text = ""
cover.Modal = true -- frees the mouse, nothing behind it gets input
cover.Active = true
cover.Parent = gui

local stripe = Instance.new("Frame")
stripe.Size = UDim2.new(1, 0, 0, 10)
stripe.BackgroundColor3 = Color3.fromRGB(200, 20, 30)
stripe.BorderSizePixel = 0
stripe.Parent = cover

local box = Instance.new("Frame")
box.AnchorPoint = Vector2.new(0.5, 0.5)
box.Position = UDim2.fromScale(0.5, 0.5)
box.Size = UDim2.new(0.9, 0, 0.8, 0)
box.BackgroundTransparency = 1
box.Parent = cover
local size = Instance.new("UISizeConstraint")
size.MaxSize = Vector2.new(760, 520)
size.Parent = box
local list = Instance.new("UIListLayout")
list.Padding = UDim.new(0, 14)
list.HorizontalAlignment = Enum.HorizontalAlignment.Center
list.VerticalAlignment = Enum.VerticalAlignment.Center
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Parent = box

local function label(
	order: number,
	text: string,
	sizePx: number,
	color: Color3,
	font: Enum.Font,
	height: number
): TextLabel
	local l = Instance.new("TextLabel")
	l.LayoutOrder = order
	l.Size = UDim2.new(1, 0, 0, height)
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextSize = sizePx
	l.TextWrapped = true
	l.Font = font
	l.TextColor3 = color
	l.Parent = box
	return l
end

local title = label(1, "", 44, Color3.fromRGB(255, 70, 70), Enum.Font.GothamBlack, 60)
local body = label(2, "", 18, Color3.fromRGB(235, 235, 235), Enum.Font.GothamMedium, 120)
local reasonTitle = label(3, "", 15, Color3.fromRGB(255, 190, 90), Enum.Font.GothamBold, 22)
local reason = label(4, "", 20, Color3.new(1, 1, 1), Enum.Font.GothamBold, 90)
local footer = label(5, "", 14, Color3.fromRGB(160, 160, 165), Enum.Font.Gotham, 50)

-- 📱 the phone still works
local phoneButton = Instance.new("TextButton")
phoneButton.LayoutOrder = 6
phoneButton.Size = UDim2.fromOffset(220, 48)
phoneButton.BackgroundColor3 = Color3.fromRGB(40, 110, 220)
phoneButton.TextColor3 = Color3.new(1, 1, 1)
phoneButton.Font = Enum.Font.GothamBold
phoneButton.TextSize = 18
phoneButton.Text = "📱 Handy"
phoneButton.Parent = box
local pc = Instance.new("UICorner")
pc.CornerRadius = UDim.new(0, 10)
pc.Parent = phoneButton
phoneButton.Activated:Connect(function()
	local ok, Phone = pcall(require, script.Parent.Parent.Phone.Phone)
	if ok and Phone then
		(Phone :: any).Open()
	end
end)

-- the bar for the lockdown accounts
local bar = Instance.new("TextLabel")
bar.Name = "Bar"
bar.AnchorPoint = Vector2.new(0.5, 0)
bar.Position = UDim2.new(0.5, 0, 0, 6)
bar.Size = UDim2.new(0.8, 0, 0, 34)
bar.BackgroundColor3 = Color3.fromRGB(190, 20, 30)
bar.TextColor3 = Color3.new(1, 1, 1)
bar.Font = Enum.Font.GothamBlack
bar.TextSize = 15
bar.TextWrapped = true
bar.Visible = false
bar.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = bar

local function setCore(on: boolean)
	-- chat, backpack and player list off during the lockdown
	for _, t in
		{ Enum.CoreGuiType.Chat, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.EmotesMenu }
	do
		pcall(function()
			StarterGui:SetCoreGuiEnabled(t, on)
		end)
	end
end

local function refresh()
	local on = Workspace:GetAttribute("Lockdown") == true
	local why = tostring(Workspace:GetAttribute("LockdownReason") or "")
	local global = Workspace:GetAttribute("LockdownGlobal") == true
	gui.Enabled = on
	if not on then
		cover.Visible, bar.Visible = false, false
		if not exempt then
			setCore(true)
		end
		return
	end
	if exempt then
		cover.Visible = false
		bar.Visible = true
		bar.Text = Store.T(if global then "lockdown_bar_global" else "lockdown_bar", why)
		return
	end
	cover.Visible = true
	bar.Visible = false
	setCore(false)
	title.Text = "🔒 LOCKDOWN"
	body.Text = Store.T(if global then "lockdown_body_global" else "lockdown_body")
	reasonTitle.Text = Store.T("lockdown_reason_title")
	reason.Text = why
	footer.Text = Store.T("lockdown_footer")
end

Workspace:GetAttributeChangedSignal("Lockdown"):Connect(refresh)
Workspace:GetAttributeChangedSignal("LockdownReason"):Connect(refresh)
Workspace:GetAttributeChangedSignal("LockdownGlobal"):Connect(refresh)
refresh()

return Lockdown
