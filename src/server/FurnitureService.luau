-- ModuleScript: ServerScriptService > FurnitureService
-- Builds each cafe's furniture: a numbered marker on every spot, and a
-- placeholder model for every placed piece. Also tells the cat walk where a
-- cat can rest. Which piece is where is decided by FurnitureRules; this module
-- only draws it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FurnitureConfig = require(ReplicatedStorage:WaitForChild("FurnitureConfig"))

local FLOOR_TOP = 1 -- the cafe floor's top surface, the same as in CafeServer
local CAT_ABOVE_SURFACE = 0.6 -- a cat body's centre sits this far above what it stands on
local REST_SIDE_OFFSET = 1.1 -- rest beside the middle, clear of the cat tree's post
local MARKER_COLOR = Color3.fromRGB(236, 214, 196)
local INK = Color3.fromRGB(150, 120, 110)

local FurnitureService = {}

-- [player] = { origin, models = Folder, furniture = the save's furniture table }
local cafes = {}

local function spotFrame(origin, spot)
	-- Turned to face into the room, so the open front is behind each piece.
	return origin * CFrame.new(spot.position) * CFrame.Angles(0, math.pi, 0)
end

local function makeMarker(spotId, spot, origin, parent)
	local tile = Instance.new("Part")
	tile.Name = "Marker_" .. spotId
	tile.Size = Vector3.new(4, 0.1, 4)
	tile.CFrame = origin * CFrame.new(spot.position) * CFrame.new(0, FLOOR_TOP + 0.05, 0)
	tile.Color = MARKER_COLOR
	tile.Material = Enum.Material.SmoothPlastic
	tile.Anchored = true
	tile.CanCollide = false
	tile.CanTouch = false
	tile.CanQuery = false
	tile.Parent = parent

	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.Parent = tile
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Text = spot.label
	text.TextScaled = true
	text.Font = Enum.Font.FredokaOne
	text.TextColor3 = INK
	text.TextTransparency = 0.3
	text.Parent = gui
end

local function makeModel(spotId, itemId, frame, parent)
	local item = FurnitureConfig.Items[itemId]
	local model = Instance.new("Model")
	model.Name = "Furniture_" .. spotId
	model:SetAttribute("ItemId", itemId)
	for i, shape in item.parts do
		local part = Instance.new("Part")
		part.Name = "Part" .. i
		part.Size = shape.size
		part.CFrame = frame * CFrame.new(shape.offset + Vector3.new(0, FLOOR_TOP, 0))
		part.Color = shape.color
		part.Material = Enum.Material.SmoothPlastic
		part.Anchored = true
		part.Parent = model
		if i == 1 then
			model.PrimaryPart = part
		end
	end
	model.Parent = parent
end

-- Call once the cafe is built. Draws the spot markers and any saved furniture.
function FurnitureService.register(player, folder, origin, furniture)
	local markers = Instance.new("Folder")
	markers.Name = "FurnitureSpots"
	for spotId, spot in FurnitureConfig.Spots do
		makeMarker(spotId, spot, origin, markers)
	end
	markers.Parent = folder

	local models = Instance.new("Folder")
	models.Name = "Furniture"
	models.Parent = folder

	cafes[player] = { origin = origin, models = models, furniture = furniture or {} }
	FurnitureService.build(player, furniture)
end

-- Redraws every piece from the save's furniture table. Unknown spots or
-- items are skipped, so a strange save draws nothing rather than erroring.
function FurnitureService.build(player, furniture)
	local cafe = cafes[player]
	if not cafe then
		return
	end
	cafe.furniture = furniture or {}
	cafe.models:ClearAllChildren()
	for spotId, itemId in cafe.furniture do
		if FurnitureConfig.isValidSpot(spotId) and FurnitureConfig.isValidItem(itemId) then
			makeModel(spotId, itemId, spotFrame(cafe.origin, FurnitureConfig.Spots[spotId]), cafe.models)
		end
	end
end

-- True while that spot still holds that piece. The cat walk checks this so a
-- cat never rests on furniture that was moved or removed.
function FurnitureService.holds(player, spotId, itemId)
	local cafe = cafes[player]
	return cafe ~= nil and itemId ~= nil and cafe.furniture[spotId] == itemId
end

-- Where a cat's body goes to rest on the piece in this spot, or nil.
function FurnitureService.restPoint(player, spotId)
	local cafe = cafes[player]
	local itemId = cafe and cafe.furniture[spotId]
	if not (FurnitureConfig.isValidSpot(spotId) and FurnitureConfig.isValidItem(itemId)) then
		return nil
	end
	local item = FurnitureConfig.Items[itemId]
	local side = if math.random() < 0.5 then -REST_SIDE_OFFSET else REST_SIDE_OFFSET
	local height = FLOOR_TOP + item.restHeight + CAT_ABOVE_SURFACE
	return (spotFrame(cafe.origin, FurnitureConfig.Spots[spotId]) * CFrame.new(side, height, 0)).Position
end

-- The models go with the cafe folder; this only drops the bookkeeping.
function FurnitureService.forget(player)
	cafes[player] = nil
end

return FurnitureService
