-- ModuleScript: ServerScriptService > RescueService
-- Each player's stray (step 4a). The server decides when a stray appears, what
-- it is, how many hearts it has, and when it joins the cafe. It watches the
-- owner's character to tell sneaking from running, and talks only to the
-- owner: nobody else ever hears about another player's stray. The rules live
-- in RescueRules; the client draws the stray in RescueClient. Mini games
-- (step 4b) are played on the client; the server only takes their results.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local RescueConfig = require(ReplicatedStorage:WaitForChild("RescueConfig"))
local RescueRules = require(ServerScriptService:WaitForChild("RescueRules"))
local CatRules = require(ServerScriptService:WaitForChild("CatRules"))
local PlayerData = require(ServerScriptService:WaitForChild("PlayerData"))
local EconomyService = require(ServerScriptService:WaitForChild("EconomyService"))

local RescueService = {}

local SAMPLE_SECONDS = 0.25

local remotes
local hooks
local rng = Random.new()
local states = {} -- [player] = per-player stray state; the stray itself lives in the save

local function newState(data)
	return {
		data = data,
		lastPos = nil, -- the character's position at the last sample
		closeTime = 0, -- seconds spent close and calm, towards the next half heart
		safeUntil = 0, -- os.clock() before which running does not scare the stray
		calmUntil = 0, -- os.clock() before which running does not scare it (after a treat)
		lastTreatAt = -math.huge,
		hinted = false,
		game = nil, -- the mini game in play: { token, gameId, startedAt }
		nextGameAt = 0, -- os.clock() before which a new mini game is refused
	}
end

local function send(player, payload)
	remotes.StrayUpdate:FireClient(player, payload)
end

local function setTreats(player, data)
	player:SetAttribute("Treats", data.treats or 0)
end

local function isFull(data)
	return #data.cats >= data.catSlots
end

-- What the owner's client needs to draw the stray. The gender stays hidden
-- until the stray is won over.
local function strayInfo(state)
	local stray = state.data.stray
	if type(stray) ~= "table" then
		return nil
	end
	local max = RescueRules.maxHearts(stray.rarity)
	local ready = stray.hearts >= max
	return {
		area = stray.area,
		spot = stray.spot,
		rarity = stray.rarity,
		coat = stray.coat,
		hearts = stray.hearts,
		max = max,
		calm = math.max(0, state.calmUntil - os.clock()),
		ready = ready,
		gender = if ready then stray.gender else nil,
		personality = stray.personality, -- drives the stray's little acts; its hint gives it away anyway
		full = isFull(state.data),
	}
end

local function rolls()
	local r = {}
	for _, key in { "rarity", "gender", "coat", "personality", "likesOutfit", "dislikesOutfit", "likesFurniture", "area", "spot" } do
		r[key] = rng:NextNumber()
	end
	return r
end

local function spawnStray(player, state)
	local data = state.data
	data.stray = RescueRules.rollStray(rolls())
	local fresh = newState(data)
	for key, value in fresh do
		state[key] = value
	end
	PlayerData.saveNow(player)
	local info = strayInfo(state)
	info.kind = "appear"
	send(player, info)
end

-- Sends the hearts, and the "ready" moment when they fill up.
local function heartsChanged(player, state, delta)
	local stray = state.data.stray
	local max = RescueRules.maxHearts(stray.rarity)
	send(player, { kind = "hearts", hearts = stray.hearts, max = max, delta = delta })
	if stray.hearts >= max then
		send(player, {
			kind = "ready",
			gender = stray.gender,
			personality = stray.personality,
			coat = stray.coat,
			rarity = stray.rarity,
			full = isFull(state.data),
		})
		PlayerData.saveNow(player)
	end
end

local function rootOf(player)
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

