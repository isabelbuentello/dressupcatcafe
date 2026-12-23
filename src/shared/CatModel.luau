-- ModuleScript: ReplicatedStorage > CatModel
-- Builds the placeholder block cat for one coat: the cafe's cats (server) and
-- each player's stray (client) both use it, so a rescued cat looks the same
-- before and after it joins. Patterns and the Legendary sparkle come from
-- CatConfig.CoatPatterns and CatConfig.Sparkle.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CatConfig = require(ReplicatedStorage:WaitForChild("CatConfig"))

local CatModel = {}

local BLACK = Color3.fromRGB(30, 30, 35)

local function makePart(name, size, cframe, color, parent)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.Parent = parent
	return part
end

-- The cat faces -Z. Body is the anchored PrimaryPart; every other part is
-- welded to it, so moving Body moves the whole cat.
function CatModel.build(coat: string, position: Vector3): Model
	local color = CatConfig.Coats[coat] or Color3.new(1, 1, 1)
	local pattern = CatConfig.CoatPatterns[coat]
	local style = pattern and pattern.style
	local accent = pattern and pattern.accent or color

	local model = Instance.new("Model")
	model.Name = coat

	local body = makePart("Body", Vector3.new(1.4, 1.2, 2.4), CFrame.new(position), color, model)
	model.PrimaryPart = body

	local function attach(name, size, offset, partColor)
		local part = makePart(name, size, body.CFrame * offset, partColor, model)
		part.Massless = true
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = body
		weld.Part1 = part
		weld.Parent = part
		part.Anchored = false -- follows the anchored body through the weld
		return part
	end

	local points = if style == "Points" then accent else color
	attach("Head", Vector3.new(1.3, 1.2, 1.1), CFrame.new(0, 0.7, -1.4), color)
	attach("LeftEar", Vector3.new(0.35, 0.5, 0.3), CFrame.new(-0.4, 1.5, -1.4), points)
	attach("RightEar", Vector3.new(0.35, 0.5, 0.3), CFrame.new(0.4, 1.5, -1.4), points)
	attach("LeftEye", Vector3.new(0.18, 0.25, 0.1), CFrame.new(-0.3, 0.8, -1.96), BLACK)
	attach("RightEye", Vector3.new(0.18, 0.25, 0.1), CFrame.new(0.3, 0.8, -1.96), BLACK)
	attach("Tail", Vector3.new(0.3, 0.3, 1.4), CFrame.new(0, 0.5, 1.6) * CFrame.Angles(math.rad(35), 0, 0), points)

	-- Pattern parts sit a hair outside the coat so they never flicker into it.
	if style == "Stripes" then
		for i, z in { -0.7, 0, 0.7 } do
			attach("Stripe" .. i, Vector3.new(1.44, 0.9, 0.22), CFrame.new(0, 0.17, z), accent)
		end
	elseif style == "Chest" then
		attach("Bib", Vector3.new(1.0, 0.6, 0.06), CFrame.new(0, -0.28, -1.23), accent)
		attach("Muzzle", Vector3.new(0.7, 0.4, 0.06), CFrame.new(0, 0.38, -1.97), accent)
	elseif style == "Points" then
		attach("Mask", Vector3.new(0.9, 0.55, 0.06), CFrame.new(0, 0.55, -1.97), accent)
	elseif style == "Patches" then
		attach("Patch1", Vector3.new(0.8, 0.08, 0.8), CFrame.new(0.25, 0.62, 0.45), accent)
		attach("Patch2", Vector3.new(0.6, 0.08, 0.6), CFrame.new(-0.3, 0.62, -0.5), accent)
		attach("Patch3", Vector3.new(0.06, 0.5, 0.7), CFrame.new(0.72, 0.1, 0.1), accent)
	end

	if CatConfig.Sparkle[coat] then
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Name = "Sparkle"
		sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparkle.Color = ColorSequence.new(Color3.fromRGB(255, 248, 220), Color3.fromRGB(255, 214, 140))
		sparkle.LightEmission = 1
		sparkle.Rate = 3
		sparkle.Lifetime = NumberRange.new(1, 1.6)
		sparkle.Speed = NumberRange.new(0.3, 0.8)
		sparkle.SpreadAngle = Vector2.new(180, 180)
		sparkle.Size = NumberSequence.new(0.3, 0)
		sparkle.Parent = body
	end

	return model
end

return CatModel
