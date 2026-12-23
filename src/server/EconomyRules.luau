-- ModuleScript: ServerScriptService > EconomyRules
-- The money maths of step 3, as pure functions. No Instances, no time, no
-- randomness, so every rule here is covered by tests/cases/EconomyRules_Test.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MenuConfig = require(ReplicatedStorage:WaitForChild("MenuConfig"))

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

-- Buys an item for a save, or explains why not. Changes `data` only on success.
-- Only the menu is for sale in step 3a; furniture arrives in 3b.
function EconomyRules.tryBuy(data, category, itemId)
	if category ~= "Menu" or not MenuConfig.isValidItem(itemId) then
		return false, "Unknown item"
	end
	data.ownedMenu = data.ownedMenu or {}
	if data.ownedMenu[itemId] then
		return false, "Already owned"
	end
	local cost = MenuConfig.Items[itemId].cost
	if data.coins < cost then
		return false, "Not enough coins"
	end
	data.coins -= cost
	data.ownedMenu[itemId] = true
	return true, nil
end

return EconomyRules
