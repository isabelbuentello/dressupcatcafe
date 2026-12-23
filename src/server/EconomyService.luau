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
local FurnitureRules = require(ServerScriptService:WaitForChild("FurnitureRules"))
local FurnitureService = require(ServerScriptService:WaitForChild("FurnitureService"))

local BUY_LIMIT = 5 -- requests allowed per window
local BUY_WINDOW = 2 -- seconds
local FIRST_VISIT_SECONDS = 8 -- so a new player sees a customer quickly
local CUSTOMER_COLORS = 5 -- the client picks a look from this many

local EconomyService = {}

-- [player] = { data, slot, pending, away = { seconds, coins } }
local states = {}
-- [player] = { windowStart, count }
local buyRequests = {}
local remotes

-- Coins per minute right now, with the happy-cat and favourite-furniture bonuses.
function EconomyService.currentRate(player, data)
	local happy = 0
	for _, cat in data.cats do
		local model = DressUp.modelFor(player, cat.id)
		if model and model:GetAttribute("Mood") == "Happy" then
			happy += 1
		end
	end
	local favourites = FurnitureRules.favouriteCount(data.cats, data.furniture)
	return EconomyRules.onlineRate(EconomyRules.baseRate(data.ownedMenu), happy, favourites)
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
	local testCoins = CatConfig.STUDIO_START_COINS
	if RunService:IsStudio() and type(testCoins) == "number" then
		data.coins = math.max(data.coins, testCoins) -- only ever raises coins
	end

	states[player] = {
		data = data,
		slot = slot,
		pending = 0,
		away = { seconds = away, coins = coins },
		-- Customers. The first one comes soon after joining; later ones follow
		-- EconomyRules.visitInterval.
		nextVisitAt = os.clock() + FIRST_VISIT_SECONDS,
		nextVisitId = 0,
		visits = {}, -- [visit id] = { leaveAt = server time, tableIndex }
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
-- Rescue requests share this limit (step 4a).
EconomyService.allowRequest = allowBuy

local function copyOwned(owned)
	local copy = {}
	for id, value in owned or {} do
		copy[id] = value
	end
	return copy
end

-- Everything the shop shows, as copies so the client never holds the save.
local function shopState(player, data)
	return {
		coins = data.coins,
		rate = EconomyService.currentRate(player, data),
		ownedMenu = copyOwned(data.ownedMenu),
		ownedFurniture = copyOwned(data.ownedFurniture),
		furniture = copyOwned(data.furniture),
		treats = data.treats or 0,
	}
end

local function reply(player, data, action, ok, reason)
	local result = shopState(player, data)
	result.action = action
	result.ok = ok
	result.reason = reason
	remotes.ShopResult:FireClient(player, result)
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
		player:SetAttribute("Treats", data.treats or 0) -- read by the shop and RescueClient
	end
	reply(player, data, "Buy", ok, reason)
end

-- Places, moves, or (with itemId nil) removes a piece. Shares the buying rate
-- limit, and only ever touches the sender's own cafe.
local function handlePlace(player, spotId, itemId)
	local state = states[player]
	if not state or not allowBuy(player) then
		return
	end
	local data = state.data
	local ok, reason = FurnitureRules.tryPlace(data, spotId, itemId)
	if ok then
		FurnitureService.build(player, data.furniture)
		setCoins(player, data, data.coins) -- the favourite bonus may have changed
	end
	reply(player, data, if itemId == nil then "Remove" else "Place", ok, reason)
end

-- A customer reaches the register: pay out the whole coins earned so far.
-- Nothing happens if the owner left or the visit was dropped meanwhile.
local function completeSale(player, visitId)
	local state = states[player]
	if not state or not state.visits[visitId] or player.Parent ~= Players then
		return
	end
	local amount, rest = EconomyRules.takeWholeCoins(state.pending)
	state.pending = rest
	if amount > 0 then
		setCoins(player, state.data, state.data.coins + amount)
	end
	remotes.CustomerSale:FireAllClients(state.slot, visitId, amount)
end

-- A table nobody is sitting at, or 0 to just buy and leave.
local function pickTable(state)
	if math.random() >= MenuConfig.TABLE_CHANCE then
		return 0
	end
	local taken = {}
	for _, visit in state.visits do
		taken[visit.tableIndex] = true
	end
	local free = {}
	for i in CatConfig.Layout.TABLES do
		if not taken[i] then
			table.insert(free, i)
		end
	end
	return if #free > 0 then free[math.random(#free)] else 0
end

-- Plans one customer ahead of time. Every client acts the visit out from these
-- timestamps; the server only has to pay at registerAt.
local function scheduleVisit(player, state)
	local now = workspace:GetServerTimeNow()
	for id, visit in state.visits do
		if visit.leaveAt <= now then
			state.visits[id] = nil
		end
	end

	local count = 0
	for _ in state.visits do
		count += 1
	end
	if os.clock() < state.nextVisitAt or count >= MenuConfig.MAX_CUSTOMERS then
		return
	end
	state.nextVisitAt = os.clock() + EconomyRules.visitInterval(state.data.ownedMenu)

	state.nextVisitId += 1
	local id = state.nextVisitId
	local registerAt = now + MenuConfig.WALK_IN_SECONDS
	local tableIndex = pickTable(state)
	local sitSeconds = math.random(MenuConfig.SIT_MIN, MenuConfig.SIT_MAX)
	local leaveAt = registerAt + MenuConfig.REGISTER_PAUSE
		+ (if tableIndex > 0 then 3 + sitSeconds + MenuConfig.WALK_OUT_SECONDS else MenuConfig.WALK_OUT_SECONDS)
	state.visits[id] = { leaveAt = leaveAt, tableIndex = tableIndex }

	remotes.CustomerVisit:FireAllClients({
		slot = state.slot,
		id = id,
		color = math.random(CUSTOMER_COLORS),
		registerAt = registerAt,
		tableIndex = tableIndex,
		sitSeconds = sitSeconds,
	})
	task.delay(MenuConfig.WALK_IN_SECONDS, completeSale, player, id)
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
	local result = shopState(player, state.data)
	result.away = state.away
	return result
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
		elseif command == "visits" and state then
			local count = 0
			for _ in state.visits do
				count += 1
			end
			return { active = count, nextIn = state.nextVisitAt - os.clock() }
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
	remotes.PlaceFurniture.OnServerEvent:Connect(handlePlace)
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
					scheduleVisit(player, state)
				end
			end
		end
	end)
end

return EconomyService
