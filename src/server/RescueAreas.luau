-- ModuleScript: ServerScriptService > RescueAreas
-- Builds the places where strays turn up: a parking lot, a dumpster alley,
-- and a mini forest, in a park in the middle of the ring of cafes. Built once
-- at startup and shared by every player; each player's stray is drawn only on
-- their own screen (RescueClient). Placeholder blocks, like the cafes.
-- Props keep at least 2.5 studs clear of every hiding spot in RescueConfig.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CatConfig = require(ReplicatedStorage:WaitForChild("CatConfig"))
local RescueConfig = require(ReplicatedStorage:WaitForChild("RescueConfig"))

local RescueAreas = {}

local GRASS = Color3.fromRGB(150, 200, 130)

local function part(name, size, cframe, color, parent, shape)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

-- One prop made of several parts (a car and its wheels) goes in its own
-- model, so a mini game's close-up can hide the whole prop at once.
local function group(name, folder)
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = folder
	return model
end

-- Everything below is placed from the area centre, at floor level (y = 1).
local function at(center, x, y, z)
	return CFrame.new(center + Vector3.new(x, RescueConfig.FLOOR_TOP + y, z))
end

local function car(folder, center, x, z, alongX, color)
	local turn = if alongX then CFrame.Angles(0, math.rad(90), 0) else CFrame.identity
	local base = at(center, x, 0, z) * turn
	folder = group("Car", folder)
	part("CarBody", Vector3.new(4, 1.6, 8), base * CFrame.new(0, 1.1, 0), color, folder)
	part("CarTop", Vector3.new(3.6, 1.2, 4), base * CFrame.new(0, 2.5, 0.4), Color3.fromRGB(190, 220, 235), folder)
	for _, wheel in { { -2, -2.6 }, { 2, -2.6 }, { -2, 2.6 }, { 2, 2.6 } } do
		part("Wheel", Vector3.new(0.6, 1.2, 1.2), base * CFrame.new(wheel[1], 0.6, wheel[2]), Color3.fromRGB(40, 40, 44), folder)
	end
end

local function tree(folder, center, x, z)
	folder = group("Tree", folder)
	part("Trunk", Vector3.new(1.2, 6, 1.2), at(center, x, 3, z), Color3.fromRGB(120, 84, 56), folder)
	local leaves = part("Leaves", Vector3.new(6, 6, 6), at(center, x, 7, z), Color3.fromRGB(96, 160, 96), folder, Enum.PartType.Ball)
	leaves.Material = Enum.Material.Grass
end

