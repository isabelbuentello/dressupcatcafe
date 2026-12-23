-- ModuleScript: StarterPlayer > StarterPlayerScripts > MiniGames
-- The mini games played near a stray (step 4b). The picker is a card; a game
-- is played in a close-up of the stray itself, with a small strip of
-- instructions at the bottom of the screen. A game grades itself with
-- MiniGameRules and returns "good", "okay" or "miss"; RescueClient sends that
-- to the server, which decides the hearts. All four games are built.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local RescueConfig = require(ReplicatedStorage:WaitForChild("RescueConfig"))
local MiniGameRules = require(ReplicatedStorage:WaitForChild("MiniGameRules"))

local MiniGames = {}

-- Same palette and fonts as the shop and the naming card.
local CREAM = Color3.fromRGB(255, 248, 243)
local PINK = Color3.fromRGB(242, 140, 176)
local DEEP_PINK = Color3.fromRGB(214, 112, 150)
local INK = Color3.fromRGB(78, 62, 66)
local MUTED = Color3.fromRGB(150, 132, 136)
local SOFT = Color3.fromRGB(238, 226, 220)

local RESULT_TEXT = { good = "Good!", okay = "Okay!", miss = "Missed — that's fine!" }

-- The open picker or game: { frame, done, cleanups }. Closing it runs every
-- clean-up (camera back, eyes open) and returns nil to whoever is waiting.
local current = nil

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
	l.TextWrapped = true
	l.Parent = parent
	return l
end

local function button(parent, text, color, textColor)
	local b = Instance.new("TextButton")
	b.BackgroundColor3 = color
	b.TextColor3 = textColor or Color3.new(1, 1, 1)
	b.Font = Enum.Font.FredokaOne
	b.TextSize = 18
	b.AutoButtonColor = true
	b.Text = text
	b.Parent = parent
	round(b, 12)
	return b
end

local function open(frame)
	local entry = { frame = frame, done = Instance.new("BindableEvent"), cleanups = {} }
	current = entry
	return entry
end

-- Ends the open picker or game with a value (nil when closed).
local function settle(entry, value)
	if current ~= entry then
		return
	end
	current = nil
	for _, cleanUp in entry.cleanups do
		cleanUp()
	end
	entry.frame:Destroy()
	entry.done:Fire(value)
end

-- Closes whatever is open; a game closed this way returns nil.
function MiniGames.close()
	if current then
		settle(current, nil)
	end
end

local function closeButton(parent, entry, size)
	local close = button(parent, "X", SOFT, INK)
	close.Name = "Close"
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.fromScale(1, 0)
	close.Size = UDim2.fromOffset(size, size)
	close.Activated:Connect(function()
		settle(entry, nil)
	end)
	return close
end

---------------------------------------------------------------------------
-- The picker: a card in the middle of the screen
---------------------------------------------------------------------------

-- Games with a close-up so far; the others show as "Coming soon".
MiniGames.Built = { Blink = true, Feather = true, Toss = true, Scratch = true }

-- Shows the four games and yields until one is picked (its id) or the
-- picker is closed (nil). It never says which game the stray likes best.
function MiniGames.pick(parent: ScreenGui): string?
	MiniGames.close()
	local frame = Instance.new("Frame")
	frame.Name = "MiniGame"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(0.94, 0.9)
	frame.BackgroundColor3 = CREAM
	frame.ZIndex = 5 -- above the corner banner, which can overlap it on a phone
	frame.Parent = parent
	round(frame, 18)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(520, 320)
	limit.Parent = frame
	local pad = Instance.new("UIPadding")
	for _, side in { "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight" } do
		pad[side] = UDim.new(0, 16)
	end
	pad.Parent = frame
	local entry = open(frame)

	local heading = label(frame, "Play with them", 24, PINK)
	heading.Name = "Title"
	heading.Size = UDim2.new(1, -48, 0, 30)
	heading.TextXAlignment = Enum.TextXAlignment.Left
	closeButton(frame, entry, 36)
	local line = label(frame, "Pick a game. Every cat has a favourite.", 15, MUTED, Enum.Font.Gotham)
	line.Position = UDim2.fromOffset(0, 34)
	line.Size = UDim2.new(1, -48, 0, 20)
	line.TextXAlignment = Enum.TextXAlignment.Left

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromOffset(0, 62)
	body.Size = UDim2.new(1, 0, 1, -62)
	body.Parent = frame
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.5, -5, 0.5, -5)
	grid.CellPadding = UDim2.fromOffset(10, 10)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = body
	for order, id in RescueConfig.GAME_ORDER do
		local info = RescueConfig.MiniGames[id]
		local built = MiniGames.Built[id] == true
		local card = button(body, "", if built then Color3.new(1, 1, 1) else SOFT)
		card.Name = id
		card.LayoutOrder = order
		card.AutoButtonColor = built
		local title = label(card, info.title, 18, if built then INK else MUTED)
		title.Position = UDim2.fromOffset(12, 8)
		title.Size = UDim2.new(1, -24, 0, 22)
		title.TextXAlignment = Enum.TextXAlignment.Left
		local blurb = label(card, if built then info.blurb else "Coming soon", 13, MUTED, Enum.Font.Gotham)
		blurb.Position = UDim2.fromOffset(12, 32)
		blurb.Size = UDim2.new(1, -24, 1, -40)
		blurb.TextXAlignment = Enum.TextXAlignment.Left
		blurb.TextYAlignment = Enum.TextYAlignment.Top
		if built then
			card.Activated:Connect(function()
				settle(entry, id)
			end)
		end
	end
	return entry.done.Event:Wait()
