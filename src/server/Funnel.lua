-- Лічильник кроків новачка: видно, де саме люди кидають гру.
-- Цифри з'являються на сторінці гри в Creator Hub (Analytics → Funnel). У Studio Roblox їх не записує.

local AnalyticsService = game:GetService("AnalyticsService")

local Funnel = {}

local STEPS = {
	"Joined",
	"Sat down",
	"Game started",
	"First move",
	"Reached move 5",
	"Finished a game",
	"Played again",
}

local reached = setmetatable({}, { __mode = "k" }) -- [гравець] = номер останнього кроку в цьому сеансі

-- Записує крок, лише якщо попередній уже пройдено. Інакше Roblox сам зарахував би пропущені:
-- хто здався на другому ході, рахувався б тим, хто дійшов до п'ятого.
function Funnel.step(player, name)
	local index = (reached[player] or 0) + 1
	if STEPS[index] ~= name then
		return
	end
	reached[player] = index
	local ok, message = pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, index, name)
	end)
	if not ok then
		warn("Could not log the step: " .. tostring(message))
	end
end

-- Зрада необов'язкова для кінця партії, тому це окрема подія, а не крок.
function Funnel.betrayed(player)
	pcall(function()
		AnalyticsService:LogCustomEvent(player, "Betrayal")
	end)
end

function Funnel.puzzleSolved(player)
	pcall(function()
		AnalyticsService:LogCustomEvent(player, "Puzzle solved")
	end)
end

return Funnel
