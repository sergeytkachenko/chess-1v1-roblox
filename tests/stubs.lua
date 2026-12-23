-- Мінімальні замінники Roblox API для тестів поза Studio.

-- STUB приймає будь-які звернення, виклики й арифметику та повертає себе.
local STUB
local function same() return STUB end
STUB = setmetatable({}, {
	__index = same, __newindex = function() end, __call = same,
	__add = same, __sub = same, __mul = same, __unm = same,
})

local CLOCK = { now = 1000 }
local WINS = {}
local LEVELS = {}
local Stats = {
	puzzleLevel = function(player) return LEVELS[player] or 800 end,
	setPuzzleLevel = function(player, level) LEVELS[player] = level end,
	addWin = function(player) WINS[player] = (WINS[player] or 0) + 1 end,
}

-- Лічильник кроків: справжній Funnel теж рахує крок лише після попереднього, але тут важливі самі виклики.
local FUNNEL = {} -- [гравець] = { [крок] = скільки разів }
local Funnel = {
	step = function(player, name)
		FUNNEL[player] = FUNNEL[player] or {}
		FUNNEL[player][name] = (FUNNEL[player][name] or 0) + 1
	end,
}
function Funnel.betrayed(player) Funnel.step(player, "Betrayal") end
function Funnel.puzzleSolved(player) Funnel.step(player, "Puzzle solved") end

-- task.spawn і task.wait виконуються одразу, тож бот відповідає ще до повернення з виклику.
local task = {
	spawn = function(callback, ...) callback(...) end,
	wait = function() end,
	delay = function() end,
	defer = function(callback) callback() end,
}
local workspace = setmetatable({
	GetServerTimeNow = function() return CLOCK.now end,
}, { __index = same })

local Vector3, CFrame, Color3, Enum, TweenInfo, RaycastParams, Instance =
	STUB, STUB, STUB, STUB, STUB, STUB, STUB
local Vector2, ColorSequence, NumberSequence, NumberSequenceKeypoint, NumberRange, Font =
	STUB, STUB, STUB, STUB, STUB, STUB

-- Скільки разів здригнулася камера.
local SHAKES = { count = 0 }
local RESERVED = { pixels = 0 } -- скільки місця праворуч попросили вікна
local CAMERA = { modes = { "angle", "top", "free" }, index = 1, flat = false }
local CameraRig = {
	focus = function() end,
	clear = function() end,
	nextMode = function()
		if CAMERA.flat then
			CAMERA.flat = false
		else
			CAMERA.index = CAMERA.index % #CAMERA.modes + 1
		end
		return CAMERA.modes[CAMERA.index]
	end,
	toggleFlat = function()
		CAMERA.flat = not CAMERA.flat
		return if CAMERA.flat then "flat" else CAMERA.modes[CAMERA.index]
	end,
	mode = function() return if CAMERA.flat then "flat" else CAMERA.modes[CAMERA.index] end,
	closeUp = function() end,
	reserveRight = function(pixels) RESERVED.pixels = pixels end,
	shake = function() SHAKES.count += 1 end,
}

-- RenderStepped: зберігаємо обробники, STEP() проганяє їх до кінця анімації.
local handlers = {}
local RunService = { RenderStepped = {} }
function RunService.RenderStepped:Connect(callback)
	local connection = {}
	handlers[connection] = callback
	function connection:Disconnect() handlers[connection] = nil end
	return connection
end
-- STEP(секунди) просуває рухи лише на стільки.
local function STEP(seconds)
	local ready = {}
	for _, callback in pairs(handlers) do
		ready[#ready + 1] = callback
	end
	for _, callback in ipairs(ready) do
		callback(seconds or 10)
	end
end

local warn = function() end
local STORES = { offline = false, broken = 0, writes = 0 }
local DataStoreService = {}
function DataStoreService:GetDataStore(name)
	local saved = {}
	STORES[name] = saved
	return {
		GetAsync = function(_, key)
			if STORES.offline then
				error("offline")
			end
			return saved[key]
		end,
		SetAsync = function(_, key, value)
			STORES.writes += 1
			if STORES.broken > 0 then
				STORES.broken -= 1
				error("throttled")
			end
			saved[key] = value
		end,
	}
end

local SERVICES = { RunService = RunService, DataStoreService = DataStoreService }
local ON_CLOSE
local game = {
	BindToClose = function(_, callback) ON_CLOSE = callback end,
	GetService = function(_, name)
		return SERVICES[name] or STUB
	end,
}