end

---------------------------------------------------------------------------
-- The close-up and the instruction strip
---------------------------------------------------------------------------

local CLOSE_UP_SECONDS = 0.6

-- Where the camera sits and looks, in the stray's own space (it faces -Z).
-- `area` is the box the player needs to see, sampled for anything in the way.
local FACE_VIEW = {
	eye = CFrame.new(0.9, 1.55, -5.6), -- a little to the side and above, like leaning in
	look = CFrame.new(0, 0.85, -1.8),
	area = { xs = { -0.9, 0, 0.9 }, ys = { 0.2, 0.9, 1.6 }, zs = { -2, 0 } },
}
local FEATHER_VIEW = {
	eye = CFrame.new(1.6, 3.6, -11), -- further back, to see the circle on the ground too
	look = CFrame.new(0, 0.2, -2.8),
	area = { xs = { -3.6, -1.8, 0, 1.8, 3.6 }, ys = { 0.1, 1, 2.2 }, zs = { -5.3, -3.8, -2, 0 } },
}
local TOSS_VIEW = {
	eye = CFrame.new(1.4, 3.4, -10.5), -- wide enough to see a treat land to either side
	look = CFrame.new(0, 0.3, -2.4),
	area = { xs = { -4, -2, 0, 2, 4 }, ys = { 0.1, 1, 2.2 }, zs = { -4, -2.3, 0 } },
}

local BIG_MODEL = 25 -- studs across; anything larger (a whole rescue area) is hidden part by part

-- The world's AABB top of a part, for telling the ground apart from things on it.
local function topOf(part)
	local s = part.Size
	local _, y, _, _, _, _, r10, r11, r12 = part.CFrame:GetComponents()
	return y + 0.5 * (math.abs(r10) * s.X + math.abs(r11) * s.Y + math.abs(r12) * s.Z)
end

-- Everything between the camera and the play area, hidden on this screen only.
-- Whole props go (a dumpster, a tree), unless they belong to something huge.
local function hideBlockers(model, eye, view, hidden)
	local body = model.PrimaryPart
	local groundY = body.Position.Y - body.Size.Y / 2
	local exclude = { model }
	local character = Players.LocalPlayer.Character
	if character then
		table.insert(exclude, character)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local done = {}
	local function hide(part)
		if done[part] then
			return
		end
		done[part] = true
		table.insert(exclude, part)
		if topOf(part) <= groundY + 0.25 then
			return -- the ground or a kerb under the play area
		end
		local owner = part:FindFirstAncestorWhichIsA("Model")
		local targets = part:GetDescendants()
		table.insert(targets, part)
		if owner and owner ~= workspace and owner:GetExtentsSize().Magnitude <= BIG_MODEL then
			targets = owner:GetDescendants()
		end
		for _, thing in targets do
			if (thing:IsA("BasePart") or thing:IsA("Decal") or thing:IsA("Texture")) and thing.LocalTransparencyModifier < 1 then
				thing.LocalTransparencyModifier = 1
				table.insert(hidden, thing)
			elseif thing:IsA("SurfaceGui") and thing.Enabled then
				thing.Enabled = false -- a sign's words would float on without it
				table.insert(hidden, thing)
			end
		end
	end
	-- Something the camera itself would sit inside.
	for _, part in workspace:GetPartBoundsInRadius(eye, 1.5) do
		if not part:IsDescendantOf(model) and not (character and part:IsDescendantOf(character)) then
			hide(part)
		end
	end
	local area = view.area
	for _, x in area.xs do
		for _, y in area.ys do
			for _, z in area.zs do
				local target = (body.CFrame * CFrame.new(x, y, z)).Position
				for _ = 1, 6 do -- several things can be in a row
					params.FilterDescendantsInstances = exclude
					local hit = workspace:Raycast(eye, target - eye, params)
					if not hit or not hit.Instance:IsA("BasePart") then
						break
					end
					hide(hit.Instance)
				end
			end
		end
	end
end

-- Eases the camera to the stray. Returns the clean-up that eases it back
-- and hands the camera to the player again.
local function closeUp(model, view)
	view = view or FACE_VIEW
	local camera = workspace.CurrentCamera
	local body = model.PrimaryPart
	local before = camera.CFrame
	local face = body.CFrame * view.look
	local eye = body.CFrame * view.eye
	camera.CameraType = Enum.CameraType.Scriptable
	-- The camera stands about where the player does, so hide their own
	-- character from their own view (others still see it).
	local hidden = {}
	local character = Players.LocalPlayer.Character
	if character then
		for _, part in character:GetDescendants() do
			if part:IsA("BasePart") or part:IsA("Decal") then
				part.LocalTransparencyModifier = 1
				table.insert(hidden, part)
			end
		end
	end
	hideBlockers(model, eye.Position, view, hidden)
	TweenService:Create(camera, TweenInfo.new(CLOSE_UP_SECONDS, Enum.EasingStyle.Sine), {
		CFrame = CFrame.lookAt(eye.Position, face.Position),
	}):Play()
	return function()
		for _, thing in hidden do
			if thing:IsA("SurfaceGui") then
				thing.Enabled = true
			else
				thing.LocalTransparencyModifier = 0
			end
		end
		TweenService:Create(camera, TweenInfo.new(0.4, Enum.EasingStyle.Sine), { CFrame = before }):Play()
		task.delay(0.4, function()
			if camera.CameraType == Enum.CameraType.Scriptable then
				camera.CameraType = Enum.CameraType.Custom
			end
		end)
	end
