-- Вікна гри: кнопка Play, пошук суперника, вибір зрадника, партія, сцена зради, результат,
-- перетворення пішака, повідомлення. Вікно розбору партії лежить окремо, у HudReview, а вибір часу — у HudTime.
-- Намальовані в Claude Design (сторінка «Вікна»). На телефоні вікна мають власну, компактну розкладку.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Animals = require(script.Parent:WaitForChild("Animals"))
local Easing = require(script.Parent:WaitForChild("Easing"))
local HudMotions = require(script.Parent:WaitForChild("HudMotions"))
local HudLesson = require(script.Parent:WaitForChild("HudLesson"))
local HudPuzzle = require(script.Parent:WaitForChild("HudPuzzle"))
local HudReview = require(script.Parent:WaitForChild("HudReview"))
local HudTime = require(script.Parent:WaitForChild("HudTime"))
local Kit = require(script.Parent:WaitForChild("HudKit"))

local Hud = {}
Hud.__index = Hud
for name, method in pairs(HudPuzzle) do
	Hud[name] = method
end
for name, method in pairs(HudReview) do
	Hud[name] = method
end
for name, method in pairs(HudTime) do
	Hud[name] = method
end
for name, method in pairs(HudLesson) do
	Hud[name] = method
end

local colors, make = Kit.colors, Kit.make
local PAWN, KNIGHT, BISHOP, ROOK, QUEEN, KING = 1, 2, 3, 4, 5, 6
local NAMES = { "Pawn", "Knight", "Bishop", "Rook", "Queen", "King" }
local COLOR_NAMES = { w = "White", b = "Black" }
local CENTER = Enum.TextXAlignment.Center
local part, sine, out, hop, overshoot = Easing.part, Easing.sine, Easing.out, Easing.hop, Easing.overshoot

-- Екран, нижчий за це, вважаємо телефоном.
local COMPACT_BELOW = 620
local WIDE = { compact = false, width = 332, pad = 16, gap = 12, margin = 24, card = 64 }
local COMPACT = { compact = true, width = 248, pad = 14, gap = 8, margin = 16, card = 52 }

local FLAT_KEY = { width = 48, height = 44, gap = 8 }

local function sign(side)
	return if side == "w" then 1 else -1
end

-- Коротке пояснення режиму для телефона: довге (Config.MODE_TEXTS) там не вміщається.
local MODE_NOTES = {
	traitor = "An enemy piece works for you!",
	classic = "No traitors. Just chess.",
}

-- handlers: play(mode, limit, increment), bot(level), choose(square), leave(), resign(), draw(), rematch(level), camera(), flat(), betray(),
-- mode(mode) — інший режим дошки, time(limit, increment) — інший час на партію, review() — відкрити розбір партії,
-- reviewJoin(), reviewDecline(), reviewStep(півхід), reviewLead(), reviewSolo(), reviewCall() — спільний розбір,
-- voice(репліка або nil) — озвучити тренера чи замовкнути; повертає тривалість репліки в секундах або nil, якщо голосу немає,
-- reserve(pixels, corner) — скільки місця праворуч займають вікна, щоб дошка стала лівіше, і який кут зайняла кнопка 2D.
function Hud.new(handlers)
	local self = setmetatable({
		handlers = handlers,
		clocks = { -1, -1, 0 },
		time = { limit = 0, increment = 0 },
		draft = { minutes = Config.CLOCK_SECONDS // 60, increment = Config.CLOCK_INCREMENT },
		faces = true, -- чи показувати обличчя суперника
		flat = false,
		voice = true, -- чи озвучувати тренера
	}, Hud)
	self.gui = make("ScreenGui", {
		Name = "ChessHud",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		-- Кнопки Roblox стоять ліворуч угорі, а наші вікна праворуч, тож верх екрана теж наш.
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		ClipToDeviceSafeArea = false, -- чорні смуги сцени мають сягати країв екрана й за вирізом камери
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	self.gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:fit()
	end)
	self:fit()
	return self
end

-- Підлаштовує вікна під екран. Перехід між телефоном і комп'ютером малює їх заново.
function Hud:fit()
	local screen = self.gui.AbsoluteSize
	local layout = if screen.Y < COMPACT_BELOW then COMPACT else WIDE
	if layout ~= self.layout then
		self.layout = layout
		self:build()
	end
	local scale = if layout.compact
		then math.clamp(screen.Y / 400, 0.75, 1.4)
		else math.clamp(screen.Y / 800, math.min(1, screen.Y / 640), 1.4)
	for _, item in ipairs(self.scales) do
		item.Scale = scale
	end

	local taken = layout.width * scale + layout.margin * 2
	self.boardMiddle = (screen.X - taken) / 2
	self.promotion.Position = UDim2.new(0, math.max(self.boardMiddle, 280 * scale + 8), 0.5, 0)
	self.call.Position = UDim2.new(0, self.boardMiddle, 1, -92 * scale) -- над повідомленнями
	-- Виріз камери праворуч теж не для дошки.
	local cutout = workspace.CurrentCamera.ViewportSize.X - self.gui.AbsolutePosition.X - screen.X
	self.flatKey.Position = UDim2.new(1, layout.margin - taken - FLAT_KEY.gap, 0, FLAT_KEY.gap)
	self.handlers.reserve(taken + math.max(0, cutout), FLAT_KEY.width * scale + FLAT_KEY.gap * 2)
end

function Hud:build()
	HudMotions.stopAll()
	HudMotions.instant = true -- гравець ці вікна вже бачив, тож удруге вони не виїжджають
	self.gui:ClearAllChildren()
	self.scales, self.rests = {}, {}
	self.animals = {} -- { face, group }: звірятка рухаються лише у відкритому вікні
	self.current, self.shownHint, self.inviting = nil, nil, nil
	self.timeKeys = {}
	self:buildHome()
	self.about, self.shownPicks, self.pickScales, self.shownMoves, self.shownKings, self.toastToken = nil, nil, nil, nil, nil, nil
	self.modeNote, self.facesShown = nil, nil
	self:buildWaiting()
	self:buildTime()
	self:buildPicking()
	self:buildMatch()
	self:buildResult()
	self:buildReview()
	self:buildPuzzle()
	self:buildFlatKey()
	self:buildCall()
	self:buildPromotion()
	self:buildScene()
	self:buildToast()
	if self.rendered then
		self:render(self.view)
		self:setClocks(self.clocks[1], self.clocks[2], self.clocks[3])
	end
	if self.scene then
		self:drawScene()
	end
	HudMotions.instant = false
end

---------------------------------------------------------------------------
-- Складові вікон
---------------------------------------------------------------------------

function Hud:addScale(frame)
	self.scales[#self.scales + 1] = make("UIScale", { Scale = 1, Parent = frame })
end

-- Вікно біля правого краю екрана.
function Hud:window(items, pad, properties, gap)
	local L = self.layout
	local settings = {
		BackgroundColor3 = colors.panel,
		BackgroundTransparency = 0,
		Active = true, -- щоб дотик по вікну не вибирав фігуру за ним
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -L.margin, 0.5, 0),
		Size = UDim2.fromOffset(L.width, 0),
		Visible = false,
		Parent = self.gui,
	}
	for name, value in pairs(properties or {}) do
		settings[name] = value
	end
	local window = Kit.column(gap or L.gap, items, settings)
	Kit.corner(14).Parent = window
	Kit.padding(pad, pad).Parent = window
	self:addScale(window)
	self.rests[window] = settings.Position
	return window
end

-- Смуга на всю ширину вікна, поверх його відступів. На телефоні — окрема картка.
function Hud:band(items)
	local L = self.layout
	local band = Kit.column(if L.compact then 10 else 12, items, {
		BackgroundColor3 = colors.violetDeep,
		BackgroundTransparency = 0,
		Size = UDim2.new(1, if L.compact then 0 else L.pad * 2, 0, 0),
	})
	if L.compact then
		Kit.corner(12).Parent = band
		Kit.padding(12, 12).Parent = band
	else
		Kit.padding(L.pad, 14).Parent = band
	end
	return band
end

-- Звірятко у вікні group (waiting, match, review) рухається, лише поки це вікно відкрите.
function Hud:keepAlive(face, group)
	self.animals[#self.animals + 1] = { face = face, group = group }
end

-- Картка суперника з обличчям: портрет гравця або звірятко бота, а поруч — що бот каже.
-- На телефоні обличчя стає на місце короля, а репліка — на місце підпису.
local function faceCard(L)
	local small = L.compact
	local height = if small then L.card else 112
	local size = if small then L.card - 8 else 96
	local inset = if small then 4 else 8
	local left = inset + size + 12
	local face = Animals.face(size, { Position = UDim2.fromOffset(inset, inset) })
	-- Кегль 16 і на комп'ютері: поруч із великим обличчям і годинником «Bot · Medium» більшим не вміщається.
	local name = Kit.label("bold", 16, colors.text, "", {
		Position = UDim2.fromOffset(left, if small then 4 else 10),
		Size = UDim2.new(1, -left - 86, 0, 24),
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local note = Kit.label("strong", if small then 14 else 15, colors.muted, "", {
		Position = UDim2.fromOffset(left, if small then 27 else 36),
		Size = UDim2.new(1, -left - 14, 0, 20),
	})
	local clock = Kit.label("bold", if small then 22 else 28, colors.text, "", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, if small then 0 else 4),
		Size = UDim2.fromOffset(72, if small then L.card else 40),
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local say = Kit.label("strong", 15, colors.text, "", {
		BackgroundColor3 = colors.ink,
		BackgroundTransparency = 0,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, left, 1, -10),
		Size = UDim2.fromOffset(0, 30),
		AutomaticSize = Enum.AutomaticSize.X,
		Visible = false,
	})
	Kit.corner(8).Parent = say
	Kit.padding(10, 0).Parent = say
	local frame = make("Frame", {
		BackgroundColor3 = colors.card,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, height),
	}, { Kit.corner(8), face.frame, name, note, clock, say })
	return {
		frame = frame,
		face = face,
		showKing = function() end,
		name = name,
		note = note,
		clock = clock,
		say = if small then nil else say,
	}
end

local function playerCard(L)
	local size = L.card - 14
	local left = size + 19
	local tile, showKing = Kit.tile(KING, size, { Position = UDim2.fromOffset(7, 7) })
	local name = Kit.label("bold", if L.compact then 16 else 18, colors.text, "", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, left, 0.5, 3),
		Size = UDim2.new(1, -left - 90, 0, 24),
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local note = Kit.label("strong", if L.compact then 14 else 15, colors.muted, "", {
		Position = UDim2.new(0, left, 0.5, 1),
		Size = UDim2.new(1, -left - 14, 0, 20),
	})
	local clock = Kit.label("bold", if L.compact then 22 else 28, colors.text, "", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 0),
		Size = UDim2.new(0, 76, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local frame = make("Frame", {
		BackgroundColor3 = colors.card,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, L.card),
	}, { Kit.corner(8), tile, name, note, clock })
	return { frame = frame, showKing = showKing, name = name, note = note, clock = clock }
end

-- Смужка часу з числом секунд.
local function timer()
	local bar = make("Frame", {
		BackgroundColor3 = colors.text,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
	}, { Kit.corner(5) })
	local seconds = Kit.label("bold", 22, colors.text, "", {
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local track = make("Frame", {
		BackgroundColor3 = colors.violetTrack,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.new(1, -60, 0, 10),
	}, { Kit.corner(5), bar })
	local frame = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 24) }, { track, seconds })
	return { frame = frame, bar = bar, seconds = seconds }
end

local function sideBySide(height, left, right, rightWidth)
	left.Size = UDim2.new(1, -rightWidth - 8, 1, 0)
	right.AnchorPoint, right.Position = Vector2.new(1, 0), UDim2.fromScale(1, 0)
	right.Size = UDim2.new(0, rightWidth, 1, 0)
	return make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, height) }, { left, right })
