--!strict
-- ModuleScript: ReplicatedStorage > CatNames
-- The names a player can give a rescued cat. Players pick from this list and
-- can search it; nothing typed is ever shown to anyone, so no text filtering
-- is needed. Add names freely: 2 to 12 letters, no duplicates, no real people.

local CatNames = {}

CatNames.List = {
	"Acorn", "Ally", "Almond", "Amber", "Angel", "Apple", "Apricot", "Ash", "Aster", "Autumn",
	"Bagel", "Bambi", "Basil", "Bean", "Bear", "Bella", "Berry", "Biscotti", "Blossom", "Blue",
	"Bonbon", "Boots", "Bramble", "Brownie", "Bubbles", "Buddy", "Butter", "Button", "Buttons", "Cake",
	"Callie", "Caramel", "Cashew", "Cinder", "Clover", "Cocoa", "Coco", "Comet", "Cookie", "Copper",
	"Cosmo", "Cotton", "Crumpet", "Cupcake", "Daisy", "Dash", "Dewdrop", "Dot", "Dumpling", "Dusty",
	"Echo", "Ember", "Fern", "Fig", "Finn", "Fizz", "Flake", "Flora", "Fluff", "Fudge",
	"Gingerbread", "Ginger", "Gizmo", "Goose", "Gravy", "Hazel", "Hazelnut", "Honey", "Hops", "Ivy",
	"Jasper", "Jellybean", "Jinx", "Juniper", "Kiki", "Kiwi", "Koko", "Latte", "Lemon", "Lily",
	"Lima", "Loki", "Lotus", "Lulu", "Luna", "Lychee", "Mango", "Maple", "Marble", "Marshmallow",
	"Matcha", "Meadow", "Melon", "Midnight", "Milo", "Minnie", "Mint", "Miso", "Misty", "Mittens",
	"Mocha", "Moss", "Muffin", "Nacho", "Noodle", "Nova", "Nugget", "Nutmeg", "Oats", "Olive",
	"Onyx", "Opal", "Ollie", "Otis", "Pumpernickel", "Pancake", "Panda", "Paprika", "Peach", "Peanut",
	"Pearl", "Pebble", "Pecan", "Penny", "Pepper", "Petal", "Pickle", "Pie", "Pip", "Pippin",
	"Pistachio", "Pixel", "Plum", "Poppy", "Potato", "Praline", "Pretzel", "Pudding", "Puddle", "Quill",
	"Raisin", "Ramen", "Raven", "Ripple", "Robin", "Rosie", "Ruby", "Rusty", "Saffron", "Sage",
	"Salem", "Scone", "Scout", "Sesame", "Shadow", "Shortcake", "Smokey", "Sniffles", "Snowball", "Socks",
	"Sorbet", "Sparrow", "Speckles", "Sprinkles", "Sprout", "Star", "Strudel", "Sugar", "Sunny", "Sushi",
	"Sweetpea", "Taffy", "Tango", "Tapioca", "Taro", "Tater", "Teacup", "Thistle", "Thyme", "Tiger",
	"Tinker", "Toast", "Toffee", "Tofu", "Truffle", "Tulip", "Tuna", "Twinkle", "Velvet", "Waffle",
	"Walnut", "Whiskers", "Willow", "Wren", "Yuzu", "Ziggy", "Zinnia", "Zuzu", "Snowpea", "Biscuitina",
}

local valid: { [string]: boolean } = {}
for _, name in CatNames.List do
	valid[name] = true
end

-- True only for a name on the list, spelled exactly.
function CatNames.isValid(name: any): boolean
	return type(name) == "string" and valid[name] == true
end

-- Names matching the query, ignoring case: names that start with it first,
-- then names that contain it, each group in alphabetical order. A blank query
-- matches nothing.
function CatNames.search(query: string, limit: number): { string }
	local needle = string.lower((string.gsub(query, "^%s+", ""):gsub("%s+$", "")))
	if needle == "" then
		return {}
	end
	local starts, middle = {}, {}
	for _, name in CatNames.List do
		local lower = string.lower(name)
		local at = string.find(lower, needle, 1, true)
		if at == 1 then
			table.insert(starts, name)
		elseif at then
			table.insert(middle, name)
		end
	end
	table.sort(starts)
	table.sort(middle)
	local results = {}
	for _, group in { starts, middle } do
		for _, name in group do
			if #results >= limit then
				return results
			end
			table.insert(results, name)
		end
	end
	return results
end

-- `count` different names, chosen with `roll` (a function returning [0, 1)).
function CatNames.suggest(count: number, roll: () -> number): { string }
	local pool = table.clone(CatNames.List)
	local picks = {}
	for _ = 1, math.min(count, #pool) do
		local index = 1 + math.floor(roll() * #pool)
		table.insert(picks, table.remove(pool, index) :: string)
	end
	return picks
end

return CatNames
