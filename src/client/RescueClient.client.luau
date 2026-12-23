-- LocalScript: StarterPlayer > StarterPlayerScripts > RescueClient
-- The player's side of rescuing a stray (step 4a): the stray and its hearts,
-- the corner banner and meow, the Sneak button, the treat button, the Play
-- button for mini games (step 4b, played in the MiniGames module), and the
-- naming window. Only a view: the server decides everything and tells only
-- this player about their own stray, so nobody else ever sees it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local RescueConfig = require(ReplicatedStorage:WaitForChild("RescueConfig"))
local CatNames = require(ReplicatedStorage:WaitForChild("CatNames"))
local CatConfig = require(ReplicatedStorage:WaitForChild("CatConfig"))
local CatModel = require(ReplicatedStorage:WaitForChild("CatModel"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local strayUpdate = remotes:WaitForChild("StrayUpdate")
local strayAction = remotes:WaitForChild("StrayAction")
local getStray = remotes:WaitForChild("GetStray")
local startMiniGame = remotes:WaitForChild("StartMiniGame")
local endMiniGame = remotes:WaitForChild("EndMiniGame")
local MiniGames = require(script.Parent:WaitForChild("MiniGames"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Same palette and fonts as the shop and dress-up menu.
local CREAM = Color3.fromRGB(255, 248, 243)
local PINK = Color3.fromRGB(242, 140, 176)
local INK = Color3.fromRGB(78, 62, 66)
local MUTED = Color3.fromRGB(150, 132, 136)
local SOFT = Color3.fromRGB(238, 226, 220)
-- Play and Give treat show up only near a stray, so they get a lighter pink
-- than the other buttons, with berry text that still reads well on it.
local LIGHT_PINK = Color3.fromRGB(255, 188, 214)
local BERRY = Color3.fromRGB(150, 46, 94)

local stray = nil -- what the server last said about our stray, or nil
local strayModel = nil
local strayRest = nil -- where the drawn stray sits between acts
local heartsLabel = nil
local sneaking = false
local currentArea = nil
local naming = false -- the naming window is open
local pendingName = nil
local joinedGender = nil -- kept from the stray for the welcome message
local playing = false -- the mini game picker or a game is open
local nextGameAt = 0 -- os.clock() when the next mini game may start

---------------------------------------------------------------------------
-- UI helpers
---------------------------------------------------------------------------

local function round(instance, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = instance
end

local function label(parent, text, size, color, font)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextSize = size
	l.TextColor3 = color or INK
	l.Font = font or Enum.Font.FredokaOne
	l.Parent = parent
	return l
end

local function button(parent, text, color, textColor)
	local b = Instance.new("TextButton")
	b.BackgroundColor3 = color
	b.TextColor3 = textColor or Color3.new(1, 1, 1)
	b.Font = Enum.Font.FredokaOne
	b.TextSize = 16
	b.AutoButtonColor = true
	b.Text = text
	b.Parent = parent
	round(b, 10)
	return b
end

local gui = Instance.new("ScreenGui")
gui.Name = "RescueGui"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 5 -- the naming window must cover the Shop and Mode buttons on a phone
gui.Parent = playerGui

---------------------------------------------------------------------------
-- The corner banner
---------------------------------------------------------------------------

-- Top right, across from the coin pill.
local banner = Instance.new("Frame")
banner.Name = "Banner"
banner.AnchorPoint = Vector2.new(1, 0)
banner.Position = UDim2.new(1, -16, 0, 8)
banner.Size = UDim2.fromOffset(300, 0)
banner.AutomaticSize = Enum.AutomaticSize.Y
banner.BackgroundColor3 = CREAM
banner.Visible = false
banner.ZIndex = 4
banner.Parent = gui
round(banner, 14)
local bannerPadding = Instance.new("UIPadding")
bannerPadding.PaddingTop = UDim.new(0, 10)
bannerPadding.PaddingBottom = UDim.new(0, 10)
bannerPadding.PaddingLeft = UDim.new(0, 14)
bannerPadding.PaddingRight = UDim.new(0, 40)
bannerPadding.Parent = banner
local bannerText = label(banner, "", 15, INK, Enum.Font.GothamMedium)
bannerText.Name = "Text"
bannerText.Size = UDim2.new(1, 0, 0, 0)
bannerText.AutomaticSize = Enum.AutomaticSize.Y
bannerText.TextWrapped = true
bannerText.TextXAlignment = Enum.TextXAlignment.Left
local bannerClose = button(banner, "X", SOFT, INK)
bannerClose.Name = "Close"
bannerClose.AnchorPoint = Vector2.new(0, 0.5)
bannerClose.Size = UDim2.fromOffset(28, 28)
bannerClose.Position = UDim2.new(1, 6, 0.5, 0)
round(bannerClose, 14)

local bannerKind = nil -- "appear", "hint", or "note"; appear banners close on arrival
local bannerToken = nil

local function showBanner(text, kind, seconds)
	bannerText.Text = text
	bannerKind = kind
	banner.Visible = true
	local token = {}
	bannerToken = token
	if seconds then
		task.delay(seconds, function()
			if bannerToken == token then
				banner.Visible = false
			end
		end)
	end
end

bannerClose.Activated:Connect(function()
	banner.Visible = false
end)

---------------------------------------------------------------------------
-- The meow
---------------------------------------------------------------------------

local meow = nil
if RescueConfig.MEOW_ASSET ~= "" then
	meow = Instance.new("AudioPlayer")
	meow.Name = "Meow"
	meow.Asset = RescueConfig.MEOW_ASSET
	meow.Parent = gui
	local output = Instance.new("AudioDeviceOutput")
	output.Parent = gui
	local wire = Instance.new("Wire")
	wire.SourceInstance = meow
	wire.TargetInstance = output
	wire.Parent = gui
end

local function playMeow()
	if meow then
		meow.TimePosition = 0
		meow:Play()
	end
end

---------------------------------------------------------------------------
-- Action buttons: Name, Play, Give treat, Sneak
---------------------------------------------------------------------------

-- A narrow column on the right edge, above the Shop and Mode buttons: on a
-- phone held sideways a row would cover the middle of the view, and the stray.
-- Lifted clear of the touch jump button.
local actions = Instance.new("Frame")
actions.Name = "Actions"
actions.AnchorPoint = Vector2.new(1, 1)
actions.Position = UDim2.new(1, -16, 1, -100)
actions.Size = UDim2.fromOffset(140, 178)
actions.BackgroundTransparency = 1
actions.Parent = gui
local actionsLayout = Instance.new("UIListLayout")
actionsLayout.FillDirection = Enum.FillDirection.Vertical
actionsLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
actionsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
actionsLayout.Padding = UDim.new(0, 6)
actionsLayout.SortOrder = Enum.SortOrder.LayoutOrder
actionsLayout.Parent = actions

local nameButton = button(actions, "Name", PINK)
nameButton.Name = "NameButton"
nameButton.LayoutOrder = 1
nameButton.Size = UDim2.fromOffset(140, 40)
nameButton.Visible = false

local playButton = button(actions, "Play", PINK)
playButton.Name = "PlayButton"
playButton.LayoutOrder = 2
playButton.Size = UDim2.fromOffset(140, 40)
playButton.Visible = false

local treatButton = button(actions, "Give treat", PINK)
treatButton.Name = "TreatButton"
treatButton.LayoutOrder = 3
treatButton.Size = UDim2.fromOffset(140, 40)
treatButton.Visible = false

local sneakButton = button(actions, "Sneak", SOFT, INK)
sneakButton.Name = "SneakButton"
sneakButton.LayoutOrder = 4
sneakButton.Size = UDim2.fromOffset(140, 40)
sneakButton.Visible = false

-- Sneak works the same from a key, a gamepad, or the button: one InputAction.
local context = Instance.new("InputContext")
context.Name = "RescueContext"
context.Enabled = false
local sneakAction = Instance.new("InputAction")
sneakAction.Name = "Sneak"
sneakAction.Type = Enum.InputActionType.Bool
sneakAction.Parent = context
local function bind(name, setup)
	local binding = Instance.new("InputBinding")
	binding.Name = name
	setup(binding)
	binding.Parent = sneakAction
end
bind("Keyboard", function(b)
	b.KeyCode = Enum.KeyCode.C
end)
bind("Gamepad", function(b)
	b.KeyCode = Enum.KeyCode.ButtonL3
end)
bind("Touch", function(b)
	b.UIButton = sneakButton -- a binding with a KeyCode would ignore this
end)
context.Parent = script

local function humanoid()
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

local function setSneaking(on)
	sneaking = on
	local hum = humanoid()
	if hum then
		hum.WalkSpeed = if playing then 0 elseif on then RescueConfig.SNEAK_SPEED else RescueConfig.WALK_SPEED
	end
	sneakButton.Text = if on then "Sneaking" else "Sneak"
	sneakButton.BackgroundColor3 = if on then PINK else SOFT
	sneakButton.TextColor3 = if on then Color3.new(1, 1, 1) else INK
end

-- While the picker or a game is open the player stands still: the close-up
-- hides their character, and walking at the stray would scare it mid-game.
local function holdStill(on)
	local hum = humanoid()
	if hum then
		hum.WalkSpeed = if on then 0 elseif sneaking then RescueConfig.SNEAK_SPEED else RescueConfig.WALK_SPEED
	end
end

sneakAction.Pressed:Connect(function()
	if currentArea then
		setSneaking(not sneaking)
	end
end)

player.CharacterAdded:Connect(function()
	sneaking = false
	setSneaking(false)
end)

---------------------------------------------------------------------------
-- The stray and its hearts
---------------------------------------------------------------------------

local strayFolder = Instance.new("Folder")
strayFolder.Name = "MyStray" -- local to this player; the server never sees it
strayFolder.Parent = workspace

local function heartsText(hearts, max)
	local parts = {}
	for i = 1, max do
		local color = if hearts >= i then "#F28CB0" elseif hearts >= i - 0.5 then "#F7C3D6" else "#D8CCCC"
		table.insert(parts, string.format('<font color="%s">♥</font>', color))
	end
	return table.concat(parts)
end

local function strayPosition()
	return RescueConfig.spotPosition(stray.area, stray.spot) + Vector3.new(0, 0.6, 0)
end

local function removeStray()
	if strayModel then
		strayModel:Destroy()
	end
	strayModel = nil
	strayRest = nil
	heartsLabel = nil
end

local function drawStray()
	removeStray()
	if not stray then
		return
	end
	strayModel = CatModel.build(stray.coat, strayPosition())
	strayModel.Name = "Stray"
	local tag = Instance.new("BillboardGui")
	tag.Name = "Hearts"
	tag.Size = UDim2.fromOffset(220, 30)
	tag.StudsOffset = Vector3.new(0, 2.6, 0)
	tag.MaxDistance = 60
	heartsLabel = label(tag, "", 22, PINK)
	heartsLabel.Size = UDim2.fromScale(1, 1)
	heartsLabel.RichText = true
	heartsLabel.TextStrokeTransparency = 0.6
	heartsLabel.TextStrokeColor3 = Color3.new(1, 1, 1)
	heartsLabel.Text = heartsText(stray.hearts, stray.max)
	tag.Parent = strayModel.PrimaryPart
	strayModel.Parent = strayFolder
	strayRest = strayModel.PrimaryPart.CFrame
end

-- A small "+1 ♥" that floats up from the stray.
local function popHearts(delta)
	if not strayModel or delta == 0 then
		return
	end
	local pop = Instance.new("BillboardGui")
	pop.Size = UDim2.fromOffset(100, 30)
	pop.StudsOffset = Vector3.new(0, 3.4, 0)
	local amount = if math.abs(delta) == 0.5 then "½" else tostring(math.abs(delta))
	local text = label(pop, (if delta > 0 then "+" else "-") .. amount .. " ♥", 20, if delta > 0 then PINK else MUTED)
	text.Size = UDim2.fromScale(1, 1)
	text.TextStrokeTransparency = 0.5
	text.TextStrokeColor3 = Color3.new(1, 1, 1)
	pop.Parent = strayModel.PrimaryPart
	TweenService:Create(pop, TweenInfo.new(1.2), { StudsOffset = Vector3.new(0, 5, 0) }):Play()
	TweenService:Create(text, TweenInfo.new(1.2), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(1.3, function()
		pop:Destroy()
	end)
end

-- A burst of sparkles over the stray, for a game it loved.
local function sparkleStray()
	if not strayModel then
		return
	end
	local burst = Instance.new("ParticleEmitter")
	burst.Name = "LovedIt"
	burst.Color = ColorSequence.new(PINK, Color3.fromRGB(255, 214, 102))
	burst.LightEmission = 0.6
	burst.Size = NumberSequence.new(0.35, 0)
	burst.Lifetime = NumberRange.new(0.6, 1.1)
	burst.Speed = NumberRange.new(3, 6)
	burst.SpreadAngle = Vector2.new(180, 180)
	burst.Rate = 0
	burst.Parent = strayModel.PrimaryPart
	burst:Emit(28)
	task.delay(1.5, function()
		burst:Destroy()
	end)
end

-- "2½" for 2.5, "½" for 0.5.
local function heartAmount(n)
	local whole = math.floor(n)
	local half = n - whole >= 0.5
	if whole == 0 then
		return if half then "½" else "0"
	end
	return tostring(whole) .. (if half then "½" else "")
end

local function moveStray()
	if not strayModel then
		return
	end
	local body = strayModel.PrimaryPart
	local target = strayPosition()
	local facing = CFrame.lookAt(target, target + (target - body.Position) * Vector3.new(1, 0, 1))
	strayRest = facing -- also stops any act in progress
	TweenService:Create(body, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { CFrame = facing }):Play()
end

---------------------------------------------------------------------------
-- Little acts: every 3 to 5 seconds the stray does what its hint describes,
-- while the player is near enough to see it. Only the drawing moves; the
-- server's idea of where the stray is never changes.
---------------------------------------------------------------------------

local ACT_SECONDS_MIN = 3
local ACT_SECONDS_MAX = 5
local ACT_VIEW_DISTANCE = 60

local function smooth(t)
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Eases through a list of { time, CFrame } keyframes, time from 0 to 1.
local function keyframes(frames, t)
	for i = 2, #frames do
		local a, b = frames[i - 1], frames[i]
		if t <= b[1] then
			return a[2]:Lerp(b[2], smooth((t - a[1]) / (b[1] - a[1])))
		end
	end
	return frames[#frames][2]
end

local function facePlayer(rest)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return rest
	end
	local target = Vector3.new(root.Position.X, rest.Position.Y, root.Position.Z)
	if (target - rest.Position).Magnitude < 0.1 then
		return rest
	end
	return CFrame.lookAt(rest.Position, target) -- the cat's face is its -Z side
end

-- Each act returns its length in seconds, a pose for t from 0 to 1, and an
-- optional clean-up.
local ACTS = {
	-- "They're chasing a leaf in circles!"
	Chaotic = function(rest)
		local leaf = Instance.new("Part")
		leaf.Name = "Leaf"
		leaf.Size = Vector3.new(0.5, 0.06, 0.35)
		leaf.Color = Color3.fromRGB(214, 142, 60)
		leaf.Anchored = true
		leaf.CanCollide = false
		leaf.CanQuery = false
		leaf.CanTouch = false
		leaf.Parent = strayFolder
		local radius = 2
		local center = rest.Position + Vector3.new(radius, 0, 0) -- the cat starts on the circle
		return 1.8, function(t)
			local a = math.pi + t * 2 * math.pi
			local hop = math.abs(math.sin(t * 4 * math.pi)) * 0.3
			local at = center + Vector3.new(math.cos(a), 0, math.sin(a)) * radius
			local ahead = Vector3.new(-math.sin(a), 0, math.cos(a))
			local leafAngle = a + 0.8
			leaf.CFrame = CFrame.new(center + Vector3.new(math.cos(leafAngle), 0, math.sin(leafAngle)) * radius + Vector3.new(0, -0.5 + hop, 0))
				* CFrame.Angles(0, t * 12, 0.3)
			return CFrame.lookAt(at + Vector3.new(0, hop, 0), at + Vector3.new(0, hop, 0) + ahead) -- face where it runs
		end, function()
			leaf:Destroy()
		end
	end,

	-- "They keep their distance and watch you without blinking…"
	Shy = function(rest)
		local watch = facePlayer(rest) * CFrame.new(0, -0.25, 0) * CFrame.Angles(math.rad(-8), 0, 0)
		return 2.2, function(t)
			return keyframes({ { 0, rest }, { 0.25, watch }, { 0.8, watch }, { 1, rest } }, t)
		end
	end,

	-- "They rub their cheek against everything nearby."
	Clingy = function(rest)
		return 1.8, function(t)
			local envelope = smooth(t / 0.2) * smooth((1 - t) / 0.2)
			local sway = math.sin(t * 6 * math.pi) * envelope
			return rest * CFrame.new(sway * 0.25, 0, 0) * CFrame.Angles(0, 0, math.rad(14) * sway)
		end
	end,

	-- "They're sprawled out, sniffing for snacks."
	Lazy = function(rest)
		local flop = rest * CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, math.rad(80))
		return 2.6, function(t)
			local sniff = CFrame.Angles(0, math.rad(8) * math.sin(t * 8 * math.pi), 0)
			return keyframes({ { 0, rest }, { 0.2, flop }, { 0.85, flop }, { 1, rest } }, t) * (if t > 0.2 and t < 0.85 then sniff else CFrame.identity)
		end
	end,

	-- "They peek at you, then at everything else."
	Curious = function(rest)
		local look = facePlayer(rest)
		return 2.4, function(t)
			return keyframes({
				{ 0, rest },
				{ 0.2, look },
				{ 0.4, look },
				{ 0.55, look * CFrame.Angles(0, math.rad(40), 0) },
				{ 0.72, look * CFrame.Angles(0, math.rad(-40), 0) },
				{ 0.88, look },
				{ 1, rest },
			}, t)
		end
	end,
}

local function playAct()
	local model = strayModel
	local rest = strayRest
	local make = stray and ACTS[stray.personality]
	if not (model and rest and make) then
		return
	end
	local body = model.PrimaryPart
	local seconds, pose, cleanUp = make(rest)
	local start = os.clock()
	-- Stops early if the stray is redrawn or moves; the move tween takes over.
	while model.Parent and strayModel == model and strayRest == rest do
		local t = (os.clock() - start) / seconds
		if t >= 1 then
			break
		end
		body.CFrame = pose(t)
		RunService.RenderStepped:Wait()
	end
	if cleanUp then
		cleanUp()
	end
	if model.Parent and strayModel == model and strayRest == rest then
		body.CFrame = rest
	end
end

task.spawn(function()
	while true do
		task.wait(ACT_SECONDS_MIN + math.random() * (ACT_SECONDS_MAX - ACT_SECONDS_MIN))
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not playing and strayModel and strayRest and root and (root.Position - strayRest.Position).Magnitude <= ACT_VIEW_DISTANCE then
			playAct()
		end
	end
end)

---------------------------------------------------------------------------
-- The naming window: a card with a photo of the cat on the left and the
-- name picker on the right, wide and short so it fits a phone held sideways.
---------------------------------------------------------------------------

local PHOTO_PINK = Color3.fromRGB(253, 226, 236)
local GOLD = Color3.fromRGB(232, 190, 90)
local LEFT_WIDTH = 200

-- What the cat does when they come to like you, by personality. Each line is
-- about liking and trusting the player, never about belonging to them.
local WARM_LINES = {
	Shy = "{She}'s still a little shy, but {she} trusts you now.",
	Chaotic = "{She} zoomed in circles, then flopped down next to you. {She} likes you!",
	Clingy = "{She} keeps rubbing against your legs. {She} really likes you.",
	Lazy = "{She} rolled over for a belly rub. {She} feels safe with you.",
	Curious = "{She} sniffed your hand and started to purr. {She} trusts you now.",
}

local namePanel = Instance.new("Frame")
namePanel.Name = "Naming"
namePanel.AnchorPoint = Vector2.new(0.5, 0.5)
namePanel.Position = UDim2.fromScale(0.5, 0.5)
namePanel.Size = UDim2.fromScale(0.94, 0.9)
namePanel.BackgroundColor3 = CREAM
namePanel.Visible = false
namePanel.ZIndex = 5
namePanel.Parent = gui
round(namePanel, 16)
local nameCap = Instance.new("UISizeConstraint")
nameCap.MaxSize = Vector2.new(560, 350)
nameCap.MinSize = Vector2.new(480, 300)
nameCap.Parent = namePanel

local nameTitle = label(namePanel, "", 24, PINK)
nameTitle.Name = "Title"
nameTitle.Size = UDim2.new(1, -64, 0, 30)
nameTitle.Position = UDim2.fromOffset(16, 10)
nameTitle.TextXAlignment = Enum.TextXAlignment.Left
local nameClose = button(namePanel, "X", SOFT, INK)
nameClose.Name = "Close"
nameClose.Size = UDim2.fromOffset(32, 32)
nameClose.Position = UDim2.new(1, -44, 0, 10)
round(nameClose, 16)

-- Left column: the photo, then who they are.
local photo = Instance.new("ViewportFrame")
photo.Name = "Photo"
photo.Size = UDim2.fromOffset(LEFT_WIDTH, 130)
photo.Position = UDim2.fromOffset(16, 46)
photo.BackgroundColor3 = PHOTO_PINK
photo.Ambient = Color3.fromRGB(200, 190, 195)
photo.LightColor = Color3.new(1, 1, 1)
photo.LightDirection = Vector3.new(-1, -2, -1)
photo.Parent = namePanel
round(photo, 12)
local frame = Instance.new("UIStroke")
frame.Thickness = 3
frame.Color = Color3.new(1, 1, 1)
frame.Parent = photo
for i, place in { UDim2.new(0, 8, 0, 4), UDim2.new(1, -26, 0, 10), UDim2.new(0, 14, 1, -28) } do
	local heart = label(photo, "♥", if i == 2 then 14 else 18, Color3.fromRGB(246, 170, 198))
	heart.Size = UDim2.fromOffset(20, 20)
	heart.Position = place
	heart.ZIndex = 2
end
local photoCamera = Instance.new("Camera")
photoCamera.FieldOfView = 40
photoCamera.Parent = photo
photo.CurrentCamera = photoCamera

local nameSub = label(namePanel, "", 16, INK)
nameSub.Name = "Subtitle"
nameSub.Size = UDim2.fromOffset(LEFT_WIDTH, 20)
nameSub.Position = UDim2.fromOffset(16, 182)
nameSub.TextXAlignment = Enum.TextXAlignment.Left
nameSub.TextScaled = true
local nameDetail = label(namePanel, "", 13, MUTED, Enum.Font.GothamMedium)
nameDetail.Name = "Detail"
nameDetail.Size = UDim2.fromOffset(LEFT_WIDTH, 18)
nameDetail.Position = UDim2.fromOffset(16, 204)
nameDetail.TextXAlignment = Enum.TextXAlignment.Left
local nameWarm = label(namePanel, "", 14, INK, Enum.Font.GothamMedium)
nameWarm.Name = "Warm"
nameWarm.Size = UDim2.new(0, LEFT_WIDTH, 1, -238)
nameWarm.Position = UDim2.fromOffset(16, 228)
nameWarm.TextWrapped = true
nameWarm.TextXAlignment = Enum.TextXAlignment.Left
nameWarm.TextYAlignment = Enum.TextYAlignment.Top

-- Right column: the name picker.
local right = Instance.new("Frame")
right.Name = "Picker"
right.BackgroundTransparency = 1
right.Position = UDim2.fromOffset(LEFT_WIDTH + 32, 46)
right.Size = UDim2.new(1, -(LEFT_WIDTH + 48), 1, -58)
right.Parent = namePanel

local listSize = label(right, "Choose from " .. #CatNames.List .. " cat names", 14, MUTED, Enum.Font.GothamMedium)
listSize.Name = "ListSize"
listSize.Size = UDim2.new(1, 0, 0, 18)
listSize.TextXAlignment = Enum.TextXAlignment.Left

local search = Instance.new("TextBox")
search.Name = "Search"
search.Size = UDim2.new(1, 0, 0, 34)
search.Position = UDim2.fromOffset(0, 22)
search.BackgroundColor3 = Color3.new(1, 1, 1)
search.PlaceholderText = "Search for a name…"
search.PlaceholderColor3 = MUTED
search.Text = ""
search.TextColor3 = INK
search.Font = Enum.Font.GothamMedium
search.TextSize = 16
search.ClearTextOnFocus = false
search.Parent = right
round(search, 10)

local nameList = Instance.new("ScrollingFrame")
nameList.Name = "Names"
nameList.Position = UDim2.fromOffset(0, 62)
nameList.Size = UDim2.new(1, 0, 1, -132)
nameList.BackgroundTransparency = 1
nameList.BorderSizePixel = 0
nameList.ScrollBarThickness = 6
nameList.AutomaticCanvasSize = Enum.AutomaticSize.Y
nameList.CanvasSize = UDim2.new()
nameList.Parent = right
local grid = Instance.new("UIGridLayout")
grid.CellSize = UDim2.new(1 / 3, -6, 0, 34)
grid.CellPadding = UDim2.fromOffset(6, 6)
grid.SortOrder = Enum.SortOrder.LayoutOrder
grid.Parent = nameList

local fullText = label(right, "Your cafe is full. They'll wait right here until there's room.", 16, INK, Enum.Font.GothamMedium)
fullText.Name = "Full"
fullText.Size = UDim2.new(1, 0, 0, 80)
fullText.Position = UDim2.fromOffset(0, 30)
fullText.TextWrapped = true
fullText.Visible = false

local nameStatus = label(right, "", 14, PINK)
nameStatus.Name = "Status"
nameStatus.Size = UDim2.new(1, 0, 0, 20)
nameStatus.Position = UDim2.new(0, 0, 1, -68)
local welcome = button(right, "Welcome home!", PINK)
welcome.Name = "Welcome"
welcome.Size = UDim2.new(1, 0, 0, 44)
welcome.Position = UDim2.new(0, 0, 1, -44)

local chosen = nil
local suggestions = {}
local photoModel = nil
local photoCushion = nil
local photoTurn = nil -- the RenderStepped connection that sways the photo

local function paintNames()
	for _, child in nameList:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	local query = search.Text
	local names = if string.match(query, "%S") then CatNames.search(query, 24) else suggestions
	for i, name in names do
		local pick = button(nameList, name, if name == chosen then PINK else Color3.new(1, 1, 1), if name == chosen then Color3.new(1, 1, 1) else INK)
		pick.Name = name
		pick.LayoutOrder = i
		pick.TextSize = 15
		pick.Activated:Connect(function()
			chosen = name
			nameStatus.Text = ""
			paintNames()
		end)
	end
	if #names == 0 then
		nameStatus.Text = "No names match. Try another spelling."
	elseif nameStatus.Text == "No names match. Try another spelling." then
		nameStatus.Text = ""
	end
	welcome.Text = if chosen then "Welcome home, " .. chosen .. "!" else "Welcome home!"
end

local function rarityWord(rarity)
	return if rarity == "Uncommon" or rarity == "Rare" or rarity == "Legendary" then rarity .. " " else ""
end

local function stopPhoto()
	if photoTurn then
		photoTurn:Disconnect()
		photoTurn = nil
	end
	if photoModel then
		photoModel:Destroy()
		photoModel = nil
	end
	if photoCushion then
		photoCushion:Destroy()
		photoCushion = nil
	end
end

-- The cat sitting on a cushion, swaying gently towards the camera. Particles do
-- not draw in a ViewportFrame, so Legendary cats get a gold frame instead.
local function takePhoto()
	stopPhoto()
	photoModel = CatModel.build(stray.coat, Vector3.new(0, 0.9, 0))
	for _, d in photoModel:GetDescendants() do
		if d:IsA("ParticleEmitter") then
			d:Destroy()
		end
	end
	local cushion = Instance.new("Part")
	cushion.Name = "Cushion"
	cushion.Shape = Enum.PartType.Cylinder
	cushion.Size = Vector3.new(0.5, 4.2, 4.2)
	cushion.CFrame = CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, math.rad(90))
	cushion.Color = PINK
	cushion.Material = Enum.Material.Fabric
	cushion.Anchored = true
	cushion.Parent = photo
	photoCushion = cushion
	photoModel.Parent = photo
	photoCamera.CFrame = CFrame.lookAt(Vector3.new(4.2, 2.6, -5.4), Vector3.new(0, 1.0, 0.1)) -- three-quarter view
	frame.Color = if stray.rarity == "Legendary" then GOLD else Color3.new(1, 1, 1)
	frame.Thickness = if stray.rarity == "Legendary" then 4 else 3
	-- No physics runs in a ViewportFrame, so welds do not carry the other
	-- parts: move the whole model.
	local model = photoModel
	local start = os.clock()
	photoTurn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - start
		model:PivotTo(CFrame.new(0, 0.9 + math.abs(math.sin(t * 2)) * 0.08, 0) * CFrame.Angles(0, math.rad(28) * math.sin(t * 0.8), 0))
	end)
end

local function openNaming()
	if not (stray and stray.ready) then
		return
	end
	naming = true
	context.Enabled = false -- typing "c" in the search box must not toggle Sneak
	namePanel.Visible = true
	local girl = stray.gender == "Girl"
	local she = if girl then "she" else "he"
	local She = if girl then "She" else "He"
	nameTitle.Text = if girl then "♥ It's a girl! ♥" else "♥ It's a boy! ♥"
	local described = rarityWord(stray.rarity) .. CatConfig.coatLabel(stray.coat) .. " cat"
	nameSub.Text = (if string.match(described, "^[AEIOUaeiou]") then "An " else "A ") .. described
	local area = RescueConfig.Areas[stray.area]
	local where = if area then "Found near " .. area.label else ""
	nameDetail.Text = if stray.personality then stray.personality .. " · " .. where else where
	local line = WARM_LINES[stray.personality] or "{She} trusts you now."
	local warm = line:gsub("{She}", She):gsub("{she}", she)
	nameWarm.Text = if stray.full then warm else warm .. " Pick a name for " .. (if girl then "her." else "him.")
	takePhoto()
	local full = stray.full == true
	fullText.Visible = full
	listSize.Visible = not full
	search.Visible = not full
	nameList.Visible = not full
	welcome.Visible = not full
	nameStatus.Text = ""
	if not full then
		chosen = nil
		search.Text = ""
		suggestions = CatNames.suggest(9, function()
			return math.random()
		end)
		paintNames()
	end
end

local function closeNaming()
	naming = false
	namePanel.Visible = false
	search:ReleaseFocus()
	stopPhoto()
end

search:GetPropertyChangedSignal("Text"):Connect(function()
	if namePanel.Visible then
		paintNames()
	end
end)
nameClose.Activated:Connect(closeNaming)
nameButton.Activated:Connect(openNaming)
welcome.Activated:Connect(function()
	if not chosen then
		nameStatus.Text = "Pick a name first"
		return
	end
	pendingName = chosen
	welcome.Text = "..."
	strayAction:FireServer("name", chosen)
end)

---------------------------------------------------------------------------
-- Messages from the server
---------------------------------------------------------------------------

local function announce()
	if not stray then
		return
	end
	local area = RescueConfig.Areas[stray.area]
	local where = area and area.label or "nearby"
	local special = stray.rarity == "Rare" or stray.rarity == "Legendary"
	local text = (if special then "You hear a very special cat near " else "You hear a cat near ") .. where .. "…"
	if stray.full then
		text ..= " Your cafe is full."
	end
	showBanner(text, "appear")
	playMeow()
end

strayUpdate.OnClientEvent:Connect(function(update)
	if type(update) ~= "table" then
		return
	end
	local kind = update.kind
	if kind == "appear" then
		stray = update
		drawStray()
		announce()
	elseif not stray and kind ~= "result" then
		return
	elseif kind == "move" then
		stray.spot = update.spot
		moveStray()
	elseif kind == "hearts" then
		stray.hearts = update.hearts
		stray.max = update.max
		if heartsLabel then
			heartsLabel.Text = heartsText(stray.hearts, stray.max)
		end
		popHearts(update.delta or 0)
	elseif kind == "hint" then
		showBanner(update.text, "hint")
	elseif kind == "calm" then
		showBanner("They're calm for a minute.", "note", 4)
	elseif kind == "ready" then
		stray.ready = true
		stray.gender = update.gender
		stray.personality = update.personality
		stray.full = update.full
		MiniGames.close()
		openNaming()
	elseif kind == "game" then
		if update.ok then
			nextGameAt = os.clock() + (update.wait or RescueConfig.GAME_WAIT)
			if update.gained and update.gained > 0 then
				local text = "+" .. heartAmount(update.gained) .. " ♥"
				if update.favourite then
					text ..= "  They loved that!"
					sparkleStray()
				end
				showBanner(text, "note", 4)
			end
		elseif update.reason then
			showBanner(update.reason, "note", 3)
		end
	elseif kind == "gone" then
		MiniGames.close()
		joinedGender = stray.gender
		stray = nil
		removeStray()
	elseif kind == "result" then
		if update.action == "name" then
			if update.ok then
				closeNaming()
				local name = pendingName or "Your new cat"
				local pronoun = if joinedGender == "Boy" then "He's" elseif joinedGender == "Girl" then "She's" else "They're"
				showBanner(name .. " joined your cafe! " .. pronoun .. " settling in.", "note", 6)
			else
				nameStatus.Text = update.reason or "Try again"
				welcome.Text = if chosen then "Welcome home, " .. chosen .. "!" else "Welcome home!"
				if update.reason == "Cafe full" and stray then
					stray.full = true
					openNaming()
				end
			end
		elseif update.action == "treat" and not update.ok and update.reason then
			showBanner(update.reason, "note", 3)
		end
	end
end)

-- One pass of the picker and a game. Runs inside pcall, so an error can
-- never leave the rescue buttons hidden.
local function playOnce()
	local gameId = MiniGames.pick(gui)
	if not (gameId and stray) then
		return
	end
	local ok, reply = pcall(function()
		return startMiniGame:InvokeServer(gameId)
	end)
	if ok and type(reply) == "table" and reply.ok then
		-- The stray turns to look at the player for the close-up.
		if strayModel and strayRest then
			local facing = facePlayer(strayRest)
			strayRest = facing -- also stops any act in progress
			TweenService:Create(strayModel.PrimaryPart, TweenInfo.new(0.3, Enum.EasingStyle.Quad), { CFrame = facing }):Play()
			task.wait(0.3)
		end
		-- The stray may have filled up (or gone) while the game was starting:
		-- then the naming card comes first and no game opens over it.
		if not stray or stray.ready or naming then
			return
		end
		local result = MiniGames.play(gameId, gui, { model = strayModel })
		if result then
			endMiniGame:FireServer(reply.token, result)
		end
	elseif ok and type(reply) == "table" then
		if reply.wait and reply.wait > 0 then
			nextGameAt = os.clock() + reply.wait
		end
		showBanner(reply.reason or "Try again", "note", 3)
	end
end

playButton.Activated:Connect(function()
	if playing or not stray or os.clock() < nextGameAt then
		return
	end
	playing = true
	holdStill(true)
	local ok, err = pcall(playOnce)
	if not ok then
		MiniGames.close()
		warn("Mini game stopped: " .. tostring(err))
	end
	playing = false
	holdStill(false)
end)

treatButton.Activated:Connect(function()
	if (player:GetAttribute("Treats") or 0) > 0 then
		strayAction:FireServer("treat")
	else
		showBanner("No treats. Buy some in the shop.", "note", 3)
	end
end)

---------------------------------------------------------------------------
-- Where the player is: the Sneak button, and the stray buttons
---------------------------------------------------------------------------

local function paintTreatButton()
	local held = player:GetAttribute("Treats") or 0
	treatButton.Text = if held > 0 then "Give treat (" .. held .. ")" else "No treats"
	treatButton.BackgroundColor3 = if held > 0 then LIGHT_PINK else SOFT
	treatButton.TextColor3 = if held > 0 then BERRY else MUTED
end
player:GetAttributeChangedSignal("Treats"):Connect(paintTreatButton)
paintTreatButton()

local elapsed = 0
RunService.Heartbeat:Connect(function(dt)
	elapsed += dt
	if elapsed < 0.2 then
		return
	end
	elapsed = 0
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local area = root and RescueConfig.areaAt(root.Position)
	if area ~= currentArea then
		currentArea = area
		if not area and sneaking then
			setSneaking(false)
		end
		if area and stray and area == stray.area and bannerKind == "appear" then
			banner.Visible = false
		end
	end
	sneakButton.Visible = area ~= nil
	context.Enabled = area ~= nil and not naming

	local near = false
	if root and stray then
		local offset = RescueConfig.spotPosition(stray.area, stray.spot) - root.Position
		near = Vector3.new(offset.X, 0, offset.Z).Magnitude <= RescueConfig.CLOSE_DISTANCE
	end
	treatButton.Visible = near and not stray.ready
	playButton.Visible = near and not stray.ready and not naming and not playing
	actions.Visible = not playing -- the game's strip sits where the column is
	local wait = math.ceil(nextGameAt - os.clock())
	playButton.Text = if wait > 0 then "Play (" .. wait .. ")" else "Play"
	playButton.BackgroundColor3 = if wait > 0 then SOFT else LIGHT_PINK
	playButton.TextColor3 = if wait > 0 then MUTED else BERRY
	playButton.AutoButtonColor = wait <= 0
	nameButton.Visible = near and stray ~= nil and stray.ready == true and not naming
end)

-- A stray already waiting from an earlier visit.
task.spawn(function()
	local ok, info = pcall(function()
		return getStray:InvokeServer()
	end)
	if ok and type(info) == "table" then
		stray = info
		drawStray()
		announce()
	end
end)