end

---------------------------------------------------------------------------
-- Вікна
---------------------------------------------------------------------------

-- Гравець не за дошкою: одна велика кнопка внизу, між джойстиком і стрибком.
function Hud:buildHome()
	local small = self.layout.compact
	local height = if small then 56 else 68
	local play = Kit.button("Play", colors.gold, height, function()
		HudMotions.play("play", 0.25, function(t)
			self.playScale.Scale = 1 - 0.08 * hop(t / 0.25)
		end, function()
			self:invite()
		end)
		self.handlers.play("traitor", self.time.limit, self.time.increment)
	end, {
		font = "title",
		size = if small then 34 else 42,
		color = colors.ink,
	})
	self.playGleam = Kit.gleam(play)
	local place
	place, self.playScale = Kit.springy(play, height)
	local keyHeight = if small then 44 else 48
	local classic = Kit.button("Classic chess", colors.card, keyHeight, function()
		self.handlers.play("classic", self.time.limit, self.time.increment)
	end, { size = if small then 16 else 18 })
	self.home = self:window({
		place,
		Kit.label("strong", if small then 14 else 16, colors.lilac, "One of their pieces works for you!", {
			TextXAlignment = CENTER,
		}),
		self:lessonKey(keyHeight),
		sideBySide(keyHeight, classic, self:timeKey(keyHeight, if small then 14 else 15), if small then 104 else 118),
		Kit.button("Puzzles", colors.card, keyHeight, self.handlers.puzzles, { size = if small then 17 else 19 }),
	}, 12, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, if small then -10 else -24),
		Size = UDim2.fromOffset(if small then 270 else 300, 0),
	}, 6)
end

function Hud:buildFlatKey()
	self.flatKey = Kit.button("", colors.panel, FLAT_KEY.height, function() self.handlers.flat() end, { size = 18 })
	self.flatKey.Name = "FlatKey"
	self.flatKey.AnchorPoint = Vector2.new(1, 0)
	self.flatKey.Size = UDim2.fromOffset(FLAT_KEY.width, FLAT_KEY.height)
	self.flatKey.Visible = false
	self.flatKey.Parent = self.gui
	self:addScale(self.flatKey)
	self:setFlat(self.flat)
end

function Hud:setFlat(flat)
	self.flat = flat
	self.flatKey.Text = if flat then "3D" else "2D"
end

