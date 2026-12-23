-- Будує карту: дошки з місцями для гравців, доріжки, дерева, ліхтарі та світло.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local PieceBuilder = require(ReplicatedStorage.Shared.PieceBuilder)

local MapBuilder = {}

local COLORS = Config.COLORS
local SQUARE = Config.SQUARE
local HALF = SQUARE * 4
local TOP = Config.BOARD_HEIGHT
local RIM = 1.6 -- ширина рамки з літерами та цифрами

local function part(parent, name, size, cframe, color, material, shape)
	local instance = Instance.new("Part")
	instance.Name = name
	instance.Shape = shape or Enum.PartType.Block
	instance.Size = size
	instance.CFrame = cframe
	instance.Color = color
	instance.Material = material or Enum.Material.SmoothPlastic
	instance.Anchored = true
	instance.TopSurface = Enum.SurfaceType.Smooth
	instance.BottomSurface = Enum.SurfaceType.Smooth
	instance.Parent = parent
	return instance
end

local function label(parent, text, size, color)
	local instance = Instance.new("TextLabel")
	instance.BackgroundTransparency = 1
	instance.Size = size
	instance.Text = text
	instance.TextColor3 = color
	instance.TextScaled = true
	instance.Font = Enum.Font.BuilderSansBold
	instance.Parent = parent
	return instance
end

-- Смужка рамки з вісьмома підписами. Лицьовий бік дивиться вгору, textUp — куди дивиться верх літер.
local function coordinateStrip(model, origin, offset, textUp, vertical, names)
	local length = HALF * 2
	local position = origin + offset
	local strip = part(
		model,
		"Coordinates",
		if vertical then Vector3.new(RIM, length, 0.1) else Vector3.new(length, RIM, 0.1),
		CFrame.lookAt(position, position + Vector3.yAxis, textUp),
		COLORS.frame,
		Enum.Material.Wood
	)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = strip

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = if vertical then Enum.FillDirection.Vertical else Enum.FillDirection.Horizontal
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = gui
	for i, name in ipairs(names) do
		local size = if vertical then UDim2.fromScale(1, 1 / 8) else UDim2.fromScale(1 / 8, 1)
		local text = label(gui, name, size, COLORS.frameText)
		text.LayoutOrder = i
		local padding = Instance.new("UIPadding")
		local inset = if vertical then UDim.new(0.3, 0) else UDim.new(0.12, 0)
		padding.PaddingTop, padding.PaddingBottom = inset, inset
		padding.Parent = text
	end
end

local FILES = { "a", "b", "c", "d", "e", "f", "g", "h" }
local RANKS = { "1", "2", "3", "4", "5", "6", "7", "8" }

