-- ModuleScript: ReplicatedStorage > MenuConfig
-- Menu items and the economy's tuning numbers. Every number here is Proposed
-- (docs/PROJECT.md 4.4 and the step 3 design); tune them by playtesting.

local MenuConfig = {}

-- The client reads `label` and `order` to lay the shop out. The server reads
-- `cost` and `coinsPerMinute`. Ids are what gets saved in `ownedMenu`.
MenuConfig.Items = {
	DripCoffee = { order = 1, label = "Drip Coffee", cost = 0, coinsPerMinute = 2 }, -- free starter
	CatCookie = { order = 2, label = "Cat Cookie", cost = 100, coinsPerMinute = 3 },
	StrawberryMilk = { order = 3, label = "Strawberry Milk", cost = 300, coinsPerMinute = 6 },
	PawPrintLatte = { order = 4, label = "Paw Print Latte", cost = 800, coinsPerMinute = 12 },
	FishCake = { order = 5, label = "Fish Cake", cost = 2000, coinsPerMinute = 25 },
}

-- Bonuses on the online rate.
MenuConfig.HAPPY_BONUS = 0.05 -- per Happy cat
MenuConfig.HAPPY_BONUS_MAX = 0.25
MenuConfig.FURNITURE_BONUS = 0.02 -- per cat whose favourite furniture is placed
MenuConfig.FURNITURE_BONUS_MAX = 0.10

-- Offline earnings: a share of the base rate, no bonuses, capped.
MenuConfig.OFFLINE_SHARE = 0.5
MenuConfig.OFFLINE_CAP_SECONDS = 8 * 60 * 60

-- Customers. A visit is scheduled every VISIT_BASE_SECONDS, minus
-- VISIT_STEP_SECONDS for each menu item after the first, down to VISIT_MIN_SECONDS.
MenuConfig.VISIT_BASE_SECONDS = 30
MenuConfig.VISIT_STEP_SECONDS = 4
MenuConfig.VISIT_MIN_SECONDS = 14
MenuConfig.MAX_CUSTOMERS = 3
MenuConfig.TABLE_CHANCE = 0.5
MenuConfig.SIT_MIN = 10
MenuConfig.SIT_MAX = 20
MenuConfig.WALK_IN_SECONDS = 6 -- from the grass to the register
MenuConfig.REGISTER_PAUSE = 2
MenuConfig.WALK_OUT_SECONDS = 6
MenuConfig.DRAW_DISTANCE = 150 -- clients skip customers in cafes farther than this

function MenuConfig.isValidItem(id)
	return type(id) == "string" and MenuConfig.Items[id] ~= nil
end

-- Item ids in shop order.
function MenuConfig.itemOrder()
	local ids = {}
	for id in MenuConfig.Items do
		table.insert(ids, id)
	end
	table.sort(ids, function(a, b)
		return MenuConfig.Items[a].order < MenuConfig.Items[b].order
	end)
	return ids
end

return MenuConfig
