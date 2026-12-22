-- Ефекти на дошці: зрада, взяття й мат. Живуть лише на екрані гравця.

local TweenService = game:GetService("TweenService")

local Effects = {}

local BETRAYAL = Color3.fromRGB(125, 45, 235)
local MATE = Color3.fromRGB(255, 190, 80)
local LYING = CFrame.Angles(0, 0, math.pi / 2) -- циліндр у Roblox лежить уздовж X, кладемо його плазом

local folder = Instance.new("Folder")
folder.Name = "ChessEffects"
folder.Parent = workspace

local function newPart(shape, size, cframe, color)
	local part = Instance.new("Part")
	part.Shape = shape
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.Neon
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.CastShadow = false
	part.Parent = folder
	return part
end

local function tween(instance, seconds, goal)
	TweenService:Create(instance, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
end

-- Іскри, що розлітаються з однієї точки вгору й падають.
local function sparks(position, color, count, speed, size)
	local source = newPart(Enum.PartType.Block, Vector3.one * 0.2, CFrame.new(position), color)
	source.Transparency = 1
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

-- Кільце світла, що розбігається по дошці.
local function wave(position, color, radius, seconds)
	local ring = newPart(Enum.PartType.Cylinder, Vector3.new(0.05, 1, 1), CFrame.new(position + Vector3.yAxis * 0.12) * LYING, color)
	ring.Transparency = 0.35
	tween(ring, seconds, { Size = Vector3.new(0.05, radius * 2, radius * 2), Transparency = 1 })
	task.delay(seconds, ring.Destroy, ring)
end

-- Головний момент гри: спалах ховає зміну кольору, фігура ще мить світиться.
function Effects.betrayal(position, model)
	local center = position + Vector3.yAxis * 2.5
	local flash = newPart(Enum.PartType.Ball, Vector3.one * 2, CFrame.new(center), BETRAYAL)
	flash.Transparency = 0.1
	tween(flash, 0.45, { Size = Vector3.one * 9, Transparency = 1 })

	local light = Instance.new("PointLight")
	light.Color = BETRAYAL
	light.Range = 22
	light.Brightness = 6
	light.Parent = flash
	tween(light, 0.9, { Brightness = 0 })
	task.delay(1, flash.Destroy, flash)

	-- Підсвітка лежить окремо від фігури: BoardView чекає в моделі лише деталі.
	local glow = Instance.new("Highlight")
	glow.Adornee = model
	glow.FillColor = BETRAYAL
	glow.OutlineColor = BETRAYAL
	glow.FillTransparency = 0
	glow.DepthMode = Enum.HighlightDepthMode.Occluded
	glow.Parent = folder
	tween(glow, 1.4, { FillTransparency = 1, OutlineTransparency = 1 })
	task.delay(1.4, glow.Destroy, glow)

	wave(position, BETRAYAL, 9, 0.7)
	sparks(center, BETRAYAL, 45, 24, 1.6)
end

function Effects.capture(position, color)
	sparks(position + Vector3.yAxis, color, 18, 14, 1.1)
end

function Effects.mate(position)
	wave(position, MATE, 7, 0.9)
	sparks(position + Vector3.yAxis * 4, MATE, 30, 18, 1.2)
end

return Effects
