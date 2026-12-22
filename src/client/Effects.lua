-- Спалахи, хвилі та іскри на дошці. Живуть лише на екрані гравця.
-- Кольори, розміри й тривалості взято з макета «Анімації Traitor Chess» у Claude Design.

local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local Effects = {}

local VIOLET = Color3.fromRGB(125, 45, 235)
local LILAC = Color3.fromRGB(181, 123, 255)
local GOLD = Color3.fromRGB(255, 190, 80)
local PALE_GOLD = Color3.fromRGB(255, 224, 160)
local RED = Color3.fromRGB(230, 50, 40)
local SAND = Color3.fromRGB(240, 217, 181)

local RING_PARTS = 20
local START_RADIUS = 0.6
local LYING = CFrame.Angles(0, 0, math.pi / 2) -- циліндр у Roblox лежить уздовж X, ставимо його сторч

local folder = Instance.new("Folder")
folder.Name = "ChessEffects"
folder.Parent = workspace

local function newPart(shape, size, cframe, color, transparency)
	local part = Instance.new("Part")
	part.Shape = shape
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Transparency = transparency
	part.Material = Enum.Material.Neon
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.CastShadow = false
	part.Parent = folder
	return part
end

local function tween(instance, seconds, goal, style, delay)
	local info = TweenInfo.new(
		seconds,
		style or Enum.EasingStyle.Quad,
		Enum.EasingDirection.Out,
		0,
		false,
		delay or 0
	)
	TweenService:Create(instance, info, goal):Play()
end

-- Іскри, що розлітаються з однієї точки вгору й падають.
local function sparks(position, color, count, speed, size)
	local source = newPart(Enum.PartType.Block, Vector3.one * 0.2, CFrame.new(position), color, 1)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 0.25
	emitter.LightInfluence = 0
	emitter.Size = NumberSequence.new(size, 0)
	emitter.Lifetime = NumberRange.new(0.4, 0.9)
	emitter.Speed = NumberRange.new(speed * 0.4, speed)
	emitter.SpreadAngle = Vector2.new(75, 75)
	emitter.Acceleration = Vector3.yAxis * -speed * 1.5
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.Parent = source
	emitter:Emit(count)
	task.delay(1.5, source.Destroy, source)
end

-- Порожнисте кільце, що розбігається по дошці (або збігається, якщо radius менший за start).
local function ring(position, color, start, radius, seconds)
	local center = CFrame.new(position + Vector3.yAxis * 0.16)
	local function shape(r, width)
		return Vector3.new(r * math.pi * 2 / RING_PARTS * 1.1, 0.06, width)
	end
	for i = 1, RING_PARTS do
		local turn = center * CFrame.Angles(0, i / RING_PARTS * math.pi * 2, 0)
		local segment = newPart(Enum.PartType.Block, shape(start, 0.6), turn * CFrame.new(0, 0, -start), color, 0.15)
		tween(segment, seconds, { Size = shape(radius, 0.25), CFrame = turn * CFrame.new(0, 0, -radius) })
		tween(segment, seconds, { Transparency = 1 }, Enum.EasingStyle.Linear)
		task.delay(seconds, segment.Destroy, segment)
	end
end

local function wave(position, color, radius, seconds)
	ring(position, color, START_RADIUS, radius, seconds)
end

-- Клітинка спалахує й згасає.
local function tile(position, color, transparency, hold, fade)
	local size = Vector3.new(Config.SQUARE, 0.06, Config.SQUARE)
	local part = newPart(Enum.PartType.Block, size, CFrame.new(position + Vector3.yAxis * 0.1), color, transparency)
	part.Material = Enum.Material.SmoothPlastic
	tween(part, fade, { Transparency = 1 }, Enum.EasingStyle.Linear, hold)
	task.delay(hold + fade, part.Destroy, part)
end

-- Позначка на дошці проступає з порожнечі.
function Effects.appear(part, delay)
	local transparency = part.Transparency
	part.Transparency = 1
	tween(part, 0.2, { Transparency = transparency }, nil, delay)
end

-- Кружечок ходу виростає з нічого, трохи пружинячи.
function Effects.grow(part)
	local size = part.Size
	part.Size = Vector3.new(size.X, 0.1, 0.1)
	tween(part, 0.26, { Size = size }, Enum.EasingStyle.Back)
end

-- Світіння самої фігури. Лежить окремо від неї: BoardView чекає в моделі лише деталі.
local function glow(model, color, from, to, seconds, hold)
	local highlight = Instance.new("Highlight")
	highlight.Adornee = model
	highlight.FillColor, highlight.OutlineColor = color, color
	highlight.FillTransparency, highlight.OutlineTransparency = from, from
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = folder
	tween(highlight, seconds, { FillTransparency = to, OutlineTransparency = to }, Enum.EasingStyle.Linear, hold)
	task.delay(seconds + (hold or 0), highlight.Destroy, highlight)
end

---------------------------------------------------------------------------
-- Звичайні ходи
---------------------------------------------------------------------------

-- Трохи пилу, коли фігура стала на клітинку.
function Effects.dust(position)
	sparks(position + Vector3.yAxis * 0.2, SAND, 7, 7, 0.7)
end

-- color: акцентний колір збитої фігури.
function Effects.capture(position, color)
	wave(position, color, 4, 0.4)
	sparks(position + Vector3.yAxis, color, 18, 14, 1.1)
end

