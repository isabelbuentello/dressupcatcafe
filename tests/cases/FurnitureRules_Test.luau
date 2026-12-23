-- ModuleScript: ServerStorage > UnitTest > Cases > FurnitureRules_Test
-- Tests for ServerScriptService.FurnitureRules: placing, the favourite count,
-- and where a cat chooses to rest. Values come from
-- docs/superpowers/plans/2026-12-22-economy-3b.md, Task 1.
return function(t)
	local Rules = require(game:GetService("ServerScriptService").FurnitureRules)
	local expect = t.expect

	local function save()
		return { coins = 0, ownedFurniture = { Bed = true, Sofa = true }, furniture = {} }
	end

	t.test("placing an owned piece fills the spot", function()
		local d = save()
		local ok = Rules.tryPlace(d, "Spot2", "Bed")
		expect.truthy(ok)
		expect.equal(d.furniture.Spot2, "Bed")
		expect.equal(d.furniture.Spot1, nil)
	end)

	t.test("placing a placed piece moves it", function()
		local d = save()
		Rules.tryPlace(d, "Spot1", "Bed")
		expect.truthy(Rules.tryPlace(d, "Spot3", "Bed"))
		expect.equal(d.furniture.Spot1, nil)
		expect.equal(d.furniture.Spot3, "Bed")
	end)

	t.test("placing into a full spot replaces what was there", function()
		local d = save()
		Rules.tryPlace(d, "Spot1", "Bed")
		expect.truthy(Rules.tryPlace(d, "Spot1", "Sofa"))
		expect.equal(d.furniture.Spot1, "Sofa")
		for _, item in d.furniture do
			expect.truthy(item ~= "Bed")
		end
		expect.equal(d.ownedFurniture.Bed, true)
	end)

	t.test("nil empties a spot", function()
		local d = save()
		Rules.tryPlace(d, "Spot1", "Bed")
		expect.truthy(Rules.tryPlace(d, "Spot1", nil))
		expect.equal(d.furniture.Spot1, nil)
		expect.truthy(Rules.tryPlace(d, "Spot2", nil))
	end)

	-- Spot ids must be strings: a data store cannot save number keys with gaps.
	t.test("bad places change nothing", function()
		local cases = {
			{ 1, "Bed", "Unknown spot" }, { "Spot4", "Bed", "Unknown spot" },
			{ nil, "Bed", "Unknown spot" }, { {}, "Bed", "Unknown spot" },
			{ "Spot1", "Throne", "Unknown item" }, { "Spot1", 5, "Unknown item" },
			{ "Spot1", {}, "Unknown item" }, { "Spot1", "CatTree", "Not owned" },
		}
		for _, c in cases do
			local d = save()
			local ok, reason = Rules.tryPlace(d, c[1], c[2])
			expect.falsy(ok)
			expect.equal(reason, c[3])
			expect.equal(next(d.furniture), nil)
		end
	end)

	t.test("favourite count counts cats whose favourite is placed", function()
		local cats = { { likesFurniture = "Bed" }, { likesFurniture = "Bed" }, { likesFurniture = "Sofa" }, {} }
		expect.equal(Rules.favouriteCount(cats, { Spot1 = "Bed" }), 2)
		expect.equal(Rules.favouriteCount(cats, {}), 0)
		expect.equal(Rules.favouriteCount({ { likesFurniture = "Throne" } }, { Spot1 = "Throne" }), 0)
	end)

	local visit = { favourite = 0.4, other = 0.15 }

	t.test("rest choice prefers the favourite", function()
		local furniture = { Spot1 = "Bed", Spot2 = "Sofa" }
		expect.equal(Rules.chooseRest("Bed", furniture, visit, 0.39, 0), "Spot1")
		expect.equal(Rules.chooseRest("Bed", furniture, visit, 0.40, 0), "Spot2")
		expect.equal(Rules.chooseRest("Bed", furniture, visit, 0.55, 0), nil)
	end)

	t.test("rest choice without the favourite placed", function()
		local furniture = { Spot2 = "Sofa" }
		expect.equal(Rules.chooseRest("Bed", furniture, visit, 0.10, 0), "Spot2")
		expect.equal(Rules.chooseRest("Bed", furniture, visit, 0.15, 0), nil)
	end)

	t.test("rest choice with nothing placed is nil", function()
		expect.equal(Rules.chooseRest("Bed", {}, visit, 0, 0), nil)
		expect.equal(Rules.chooseRest("Throne", { Spot1 = "Throne" }, visit, 0, 0), nil)
	end)
end
