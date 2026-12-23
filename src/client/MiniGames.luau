-- ModuleScript: StarterPlayer > StarterPlayerScripts > MiniGames
-- The mini games played near a stray (step 4b). The picker is a card; a game
-- is played in a close-up of the stray itself, with a small strip of
-- instructions at the bottom of the screen. A game grades itself with
-- MiniGameRules and returns "good", "okay" or "miss"; RescueClient sends that
-- to the server, which decides the hearts. Built so far: Slow blink.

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
MiniGames.Built = { Blink = true }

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

-- Eases the camera to the stray's face. Returns the clean-up that eases it
-- back and hands the camera to the player again.
local function closeUp(model)
	local camera = workspace.CurrentCamera
	local body = model.PrimaryPart
	local before = camera.CFrame
	local face = body.CFrame * CFrame.new(0, 0.85, -1.8)
	local eye = body.CFrame * CFrame.new(0.9, 1.55, -5.6) -- a little to the side and above, like leaning in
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
	TweenService:Create(camera, TweenInfo.new(CLOSE_UP_SECONDS, Enum.EasingStyle.Sine), {
		CFrame = CFrame.lookAt(eye.Position, face.Position),
	}):Play()
	return function()
		for _, part in hidden do
			part.LocalTransparencyModifier = 0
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

local GAMES = {
	Blink = playBlink,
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
