-- Програє рухи вікон. Поза — функція від секунд, що розставляє елементи.
-- Рухи з однаковою назвою замінюють один одного.

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")

local HudMotions = {
	instant = false, -- true: рухи одразу стають у кінцеву позу (коли вікна малюються заново)
}

local running = {} -- [назва] = з'єднання з RenderStepped

function HudMotions.stop(name)
	if running[name] then
		running[name]:Disconnect()
		running[name] = nil
	end
end

function HudMotions.stopAll()
	for name in pairs(table.clone(running)) do
		HudMotions.stop(name)
	end
end

-- onEnd викликається після останнього кадру, але не тоді, коли рух перервано.
-- Хто ввімкнув у Roblox «Reduce Motion», одразу бачить кінцеву позу.
function HudMotions.play(name, seconds, pose, onEnd)
	HudMotions.stop(name)
	local function finish()
		pose(seconds)
		if onEnd then
			onEnd()
		end
	end
	if HudMotions.instant or GuiService.ReducedMotionEnabled then
		finish()
		return
	end
	pose(0)
	local elapsed = 0
	running[name] = RunService.RenderStepped:Connect(function(dt)
		elapsed += dt
		if elapsed < seconds then
			pose(elapsed)
		else
			HudMotions.stop(name)
			finish()
		end
	end)
end

-- Повторює рух, доки його не зупинять.
function HudMotions.loop(name, seconds, pose)
	HudMotions.stop(name)
	pose(0)
	if GuiService.ReducedMotionEnabled then
		return
	end
	local elapsed = 0
	running[name] = RunService.RenderStepped:Connect(function(dt)
		elapsed = (elapsed + dt) % seconds
		pose(elapsed)
	end)
end

return HudMotions
