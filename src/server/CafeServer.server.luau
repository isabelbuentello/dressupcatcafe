-- Script: ServerScriptService > CafeServer
-- Gives each player a cafe and fills it with their cats.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local TweenService = game:GetService("TweenService")

-- Hold characters back until their cafe is built. This also switches off the
-- automatic respawn, so watchForDeath below handles respawning by hand.
Players.CharacterAutoLoads = false

local CatConfig = require(ReplicatedStorage:WaitForChild("CatConfig"))
local CatModel = require(ReplicatedStorage:WaitForChild("CatModel"))
local PlayerData = require(ServerScriptService:WaitForChild("PlayerData"))
local DressUp = require(ServerScriptService:WaitForChild("DressUp"))
local EconomyService = require(ServerScriptService:WaitForChild("EconomyService"))
local FurnitureService = require(ServerScriptService:WaitForChild("FurnitureService"))
local FurnitureRules = require(ServerScriptService:WaitForChild("FurnitureRules"))
local RescueAreas = require(ServerScriptService:WaitForChild("RescueAreas"))
local RescueService = require(ServerScriptService:WaitForChild("RescueService"))

local FLOOR_TOP = 1
local CAT_HEIGHT = FLOOR_TOP + 0.6 -- a cat body's centre when it stands on the floor
local PET_COOLDOWN = 1
local CLICK_DISTANCE = 16
local HOLD_TIMEOUT = 10 -- release a held cat if MouseHoverLeave never arrives

local slots = {} -- [slot number] = player
local cafes = {} -- [player] = { slot = number, folder = Folder }
local walks = {} -- [model] = the tween currently walking that cat
local lastPet = {} -- [player] = { [catId] = os.clock() of the last pet }

-- One folder of remotes for the dress-up menu.
local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
for _, name in {
	"OpenDressUp", "RequestWear", "RequestSetMode", "DressUpResult", "RequestPet", "PetResult",
	"BuyItem", "ShopResult", "EconomyUpdate", "CustomerVisit", "CustomerSale", "PlaceFurniture",
	"StrayUpdate", "StrayAction", "EndMiniGame",
} do
	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = remotes
end
local getDressState = Instance.new("RemoteFunction")
getDressState.Name = "GetDressState"
getDressState.Parent = remotes
local getEconomyState = Instance.new("RemoteFunction")
getEconomyState.Name = "GetEconomyState"
getEconomyState.Parent = remotes
local getStray = Instance.new("RemoteFunction")
getStray.Name = "GetStray"
getStray.Parent = remotes
local startMiniGame = Instance.new("RemoteFunction")
startMiniGame.Name = "StartMiniGame"
startMiniGame.Parent = remotes
remotes.Parent = ReplicatedStorage
EconomyService.init(remotes)

local function makePart(name, size, cframe, color, parent)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.Parent = parent
	return part
end

