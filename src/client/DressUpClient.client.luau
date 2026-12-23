-- LocalScript: StarterPlayer > StarterPlayerScripts > DressUpClient
-- The dress-up menu. This is only a view: it sends requests and draws
-- whatever the server sends back. It never decides what a cat is wearing.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CatConfig = require(ReplicatedStorage:WaitForChild("CatConfig"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local openDressUp = remotes:WaitForChild("OpenDressUp")
local requestWear = remotes:WaitForChild("RequestWear")
local requestSetMode = remotes:WaitForChild("RequestSetMode")
local dressUpResult = remotes:WaitForChild("DressUpResult")
local requestPet = remotes:WaitForChild("RequestPet")
local petResult = remotes:WaitForChild("PetResult")
local getDressState = remotes:WaitForChild("GetDressState")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local CREAM = Color3.fromRGB(255, 248, 243)
local PINK = Color3.fromRGB(242, 140, 176)
local INK = Color3.fromRGB(78, 62, 66)

local openCatId = nil
local currentMode = "CatsChoice"
local currentOutfit = {}
local currentHints = {} -- [itemName] = "liked" or "disliked", once discovered
local itemButtons = {}

local function round(instance, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = instance
end

local gui = Instance.new("ScreenGui")
gui.Name = "DressUpGui"
gui.ResetOnSpawn = false -- the menu survives a respawn
gui.Parent = playerGui

-- Always-visible mode toggle, so the two modes are reachable without a cat.
local modeButton = Instance.new("TextButton")
modeButton.Name = "ModeToggle"
modeButton.Size = UDim2.fromOffset(190, 40)
modeButton.Position = UDim2.new(1, -206, 1, -56)
modeButton.BackgroundColor3 = CREAM
modeButton.TextColor3 = INK
modeButton.Font = Enum.Font.FredokaOne
modeButton.TextSize = 16
modeButton.AutoButtonColor = true
modeButton.Text = "Mode: ..."
modeButton.Parent = gui
round(modeButton, 10)

-- The per-cat menu.
local frame = Instance.new("Frame")
frame.Name = "Menu"
frame.Size = UDim2.fromOffset(240, 282)
frame.Position = UDim2.new(1, -256, 1, -348)
frame.BackgroundColor3 = CREAM
frame.BorderSizePixel = 0
frame.Visible = false
frame.Parent = gui
round(frame, 12)

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -40, 0, 38)
title.Position = UDim2.fromOffset(14, 8)
title.BackgroundTransparency = 1
title.TextColor3 = INK
title.Font = Enum.Font.FredokaOne
title.TextSize = 20
title.TextXAlignment = Enum.TextXAlignment.Left
title.Text = "Cat"
title.Parent = frame

local close = Instance.new("TextButton")
close.Name = "Close"
close.Size = UDim2.fromOffset(26, 26)
close.Position = UDim2.new(1, -34, 0, 12)
close.BackgroundColor3 = Color3.fromRGB(238, 226, 220)
close.TextColor3 = INK
close.Font = Enum.Font.FredokaOne
close.TextSize = 16
close.Text = "X"
close.Parent = frame
round(close, 13)

local hint = Instance.new("TextLabel")
hint.Size = UDim2.new(1, -28, 0, 18)
hint.Position = UDim2.fromOffset(14, 44)
hint.BackgroundTransparency = 1
hint.TextColor3 = Color3.fromRGB(150, 132, 136)
hint.Font = Enum.Font.Gotham
hint.TextSize = 12
hint.TextXAlignment = Enum.TextXAlignment.Left
hint.Text = "Tap an item to put it on or take it off"
hint.Parent = frame

local list = Instance.new("Frame")
list.Size = UDim2.new(1, -28, 0, 102) -- exactly two rows of 46 plus the 10 gap
list.Position = UDim2.fromOffset(14, 68)
list.BackgroundTransparency = 1
list.Parent = frame

local layout = Instance.new("UIGridLayout")
layout.CellSize = UDim2.fromOffset(100, 46)
layout.CellPadding = UDim2.fromOffset(10, 10)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = list

local petButton = Instance.new("TextButton")
petButton.Name = "Pet"
petButton.Size = UDim2.new(1, -28, 0, 42)
petButton.Position = UDim2.fromOffset(14, 184)
petButton.BackgroundColor3 = PINK
petButton.TextColor3 = Color3.new(1, 1, 1)
petButton.Font = Enum.Font.FredokaOne
petButton.TextSize = 17
petButton.AutoButtonColor = true
petButton.Text = "Pet"
petButton.Parent = frame
round(petButton, 10)

local reaction = Instance.new("TextLabel")
reaction.Size = UDim2.new(1, -28, 0, 36)
reaction.Position = UDim2.fromOffset(14, 234)
reaction.BackgroundTransparency = 1
reaction.TextColor3 = PINK
reaction.Font = Enum.Font.FredokaOne
reaction.TextSize = 14
reaction.TextWrapped = true
reaction.Text = ""
reaction.Parent = frame

for _, itemName in CatConfig.itemOrder() do
	local def = CatConfig.Items[itemName]
	local button = Instance.new("TextButton")
	button.Name = itemName
	button.LayoutOrder = def.order
	button.BackgroundColor3 = Color3.fromRGB(238, 226, 220)
	button.TextColor3 = INK
	button.Font = Enum.Font.FredokaOne
	button.TextSize = 15
	button.Text = def.label
	button.Parent = list
	round(button, 10)

	local swatch = Instance.new("Frame")
	swatch.Size = UDim2.fromOffset(10, 10)
	swatch.Position = UDim2.fromOffset(8, 8)
	swatch.BackgroundColor3 = def.color
	swatch.BorderSizePixel = 0
	swatch.Parent = button
	round(swatch, 5)

	-- Filled in once the player has discovered what this cat thinks of the item.
	local mark = Instance.new("TextLabel")
	mark.Name = "Mark"
	mark.Size = UDim2.fromOffset(16, 16)
	mark.Position = UDim2.new(1, -20, 0, 5)
	mark.BackgroundTransparency = 1
	mark.Font = Enum.Font.FredokaOne
	mark.TextSize = 14
	mark.Text = ""
	mark.Parent = button

	button.Activated:Connect(function()
		if openCatId then
			requestWear:FireServer(openCatId, itemName)
		end
	end)

	itemButtons[itemName] = button
end

local function paintItems(outfit, hints)
	currentOutfit = outfit or currentOutfit
	currentHints = hints or currentHints

	for itemName, button in itemButtons do
		local worn = currentOutfit[itemName] == true
		button.BackgroundColor3 = if worn then PINK else Color3.fromRGB(238, 226, 220)
		button.TextColor3 = if worn then Color3.new(1, 1, 1) else INK

		local mark = button:FindFirstChild("Mark")
		local kind = currentHints[itemName]
		mark.Text = if kind == "liked" then "\u{2665}" elseif kind == "disliked" then "\u{2715}" else ""
		if worn then
			mark.TextColor3 = Color3.new(1, 1, 1)
		else
			mark.TextColor3 = if kind == "liked" then PINK else Color3.fromRGB(150, 160, 180)
		end
	end
end

local function paintMode()
	modeButton.Text = "Mode: " .. (CatConfig.Modes[currentMode] or currentMode)
	modeButton.BackgroundColor3 = if currentMode == "CatsChoice" then PINK else CREAM
	modeButton.TextColor3 = if currentMode == "CatsChoice" then Color3.new(1, 1, 1) else INK
	hint.Text = if currentMode == "CatsChoice"
		then "Cats refuse what they dislike"
		else "Free Style: cats wear anything"
end

local function say(message)
	reaction.Text = message
end

modeButton.Activated:Connect(function()
	local nextMode = if currentMode == "CatsChoice" then "FreeStyle" else "CatsChoice"
	requestSetMode:FireServer(nextMode)
end)

close.Activated:Connect(function()
	openCatId = nil
	frame.Visible = false
end)

petButton.Activated:Connect(function()
	if openCatId then
		requestPet:FireServer(openCatId)
	end
end)

petResult.OnClientEvent:Connect(function(result)
	if result.catId ~= openCatId then
		return
	end
	say(result.catName .. " purrs!  +1 coin")
end)

openDressUp.OnClientEvent:Connect(function(state)
	openCatId = state.catId
	currentMode = state.mode
	title.Text = state.catName
	paintItems(state.outfit, state.hints or {})
	paintMode()
	say("")
	frame.Visible = true
end)

dressUpResult.OnClientEvent:Connect(function(result)
	if result.mode then
		currentMode = result.mode
		paintMode()
	end

	-- A mode change sends every cat's outfit back at once.
	if result.outfits then
		if openCatId and result.outfits[openCatId] then
			paintItems(result.outfits[openCatId])
		end
		say(if currentMode == "CatsChoice" then "The cats have opinions again" else "Anything goes")
		return
	end

	if result.catId ~= openCatId then
		return
	end
	paintItems(result.outfit, result.hints)

	local name = title.Text
	if result.reaction == "loved" then
		say(name .. " loves the " .. string.lower(result.item) .. "!")
	elseif result.reaction == "threwOff" then
		say(name .. " shook the " .. string.lower(result.item) .. " right off.")
	else
		say("")
	end
end)

paintMode()

-- Pick up the saved mode when the menu starts.
task.spawn(function()
	local ok, state = pcall(function()
		return getDressState:InvokeServer()
	end)
	if ok and state and state.mode then
		currentMode = state.mode
		paintMode()
	end
end)
