-- ModuleScript: ReplicatedStorage > MiniGameRules
-- How each mini game is graded (step 4b), as pure functions. The client grades
-- its own game and sends only "good", "okay" or "miss"; the server decides
-- what that is worth. Covered by tests/cases/MiniGameRules_Test.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RescueConfig = require(ReplicatedStorage:WaitForChild("RescueConfig"))

local MiniGameRules = {}

-- Rounding slack, so 0.35 counts as exactly 0.15 from the middle.
local EPSILON = 1e-9

-- Slow blink: seconds between the cat's blink and letting go.
function MiniGameRules.gradeBlink(secondsAfterBlink: number): string
	local blink = RescueConfig.MiniGames.Blink
	if secondsAfterBlink <= blink.good + EPSILON then
		return "good"
	elseif secondsAfterBlink <= blink.okay + EPSILON then
		return "okay"
	end
	return "miss"
end

-- Feather wand and chin scratches: all hits good, some okay, none a miss.
function MiniGameRules.gradeHits(hits: number, needed: number): string
	if hits >= needed then
		return "good"
	elseif hits > 0 then
		return "okay"
	end
	return "miss"
end

-- Treat toss: where the slider stopped, from 0 to 1.
function MiniGameRules.gradeToss(position: number): string
	local toss = RescueConfig.MiniGames.Toss
	local off = math.abs(position - 0.5)
	if off <= toss.green + EPSILON then
		return "good"
	elseif off <= toss.yellow + EPSILON then
		return "okay"
	end
	return "miss"
end

return MiniGameRules