end

-- A small cream strip along the bottom: title, one line, an action button
-- on the right. Returns the line and the button for the game to fill in.
local function strip(parent, frame, title, instruction, actionText)
	frame.Name = "MiniGame"
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.new(0.5, 0, 1, -12)
	frame.Size = UDim2.new(0.94, 0, 0, 92)
	frame.BackgroundColor3 = CREAM
	frame.ZIndex = 5
	frame.Parent = parent
	round(frame, 16)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(560, 92)
	limit.Parent = frame
	local pad = Instance.new("UIPadding")
	for _, side in { "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight" } do
		pad[side] = UDim.new(0, 12)
	end
	pad.Parent = frame

	local heading = label(frame, title, 20, PINK)
	heading.Name = "Title"
	heading.Size = UDim2.new(1, -250, 0, 24)
	heading.TextXAlignment = Enum.TextXAlignment.Left

	local line = label(frame, instruction, 14, INK, Enum.Font.Gotham)
	line.Name = "Instruction"
	line.Position = UDim2.fromOffset(0, 26)
	line.Size = UDim2.new(1, -250, 1, -26)
	line.TextXAlignment = Enum.TextXAlignment.Left
	line.TextYAlignment = Enum.TextYAlignment.Top

	local action = button(frame, actionText, PINK)
	action.Name = "Action"
	action.AnchorPoint = Vector2.new(1, 0.5)
	action.Position = UDim2.new(1, -44, 0.5, 0)
	action.Size = UDim2.fromOffset(190, 56)
	action.TextWrapped = true
	return line, action
end

-- A round clock that sits just above the strip's right corner. Its ring
-- drains from the top as time runs out, and it turns soft pink for the last
-- few seconds. Before the clock starts, a note says what starts it.
local CLOCK_PINK = Color3.fromRGB(255, 226, 236)
local CLOCK_WARN = 3 -- seconds left when it turns pink

local function clockBadge(frame, seconds, startsWhen)
	local badge = Instance.new("Frame")
	badge.Name = "Clock"
	badge.AnchorPoint = Vector2.new(1, 1)
	badge.Position = UDim2.new(1, 12, 0, -20) -- the strip's own corner, past its padding
	badge.Size = UDim2.fromOffset(54, 54)
	badge.BackgroundColor3 = CREAM
	badge.ZIndex = 6
	badge.Parent = frame
	round(badge, 27)
	local ring = Instance.new("UIStroke")
	ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ring.Thickness = 4
	ring.Color = PINK
	ring.Parent = badge
	local drain = Instance.new("UIGradient")
	drain.Rotation = 90 -- top to bottom
	drain.Parent = ring
	local number = label(badge, tostring(seconds), 24, INK)
	number.Name = "Seconds"
	number.Size = UDim2.fromScale(1, 1)
	number.ZIndex = 6

	local note = label(frame, startsWhen, 13, INK, Enum.Font.GothamMedium)
	note.Name = "ClockNote"
	note.AnchorPoint = Vector2.new(1, 0.5)
	note.Position = UDim2.new(1, -54, 0, -47)
	note.Size = UDim2.fromOffset(0, 26)
	note.AutomaticSize = Enum.AutomaticSize.X
	note.TextWrapped = false
	note.BackgroundTransparency = 0
	note.BackgroundColor3 = CREAM
	note.ZIndex = 6
	round(note, 13)
	local notePad = Instance.new("UIPadding")
	notePad.PaddingLeft = UDim.new(0, 10)
	notePad.PaddingRight = UDim.new(0, 10)
	notePad.Parent = note

	local clock = {}
	-- Shows the time left; `running` is false until the clock has started.
	function clock.set(left, running)
		left = math.clamp(left, 0, seconds)
		note.Visible = not running
		number.Text = tostring(math.ceil(left))
		local gone = 1 - left / seconds -- the share of the ring already drained, from the top
		if gone <= 0.001 then
			drain.Transparency = NumberSequence.new(0)
		elseif gone >= 0.999 then
			drain.Transparency = NumberSequence.new(1)
		else
			drain.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(gone, 1),
				NumberSequenceKeypoint.new(math.min(gone + 0.001, 0.999), 0),
				NumberSequenceKeypoint.new(1, 0),
			})
		end
		local warn = running and left <= CLOCK_WARN
		badge.BackgroundColor3 = if warn then CLOCK_PINK else CREAM
		number.TextColor3 = if warn then DEEP_PINK else INK
	end
	clock.set(seconds, false)
	return clock
end

