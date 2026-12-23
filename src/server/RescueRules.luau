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

-- A cat's likes from three rolls in [0, 1): the outfit it likes, the one
-- it dislikes (never the same), and its favourite furniture. Nothing else
-- (coat, rarity, personality) goes in, so any cat can like anything.
function RescueRules.rollLikes(likeRoll, dislikeRoll, furnitureRoll)
	local outfits = CatConfig.itemOrder()
	local likesOutfit = pick(outfits, likeRoll)
	local others = {}
	for _, name in outfits do
		if name ~= likesOutfit then
			table.insert(others, name)
		end
	end
	return likesOutfit, pick(others, dislikeRoll), pick(FurnitureConfig.itemOrder(), furnitureRoll)
end

-- Gives a brand-new save's starter cats their own rolled likes, so every
-- player's Mochi, Pumpkin and Biscuit are different. random() returns [0, 1).
function RescueRules.randomizeStarterLikes(data, random)
	for _, cat in data.cats do
		cat.likesOutfit, cat.dislikesOutfit, cat.likesFurniture = RescueRules.rollLikes(random(), random(), random())
	end
end

-- A new stray from a table of rolls: rarity, gender, coat, personality,
-- likesOutfit, dislikesOutfit, likesFurniture, area, spot.
function RescueRules.rollStray(r)
	local rarity = RescueRules.rarityFor(r.rarity)
	local likesOutfit, dislikesOutfit, likesFurniture = RescueRules.rollLikes(r.likesOutfit, r.dislikesOutfit, r.likesFurniture)
	local area = pick(RescueConfig.areaOrder(), r.area)
	return {
		area = area,
		spot = 1 + math.floor(r.spot * #RescueConfig.Areas[area].spots),
		rarity = rarity,
		gender = if r.gender < 0.5 then "Girl" else "Boy",
		coat = pick(RescueConfig.CoatsByRarity[rarity], r.coat),
		personality = pick(RescueConfig.Personalities, r.personality),
		likesOutfit = likesOutfit,
		dislikesOutfit = dislikesOutfit,
		likesFurniture = likesFurniture,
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

---------------------------------------------------------------------------
-- Mini games (4b). A session is { game = { token, gameId, startedAt }?,
-- nextGameAt = number }; it lives on the server and is never saved.
---------------------------------------------------------------------------

local RESULTS = { good = true, okay = true, miss = true }

-- Hearts for a result, and whether the game was the stray's favourite.
function RescueRules.miniGameHearts(gameId, result, personality)
	local base = RescueConfig.GAME_HEARTS[result] or 0
	if base <= 0 then
		return 0, false
	end
	local favourite = RescueConfig.Favourites[personality]
	if favourite == "Any" or favourite == gameId then
		return base + RescueConfig.FAVOURITE_BONUS, true
	end
	return base, false
end

-- Opens a game, replacing any game left open. Returns true, or false and why.
function RescueRules.tryStartGame(session, stray, gameId, now, distance, token)
	if type(stray) ~= "table" then
		return false, "No stray"
	end
	if stray.hearts >= RescueRules.maxHearts(stray.rarity) then
		return false, "Already full"
	end
	if type(gameId) ~= "string" or RescueConfig.MiniGames[gameId] == nil then
		return false, "Unknown game"
	end
	if distance > RescueConfig.CLOSE_DISTANCE then
		return false, "Too far away"
	end
	if now < session.nextGameAt then
		return false, "Too soon"
	end
	session.game = { token = token, gameId = gameId, startedAt = now }
	return true, nil
end

-- Takes a game's result once. Returns the hearts actually added (after the
-- cap) and whether it was the favourite, or nil and why. A stray that is
-- already full simply gains nothing.
function RescueRules.tryFinishGame(session, stray, token, result, now, distance)
	local open = session.game
	if open == nil or type(stray) ~= "table" then
		return nil, "No game"
	end
	if token ~= open.token then
		return nil, "Wrong game"
	end
	if type(result) ~= "string" or not RESULTS[result] then
		return nil, "Unknown result"
	end
	if now - open.startedAt < RescueConfig.MiniGames[open.gameId].minSeconds then
		return nil, "Too quick"
	end
	if distance > RescueConfig.CLOSE_DISTANCE then
		return nil, "Too far away"
	end
	local amount, favourite = RescueRules.miniGameHearts(open.gameId, result, stray.personality)
	local before = stray.hearts
	stray.hearts = RescueRules.addHearts(before, amount, RescueRules.maxHearts(stray.rarity))
	session.game = nil
	session.nextGameAt = now + RescueConfig.GAME_WAIT
	return stray.hearts - before, nil, favourite
end

return RescueRules
