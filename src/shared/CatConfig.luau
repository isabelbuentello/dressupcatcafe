--!strict
-- ModuleScript: ReplicatedStorage > CatConfig
-- Shared settings. Tune the game here instead of inside the other scripts.

local CatConfig = {}

-- Set the server size to this number in Creator Hub, so everyone gets a cafe.
CatConfig.MAX_CAFES = 6
CatConfig.CAFE_SIZE = 40
-- The cafes stand in a ring around the rescue park, each with its open front
-- facing the middle, so every player is a short walk from the strays.
CatConfig.MAP_CENTER = Vector3.new(0, 0, 0)
CatConfig.CAFE_RING_RADIUS = 92

-- Dev tool, Studio only: set to a number of seconds to pretend the player was
-- away that long, to test offline earnings. Ignored in live servers. Keep nil.
CatConfig.STUDIO_FAKE_AWAY_SECONDS = nil :: number?

-- Dev tool, Studio only: every player starts a playtest with at least this
-- many coins, for testing the shop. Ignored in live servers. Set back to nil
-- before release (see Known issues in docs/PROJECT.md).
CatConfig.STUDIO_START_COINS = 10000 :: number?

-- The centre of a cafe slot, at floor level, turned so the cafe's open front
-- (its +Z side) faces the middle of the map. Server and client both use it.
function CatConfig.cafeOrigin(slot: number): CFrame
	local angle = (slot - 1) * 2 * math.pi / CatConfig.MAX_CAFES
	local position = CatConfig.MAP_CENTER
		+ Vector3.new(math.sin(angle), 0, math.cos(angle)) * CatConfig.CAFE_RING_RADIUS
	-- lookAt points -Z away from the middle, so +Z points at it.
	return CFrame.lookAt(position, position + (position - CatConfig.MAP_CENTER))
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
	-- Common (the starters' coats, and plain rescues)
	Orange = Color3.fromRGB(232, 149, 72),
	Gray = Color3.fromRGB(140, 146, 158),
	Cream = Color3.fromRGB(244, 226, 196),
	Black = Color3.fromRGB(52, 50, 56),
	White = Color3.fromRGB(245, 244, 240),
	Brown = Color3.fromRGB(128, 88, 62),
	-- Uncommon: patterned
	Tabby = Color3.fromRGB(196, 150, 96),
	Tuxedo = Color3.fromRGB(44, 42, 48),
	Calico = Color3.fromRGB(246, 240, 230),
	Siamese = Color3.fromRGB(238, 224, 200),
	-- Rare: special colours
	Lilac = Color3.fromRGB(200, 180, 222),
	BlueSmoke = Color3.fromRGB(124, 140, 170),
	Cinnamon = Color3.fromRGB(176, 104, 66),
	-- Legendary: special colours plus a sparkle
	Starlight = Color3.fromRGB(70, 74, 130),
	RoseGold = Color3.fromRGB(236, 178, 160),
} :: { [string]: Color3 }

-- Coat names to show players, where the id is not already a good name.
CatConfig.CoatLabels = {
	BlueSmoke = "Blue Smoke",
	RoseGold = "Rose Gold",
} :: { [string]: string }

function CatConfig.coatLabel(coat: string): string
	return CatConfig.CoatLabels[coat] or coat
end

-- A second colour drawn on top of the coat. style: Stripes (bands across the
-- back), Chest (a bib on the chest and muzzle), Points (darker ears, tail and
-- face), Patches (two patches on the back).
CatConfig.CoatPatterns = {
	Tabby = { accent = Color3.fromRGB(120, 82, 46), style = "Stripes" },
	Tuxedo = { accent = Color3.fromRGB(245, 244, 240), style = "Chest" },
	Calico = { accent = Color3.fromRGB(222, 132, 60), style = "Patches" },
	Siamese = { accent = Color3.fromRGB(92, 70, 58), style = "Points" },
	Lilac = { accent = Color3.fromRGB(246, 236, 250), style = "Chest" },
	BlueSmoke = { accent = Color3.fromRGB(84, 96, 124), style = "Points" },
	Cinnamon = { accent = Color3.fromRGB(226, 160, 110), style = "Stripes" },
	Starlight = { accent = Color3.fromRGB(250, 226, 140), style = "Patches" },
	RoseGold = { accent = Color3.fromRGB(214, 150, 120), style = "Points" },
} :: { [string]: { accent: Color3, style: string } }

-- Coats with a small sparkle effect (Legendary).
CatConfig.Sparkle = {
	Starlight = true,
	RoseGold = true,
} :: { [string]: boolean }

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
		catSlots = 8, -- room for cats; buying more comes later
		treats = 0, -- treats held, for befriending strays (step 4a)
		nextStrayAt = 120, -- seconds of play until the first stray (RescueConfig.FIRST_STRAY)
		-- stray = nil until one appears; see RescueRules.rollStray
		album = {},
		furniture = {}, -- [spot id] = furniture item id, e.g. { Spot1 = "Bed" }
		ownedMenu = { DripCoffee = true }, -- [menu item id] = true; see MenuConfig
		ownedFurniture = {}, -- [furniture item id] = true; see FurnitureConfig
		cats = {
			{
				id = 1, name = "Mochi", coat = "Cream", personality = "Shy",
				rarity = "Common", gender = "Girl", locked = false, outfit = {},
				discovered = {}, -- [itemName] = true once the player has tried it
				likesOutfit = "Bow", dislikesOutfit = "Hat", likesFurniture = "Bed",
			},
			{
				id = 2, name = "Pumpkin", coat = "Orange", personality = "Chaotic",
				rarity = "Common", gender = "Boy", locked = false, outfit = {},
				discovered = {}, -- [itemName] = true once the player has tried it
				likesOutfit = "Cape", dislikesOutfit = "Glasses", likesFurniture = "CatTree",
			},
			{
				id = 3, name = "Biscuit", coat = "Gray", personality = "Clingy",
				rarity = "Common", gender = "Boy", locked = false, outfit = {},
				discovered = {}, -- [itemName] = true once the player has tried it
				likesOutfit = "Hat", dislikesOutfit = "Cape", likesFurniture = "Sofa",
			},
		},
	}
end

-- Genders of the three starter cats, for saves made before cats had one.
CatConfig.STARTER_GENDERS = { [1] = "Girl", [2] = "Boy", [3] = "Boy" } :: { [number]: string }

-- Brings one saved cat up to date. PlayerData's top-level fill does not reach
-- inside cats, so each new cat field gets its default here.
function CatConfig.upgradeCat(cat)
	if cat.outfit == nil then
		cat.outfit = {}
	end
	if cat.discovered == nil then
		cat.discovered = {}
	end
	if cat.gender == nil then
		cat.gender = CatConfig.STARTER_GENDERS[cat.id] -- other cats got theirs when rescued
	end
end

return CatConfig
