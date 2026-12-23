-- ModuleScript: ServerStorage > UnitTest > Cases > MiniGameRules_Test
-- Tests for ReplicatedStorage.MiniGameRules: how each mini game is graded.
-- Values come from docs/superpowers/plans/2026-12-23-minigames-4b.md, Task 1.
return function(t)
	local Rules = require(game:GetService("ReplicatedStorage").MiniGameRules)
	local expect = t.expect

	t.test("blink: within 1 s good, 2 s okay, later miss", function()
		expect.equal(Rules.gradeBlink(0), "good")
		expect.equal(Rules.gradeBlink(1), "good")
		expect.equal(Rules.gradeBlink(1.01), "okay")
		expect.equal(Rules.gradeBlink(2), "okay")
		expect.equal(Rules.gradeBlink(2.01), "miss")
	end)

	t.test("blink: three rounds, and an honest fast game is never refused as too quick", function()
		local RescueConfig = require(game:GetService("ReplicatedStorage").RescueConfig)
		local blink = RescueConfig.MiniGames.Blink
		expect.equal(blink.rounds, 3)
		-- The quickest honest game: each round's blink comes at the earliest moment.
		expect.truthy(blink.minSeconds <= blink.rounds * blink.blinkAfter[1])
		expect.truthy(blink.minSeconds >= 4)
	end)

	t.test("feather: three catches, the feather leaves the circle, and an honest fast game is never refused", function()
		local RescueConfig = require(game:GetService("ReplicatedStorage").RescueConfig)
		local feather = RescueConfig.MiniGames.Feather
		expect.equal(feather.hitsNeeded, 3)
		-- After each catch the feather is away for awaySeconds before it can be caught again.
		expect.truthy(feather.minSeconds <= (feather.hitsNeeded - 1) * feather.awaySeconds)
		-- It drifts out past the circle on each side, so there is a right moment to pounce.
		expect.truthy(feather.circleRadius < feather.sweep)
	end)

	t.test("toss: three tosses, zones fit the bar, and an honest fast game is never refused", function()
		local RescueConfig = require(game:GetService("ReplicatedStorage").RescueConfig)
		local toss = RescueConfig.MiniGames.Toss
		expect.equal(toss.rounds, 3)
		-- Each toss flies and is eaten for tossSeconds before the next one.
		expect.truthy(toss.minSeconds <= (toss.rounds - 1) * toss.tossSeconds)
		expect.truthy(toss.green < toss.yellow and toss.yellow < 0.5)
		expect.equal(toss.length, nil) -- untimed: each toss waits for the tap
	end)

	t.test("scratch: three spots, a fair glow, and an honest fast game is never refused", function()
		local RescueConfig = require(game:GetService("ReplicatedStorage").RescueConfig)
		local scratch = RescueConfig.MiniGames.Scratch
		expect.equal(scratch.spots, 3)
		expect.truthy(scratch.glow >= 1) -- generous: a spot stays lit long enough to reach
		-- Fastest real game: each spot lights after `gap`, is tapped at once,
		-- and the cat purrs for purrSeconds before the next (the last ends it).
		expect.truthy(scratch.minSeconds <= scratch.spots * scratch.gap + (scratch.spots - 1) * scratch.purrSeconds)
		expect.equal(scratch.length, nil) -- untimed: the spots run once, then it ends
	end)

	t.test("hits: all good, some okay, none miss", function()
		expect.equal(Rules.gradeHits(3, 3), "good")
		expect.equal(Rules.gradeHits(2, 3), "okay")
		expect.equal(Rules.gradeHits(1, 3), "okay")
		expect.equal(Rules.gradeHits(0, 3), "miss")
		expect.equal(Rules.gradeHits(5, 3), "good")
	end)

	t.test("toss: green good, yellow okay, outside miss", function()
		for _, p in { 0.5, 0.35, 0.65 } do
			expect.equal(Rules.gradeToss(p), "good")
		end
		for _, p in { 0.34, 0.2, 0.8 } do
			expect.equal(Rules.gradeToss(p), "okay")
		end
		for _, p in { 0.19, 0, 1 } do
			expect.equal(Rules.gradeToss(p), "miss")
		end
	end)
end