function Hud:buildWaiting()
	local L, handlers = self.layout, self.handlers
	local small = L.compact
	local function bot(name, note, level)
		local height = if small then 52 else 56
		local left = height + 6
		local card = Kit.button("", colors.card, height, function() handlers.bot(level) end)
		local face = Animals.face(height - 12, { Position = UDim2.fromOffset(6, 6), Parent = card })
		face.show({ animal = Config.BOT_ANIMALS[level] }, "b")
		self:keepAlive(face, "waiting")
		Kit.label("bold", if small then 18 else 20, colors.text, name, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, left, 0.5, 3),
			Size = UDim2.new(1, -left, 0, 26),
			Parent = card,
		})
		Kit.label("regular", if small then 15 else 16, colors.muted, note, {
			Position = UDim2.new(0, left, 0.5, 2),
			Size = UDim2.new(1, -left, 0, 20),
			Parent = card,
		})
		return card
	end

	-- Перемикач режиму: хто втомився від зрадників, грає звичайні шахи.
	self.modeKeys = {}
	local segmentHeight = if small then 36 else 40
	local function segment(mode)
		local key = Kit.button(Config.MODE_NAMES[mode], colors.ink, segmentHeight, function() handlers.mode(mode) end, { size = 16 })
		self.modeKeys[mode] = key
		return key
	end
	local switch = Kit.column(0, { Kit.grid(2, segmentHeight, 4, { segment("traitor"), segment("classic") }) }, {
		BackgroundColor3 = colors.ink,
		BackgroundTransparency = 0,
	})
	Kit.corner(10).Parent = switch
	Kit.padding(4, 4).Parent = switch

	local items = {
		Kit.label("title", if small then 28 else 36, colors.gold, "Find an opponent"),
		switch,
	}
	local leave = Kit.button(if small then "Leave" else "Leave the board", colors.card, 48, handlers.leave)
	local keys
	if small then
		keys = sideBySide(48, leave, self:timeKey(48, 15), 132)
		self.modeNote = Kit.label("strong", 14, colors.muted, "", { TextXAlignment = CENTER })
		items[#items + 1] = self.modeNote
	else
		items[#items + 1] = self:timeKey(44, 17)
		local function about(art, color, text)
			return self:band({
				make("Frame", {
					BackgroundTransparency = 1,
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
				}, {
					art,
					Kit.paragraph(16, color, text, { RichText = true, Position = UDim2.fromOffset(60, 0), Size = UDim2.new(1, -60, 0, 0) }),
				}),
			})
		end
		self.about = about(Kit.split(KNIGHT, 48, 74, {}), colors.lilac, Config.MODE_TEXTS.traitor)
		-- Звичайні шахи: два королі, жодного фіолетового.
		local kings = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(48, 64) }, {
			(Kit.tile(KING, 32, {})),
			(Kit.tile(-KING, 32, { Position = UDim2.fromOffset(16, 30) })),
		})
		self.aboutClassic = about(kings, colors.text, Config.MODE_TEXTS.classic)
		self.aboutClassic.BackgroundColor3 = colors.card
		items[#items + 1] = self.about
		items[#items + 1] = self.aboutClassic
		items[#items + 1] = Kit.paragraph(16, colors.muted, "Wait for a friend, or play a bot:")
		keys = sideBySide(48, leave, Kit.button("View", colors.card, 48, handlers.camera), 96)
	end
	for _, card in ipairs({
		bot("Easy bot", "Makes mistakes", "easy"),
		bot("Medium bot", "Thinks ahead", "medium"),
		bot("Hard bot", "Plays to win", "hard"),
		keys,
	}) do
		items[#items + 1] = card
	end
	self.waiting = self:window(items, L.pad)
end

function Hud:renderMode(mode)
	for name, key in pairs(self.modeKeys) do
		local chosen, traitor = name == mode, name == "traitor"
		key.BackgroundColor3 = if not chosen then colors.ink elseif traitor then colors.violet else colors.gold
		key.TextColor3 = if not chosen then colors.muted elseif traitor then colors.white else colors.ink
	end
	if self.about then
		self.about.Visible, self.aboutClassic.Visible = mode == "traitor", mode ~= "traitor"
	end
	if self.modeNote then
		self.modeNote.Text = MODE_NOTES[mode] or ""
	end
end

function Hud:buildPicking()
	local L, handlers = self.layout, self.handlers
	local small = L.compact
	local fromMove = Config.TRAITOR.fromMove
	local violet = { BackgroundColor3 = colors.violetDeep }

	-- Спершу вибираємо самі...
	self.pickTimer = timer()
	self.picks = Kit.grid(2, if small then 88 else 124, 8, {})
	local title = Kit.label("title", if small then 30 else 40, colors.white, "Pick your traitor")
	if small then
		self.picking = self:window({
			title,
			self.pickTimer.frame,
			self.picks,
			Kit.paragraph(15, colors.lilac, "Tap one. From move " .. fromMove .. " it can join your side!"),
		}, L.pad, violet)
	else
		self.picking = self:window({
			title,
			self.pickTimer.frame,
			Kit.paragraph(17, colors.lilac, "Tap an enemy knight or bishop here or on the board. It will secretly work for you."),
			self.picks,
			Kit.paragraph(16, colors.lilac,
				"From move " .. fromMove .. " on, it can switch to your side once. Your opponent can't see your pick."),
			Kit.button("Leave the board", colors.violetDim, 48, handlers.leave),
		}, L.pad, violet)
	end

	-- ...а тоді чекаємо, поки вибере суперник.
	self.pickedTimer = timer()
	local art, showArt = Kit.split(KNIGHT, 70, 108, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0) })
	self.showPicked = showArt
	self.pickedText = Kit.paragraph(if small then 15 else 17, colors.lilac, "")
	self.picked = self:window({
		Kit.label("title", if small then 30 else 40, colors.white, "Traitor hired"),
		make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 108) }, { art }),
		self.pickedText,
		self.pickedTimer.frame,
		Kit.button("Leave the board", colors.violetDim, 48, handlers.leave),
	}, L.pad, violet)
end

-- Усе про мого зрадника: хто він, чи вже може зрадити і чому ні.
function Hud:buildTraitor()
	local small = self.layout.compact
	local height = if small then 50 else 72
	local width = math.round(height * 0.64)
	local left = width + 12
	local art, showArt = Kit.split(KNIGHT, width, height)
	local lost, showLost = Kit.tile(KNIGHT, width, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5) })
	local title = Kit.label("bold", if small then 17 else 19, colors.text, "", {
		Position = UDim2.fromOffset(left, 2),
		Size = UDim2.new(1, -left, 0, 22),
	})
	local note = Kit.paragraph(if small then 14 else 16, colors.lilac, "", {
		Position = UDim2.fromOffset(left, 24),
		Size = UDim2.new(1, -left, 0, 0),
	})
	local header = make("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, height),
		AutomaticSize = Enum.AutomaticSize.Y,
	}, { art, lost, title, note })

	local dots = {}
	for i = 1, Config.TRAITOR.fromMove do
		dots[i] = make("Frame", { BorderSizePixel = 0 }, { Kit.corner(4) })
	end
	local steps = Kit.grid(#dots, 8, 5, dots)

	local actionHeight = if small then 50 else 56
	local action = Kit.button("Betray!", colors.violet, actionHeight, function()
		HudMotions.play("betray", 0.25, function(t)
			self:poseBetray(0, hop(t / 0.25))
		end)
		self.handlers.betray()
	end, {
		font = "title",
		size = if small then 28 else 32,
		color = colors.white,
	})
	local edge = make("UIStroke", {
		Color = colors.violetEdge,
		Thickness = 2,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = action,
	})
	local actionPlace, actionScale = Kit.springy(action, actionHeight)
	local reason = Kit.label("bold", 16, colors.text, "", {
		BackgroundColor3 = colors.violetDim,
		BackgroundTransparency = 0,
		Size = UDim2.new(1, 0, 0, 38),
		TextXAlignment = CENTER,
	})
	Kit.corner(8).Parent = reason

	self.traitor = {
		frame = self:band({ header, steps, actionPlace, reason }),
		art = art,
		showArt = showArt,
		lost = lost,
		showLost = showLost,
		title = title,
		note = note,
		steps = steps,
		dots = dots,
		action = actionPlace,
		actionScale = actionScale,
		edge = edge,
		reason = reason,
	}
end

-- Коротка підказка саме тоді, коли вона потрібна.
function Hud:buildHint()
	self.hintText = Kit.paragraph(if self.layout.compact then 15 else 17, colors.ink, "", {
		FontFace = Kit.face("bold"),
		TextXAlignment = CENTER,
	})
	self.hintCard = Kit.column(0, { self.hintText }, { BackgroundColor3 = colors.lilac, BackgroundTransparency = 0 })
	Kit.corner(8).Parent = self.hintCard
	Kit.padding(10, 8).Parent = self.hintCard
	self.hint, self.hintScale = Kit.springy(self.hintCard, 0)
	self.hint.Visible, self.hintShare = false, 0
	self.hintCard:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:fitHint()
	end)
end