-- One look at the owner's movement near their stray.
local function sample(player, state, dt)
	local stray = state.data.stray
	if type(stray) ~= "table" or stray.hearts >= RescueRules.maxHearts(stray.rarity) then
		state.lastPos = nil
		return
	end
	local root = rootOf(player)
	if not root then
		state.lastPos = nil
		return
	end
	local pos = root.Position
	local lastPos = state.lastPos
	state.lastPos = pos
	if RescueConfig.areaAt(pos) ~= stray.area or not lastPos then
		return
	end

	local toStray = flat(RescueConfig.spotPosition(stray.area, stray.spot) - pos)
	local distance = toStray.Magnitude
	local move = flat(pos - lastPos)
	local speed = move.Magnitude / dt
	local towards = move.Magnitude > 0.01 and distance > 0.01 and move.Unit:Dot(toStray.Unit) > 0.5
	local now = os.clock()

	if not state.hinted and distance <= RescueConfig.CLOSE_DISTANCE and speed <= RescueConfig.IGNORE_SPEED then
		state.hinted = true
		send(player, { kind = "hint", text = RescueConfig.Hints[stray.personality] })
	end

	local verdict = RescueRules.judgeApproach(distance, speed, towards, now, state.safeUntil, state.calmUntil)
	if verdict == "close" then
		state.closeTime += dt
		if state.closeTime >= RescueConfig.CALM_SECONDS then
			state.closeTime -= RescueConfig.CALM_SECONDS
			local max = RescueRules.maxHearts(stray.rarity)
			stray.hearts = RescueRules.addHearts(stray.hearts, RescueConfig.CALM_GAIN, max)
			heartsChanged(player, state, RescueConfig.CALM_GAIN)
		end
	elseif verdict == "spook" then
		local max = RescueRules.maxHearts(stray.rarity)
		stray.hearts = RescueRules.addHearts(stray.hearts, -RescueConfig.SPOOK_COST, max)
		stray.spot = RescueRules.nextSpot(stray.spot, #RescueConfig.Areas[stray.area].spots, rng:NextNumber())
		state.safeUntil = now + RescueConfig.SPOOK_SAFE
		state.closeTime = 0
		send(player, { kind = "move", spot = stray.spot })
		heartsChanged(player, state, -RescueConfig.SPOOK_COST)
	end
end

local function reply(player, action, ok, reason)
	send(player, { kind = "result", action = action, ok = ok, reason = reason })
end

local function handleAction(player, action, arg)
	local state = states[player]
	if not state or type(action) ~= "string" or not EconomyService.allowRequest(player) then
		return
	end
	local data = state.data

	if action == "treat" then
		local stray = data.stray
		local root = rootOf(player)
		if type(stray) == "table" and root then
			local distance = flat(RescueConfig.spotPosition(stray.area, stray.spot) - root.Position).Magnitude
			if distance > RescueConfig.CLOSE_DISTANCE then
				reply(player, "treat", false, "Too far away")
				return
			end
		end
		local now = os.clock()
		local ok, reason = RescueRules.tryGiveTreat(data, now, state.lastTreatAt)
		if ok then
			state.lastTreatAt = now
			state.calmUntil = now + RescueConfig.TREAT_CALM
			setTreats(player, data)
			send(player, { kind = "calm", seconds = RescueConfig.TREAT_CALM })
			heartsChanged(player, state, RescueConfig.TREAT_HEARTS)
		end
		reply(player, "treat", ok, reason)
	elseif action == "name" then
		local cat, reason = RescueRules.tryJoin(data, arg)
		if cat then
			hooks.addCat(player, cat)
			PlayerData.saveNow(player)
			local fresh = newState(data)
			for key, value in fresh do
				state[key] = value
			end
			send(player, { kind = "gone" })
		end
		reply(player, "name", cat ~= nil, reason)
	end
end

-- How far the owner stands from their stray, along the ground.
local function strayDistance(player, stray)
	local root = rootOf(player)
	if not root or type(stray) ~= "table" then
		return math.huge
	end
	return flat(RescueConfig.spotPosition(stray.area, stray.spot) - root.Position).Magnitude
end

-- StartMiniGame: hands out a one-use token for a game, or says why not.
local function startGame(player, gameId)
	local state = states[player]
	if not state or type(gameId) ~= "string" or not EconomyService.allowRequest(player) then
		return { ok = false, reason = "Try again" }
	end
	local stray = state.data.stray
	local now = os.clock()
	local token = HttpService:GenerateGUID(false)
	local ok, reason = RescueRules.tryStartGame(state, stray, gameId, now, strayDistance(player, stray), token)
	if not ok then
		return { ok = false, reason = reason, wait = math.max(0, math.ceil(state.nextGameAt - now)) }
	end
	return { ok = true, token = token, gameId = gameId }
end

-- EndMiniGame: takes one result per token; the server looks up the hearts.
local function endGame(player, token, result)
	local state = states[player]
	if
		not state
		or type(token) ~= "string"
		or #token > 64
		or type(result) ~= "string"
		or #result > 8
		or not EconomyService.allowRequest(player)
	then
		return
	end
	local stray = state.data.stray
	local gained, reason, favourite =
		RescueRules.tryFinishGame(state, stray, token, result, os.clock(), strayDistance(player, stray))
	if gained == nil then
		send(player, { kind = "game", ok = false, reason = reason })
		return
	end
	send(player, {
		kind = "game",
		ok = true,
		result = result,
		gained = gained,
		favourite = favourite,
		wait = RescueConfig.GAME_WAIT,
	})
	if gained > 0 then
		heartsChanged(player, state, gained)
	end
end

-- Call on join, after PlayerData.load. The client asks GetStray when it starts.
function RescueService.onJoin(player, data)
	states[player] = newState(data)
	setTreats(player, data)
end

-- Call when the player leaves. The stray stays in the save.
function RescueService.forget(player)
	states[player] = nil
end

local function makeDebugHook()
	local hook = Instance.new("BindableFunction")
	hook.Name = "RescueDebug"
	hook.OnInvoke = function(command, player, value)
		local state = states[player]
		if not state then
			return nil
		end
		local data = state.data
		if command == "spawn" then
			spawnStray(player, state)
			return strayInfo(state)
		elseif command == "setHearts" and type(data.stray) == "table" then
			local max = RescueRules.maxHearts(data.stray.rarity)
			data.stray.hearts = math.clamp(value, 0, max)
			heartsChanged(player, state, 0)
			return data.stray.hearts
		elseif command == "fillCafe" then
			-- Session only: Studio plays with temporary data, so nothing is saved.
			while #data.cats < data.catSlots do
				local likes, dislikes, furniture = CatRules.rollLikes(math.random(), math.random(), math.random())
				local cat = {
					id = data.nextCatId, name = "Test" .. data.nextCatId, coat = "Gray", personality = "Lazy",
					rarity = "Common", gender = "Girl", likesOutfit = likes, dislikesOutfit = dislikes,
					likesFurniture = furniture, locked = false, outfit = {}, discovered = {},
				}
				data.nextCatId += 1
				table.insert(data.cats, cat)
				hooks.addCat(player, cat)
			end
			return #data.cats
		elseif command == "rejoin" then
			RescueService.forget(player)
			RescueService.onJoin(player, data)
			local info = strayInfo(states[player])
			if info then
				info.kind = "appear"
				send(player, info)
			end
			return info
		elseif command == "state" then
			local info = strayInfo(state) or {}
			info.personality = data.stray and data.stray.personality
			info.treats = data.treats
			info.cats = #data.cats
			info.nextStrayAt = data.nextStrayAt
			info.closeTime = state.closeTime
			return info
		elseif command == "game" then
			return { game = state.game, nextGameAt = state.nextGameAt, now = os.clock() }
		end
		return nil
	end
	hook.Parent = ServerStorage
end

-- hooks.addCat(player, cat) builds a cat that has just joined data.cats.
function RescueService.init(remoteFolder, cafeHooks)
	remotes = remoteFolder
	hooks = cafeHooks
	remotes.StrayAction.OnServerEvent:Connect(handleAction)
	remotes.StartMiniGame.OnServerInvoke = startGame
	remotes.EndMiniGame.OnServerEvent:Connect(endGame)
	remotes.GetStray.OnServerInvoke = function(player)
		-- The client can start before the cafe has loaded; wait for it.
		local started = os.clock()
		while not states[player] and player.Parent == Players and os.clock() - started < 15 do
			task.wait(0.2)
		end
		local state = states[player]
		return state and strayInfo(state)
	end

	if RunService:IsStudio() then
		makeDebugHook()
	end

	-- The clock towards the next stray only runs while the player is here.
	task.spawn(function()
		while true do
			task.wait(1)
			for player, state in states do
				local data = state.data
				if player.Parent == Players and data.stray == nil then
					data.nextStrayAt = (tonumber(data.nextStrayAt) or RescueConfig.STRAY_INTERVAL) - 1
					local fast = RescueConfig.STUDIO_STRAY_SECONDS
					if RunService:IsStudio() and type(fast) == "number" then
						data.nextStrayAt = math.min(data.nextStrayAt, fast)
					end
					if data.nextStrayAt <= 0 then
						spawnStray(player, state)
					end
				end
			end
		end
	end)

	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(SAMPLE_SECONDS)
			local now = os.clock()
			local dt = now - last
			last = now
			for player, state in states do
				if player.Parent == Players then
					sample(player, state, dt)
				end
			end
		end
	end)
end

return RescueService