local BUILDERS = {
	ParkingLot = function(folder, center, floor)
		floor.Color = Color3.fromRGB(120, 122, 128)
		floor.Material = Enum.Material.Asphalt
		for _, x in { -12, -6, 0, 6, 12 } do
			part("Line", Vector3.new(0.3, 0.05, 6), at(center, x, 0.02, 14), Color3.fromRGB(240, 240, 235), folder)
		end
		car(folder, center, -2, -6, false, Color3.fromRGB(214, 120, 120))
		car(folder, center, 3, 9, true, Color3.fromRGB(120, 160, 214))
		local lamp = group("StreetLamp", folder)
		part("LampPost", Vector3.new(0.5, 9, 0.5), at(center, -15, 4.5, -15), Color3.fromRGB(70, 70, 76), lamp)
		part("Lamp", Vector3.new(1.6, 0.6, 1.6), at(center, -15, 9.2, -15), Color3.fromRGB(255, 240, 190), lamp)
	end,

	Dumpster = function(folder, center, floor)
		floor.Color = Color3.fromRGB(170, 166, 158)
		floor.Material = Enum.Material.Concrete
		local brick = part("BrickWall", Vector3.new(34, 8, 1), at(center, 0, 4, -16.5), Color3.fromRGB(170, 90, 72), folder)
		brick.Material = Enum.Material.Brick
		local dumpster = group("Dumpster", folder)
		part("Dumpster", Vector3.new(6, 4, 3.5), at(center, 0, 2, -10), Color3.fromRGB(70, 130, 90), dumpster)
		part("DumpsterLid", Vector3.new(6.2, 0.3, 3.7), at(center, 0, 4.15, -10), Color3.fromRGB(50, 100, 70), dumpster)
		local crates = group("Crates", folder)
		part("Crate", Vector3.new(2, 2, 2), at(center, -14, 1, 0), Color3.fromRGB(196, 156, 100), crates)
		part("Crate", Vector3.new(2, 2, 2), at(center, -13.5, 3, 0.2), Color3.fromRGB(186, 146, 92), crates)
		part("Crate", Vector3.new(2, 2, 2), at(center, -13, 1, 2.5), Color3.fromRGB(196, 156, 100), crates)
		local bin = part("Bin", Vector3.new(2.4, 1.8, 1.8), at(center, 14, 1.2, 2) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(110, 116, 128), folder, Enum.PartType.Cylinder)
		bin.Material = Enum.Material.Metal
	end,

	Forest = function(folder, center, floor)
		floor.Color = Color3.fromRGB(126, 180, 112)
		floor.Material = Enum.Material.Grass
		for _, spot in { { 0, -12 }, { 14, -12 }, { -14, -4 }, { 2, 3 }, { 14, 9 } } do
			tree(folder, center, spot[1], spot[2])
		end
		for _, spot in { { -5, -14 }, { 8, 5 }, { -15, 14 } } do
			local bush = part("Bush", Vector3.new(3, 2.4, 3), at(center, spot[1], 1, spot[2]), Color3.fromRGB(88, 150, 88), folder, Enum.PartType.Ball)
			bush.Material = Enum.Material.Grass
		end
		part("Log", Vector3.new(5, 1.2, 1.2), at(center, -6, 0.6, 12), Color3.fromRGB(128, 92, 62), folder, Enum.PartType.Cylinder)
	end,
}

-- The sign stands just outside the area on the side facing away from the
-- middle, where the cafes are, and reads towards them.
local function sign(folder, center, size, text)
	local away = center - CatConfig.MAP_CENTER
	away = Vector3.new(away.X, 0, away.Z).Unit
	-- Step out along that direction until just past the square's edge.
	local reach = math.min(size.X / 2 / math.max(math.abs(away.X), 1e-3), size.Z / 2 / math.max(math.abs(away.Z), 1e-3))
	local spot = center + away * (reach + 1.5)
	folder = group("Sign", folder)
	local post = CFrame.lookAt(Vector3.new(spot.X, RescueConfig.FLOOR_TOP, spot.Z), Vector3.new(spot.X, RescueConfig.FLOOR_TOP, spot.Z) + away)
	part("SignPost", Vector3.new(0.4, 4, 0.4), post * CFrame.new(0, 2, 0), Color3.fromRGB(120, 84, 56), folder)
	local board = part("SignBoard", Vector3.new(9, 2, 0.3), post * CFrame.new(0, 4.6, 0), Color3.fromRGB(250, 238, 220), folder)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front -- faces outwards, towards the cafes
	gui.PixelsPerStud = 40
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.fromRGB(110, 70, 80)
	-- "the parking lot" becomes "The parking lot".
	label.Text = string.upper(string.sub(text, 1, 1)) .. string.sub(text, 2)
	label.Parent = gui
	gui.Parent = board
end

function RescueAreas.build()
	local root = Instance.new("Folder")
	root.Name = "RescueAreas"

	for _, id in RescueConfig.areaOrder() do
		local area = RescueConfig.Areas[id]
		local folder = Instance.new("Folder")
		folder.Name = id
		local floor = part("Floor", Vector3.new(area.size.X, 1, area.size.Z), CFrame.new(area.center + Vector3.new(0, RescueConfig.FLOOR_TOP - 0.5, 0)), GRASS, folder)
		BUILDERS[id](folder, area.center, floor)
		sign(folder, area.center, area.size, area.label)
		folder.Parent = root
	end

	root.Parent = workspace
	return root
end

return RescueAreas
