-- Плавність рухів: частка шляху 0..1. Ті самі криві, що й у макеті «Анімації Traitor Chess».

local Easing = {}

-- Яка частина відрізка часу від a до b уже минула.
function Easing.part(t, a, b)
	return math.clamp((t - a) / (b - a), 0, 1)
end

function Easing.sine(p)
	return (1 - math.cos(p * math.pi)) / 2
end

function Easing.out(p)
	return 1 - (1 - p) ^ 2
end

-- Туди й назад: 0, 1, 0.
function Easing.hop(p)
	return math.sin(p * math.pi)
end

-- Трохи перелітає за 1 й повертається.
function Easing.overshoot(p)
	return 1 + 2.7 * (p - 1) ^ 3 + 1.7 * (p - 1) ^ 2
end

function Easing.bounce(p)
	if p < 1 / 2.75 then
		return 7.5625 * p ^ 2
	elseif p < 2 / 2.75 then
		return 7.5625 * (p - 1.5 / 2.75) ^ 2 + 0.75
	elseif p < 2.5 / 2.75 then
		return 7.5625 * (p - 2.25 / 2.75) ^ 2 + 0.9375
	end
	return 7.5625 * (p - 2.625 / 2.75) ^ 2 + 0.984375
end

return Easing
