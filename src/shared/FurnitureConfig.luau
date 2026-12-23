-- ModuleScript: ReplicatedStorage > FurnitureConfig
-- The furniture for sale and the fixed spots it can go in. The server builds
-- each piece from `parts` and checks every request against this list; the
-- shop reads `label`, `cost`, and `order`.

local FurnitureConfig = {}

local PINK = Color3.fromRGB(242, 170, 196)
local CREAM = Color3.fromRGB(246, 232, 214)
local WOOD = Color3.fromRGB(150, 105, 70)
local SAGE = Color3.fromRGB(150, 182, 160)

-- `parts` are placeholder blocks: size, and the centre's offset from the spot
-- at floor level (y = 0 is the floor's surface). The back of each piece faces
-- the cafe's back wall (-Z). `restHeight` is the surface a cat rests on.
FurnitureConfig.Items = {
	Bed = {
		order = 1,
		label = "Cat Bed",
		cost = 150,
		restHeight = 0.8,
		parts = {
			{ size = Vector3.new(4, 0.8, 3), offset = Vector3.new(0, 0.4, 0), color = PINK },
			{ size = Vector3.new(4, 0.5, 0.4), offset = Vector3.new(0, 1.05, -1.3), color = CREAM },
		},
	},
	Sofa = {
		order = 2,
		label = "Sofa",
		cost = 300,
		restHeight = 1.4,
		parts = {
			{ size = Vector3.new(6, 1.4, 2.5), offset = Vector3.new(0, 0.7, 0), color = SAGE },
			{ size = Vector3.new(6, 2.5, 0.8), offset = Vector3.new(0, 1.25, -1.65), color = SAGE },
			{ size = Vector3.new(0.6, 2, 2.5), offset = Vector3.new(-3.3, 1, 0), color = SAGE },
			{ size = Vector3.new(0.6, 2, 2.5), offset = Vector3.new(3.3, 1, 0), color = SAGE },
		},
	},
	CatTree = {
		order = 3,
		label = "Cat Tree",
		cost = 500,
		restHeight = 3.15,
		parts = {
			{ size = Vector3.new(3.5, 0.3, 3.5), offset = Vector3.new(0, 0.15, 0), color = WOOD },
			{ size = Vector3.new(1, 5.5, 1), offset = Vector3.new(0, 2.75, 0), color = CREAM },
			{ size = Vector3.new(3, 0.3, 3), offset = Vector3.new(0, 3.0, 0), color = WOOD },
			{ size = Vector3.new(3, 0.3, 3), offset = Vector3.new(0, 5.0, 0), color = WOOD },
		},
	},
}

-- Three fixed spots at the front of the room, as offsets from cafeOrigin.
-- Clear of the tables, the spawn pad at (0, 15), and the customer walk from
-- (0, 20) to (6, -13). Keys are strings so a save with gaps still saves.
FurnitureConfig.Spots = {
	Spot1 = { order = 1, label = "1", position = Vector3.new(13, 0, 8) },
	Spot2 = { order = 2, label = "2", position = Vector3.new(12, 0, 16) },
	Spot3 = { order = 3, label = "3", position = Vector3.new(-12, 0, 16) },
}

function FurnitureConfig.isValidItem(id)
	return type(id) == "string" and FurnitureConfig.Items[id] ~= nil
end

function FurnitureConfig.isValidSpot(id)
	return type(id) == "string" and FurnitureConfig.Spots[id] ~= nil
end

local function sortedKeys(map)
	local keys = {}
	for key in map do
		table.insert(keys, key)
	end
	table.sort(keys, function(a, b)
		return map[a].order < map[b].order
	end)
	return keys
end

-- Item ids in shop order.
function FurnitureConfig.itemOrder()
	return sortedKeys(FurnitureConfig.Items)
end

-- Spot ids in order: Spot1, Spot2, Spot3.
function FurnitureConfig.spotOrder()
	return sortedKeys(FurnitureConfig.Spots)
end

return FurnitureConfig
