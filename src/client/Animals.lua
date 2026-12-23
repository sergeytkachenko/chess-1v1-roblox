-- Звірятка: боти (їжак, лис, вовк) і тренер (сова), а ще портрет суперника-людини.
-- Звірятко складене з округлих прямокутників у сітці 120 x 120, тож підлаштовується
-- під будь-який розмір і рухається без жодної картинки.

local HudMotions = require(script.Parent:WaitForChild("HudMotions"))
local Kit = require(script.Parent:WaitForChild("HudKit"))

local Animals = {}

local colors, make = Kit.colors, Kit.make
local GRID = 120

local FUR = {
	hedgehog = colors.furHedgehog,
	fox = colors.furFox,
	wolf = colors.furWolf,
	owl = colors.furOwl,
}

-- Настрій: який рот, куди дивляться очі, як стоять брови, вуха й голова.
-- mouth: smile, open, flat, sad, oh, talk. look: зсув зіниць. brow: поворот брів. lift: наскільки їх піднято.
local MOODS = {
	idle = { mouth = "smile" },
	thinking = { mouth = "flat", lookX = 2, lookY = -2.5, lift = 3 },
	happy = { mouth = "open", lift = 2 },
	sad = { mouth = "sad", brow = 14, ears = 20, turn = 3, drop = 3 },
	surprised = { mouth = "oh", lift = 4, wide = 1.2 },
	talking = { mouth = "talk" },
}

local function wave(t, period)
	return math.sin(t / period * 2 * math.pi)
end

-- Туди й назад за відрізок від a до b у межах повторюваного періоду.
local function beat(t, period, a, b)
	local phase = t % period
	return if phase > a and phase < b then math.sin((phase - a) / (b - a) * math.pi) else 0
end

