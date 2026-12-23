-- Цеглинки інтерфейсу: кольори, шрифти, написи, кнопки й маленькі 3D-фігури.
-- Розміри й кольори взято з макета вікон у Claude Design.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PieceBuilder = require(ReplicatedStorage.Shared.PieceBuilder)
local Easing = require(script.Parent:WaitForChild("Easing"))

local Kit = {}

local function rgb(hex)
	return Color3.fromRGB(hex // 65536, hex // 256 % 256, hex % 256)
end

Kit.colors = {
	ink = rgb(0x211B18),
	panel = rgb(0x302722),
	card = rgb(0x44382F),
	text = rgb(0xF6EEE0),
	muted = rgb(0xC9B9A6),
	gold = rgb(0xE2B45A),
	goldMuted = rgb(0x4A3713), -- дрібний текст на золотому
	white = rgb(0xFFFFFF),
	green = rgb(0x3F7D4B),
	red = rgb(0xA8392E),
	-- Фіолетовим позначено лише те, що стосується зрадника.
	violet = rgb(0x7D2DEB),
	violetEdge = rgb(0xB57BFF),
	violetDeep = rgb(0x35175F),
	violetDim = rgb(0x4D2A80),
	violetCard = rgb(0x7A4CC4),
	violetTrack = rgb(0x5A3A8A),
	lilac = rgb(0xD9BFFF),
	fallen = rgb(0x2A2320),
	lightSquare = rgb(0xF0D9B5),
	darkSquare = rgb(0xB07A4C),
	lowClock = rgb(0xFF9A85),
	lowClockOnGold = rgb(0x8A1F14),
	win = rgb(0x6B4D1C),
	lose = rgb(0x4A2624),
	draw = rgb(0x6F5D4A),
	-- Розбір партії: помилка (грубий промах — red, найкращий хід — green, неточність — muted).
	markMistake = rgb(0xD9772B),
	-- Звірятка: їжак, лис, вовк, сова й світле хутро.
	furHedgehog = rgb(0x8A6248),
	furFox = rgb(0xE0813A),
	furWolf = rgb(0x8D97A3),
	furOwl = rgb(0x9C6A3C),
	furCream = rgb(0xF6E6CB),
}
local colors = Kit.colors

-- TextSize у Roblox — це висота рядка, а в макеті — кегль, тож ratio переводить одне в інше.
local BODY = "rbxasset://fonts/families/TitilliumWeb.json"
local TITLE = "rbxasset://fonts/families/GrenzeGotisch.json"
local fonts = {
	regular = { face = Font.new(BODY, Enum.FontWeight.Regular), ratio = 1.52 },
	strong = { face = Font.new(BODY, Enum.FontWeight.SemiBold), ratio = 1.52 },
	bold = { face = Font.new(BODY, Enum.FontWeight.Bold), ratio = 1.52 },
	title = { face = Font.new(TITLE, Enum.FontWeight.Bold), ratio = 1.48 },
}

function Kit.make(class, properties, children)
	local instance = Instance.new(class)
	for name, value in pairs(properties) do
		if name ~= "Parent" then
			instance[name] = value
		end
	end
	for _, child in ipairs(children or {}) do
		child.Parent = instance
	end
	instance.Parent = properties.Parent
	return instance
end
local make = Kit.make

function Kit.corner(radius)
	return make("UICorner", { CornerRadius = UDim.new(0, radius) })
end

function Kit.padding(x, y)
	return make("UIPadding", {
		PaddingLeft = UDim.new(0, x),
		PaddingRight = UDim.new(0, x),
		PaddingTop = UDim.new(0, y),
		PaddingBottom = UDim.new(0, y),
	})
end

local function merge(defaults, properties)
	for name, value in pairs(properties or {}) do
		defaults[name] = value
	end
	return defaults
end

function Kit.face(font)
	return fonts[font].face
end

local function stacked(properties, layout, items)
	local children = { layout }
	for order, item in ipairs(items) do
		item.LayoutOrder = order
		children[#children + 1] = item
	end
	return make("Frame", merge({
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	}, properties), children)
end

-- Елементи один під одним; висота сама підлаштовується під вміст.
function Kit.column(gap, items, properties)
	return stacked(properties, make("UIListLayout", {
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
	}), items)
end

-- Те саме, але завширшки з найширший елемент.
function Kit.stack(gap, items)
	return stacked({ Size = UDim2.new(), AutomaticSize = Enum.AutomaticSize.XY }, make("UIListLayout", {
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}), items)
end

-- Елементи в ряд, вирівняні посередині; розмір підлаштовується під вміст.
function Kit.row(gap, items, properties)
	return stacked(merge({ Size = UDim2.new(), AutomaticSize = Enum.AutomaticSize.XY }, properties), make("UIListLayout", {
		Padding = UDim.new(0, gap),
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}), items)
end

-- Однакові клітинки: count у ряду, кожна заввишки height.
function Kit.grid(count, height, gap, items)
	-- Roblox відкидає частки пікселя, тож округлюємо самі: інакше остання клітинка не вміститься в ряд.
	local lost = math.ceil(gap * (count - 1) / count)
	return stacked(nil, make("UIGridLayout", {
		CellSize = UDim2.new(1 / count, -lost, 0, height),
		CellPadding = UDim2.fromOffset(gap, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}), items)
end

-- Напис на один рядок.
function Kit.label(font, size, color, caption, properties)
	return make("TextLabel", merge({
		BackgroundTransparency = 1,
		FontFace = fonts[font].face,
		TextSize = math.round(size * fonts[font].ratio),
		TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, 0, 0, math.round(size * 1.25)),
		Text = caption,
	}, properties))
end

-- Текст, що переноситься на нові рядки.
function Kit.paragraph(size, color, caption, properties)
	return Kit.label("regular", size, color, caption, merge({
		TextWrapped = true,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	}, properties))
end

-- Місце сталої висоти, у якому item може збільшуватися й зменшуватися, не зсуваючи сусідів.
-- Повертає ще й UIScale елемента. height: nil — місце займе всю клітинку сітки.
function Kit.springy(item, height)
	item.AnchorPoint, item.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	local scale = make("UIScale", { Scale = 1, Parent = item })
	return make("Frame", {
		BackgroundTransparency = 1,
		Size = if height then UDim2.new(1, 0, 0, height) else UDim2.fromScale(1, 1),
	}, { item }), scale
end

-- Блиск, що пробігає по кнопці. Повертає функцію від частки шляху 0..1.
function Kit.gleam(button)
	local gradient = make("UIGradient", {
		Rotation = 18,
		Offset = Vector2.new(-1, 0),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.44, 1),
			NumberSequenceKeypoint.new(0.47, 0.55),
			NumberSequenceKeypoint.new(0.53, 0.55),
			NumberSequenceKeypoint.new(0.56, 1),
			NumberSequenceKeypoint.new(1, 1),
		}),
	})
	make("Frame", {
		BackgroundColor3 = colors.white,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
		Parent = button,
	}, { Kit.corner(8), gradient })
	return function(p)
		gradient.Offset = Vector2.new(2 * p - 1, 0)
	end
