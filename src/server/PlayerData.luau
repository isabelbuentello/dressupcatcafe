-- ModuleScript: ServerScriptService > PlayerData
-- Loads and saves each player's data. Only the server touches this.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CatConfig = require(ReplicatedStorage:WaitForChild("CatConfig"))
local RescueRules = require(script.Parent:WaitForChild("RescueRules"))

local STORE_NAME = "CatCafe_v1"
local AUTOSAVE_SECONDS = 120
local MAX_TRIES = 3

local PlayerData = {}

local profiles = {} -- [player] = save table
local unsaved = {} -- [player] = true when loading failed in Studio
local pendingSaves = 0

-- GetDataStore throws in an unpublished place, so guard it.
local storeOk, store = pcall(function()
	return DataStoreService:GetDataStore(STORE_NAME)
end)

local function keyFor(player)
	return "player_" .. player.UserId
end

local function withRetries(action)
	local ok, result
	for attempt = 1, MAX_TRIES do
		ok, result = pcall(action)
		if ok then
			return true, result
		end
		if attempt < MAX_TRIES then
			task.wait(attempt)
		end
	end
	return false, result
end

local function save(player, data)
	if unsaved[player] then
		return
	end
	data.lastSeen = os.time()
	local ok, err = withRetries(function()
		return store:UpdateAsync(keyFor(player), function()
			return data
		end)
	end)
	if not ok then
		warn("Save failed for " .. player.Name .. ": " .. tostring(err))
	end
end

-- Returns the save table, or nil if the player left or could not load.
function PlayerData.load(player)
	local ok, result = false, "Data store unavailable"
	if storeOk then
		ok, result = withRetries(function()
			return store:GetAsync(keyFor(player))
		end)
	end

	if player.Parent ~= Players then
		return nil
	end

	local data
	if ok then
		data = result
	elseif RunService:IsStudio() then
		warn("Playing with temporary data. Nothing will save: " .. tostring(result))
		unsaved[player] = true
	else
		-- Never continue with blank data here. It could overwrite a real save.
		player:Kick("Your cafe could not load. Please rejoin in a minute.")
		return nil
	end
	if data == nil then
		-- A brand-new player: their starter cats get their own likes.
		data = CatConfig.newSave()
		RescueRules.randomizeStarterLikes(data, math.random)
	end

	-- Older saves pick up any fields added later.
	for field, default in CatConfig.newSave() do
		if data[field] == nil then
			data[field] = default
		end
	end

	-- That fill only reaches top-level fields, so each cat needs its own step.
	for _, cat in data.cats do
		CatConfig.upgradeCat(cat)
	end

	profiles[player] = data
	return data
end

function PlayerData.get(player)
	return profiles[player]
end

-- Saves now, in the background, for moments worth keeping right away (a stray
-- appearing or joining). The autosave still runs as usual.
function PlayerData.saveNow(player)
	local data = profiles[player]
	if data then
		task.spawn(save, player, data)
	end
end

-- Call when a player leaves.
function PlayerData.release(player)
	local data = profiles[player]
	if not data then
		return
	end
	profiles[player] = nil
	pendingSaves += 1
	save(player, data)
	pendingSaves -= 1
	unsaved[player] = nil
end

task.spawn(function()
	while true do
		task.wait(AUTOSAVE_SECONDS)
		for _, player in Players:GetPlayers() do
			local data = profiles[player]
			if data then
				task.spawn(save, player, data)
			end
		end
	end
end)

game:BindToClose(function()
	for _, player in Players:GetPlayers() do
		task.spawn(PlayerData.release, player)
	end
	while pendingSaves > 0 do
		task.wait()
	end
end)

return PlayerData