-- Text that floats up over the stray's head and fades.
local function floatText(model, text, color, size)
	local tag = Instance.new("BillboardGui")
	tag.Name = "GameText"
	tag.Size = UDim2.fromOffset(320, 50)
	tag.StudsOffset = Vector3.new(0, 3.1, 0) -- just above the hearts meter
	local l = label(tag, text, size, color)
	l.Size = UDim2.fromScale(1, 1)
	l.TextStrokeTransparency = 0.4
	l.TextStrokeColor3 = Color3.new(1, 1, 1)
	tag.Parent = model.PrimaryPart
	TweenService:Create(tag, TweenInfo.new(1.4), { StudsOffset = Vector3.new(0, 4.1, 0) }):Play()
	TweenService:Create(l, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
	task.delay(1.5, function()
		tag:Destroy()
	end)
end

-- Shows the result over the cat for a moment, then ends the game with it.
local function finish(entry, model, result)
	if current ~= entry then
		return
	end
	entry.frame.Visible = false
	floatText(model, RESULT_TEXT[result], if result == "miss" then MUTED else PINK, if result == "miss" then 26 else 36)
	task.delay(1.2, function()
		settle(entry, result)
	end)
end

---------------------------------------------------------------------------
-- Slow blink: hold to close your eyes, let go when the cat blinks back.
-- Three rounds; a round counts if you let go within `okay` seconds.
---------------------------------------------------------------------------

local OPEN_EYE = Vector3.new(0.18, 0.25, 0.1)
local SHUT_EYE = Vector3.new(0.2, 0.04, 0.1)

local function playBlink(parent, context)
	local config = RescueConfig.MiniGames.Blink
	local model = context.model
	local entry = open(Instance.new("Frame"))
	local line, hold = strip(parent, entry.frame, config.title, "", "Hold to close your eyes")
	closeButton(entry.frame, entry, 36)
	table.insert(entry.cleanups, closeUp(model))

	local eyes = {}
	for _, name in { "LeftEye", "RightEye" } do
		local eye = model:FindFirstChild(name)
		if eye then
			table.insert(eyes, eye)
		end
	end
	local function setEyes(shut, seconds)
		for _, eye in eyes do
			TweenService:Create(eye, TweenInfo.new(seconds, Enum.EasingStyle.Sine), {
				Size = if shut then SHUT_EYE else OPEN_EYE,
			}):Play()
		end
	end
	table.insert(entry.cleanups, function()
		for _, eye in eyes do
			eye.Size = OPEN_EYE
		end
	end)

	local roundNumber = 1
	local caught = 0
	local holding = false
	local blinkAt = nil -- when the cat blinks back this round, while the player holds
	local catBlinked = false
	local over = false

	local function roundText()
		return "Blink " .. roundNumber .. " of " .. config.rounds .. ". "
	end
	line.Text = roundText() .. "Hold the button to close your eyes slowly."

	local function nextRound(text)
		if roundNumber >= config.rounds then
			over = true
			finish(entry, model, MiniGameRules.gradeHits(caught, config.rounds))
			return
		end
		roundNumber += 1
		blinkAt = nil
		catBlinked = false
		hold.Text = "Hold to close your eyes"
		hold.BackgroundColor3 = PINK
		line.Text = text .. " " .. roundText() .. "Hold again."
	end

	local function press()
		if over or holding then
			return
		end
		holding = true
		local range = config.blinkAfter
		blinkAt = os.clock() + range[1] + math.random() * (range[2] - range[1])
		catBlinked = false
		hold.Text = "Eyes closed…"
		hold.BackgroundColor3 = DEEP_PINK
		line.Text = roundText() .. "Keep them closed. Let go when the cat blinks back."
	end

	local function release()
		if over or not holding then
			return
		end
		holding = false
		local now = os.clock()
		if blinkAt and now >= blinkAt then
			local grade = MiniGameRules.gradeBlink(now - blinkAt)
			if grade ~= "miss" then
				caught += 1
				if roundNumber < config.rounds then -- the last round shows the result instead
					floatText(model, "♥", PINK, 30)
				end
				nextRound(if grade == "good" then "Perfect!" else "Nice!")
			else
				nextRound("A little late.")
			end
			return
		end
		-- Too early: no harm, the cat is still watching. Try this round again.
		blinkAt = nil
		hold.Text = "Hold to close your eyes"
		hold.BackgroundColor3 = PINK
		line.Text = roundText() .. "A little too soon. They're still watching. Try again!"
	end

	local function isPress(input)
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end
	hold.InputBegan:Connect(function(input)
		if isPress(input) then
			press()
		end
	end)
	-- Watched everywhere, so sliding off the button still counts as letting go.
	local ended = UserInputService.InputEnded:Connect(function(input)
		if isPress(input) then
			release()
		end
	end)

	local ticker = RunService.Heartbeat:Connect(function()
		if over or not blinkAt then
			return
		end
		local now = os.clock()
		if now >= blinkAt and not catBlinked then
			catBlinked = true
			setEyes(true, 0.35)
			line.Text = roundText() .. "They blinked back! Let go now."
			task.delay(0.9, function()
				setEyes(false, 0.35)
			end)
		end
		if holding and now - blinkAt > config.okay then
			-- Held too long: this round slips by, gently.
			holding = false
			nextRound("A little late.")
		end
	end)
	table.insert(entry.cleanups, function()
		ended:Disconnect()
		ticker:Disconnect()
	end)

	return entry.done.Event:Wait()
end

---------------------------------------------------------------------------
-- Feather wand: a feather drifts side to side over a circle in front of
-- the stray. Pounce while it is over the circle (the circle glows gold).
-- Three catches is good, one or two okay. The clock starts at the first
-- pounce, so there is no rush while reading.
---------------------------------------------------------------------------

local GOLD = Color3.fromRGB(255, 204, 92)
local RING_PINK = Color3.fromRGB(250, 196, 214)
local HOP_SECONDS = 0.4
local SWAT_SECONDS = 0.3

local function playFeather(parent, context)
	local config = RescueConfig.MiniGames.Feather
	local model = context.model
	local body = model.PrimaryPart
	local rest = body.CFrame
	local entry = open(Instance.new("Frame"))
	local line, pounce = strip(parent, entry.frame, config.title, "", "Pounce!")
	closeButton(entry.frame, entry, 36)
	local timer = clockBadge(entry.frame, config.length, "Clock starts at your first pounce")
	table.insert(entry.cleanups, closeUp(model, FEATHER_VIEW))

	-- The circle and the feather exist only on this player's screen.
	local ground = rest * CFrame.new(0, -body.Size.Y / 2 + 0.03, -3.8)
	local props = Instance.new("Folder")
	props.Name = "FeatherWand"
	local ring = Instance.new("Part")
	ring.Name = "Circle"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.06, config.circleRadius * 2, config.circleRadius * 2)
	ring.CFrame = ground * CFrame.Angles(0, 0, math.pi / 2)
	ring.Color = RING_PINK
	ring.Material = Enum.Material.SmoothPlastic
	ring.Transparency = 0.25
	ring.Anchored, ring.CanCollide, ring.CanQuery, ring.CanTouch, ring.CastShadow = true, false, false, false, false
	ring.Parent = props
	local feather = Instance.new("Part")
	feather.Name = "Feather"
	feather.Size = Vector3.new(0.3, 0.1, 1.4)
	feather.Color = PINK
	feather.Material = Enum.Material.SmoothPlastic
	feather.Anchored, feather.CanCollide, feather.CanQuery, feather.CanTouch = true, false, false, false
	feather.Parent = props
	local fluff = feather:Clone()
	fluff.Name = "Fluff"
	fluff.Size = Vector3.new(0.6, 0.08, 0.7)
	fluff.Color = Color3.new(1, 1, 1)
	fluff.Parent = props
	local cord = Instance.new("Part")
	cord.Name = "String"
	cord.Size = Vector3.new(0.04, 6, 0.04)
	cord.Color = INK
	cord.Anchored, cord.CanCollide, cord.CanQuery, cord.CanTouch, cord.CastShadow = true, false, false, false, false
	cord.Parent = props
	props.Parent = workspace
	table.insert(entry.cleanups, function()
		props:Destroy()
		if body.Parent then
			body.CFrame = rest
		end
	end)

	local started = os.clock()
	local firstPounce = nil
	local caught = 0
	local awayUntil = 0 -- after a catch the feather flutters off until then
	local lockedUntil = 0 -- after a pounce at nothing, a short wait
	local lastInside = -math.huge
	local hopAt, swatAt = -math.huge, -math.huge
	local over = false

	local function caughtText()
		return "Caught " .. caught .. " of " .. config.hitsNeeded .. "."
	end
	line.Text = "Pounce when the feather drifts over the circle and it glows gold."

	local function done()
		if over then
			return
		end
		over = true
		pounce.Active = false
		task.delay(HOP_SECONDS, function()
			finish(entry, model, MiniGameRules.gradeHits(caught, config.hitsNeeded))
		end)
	end

	local function press()
		local now = os.clock()
		if over or now < lockedUntil then
			return
		end
		firstPounce = firstPounce or now
		if now >= awayUntil and now - lastInside <= config.grace then
			caught += 1
			hopAt = now
			awayUntil = now + config.awaySeconds
			if caught >= config.hitsNeeded then
				line.Text = caughtText() .. " Got it every time!"
				done()
				return
			end
			floatText(model, "♥", PINK, 30)
			line.Text = caughtText() .. " Got it! Here it comes again…"
		else
			swatAt = now
			lockedUntil = now + config.lockout
			pounce.BackgroundColor3 = SOFT
			pounce.TextColor3 = MUTED
			line.Text = caughtText() .. " A swat at nothing. Wait for the gold!"
			task.delay(config.lockout, function()
				pounce.BackgroundColor3 = PINK
				pounce.TextColor3 = Color3.new(1, 1, 1)
			end)
		end
	end

	pounce.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			press()
		end
	end)

	local ticker = RunService.Heartbeat:Connect(function()
		local now = os.clock()
		local t = now - started
		-- The feather swings side to side and bobs a little.
		local x = config.sweep * math.sin(2 * math.pi * t / config.period)
		local y = 1.4 + 0.25 * math.sin(2 * math.pi * t / (config.period / 2))
		local lift = 0
		if now < awayUntil then
			-- Fluttering up and away after a catch, then back down.
			local k = 1 - (awayUntil - now) / config.awaySeconds
			lift = 5 * math.sin(math.pi * k)
		end
		local spin = math.sin(t * 5) * 0.5
		local at = ground * CFrame.new(x, y + lift, 0) * CFrame.Angles(0.4, spin, 0.3 * math.sin(t * 3))
		feather.CFrame = at
		fluff.CFrame = at * CFrame.new(0, 0, 0.7)
		cord.CFrame = CFrame.new(at.Position + Vector3.new(0, 3, 0))

		local inside = lift == 0 and math.abs(x) <= config.circleRadius
		if inside then
			lastInside = now
		end
		local glowing = inside and not over
		ring.Color = if glowing then GOLD else RING_PINK
		ring.Material = if glowing then Enum.Material.Neon else Enum.Material.SmoothPlastic

		-- The cat watches the feather, hops on a catch and swats on a miss.
		if body.Parent then
			local yaw = -math.atan2(x, 3.8) * 0.7
			local pose = CFrame.new()
			local hop = now - hopAt
			if hop < HOP_SECONDS then
				local s = math.sin(math.pi * hop / HOP_SECONDS)
				pose = CFrame.new(0, 0.6 * s, -1.2 * s)
			end
			local swat = now - swatAt
			if swat < SWAT_SECONDS then
				yaw += 0.35 * math.sin(2 * math.pi * swat / SWAT_SECONDS)
			end
			body.CFrame = rest * pose * CFrame.Angles(0, yaw, 0)
		end

		if firstPounce and not over then
			timer.set(config.length - (now - firstPounce), true)
			if now - firstPounce >= config.length then
				line.Text = caughtText() .. " Time's up!"
				done()
			end
		end
	end)
	table.insert(entry.cleanups, function()
		ticker:Disconnect()
	end)

	return entry.done.Event:Wait()
