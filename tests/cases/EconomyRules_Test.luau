-- ModuleScript: ServerStorage > UnitTest > Cases > EconomyRules_Test
-- Tests for ServerScriptService.EconomyRules, the pure money maths of step 3.
-- Expected values come from docs/superpowers/specs/2026-12-22-economy-design.md.
return function(t)
	local Rules = require(game:GetService("ServerScriptService").EconomyRules)
	local expect = t.expect

	local function save(coins, owned)
		return { coins = coins, ownedMenu = owned or { DripCoffee = true } }
	end

	-- The starter save owns only Drip Coffee, which earns 2 a minute.
	t.test("base rate of the starter save is 2", function()
		expect.equal(Rules.baseRate({ DripCoffee = true }), 2)
	end)

	-- Owned items add up: 2 + 3 + 25.
	t.test("base rate sums every owned item", function()
		expect.equal(Rules.baseRate({ DripCoffee = true, CatCookie = true, FishCake = true }), 30)
	end)

	-- An id that is not on the menu earns nothing, and a missing table is 0.
	t.test("base rate ignores unknown ids and nil", function()
		expect.equal(Rules.baseRate({ DripCoffee = true, Pizza = true }), 2)
		expect.equal(Rules.baseRate(nil), 0)
	end)

	-- Two happy cats add 10 percent.
	t.test("each happy cat adds 5 percent", function()
		expect.near(Rules.onlineRate(100, 2, 0), 110)
	end)

	-- Nine happy cats would be 45 percent, but the cap is 25.
	t.test("happy bonus caps at 25 percent", function()
		expect.near(Rules.onlineRate(100, 9, 0), 125)
	end)

	-- Eight favourite-furniture cats would be 16 percent, capped at 10, plus 25 happy.
	t.test("furniture bonus caps at 10 percent and stacks with happy", function()
		expect.near(Rules.onlineRate(100, 5, 8), 135)
	end)

	-- One menu item means a customer every 30 seconds.
	t.test("visit interval is 30s with one item", function()
		expect.equal(Rules.visitInterval({ DripCoffee = true }), 30)
	end)

	-- Each extra item takes 4 seconds off, but never below 14.
	t.test("visit interval drops 4s per extra item to a 14s floor", function()
		expect.equal(Rules.visitInterval({ DripCoffee = true, CatCookie = true }), 26)
		expect.equal(Rules.visitInterval({
			DripCoffee = true, CatCookie = true, StrawberryMilk = true,
			PawPrintLatte = true, FishCake = true,
		}), 14)
	end)

	-- Away time is simply the gap since the last save.
	t.test("away time is now minus lastSeen", function()
		expect.equal(Rules.awaySeconds(1000, 1600), 600)
	end)

	-- Offline earning stops counting after 8 hours.
	t.test("away time caps at 8 hours", function()
		expect.equal(Rules.awaySeconds(0, 100000), 28800)
	end)

	-- A corrupt or skewed lastSeen must never pay anything.
	t.test("away time is 0 for future, missing, or non-number lastSeen", function()
		expect.equal(Rules.awaySeconds(2000, 1000), 0)
		expect.equal(Rules.awaySeconds(nil, 1000), 0)
		expect.equal(Rules.awaySeconds("x", 1000), 0)
	end)

	-- 10 minutes at 2 a minute at half rate is 10; 1.5 minutes at 3 at half rate is 2.25, so 2.
	t.test("offline coins are half the base rate, rounded down", function()
		expect.equal(Rules.offlineCoins(2, 600), 10)
		expect.equal(Rules.offlineCoins(3, 90), 2)
	end)

	-- A sale pays the whole coins and keeps the fraction for next time.
	t.test("takeWholeCoins pays the whole part and keeps the rest", function()
		local paid, rest = Rules.takeWholeCoins(3.75)
		expect.equal(paid, 3)
		expect.near(rest, 0.75)
	end)

	-- Cat Cookie costs 100.
	t.test("buying an affordable item charges and owns it", function()
		local d = save(150)
		local ok = Rules.tryBuy(d, "Menu", "CatCookie")
		expect.truthy(ok)
		expect.equal(d.coins, 50)
		expect.truthy(d.ownedMenu.CatCookie)
	end)

	-- A double click must not charge twice.
	t.test("buying twice charges once", function()
		local d = save(500)
		Rules.tryBuy(d, "Menu", "CatCookie")
		local ok, reason = Rules.tryBuy(d, "Menu", "CatCookie")
		expect.falsy(ok)
		expect.equal(reason, "Already owned")
		expect.equal(d.coins, 400)
	end)

	-- One coin short is still too few.
	t.test("buying without enough coins changes nothing", function()
		local d = save(99)
		local ok, reason = Rules.tryBuy(d, "Menu", "CatCookie")
		expect.falsy(ok)
		expect.equal(reason, "Not enough coins")
		expect.equal(d.coins, 99)
		expect.falsy(d.ownedMenu.CatCookie)
	end)

	-- Whatever a modified client sends, nothing is bought and nothing breaks.
	t.test("bad arguments are rejected without changes", function()
		local cases = {
			{ "Menu", nil }, { "Menu", 5 }, { "Menu", {} }, { nil, "CatCookie" },
			{ "Furniture", "Throne" }, { "Menu", string.rep("a", 10000) },
		}
		for _, args in cases do
			local d = save(5000)
			local ok, reason = Rules.tryBuy(d, args[1], args[2])
			expect.falsy(ok)
			expect.equal(reason, "Unknown item")
			expect.equal(d.coins, 5000)
		end
	end)

	t.test("buying furniture charges and owns it", function()
		local d = save(200)
		local ok = Rules.tryBuy(d, "Furniture", "Bed")
		expect.truthy(ok)
		expect.equal(d.coins, 50)
		expect.equal(d.ownedFurniture.Bed, true)
	end)

	t.test("menu and furniture ids do not cross", function()
		local d = save(5000)
		local ok1, reason1 = Rules.tryBuy(d, "Furniture", "DripCoffee")
		local ok2, reason2 = Rules.tryBuy(d, "Menu", "Bed")
		expect.falsy(ok1)
		expect.equal(reason1, "Unknown item")
		expect.falsy(ok2)
		expect.equal(reason2, "Unknown item")
		expect.equal(d.coins, 5000)
	end)

	t.test("furniture costs are checked", function()
		local d = save(299)
		local ok, reason = Rules.tryBuy(d, "Furniture", "Sofa")
		expect.falsy(ok)
		expect.equal(reason, "Not enough coins")
		expect.equal(d.coins, 299)
	end)

	t.test("buying a treat adds one and charges 25", function()
		local d = save(100)
		expect.truthy(Rules.tryBuy(d, "Treat", "Treat"))
		expect.equal(d.coins, 75)
		expect.equal(d.treats, 1)
		expect.truthy(Rules.tryBuy(d, "Treat", "Treat"))
		expect.equal(d.treats, 2)
	end)

	t.test("treats are refused when broke, full, or misnamed", function()
		local d = save(10)
		local ok, reason = Rules.tryBuy(d, "Treat", "Treat")
		expect.falsy(ok)
		expect.equal(reason, "Not enough coins")
		expect.equal(d.coins, 10)

		d = save(100)
		d.treats = 99
		ok, reason = Rules.tryBuy(d, "Treat", "Treat")
		expect.equal(reason, "Treat bag full")
		expect.equal(d.coins, 100)
		expect.equal(d.treats, 99)

		ok, reason = Rules.tryBuy(d, "Treat", "Cookie")
		expect.equal(reason, "Unknown item")
		expect.equal(d.coins, 100)
	end)
end
