-- LocalScript: StarterPlayer > StarterPlayerScripts > CustomerClient
-- Draws cafe customers and the "$ +N" pop over the register. Visual only:
-- the server plans each visit and decides every coin. This script acts the
-- visit out on this device, timed to the server's clock, so nothing it moves
-- is sent over the network.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local CatConfig = require(ReplicatedStorage:WaitForChild("CatConfig"))
local MenuConfig = require(ReplicatedStorage:WaitForChild("MenuConfig"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local customerVisit = remotes:WaitForChild("CustomerVisit")
local customerSale = remotes:WaitForChild("CustomerSale")

local Layout = CatConfig.Layout
local FLOOR_TOP = 1
local BODY_HEIGHT = 2
local STAND_Y = FLOOR_TOP + BODY_HEIGHT / 2 -- body centre when standing
local SIT_Y = FLOOR_TOP + 1.6 + 0.7 -- body centre when sitting on a stool
local TO_TABLE_SECONDS = 3 -- the server allows this long to reach a table

-- Shirt colours for the five looks the server picks between.
local LOOKS = {
	Color3.fromRGB(122, 170, 214),
	Color3.fromRGB(240, 190, 120),
	Color3.fromRGB(170, 210, 150),
	Color3.fromRGB(205, 160, 220),
	Color3.fromRGB(235, 140, 140),
}
local SKIN = Color3.fromRGB(240, 205, 175)

local folder = Instance.new("Folder")
folder.Name = "LocalCustomers"
folder.Parent = workspace

local function serverNow()
	return workspace:GetServerTimeNow()
end

-- Skip cafes this player cannot see, which keeps phones light.
local function isNear(slot)
	local camera = workspace.CurrentCamera
	if not camera then
		return false
	end
	local origin = CatConfig.cafeOrigin(slot).Position
	return (camera.CFrame.Position - origin).Magnitude <= MenuConfig.DRAW_DISTANCE
end

local function quietPart(name, size, color, parent)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false -- never blocks a click on a cat
	part.CastShadow = false
	part.Parent = parent
	return part
end

-- A placeholder figure: a shirt-coloured body with a head welded on top.
local function buildFigure(look, at)
	local model = Instance.new("Model")
	model.Name = "Customer"
	local body = quietPart("Body", Vector3.new(1.4, BODY_HEIGHT, 0.9), LOOKS[look] or LOOKS[1], model)
	body.Anchored = true
	body.CFrame = at
	local head = quietPart("Head", Vector3.new(1.1, 1.1, 1.1), SKIN, model)
	head.CFrame = body.CFrame * CFrame.new(0, BODY_HEIGHT / 2 + 0.55, 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = body
	weld.Part1 = head
	weld.Parent = head
	model.PrimaryPart = body
	model.Parent = folder
	return model
end

-- Walks the figure through points (world positions at body height), spending
-- `seconds` in total, split by distance. Returns false if the figure is gone.
local function walk(model, points, seconds)
	local body = model.PrimaryPart
	local total = 0
	local from = body.Position
	for _, point in points do
		total += (point - from).Magnitude
		from = point
	end
	if total < 0.01 or seconds <= 0 then
		if #points > 0 then
			body.CFrame = CFrame.new(points[#points]) * body.CFrame.Rotation
		end
		return model.Parent ~= nil
	end

	for _, point in points do
		if not model.Parent then
			return false
		end
		local start = body.Position
		local distance = (point - start).Magnitude
		if distance > 0.01 then
			local facing = CFrame.lookAt(start, Vector3.new(point.X, start.Y, point.Z))
			body.CFrame = facing
			local duration = seconds * distance / total
			TweenService:Create(body, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
				CFrame = facing.Rotation + point,
			}):Play()
			task.wait(duration)
		end
	end
	return model.Parent ~= nil
end

local function spot(origin, offset, y)
	return (origin * CFrame.new(offset.X, y, offset.Z)).Position
end

local function face(model, target)
	local body = model.PrimaryPart
	local at = body.Position
	body.CFrame = CFrame.lookAt(at, Vector3.new(target.X, at.Y, target.Z))
end

local function actOut(visit)
	local origin = CatConfig.cafeOrigin(visit.slot)
	local outside = spot(origin, Layout.OUTSIDE, STAND_Y)
	local entrance = spot(origin, Layout.ENTRANCE, STAND_Y)
	local counterFront = spot(origin, Layout.COUNTER_FRONT, STAND_Y)
	local register = spot(origin, Layout.REGISTER, STAND_Y)

	-- A visit that arrives late (slow device, late join) starts at the counter;
	-- one that is already past the register pause is skipped.
	local untilRegister = visit.registerAt - serverNow()
	if untilRegister < -MenuConfig.REGISTER_PAUSE then
		return
	end

	local model
	if untilRegister < 0.5 then
		model = buildFigure(visit.color, CFrame.new(counterFront))
	else
		model = buildFigure(visit.color, CFrame.new(outside))
		if not walk(model, { entrance, counterFront }, untilRegister) then
			return
		end
	end
	face(model, register)

	-- Buy, then wait out the rest of the pause at the counter.
	task.wait(math.max(visit.registerAt + MenuConfig.REGISTER_PAUSE - serverNow(), 0))
	if not model.Parent then
		return
	end

	local tableSpot = Layout.TABLES[visit.tableIndex]
	if tableSpot then
		local seat = tableSpot + Layout.SEAT_OFFSET
		if not walk(model, { spot(origin, seat, STAND_Y) }, TO_TABLE_SECONDS) then
			return
		end
		local body = model.PrimaryPart
		body.CFrame = CFrame.new(spot(origin, seat, SIT_Y))
		face(model, spot(origin, tableSpot, SIT_Y))
		task.wait(visit.sitSeconds)
		if not model.Parent then
			return
		end
		body.CFrame = CFrame.new(spot(origin, seat, STAND_Y))
	end

	walk(model, { entrance, outside }, MenuConfig.WALK_OUT_SECONDS)
	model:Destroy()
end

-- "$ +N" rising from the register and fading out.
local function pop(slot, amount)
	local origin = CatConfig.cafeOrigin(slot)
	local anchor = quietPart("SalePop", Vector3.new(0.2, 0.2, 0.2), Color3.new(1, 1, 1), folder)
	anchor.Anchored = true
	anchor.Transparency = 1
	anchor.CFrame = origin * CFrame.new(Layout.REGISTER.X, FLOOR_TOP + 6, Layout.REGISTER.Z)

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(140, 50)
	gui.AlwaysOnTop = true
	gui.MaxDistance = MenuConfig.DRAW_DISTANCE
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(110, 190, 110)
	label.TextStrokeTransparency = 0.3
	label.Text = "$ +" .. amount
	label.Parent = gui
	gui.Parent = anchor

	local info = TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(anchor, info, { CFrame = anchor.CFrame * CFrame.new(0, 2.5, 0) }):Play()
	TweenService:Create(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(anchor, 1.3)
end

customerVisit.OnClientEvent:Connect(function(visit)
	if type(visit) ~= "table" or not isNear(visit.slot) then
		return
	end
	task.spawn(actOut, visit)
end)

customerSale.OnClientEvent:Connect(function(slot, _visitId, amount)
	if type(amount) == "number" and amount >= 1 and isNear(slot) then
		pop(slot, amount)
	end
end)
