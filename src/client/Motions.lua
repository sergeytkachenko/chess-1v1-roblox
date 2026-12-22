-- Рухи фігур. Тривалості, висоти й кути взято з макета «Анімації Traitor Chess» у Claude Design.
--
-- Поза — функція від секунд, що повертає CFrame фігури і, якщо треба, її масштаб.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local Motions = {
	MOVE = 0.38, -- політ фігури до клітинки
	HIT = 0.28, -- коли фігура б'є жертву
	KNOCK_END = 0.68, -- коли збита фігура зникла
	ROOK_DELAY = 0.12, -- на скільки тура відстає від короля під час рокіровки
	PROMOTE = 0.42, -- коли замість пішака з'являється нова фігура
	PROMOTE_END = 0.8,
	SHIVER = 0.5, -- скільки король тремтить від шаху
	MATE_TOUCH = 0.4, -- коли переможений король торкається дошки
	TOPPLE_END = 0.8,
	-- Сцена зради йде під звук betrayal: «дун» на 0,5 с, «дун» на 0,8 с і «ДУН» на 1,1 с, а тоді хихикання.
	SWAP = 1.1, -- коли зрадник міняє колір
	SLAM = 1.65, -- коли зрадник падає на дошку
	STARTLE = 0.9, -- скільки лякається король, якого зрадили
	SCENE = Config.TRAITOR.sceneSeconds,
}

local LEAN = 9 -- нахил уперед під час ходу, градуси
local LYING_LIFT = 1.1 -- на скільки підняти лежачу фігуру, щоб вона не провалилася в дошку

---------------------------------------------------------------------------
-- Плавність: частка шляху 0..1
---------------------------------------------------------------------------

-- Яка частина відрізка часу від a до b уже минула.
local function part(t, a, b)
	return math.clamp((t - a) / (b - a), 0, 1)
end

local function sine(p)
	return (1 - math.cos(p * math.pi)) / 2
end

local function out(p)
	return 1 - (1 - p) ^ 2
end

-- Трохи перелітає за 1 й повертається.
local function overshoot(p)
	return 1 + 2.7 * (p - 1) ^ 3 + 1.7 * (p - 1) ^ 2
end

local function bounce(p)
	if p < 1 / 2.75 then
		return 7.5625 * p ^ 2
	elseif p < 2 / 2.75 then
		return 7.5625 * (p - 1.5 / 2.75) ^ 2 + 0.75
	elseif p < 2.5 / 2.75 then
		return 7.5625 * (p - 2.25 / 2.75) ^ 2 + 0.9375
	end
	return 7.5625 * (p - 2.625 / 2.75) ^ 2 + 0.984375
end

---------------------------------------------------------------------------
-- Програвання
---------------------------------------------------------------------------

-- Одразу завершує попередній рух фігури разом з усіма його подіями.
function Motions.settle(record)
	if record.settle then
		record.settle()
	end
end

-- cues: події { секунда, функція } за зростанням часу. Подія може замінити record.model.
function Motions.play(record, seconds, pose, cues)
	Motions.settle(record)
	local elapsed, nextCue = 0, 1
	local connection

	local function advance(t)
		local cframe, scale = pose(t)
		if scale then
			record.model:ScaleTo(scale)
		end
		record.model:PivotTo(cframe)
		while cues and cues[nextCue] and cues[nextCue][1] <= t do
			nextCue += 1
			cues[nextCue - 1][2]()
		end
	end

	local function stop()
		connection:Disconnect()
		record.settle = nil
	end

	record.settle = function()
		stop()
		if record.model.Parent then
			advance(seconds)
		end
	end
	connection = RunService.RenderStepped:Connect(function(dt)
		if not record.model.Parent then -- дошку розставили заново
			stop()
			return
		end
		elapsed = math.min(elapsed + dt, seconds)
		if elapsed >= seconds then
			stop()
		end
		advance(elapsed)
	end)
end

---------------------------------------------------------------------------
-- Пози
---------------------------------------------------------------------------

-- Нахил фігури в горизонтальному напрямку.
local function tilt(direction, degrees)
	return CFrame.fromAxisAngle(Vector3.yAxis:Cross(direction), math.rad(degrees))