-- Місце під підказку: частка hintShare від висоти картки.
function Hud:fitHint()
	local height = self.hintCard.AbsoluteSize.Y / (self.hintScale.Scale * self.scales[1].Scale)
	self.hint.Size = UDim2.new(1, 0, 0, height * self.hintShare)
end

-- share: 0 — підказки немає, 1 — розгорнута. Список ходів стискається, щоб дати їй місце.
function Hud:poseHint(share, size)
	self.hintShare, self.hintScale.Scale = math.clamp(share, 0, 1), size
	self.hint.Visible = share > 0 or self.shownHint ~= nil
	self.hint.ClipsDescendants = share < 1
	self:fitHint()
	if self.moves then
		-- Велика картка з обличчям суперника забирає в списку ходів частину місця.
		local tall, shrink = if self.facesShown then 106 else 154, if self.facesShown then 30 else 62
		self.moves.Size = UDim2.new(1, 0, 0, math.round(tall - shrink * self.hintShare))
		self.moveScroll.CanvasPosition = Vector2.new(0, self.moveScroll.AbsoluteCanvasSize.Y) -- останні ходи лишаються на видноті
	end
end

function Hud:buildMoves()
	self.moveRows, self.moveCells = Kit.column(0, {}), {}
	self.moveScroll = make("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 30),
		Size = UDim2.new(1, 0, 1, -30),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = colors.muted,
	}, { self.moveRows })
	local function head(caption, x)
		return Kit.label("strong", 14, colors.muted, caption, {
			Position = UDim2.new(x, 10, 0, 0),
			Size = UDim2.new(0.2, 0, 0, 30),
		})
	end
	self.moves = make("Frame", {
		BackgroundColor3 = colors.ink,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 154),
	}, { Kit.corner(8), head("Move", 0), head("White", 0.2), head("Black", 0.6), self.moveScroll })
end