end

-- style: { size, font, color } напису, якщо він незвичайний.
function Kit.button(caption, background, height, onClick, style)
	style = style or {}
	local font = fonts[style.font or "bold"]
	local instance = make("TextButton", {
		BackgroundColor3 = background,
		AutoButtonColor = true,
		FontFace = font.face,
		TextSize = math.round((style.size or 17) * font.ratio),
		TextColor3 = style.color or colors.text,
		Text = caption,
		Size = UDim2.new(1, 0, 0, height),
	}, { Kit.corner(8) })
	instance.Activated:Connect(onClick)
	return instance
end

---------------------------------------------------------------------------
-- 3D-фігури
---------------------------------------------------------------------------

local HEIGHTS = { 3.6, 4.6, 5.1, 4.2, 6.1, 6.6 } -- пішак, кінь, слон, тура, ферзь, король
local VIEW = Vector3.new(8.4, 3.4, -3.4).Unit -- збоку, щоб коня було видно в профіль
local FIELD_OF_VIEW = 20
local SPREAD = 2 * math.tan(math.rad(FIELD_OF_VIEW / 2))

function Kit.viewport(properties)
	return make("ViewportFrame", merge({
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Ambient = Color3.fromRGB(170, 165, 160),
		LightColor = Color3.new(1, 1, 1),
		LightDirection = Vector3.new(-1, -1.2, -0.4),
	}, properties))
end