end

---------------------------------------------------------------------------
-- Treat toss: a heart slides along a bar in the strip. Tap to stop it and
-- toss a pretend treat. Green lands at the cat's paws, yellow a little to
-- the side; both get eaten. Three tosses, untimed.
---------------------------------------------------------------------------

local BAR_GREY = Color3.fromRGB(236, 226, 222)
local BAR_YELLOW = Color3.fromRGB(255, 222, 140)
local BAR_GREEN = Color3.fromRGB(150, 214, 140)
local TREAT_BROWN = Color3.fromRGB(176, 118, 70)
local FLIGHT_SECONDS = 0.6

local function playToss(parent, context)
	local config = RescueConfig.MiniGames.Toss
	local model = context.model
	local body = model.PrimaryPart
	local rest = body.CFrame
	local entry = open(Instance.new("Frame"))
	local line, tossButton = strip(parent, entry.frame, config.title, "", "Toss!")
	closeButton(entry.frame, entry, 36)
	table.insert(entry.cleanups, closeUp(model, TOSS_VIEW))

	-- The bar sits under the title; the line moves below it.
	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.Position = UDim2.fromOffset(0, 30)
	bar.Size = UDim2.new(1, -250, 0, 16)
	bar.BackgroundColor3 = BAR_GREY
	bar.ZIndex = 5
	bar.Parent = entry.frame
	round(bar, 8)
	local function zone(name, halfWidth, color)
		local z = Instance.new("Frame")
		z.Name = name
		z.AnchorPoint = Vector2.new(0.5, 0)
		z.Position = UDim2.fromScale(0.5, 0)
		z.Size = UDim2.fromScale(halfWidth * 2, 1)
		z.BackgroundColor3 = color
		z.BorderSizePixel = 0
		z.ZIndex = 5
		z.Parent = bar
		round(z, 8)
		return z
	end
	zone("Yellow", config.yellow, BAR_YELLOW)
	zone("Green", config.green, BAR_GREEN)
	local marker = label(bar, "♥", 26, DEEP_PINK)
	marker.Name = "Marker"
	marker.AnchorPoint = Vector2.new(0.5, 0.5)
	marker.Size = UDim2.fromOffset(26, 26)
	marker.Position = UDim2.fromScale(0, 0.5)
	marker.TextStrokeTransparency = 0.3
	marker.TextStrokeColor3 = Color3.new(1, 1, 1)
	marker.ZIndex = 6
	line.Position = UDim2.fromOffset(0, 52)
	line.Size = UDim2.new(1, -250, 0, 18)
	line.TextSize = 13

	local treat = Instance.new("Part")
	treat.Name = "PretendTreat"
	treat.Size = Vector3.new(0.5, 0.3, 0.35)
	treat.Color = TREAT_BROWN
	treat.Material = Enum.Material.SmoothPlastic
	treat.Anchored, treat.CanCollide, treat.CanQuery, treat.CanTouch = true, false, false, false
	treat.Transparency = 1
	treat.Parent = workspace
	table.insert(entry.cleanups, function()
		treat:Destroy()
		if body.Parent then
			body.CFrame = rest
		end
	end)

	local roundNumber = 1
	local caught = 0
	local slide = 0 -- seconds the heart has slid, paused while a treat flies
	local position = 0
	local toss = nil -- { at, from, to, grade, side } while a treat is in the air or being eaten
	local over = false

	local function roundText()
		return "Toss " .. roundNumber .. " of " .. config.rounds .. ". "
	end
	line.Text = roundText() .. "Tap Toss! while the heart is in the green."

	local function press()
		if over or toss then
			return
		end
		local grade = MiniGameRules.gradeToss(position)
		-- The stray faces the camera, so its own +X is the screen's left:
		-- a heart stopped on the left of the bar lands the treat on the left.
		local side = if position < 0.5 then 1 else -1
		local floorY = -body.Size.Y / 2 + 0.15
		local landing = if grade == "good"
			then CFrame.new(0, floorY, -2.3)
			elseif grade == "okay" then CFrame.new(1.7 * side, floorY, -2.2)
			else CFrame.new(3.8 * side, floorY, -3.6)
		local camera = workspace.CurrentCamera.CFrame
		toss = {
			at = os.clock(),
			from = (camera * CFrame.new(0, -1.5, -2)).Position,
			to = (rest * landing).Position,
			grade = grade,
			side = side,
		}
		treat.Transparency = 0
		tossButton.BackgroundColor3 = SOFT
		tossButton.TextColor3 = MUTED
	end

	local function tossDone()
		local grade = toss.grade
		toss = nil
		treat.Transparency = 1
		tossButton.BackgroundColor3 = PINK
		tossButton.TextColor3 = Color3.new(1, 1, 1)
		local text = if grade == "good" then "Perfect!" elseif grade == "okay" then "Nice!" else "A little wide."
		if grade ~= "miss" then
			caught += 1
		end
		if roundNumber >= config.rounds then
			over = true
			line.Text = text
			finish(entry, model, MiniGameRules.gradeHits(caught, config.rounds))
			return
		end
		if grade ~= "miss" then
			floatText(model, "♥", PINK, 30)
		end
		roundNumber += 1
		line.Text = text .. " " .. roundText() .. "Tap Toss! in the green."
	end

	tossButton.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			press()
		end
	end)

	local last = os.clock()
	local ticker = RunService.Heartbeat:Connect(function()
		local now = os.clock()
		local dt = now - last
		last = now
		if over then
			return
		end
		if not toss then
			-- The heart slides end to end and back, evenly.
			slide += dt
			local phase = (slide % config.period) / config.period
			position = if phase < 0.5 then phase * 2 else 2 - phase * 2
			marker.Position = UDim2.fromScale(position, 0.5)
			return
		end

		local t = now - toss.at
		local pose = CFrame.new()
		if t < FLIGHT_SECONDS then
			-- The treat arcs from the bottom of the screen to where it lands.
			local k = t / FLIGHT_SECONDS
			local spot = toss.from:Lerp(toss.to, k) + Vector3.new(0, 3 * math.sin(math.pi * k), 0)
			treat.CFrame = CFrame.new(spot) * CFrame.Angles(k * 6, k * 4, 0)
		else
			treat.CFrame = CFrame.new(toss.to)
			local e = (t - FLIGHT_SECONDS) / (config.tossSeconds - FLIGHT_SECONDS) -- 0 to 1 while eating
			local s = math.sin(math.pi * math.clamp(e, 0, 1))
			if toss.grade == "good" then
				-- A hop to the treat, then a munch.
				pose = CFrame.new(0, 0.3 * s, -0.7 * s) * CFrame.Angles(-0.25 * math.abs(math.sin(e * 9)), 0, 0)
			elseif toss.grade == "okay" then
				-- A lazy shuffle to the side to reach it.
				pose = CFrame.new(0.7 * toss.side * s, 0, -0.5 * s) * CFrame.Angles(-0.2 * math.abs(math.sin(e * 9)), -0.5 * toss.side * s, 0)
			else
				-- Too far: a look over, then back.
				pose = CFrame.Angles(0, -0.6 * toss.side * s, 0)
			end
			if toss.grade ~= "miss" and e > 0.5 then
				treat.Transparency = 1 -- eaten
			end
		end
		if body.Parent then
			body.CFrame = rest * pose
		end
		if t >= config.tossSeconds then
			if body.Parent then
				body.CFrame = rest
			end
			tossDone()
		end
	end)
	table.insert(entry.cleanups, function()
		ticker:Disconnect()
	end)

	return entry.done.Event:Wait()
