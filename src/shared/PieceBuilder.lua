-- Будує 3D-фігури зі звичайних деталей, без сторонніх моделей.
-- Точка опори кожної фігури — центр основи, «обличчя» дивиться в -Z.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local PieceBuilder = {}

local COLORS = Config.COLORS
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- циліндр у Roblox лежить уздовж X, ставимо його сторч

local function addPart(builder, size, cframe, trim, shape)
	local part = Instance.new("Part")
	part.Shape = shape or Enum.PartType.Block
	part.Size = size
	part.CFrame = cframe
	part.Color = if trim then builder.trim else builder.body
	part.Material = if trim then Enum.Material.Metal else Enum.Material.SmoothPlastic
	part.Reflectance = if trim then 0.15 else 0.02
	part.CastShadow = not trim -- тіні корпусу досить, а телефонам легше
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = builder.model
	return part
end

-- Стопка дисків {радіус, висота, чи акцентний}, наче виточена на токарному верстаті.
local function stack(builder, rings)
	for _, ring in ipairs(rings) do
		local radius, height, trim = ring[1], ring[2], ring[3]
		addPart(
			builder,
			Vector3.new(height, radius * 2, radius * 2),
			CFrame.new(0, builder.y + height / 2, 0) * UPRIGHT,
			trim,
			Enum.PartType.Cylinder
		)
		builder.y += height
	end
end

-- Куля, трохи втоплена в попередній диск.
local function ball(builder, diameter, sink, trim)
	addPart(
		builder,
		Vector3.one * diameter,
		CFrame.new(0, builder.y + diameter / 2 - sink, 0),
		trim,
		Enum.PartType.Ball
	)
	builder.y += diameter - sink
end

local function circle(count, radius, callback)
	for i = 1, count do
		local angle = i / count * math.pi * 2
		callback(CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, -radius))
	end
end

local BASE = { { 1.4, 0.35 }, { 1.22, 0.2, true }, { 1.02, 0.35 } }

local BUILDERS = {
	-- Пішак
	function(b)
		stack(b, { { 0.72, 0.4 }, { 0.52, 0.8 }, { 0.82, 0.18, true } })
		ball(b, 1.45, 0.15)
	end,
	-- Кінь
	function(b)
		stack(b, { { 0.95, 0.35 } })
		local lean = CFrame.Angles(math.rad(-14), 0, 0)
		addPart(b, Vector3.new(0.95, 2.3, 1.25), CFrame.new(0, 2.25, 0.1) * lean)
		addPart(b, Vector3.new(0.34, 2.5, 0.45), CFrame.new(0, 2.45, 0.72) * lean, true)
		local head = CFrame.new(0, 3.45, -0.6) * CFrame.Angles(math.rad(-24), 0, 0)
		addPart(b, Vector3.new(0.9, 0.95, 1.7), head)
		addPart(b, Vector3.new(0.7, 0.68, 0.6), head * CFrame.new(0, -0.1, -1.05))
		for _, x in ipairs({ -0.27, 0.27 }) do
			addPart(b, Vector3.new(0.22, 0.55, 0.3), head * CFrame.new(x, 0.65, 0.6), true)
			addPart(b, Vector3.one * 0.24, head * CFrame.new(x * 1.66, 0.15, -0.2), true, Enum.PartType.Ball)
		end
	end,
	-- Слон
	function(b)
		stack(b, { { 0.78, 0.45 }, { 0.54, 1.5 }, { 0.9, 0.2, true }, { 0.6, 0.2 } })
		ball(b, 1.5, 0.2)
		addPart(b, Vector3.new(1.0, 0.16, 0.5), CFrame.new(0, b.y - 0.45, -0.55) * CFrame.Angles(math.rad(50), 0, 0), true)
		ball(b, 0.45, 0.1, true)
	end,
	-- Тура
	function(b)
		stack(b, { { 0.9, 0.4 }, { 0.76, 1.5 }, { 1.0, 0.2, true }, { 1.1, 0.6 } })
		circle(6, 0.85, function(cframe)
			addPart(b, Vector3.new(0.55, 0.5, 0.4), CFrame.new(0, b.y + 0.25, 0) * cframe)
		end)
	end,
	-- Ферзь
	function(b)
		stack(b, { { 0.85, 0.5 }, { 0.58, 2.1 }, { 0.98, 0.22, true }, { 0.66, 0.4 }, { 0.85, 0.3 }, { 1.05, 0.3 } })
		circle(8, 0.9, function(cframe)
			addPart(b, Vector3.one * 0.42, CFrame.new(0, b.y + 0.1, 0) * cframe, true, Enum.PartType.Ball)
		end)
		ball(b, 1.1, 0.45)
		ball(b, 0.4, 0.08, true)
	end,
	-- Король
	function(b)
		stack(b, { { 0.88, 0.5 }, { 0.62, 2.4 }, { 1.02, 0.22, true }, { 0.7, 0.4 }, { 0.88, 0.35 }, { 1.05, 0.35 }, { 0.6, 0.2, true } })
		addPart(b, Vector3.new(0.3, 1.2, 0.3), CFrame.new(0, b.y + 0.6, 0), true)
		addPart(b, Vector3.new(0.95, 0.3, 0.3), CFrame.new(0, b.y + 0.72, 0), true)
	end,
}

local templates = {}

-- piece: 1..6 для білих, -1..-6 для чорних.
function PieceBuilder.create(piece)
	local template = templates[piece]
	if not template then
		local white = piece > 0
		local model = Instance.new("Model")
		model.Name = "Piece"
		local builder = {
			model = model,
			y = 0,
			body = if white then COLORS.whitePiece else COLORS.blackPiece,
			trim = if white then COLORS.whiteTrim else COLORS.blackTrim,
		}
		stack(builder, BASE)
		BUILDERS[math.abs(piece)](builder)
		model.WorldPivot = CFrame.identity
		templates[piece] = model
		template = model
	end
	return template:Clone()
end

return PieceBuilder