-- One round lawn under the ring of cafes and the rescue park in the middle,
-- so players can walk anywhere. Built once at startup and never removed. Its
-- top sits just under the cafe floors (y = 1) so the two surfaces do not
-- flicker where they overlap.
local GROUND_MARGIN = 40
local GROUND_TOP = 0.95
do
	local radius = CatConfig.CAFE_RING_RADIUS + CatConfig.CAFE_SIZE + GROUND_MARGIN
	local ground = makePart(
		"Ground",
		Vector3.new(1, radius * 2, radius * 2), -- a cylinder's length runs along X
		CFrame.new(CatConfig.MAP_CENTER + Vector3.new(0, GROUND_TOP - 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(150, 200, 130), -- placeholder grass; colour theme is undecided
		nil
	)
	ground.Shape = Enum.PartType.Cylinder
	ground.Material = Enum.Material.Grass
	ground.Parent = workspace
end

-- The places where strays turn up, in the middle of the ring (step 4a).
RescueAreas.build()

-- The counter, register, and customer tables. Placeholder blocks, placed from
-- CatConfig.Layout so the client's customers walk to the same spots.
local function buildFurnishings(origin, folder)
	local layout = CatConfig.Layout
	local wood = Color3.fromRGB(150, 105, 70)
	local cream = Color3.fromRGB(245, 230, 210)

	local counterHeight = 3.5
	local counterAt = origin * CFrame.new(layout.REGISTER)
	makePart("Counter", Vector3.new(12, counterHeight, 2.5), counterAt * CFrame.new(0, FLOOR_TOP + counterHeight / 2, 0), wood, folder)

	local register = makePart("Register", Vector3.new(1.6, 1.1, 1.2), counterAt * CFrame.new(0, FLOOR_TOP + counterHeight + 0.55, 0), Color3.fromRGB(240, 170, 180), folder)
	register.CanCollide = false

	for i, spot in layout.TABLES do
		local at = origin * CFrame.new(spot)
		makePart("TableTop" .. i, Vector3.new(3, 0.3, 3), at * CFrame.new(0, FLOOR_TOP + 2.6, 0), cream, folder)
		makePart("TableLeg" .. i, Vector3.new(0.5, 2.45, 0.5), at * CFrame.new(0, FLOOR_TOP + 1.225, 0), wood, folder)
		for side = -1, 1, 2 do
			makePart("Stool" .. i .. (if side < 0 then "L" else "R"), Vector3.new(1.2, 1.6, 1.2), at * CFrame.new(side * 2.2, FLOOR_TOP + 0.8, 0), wood, folder)
		end
	end
end

local function buildCafe(player, slot)
	local size = CatConfig.CAFE_SIZE
	local half = size / 2
	local origin = CatConfig.cafeOrigin(slot)
	local wallColor = Color3.fromRGB(250, 235, 224)

	local folder = Instance.new("Folder")
	folder.Name = "Cafe_" .. player.UserId

	makePart("Floor", Vector3.new(size, 1, size), origin * CFrame.new(0, 0.5, 0), Color3.fromRGB(196, 150, 110), folder)
	makePart("BackWall", Vector3.new(size, 12, 1), origin * CFrame.new(0, 7, -half), wallColor, folder)
	makePart("LeftWall", Vector3.new(1, 12, size), origin * CFrame.new(-half, 7, 0), wallColor, folder)
	makePart("RightWall", Vector3.new(1, 12, size), origin * CFrame.new(half, 7, 0), wallColor, folder)

	local spawnPad = Instance.new("SpawnLocation")
	spawnPad.Name = "Spawn"
	spawnPad.Size = Vector3.new(6, 0.2, 6)
	spawnPad.CFrame = origin * CFrame.new(0, FLOOR_TOP + 0.1, half - 5)
	spawnPad.Anchored = true
	spawnPad.Neutral = true
	spawnPad.Duration = 0
	spawnPad.Color = Color3.fromRGB(240, 170, 180)
	spawnPad.Parent = folder

	buildFurnishings(origin, folder)

	folder.Parent = workspace
	return folder, origin, spawnPad
end

-- Placeholder cat made of parts. Swap in a real model later.
local function buildCat(cat, position)
	local model = CatModel.build(cat.coat, position)
	model.Name = cat.name
	local body = model.PrimaryPart

	local tag = Instance.new("BillboardGui")
	tag.Name = "NameTag"
	tag.Size = UDim2.fromOffset(120, 50)
	tag.StudsOffset = Vector3.new(0, 2.9, 0)
	tag.MaxDistance = 50
	local label = Instance.new("TextLabel")
	label.Name = "CatName"
	label.Size = UDim2.new(1, 0, 0, 28)
	label.BackgroundTransparency = 1
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.4
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.Text = cat.name
	label.Parent = tag
	-- Filled in by DressUp. Empty unless the cat is happy in Cat's Choice.
	local mood = Instance.new("TextLabel")
	mood.Name = "Mood"
	mood.Size = UDim2.new(1, 0, 0, 20)
	mood.Position = UDim2.new(0, 0, 0, 28)
	mood.BackgroundTransparency = 1
	mood.TextColor3 = Color3.fromRGB(255, 136, 170)
	mood.TextStrokeTransparency = 0.4
	mood.TextScaled = true
	mood.Font = Enum.Font.FredokaOne
	mood.Text = ""
	mood.Parent = tag
	tag.Parent = body

	return model
end

-- A cat holds still while its owner is aiming at it, and while it is being petted.
local function isHeld(model)
	return model:GetAttribute("Held") == true or model:GetAttribute("Petting") == true
end

-- Where a cat decides to go next, which is the part personality changes most.
local function pickTarget(body, origin, traits, owner)
	local range = CatConfig.CAFE_SIZE / 2 - 5

	-- Clingy cats often make for their owner instead of a random spot.
	if traits.followOwner and math.random() < traits.followOwner then
		local character = owner.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root then
			local toward = root.Position - body.Position
			local flat = Vector3.new(toward.X, 0, toward.Z)
			if flat.Magnitude > 3 then
				-- stop a little short so the cat does not stand inside the player
				local spot = origin:PointToObjectSpace(root.Position - flat.Unit * 3)
				return (origin * CFrame.new(
					math.clamp(spot.X, -range, range),
					CAT_HEIGHT,
					math.clamp(spot.Z, -range, range)
				)).Position
			end
		end
	end

	local x, z
	if traits.edgeBias then
		-- Shy cats hug the walls, so pick a point in the outer ring.
		local edge = range * (0.7 + math.random() * 0.3)
		if math.random() < 0.5 then
			x = if math.random() < 0.5 then -edge else edge
			z = math.random(-range, range)
		else
			x = math.random(-range, range)
			z = if math.random() < 0.5 then -edge else edge
		end
	else
		x = math.random(-range, range)
		z = math.random(-range, range)
	end

	-- Always floor height, even when the cat is up on a piece of furniture.
	local target = (origin * CFrame.new(x, CAT_HEIGHT, z)).Position

	-- Short-stepping cats dart about rather than crossing the whole room.
	if traits.maxStep then
		local from = Vector3.new(body.Position.X, target.Y, body.Position.Z)
		local step = target - from
		if step.Magnitude > traits.maxStep then
			target = from + step.Unit * traits.maxStep
		end
	end

	return target
end

-- Sometimes a cat heads for placed furniture instead: its favourite most often.
-- Returns where its body should rest, and which spot and piece that is.
local function furnitureTarget(owner, cat, traits)
	local data = PlayerData.get(owner)
	if not data then
		return nil
	end
	local visit = traits.furnitureVisit or CatConfig.FURNITURE_VISIT
	local spotId = FurnitureRules.chooseRest(cat.likesFurniture, data.furniture, visit, math.random(), math.random())
	local point = spotId and FurnitureService.restPoint(owner, spotId)
	if not point then
		return nil
	end
	return point, spotId, data.furniture[spotId]
end

-- Back down to floor height where it stands, for when its furniture goes away.
local function dropToFloor(body, origin)
	local floorY = (origin * CFrame.new(0, CAT_HEIGHT, 0)).Position.Y
	body.CFrame += Vector3.new(0, floorY - body.Position.Y, 0)
end

local function wander(model, origin, cat, owner)
	local body = model.PrimaryPart
	local traits = CatConfig.personalityTraits(cat.personality)
	-- The furniture this cat is on or heading to, if any.
	local restSpot, restItem
	local restScale = 1

	local function furnitureGone()
		return restSpot ~= nil and not FurnitureService.holds(owner, restSpot, restItem)
	end
	local function leaveFurniture()
		dropToFloor(body, origin)
		restSpot, restItem, restScale = nil, nil, 1
	end

	while model.Parent do
		-- Rest, twice as long on furniture, getting down if it is moved or removed.
		local rest = (traits.restMin + math.random() * (traits.restMax - traits.restMin)) * restScale
		local rested = 0
		while rested < rest and model.Parent do
			rested += task.wait(math.min(0.5, rest - rested))
			if furnitureGone() then
				leaveFurniture()
				break
			end
		end

		-- Sit still while the owner is aiming at this cat, so clicking it is
		-- not a moving-target problem.
		while model.Parent and isHeld(model) do
			task.wait(0.1)
		end

		local target, spotId, itemId = furnitureTarget(owner, cat, traits)
		if target then
			restSpot, restItem, restScale = spotId, itemId, CatConfig.FURNITURE_VISIT.restScale
		else
			restSpot, restItem, restScale = nil, nil, 1
			target = pickTarget(body, origin, traits, owner)
		end
		local distance = (target - body.Position).Magnitude

		if model.Parent and distance > 2 then
			-- Face along the floor, even when climbing up or down.
			local level = Vector3.new(target.X, body.Position.Y, target.Z)
			local facing = if (level - body.Position).Magnitude > 0.1
				then CFrame.lookAt(body.Position, level)
				else body.CFrame
			body.CFrame = facing
			local seconds = distance / traits.speed
			local walk = TweenService:Create(body, TweenInfo.new(seconds, Enum.EasingStyle.Linear), {
				CFrame = facing.Rotation + target,
			})
			walks[model] = walk
			walk:Play()

			-- Cut the walk short if the owner aims at the cat mid-stride, or if
			-- the furniture it is heading for goes away. Never stop in mid-air.
			local waited = 0
			while waited < seconds and model.Parent do
				waited += task.wait(0.05)
				if isHeld(model) or furnitureGone() then
					walk:Cancel() -- stops where it is; does not snap back
					leaveFurniture() -- even a walk down from furniture ends on the floor
					break
				end
			end
			walks[model] = nil
		end
	end
end

-- A few little hearts drifting up off the cat.
local function petHearts(model)
	local body = model.PrimaryPart
	for _ = 1, 3 do
		if not (model.Parent and body.Parent) then
			return
		end
		local heart = Instance.new("Part")
		heart.Name = "PetHeart"
		heart.Size = Vector3.new(0.22, 0.22, 0.22)
		heart.Color = Color3.fromRGB(255, 136, 170)
		heart.Material = Enum.Material.Neon
		heart.CanCollide = false
		heart.CanTouch = false
		heart.CanQuery = false -- must never swallow a click
		heart.Anchored = true
		heart.CFrame = body.CFrame * CFrame.new(math.random(-6, 6) / 10, 1.3, math.random(-6, 6) / 10)
		heart.Parent = model.Parent

		TweenService:Create(heart, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = heart.CFrame * CFrame.new(0, 2.2, 0),
			Transparency = 1,
			Size = Vector3.new(0.05, 0.05, 0.05),
		}):Play()
		Debris:AddItem(heart, 1)
		task.wait(0.09)
	end
end

-- Two happy little hops with a wiggle. Runs on the server so everyone sees it.
local function petAnimation(model)
	local body = model.PrimaryPart
	if not body then
		return
	end

	model:SetAttribute("Petting", true)
	-- Stop any walk first, or the two tweens fight over the same CFrame.
	local walk = walks[model]
	if walk then
		walk:Cancel()
		walks[model] = nil
	end

	local base = body.CFrame
	task.spawn(petHearts, model)

	for hop = 1, 2 do
		if not model.Parent then
			break
		end
		local tilt = CFrame.Angles(0, 0, math.rad(if hop % 2 == 1 then 9 else -9))
		TweenService:Create(body, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = base * CFrame.new(0, 0.85, 0) * tilt,
		}):Play()
		task.wait(0.16)
		TweenService:Create(body, TweenInfo.new(0.17, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = base,
		}):Play()
		task.wait(0.19)
	end

	if model.Parent then
		body.CFrame = base -- land exactly where it started
	end
	model:SetAttribute("Petting", false)
