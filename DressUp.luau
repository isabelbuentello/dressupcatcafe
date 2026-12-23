-- ModuleScript: ServerScriptService > DressUp
-- Builds the dress-up items and decides how each cat reacts.
-- The client may ask for anything it likes. Nothing in here trusts it:
-- every request is re-checked against the player's own saved data.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local CatConfig = require(ReplicatedStorage:WaitForChild("CatConfig"))

local DressUp = {}

local ITEM_TAG = "DressUpItem"
local REQUEST_COOLDOWN = 0.2 -- seconds between accepted requests, per player
local SHOW_BEFORE_THROW = 0.35 -- the cat wears the disliked item this long first
local GRUMPY_SECONDS = 3 -- how long a cat sulks after throwing something off

-- What the name tag shows for each mood. Content and "off" both show nothing.
local MOOD_TEXT = {
	Happy = "\u{2665}",
	Grumpy = "hmph!",
	Content = "",
}
local MOOD_COLOR = {
	Happy = Color3.fromRGB(255, 136, 170),
	Grumpy = Color3.fromRGB(150, 160, 180),
}

local models = {} -- [player] = { [catId] = Model }
local lastRequest = {} -- [player] = os.clock() of the last accepted request

-- Cats only ever appear in their owner's table, so a player can never reach
-- another player's cat even if they send someone else's id.
function DressUp.registerCat(player, catId, model)
	local byId = models[player]
	if not byId then
		byId = {}
		models[player] = byId
	end
	byId[catId] = model
end

function DressUp.forgetPlayer(player)
	models[player] = nil
	lastRequest[player] = nil
end

local function allowRequest(player)
	local now = os.clock()
	local previous = lastRequest[player]
	if previous and now - previous < REQUEST_COOLDOWN then
		return false
	end
	lastRequest[player] = now
	return true
end

-- Looks the cat up in the player's own save, so an unknown or borrowed id fails.
local function findCat(data, catId)
	if type(catId) ~= "number" then
		return nil
	end
	for _, cat in data.cats do
		if cat.id == catId then
			return cat
		end
	end
	return nil
end
DressUp.findCat = findCat

local function modelFor(player, catId)
	local byId = models[player]
	local model = byId and byId[catId]
	if model and model.Parent then
		return model
	end
	return nil
end
DressUp.modelFor = modelFor

-- mood is "Happy", "Content", "Grumpy", or "" when mood is switched off entirely.
local function setMood(model, mood)
	model:SetAttribute("Mood", mood)
	local body = model.PrimaryPart
	local tag = body and body:FindFirstChild("NameTag")
	local label = tag and tag:FindFirstChild("Mood")
	if label then
		label.Text = MOOD_TEXT[mood] or ""
		label.TextColor3 = MOOD_COLOR[mood] or MOOD_COLOR.Happy
	end
end

local function buildItem(model, itemName)
	local def = CatConfig.Items[itemName]
	local anchor = model:FindFirstChild(def.attachTo)
	if not anchor then
		return nil
	end

	local part = Instance.new("Part")
	part.Name = itemName
	part.Size = def.size
	part.Color = def.color
	part.Material = Enum.Material.SmoothPlastic
	part.CanCollide = false
	part.Massless = true
	part.CFrame = anchor.CFrame * def.offset
	part.Anchored = true
	part:AddTag(ITEM_TAG)
	part.Parent = model

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = anchor
	weld.Part1 = part
	weld.Parent = part
	part.Anchored = false -- rides the cat through the weld, like the ears do

	return part
end

local function removeItem(model, itemName)
	local part = model:FindFirstChild(itemName)
	if part and part:IsA("BasePart") and part:HasTag(ITEM_TAG) then
		part:Destroy()
	end
end

local function clearItems(model)
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and child:HasTag(ITEM_TAG) then
			child:Destroy()
		end
	end
end

-- Cat's Choice refusal: the item goes on, then the cat shrugs it off.
local function throwOff(model, itemName)
	local part = buildItem(model, itemName)
	if not part then
		return
	end
	task.delay(SHOW_BEFORE_THROW, function()
		if not part.Parent then
			return
		end
		for _, child in part:GetChildren() do
			if child:IsA("WeldConstraint") then
				child:Destroy()
			end
		end
		part.Anchored = true
		part:RemoveTag(ITEM_TAG) -- so a later refresh does not fight the tween
		local away = part.CFrame * CFrame.new(math.random(-3, 3), 3, 2)
		TweenService:Create(part, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = away * CFrame.Angles(math.rad(120), math.rad(90), 0),
			Transparency = 1,
		}):Play()
		Debris:AddItem(part, 0.6)
	end)
end

function DressUp.refreshMood(model, cat, mode)
	-- Kept current so a sulk that ends later knows which mode it is in.
	model:SetAttribute("DressMode", mode)

	-- Mood is a Cat's Choice idea only. Free Style turns it off.
	if mode ~= "CatsChoice" then
		setMood(model, "")
		return
	end
	setMood(model, if cat.outfit[cat.likesOutfit] then "Happy" else "Content")