function Hud:buildMatch()
	local L, handlers = self.layout, self.handlers
	self.opponent, self.me = playerCard(L), playerCard(L)
	self.opponentFace = faceCard(L)
	self:keepAlive(self.opponentFace.face, "match")
	self:buildTraitor()
	self:buildHint()
	self:buildLesson()

	local function key(caption, onClick)
		return Kit.button(caption, colors.card, 48, onClick, { size = if L.compact then 13 else 15 })
	end
	local function resign()
		self.asking = "resign"
		self:showKeys()
	end
	-- «Faces: on / off»: кому чуже обличчя заважає, той лишає звичайну картку з королем.
	self.faceKeys = {}
	local function facesKey()
		local button = key("", function()
			self.faces = not self.faces
			self:render(self.view)
		end)
		button.TextWrapped = true
		self.faceKeys[#self.faceKeys + 1] = button
		return button
	end
	self.keys = Kit.grid(4, 48, 8, {
		key("Draw", handlers.draw),
		key("Resign", resign),
		key("View", handlers.camera),
		facesKey(),
	})

	self.lessonKeys = Kit.grid(3, 48, 8, {
		key("Draw", handlers.draw),
		key("Resign", resign),
		key("View", handlers.camera),
	})

	-- Нічию запропоновано: вдруге не запропонуєш, а решта кнопок працює.
	local pending = Kit.label("bold", 16, colors.muted, "Draw offered, waiting…", {
		BackgroundColor3 = colors.ink,
		BackgroundTransparency = 0,
		Size = UDim2.new(1, 0, 0, 40),
		TextXAlignment = CENTER,
	})
	Kit.corner(8).Parent = pending
	self.pendingKeys = Kit.column(8, {
		pending,
		Kit.grid(3, 48, 8, { key("Resign", resign), key("View", handlers.camera), facesKey() }),
	})

	self.askTitle = Kit.label("bold", 20, colors.text, "")
	self.askNote = Kit.paragraph(16, colors.muted, "")
	self.askYes = Kit.button("", colors.green, 48, function() self:answer(true) end, { color = colors.white })
	local no = Kit.button("Play on", colors.card, 48, function() self:answer(false) end)
	self.question = Kit.column(8, { self.askTitle, self.askNote, Kit.grid(2, 48, 8, { self.askYes, no }) })

	if L.compact then
		-- Панелі тут немає, тож запитанню потрібна власна картка.
		self.question.BackgroundColor3, self.question.BackgroundTransparency = colors.panel, 0
		Kit.corner(12).Parent = self.question
		Kit.padding(12, 12).Parent = self.question
		self.match = self:window({
			self.opponent.frame,
			self.opponentFace.frame,
			self.lesson,
			self.hint,
			self.traitor.frame,
			self.me.frame,
			self.keys,
			self.lessonKeys,
			self.pendingKeys,
			self.question,
		}, 0, { BackgroundTransparency = 1 })
	else
		self:buildMoves()
		self.match = self:window({
			self.opponent.frame,
			self.opponentFace.frame,
			self.lesson,
			self.moves,
			self.hint,
			self.traitor.frame,
			self.me.frame,
			self.keys,
			self.lessonKeys,
			self.pendingKeys,
			self.question,
		}, L.pad)
	end
end

-- Рядок «хто був зрадником»: фігура, хто вона й що з нею сталося.
local function revealCard(L)
	local size = if L.compact then 34 else 42
	local left = size + 16
	local tile, showPiece = Kit.tile(KNIGHT, size, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(6 + size / 2, 6 + size / 2),
	})
	local riddle = Kit.label("title", size - 8, colors.violet, "?", {
		BackgroundColor3 = colors.lilac,
		BackgroundTransparency = 0,
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = CENTER,
		ZIndex = 2,
		Parent = tile,
	})
	Kit.corner(6).Parent = riddle
	local title = Kit.label("bold", if L.compact then 14 else 16, colors.white, "", {
		Position = UDim2.fromOffset(left, 5),
		Size = UDim2.new(1, -left - 6, 0, 20),
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local note = Kit.label("regular", if L.compact then 13 else 15, colors.lilac, "", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, left, 1, -5),
		Size = UDim2.new(1, -left - 6, 0, 18),
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local face = make("Frame", {
		BackgroundColor3 = colors.violetDeep,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, size + 12),
	}, { Kit.corner(8), tile, title, note })
	local frame, scale = Kit.springy(face, size + 12)

	local card = { frame = frame, showPiece = showPiece, turned = 1, riddle = "", name = "", fate = "" }
	-- p: 0 — картка ще зі знаком «?», 1 — уже перевернута.
	function card.turn(p)
		card.turned = p
		local secret, flash = p < 0.5, hop(p)
		tile.Size = UDim2.fromOffset(math.max(1, math.round(size * math.abs(math.cos(p * math.pi)))), size)
		riddle.Visible = secret
		title.Text, note.Text = if secret then card.riddle else card.name, if secret then "" else card.fate
		title.Position = if secret then UDim2.new(0, left, 0.5, -10) else UDim2.fromOffset(left, 5)
		face.BackgroundColor3 = colors.violetDeep:Lerp(colors.violetEdge, 0.7 * flash)
		scale.Scale = 1 + 0.04 * flash
	end
	return card
end

-- Результат стає на місце панелі партії, щоб було видно останню позицію на дошці.
function Hud:buildResult()
	local L, handlers = self.layout, self.handlers
	local small = L.compact
	self.kings = Kit.viewport({ ZIndex = 2 })
	-- Заокруглені лише верхні кути, тому нижні закриває пряма смужка.
	self.pictureBase = make("Frame", {
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 14),
	})
	self.picture = make("Frame", {
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, if small then 104 else 168),
	}, { Kit.corner(14), self.pictureBase, self.kings })

	local squares = {}
	for i = 1, 8 do
		squares[i] = make("Frame", {
			BackgroundColor3 = if i % 2 == 1 then colors.darkSquare else colors.lightSquare,
			BorderSizePixel = 0,
		})
	end
	self.resultTitle = Kit.label("title", if small then 40 else 56, colors.gold, "", { TextXAlignment = CENTER })
	self.resultText = Kit.paragraph(if small then 16 else 18, colors.text, "", { TextXAlignment = CENTER })
	self.myTraitor, self.theirTraitor = revealCard(L), revealCard(L)
	self.highlight = Kit.label("strong", if small then 14 else 16, colors.gold, "", { TextXAlignment = CENTER })
	self.onlyLeave = Kit.button("Leave the board", colors.card, 48, handlers.leave)
	-- Розбір з тренером; якщо в партії не зроблено жодного ходу, розбирати нічого.
	-- На телефоні кнопка стоїть поруч із «Play again»: ще один рядок там не вміщається.
	self.reviewKey = Kit.button(if small then "Review" else "Review the game", colors.card, 48, handlers.review, {
		size = if small then 16 else 17,
	})
	local again = Kit.button("Play again", colors.gold, if small then 48 else 52, function() handlers.rematch() end, {
		size = if small then 17 else 19,
		color = colors.ink,
	})
	self.againRow = if small then Kit.grid(2, 48, 8, { again, self.reviewKey }) else nil
	-- Після поразки від бота пропонуємо слабшого.
	self.easierKeys = Kit.grid(2, 48, 8, {
		Kit.button("Easier bot", colors.card, 48, function() handlers.rematch(self.view.easier) end, { size = 16 }),
		Kit.button("Leave", colors.card, 48, handlers.leave, { size = 16 }),
	})
	local titlePlace, highlightPlace
	titlePlace, self.titleScale = Kit.springy(self.resultTitle, if small then 50 else 70)
	highlightPlace, self.highlightScale = Kit.springy(self.highlight, if small then 18 else 20)
	local items = { titlePlace, self.resultText, self.myTraitor.frame, self.theirTraitor.frame, highlightPlace }
	for _, item in ipairs(if small then { self.againRow } else { again, self.reviewKey }) do
		items[#items + 1] = item
	end
	items[#items + 1] = self.onlyLeave
	items[#items + 1] = self.easierKeys
	local body = Kit.column(if small then 6 else 10, items)
	Kit.padding(if small then 14 else 20, if small then 10 else 16).Parent = body
	self.result = self:window({ self.picture, Kit.grid(8, if small then 10 else 14, 0, squares), body }, 0, nil, 0)
end

-- Суперник уже дивиться партію з тренером і кличе до себе. Картка стоїть під дошкою,
-- тож вона однакова і у вікні результату, і у власному розборі.
function Hud:buildCall()
	local handlers = self.handlers
	self.callNote = Kit.paragraph(15, colors.muted, "", { TextXAlignment = CENTER })
	self.call = self:window({
		Kit.label("bold", 18, colors.text, "Review together?", { TextXAlignment = CENTER }),
		self.callNote,
		Kit.grid(2, 44, 8, {
			Kit.button("Join", colors.green, 44, handlers.reviewJoin, { color = colors.white }),
			Kit.button("Not now", colors.card, 44, handlers.reviewDecline),
		}),
	}, 12, { AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(280, 0), ZIndex = 4 }, 8)
end

function Hud:buildPromotion()
	self.promotionRow = Kit.grid(4, 178, 10, {})
	self.promotion = self:window({
		Kit.label("title", 38, colors.gold, "Promote your pawn", { TextXAlignment = CENTER }),
		self.promotionRow,
	}, 22, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(560, 0), ZIndex = 5 }, 16)
end

-- Сцена зради: чорні смуги, як у кіно, і напис, зрозумілий без звуку.
function Hud:buildScene()
	local small = self.layout.compact
	local function bar(height, y)
		return make("Frame", {
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.15,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, y),
			Position = UDim2.fromScale(0.5, y),
			Size = UDim2.new(1, 400, height, 0), -- ширше за екран, щоб закрити й виріз камери
			Visible = false,
			ZIndex = 7,
			Parent = self.gui,
		})
	end
	self.sceneTop, self.sceneBottom = bar(0.1, 0), bar(0.27, 1)
	self.sceneSetup = Kit.label("strong", if small then 20 else 28, colors.lilac, "", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		TextXAlignment = CENTER,
		Parent = self.sceneBottom,
	})
	self.sceneArt = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(if small then 46 else 70, if small then 72 else 108) })
	self.sceneTitle = Kit.label("title", if small then 42 else 64, colors.white, "", { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, if small then 50 else 76) })
	self.sceneText = Kit.label("bold", if small then 17 else 24, colors.lilac, "", { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, if small then 22 else 30) })
	self.sceneReveal = Kit.row(if small then 14 else 22, {
		self.sceneArt,
		Kit.stack(0, { self.sceneTitle, self.sceneText }),
	}, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Visible = false,
		Parent = self.sceneBottom,
	})
	self:addScale(self.sceneReveal)
	self.sceneScale = self.scales[#self.scales]
end

-- share: 0 — чорні смуги за краєм екрана, 1 — на місці.
function Hud:poseBars(share)
	self.sceneTop.Position = UDim2.fromScale(0.5, -0.1 * (1 - share))
	self.sceneBottom.Position = UDim2.fromScale(0.5, 1 + 0.27 * (1 - share))
end

function Hud:drawScene()
	local scene = self.scene
	for _, bar in ipairs({ self.sceneTop, self.sceneBottom }) do
		bar.Visible = scene ~= nil
	end
	if not scene then
		return
	end
	self.sceneSetup.Text, self.sceneSetup.Visible = scene.setup, not scene.revealed
	self.sceneReveal.Visible = scene.revealed
	self.sceneTitle.Text, self.sceneText.Text = scene.title, scene.text
	self.sceneTitle.TextColor3 = if scene.ours then colors.gold else colors.white
	self.sceneArt:ClearAllChildren()
	local size = self.sceneArt.Size
	Kit.split(scene.piece, size.X.Offset, size.Y.Offset, { Parent = self.sceneArt })
end

-- scene: { setup — перший напис, ours — зрадник працював на нас, title, text — напис після розкриття, piece — ким став зрадник,
-- reveal — через скільки секунд розкриття }. Решту вікон сховано до hideScene.
function Hud:showScene(scene)
	self.scene = scene
	scene.revealed = false
	self:drawScene()
	HudMotions.play("scene", 0.35, function(t)
		self:poseBars(out(part(t, 0, 0.25)))
		self.sceneSetup.TextTransparency = 1 - part(t, 0.15, 0.35)
	end)
	self:render(self.view)
	task.delay(scene.reveal, function()
		if self.scene == scene then
			scene.revealed = true
			self:drawScene()
			local full = self.sceneScale.Scale
			HudMotions.play("scene", 0.22, function(t) -- напис «б'є» разом із фігурою
				self.sceneScale.Scale = full * (1.3 - 0.3 * overshoot(t / 0.22))
			end)
		end
	end)
end

function Hud:hideScene()
	if self.scene then
		self.scene = nil
		self.sceneSetup.Visible, self.sceneReveal.Visible = false, false
		HudMotions.play("scene", 0.2, function(t)
			self:poseBars(1 - t / 0.2)
		end, function()
			self:drawScene()
		end)
		self:render(self.view)
	end
end

function Hud:buildToast()
	self.toastArt = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(44, 44) })
	self.toastText = Kit.label("bold", 18, colors.text, "", {
		Position = UDim2.fromOffset(56, 0),
		Size = UDim2.fromOffset(0, 44),
		AutomaticSize = Enum.AutomaticSize.X,
	})
	self.toast = make("Frame", {
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 1),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 60),
		Visible = false,
		ZIndex = 6,
		Parent = self.gui,
	}, { Kit.corner(12), Kit.padding(12, 8), self.toastArt, self.toastText })
	self:addScale(self.toast)
end

---------------------------------------------------------------------------
-- Повідомлення
---------------------------------------------------------------------------