local function reversed(list)
	local result = {}
	for i = #list, 1, -1 do
		result[#result + 1] = list[i]
	end
	return result
end

local function buildSeat(model, origin, side, title)
	local white = side == "w"
	-- Білі сидять з боку +Z, чорні навпроти й розвернуті.
	local facing = CFrame.new(origin) * CFrame.Angles(0, if white then 0 else math.pi, 0)
	local distance = HALF + RIM + 4.6
	local main = if white then COLORS.whitePiece else COLORS.blackPiece
	local trim = if white then COLORS.whiteTrim else COLORS.blackTrim

	part(model, "SeatStep", Vector3.new(11, 0.7, 7), facing * CFrame.new(0, 0.35, distance), trim, Enum.Material.Marble)
	local podium =
		part(model, "Seat", Vector3.new(9.6, 0.7, 5.8), facing * CFrame.new(0, 1.05, distance), main, Enum.Material.Marble)

	local attachment = Instance.new("Attachment")
	attachment.Position = Vector3.new(0, 2.5, 0)
	attachment.Parent = podium

	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = title
	prompt.ActionText = "Play as " .. (if white then "White" else "Black")
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = attachment

	return { prompt = prompt, ground = facing * CFrame.new(0, 1.4, distance) }
end

local function buildBoard(parent, index, position, mode)
	local title = "Board " .. index .. " · " .. Config.MODE_NAMES[mode]
	local model = Instance.new("Model")
	model.Name = "Board" .. index
	local origin = position + Vector3.yAxis * TOP

	local width = (HALF + RIM + 5) * 2 -- місце для збитих фігур ліворуч і праворуч
	local depth = (HALF + RIM) * 2
	part(model, "Base", Vector3.new(width, TOP - 0.15, depth), CFrame.new(position + Vector3.yAxis * (TOP - 0.15) / 2), COLORS.frame, Enum.Material.Wood)

	local squares = Instance.new("Folder")
	squares.Name = "Squares"
	squares.Parent = model
	for sq = 1, 64 do
		local file, rank = (sq - 1) % 8, (sq - 1) // 8
		part(
			squares,
			tostring(sq),
			Vector3.new(SQUARE, 0.3, SQUARE),
			CFrame.new(origin + Config.squareOffset(sq) - Vector3.yAxis * 0.15),
			if (file + rank) % 2 == 0 then COLORS.darkSquare else COLORS.lightSquare,
			Enum.Material.Wood
		)
	end

	local edge = HALF + RIM / 2
	local lift = Vector3.yAxis * -0.08
	coordinateStrip(model, origin, Vector3.new(0, 0, edge) + lift, -Vector3.zAxis, false, FILES)
	coordinateStrip(model, origin, Vector3.new(0, 0, -edge) + lift, Vector3.zAxis, false, reversed(FILES))
	coordinateStrip(model, origin, Vector3.new(-edge, 0, 0) + lift, -Vector3.zAxis, true, reversed(RANKS))
	coordinateStrip(model, origin, Vector3.new(edge, 0, 0) + lift, Vector3.zAxis, true, RANKS)

	local seats = {
		w = buildSeat(model, position, "w", title),
		b = buildSeat(model, position, "b", title),
	}

	-- Табличка над дошкою
	local anchor = part(model, "SignAnchor", Vector3.one, CFrame.new(position + Vector3.yAxis * 15), COLORS.frame)
	anchor.Transparency = 1
	anchor.CanCollide = false
	anchor.CanQuery = false
	local sign = Instance.new("BillboardGui")
	sign.Name = "Sign"
	sign.Size = UDim2.fromScale(20, 5)
	sign.MaxDistance = 170
	sign.LightInfluence = 0
	sign.Parent = anchor
	local heading = label(sign, title, UDim2.fromScale(1, 0.5), Color3.new(1, 1, 1))
	heading.Name = "Title"
	local status = label(sign, "", UDim2.fromScale(1, 0.36), COLORS.frameText)
	status.Name = "Status"
	status.Position = UDim2.fromScale(0, 0.52)
	for _, text in ipairs({ heading, status }) do
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 2
		stroke.Color = Color3.fromRGB(30, 24, 20)
		stroke.Parent = text
	end

	model:SetAttribute("Origin", CFrame.new(origin))
	model:SetAttribute("Mode", mode)
	model.Parent = parent
	return { model = model, seats = seats, status = status, title = heading, index = index, mode = mode }
end

---------------------------------------------------------------------------
-- Оточення
---------------------------------------------------------------------------

local function buildTree(parent, position, scale)
	local trunk = Color3.fromRGB(105, 75, 52)
	local leaves = Color3.fromRGB(84 + math.random(-10, 14), 138 + math.random(-12, 12), 74)
	part(parent, "Trunk", Vector3.new(8, 1.8, 1.8) * scale, CFrame.new(position + Vector3.yAxis * 4 * scale) * CFrame.Angles(0, 0, math.pi / 2), trunk, Enum.Material.Wood, Enum.PartType.Cylinder)
	for _, blob in ipairs({ { 0, 10, 0, 9 }, { 2.6, 8.4, 1.4, 6.5 }, { -2.4, 8.8, -1.6, 6.5 }, { 0.4, 13, 0.6, 6 } }) do
		local leaf = part(parent, "Leaves", Vector3.one * blob[4] * scale, CFrame.new(position + Vector3.new(blob[1], blob[2], blob[3]) * scale), leaves, Enum.Material.Grass, Enum.PartType.Ball)
		leaf.CanCollide = false
	end
end

local function buildLamp(parent, position)
	local metal = Color3.fromRGB(52, 50, 56)
	part(parent, "LampPost", Vector3.new(9, 0.6, 0.6), CFrame.new(position + Vector3.yAxis * 4.5) * CFrame.Angles(0, 0, math.pi / 2), metal, Enum.Material.Metal, Enum.PartType.Cylinder)
	local bulb = part(parent, "Lamp", Vector3.one * 1.8, CFrame.new(position + Vector3.yAxis * 9.6), Color3.fromRGB(255, 226, 170), Enum.Material.Neon, Enum.PartType.Ball)
	local light = Instance.new("PointLight")
	light.Range = 26
	light.Brightness = 0.9
	light.Color = bulb.Color
	light.Parent = bulb
end

local function buildStatue(parent, piece, position, angle)
	part(parent, "Pedestal", Vector3.new(11, 2, 11), CFrame.new(position + Vector3.yAxis), Color3.fromRGB(196, 190, 180), Enum.Material.Marble)
	local statue = PieceBuilder.create(piece)
	statue.Name = "Statue"
	statue:ScaleTo(3)
	statue:PivotTo(CFrame.new(position + Vector3.yAxis * 2) * CFrame.Angles(0, angle, 0))
	for _, descendant in ipairs(statue:GetDescendants()) do
		if descendant:IsA("BasePart") then
			descendant.CanCollide = true
		end
	end
	statue.Parent = parent
end

local function buildScenery()
	local folder = Instance.new("Folder")
	folder.Name = "Scenery"

	local paving = Color3.fromRGB(205, 198, 186)
	part(folder, "Plaza", Vector3.new(0.3, 40, 40), CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, math.pi / 2), paving, Enum.Material.Cobblestone, Enum.PartType.Cylinder)
	part(folder, "Path", Vector3.new(13, 0.2, 190), CFrame.new(0, 0.06, 0), paving, Enum.Material.Cobblestone)
	part(folder, "Path", Vector3.new(190, 0.2, 13), CFrame.new(0, 0.04, 0), paving, Enum.Material.Cobblestone)

	buildStatue(folder, 6, Vector3.new(0, 0, -62), math.pi)
	buildStatue(folder, -6, Vector3.new(0, 0, 62), 0)
	buildStatue(folder, 2, Vector3.new(-84, 0, 0), -math.pi / 2)
	buildStatue(folder, -2, Vector3.new(84, 0, 0), math.pi / 2)

	for _, x in ipairs({ -11, 11 }) do
		for _, z in ipairs({ -70, -30, 30, 70 }) do
			buildLamp(folder, Vector3.new(x, 0, z))
		end
	end

	-- Дерева по краю, повз дошки й доріжки
	local random = Random.new(64)
	for i = 1, 44 do
		local angle = i / 44 * math.pi * 2
		local radius = 108 + random:NextNumber(-5, 14)
		buildTree(folder, Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius), random:NextNumber(0.9, 1.5))
	end

	-- Вказівник біля місця появи
	local board = part(folder, "Welcome", Vector3.new(17, 6, 0.6), CFrame.new(0, 6.5, -17), COLORS.frame, Enum.Material.Wood)
	for _, x in ipairs({ -7, 7 }) do
		part(folder, "Leg", Vector3.new(0.8, 4, 0.8), CFrame.new(x, 2, -17), COLORS.frame, Enum.Material.Wood)
	end
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 50
		gui.Parent = board
		label(gui, "TRAITOR CHESS", UDim2.fromScale(1, 0.5), COLORS.whiteTrim).Position = UDim2.fromScale(0, 0.06)
		label(gui, "Press Play or walk up to a board", UDim2.fromScale(0.9, 0.2), COLORS.frameText).Position = UDim2.fromScale(0.05, 0.56)
		label(gui, "Play with a friend or a bot", UDim2.fromScale(0.9, 0.16), COLORS.frameText).Position = UDim2.fromScale(0.05, 0.76)
	end

	folder.Parent = workspace