end

---------------------------------------------------------------------------
-- Chin scratches: three spots on the cat's face (both cheeks and the chin)
-- light up one at a time, in a random order. Tap the lit spot to scratch it;
-- the cat leans in and purrs. All three is good, one or two okay. Untimed
-- overall: Start begins the run, and each spot is lit for `glow` seconds.
---------------------------------------------------------------------------

-- In the head's own space; the head faces -Z like the body, and its front
-- face is at z = -0.55 and coat patches sit at -0.6, so the spots float
-- just in front of both. The cat's +X is the screen's left.
local SCRATCH_SPOTS = {
	{ name = "CheekA", offset = Vector3.new(0.4, -0.25, -0.75), pose = CFrame.Angles(0, 0.12, -0.16) },
	{ name = "Chin", offset = Vector3.new(0, -0.48, -0.75), pose = CFrame.Angles(0.2, 0, 0) },
	{ name = "CheekB", offset = Vector3.new(-0.4, -0.25, -0.75), pose = CFrame.Angles(0, -0.12, 0.16) },
}
local SPOT_STUDS = 0.75 -- the tap target; the dot drawn inside it is smaller
local SPOT_IDLE = Color3.fromRGB(250, 196, 214)
local SQUINT_EYE = Vector3.new(0.2, 0.07, 0.1)