-- piece: яку фігуру намалювати поруч; якщо не вказано — короля суперника.
function Hud:showToast(message, piece)
	local betrayer = string.match(message, "^Betrayal! (%a+)")
	self.toastArt:ClearAllChildren()
	if betrayer then
		local winner = if string.find(message, "for White", 1, true) then 1 else -1
		local kind = if betrayer == "Bishop" then BISHOP else KNIGHT
		Kit.split(kind * winner, 28, 44, { Position = UDim2.fromOffset(8, 0), Parent = self.toastArt })
	else
		local rival = if self.view then -sign(self.view.side) else 1
		Kit.tile(piece or KING * rival, 44, { Parent = self.toastArt })
	end
	self.toast.BackgroundColor3 = if betrayer then colors.violetDeep else colors.panel
	self.toastText.Text = message

	local toast, token = self.toast, {}
	self.toastToken = token
	local x = if self.view then UDim.new(0, self.boardMiddle) else UDim.new(0.5, 0)
	-- Не на дошці внизу стоїть кнопка Play, тож напис з'являється над нею.
	local lift = if self.view then 20 else 210 * self.scales[1].Scale
	local shown, hidden = UDim2.new(x, UDim.new(1, -lift)), UDim2.new(x, UDim.new(1, 120))
	toast.Position = hidden
	toast.Visible = true
	TweenService:Create(toast, TweenInfo.new(0.2), { Position = shown }):Play()
	task.delay(3, function()
		if self.toastToken == token then
			TweenService:Create(toast, TweenInfo.new(0.3), { Position = hidden }):Play()
		end
	end)
end

---------------------------------------------------------------------------
-- Кнопки партії та запитання: здатися? погодитися на нічию?
---------------------------------------------------------------------------

function Hud:showKeys()
	local view, question = self.view, self.asking
	self.question.Visible = question ~= nil
	local free = question == nil and not view.drawPending
	self.keys.Visible = free and not view.lesson
	self.lessonKeys.Visible = free and view.lesson ~= nil
	self.pendingKeys.Visible = question == nil and view.drawPending
	self:setHint(view.hint)
	if question == "resign" then
		self.askTitle.Text, self.askNote.Text = "Resign?", "Your opponent will win."
		self.askYes.Text, self.askYes.BackgroundColor3 = "Resign", colors.red
	elseif question == "draw" then
		self.askTitle.Text, self.askNote.Text = "Draw?", view.rival .. " offers a draw."
		self.askYes.Text, self.askYes.BackgroundColor3 = "Accept", colors.green
	end
end

-- text: nil — підказка не потрібна. Під час запитання їй бракує місця, тож вона чекає.
function Hud:setHint(text)
	if self.view then
		self.view.hint = text
	end
	local before, wanted = self.shownHint, if self.asking then nil else text
	if wanted == before then
		return
	end
	self.shownHint = wanted
	if wanted then
		self.hintText.Text = wanted
	end
	if self.asking then
		HudMotions.stop("hint")
		self:poseHint(0, 1)
	elseif not wanted then
		HudMotions.play("hint", 0.3, function(t)
			self:poseHint(1 - sine(t / 0.3), 1)
		end)
	elseif before then -- новий текст: картка коротко стискається
		HudMotions.play("hint", 0.2, function(t)
			self:poseHint(1, 0.88 + 0.12 * sine(t / 0.2))
		end)
	else
		HudMotions.play("hint", 0.3, function(t)
			local show = overshoot(t / 0.3)
			self:poseHint(show, 0.8 + 0.2 * show)
		end)
	end
end

function Hud:answer(yes)
	local question = self.asking
	self.asking = nil
	self:showKeys()
	if yes and question then
		self.handlers[question]()
	end
end

---------------------------------------------------------------------------
-- Перетворення пішака
---------------------------------------------------------------------------

local function clearButtons(parent)
	for _, child in ipairs(parent:GetChildren()) do
		if child:IsA("GuiButton") then
			child:Destroy()
		end
	end
end

-- Картка з фігурою та назвою під нею.
local function pieceCard(order, piece, caption, background, textColor, tallest, onClick)
	local card = Kit.button("", background, 0, onClick)
	card.LayoutOrder = order
	Kit.piece(piece, { Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 1, -40), Parent = card }, tallest)
	Kit.label("bold", if tallest then 18 else 16, textColor, caption, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -8),
		TextXAlignment = CENTER,
		Parent = card,
	})
	return card
end

-- Вибір фігури для пішака кольору color; callback отримує тип фігури.
function Hud:askPromotion(color, callback)
	clearButtons(self.promotionRow)
	for order, kind in ipairs({ QUEEN, ROOK, BISHOP, KNIGHT }) do
		local best = kind == QUEEN
		local background, textColor = if best then colors.gold else colors.card, if best then colors.ink else colors.text
		pieceCard(order, kind * color, NAMES[kind], background, textColor, QUEEN, function()
			self.promotion.Visible = false
			callback(kind)
		end).Parent = self.promotionRow
	end
	self.promotion.Visible = true
end

function Hud:hidePromotion()
	self.promotion.Visible = false
end

---------------------------------------------------------------------------
-- Оновлення
---------------------------------------------------------------------------

function Hud:renderPicks(view)
	local signature = view.side .. table.concat(view.candidates, " ")
	if signature == self.shownPicks then
		return
	end
	self.shownPicks = signature
	for _, scale in ipairs(self.pickScales or {}) do
		scale.Parent.Parent:Destroy()
	end
	self.pickScales = {}
	for order, candidate in ipairs(view.candidates) do
		local kind, square = string.match(candidate, "(%d):(%w+)")
		kind = tonumber(kind)
		local card = pieceCard(order, -kind * sign(view.side), NAMES[kind] .. " " .. square, colors.violetCard, colors.white, nil, function()
			self.handlers.choose(square)
		end)
		card.Size = UDim2.fromScale(1, 1)
		local place, scale = Kit.springy(card)
		place.LayoutOrder, place.Parent = order, self.picks
		self.pickScales[order] = scale
	end
end

-- beat — наскільки кнопка зради спалахнула, press — наскільки її втиснуто.
function Hud:poseBetray(beat, press)
	local parts = self.traitor
	parts.actionScale.Scale = 1 + 0.035 * beat - 0.08 * press
	parts.edge.Thickness = 2 + 4 * beat
	parts.edge.Color = colors.violetEdge:Lerp(colors.white, 0.6 * beat)
end

function Hud:renderTraitor(view)
	local parts, betrayal = self.traitor, view.betrayal
	parts.frame.Visible = betrayal ~= nil
	if not betrayal then
		return
	end
	local state, fromMove = betrayal.state, Config.TRAITOR.fromMove
	local gone, name = state == "gone", NAMES[betrayal.kind]
	parts.frame.BackgroundColor3 = if gone then colors.fallen else colors.violetDeep
	parts.art.Visible, parts.lost.Visible = not gone, gone
	parts.showArt(betrayal.kind * sign(view.side))
	parts.showLost(-betrayal.kind * sign(view.side))
	parts.title.Text = if gone then "Traitor captured" else name .. " on " .. betrayal.square

	local note, reason = "Ready to switch sides.", nil
	if gone then
		note = "Your " .. string.lower(name) .. " fell before switching sides."
	elseif state == "locked" then
		note = "Can switch sides from move " .. fromMove .. "."
	elseif state == "wait" then
		reason = "Betray on your turn"
	elseif state == "check" then
		note, reason = "Your king is in check. Save him first.", "Can't betray in check"
	elseif state == "blocked" then
		note, reason = "Switching here would give check.", "Can't betray now"
	end
	parts.note.Text = note
	parts.note.TextColor3 = if gone then colors.muted else colors.lilac
	parts.action.Visible = state == "ready"
	-- Поки гравець ще не зраджував, кнопка двічі спалахує слідом за підказкою.
	local inviting = state == "ready" and view.hint ~= nil
	if inviting and not self.inviting then
		HudMotions.play("betray", 1.8, function(t)
			self:poseBetray(hop(part(t, 0.6, 1.1)) + hop(part(t, 1.3, 1.8)), 0)
		end)
	end
	self.inviting = inviting
	parts.reason.Visible = reason ~= nil
	parts.reason.Text = reason or ""
	parts.steps.Visible = state == "locked"
	for i, dot in ipairs(parts.dots) do
		dot.BackgroundColor3 = if i <= betrayal.move then colors.violetEdge else colors.violetTrack
	end