end

local function addToLighting(class, properties)
	local instance = Instance.new(class)
	for name, value in pairs(properties) do
		instance[name] = value
	end
	instance.Parent = Lighting
end

-- Тепле надвечір'я з м'якими тінями. Стиль світла (Realistic) записує у файл гри build.ps1.
local function setupLighting()
	Lighting.ClockTime = 15.3
	Lighting.Brightness = 2
	Lighting.Ambient = Color3.fromRGB(92, 84, 88)
	Lighting.OutdoorAmbient = Color3.fromRGB(126, 118, 128)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 214, 160)
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.5
	Lighting.ShadowSoftness = 0.35
	addToLighting("Atmosphere", {
		Density = 0.3,
		Color = Color3.fromRGB(222, 212, 206),
		Decay = Color3.fromRGB(150, 110, 96),
		Haze = 1.2,
		Glare = 0.2,
	})
	addToLighting("BloomEffect", { Intensity = 0.35, Size = 20, Threshold = 1.6 })
	addToLighting("SunRaysEffect", { Intensity = 0.05, Spread = 0.6 })
	addToLighting("ColorCorrectionEffect", { Contrast = 0.05, Saturation = 0.04, TintColor = Color3.fromRGB(255, 248, 238) })
end

function MapBuilder.build()
	setupLighting()
	buildScenery()

	local folder = Instance.new("Folder")
	folder.Name = "Boards"
	local sites = {}
	for index, board in ipairs(Config.BOARDS) do
		sites[index] = buildBoard(folder, index, board.position, board.mode)
	end
	folder.Parent = workspace
	return sites
end

return MapBuilder
