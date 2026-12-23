-- LocalScript: StarterPlayer > StarterPlayerScripts > ShopClient
-- The coin display, the shop, and the "While you were away" card. This is only
-- a view: it asks the server to buy and shows what the server answers. Every
-- price and coin shown here comes from the server, MenuConfig, or FurnitureConfig.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MenuConfig = require(ReplicatedStorage:WaitForChild("MenuConfig"))
local FurnitureConfig = require(ReplicatedStorage:WaitForChild("FurnitureConfig"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local buyItem = remotes:WaitForChild("BuyItem")
local placeFurniture = remotes:WaitForChild("PlaceFurniture")
local shopResult = remotes:WaitForChild("ShopResult")
local economyUpdate = remotes:WaitForChild("EconomyUpdate")
local getEconomyState = remotes:WaitForChild("GetEconomyState")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Same palette and fonts as the dress-up menu.
local CREAM = Color3.fromRGB(255, 248, 243)
local PINK = Color3.fromRGB(242, 140, 176)
local INK = Color3.fromRGB(78, 62, 66)
local MUTED = Color3.fromRGB(150, 132, 136)
local SOFT = Color3.fromRGB(238, 226, 220)
local GREEN = Color3.fromRGB(110, 170, 110)

local coins = 0
local ownedMenu = {}
local ownedFurniture = {}
local placedFurniture = {} -- [spot id] = item id, as the server last said
local waiting = false -- a request is in flight
local lastAttempt = nil -- identifies the newest request, for its timeout
local successText = "" -- what to say if the request in flight works
local paint -- defined below, after the rows it repaints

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
gui.Name = "ShopGui"
gui.ResetOnSpawn = false
-- Sibling: children always draw above their parent, so raising the panel's
-- ZIndex lifts it over the pill without hiding its own contents.
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

-- Coin pill, top left: the dress-up menu opens on the right and would cover it
-- on a phone, and the joystick sits bottom left, well clear.
local pill = Instance.new("Frame")
pill.Name = "Coins"
pill.Position = UDim2.new(0, 16, 0, 8)
pill.Size = UDim2.fromOffset(150, 36)
pill.BackgroundColor3 = CREAM
pill.Parent = gui
round(pill, 18)
local pillText = label(pill, "... coins", 18)
pillText.Size = UDim2.fromScale(1, 1)

-- Shop button, to the left of the dress-mode button (which sits at -206).
local shopButton = button(gui, "Shop", PINK)
shopButton.Name = "ShopToggle"
shopButton.Size = UDim2.fromOffset(120, 40)
shopButton.Position = UDim2.new(1, -336, 1, -56)

-- The shop panel, centred and capped so it fits a phone held sideways.
local panel = Instance.new("Frame")
panel.Name = "Shop"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.new(0, 330, 0.8, 0)
panel.BackgroundColor3 = CREAM
panel.ZIndex = 2 -- above the coin pill on small screens
panel.Visible = false
panel.Parent = gui
round(panel, 14)
local cap = Instance.new("UISizeConstraint")
cap.MaxSize = Vector2.new(330, 400)
cap.MinSize = Vector2.new(260, 220)
cap.Parent = panel

local title = label(panel, "Shop", 20)
title.Size = UDim2.new(1, -60, 0, 36)
title.Position = UDim2.fromOffset(16, 8)
title.TextXAlignment = Enum.TextXAlignment.Left

local close = button(panel, "X", SOFT, INK)
close.Size = UDim2.fromOffset(32, 32)
close.Position = UDim2.new(1, -42, 0, 10)
round(close, 16)

local menuTab = button(panel, "Menu", PINK)
menuTab.Size = UDim2.new(0.5, -20, 0, 34)
menuTab.Position = UDim2.fromOffset(16, 48)
local furnitureTab = button(panel, "Furniture", SOFT, MUTED)
furnitureTab.Size = UDim2.new(0.5, -20, 0, 34)
furnitureTab.Position = UDim2.new(0.5, 4, 0, 48)

local function makeList(name)
	local list = Instance.new("ScrollingFrame")
	list.Name = name
	list.Position = UDim2.fromOffset(16, 92)
	list.Size = UDim2.new(1, -32, 1, -136)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 6
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = panel
	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 8)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = list
	return list
end
local menuList = makeList("MenuList")
local furnitureList = makeList("FurnitureList")

local status = label(panel, "", 14, PINK)
status.Size = UDim2.new(1, -32, 0, 32)
status.Position = UDim2.new(0, 16, 1, -40)
status.TextWrapped = true

-- The active tab is filled pink; the other is plain. Its words say which is which.
local function showTab(name)
	local onMenu = name == "Menu"
	menuList.Visible = onMenu
	furnitureList.Visible = not onMenu
	menuTab.BackgroundColor3 = if onMenu then PINK else SOFT
	menuTab.TextColor3 = if onMenu then Color3.new(1, 1, 1) else MUTED
	furnitureTab.BackgroundColor3 = if onMenu then SOFT else PINK
	furnitureTab.TextColor3 = if onMenu then MUTED else Color3.new(1, 1, 1)
	status.Text = ""
end
showTab("Menu")

-- Sends one request at a time. The server ignores requests over its limit
-- without answering, so a timeout makes sure nothing stays stuck on "...".
local function request(fire, onSuccess)
	if waiting then
		return false
	end
	waiting = true
	successText = onSuccess
	status.Text = ""
	fire()
	local attempt = {}
	lastAttempt = attempt
	task.delay(3, function()
		if waiting and lastAttempt == attempt then
			waiting = false
			status.Text = "Try again in a moment"
			paint()
		end
	end)
	return true
end

local function rowFrame(parent, id, order)
	local row = Instance.new("Frame")
	row.Name = id
	row.LayoutOrder = order
	row.Size = UDim2.new(1, -8, 0, 52)
	row.BackgroundColor3 = Color3.new(1, 1, 1)
	row.Parent = parent
	round(row, 10)
	local name = label(row, "", 16)
	name.Name = "Title"
	name.Size = UDim2.new(1, -120, 0, 24)
	name.Position = UDim2.fromOffset(12, 4)
	name.TextXAlignment = Enum.TextXAlignment.Left
	local info = label(row, "", 13, MUTED, Enum.Font.Gotham)
	info.Name = "Info"
	info.Size = UDim2.new(1, -120, 0, 18)
	info.Position = UDim2.fromOffset(12, 28)
	info.TextXAlignment = Enum.TextXAlignment.Left
	return row, name, info
end

local function buyButton(row)
	local buy = button(row, "", PINK)
	buy.Name = "Buy"
	buy.Size = UDim2.fromOffset(100, 36)
	buy.Position = UDim2.new(1, -108, 0, 8)
	buy.TextSize = 14
	return buy
end

-- One row per menu item.
local rows = {} -- [itemId] = buy button
for order, id in MenuConfig.itemOrder() do
	local item = MenuConfig.Items[id]
	local row, name, income = rowFrame(menuList, id, order)
	name.Text = item.label
	income.Text = "$" .. item.coinsPerMinute
	local buy = buyButton(row)
	buy.Activated:Connect(function()
		if ownedMenu[id] then
			return
		end
		if request(function()
			buyItem:FireServer("Menu", id)
		end, "Added to the menu!") then
			buy.Text = "..."
		end
	end)
	rows[id] = buy
end

local function spotOf(itemId)
	for _, spotId in FurnitureConfig.spotOrder() do
		if placedFurniture[spotId] == itemId then
			return spotId
		end
	end
	return nil
end

-- One row per piece. Unowned: a Buy button. Owned: a button per spot, and
-- Remove while it is placed.
local furnitureRows = {} -- [itemId] = { row, info, buy, spots = { [spotId] = button }, remove }
for order, id in FurnitureConfig.itemOrder() do
	local item = FurnitureConfig.Items[id]
	local row, name, info = rowFrame(furnitureList, id, order)
	name.Text = item.label
	local buy = buyButton(row)
	buy.Activated:Connect(function()
		if ownedFurniture[id] then
			return
		end
		if request(function()
			buyItem:FireServer("Furniture", id)
		end, "Bought! Pick a spot for it.") then
			buy.Text = "..."
		end
	end)

	local spots = {}
	for i, spotId in FurnitureConfig.spotOrder() do
		local spotButton = button(row, FurnitureConfig.Spots[spotId].label, SOFT, INK)
		spotButton.Name = spotId
		spotButton.Size = UDim2.fromOffset(40, 36)
		spotButton.Position = UDim2.fromOffset(12 + (i - 1) * 46, 50)
		spotButton.Activated:Connect(function()
			if spotOf(id) ~= spotId then
				request(function()
					placeFurniture:FireServer(spotId, id)
				end, "Placed!")
			end
		end)
		spots[spotId] = spotButton
	end

	local remove = button(row, "Remove", SOFT, INK)
	remove.Name = "RemoveButton" -- not "Remove": that name is taken by Instance:Remove()
	remove.Size = UDim2.fromOffset(90, 36)
	remove.Position = UDim2.new(1, -98, 0, 50)
	remove.TextSize = 14
	remove.Activated:Connect(function()
		local spotId = spotOf(id)
		if spotId then
			request(function()
				placeFurniture:FireServer(spotId, nil)
			end, "Removed")
		end
	end)

	furnitureRows[id] = { row = row, info = info, buy = buy, spots = spots, remove = remove }
end

local function paintBuy(buy, owned, cost)
	if owned then
		buy.Text = "Owned"
		buy.BackgroundColor3 = SOFT
		buy.TextColor3 = GREEN
		buy.AutoButtonColor = false
	elseif coins < cost then
		buy.Text = "Need " .. cost
		buy.BackgroundColor3 = SOFT
		buy.TextColor3 = MUTED
		buy.AutoButtonColor = true
	else
		buy.Text = "Buy " .. cost
		buy.BackgroundColor3 = PINK
		buy.TextColor3 = Color3.new(1, 1, 1)
		buy.AutoButtonColor = true
	end
end

-- Buttons say what they do in words, never by colour alone.
function paint()
	pillText.Text = string.format("%d coins", coins)
	for id, buy in rows do
		paintBuy(buy, ownedMenu[id], MenuConfig.Items[id].cost)
	end
	for id, parts in furnitureRows do
		local owned = ownedFurniture[id] == true
		local current = spotOf(id)
		parts.row.Size = UDim2.new(1, -8, 0, if owned then 94 else 52)
		parts.buy.Visible = not owned
		paintBuy(parts.buy, false, FurnitureConfig.Items[id].cost)
		parts.info.Text = if not owned then ""
			elseif current then "In spot " .. FurnitureConfig.Spots[current].label
			else "Not placed"
		for spotId, spotButton in parts.spots do
			spotButton.Visible = owned
			local here = spotId == current
			spotButton.BackgroundColor3 = if here then PINK else SOFT
			spotButton.TextColor3 = if here then Color3.new(1, 1, 1) else INK
		end
		parts.remove.Visible = owned and current ~= nil
	end
end

local function applyState(state)
	if type(state) ~= "table" then
		return
	end
	coins = state.coins or coins
	if state.ownedMenu then
		ownedMenu = state.ownedMenu
	end
	if state.ownedFurniture then
		ownedFurniture = state.ownedFurniture
	end
	if state.furniture then
		placedFurniture = state.furniture
	end
	paint()
end

shopButton.Activated:Connect(function()
	panel.Visible = not panel.Visible
	status.Text = ""
end)
close.Activated:Connect(function()
	panel.Visible = false
end)
menuTab.Activated:Connect(function()
	showTab("Menu")
end)
furnitureTab.Activated:Connect(function()
	showTab("Furniture")
end)

economyUpdate.OnClientEvent:Connect(applyState)
shopResult.OnClientEvent:Connect(function(result)
	waiting = false
	applyState(result)
	if type(result) == "table" then
		if result.ok then
			status.Text = successText
		elseif result.reason then
			status.Text = result.reason
		end
	end
end)

-- The "While you were away" card.
local function showAway(away)
	local card = Instance.new("Frame")
	card.Name = "Away"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(280, 180)
	card.BackgroundColor3 = CREAM
	card.ZIndex = 3 -- above the pill and the shop
	card.Parent = gui
	round(card, 14)

	local hours = away.seconds // 3600
	local minutes = (away.seconds % 3600) // 60
	local time = if hours > 0 then string.format("%dh %dm", hours, minutes) else string.format("%dm", math.max(minutes, 1))

	local heading = label(card, "While you were away", 20)
	heading.Size = UDim2.new(1, -24, 0, 32)
	heading.Position = UDim2.fromOffset(12, 12)
	local sub = label(card, "Your cafe stayed open for " .. time, 14, MUTED, Enum.Font.Gotham)
	sub.Size = UDim2.new(1, -24, 0, 20)
	sub.Position = UDim2.fromOffset(12, 46)
	local amount = label(card, "+" .. away.coins .. " coins", 26, GREEN)
	amount.Size = UDim2.new(1, -24, 0, 36)
	amount.Position = UDim2.fromOffset(12, 72)

	local ok = button(card, "OK", PINK)
	ok.Size = UDim2.new(1, -48, 0, 42)
	ok.Position = UDim2.new(0, 24, 1, -56)
	ok.Activated:Connect(function()
		card:Destroy()
	end)
end

paint()
task.spawn(function()
	local ok, state = pcall(function()
		return getEconomyState:InvokeServer()
	end)
	if not ok or type(state) ~= "table" then
		return
	end
	applyState(state)
	if type(state.away) == "table" and (state.away.coins or 0) >= 1 then
		showAway(state.away)
	end
end)