-- size: сторона квадрата в пікселях. Повертає { frame, set(настрій), start(), stop() }.
function Animals.new(kind, size)
	local root = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(size, size) })
	local fur = FUR[kind]
	local shade = fur:Lerp(colors.ink, 0.38)
	local layer = 0

	-- Простір: рамка та зсув, який додається до координат сітки.
	local function oval(space, color, x, y, width, height, turn, round)
		layer += 1
		return make("Frame", {
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale((x + space.x) / GRID, (y + space.y) / GRID),
			Size = UDim2.fromScale(width / GRID, height / GRID),
			Rotation = turn or 0,
			ZIndex = layer,
			Parent = space.frame,
		}, { make("UICorner", { CornerRadius = UDim.new(round or 0.5, 0) }) })
	end
	-- Група, що повертається довкола точки (x, y): Roblox обертає рамку лише довкола її середини.
	local function group(space, x, y)
		layer += 1
		local frame = make("Frame", {
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale((x + space.x) / GRID, (y + space.y) / GRID),
			Size = UDim2.fromScale(1, 1),
			ZIndex = layer,
			Parent = space.frame,
		})
		return { frame = frame, x = GRID / 2 - x, y = GRID / 2 - y, homeX = x + space.x, homeY = y + space.y }
	end
	local function pose(part, turn, dx, dy)
		part.frame.Rotation = turn
		part.frame.Position = UDim2.fromScale((part.homeX + dx) / GRID, (part.homeY + dy) / GRID)
	end

	local base = { frame = root, x = 0, y = 0 }
	local owl = kind == "owl"

	-- Тулуб дихає: росте вгору від нижнього краю.
	local bodyWidth, bodyHeight = if owl then 66 else 60, if owl then 62 else 54
	local body = oval(base, fur, 60, 140, bodyWidth, bodyHeight)
	body.AnchorPoint = Vector2.new(0.5, 1)
	oval(base, colors.furCream, 60, 124, if owl then 40 else 30, 46)

	local head = group(base, 60, 88)
	local ears = {}
	local function ear(x, y, width, height, turn, round, inner)
		local side = if x < 60 then -1 else 1
		local part = group(head, x + side * -2, y + height / 2)
		oval(part, fur, x, y, width, height, turn, round)
		if inner then
			oval(part, shade, x, y + 2, width * 0.5, height * 0.55, turn, round)
		end
		part.side = side
		ears[#ears + 1] = part
	end

	local eyeY, eyeGap, mouthY, muzzle = 58, 14, 80, colors.furCream
	if kind == "fox" then
		ear(38, 30, 30, 30, 45, 0.18, true)
		ear(82, 30, 30, 30, 45, 0.18, true)
		oval(head, colors.furCream, 29, 70, 17, 17, 45, 0.15) -- білі щоки стирчать з-за голови
		oval(head, colors.furCream, 91, 70, 17, 17, 45, 0.15)
		oval(head, fur, 60, 60, 70, 56)
		oval(head, colors.furCream, 60, 74, 46, 26)
	elseif kind == "wolf" then
		ear(43, 31, 24, 24, 45, 0.12, true) -- гострі вуха, ближче одне до одного, ніж у лиса
		ear(77, 31, 24, 24, 45, 0.12, true)
		oval(head, fur, 27, 66, 16, 16, 45, 0.15) -- пухнасті щоки
		oval(head, fur, 93, 66, 16, 16, 45, 0.15)
		oval(head, fur, 60, 60, 66, 56)
		oval(head, colors.furCream, 60, 74, 40, 28)
	elseif kind == "hedgehog" then
		-- Голки: темна «шапка» з зубцями по краю, обличчя світле.
		for _, spot in ipairs({ { 25, 62 }, { 28, 46 }, { 37, 33 }, { 51, 26 }, { 69, 26 }, { 83, 33 }, { 92, 46 }, { 95, 62 } }) do
			oval(head, shade, spot[1], spot[2], 20, 20, 45, 0.12)
		end
		oval(head, shade, 60, 56, 70, 60)
		ear(38, 44, 14, 14, 0, 0.5)
		ear(82, 44, 14, 14, 0, 0.5)
		oval(head, fur, 60, 64, 60, 50)
		oval(head, colors.furCream, 60, 72, 42, 30)
		eyeY, eyeGap, mouthY = 60, 12, 82
	else
		ear(36, 32, 22, 22, 45, 0.15)
		ear(84, 32, 22, 22, 45, 0.15)
		oval(head, fur, 60, 56, 78, 62)
		oval(head, colors.furCream, 44, 56, 34, 34) -- світлі кола довкола очей
		oval(head, colors.furCream, 76, 56, 34, 34)
		eyeY, eyeGap = 56, 16
	end

	local eyes, brows = {}, {}
	local stern = if kind == "wolf" then 8 else 0 -- найсильніший бот дивиться спідлоба
	local eyeWidth, eyeHeight = if owl then 12 else 8, if owl then 12 else 10
	for index, side in ipairs({ -1, 1 }) do
		local x = 60 + side * eyeGap
		eyes[index] = { frame = oval(head, colors.ink, x, eyeY, eyeWidth, eyeHeight), x = x }
		eyes[index].shine = oval(head, colors.white, x + 1.5, eyeY - 2, 3, 3)
		brows[index] = {
			frame = oval(head, shade, x, eyeY - (if owl then 19 else 10), if owl then 16 else 12, if owl then 4 else 3, 0, 0.5),
			x = x,
			y = eyeY - (if owl then 19 else 10),
			side = side,
		}
	end

	-- Роти лежать один на одному, видно лише потрібний. Усмішка — темний овал, прикритий зверху світлим.
	local mouths = {}
	local beak
	if owl then
		beak = oval(head, colors.gold, 60, 70, 12, 12, 45, 0.2)
		-- Краватка-метелик: тренер має бути серйозний.
		oval(base, colors.gold, 51, 96, 11, 11, 45, 0.2)
		oval(base, colors.gold, 69, 96, 11, 11, 45, 0.2)
		oval(base, colors.ink, 60, 96, 7, 7)
	else
		oval(head, colors.ink, 60, if kind == "hedgehog" then 70 else 68, 10, 7)
		local function mouth(name, pieces)
			layer += 1
			local frame = make("Frame", {
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				ZIndex = layer,
				Visible = false,
				Parent = head.frame,
			})
			local space = { frame = frame, x = head.x, y = head.y }
			for _, piece in ipairs(pieces) do
				oval(space, piece[1], 60 + (piece[6] or 0), mouthY + piece[2], piece[3], piece[4], 0, piece[5])
			end
			mouths[name] = frame
		end
		mouth("smile", { { colors.ink, 0, 16, 10 }, { muzzle, -3, 18, 10 } })
		mouth("sad", { { colors.ink, -1, 16, 8 }, { muzzle, 1.5, 18, 7 } })
		mouth("flat", { { colors.ink, 0, 12, 2.5 } })
		mouth("open", { { colors.ink, 1, 16, 12 }, { colors.red, 4, 8, 5 } })
		mouth("oh", { { colors.ink, 1, 8, 9 } })
	end

	local mood, started = MOODS.idle, false
	local function draw(t)
		body.Size = UDim2.fromScale(bodyWidth / GRID, bodyHeight * (1 + 0.03 * (0.5 + 0.5 * wave(t, 3.6))) / GRID)

		-- Голова: кожен настрій рухає її по-своєму.
		local turn, dx, dy = mood.turn or 0, 0, mood.drop or 0
		local twitch = 0
		if mood == MOODS.idle then
			turn = 2 * wave(t, 6)
			twitch = beat(t, 5.2, 4.6, 5)
		elseif mood == MOODS.thinking then
			turn = -5.5 + 1.5 * wave(t, 2.8)
		elseif mood == MOODS.happy then
			turn, dy = 3 * wave(t, 0.9), -4 * beat(t, 0.9, 0, 0.9)
			twitch = beat(t, 1.8, 0.2, 0.6)
		elseif mood == MOODS.surprised then
			dy = -7 * beat(t, 1.6, 0, 0.4)
		elseif mood == MOODS.talking then
			dy = 1.5 * wave(t, 1.2)
		end
		pose(head, turn, dx, dy)
		for _, part in ipairs(ears) do
			local droop = (mood.ears or 0) * part.side
			pose(part, droop + (if part.side > 0 then -12 * twitch else 0), 0, 0)
		end

		-- Очі кліпають раз на кілька секунд.
		local closed = t % 4.4 > 4.25
		local wide = mood.wide or 1
		for _, eye in ipairs(eyes) do
			local x, y = eye.x + head.x + (mood.lookX or 0), eyeY + head.y + (mood.lookY or 0)
			eye.frame.Position = UDim2.fromScale(x / GRID, y / GRID)
			eye.frame.Size = UDim2.fromScale(eyeWidth * wide / GRID, (if closed then 1.5 else eyeHeight * wide) / GRID)
			eye.shine.Position = UDim2.fromScale((x + 1.5) / GRID, (y - 2) / GRID)
			eye.shine.Visible = not closed
		end
		for _, brow in ipairs(brows) do
			-- Коли звірятко думає, піднята лише одна брова.
			local lift = if mood == MOODS.thinking and brow.side < 0 then 0 else mood.lift or 0
			brow.frame.Position = UDim2.fromScale((brow.x + head.x) / GRID, (brow.y + head.y - lift) / GRID)
			-- Додатний нахил піднімає внутрішні кінці брів (сум), від'ємний опускає (суворий вовк).
			brow.frame.Rotation = ((mood.brow or 0) - stern) * brow.side
				+ (if mood == MOODS.thinking and brow.side > 0 then -8 else 0)
		end

		local shown = mood.mouth
		if shown == "talk" then
			shown = if math.floor(t / 0.18) % 2 == 0 then "open" else "flat"
		end
		for name, frame in pairs(mouths) do
			frame.Visible = name == shown
		end
		if beak then
			local open = if mood.mouth == "talk" and math.floor(t / 0.18) % 2 == 0 then 1.35 else 1
			beak.Size = UDim2.fromScale(12 / GRID, 12 * open / GRID)
		end
	end

	local animal = { frame = root }
	function animal.set(name)
		local wanted = MOODS[name] or MOODS.idle
		if wanted ~= mood then
			mood = wanted
			if started then
				animal.start()
			else
				draw(0)
			end
		end
	end
	-- Рухається лише те звірятко, яке зараз на екрані.
	function animal.start()
		started = true
		HudMotions.loop(animal, 3600, draw)
	end
	function animal.stop()
		started = false
		HudMotions.stop(animal)
	end
	draw(0)
	return animal
end

-- Квадратна рамка з обличчям: звірятко бота або портрет гравця з Roblox.
-- Повертає { frame, show(who, side), set(настрій), start(), stop() }.
-- who: { animal = "fox" } або { userId = 123 }; side: якими фігурами грає гравець (тло портрета —
-- клітинка протилежного кольору). Звірятка завжди на світлій клітинці: на темній руде й буре хутро губиться.
function Animals.face(size, properties)
	local frame = make("Frame", {
		BorderSizePixel = 0,
		BackgroundColor3 = colors.lightSquare,
		ClipsDescendants = true,
		Size = UDim2.fromOffset(size, size),
	}, { Kit.corner(if size > 60 then 8 else 6) })
	for name, value in pairs(properties or {}) do
		frame[name] = value
	end
	local portrait = make("ImageLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		Parent = frame,
	}, { Kit.corner(if size > 60 then 8 else 6) })

	local face = { frame = frame }
	local shown, animal, running = nil, nil, false
	function face.show(who, side)
		frame.BackgroundColor3 = if side == "w" and not who.animal then colors.darkSquare else colors.lightSquare
		local key = if who.animal then who.animal else "user" .. tostring(who.userId)
		if key == shown then
			return
		end
		shown = key
		if animal then
			animal.stop()
			animal.frame:Destroy()
			animal = nil
		end
		portrait.Visible = who.animal == nil
		if who.animal then
			animal = Animals.new(who.animal, size)
			animal.frame.Parent = frame
			if running then
				animal.start()
			end
		else
			portrait.Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(who.userId) .. "&w=150&h=150"
		end
	end
	function face.set(mood)
		if animal then
			animal.set(mood)
		end
	end
	function face.start()
		running = true
		if animal then
			animal.start()
		end
	end
	function face.stop()
		running = false
		if animal then
			animal.stop()
		end
	end
	return face
end

return Animals