-- Стовп світла там, де пішак перетворюється.
function Effects.beam(position)
	local size = Vector3.new(10, 3.8, 3.8)
	local beam = newPart(Enum.PartType.Cylinder, size, CFrame.new(position + Vector3.yAxis * 5) * LYING, GOLD, 0.4)
	tween(beam, 0.57, { Size = Vector3.new(10, 1.9, 1.9), Transparency = 1 }, Enum.EasingStyle.Linear)
	task.delay(0.57, beam.Destroy, beam)
	wave(position, GOLD, 5.5, 0.6)
end

function Effects.promotion(position, model)
	glow(model, PALE_GOLD, 0.2, 1, 0.38)
	sparks(position + Vector3.yAxis * 2, GOLD, 22, 17, 1.1)
end

---------------------------------------------------------------------------
-- Шах і мат
---------------------------------------------------------------------------

-- Два червоні спалахи; рівну підсвітку короля малює BoardView.
function Effects.check(position)
	local function pulse()
		tile(position, RED, 0.05, 0, 0.3)
		wave(position, RED, 3.6, 0.3)
	end
	pulse()
	task.delay(0.3, pulse)
end

-- Король торкнувся дошки: дві золоті хвилі. direction — куди він упав.
function Effects.mate(position, direction)
	wave(position, GOLD, 9, 0.9)
	sparks(position + direction * 2.5 + Vector3.yAxis, GOLD, 30, 20, 1.3)
	task.delay(0.25, function()
		wave(position, PALE_GOLD, 9, 0.9)
		sparks(position + direction + Vector3.yAxis, PALE_GOLD, 14, 16, 1)
	end)
end

---------------------------------------------------------------------------
-- Зрада: темрява, замах, спалах, удар
---------------------------------------------------------------------------

local NIGHT = {
	Brightness = 0.2,
	Ambient = Color3.fromRGB(36, 26, 56),
	OutdoorAmbient = Color3.fromRGB(42, 30, 66),
	EnvironmentDiffuseScale = 0.1,
	EnvironmentSpecularScale = 0.1,
}
local daylight -- яким було світло до першої зради

-- Навколо темніє, а фігуру згори освітлює промінь. Через seconds світло повертається.
function Effects.darken(position, seconds)
	if not daylight then
		daylight = {}
		for name in pairs(NIGHT) do
			daylight[name] = Lighting[name]
		end
	end
	tween(Lighting, 0.35, NIGHT)

	local lamp = newPart(Enum.PartType.Block, Vector3.one, CFrame.new(position + Vector3.yAxis * 18), LILAC, 1)
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Bottom
	light.Angle = 50
	light.Range = 34
	light.Brightness = 0
	light.Color = Color3.fromRGB(222, 200, 255)
	light.Parent = lamp
	tween(light, 0.35, { Brightness = 7 })

	task.delay(seconds, function()
		tween(Lighting, 0.4, daylight)
		tween(light, 0.4, { Brightness = 0 })
		task.delay(0.4, lamp.Destroy, lamp)
	end)
end

-- Стовп світла над чужою дошкою, щоб зраду було видно здалеку. origin — центр дошки.
function Effects.beacon(origin, seconds)
	local size = Vector3.new(90, 7, 7)
	local beam = newPart(Enum.PartType.Cylinder, size, origin * CFrame.new(0, 45, 0) * LYING, VIOLET, 0.45)
	tween(beam, seconds, { Size = Vector3.new(90, 2, 2), Transparency = 1 }, Enum.EasingStyle.Linear)
	task.delay(seconds, beam.Destroy, beam)
end

-- Оздоблення фігури (в коня це очі, вуха й грива) спалахує, і вона дедалі дужче світиться до самого спалаху.
function Effects.charge(position, model, seconds)
	for _, part in ipairs(model:GetChildren()) do
		if part.Material == Enum.Material.Metal then
			part.Material, part.Color = Enum.Material.Neon, LILAC
		end
	end
	tile(position, VIOLET, 0.25, seconds + 0.6, 0.6)
	for i = 0, 2 do -- кільця збігаються на кожен удар звуку
		task.delay(0.25 + i * 0.3, ring, position, LILAC, 5.5, 0.8, 0.25)
	end
	glow(model, VIOLET, 1, 0.35, seconds)
end

-- Спалах ховає мить, коли фігура міняє колір.
function Effects.flash(position, model)
	local function ball(size, goal, color, transparency)
		local part = newPart(Enum.PartType.Ball, Vector3.one * size, CFrame.new(position), color, transparency)
		tween(part, 0.35, { Size = Vector3.one * goal, Transparency = 1 })
		task.delay(1, part.Destroy, part)
		return part
	end
	ball(1.2, 6, LILAC, 0.1)
	local light = Instance.new("PointLight")
	light.Color = VIOLET
	light.Range = 22
	light.Brightness = 6
	light.Parent = ball(2, 10, VIOLET, 0.45)
	tween(light, 0.9, { Brightness = 0 })

	glow(model, VIOLET, 0, 1, 1.1, 0.3)
	sparks(position, LILAC, 16, 14, 1)
end

function Effects.slam(position)
	wave(position, LILAC, 10, 0.6)
	task.delay(0.08, wave, position, VIOLET, 6.5, 0.6)
	sparks(position + Vector3.yAxis, VIOLET, 28, 24, 1.6)
	sparks(position + Vector3.yAxis, LILAC, 17, 20, 1.1)
end

return Effects