end

-- A short sulk after a disliked item is thrown off, then back to normal.
local grumpyToken = {} -- [model] = number, so an older sulk cannot end a newer one
local function setGrumpy(model, cat)
	setMood(model, "Grumpy")
	local token = (grumpyToken[model] or 0) + 1
	grumpyToken[model] = token
	task.delay(GRUMPY_SECONDS, function()
		if grumpyToken[model] == token and model.Parent then
			DressUp.refreshMood(model, cat, model:GetAttribute("DressMode"))
		end
	end)
end

-- Rebuilds a cat's items from its saved outfit. Used when the cafe is built
-- and whenever the mode changes.
function DressUp.applyOutfit(model, cat, mode)
	-- A save made in Free Style can hold a disliked item. Cat's Choice never
	-- keeps one, so drop it from the save rather than silently hiding it.
	if mode == "CatsChoice" and cat.outfit[cat.dislikesOutfit] then
		cat.outfit[cat.dislikesOutfit] = nil
	end

	clearItems(model)
	for itemName, worn in cat.outfit do
		if worn and CatConfig.isValidItem(itemName) then
			buildItem(model, itemName)
		end
	end
	DressUp.refreshMood(model, cat, mode)
end

-- Only tells the client about preferences the player has already tried. An
-- undiscovered like or dislike never leaves the server.
local function hintsFor(cat)
	local hints = {}
	for itemName in cat.discovered do
		if itemName == cat.likesOutfit then
			hints[itemName] = "liked"
		elseif itemName == cat.dislikesOutfit then
			hints[itemName] = "disliked"
		end
	end
	return hints
end

-- Turns one item on or off. Returns a result table for the client, or nil
-- with a reason when the request is refused.
function DressUp.handleWear(player, data, catId, itemName)
	if not allowRequest(player) then
		return nil, "too fast"
	end
	if not CatConfig.isValidItem(itemName) then
		return nil, "unknown item"
	end

	local cat = findCat(data, catId)
	if not cat then
		return nil, "not this player's cat"
	end

	local model = modelFor(player, catId)
	if not model then
		return nil, "cat is not in the cafe"
	end

	local mode = data.dressMode

	if cat.outfit[itemName] then
		cat.outfit[itemName] = nil
		removeItem(model, itemName)
		DressUp.refreshMood(model, cat, mode)
		return {
			catId = catId, outfit = cat.outfit, mode = mode,
			reaction = "removed", item = itemName, hints = hintsFor(cat),
		}
	end

	-- Trying an item in Cat's Choice is how a player learns what a cat thinks
	-- of it. Free Style has no reaction, so nothing is learned there.
	if mode == "CatsChoice" then
		cat.discovered[itemName] = true
	end

	-- The one case the server overrules the player.
	if mode == "CatsChoice" and itemName == cat.dislikesOutfit then
		throwOff(model, itemName)
		setGrumpy(model, cat)
		return {
			catId = catId, outfit = cat.outfit, mode = mode,
			reaction = "threwOff", item = itemName, hints = hintsFor(cat),
		}
	end

	cat.outfit[itemName] = true
	buildItem(model, itemName)
	DressUp.refreshMood(model, cat, mode)

	local reaction = if mode == "CatsChoice" and itemName == cat.likesOutfit then "loved" else "worn"
	return {
		catId = catId, outfit = cat.outfit, mode = mode,
		reaction = reaction, item = itemName, hints = hintsFor(cat),
	}
end

-- Switches dress mode and brings every cat in the cafe back in line with it.
function DressUp.handleSetMode(player, data, mode)
	if not allowRequest(player) then
		return nil, "too fast"
	end
	if not CatConfig.isValidMode(mode) then
		return nil, "unknown mode"
	end

	data.dressMode = mode

	local outfits = {}
	for _, cat in data.cats do
		local model = modelFor(player, cat.id)
		if model then
			-- Going back to Cat's Choice makes cats drop what they dislike.
			local dropped = nil
			if mode == "CatsChoice" and cat.outfit[cat.dislikesOutfit] then
				dropped = cat.dislikesOutfit
			end
			DressUp.applyOutfit(model, cat, mode) -- clears the disliked item too
			if dropped then
				throwOff(model, dropped)
			end
		end
		outfits[cat.id] = cat.outfit
	end

	return { mode = mode, outfits = outfits }
end

-- What the menu needs when a cat is clicked. Likes and dislikes stay here on
-- the server, so the player has to work them out by trying things.
function DressUp.menuState(data, catId)
	local cat = findCat(data, catId)
	if not cat then
		return nil
	end
	return {
		catId = cat.id,
		catName = cat.name,
		outfit = cat.outfit,
		mode = data.dressMode,
		hints = hintsFor(cat),
	}
end

return DressUp