local function playScratch(parent, context)
	local config = RescueConfig.MiniGames.Scratch
	local model = context.model
	local body = model.PrimaryPart
	local rest = body.CFrame
	local head = model:FindFirstChild("Head") or body
	local entry = open(Instance.new("Frame"))
	local line, startButton = strip(parent, entry.frame, config.title, "", "Start")
	closeButton(entry.frame, entry, 36)
	table.insert(entry.cleanups, closeUp(model))

	local eyes = {}
	for _, name in { "LeftEye", "RightEye" } do
		local eye = model:FindFirstChild(name)
		if eye then
			table.insert(eyes, eye)
		end
	end

	-- One spot drawn on the face per place. Taps are checked against the lit
	-- spot's circle on screen (buttons inside a BillboardGui did not get clicks).
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local spots = {}
	for _, info in SCRATCH_SPOTS do
		local anchor = Instance.new("Attachment")
		anchor.Name = "Scratch" .. info.name
		anchor.Position = info.offset
		anchor.Parent = head
		local tag = Instance.new("BillboardGui")
		tag.Name = "Scratch" .. info.name
		tag.Adornee = anchor
		tag.Size = UDim2.fromScale(SPOT_STUDS, SPOT_STUDS) -- studs, so it stays on the face
		tag.AlwaysOnTop = false -- drawn on top it did not show at all; the face is clear in front
		tag.ResetOnSpawn = false
		tag.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		tag.Parent = playerGui
		local dot = Instance.new("Frame")
		dot.Name = "Dot"
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Position = UDim2.fromScale(0.5, 0.5)
		dot.Size = UDim2.fromScale(0.45, 0.45)
		dot.BackgroundColor3 = SPOT_IDLE
		dot.BackgroundTransparency = 0.45
		dot.Parent = tag
		round(dot, 999)
		local ring = Instance.new("UIStroke")
		ring.Color = Color3.new(1, 1, 1)
		ring.Thickness = 2
		ring.Transparency = 1
		ring.Parent = dot
		table.insert(spots, { info = info, anchor = anchor, tag = tag, dot = dot, ring = ring })
	end
	table.insert(entry.cleanups, function()
		for _, spot in spots do
			spot.tag:Destroy()
			spot.anchor:Destroy()
		end
		for _, eye in eyes do
			eye.Size = OPEN_EYE
		end
		if body.Parent then
			body.CFrame = rest
		end
	end)

	-- A fresh random order each game.
	local order = { 1, 2, 3 }
	for i = #order, 2, -1 do
		local j = math.random(i)
		order[i], order[j] = order[j], order[i]
	end

	local index = 0 -- which spot in `order` is up
	local phase = "ready" -- ready, gap, lit, purr, over
	local phaseAt = 0
	local caught = 0
	local purrSpot = nil

	local function spotText()
		return "Spot " .. index .. " of " .. config.spots .. ". "
	end
	line.Text = "Three spots will glow on their face, one at a time. Press Start, then tap each one."

	local function setLit(spot, lit)
		spot.dot.BackgroundColor3 = if lit then PINK else SPOT_IDLE
		spot.dot.BackgroundTransparency = if lit then 0 else 0.45
		spot.dot.Size = UDim2.fromScale(0.45, 0.45)
		spot.ring.Transparency = if lit then 0 else 1
	end

	local function nextSpot(text)
		if index >= config.spots then
			phase = "over"
			line.Text = text
			for _, spot in spots do
				spot.tag.Enabled = false
			end
			finish(entry, model, MiniGameRules.gradeHits(caught, config.spots))
			return
		end
		index += 1
		phase = "gap"
		phaseAt = os.clock()
		line.Text = (if text then text .. " " else "") .. spotText() .. "Watch for the glow."
	end

	local function setEyes(size, seconds)
		for _, eye in eyes do
			TweenService:Create(eye, TweenInfo.new(seconds, Enum.EasingStyle.Sine), { Size = size }):Play()
		end
	end

	local function scratch(spot)
		caught += 1
		setLit(spot, false)
		if index >= config.spots then
			nextSpot("Purr…")
			return
		end
		floatText(model, "purr ♥", PINK, 28)
		setEyes(SQUINT_EYE, 0.15)
		purrSpot = spot
		phase = "purr"
		phaseAt = os.clock()
		line.Text = "Purr… That's the spot."
	end

	-- A tap counts when it lands inside the lit spot's whole tap circle.
	local tapped = UserInputService.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if phase ~= "lit" or (kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch) then
			return
		end
		local spot = spots[order[index]]
		local centre, inFront = workspace.CurrentCamera:WorldToScreenPoint(spot.anchor.WorldPosition)
		local radius = math.max(spot.tag.AbsoluteSize.X / 2, 24)
		if inFront and (Vector2.new(input.Position.X, input.Position.Y) - Vector2.new(centre.X, centre.Y)).Magnitude <= radius then
			scratch(spot)
		end
	end)

	startButton.Activated:Connect(function()
		if phase ~= "ready" then
			return
		end
		startButton.Text = "Scratching…"
		startButton.BackgroundColor3 = SOFT
		startButton.TextColor3 = MUTED
		startButton.AutoButtonColor = false
		nextSpot(nil)
	end)

	local ticker = RunService.Heartbeat:Connect(function()
		if phase == "ready" or phase == "over" then
			return
		end
		local now = os.clock()
		local t = now - phaseAt
		if phase == "gap" then
			if t >= config.gap then
				phase = "lit"
				phaseAt = now
				setLit(spots[order[index]], true)
				line.Text = spotText() .. "Tap the glowing spot!"
			end
		elseif phase == "lit" then
			local spot = spots[order[index]]
			-- A gentle pulse, so the lit spot is easy to find.
			local pulse = 0.5 + 0.08 * math.sin(t * 12)
			spot.dot.Size = UDim2.fromScale(pulse, pulse)
			if t >= config.glow then
				setLit(spot, false)
				nextSpot("It faded. That's fine.")
			end
		elseif phase == "purr" then
			-- The cat leans into the scratch, then settles back.
			local s = math.sin(math.pi * math.clamp(t / config.purrSeconds, 0, 1))
			if body.Parent then
				body.CFrame = rest * purrSpot.info.pose:Lerp(CFrame.new(), 1 - s)
			end
			if t >= config.purrSeconds then
				if body.Parent then
					body.CFrame = rest
				end
				setEyes(OPEN_EYE, 0.15)
				nextSpot(nil)
			end
		end
	end)
	table.insert(entry.cleanups, function()
		ticker:Disconnect()
		tapped:Disconnect()
	end)

	return entry.done.Event:Wait()
end

local GAMES = {
	Blink = playBlink,
	Feather = playFeather,
	Toss = playToss,
	Scratch = playScratch,
}

-- Plays one game in a close-up of the stray and yields until it ends:
-- "good", "okay" or "miss", or nil if it was closed. context.model is the
-- drawn stray, already facing the player.
function MiniGames.play(gameId: string, parent: ScreenGui, context): string?
	local run = GAMES[gameId]
	if not run or not context.model or not context.model.PrimaryPart then
		return nil
	end
	MiniGames.close()
	return run(parent, context)
end

return MiniGames
