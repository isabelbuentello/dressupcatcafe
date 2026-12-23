--!strict
-- ModuleScript: ReplicatedStorage > CatConfig
-- Shared settings. Tune the game here instead of inside the other scripts.

local CatConfig = {}

-- Set the server size to this number in Creator Hub, so everyone gets a cafe.
CatConfig.MAX_CAFES = 6
CatConfig.CAFE_SIZE = 40
CatConfig.CAFE_SPACING = 80

-- Dev tool, Studio only: set to a number of seconds to pretend the player was
-- away that long, to test offline earnings. Ignored in live servers. Keep nil.
CatConfig.STUDIO_FAKE_AWAY_SECONDS = nil :: number?

-- Dev tool, Studio only: every player starts a playtest with at least this
-- many coins, for testing the shop. Ignored in live servers. Set back to nil
-- before release (see Known issues in docs/PROJECT.md).
CatConfig.STUDIO_START_COINS = 10000 :: number?

-- The centre of a cafe slot, at floor level. Server and client both use it.
function CatConfig.cafeOrigin(slot: number): CFrame
	return CFrame.new((slot - 1) * CatConfig.CAFE_SPACING, 0, 0)
end

-- Fixed spots inside a cafe, as offsets from cafeOrigin with y = 0 at the
-- floor's surface. The server builds the counter and tables here, and the
-- client walks customers between them. The open front faces +Z.
CatConfig.Layout = {
	REGISTER = Vector3.new(6, 0, -16), -- the register sits on the counter here
	COUNTER_FRONT = Vector3.new(6, 0, -13), -- where a customer stands to buy
	-- Kept clear of the straight walk from ENTRANCE to COUNTER_FRONT.
	TABLES = { Vector3.new(-10, 0, 0), Vector3.new(10, 0, 0), Vector3.new(-10, 0, 9) },
	SEAT_OFFSET = Vector3.new(-2.2, 0, 0), -- a seated customer uses the stool on this side
	ENTRANCE = Vector3.new(0, 0, 20), -- the open front
	OUTSIDE = Vector3.new(0, 0, 32), -- on the grass in front of the cafe
}

-- Saved data stores the coat name. The color lives here.
CatConfig.Coats = {
	Orange = Color3.fromRGB(232, 149, 72),
	Gray = Color3.fromRGB(140, 146, 158),
	Cream = Color3.fromRGB(244, 226, 196),
} :: { [string]: Color3 }

-- How each personality moves. Tune these numbers by watching a playtest.
-- speed is studs per second, restMin and restMax are the pause between walks.
CatConfig.Personalities = {
	Shy = {
		speed = 2.5,
		restMin = 4, restMax = 9,
		edgeBias = true, -- keeps to the edges of the room
	},
	Chaotic = {
		speed = 7,
		restMin = 0.5, restMax = 2,
		maxStep = 10, -- darts about rather than crossing the whole room
	},
	Clingy = {
		speed = 4,
		restMin = 2, restMax = 5,
		followOwner = 0.6, -- chance of heading for the owner instead of a random spot
	},
	Lazy = {
		speed = 2,
		restMin = 8, restMax = 16,
		maxStep = 8,
	},
	-- Curious cats visit furniture more often than the others. Visiting
	-- customers can come later.
	Curious = {
		speed = 4.5,
		restMin = 2, restMax = 5,
		furnitureVisit = { favourite = 0.6, other = 0.3 },
	},
}

-- How often a cat walks to placed furniture instead of a random spot: its
-- favourite piece `favourite` of the time, another piece `other` of the time.
-- It rests `restScale` times as long there. A personality may override the
-- first two with its own `furnitureVisit`.
CatConfig.FURNITURE_VISIT = { favourite = 0.4, other = 0.15, restScale = 2 }

CatConfig.DEFAULT_PERSONALITY = {
	speed = 4,
	restMin = 2, restMax = 6,
}

