-- ModuleScript: ServerScriptService > FurnitureRules
-- Furniture rules as pure functions: placing, the favourite-furniture count for
-- the income bonus, and where a cat chooses to rest. No Instances and no
-- randomness (rolls are passed in), so tests/cases/FurnitureRules_Test covers all of it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FurnitureConfig = require(ReplicatedStorage:WaitForChild("FurnitureConfig"))

local FurnitureRules = {}

-- Puts an owned piece in a spot, moves it there if it is placed elsewhere, or
-- empties the spot when itemId is nil. Whatever was in the spot goes back to
-- storage, still owned. Changes data.furniture only on success.
function FurnitureRules.tryPlace(data, spotId, itemId)
	if not FurnitureConfig.isValidSpot(spotId) then
		return false, "Unknown spot"
	end
	data.furniture = data.furniture or {}
	if itemId == nil then
		data.furniture[spotId] = nil
		return true, nil
	end
	if not FurnitureConfig.isValidItem(itemId) then
		return false, "Unknown item"
	end
	if not (data.ownedFurniture and data.ownedFurniture[itemId]) then
		return false, "Not owned"
	end
	for spot, placed in data.furniture do
		if placed == itemId then
			data.furniture[spot] = nil
		end
	end
	data.furniture[spotId] = itemId
	return true, nil
end

local function isPlaced(furniture, itemId)
	if type(furniture) ~= "table" or not FurnitureConfig.isValidItem(itemId) then
		return nil
	end
	for spot, placed in furniture do
		if placed == itemId and FurnitureConfig.isValidSpot(spot) then
			return spot
		end
	end
	return nil
end

-- How many cats have their favourite piece placed somewhere. Feeds the
-- furniture income bonus.
function FurnitureRules.favouriteCount(cats, furniture)
	local count = 0
	for _, cat in cats or {} do
		if isPlaced(furniture, cat.likesFurniture) then
			count += 1
		end
	end
	return count
end

-- Where a cat rests next, or nil to wander as usual. `roll` and `pickRoll`
-- are numbers in [0, 1). The favourite wins `visit.favourite` of the time
-- when placed; another placed piece takes the next `visit.other`.
function FurnitureRules.chooseRest(favourite, furniture, visit, roll, pickRoll)
	local threshold = 0
	local favouriteSpot = isPlaced(furniture, favourite)
	if favouriteSpot then
		if roll < visit.favourite then
			return favouriteSpot
		end
		threshold = visit.favourite
	end

	local others = {}
	if type(furniture) == "table" then
		for _, spot in FurnitureConfig.spotOrder() do
			local placed = furniture[spot]
			if spot ~= favouriteSpot and FurnitureConfig.isValidItem(placed) then
				table.insert(others, spot)
			end
		end
	end
	if #others > 0 and roll < threshold + visit.other then
		return others[1 + math.floor(pickRoll * #others)]
	end
	return nil
end

return FurnitureRules