-- Ставить камеру так, щоб у вікно вмістилася висота height навколо точки target.
local function aim(viewport, target, direction, height)
	local camera = Instance.new("Camera")
	camera.FieldOfView = FIELD_OF_VIEW
	camera.CFrame = CFrame.lookAt(target + direction * (height / SPREAD), target)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
end

-- tallest: під яку фігуру підібрати масштаб, щоб кілька фігур поруч були співмірні.
local function showPiece(viewport, piece, tallest)
	viewport:ClearAllChildren()
	local height = HEIGHTS[tallest or math.abs(piece)]
	PieceBuilder.create(piece).Parent = viewport
	aim(viewport, Vector3.new(0, height / 2, 0), VIEW, height + 1)
end

function Kit.piece(piece, properties, tallest)
	local viewport = Kit.viewport(properties)
	showPiece(viewport, piece, tallest)
	return viewport
end

-- Фігура на клітинці дошки: так і білу, і чорну добре видно на будь-якому тлі.
-- Повертає ще й функцію, що міняє фігуру.
function Kit.tile(piece, size, properties)
	local viewport = Kit.viewport({ Position = UDim2.fromOffset(2, 2), Size = UDim2.new(1, -4, 1, -4) })
	local tile = make("Frame", merge({
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(size, size),
	}, properties), { Kit.corner(6), viewport })
	local shown
	local function show(nextPiece)
		if nextPiece ~= shown then
			shown = nextPiece
			tile.BackgroundColor3 = if nextPiece > 0 then colors.darkSquare else colors.lightSquare
			showPiece(viewport, nextPiece)
		end
	end
	show(piece)
	return tile, show
end

-- Зрадник: ліва половина ще ворожа, права вже наша. piece — якою фігурою він стане.
-- Повертає ще й функцію, що міняє фігуру.
function Kit.split(piece, width, height, properties)
	local function half(x)
		local viewport = Kit.viewport({ Size = UDim2.fromScale(2, 1), Position = UDim2.fromScale(-2 * x, 0) })
		return make("Frame", {
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			Position = UDim2.fromScale(x, 0),
			Size = UDim2.fromScale(0.5, 1),
		}, { viewport }), viewport
	end
	local left, before = half(0)
	local right, after = half(0.5)
	local frame = make("Frame", merge({
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(width, height),
	}, properties), {
		left,
		right,
		make("Frame", {
			BackgroundColor3 = colors.violetEdge,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0.05),
			Size = UDim2.new(0, 2, 0.9, 0),
			ZIndex = 2,
		}),
	})
	local shown
	local function show(nextPiece)
		if nextPiece ~= shown then
			shown = nextPiece
			showPiece(before, -nextPiece)
			showPiece(after, nextPiece)
		end
	end
	show(piece)
	return frame, show
end

-- Два королі для вікна результату: ліворуч наш (color: 1 або -1), праворуч суперника; переможений лежить.
-- Повертає позу від секунд: переможений падає, переможець підстрибує, а після нічиєї обидва кивають.
function Kit.showKings(viewport, color, outcome)
	viewport:ClearAllChildren()
	local kings = {}
	local function king(piece, x, lean)
		local model = PieceBuilder.create(piece)
		model.Parent = viewport
		table.insert(kings, function(t)
			local height, angle = 0, 0
			if lean ~= 0 then
				local fall = Easing.bounce(Easing.part(t, 0.35, 1))
				height, angle = 1.4 * fall, 90 * lean * fall
			elseif outcome == "draw" then
				angle = 9 * math.sign(x) * Easing.hop(Easing.part(t, 0.5, 1))
			else
				height = 0.7 * Easing.hop(Easing.part(t, 0.75, 1.05))
			end
			model:PivotTo(CFrame.new(x, height, 0) * CFrame.Angles(0, 0, math.rad(angle)))
		end)
	end
	king(6 * color, if outcome == "lose" then -0.6 else -2, if outcome == "lose" then 1 else 0)
	king(-6 * color, if outcome == "win" then 0.6 else 2, if outcome == "win" then -1 else 0)
	local middle = if outcome == "win" then 1.9 elseif outcome == "lose" then -1.9 else 0
	aim(viewport, Vector3.new(middle, 3.1, 0), Vector3.new(0, 0.2, 0.98), 8.2)
	local function pose(t)
		for _, move in ipairs(kings) do
			move(t)
		end
	end
	pose(math.huge)
	return pose
end

return Kit