end

-- Petting is free and pays nothing. Checked on the server like every other request.
local function petCat(player, data, catId)
	local cat = DressUp.findCat(data, catId)
	if not cat then
		return nil
	end
	local model = DressUp.modelFor(player, catId)
	if not model then
		return nil
	end

	local byCat = lastPet[player]
	if not byCat then
		byCat = {}
		lastPet[player] = byCat
	end
	local now = os.clock()
	if byCat[catId] and now - byCat[catId] < PET_COOLDOWN then
		return nil
	end
	byCat[catId] = now

	task.spawn(petAnimation, model)
	return { catId = catId, catName = cat.name }
end

-- Clicking your own cat opens the dress-up menu for it.
local function addDressUpClick(model, owner, catId)
	local body = model.PrimaryPart
	model:SetAttribute("Held", false)

	-- An invisible box around the whole cat. Without it the click has to land
	-- on the body part itself, and a cape or hat simply swallows it.
	local hitbox = Instance.new("Part")
	hitbox.Name = "ClickBox"
	hitbox.Size = Vector3.new(2.6, 2.8, 4.4)
	hitbox.CFrame = body.CFrame * CFrame.new(0, 0.45, 0.1)
	hitbox.Transparency = 1
	hitbox.CanCollide = false
	hitbox.CanTouch = false
	hitbox.Massless = true
	hitbox.Anchored = true
	hitbox.Parent = model

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = body
	weld.Part1 = hitbox
	weld.Parent = hitbox
	hitbox.Anchored = false

	-- On the model, not the body, so every part of the cat opens the menu.
	local click = Instance.new("ClickDetector")
	click.MaxActivationDistance = CLICK_DISTANCE
	click.Parent = model

	local holdToken = 0
	click.MouseHoverEnter:Connect(function(player)
		if player ~= owner then
			return
		end
		model:SetAttribute("Held", true)
		holdToken += 1
		local token = holdToken
		task.delay(HOLD_TIMEOUT, function()
			-- Safety net, so a missed MouseHoverLeave cannot freeze a cat for good.
			if token == holdToken and model.Parent then
				model:SetAttribute("Held", false)
			end
		end)
	end)

	click.MouseHoverLeave:Connect(function(player)
		if player == owner then
			model:SetAttribute("Held", false)
		end
	end)

	click.MouseClick:Connect(function(player)
		if player ~= owner then
			return
		end
		local data = PlayerData.get(player)
		if not data then
			return
		end
		local state = DressUp.menuState(data, catId)
		if state then
			remotes.OpenDressUp:FireClient(player, state)
		end
	end)
