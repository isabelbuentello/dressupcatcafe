-- ModuleScript: ServerScriptService > EconomyService
-- Runs each player's cafe income: pending coins, offline pay on join, payout on
-- leave, and menu purchases. The maths lives in EconomyRules; this module owns
-- the state and the remotes. The server decides every amount.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local CatConfig = require(ReplicatedStorage:WaitForChild("CatConfig"))
local MenuConfig = require(ReplicatedStorage:WaitForChild("MenuConfig"))
local EconomyRules = require(ServerScriptService:WaitForChild("EconomyRules"))
local DressUp = require(ServerScriptService:WaitForChild("DressUp"))

local BUY_LIMIT = 5 -- requests allowed per window
local BUY_WINDOW = 2 -- seconds

local EconomyService = {}

-- [player] = { data, slot, pending, away = { seconds, coins } }
local states = {}
-- [player] = { windowStart, count }
local buyRequests = {}
local remotes

-- Coins per minute right now, with the happy-cat bonus. Furniture arrives in 3b.
function EconomyService.currentRate(player, data)
	local happy = 0
	for _, cat in data.cats do
		local model = DressUp.modelFor(player, cat.id)
		if model and model:GetAttribute("Mood") == "Happy" then
			happy += 1
		end
	end
	return EconomyRules.onlineRate(EconomyRules.baseRate(data.ownedMenu), happy, 0)
end

-- Every coin change goes through here, so the leaderboard and the client's
-- coin display never fall behind the save.
local function setCoins(player, data, coins)
	data.coins = coins
	local stats = player:FindFirstChild("leaderstats")
	local coinsValue = stats and stats:FindFirstChild("Coins")
	if coinsValue then
		coinsValue.Value = coins
	end
	if remotes then
		remotes.EconomyUpdate:FireClient(player, {
			coins = coins,
			rate = EconomyService.currentRate(player, data),
		})
	end
end
EconomyService.setCoins = setCoins

-- Call on the same frame PlayerData.load returns, before anything can yield or
-- save, because the save overwrites lastSeen.
function EconomyService.onJoin(player, data, slot)
	local now = os.time()
	local away = EconomyRules.awaySeconds(data.lastSeen, now)
	local fake = CatConfig.STUDIO_FAKE_AWAY_SECONDS
	if RunService:IsStudio() and type(fake) == "number" then
		away = math.clamp(fake, 0, MenuConfig.OFFLINE_CAP_SECONDS)
	end

	local coins = EconomyRules.offlineCoins(EconomyRules.baseRate(data.ownedMenu), away)
	data.coins += coins
	data.lastSeen = now -- saved together with the coins, so this return pays once

	states[player] = {
		data = data,
		slot = slot,
		pending = 0,
		away = { seconds = away, coins = coins },
	}
	return states[player].away
end

-- Call before PlayerData.release, so the leftover whole coins make the final save.
function EconomyService.onLeave(player, data)
	local state = states[player]
	if state then
		local paid = EconomyRules.takeWholeCoins(state.pending)
		data.coins += paid
	end
	states[player] = nil
	buyRequests[player] = nil
end

local function allowBuy(player)
	local now = os.clock()
	local entry = buyRequests[player]
	if not entry or now - entry.windowStart > BUY_WINDOW then
		entry = { windowStart = now, count = 0 }
		buyRequests[player] = entry
	end
	entry.count += 1
	return entry.count <= BUY_LIMIT
end

local function copyOwned(owned)
	local copy = {}
	for id, value in owned or {} do
		copy[id] = value
	end
	return copy
end

local function handleBuy(player, category, itemId)
	local state = states[player]
	if not state or not allowBuy(player) then
		return
	end
	local data = state.data
	local ok, reason = EconomyRules.tryBuy(data, category, itemId)
	if ok then
		setCoins(player, data, data.coins) -- tryBuy already took the cost
	end
	remotes.ShopResult:FireClient(player, {
		ok = ok,
		reason = reason,
		coins = data.coins,
		rate = EconomyService.currentRate(player, data),
		ownedMenu = copyOwned(data.ownedMenu),
	})
end

local function getState(player)
	local deadline = os.clock() + 15
	local state = states[player]
	while not state and os.clock() < deadline do
		task.wait(0.1)
		state = states[player]
	end
	if not state then
		return nil
	end
	return {
		coins = state.data.coins,
		rate = EconomyService.currentRate(player, state.data),
		ownedMenu = copyOwned(state.data.ownedMenu),
		away = state.away,
	}
end

-- Studio-only hook for playtests. execute_luau gets its own copy of every
-- module, so it cannot read this module's state directly. Never exists live.
local function makeDebugHook()
	local hook = Instance.new("BindableFunction")
	hook.Name = "EconomyDebug"
	hook.OnInvoke = function(command, player, value)
		local state = states[player]
		if command == "state" then
			return state and {
				pending = state.pending,
				coins = state.data.coins,
				rate = EconomyService.currentRate(player, state.data),
				away = state.away,
			}
		elseif command == "setCoins" and state then
			setCoins(player, state.data, value)
			return true
		elseif command == "leave" and state then
			EconomyService.onLeave(player, state.data)
			return state.data.coins -- what the final save would hold
		end
		return nil
	end
	hook.Parent = ServerStorage
end

function EconomyService.init(remoteFolder)
	remotes = remoteFolder
	remotes.BuyItem.OnServerEvent:Connect(handleBuy)
	remotes.GetEconomyState.OnServerInvoke = getState

	if RunService:IsStudio() then
		makeDebugHook()
	end

	-- Income builds once a second at the current rate, wherever the owner is.
	task.spawn(function()
		while true do
			task.wait(1)
			for player, state in states do
				if player.Parent == Players then
					state.pending += EconomyService.currentRate(player, state.data) / 60
				end
			end
		end
	end)
end

return EconomyService