-- Always returns a usable table, so an unknown personality cannot stop a cat.
function CatConfig.personalityTraits(name)
	return CatConfig.Personalities[name] or CatConfig.DEFAULT_PERSONALITY
end

-- The two dress modes. Keys are what gets saved, values are what the menu shows.
CatConfig.Modes = {
	CatsChoice = "Cat's Choice",
	FreeStyle = "Free Style",
} :: { [string]: string }

-- The four dress-up items. The server builds each one as a single part and
-- welds it to `attachTo` on the cat, using `offset` from that part's CFrame.
-- The client reads `label` and `order` to lay the menu out.
CatConfig.Items = {
	Bow = {
		order = 1,
		label = "Bow",
		attachTo = "Head",
		offset = CFrame.new(-0.62, 0.7, 0),
		size = Vector3.new(0.5, 0.24, 0.24),
		color = Color3.fromRGB(242, 140, 176),
	},
	Hat = {
		order = 2,
		label = "Hat",
		attachTo = "Head",
		offset = CFrame.new(0, 0.85, 0),
		size = Vector3.new(1.0, 0.5, 1.0),
		color = Color3.fromRGB(96, 126, 196),
	},
	Cape = {
		order = 3,
		label = "Cape",
		attachTo = "Body",
		offset = CFrame.new(0, 0.66, 0.5),
		size = Vector3.new(1.5, 0.12, 1.7),
		color = Color3.fromRGB(176, 118, 214),
	},
	Glasses = {
		order = 4,
		label = "Glasses",
		attachTo = "Head",
		offset = CFrame.new(0, 0.1, -0.58),
		size = Vector3.new(1.05, 0.22, 0.1),
		color = Color3.fromRGB(60, 62, 70),
	},
}

-- The server checks every request against these two, so a client cannot ask
-- for an item or a mode that does not exist here.
function CatConfig.isValidItem(name)
	return type(name) == "string" and CatConfig.Items[name] ~= nil
end

function CatConfig.isValidMode(mode)
	return type(mode) == "string" and CatConfig.Modes[mode] ~= nil
end

-- Item names in menu order.
function CatConfig.itemOrder()
	local names = {}
	for name in CatConfig.Items do
		table.insert(names, name)
	end
	table.sort(names, function(a, b)
		return CatConfig.Items[a].order < CatConfig.Items[b].order
	end)
	return names
end

-- Every new player gets a fresh copy of this.
function CatConfig.newSave()
	return {
		version = 1,
		coins = 50,
		dressMode = "CatsChoice", -- or "FreeStyle"
		nextCatId = 4,
		lastSeen = os.time(), -- used for offline earnings in step 3
		album = {},
		furniture = {}, -- [spot id] = furniture item id, e.g. { Spot1 = "Bed" }
		ownedMenu = { DripCoffee = true }, -- [menu item id] = true; see MenuConfig
		ownedFurniture = {}, -- [furniture item id] = true; see FurnitureConfig
		cats = {
			{
				id = 1, name = "Mochi", coat = "Cream", personality = "Shy",
				rarity = "Common", locked = false, outfit = {},
				discovered = {}, -- [itemName] = true once the player has tried it
				likesOutfit = "Bow", dislikesOutfit = "Hat", likesFurniture = "Bed",
			},
			{
				id = 2, name = "Pumpkin", coat = "Orange", personality = "Chaotic",
				rarity = "Common", locked = false, outfit = {},
				discovered = {}, -- [itemName] = true once the player has tried it
				likesOutfit = "Cape", dislikesOutfit = "Glasses", likesFurniture = "CatTree",
			},
			{
				id = 3, name = "Biscuit", coat = "Gray", personality = "Clingy",
				rarity = "Common", locked = false, outfit = {},
				discovered = {}, -- [itemName] = true once the player has tried it
				likesOutfit = "Hat", dislikesOutfit = "Cape", likesFurniture = "Sofa",
			},
		},
	}
end

return CatConfig
