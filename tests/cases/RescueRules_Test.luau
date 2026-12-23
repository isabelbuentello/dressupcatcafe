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

	t.test("likes: any outfit can be liked, and the dislike is never the like", function()
		local seen = {}
		for i = 0, 19 do
			for j = 0, 9 do
				local like, dislike, furniture = Rules.rollLikes(i / 20, j / 10, 0.5)
				seen[like] = true
				expect.truthy(like ~= dislike)
				expect.truthy(CatConfig.Items[like] ~= nil)
				expect.truthy(CatConfig.Items[dislike] ~= nil)
				expect.truthy(FurnitureConfig.Items[furniture] ~= nil)
			end
		end
		for _, name in CatConfig.itemOrder() do
			expect.truthy(seen[name])
		end
	end)

	t.test("likes: a stray's likes never depend on its coat", function()
		local base = { rarity = 0.1, gender = 0.2, personality = 0.3, likesOutfit = 0.6, dislikesOutfit = 0.4, likesFurniture = 0.7, area = 0.1, spot = 0.1 }
		local first
		for _, coatRoll in { 0, 0.3, 0.6, 0.95 } do
			base.coat = coatRoll
			local s = Rules.rollStray(base)
			local likes = s.likesOutfit .. "/" .. s.dislikesOutfit .. "/" .. s.likesFurniture
			first = first or likes
			expect.equal(likes, first)
		end
	end)

	t.test("likes: a new player's starter cats get rolled likes", function()
		local data = CatConfig.newSave()
		local rolls = { 0.99, 0.0, 0.5, 0.0, 0.99, 0.99, 0.5, 0.5, 0.0 }
		local n = 0
		Rules.randomizeStarterLikes(data, function()
			n += 1
			return rolls[n]
		end)
		expect.equal(n, 9)
		for i, cat in data.cats do
			local like, dislike, furniture = Rules.rollLikes(rolls[i * 3 - 2], rolls[i * 3 - 1], rolls[i * 3])
			expect.equal(cat.likesOutfit, like)
			expect.equal(cat.dislikesOutfit, dislike)
			expect.equal(cat.likesFurniture, furniture)
		end
		-- Names, coats and everything else stay as they were.
		expect.equal(data.cats[3].name, "Biscuit")
		expect.equal(data.cats[3].coat, "Gray")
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

	-- Mini games (4b). Values come from docs/superpowers/plans/2026-12-23-minigames-4b.md, Task 1.
	local function session()
		return { game = nil, nextGameAt = 0 }
	end

	t.test("mini games: good 2, okay 1, miss 0", function()
		local h, fav = Rules.miniGameHearts("Toss", "good", "Shy")
		expect.equal(h, 2)
		expect.equal(fav, false)
		expect.equal((Rules.miniGameHearts("Toss", "okay", "Shy")), 1)
		expect.equal((Rules.miniGameHearts("Toss", "miss", "Shy")), 0)
	end)

	t.test("mini games: favourite adds half a heart, not on a miss", function()
		local h, fav = Rules.miniGameHearts("Blink", "good", "Shy")
		expect.equal(h, 2.5)
		expect.equal(fav, true)
		h, fav = Rules.miniGameHearts("Blink", "okay", "Shy")
		expect.equal(h, 1.5)
		expect.equal(fav, true)
		h, fav = Rules.miniGameHearts("Blink", "miss", "Shy")
		expect.equal(h, 0)
		expect.equal(fav, false)
	end)

	t.test("mini games: curious likes every game", function()
		for _, id in RescueConfig.GAME_ORDER do
			local h, fav = Rules.miniGameHearts(id, "good", "Curious")
			expect.equal(h, 2.5)
			expect.equal(fav, true)
		end
	end)

	t.test("mini games: start refused without a stray, when full, unknown game, far, or during the wait", function()
		local function refused(s, st, id, now, distance, reason)
			local ok, why = Rules.tryStartGame(s, st, id, now, distance, "T")
			expect.equal(ok, false)
			expect.equal(why, reason)
			expect.equal(s.game, nil)
		end
		refused(session(), nil, "Blink", 0, 5, "No stray")
		refused(session(), stray(5), "Blink", 0, 5, "Already full")
		refused(session(), stray(1), "Dance", 0, 5, "Unknown game")
		refused(session(), stray(1), "Blink", 0, 12.5, "Too far away")
		local waiting = session()
		waiting.nextGameAt = 20
		refused(waiting, stray(1), "Blink", 19, 5, "Too soon")
	end)

	t.test("mini games: start gives the token and replaces an open one", function()
		local s, st = session(), stray(1)
		expect.truthy(Rules.tryStartGame(s, st, "Toss", 100, 5, "A"))
		expect.truthy(Rules.tryStartGame(s, st, "Toss", 100, 5, "B"))
		expect.equal(s.game.token, "B")
		local gained, why = Rules.tryFinishGame(s, st, "A", "good", 105, 5)
		expect.equal(gained, nil)
		expect.equal(why, "Wrong game")
	end)

	t.test("mini games: a result is accepted once and starts the wait", function()
		local s, st = session(), stray(1)
		expect.truthy(Rules.tryStartGame(s, st, "Toss", 100, 5, "T"))
		local gained = Rules.tryFinishGame(s, st, "T", "good", 102, 5)
		expect.equal(gained, 2)
		expect.equal(st.hearts, 3)
		expect.equal(s.nextGameAt, 100 + 2 + RescueConfig.GAME_WAIT)
		local again, why = Rules.tryFinishGame(s, st, "T", "good", 103, 5)
		expect.equal(again, nil)
		expect.equal(why, "No game")
		expect.equal(st.hearts, 3)
	end)

	t.test("mini games: early, far, wrong token, or unknown result changes nothing", function()
		local s, st = session(), stray(1)
		expect.truthy(Rules.tryStartGame(s, st, "Scratch", 100, 5, "T"))
		local function refused(token, result, now, distance, reason)
			local gained, why = Rules.tryFinishGame(s, st, token, result, now, distance)
			expect.equal(gained, nil)
			expect.equal(why, reason)
			expect.equal(st.hearts, 1)
			expect.equal(s.game.token, "T")
			expect.equal(s.nextGameAt, 0)
		end
		refused("T", "good", 100 + RescueConfig.MiniGames.Scratch.minSeconds - 0.5, 5, "Too quick")
		refused("T", "good", 105, 13, "Too far away")
		refused("X", "good", 105, 5, "Wrong game")
		refused("T", "great", 105, 5, "Unknown result")
	end)

	t.test("mini games: hearts cap at the max", function()
		local s, st = session(), stray(4.5)
		expect.truthy(Rules.tryStartGame(s, st, "Blink", 100, 5, "T"))
		local gained = Rules.tryFinishGame(s, st, "T", "good", 106, 5)
		expect.equal(gained, 0.5)
		expect.equal(st.hearts, 5)
	end)
end
