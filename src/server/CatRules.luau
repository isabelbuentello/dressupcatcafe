-- ModuleScript: ServerScriptService > CatRules
-- Rules about any cat, rescued or starter, as pure functions. Every random
-- choice arrives as a roll in [0, 1). Covered by tests/cases/CatRules_Test.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CatConfig = require(ReplicatedStorage:WaitForChild("CatConfig"))
local FurnitureConfig = require(ReplicatedStorage:WaitForChild("FurnitureConfig"))

local CatRules = {}

local function pick(list, roll)
	return list[1 + math.floor(roll * #list)]
end

-- A cat's likes from three rolls in [0, 1): the outfit it likes, the one
-- it dislikes (never the same), and its favourite furniture. Nothing else
-- (coat, rarity, personality) goes in, so any cat can like anything.
function CatRules.rollLikes(likeRoll, dislikeRoll, furnitureRoll)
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
function CatRules.randomizeStarterLikes(data, random)
	for _, cat in data.cats do
		cat.likesOutfit, cat.dislikesOutfit, cat.likesFurniture = CatRules.rollLikes(random(), random(), random())
	end
end

return CatRules