end

local function moveRow(number, parent)
	local function cell(font, size, color, x, width)
		local label = Kit.label(font, size, color, "", {
			BackgroundColor3 = colors.gold,
			BorderSizePixel = 0,
			Position = UDim2.fromScale(x, 0),
			Size = UDim2.fromScale(width, 1),
		})
		Kit.padding(10, 0).Parent = label
		return label
	end
	local count = cell("regular", 15, colors.muted, 0, 0.2)
	count.Text = tostring(number)
	local white, black = cell("strong", 17, colors.text, 0.2, 0.4), cell("strong", 17, colors.text, 0.6, 0.4)
	local row = make("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 31),
		LayoutOrder = number,
		Parent = parent,
	}, { count, white, black })
	return { row = row, white, black }
end

function Hud:renderMoves(moves)
	if self.layout.compact or moves == self.shownMoves then
		return
	end
	self.shownMoves = moves
	local sans = if moves == "" then {} else string.split(moves, " ")
	local rows, count = self.moveCells, math.max(1, (#sans + 1) // 2)
	for i = #rows, count + 1, -1 do
		rows[i].row:Destroy()
		rows[i] = nil
	end
	for i = 1, count do
		rows[i] = rows[i] or moveRow(i, self.moveRows)
		for column, label in ipairs(rows[i]) do
			local index = (i - 1) * 2 + column
			local last = index == #sans
			label.Text = sans[index] or ""
			label.BackgroundTransparency = if last then 0 else 1
			label.TextColor3 = if last then colors.ink else colors.text
		end
	end
	task.defer(function()
		self.moveScroll.CanvasPosition = Vector2.new(0, math.max(0, self.moveScroll.AbsoluteCanvasSize.Y))
	end)
end

-- Обличчя суперника: звірятко бота ще й має настрій і коротку репліку. Реакція на подію
-- (взяття, шах, зрада) тримається півтори секунди, потім бот повертається до звичайного стану.
function Hud:renderFace(view)
	local face, card = view.face, self.opponentFace
	card.face.show(face, if view.side == "w" then "b" else "w")
	local event = face.event
	if event and event.key ~= self.faceEvent then
		self.faceEvent, self.faceReaction = event.key, event
		task.delay(1.6, function()
			if self.faceReaction == event then
				self.faceReaction = nil
				if self.view and self.view.face and self.view.phase == "playing" then
					self:renderCards(self.view)
				end
			end
		end)
	end
	local now = self.faceReaction or face
	card.face.set(now.mood)
	if card.say then
		card.say.Text, card.say.Visible = now.line or "", now.line ~= nil
	elseif now.line then
		card.note.Text = now.line
	end
end

function Hud:renderCards(view)
	local rival = if view.side == "w" then "b" else "w"
	local withFace = self.faces and view.face ~= nil and not view.lesson
	self.opponent.frame.Visible, self.opponentFace.frame.Visible = not withFace, withFace
	if withFace ~= self.facesShown then
		self.facesShown = withFace
		self:poseHint(self.hintShare, self.hintScale.Scale) -- список ходів підлаштовується під висоту картки
	end
	for _, button in ipairs(self.faceKeys) do
		button.Text = if self.faces then "Faces: on" else "Faces: off"
		button.BackgroundColor3 = if self.faces then colors.card else colors.ink
		button.TextColor3 = if self.faces then colors.text else colors.muted
	end
	for _, card in ipairs({ self.me, self.opponent, self.opponentFace }) do
		local mine = card == self.me
		local side = if mine then view.side else rival
		local active = view.turn == side
		card.active = active
		card.showKing(KING * sign(side))
		card.name.Text = if mine then "You" else view.rival
		card.note.Text = if active
			then (if view.inCheck then "Check! " else "") .. (if mine then "Your turn" else "Thinking…")
			else COLOR_NAMES[side]
		card.frame.BackgroundColor3 = if active then colors.gold else colors.card
		card.name.TextColor3 = if active then colors.ink else colors.text
		card.note.TextColor3 = if active then colors.goldMuted else colors.muted
	end
	if withFace then
		self:renderFace(view)
	end
end

local OUTCOMES = {
	win = { title = "Victory!", color = colors.gold, background = colors.win },
	lose = { title = "Defeat", color = colors.text, background = colors.lose },
	draw = { title = "Draw", color = colors.text, background = colors.draw },
}

local FATES = {
	mine = { hidden = "Still hiding on %s", betrayed = "Joined you on move %s", captured = "You captured it on move %s" },
	theirs = { hidden = "Still hiding on %s", betrayed = "Betrayed you on move %s", captured = "They captured it on move %s" },
}

-- traitor: { kind, home, fate, detail }; color — якого кольору ця фігура була спочатку.
local function reveal(card, traitor, title, fates, color)
	card.frame.Visible = traitor ~= nil
	if traitor then
		card.showPiece(traitor.kind * color)
		card.riddle = title .. " was…"
		card.name = title .. ": " .. NAMES[traitor.kind] .. " " .. traitor.home
		card.fate = string.format(fates[traitor.fate], traitor.detail)
		card.turn(card.turned)
	end
end

function Hud:renderResult(view)
	local small = self.layout.compact
	reveal(self.myTraitor, view.myTraitor, "Your traitor", FATES.mine, -sign(view.side))
	reveal(self.theirTraitor, view.theirTraitor, "Their traitor", FATES.theirs, sign(view.side))
	-- Обидва зрадники забирають місце в картинки з королями.
	self.picture.Visible = not (small and view.myTraitor)
	self.picture.Size = UDim2.new(1, 0, 0, if small or view.myTraitor then 104 else 168)
	local canReview = view.canReview == true
	self.reviewKey.Visible = canReview
	if self.againRow then
		-- Без кнопки розбору «Play again» займає весь рядок.
		local cells = self.againRow:FindFirstChildOfClass("UIGridLayout")
		cells.CellSize = if canReview then UDim2.new(0.5, -4, 0, 48) else UDim2.new(1, 0, 0, 48)
	end
	self.highlight.Text = view.highlight
	self.onlyLeave.Visible, self.easierKeys.Visible = view.easier == nil, view.easier ~= nil
	local outcome = OUTCOMES[view.outcome]
	self.resultTitle.Text, self.resultTitle.TextColor3 = outcome.title, outcome.color
	self.resultText.Text = view.result
	self.picture.BackgroundColor3, self.pictureBase.BackgroundColor3 = outcome.background, outcome.background
	local signature = view.side .. view.outcome
	if signature ~= self.shownKings then
		self.shownKings = signature
		self.poseKings = Kit.showKings(self.kings, sign(view.side), view.outcome)
	end
end

---------------------------------------------------------------------------
-- Поява вікон. Тривалості взято зі сторінки «Нові функції» в Claude Design
---------------------------------------------------------------------------

-- Вікно зсувається на своє місце з відстані x, y. leaving: навпаки, зсувається туди й зникає.
function Hud:slide(window, x, y, seconds, leaving)
	local rest = self.rests[window]
	window.Visible = true
	HudMotions.play(window, seconds, function(t)
		local away = if leaving then sine(t / seconds) else 1 - overshoot(t / seconds)
		local scale = self.scales[1].Scale * away
		window.Position = rest + UDim2.fromOffset(x * scale, y * scale)
	end, function()
		window.Position = rest
		window.Visible = not leaving
	end)
end

-- Кнопка Play раз на чотири секунди «дихає», і по ній пробігає блиск.
function Hud:invite()
	if self.current == self.home then
		HudMotions.loop("play", 4, function(t)
			self.playScale.Scale = 1 + 0.04 * hop(part(t, 0.7, 1.5))
			self.playGleam(part(t, 0.8, 1.35))
		end)
	end
end

-- Переможений король падає, вистрибує заголовок, а картки зрадників перевертаються одна за одною.
function Hud:revealResult()
	HudMotions.play("result", 2.7, function(t)
		self.poseKings(t)
		self.titleScale.Scale = 0.5 + 0.5 * overshoot(part(t, 0.7, 1))
		self.resultTitle.TextTransparency = 1 - part(t, 0.7, 0.8)
		self.resultText.TextTransparency = 1 - part(t, 0.95, 1.15)
		self.myTraitor.turn(part(t, 1.3, 1.7))
		self.theirTraitor.turn(part(t, 1.85, 2.25))
		self.highlightScale.Scale = 0.7 + 0.3 * overshoot(part(t, 2.4, 2.7))
		self.highlight.TextTransparency = 1 - part(t, 2.4, 2.5)
	end)
end

-- Показує одне вікно замість попереднього. window: nil — під час сцени зради.
function Hud:open(window)
	local last = self.current
	if window == last then
		return
	end
	self.current = window
	local group = if window == self.waiting then "waiting"
		elseif window == self.match then "match"
		elseif window == self.review then "review"
		else nil
	for _, item in ipairs(self.animals) do
		if item.group == group then
			item.face.start()
		else
			item.face.stop()
		end
	end
	if last == self.home then
		HudMotions.stop("play")
		self:slide(last, 0, 285, 0.3, true)
	elseif last and last == self.match and self.scene then
		self:slide(last, 420, 0, 0.35, true)
	elseif last then
		HudMotions.stop(last)
		last.Position, last.Visible = self.rests[last], false
	end

	if window == self.home then
		self:slide(window, 0, 265, 0.45)
		self:invite()
	elseif window == self.picking then
		self:slide(window, 420, 0, 0.4)
		HudMotions.play("picks", 1.1, function(t)
			for i, scale in ipairs(self.pickScales) do
				local from = 0.23 + i * 0.12
				scale.Scale = 0.6 + 0.4 * overshoot(part(t, from, from + 0.3))
			end
		end)
	elseif window == self.result then
		self:slide(window, 0, 90, 0.4)
		self:revealResult()
	elseif window == self.match and self.sceneWas then
		self:slide(window, 420, 0, 0.4)
	elseif window then
		window.Visible = true
	end
	self.sceneWas = self.scene ~= nil
end

-- view: nil, якщо гравець не за дошкою, інакше { phase = waiting | choosing | playing | over, side = w | b,
--   mode = traitor | classic, limit, increment = час на партію (limit 0 — без годинника), rival = ім'я суперника, turn, inCheck, moves, drawOffered, drawPending,
--   face = обличчя суперника або nil, поки його немає: { animal } для бота чи { userId } для гравця,
--     а ще mood, line — настрій і репліка бота, event = { key, mood, line } — коротка реакція на подію,
--   canReview — чи є що розбирати, review — мій розбір партії (див. HudReview) або nil,
--   call = ім'я суперника, який кличе дивитися партію разом, або nil,
--   candidates = { "2:b8", … } (тип і клітинка) — кого можна вибрати; nil, якщо вибір уже зроблено,
--   secret = { kind, square } — мій зрадник або nil,
--   betrayal = { state = locked | ready | wait | check | blocked | gone, kind, square, move } або nil,
--   hint = підказка або nil,
--   outcome = win | lose | draw, result, highlight = найкраща мить, easier = рівень слабшого бота або nil,
--   myTraitor, theirTraitor = { kind, home, fate = hidden | betrayed | captured, detail } або nil }
function Hud:render(view)
	self.view, self.rendered = view, true
	local phase = view and view.phase
	if self.scene then
		phase = "scene" -- поки триває сцена зради, усі вікна сховано
	end
	if not (phase == "over" and view.review) then
		self:quietCoach() -- тренер говорить лише у відкритому розборі
	end
	self:fill(phase, view)
	local windows = {
		waiting = self.waiting,
		choosing = if view and view.candidates then self.picking else self.picked,
		playing = self.match,
		over = if view and view.review then self.review else self.result,
		puzzle = self.puzzle,
	}
	self:open(self:timeWindow(phase) or (if phase then windows[phase] else self.home))
	self.flatKey.Visible = (phase and windows[phase]) ~= nil
	local caller = if phase == "over" then view.call else nil
	self.call.Visible = caller ~= nil
	if caller then
		self.callNote.Text = caller .. " is looking at the game with the coach."
	end
end

-- Оновлює вміст вікна цієї фази.
function Hud:fill(phase, view)
	if phase == "playing" then
		-- Про кожну пропозицію нічиєї питаємо один раз.
		if view.drawOffered and not self.heardOffer then
			self.asking = "draw"
		elseif not view.drawOffered and self.asking == "draw" then
			self.asking = nil
		end
		self.heardOffer = view.drawOffered
		self:renderCards(view)
		self:renderLesson(view)
		self:renderMoves(view.moves)
		self:renderTraitor(view)
		self:showKeys()
		return
	end

	self.asking, self.heardOffer = nil, false
	if phase ~= "scene" and self.shownHint then -- наступна партія почнеться без старої підказки
		HudMotions.stop("hint")
		self.shownHint = nil
		self:poseHint(0, 1)
	end
	if phase == "puzzle" then
		self:renderPuzzle(view.puzzle, view.side)
		return
	end
	self.promotion.Visible = false
	if phase == nil or phase == "waiting" then
		self:renderTime()
	end
	if phase == "waiting" then
		self:renderMode(view.mode)
	elseif phase == "choosing" and view.candidates then
		self:renderPicks(view)
	elseif phase == "choosing" and view.secret then
		local kind, square = view.secret.kind, view.secret.square
		self.showPicked(kind * sign(view.side))
		self.pickedText.Text = "The " .. string.lower(NAMES[kind]) .. " on " .. square
			.. " secretly works for you. Your opponent is still choosing."
	elseif phase == "over" and view.review then
		self:renderReview(view)
	elseif phase == "over" then
		self:renderResult(view)
	end
end

-- Скільки секунд лишилося на вибір зрадника.
function Hud:setCountdown(seconds)
	seconds = math.max(0, seconds)
	for _, item in ipairs({ self.pickTimer, self.pickedTimer }) do
		item.seconds.Text = math.ceil(seconds) .. " s"
		item.bar.Size = UDim2.fromScale(math.min(1, seconds / Config.TRAITOR.chooseSeconds), 1)
	end
end

local function formatClock(seconds)
	if seconds < 0 then
		return ""
	elseif seconds < 10 then
		return string.format("%.1f", seconds)
	end
	local whole = math.floor(seconds)
	return string.format("%d:%02d", whole // 60, whole % 60)
end

-- Секунди для себе й суперника; від'ємне число — партія без годинника. lowest — з якої секунди часу вже обмаль.
function Hud:setClocks(mine, theirs, lowest)
	self.clocks = { mine, theirs, lowest }
	for card, seconds in pairs({ [self.me] = mine, [self.opponent] = theirs, [self.opponentFace] = theirs }) do
		local low = seconds >= 0 and seconds < lowest
		card.clock.Text = formatClock(seconds)
		card.clock.TextColor3 = if card.active
			then (if low then colors.lowClockOnGold else colors.ink)
			else (if low then colors.lowClock else colors.text)
	end
end

return Hud