end

-- CharacterAutoLoads is off, so dying no longer respawns anyone on its own.
local function watchForDeath(player, character)
	local humanoid = character:WaitForChild("Humanoid")
	humanoid.Died:Connect(function()
		task.wait(Players.RespawnTime)
		-- Only respawn players who are still here and still own a cafe.
		if player.Parent == Players and cafes[player] then
			player:LoadCharacter()
		end
	end)
end

-- Builds one saved cat in its owner's cafe and sets it walking. `index` is
-- its place in data.cats, which picks its starting spot.
local function spawnCat(player, data, cat, index)
	local cafe = cafes[player]
	local origin = CatConfig.cafeOrigin(cafe.slot)
	-- Rows of five, so later rescues also start inside the walls.
	local column = (index - 1) % 5
	local row = (index - 1) // 5
	local start = origin * CFrame.new((column - 2) * 6, FLOOR_TOP + 0.6, row * 4 - 10)
	local model = buildCat(cat, start.Position)
	model.Parent = cafe.folder
	DressUp.registerCat(player, cat.id, model)
	DressUp.applyOutfit(model, cat, data.dressMode) -- puts a saved outfit back on
	addDressUpClick(model, player, cat.id)
	task.spawn(wander, model, origin, cat, player)
	return model
end

-- A rescued cat joining a cafe that is already open. The cat is already in
-- data.cats; this builds it and greets it with hearts.
local function addCat(player, cat)
	local data = PlayerData.get(player)
	if not (data and cafes[player]) then
		return
	end
	local model = spawnCat(player, data, cat, #data.cats)
	task.spawn(petHearts, model)
end

local function onPlayerAdded(player)
	local data = PlayerData.load(player)
	if not data then
		return
	end

	local slot
	for i = 1, CatConfig.MAX_CAFES do
		if not slots[i] then
			slot = i
			break
		end
	end
	if not slot then
		player:Kick("Every cafe on this server is taken. Please rejoin.")
		return
	end
	slots[slot] = player

	-- Still the same frame as PlayerData.load: nothing above yields, so no save
	-- has overwritten lastSeen yet.
	EconomyService.onJoin(player, data, slot)
	RescueService.onJoin(player, data)

	local folder, origin, spawnPad = buildCafe(player, slot)
	cafes[player] = { slot = slot, folder = folder }
	FurnitureService.register(player, folder, origin, data.furniture)

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local coinsValue = Instance.new("IntValue")
	coinsValue.Name = "Coins"
	coinsValue.Value = data.coins
	coinsValue.Parent = leaderstats
	leaderstats.Parent = player

	for i, cat in data.cats do
		spawnCat(player, data, cat, i)
	end

	player.RespawnLocation = spawnPad
	player.CharacterAdded:Connect(function(character)
		watchForDeath(player, character)
	end)

	-- Nothing above this line can be skipped. The character only appears once
	-- the save is loaded and the cafe is standing.
	player:LoadCharacter()
end

local function onPlayerRemoving(player)
	local cafe = cafes[player]
	if cafe then
		cafe.folder:Destroy()
		slots[cafe.slot] = nil
		cafes[player] = nil
	end
	DressUp.forgetPlayer(player)
	FurnitureService.forget(player)
	RescueService.forget(player)
	lastPet[player] = nil
	local data = PlayerData.get(player)
	if data then
		EconomyService.onLeave(player, data) -- pays leftover coins into the final save
	end
	PlayerData.release(player)
end

remotes.RequestPet.OnServerEvent:Connect(function(player, catId)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local result = petCat(player, data, catId)
	if result then
		remotes.PetResult:FireClient(player, result)
	end
end)

-- Every request below is re-checked inside DressUp against the player's own
-- save. A client can ask for anything; it only gets what the server agrees to.
remotes.RequestWear.OnServerEvent:Connect(function(player, catId, itemName)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local result = DressUp.handleWear(player, data, catId, itemName)
	if result then
		remotes.DressUpResult:FireClient(player, result)
	end
end)

remotes.RequestSetMode.OnServerEvent:Connect(function(player, mode)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local result = DressUp.handleSetMode(player, data, mode)
	if result then
		remotes.DressUpResult:FireClient(player, result)
	end
end)

-- The menu asks for the saved mode once, when the player's UI starts up.
getDressState.OnServerInvoke = function(player)
	local deadline = os.clock() + 15
	local data = PlayerData.get(player)
	while not data and os.clock() < deadline do
		task.wait(0.1)
		data = PlayerData.get(player)
	end
	if not data then
		return nil
	end
	return { mode = data.dressMode }
end

RescueService.init(remotes, { addCat = addCat })

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