end

-- Дуга до клітинки з нахилом уперед.
function Motions.leap(start, goal, arc, delay)
	local from = delay or 0
	local direction = (goal.Position - start).Unit
	return function(t)
		local p = part(t, from, from + Motions.MOVE)
		local lift = math.sin(p * math.pi)
		local position = start:Lerp(goal.Position, sine(p)) + Vector3.yAxis * (lift * arc)
		return CFrame.new(position) * tilt(direction, lift * LEAN) * goal.Rotation
	end
end

-- Пішак доходить до краю, а нова фігура виростає на його місці.
function Motions.promote(start, goal, arc)
	local leap = Motions.leap(start, goal, arc)
	return function(t)
		if t < Motions.PROMOTE then
			return leap(t)
		end
		return goal, 0.3 + 0.7 * overshoot(part(t, Motions.PROMOTE, Motions.PROMOTE_END))
	end
end

-- Збита фігура стоїть до удару, а тоді відлітає й падає набік.
function Motions.knock(rest, direction)
	return function(t)
		local p = part(t, Motions.HIT, Motions.KNOCK_END)
		local angle = 95 * out(p)
		local lift = math.sin(p * math.pi) * 2 + math.sin(math.rad(angle)) * LYING_LIFT
		local position = rest.Position + direction * (5 * out(p)) + Vector3.yAxis * lift
		return CFrame.new(position) * tilt(direction, angle) * rest.Rotation
	end
end

-- Прозорість збитої фігури в цю мить.
function Motions.knockFade(t)
	return part(t, Motions.HIT, Motions.KNOCK_END) ^ 2
end

function Motions.shiver(rest)
	return function(t)
		return rest * CFrame.Angles(0, 0, math.rad(math.sin(t * 50) * 6 * (1 - part(t, 0, Motions.SHIVER))))
	end
end

-- Король відхиляється назад, падає в заданий бік і раз відскакує.
function Motions.topple(rest, direction)
	return function(t)
		local angle = if t < 0.15
			then -8 * out(part(t, 0, 0.15))
			else -8 + 98 * bounce(part(t, 0.15, Motions.TOPPLE_END))
		local lift = math.max(0, math.sin(math.rad(angle))) * LYING_LIFT
		return CFrame.new(rest.Position + Vector3.yAxis * lift) * tilt(direction, angle) * rest.Rotation
	end
end

-- Зрадник тремтить дедалі сильніше й повертається до свого короля, у спалаху міняє колір,
-- робить два оберти, падає на дошку й завмирає навпроти нього. Наприкінці стає рівно.
-- accusing — поза на тій самій клітинці, обличчям до зрадженого короля.
function Motions.betray(rest, accusing)
	local before = rest * CFrame.Angles(0, math.pi, 0) -- стара фігура дивилася в протилежний бік
	local function raise(height, pose)
		return CFrame.new(Vector3.yAxis * height) * pose
	end
	return function(t)
		if t < Motions.SWAP then
			local fear = part(t, 0, Motions.SWAP)
			local turned = before:Lerp(accusing, sine(part(t, 0.4, Motions.SWAP - 0.1)))
			return raise(1.8 * sine(fear), turned * CFrame.Angles(0, 0, math.rad(math.sin(t * 80) * 6 * fear)))
		elseif t < Motions.SLAM then
			local p = part(t, Motions.SWAP, Motions.SLAM)
			local height = if p < 0.5 then 1.8 + 3.7 * out(p * 2) else 5.5 * (1 - (p * 2 - 1) ^ 2)
			return raise(height, accusing * CFrame.Angles(0, sine(p) * math.pi * 4, 0))
		end
		return accusing:Lerp(rest, sine(part(t, Motions.SCENE - 0.3, Motions.SCENE)))
	end
end

-- Зраджений король підскакує й тремтить.
function Motions.startle(rest)
	return function(t)
		local hop = math.sin(part(t, 0, 0.3) * math.pi) * 1.6
		local shake = math.sin(t * 60) * 7 * (1 - part(t, 0, Motions.STARTLE))
		return CFrame.new(Vector3.yAxis * hop) * rest * CFrame.Angles(0, 0, math.rad(shake))
	end
end

return Motions
