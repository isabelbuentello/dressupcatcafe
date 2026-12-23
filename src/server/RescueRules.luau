-- ModuleScript: ServerScriptService > RescueRules
-- The rules of rescuing strays (step 4a), as pure functions. No Instances, no
-- clock, no randomness: every random choice arrives as a roll in [0, 1), and
-- the time arrives as a number. Covered by tests/cases/RescueRules_Test.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RescueConfig = require(ReplicatedStorage:WaitForChild("RescueConfig"))
local CatNames = require(ReplicatedStorage:WaitForChild("CatNames"))
local CatConfig = require(ReplicatedStorage:WaitForChild("CatConfig"))
local FurnitureConfig = require(ReplicatedStorage:WaitForChild("FurnitureConfig"))

local RescueRules = {}

local function pick(list, roll)
	return list[1 + math.floor(roll * #list)]
end

-- Common below 0.70, Uncommon below 0.90, Rare below 0.98, else Legendary.
function RescueRules.rarityFor(roll)
	local ids = {}
	for id in RescueConfig.Rarities do
		table.insert(ids, id)
	end
	table.sort(ids, function(a, b)
		return RescueConfig.Rarities[a].order < RescueConfig.Rarities[b].order
	end)
	local edge = 0
	for _, id in ids do
		edge += RescueConfig.Rarities[id].chance
		-- Rounded, so 0.70 + 0.20 is exactly 0.90 and the bands meet cleanly.
		if roll < math.round(edge * 10000) / 10000 then
			return id
		end
	end
	return ids[#ids]
end

function RescueRules.maxHearts(rarity)
	local entry = RescueConfig.Rarities[rarity]
	return entry and entry.hearts or RescueConfig.Rarities.Common.hearts
end

-- A new stray from a table of rolls: rarity, gender, coat, personality,
-- likesOutfit, dislikesOutfit, likesFurniture, area, spot.
function RescueRules.rollStray(r)
	local rarity = RescueRules.rarityFor(r.rarity)
	local outfits = CatConfig.itemOrder()
	local likesOutfit = pick(outfits, r.likesOutfit)
	local others = {}
	for _, name in outfits do
		if name ~= likesOutfit then
			table.insert(others, name)
		end
	end
	local area = pick(RescueConfig.areaOrder(), r.area)
	return {
		area = area,
		spot = 1 + math.floor(r.spot * #RescueConfig.Areas[area].spots),
		rarity = rarity,
		gender = if r.gender < 0.5 then "Girl" else "Boy",
		coat = pick(RescueConfig.CoatsByRarity[rarity], r.coat),
		personality = pick(RescueConfig.Personalities, r.personality),
		likesOutfit = likesOutfit,
		dislikesOutfit = pick(others, r.dislikesOutfit),
		likesFurniture = pick(FurnitureConfig.itemOrder(), r.likesFurniture),
		hearts = 0,
	}
end

-- Hearts after a change, kept between 0 and max and rounded to a half.
function RescueRules.addHearts(hearts, amount, max)
	return math.clamp(math.round((hearts + amount) * 2) / 2, 0, max)
end

-- What the owner's movement means to the stray this moment.
function RescueRules.judgeApproach(distance, speed, towards, now, safeUntil, calmUntil)
	if distance > RescueConfig.CLOSE_DISTANCE or speed > RescueConfig.IGNORE_SPEED then
		return "none"
	end
	if speed > RescueConfig.RUN_SPEED then
		if towards and now >= safeUntil and now >= calmUntil then
			return "spook"
		end
		return "none"
	end
	return "close"
end

-- A different hiding spot from `current`, when there is more than one.
function RescueRules.nextSpot(current, count, roll)
	if count <= 1 then
		return current
	end
	local index = 1 + math.floor(roll * (count - 1)) -- one of the other count - 1
	if index >= current then
		index += 1
	end
	return index
end

function RescueRules.tryGiveTreat(data, now, lastTreatAt)
	local stray = data.stray
	if type(stray) ~= "table" then
		return false, "No stray"
	end
	local max = RescueRules.maxHearts(stray.rarity)
	if stray.hearts >= max then
		return false, "Already full"
	end
	if (data.treats or 0) < 1 then
		return false, "No treats"
	end
	if now - lastTreatAt < RescueConfig.TREAT_COOLDOWN then
		return false, "Too soon"
	end
	data.treats -= 1
	stray.hearts = RescueRules.addHearts(stray.hearts, RescueConfig.TREAT_HEARTS, max)
	return true, nil
end

-- Turns a won-over stray into a cafe cat. Returns the new cat, or nil and why.
function RescueRules.tryJoin(data, name)
	local stray = data.stray
	if type(stray) ~= "table" then
		return nil, "No stray"
	end
	if stray.hearts < RescueRules.maxHearts(stray.rarity) then
		return nil, "Not ready"
	end
	if #data.cats >= data.catSlots then
		return nil, "Cafe full"
	end
	if not CatNames.isValid(name) then
		return nil, "Unknown name"
	end
	local cat = {
		id = data.nextCatId,
		name = name,
		coat = stray.coat,
		personality = stray.personality,
		rarity = stray.rarity,
		gender = stray.gender,
		likesOutfit = stray.likesOutfit,
		dislikesOutfit = stray.dislikesOutfit,
		likesFurniture = stray.likesFurniture,
		locked = false,
		outfit = {},
		discovered = {},
	}
	table.insert(data.cats, cat)
	data.nextCatId += 1
	data.stray = nil
	data.nextStrayAt = RescueConfig.STRAY_INTERVAL
	return cat, nil
end

return RescueRules
