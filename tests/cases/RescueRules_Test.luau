-- ModuleScript: ServerStorage > UnitTest > Cases > RescueRules_Test
-- Tests for ServerScriptService.RescueRules, ReplicatedStorage.CatNames, and
-- CatConfig.upgradeCat. Values come from
-- docs/superpowers/plans/2026-12-23-rescues-4a.md, Task 1.
return function(t)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Rules = require(game:GetService("ServerScriptService").RescueRules)
	local RescueConfig = require(ReplicatedStorage.RescueConfig)
	local CatNames = require(ReplicatedStorage.CatNames)
	local CatConfig = require(ReplicatedStorage.CatConfig)
	local FurnitureConfig = require(ReplicatedStorage.FurnitureConfig)
	local expect = t.expect

	local function stray(hearts, rarity)
		return {
			area = "Dumpster", spot = 1, rarity = rarity or "Common", gender = "Girl",
			coat = "Gray", personality = "Shy", likesOutfit = "Bow", dislikesOutfit = "Hat",
			likesFurniture = "Bed", hearts = hearts,
		}
	end

	local function save(catCount)
		local cats = {}
		for i = 1, catCount do
			table.insert(cats, { id = i, name = "Cat" .. i })
		end
		return { cats = cats, nextCatId = catCount + 1, catSlots = 8, treats = 0, nextStrayAt = 0 }
	end

	local function contains(list, value)
		return table.find(list, value) ~= nil
	end

	t.test("rarity bands match the chances", function()
		expect.equal(Rules.rarityFor(0), "Common")
		expect.equal(Rules.rarityFor(0.6999), "Common")
		expect.equal(Rules.rarityFor(0.70), "Uncommon")
		expect.equal(Rules.rarityFor(0.8999), "Uncommon")
		expect.equal(Rules.rarityFor(0.90), "Rare")
		expect.equal(Rules.rarityFor(0.9799), "Rare")
		expect.equal(Rules.rarityFor(0.98), "Legendary")
		expect.equal(Rules.rarityFor(0.9999), "Legendary")
	end)

	t.test("hearts needed by rarity", function()
		expect.equal(Rules.maxHearts("Common"), 5)
		expect.equal(Rules.maxHearts("Uncommon"), 5)
		expect.equal(Rules.maxHearts("Rare"), 7)
		expect.equal(Rules.maxHearts("Legendary"), 10)
	end)

	t.test("a rolled stray is complete and valid", function()
		local outfits = CatConfig.itemOrder()
		local furniture = FurnitureConfig.itemOrder()
		for i = 1, 200 do
			local rng = Random.new(i)
			local function r()
				return rng:NextNumber()
			end
			local s = Rules.rollStray({
				rarity = r(), gender = r(), coat = r(), personality = r(), likesOutfit = r(),
				dislikesOutfit = r(), likesFurniture = r(), area = r(), spot = r(),
			})
			expect.truthy(s.gender == "Boy" or s.gender == "Girl")
			expect.truthy(contains(RescueConfig.CoatsByRarity[s.rarity], s.coat))
			expect.truthy(contains(RescueConfig.Personalities, s.personality))
			expect.truthy(contains(outfits, s.likesOutfit))
			expect.truthy(contains(outfits, s.dislikesOutfit))
			expect.truthy(s.likesOutfit ~= s.dislikesOutfit)
			expect.truthy(contains(furniture, s.likesFurniture))
			local area = RescueConfig.Areas[s.area]
			expect.truthy(area ~= nil)
			expect.truthy(s.spot >= 1 and s.spot <= #area.spots)
			expect.equal(s.hearts, 0)
		end
	end)

	t.test("hearts clamp and round to halves", function()
		expect.equal(Rules.addHearts(4.5, 2, 5), 5)
		expect.equal(Rules.addHearts(0.5, -1, 5), 0)
		expect.equal(Rules.addHearts(1, 2.5, 10), 3.5)
		expect.equal(Rules.addHearts(1, 0.26, 5), 1.5)
	end)

	t.test("approach: running at a stray spooks it", function()
		expect.equal(Rules.judgeApproach(8, 14, true, 10, 0, 0), "spook")
	end)

	t.test("approach: sneaking close is calm", function()
		expect.equal(Rules.judgeApproach(8, 5, true, 10, 0, 0), "close")
		expect.equal(Rules.judgeApproach(8, 0, false, 10, 0, 0), "close")
	end)

	t.test("approach: no spook while safe, calm, running away, or far", function()
		expect.truthy(Rules.judgeApproach(8, 14, true, 10, 12, 0) ~= "spook")
		expect.truthy(Rules.judgeApproach(8, 14, true, 10, 0, 40) ~= "spook")
		expect.truthy(Rules.judgeApproach(8, 14, false, 10, 0, 0) ~= "spook")
		expect.equal(Rules.judgeApproach(13, 14, true, 10, 0, 0), "none")
	end)

	t.test("approach: a teleport-sized jump is ignored", function()
		expect.equal(Rules.judgeApproach(3, 80, true, 10, 0, 0), "none")
	end)

	t.test("next spot always moves", function()
		for current = 1, 4 do
			for _, roll in { 0, 0.5, 0.999 } do
				local nextSpot = Rules.nextSpot(current, 4, roll)
				expect.truthy(nextSpot ~= current)
				expect.truthy(nextSpot >= 1 and nextSpot <= 4)
			end
		end
	end)

	t.test("treats: give, refuse, and change nothing on refusal", function()
		local d = save(3)
		d.stray = stray(2)
		d.treats = 1
		expect.truthy(Rules.tryGiveTreat(d, 100, -1000))
		expect.equal(d.treats, 0)
		expect.equal(d.stray.hearts, 3)

		local ok, reason = Rules.tryGiveTreat(d, 200, -1000)
		expect.falsy(ok)
		expect.equal(reason, "No treats")

		d.treats = 3
		ok, reason = Rules.tryGiveTreat(d, 100, 95)
		expect.falsy(ok)
		expect.equal(reason, "Too soon")
		expect.equal(d.treats, 3)
		expect.equal(d.stray.hearts, 3)

		d.stray.hearts = 5
		ok, reason = Rules.tryGiveTreat(d, 300, -1000)
		expect.equal(reason, "Already full")
		expect.equal(d.treats, 3)

		d.stray = nil
		ok, reason = Rules.tryGiveTreat(d, 400, -1000)
		expect.equal(reason, "No stray")
		expect.equal(d.treats, 3)
	end)

	t.test("join: adds the cat and clears the stray", function()
		local d = save(3)
		d.stray = stray(7, "Rare")
		d.stray.coat = "Lilac"
		local name = CatNames.List[1]
		local cat = Rules.tryJoin(d, name)
		expect.truthy(cat)
		expect.equal(cat.id, 4)
		expect.equal(cat.name, name)
		expect.equal(cat.rarity, "Rare")
		expect.equal(cat.gender, "Girl")
		expect.equal(cat.coat, "Lilac")
		expect.equal(cat.locked, false)
		expect.deepEqual(cat.outfit, {})
		expect.equal(#d.cats, 4)
		expect.equal(d.cats[4], cat)
		expect.equal(d.nextCatId, 5)
		expect.equal(d.stray, nil)
		expect.equal(d.nextStrayAt, 600)
	end)

	t.test("join: refusals change nothing", function()
		local name = CatNames.List[1]
		local function check(d, joinName, expected)
			local before, beforeId, beforeStray = #d.cats, d.nextCatId, d.stray
			local cat, reason = Rules.tryJoin(d, joinName)
			expect.equal(cat, nil)
			expect.equal(reason, expected)
			expect.equal(#d.cats, before)
			expect.equal(d.nextCatId, beforeId)
			expect.equal(d.stray, beforeStray)
		end

		local d = save(3)
		d.stray = stray(4.5)
		check(d, name, "Not ready")

		d = save(8)
		d.stray = stray(5)
		check(d, name, "Cafe full")

		d = save(3)
		d.stray = stray(5)
		for _, bad in { "Xyzzy", 5, {}, nil :: any } do
			check(d, bad, "Unknown name")
		end

		d = save(3)
		check(d, name, "No stray")
	end)

	t.test("names: search puts starts-with first", function()
		local first = CatNames.List[1]
		local prefix = string.lower(string.sub(first, 1, 2))
		local results = CatNames.search(prefix, 50)
		expect.truthy(#results > 0)
		expect.equal(string.lower(string.sub(results[1], 1, 2)), prefix)
		local seenMiddle = false
		for _, result in results do
			local starts = string.sub(string.lower(result), 1, #prefix) == prefix
			if not starts then
				seenMiddle = true
				expect.truthy(string.find(string.lower(result), prefix, 1, true) ~= nil)
			else
				expect.falsy(seenMiddle) -- no starts-with result after a middle one
			end
			expect.truthy(CatNames.isValid(result))
		end
		expect.truthy(#CatNames.search("a", 5) <= 5)
		expect.equal(#CatNames.search("", 10), 0)
		expect.equal(#CatNames.search("   ", 10), 0)
	end)

	t.test("names: list is clean", function()
		local seen = {}
		expect.truthy(#CatNames.List >= 150)
		for _, name in CatNames.List do
			expect.falsy(seen[name])
			seen[name] = true
			expect.truthy(#name >= 2 and #name <= 12)
			expect.truthy(CatNames.isValid(name))
		end
		local first = CatNames.List[1]
		if string.lower(first) ~= first then
			expect.falsy(CatNames.isValid(string.lower(first)))
		end
		expect.falsy(CatNames.isValid(5))
		expect.falsy(CatNames.isValid(nil))
	end)

	t.test("starter genders reach old saves only", function()
		local mochi = { id = 1 }
		CatConfig.upgradeCat(mochi)
		expect.equal(mochi.gender, "Girl")
		expect.deepEqual(mochi.outfit, {})
		expect.deepEqual(mochi.discovered, {})
		for _, id in { 2, 3 } do
			local cat = { id = id }
			CatConfig.upgradeCat(cat)
			expect.equal(cat.gender, "Boy")
		end
		local other = { id = 9 }
		CatConfig.upgradeCat(other)
		expect.equal(other.gender, nil)
		local kept = { id = 2, gender = "Girl" }
		CatConfig.upgradeCat(kept)
		expect.equal(kept.gender, "Girl")
	end)
	t.test("cafes ring the rescue park, fronts facing in", function()
		local center = CatConfig.MAP_CENTER
		expect.truthy(center ~= nil)
		local half = CatConfig.CAFE_SIZE / 2
		-- How far the rescue areas reach from the middle, corners included.
		local reach = 0
		for _, id in RescueConfig.areaOrder() do
			local area = RescueConfig.Areas[id]
			local offset = area.center - center
			local corner = Vector3.new(math.abs(offset.X) + area.size.X / 2, 0, math.abs(offset.Z) + area.size.Z / 2)
			reach = math.max(reach, corner.Magnitude)
		end
		for slot = 1, CatConfig.MAX_CAFES do
			local origin = CatConfig.cafeOrigin(slot)
			local flat = Vector3.new(origin.Position.X - center.X, 0, origin.Position.Z - center.Z)
			expect.truthy(math.abs(flat.Magnitude - CatConfig.CAFE_RING_RADIUS) < 0.01)
			-- The open front is the cafe's +Z side; it must point at the middle.
			local front = origin:VectorToWorldSpace(Vector3.new(0, 0, 1))
			expect.truthy(front:Dot(-flat.Unit) > 0.99)
			-- A clear walk of at least 12 studs between a cafe front and the park.
			expect.truthy(flat.Magnitude - half - reach >= 12)
			-- Customers wait outside the front, never inside a rescue area.
			expect.equal(RescueConfig.areaAt((origin * CFrame.new(CatConfig.Layout.OUTSIDE)).Position), nil)
			-- Neighbouring cafes do not touch.
			local nextOrigin = CatConfig.cafeOrigin(slot % CatConfig.MAX_CAFES + 1)
			expect.truthy((nextOrigin.Position - origin.Position).Magnitude > CatConfig.CAFE_SIZE * math.sqrt(2) + 4)
		end
	end)
end
