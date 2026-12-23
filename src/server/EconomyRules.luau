-- ModuleScript: ServerScriptService > EconomyRules
-- The money maths of step 3, as pure functions. No Instances, no time, no
-- randomness, so every rule here is covered by tests/cases/EconomyRules_Test.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MenuConfig = require(ReplicatedStorage:WaitForChild("MenuConfig"))
local FurnitureConfig = require(ReplicatedStorage:WaitForChild("FurnitureConfig"))
local RescueConfig = require(ReplicatedStorage:WaitForChild("RescueConfig"))

local EconomyRules = {}

-- Coins per minute from owned menu items. Unknown ids earn nothing.
function EconomyRules.baseRate(ownedMenu)
	local rate = 0
	if type(ownedMenu) ~= "table" then
		return rate
	end
	for id, owned in ownedMenu do
		local item = MenuConfig.Items[id]
		if owned and item then
			rate += item.coinsPerMinute
		end
	end
	return rate
end

-- The base rate with the happy-cat and favourite-furniture bonuses, each capped.
function EconomyRules.onlineRate(base, happyCats, favouriteFurnitureCats)
	local happy = math.min(happyCats * MenuConfig.HAPPY_BONUS, MenuConfig.HAPPY_BONUS_MAX)
	local furniture = math.min(favouriteFurnitureCats * MenuConfig.FURNITURE_BONUS, MenuConfig.FURNITURE_BONUS_MAX)
	return base * (1 + happy + furniture)
end

local function ownedCount(ownedMenu)
	local count = 0
	if type(ownedMenu) == "table" then
		for id, owned in ownedMenu do
			if owned and MenuConfig.Items[id] then
				count += 1
			end
		end
	end
	return count
end

-- Seconds between customer visits. More menu items bring customers more often.
function EconomyRules.visitInterval(ownedMenu)
	local extra = math.max(ownedCount(ownedMenu) - 1, 0)
	return math.max(
		MenuConfig.VISIT_BASE_SECONDS - extra * MenuConfig.VISIT_STEP_SECONDS,
		MenuConfig.VISIT_MIN_SECONDS
	)
end

-- Seconds away since the last save, capped. Anything odd counts as no time.
function EconomyRules.awaySeconds(lastSeen, now)
	if type(lastSeen) ~= "number" or type(now) ~= "number" or lastSeen ~= lastSeen then
		return 0
	end
	return math.clamp(now - lastSeen, 0, MenuConfig.OFFLINE_CAP_SECONDS)
end

-- Offline coins: a share of the base rate for the time away, rounded down.
function EconomyRules.offlineCoins(base, away)
	return math.floor(base * MenuConfig.OFFLINE_SHARE * away / 60)
end

-- Splits pending income into whole coins to pay now and the fraction to keep.
function EconomyRules.takeWholeCoins(pending)
	local whole = math.floor(pending)
	return whole, pending - whole
end

-- What each shop category sells, and where a save records what it owns.
local CATEGORIES = {
	Menu = { config = MenuConfig, field = "ownedMenu" },
	Furniture = { config = FurnitureConfig, field = "ownedFurniture" },
}

-- Buys an item for a save, or explains why not. Changes `data` only on success.
function EconomyRules.tryBuy(data, category, itemId)
	-- Treats are used up, so they are counted instead of owned once.
	if category == "Treat" then
		if itemId ~= "Treat" then
			return false, "Unknown item"
		end
		local held = data.treats or 0
		if held >= RescueConfig.MAX_TREATS then
			return false, "Treat bag full"
		end
		if data.coins < RescueConfig.TREAT_COST then
			return false, "Not enough coins"
		end
		data.coins -= RescueConfig.TREAT_COST
		data.treats = held + 1
		return true, nil
	end

	local shop = type(category) == "string" and CATEGORIES[category]
	if not shop or not shop.config.isValidItem(itemId) then
		return false, "Unknown item"
	end
	data[shop.field] = data[shop.field] or {}
	local owned = data[shop.field]
	if owned[itemId] then
		return false, "Already owned"
	end
	local cost = shop.config.Items[itemId].cost
	if data.coins < cost then
		return false, "Not enough coins"
	end
	data.coins -= cost
	owned[itemId] = true
	return true, nil
end

return EconomyRules
