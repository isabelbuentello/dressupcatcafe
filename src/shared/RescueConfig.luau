--!strict
-- ModuleScript: ReplicatedStorage > RescueConfig
-- Settings for rescuing strays (step 4a). Server and client both read this.
-- Every number here is Proposed in docs/superpowers/specs/2026-12-23-rescues-design.md
-- and can be tuned after playtesting.

local RescueConfig = {}

-- Seconds of play between strays, and before a new save's first stray.
RescueConfig.STRAY_INTERVAL = 600
RescueConfig.FIRST_STRAY = 120

-- Dev tool, Studio only: strays come at most this many seconds apart in
-- Studio playtests. Ignored in live servers. Set back to nil before release
-- (see Known issues in docs/PROJECT.md).
RescueConfig.STUDIO_STRAY_SECONDS = 30 :: number?

-- Studs. Within this distance a stray notices you, and treats can be given.
RescueConfig.CLOSE_DISTANCE = 12

-- Walk speeds (studs per second). Moving faster than RUN_SPEED towards a
-- stray scares it. A jump faster than IGNORE_SPEED is a respawn or teleport.
RescueConfig.SNEAK_SPEED = 6
RescueConfig.WALK_SPEED = 16
RescueConfig.RUN_SPEED = 9
RescueConfig.IGNORE_SPEED = 30

-- Staying close and calm earns CALM_GAIN hearts every CALM_SECONDS.
RescueConfig.CALM_GAIN = 0.5
RescueConfig.CALM_SECONDS = 10

-- Running at a stray costs SPOOK_COST hearts; then it cannot be scared again
-- for SPOOK_SAFE seconds.
RescueConfig.SPOOK_COST = 1
RescueConfig.SPOOK_SAFE = 5

-- Treats: bought in the shop, given near a stray.
RescueConfig.TREAT_COST = 25
RescueConfig.TREAT_HEARTS = 1
RescueConfig.TREAT_CALM = 60 -- seconds the stray ignores running after a treat
RescueConfig.TREAT_COOLDOWN = 15
RescueConfig.MAX_TREATS = 99

-- Meow sound for a new stray. Empty means no sound; the banner still shows.
RescueConfig.MEOW_ASSET = ""

-- How rare each kind of stray is, and how many hearts it takes.
RescueConfig.Rarities = {
	Common = { order = 1, chance = 0.70, hearts = 5 },
	Uncommon = { order = 2, chance = 0.20, hearts = 5 },
	Rare = { order = 3, chance = 0.08, hearts = 7 },
	Legendary = { order = 4, chance = 0.02, hearts = 10 },
}

-- Coat ids by rarity. Colours and patterns live in CatConfig.
RescueConfig.CoatsByRarity = {
	Common = { "Orange", "Gray", "Cream", "Black", "White", "Brown" },
	Uncommon = { "Tabby", "Tuxedo", "Calico", "Siamese" },
	Rare = { "Lilac", "BlueSmoke", "Cinnamon" },
	Legendary = { "Starlight", "RoseGold" },
}

-- Order matters: rolls index this list.
RescueConfig.Personalities = { "Shy", "Chaotic", "Clingy", "Lazy", "Curious" }

-- Shown when you first get close. A stray's gender is not known yet, so "they".
RescueConfig.Hints = {
	Shy = "They keep their distance and watch you without blinking…",
	Chaotic = "They're chasing a leaf in circles!",
	Clingy = "They rub their cheek against everything nearby.",
	Lazy = "They're sprawled out, sniffing for snacks.",
	Curious = "They peek at you, then at everything else.",
}

-- The rescue areas, behind the row of cafes (the cafes open towards +Z).
-- `center` is in world space at y = 0; the area floor's top is at y = 1.
-- `spots` are hiding places, as offsets from `center`. Add an area by building
-- it in RescueAreas and adding a row here.
RescueConfig.FLOOR_TOP = 1
RescueConfig.Areas = {
	ParkingLot = {
		order = 1,
		label = "the parking lot",
		center = Vector3.new(0, 0, -30),
		size = Vector3.new(34, 0, 34),
		spots = {
			Vector3.new(-11, 0, -7),
			Vector3.new(10, 0, -11),
			Vector3.new(-9, 0, 10),
			Vector3.new(11, 0, 8),
		},
	},
	Dumpster = {
		order = 2,
		label = "the dumpster",
		center = Vector3.new(26, 0, 15),
		size = Vector3.new(34, 0, 34),
		spots = {
			Vector3.new(-10, 0, -6),
			Vector3.new(9, 0, -6),
			Vector3.new(-11, 0, 9),
			Vector3.new(10, 0, 10),
		},
	},
	Forest = {
		order = 3,
		label = "the mini forest",
		center = Vector3.new(-26, 0, 15),
		size = Vector3.new(34, 0, 34),
		spots = {
			Vector3.new(-9, 0, -10),
			Vector3.new(11, 0, -4),
			Vector3.new(-12, 0, 6),
			Vector3.new(6, 0, 11),
		},
	},
}

-- Area ids in a fixed order, for rolls and for building.
function RescueConfig.areaOrder(): { string }
	local ids = {}
	for id in RescueConfig.Areas do
		table.insert(ids, id)
	end
	table.sort(ids, function(a, b)
		return RescueConfig.Areas[a].order < RescueConfig.Areas[b].order
	end)
	return ids
end

-- The area a position is inside (height ignored), or nil.
function RescueConfig.areaAt(position: Vector3): string?
	for id, area in RescueConfig.Areas do
		local offset = position - area.center
		if math.abs(offset.X) <= area.size.X / 2 and math.abs(offset.Z) <= area.size.Z / 2 then
			return id
		end
	end
	return nil
end

-- A hiding spot's world position, on the area floor.
function RescueConfig.spotPosition(areaId: string, spotIndex: number): Vector3
	local area = RescueConfig.Areas[areaId]
	local spot = area.spots[spotIndex]
	return area.center + spot + Vector3.new(0, RescueConfig.FLOOR_TOP, 0)
end

return RescueConfig
