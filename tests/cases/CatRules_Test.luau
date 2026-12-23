-- ModuleScript: ServerStorage > UnitTest > Cases > CatRules_Test
-- Tests for ServerScriptService.CatRules: rolling a cat's likes, for strays
-- and for a new player's starter cats.
return function(t)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local CatRules = require(game:GetService("ServerScriptService").CatRules)
	local CatConfig = require(ReplicatedStorage.CatConfig)
	local FurnitureConfig = require(ReplicatedStorage.FurnitureConfig)
	local expect = t.expect

	t.test("likes: any outfit can be liked, and the dislike is never the like", function()
		local seen = {}
		for i = 0, 19 do
			for j = 0, 9 do
				local like, dislike, furniture = CatRules.rollLikes(i / 20, j / 10, 0.5)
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

	t.test("likes: a new player's starter cats get rolled likes", function()
		local data = CatConfig.newSave()
		local rolls = { 0.99, 0.0, 0.5, 0.0, 0.99, 0.99, 0.5, 0.5, 0.0 }
		local n = 0
		CatRules.randomizeStarterLikes(data, function()
			n += 1
			return rolls[n]
		end)
		expect.equal(n, 9)
		for i, cat in data.cats do
			local like, dislike, furniture = CatRules.rollLikes(rolls[i * 3 - 2], rolls[i * 3 - 1], rolls[i * 3])
			expect.equal(cat.likesOutfit, like)
			expect.equal(cat.dislikesOutfit, dislike)
			expect.equal(cat.likesFurniture, furniture)
		end
		-- Names, coats and everything else stay as they were.
		expect.equal(data.cats[3].name, "Biscuit")
		expect.equal(data.cats[3].coat, "Gray")
	end)
end
