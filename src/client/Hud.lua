-- Вікна гри: кнопка Play, пошук суперника, вибір зрадника, партія, сцена зради, результат,
-- перетворення пішака, повідомлення.
-- Намальовані в Claude Design (сторінка «Вікна»). На телефоні вікна мають власну, компактну розкладку.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Kit = require(script.Parent:WaitForChild("HudKit"))

local Hud = {}
Hud.__index = Hud

local colors, make = Kit.colors, Kit.make
local PAWN, KNIGHT, BISHOP, ROOK, QUEEN, KING = 1, 2, 3, 4, 5, 6
local NAMES = { "Pawn", "Knight", "Bishop", "Rook", "Queen", "King" }
local COLOR_NAMES = { w = "White", b = "Black" }
local CENTER = Enum.TextXAlignment.Center

-- Екран, нижчий за це, вважаємо телефоном.
local COMPACT_BELOW = 620
local WIDE = { compact = false, width = 332, pad = 16, gap = 12, margin = 24, card = 64 }
local COMPACT = { compact = true, width = 248, pad = 14, gap = 8, margin = 16, card = 52 }

local function sign(side)
	return if side == "w" then 1 else -1
end

-- handlers: play(), bot(level), choose(square), leave(), resign(), draw(), rematch(level), camera(), betray(),
-- reserve(pixels) — скільки місця праворуч займають вікна, щоб дошка стала лівіше.
function Hud.new(handlers)
	local self = setmetatable({ handlers = handlers, clocks = { -1, -1 } }, Hud)
	self.gui = make("ScreenGui", {
		Name = "ChessHud",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		-- Кнопки Roblox стоять ліворуч угорі, а наші вікна праворуч, тож верх екрана теж наш.
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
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
	-- Виріз камери праворуч теж не для дошки.
	local cutout = workspace.CurrentCamera.ViewportSize.X - self.gui.AbsolutePosition.X - screen.X
	self.handlers.reserve(taken + math.max(0, cutout))
end

function Hud:build()
	self.gui:ClearAllChildren()
	self.scales = {}
	self:buildHome()
	self.about, self.shownPicks, self.shownMoves, self.shownKings, self.toastToken = nil, nil, nil, nil, nil
	self:buildWaiting()
	self:buildPicking()
	self:buildMatch()
	self:buildResult()
	self:buildPromotion()
	self:buildScene()
	self:buildToast()
	if self.rendered then
		self:render(self.view)
		self:setClocks(self.clocks[1], self.clocks[2])
	end
	if self.scene then
		self:drawScene()
	end
end

---------------------------------------------------------------------------
-- Складові вікон
---------------------------------------------------------------------------

function Hud:addScale(frame)
	self.scales[#self.scales + 1] = make("UIScale", { Parent = frame })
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

---------------------------------------------------------------------------
-- Вікна
---------------------------------------------------------------------------

-- Гравець не за дошкою: одна велика кнопка внизу, між джойстиком і стрибком.
function Hud:buildHome()
	local small = self.layout.compact
	self.home = self:window({
		Kit.button("Play", colors.gold, if small then 56 else 68, self.handlers.play, {
			font = "title",
			size = if small then 34 else 42,
			color = colors.ink,
		}),
		Kit.label("strong", if small then 14 else 16, colors.lilac, "One of their pieces works for you!", {
			TextXAlignment = CENTER,
		}),
	}, 12, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, if small then -10 else -24),
		Size = UDim2.fromOffset(if small then 230 else 300, 0),
	}, 6)
end

function Hud:buildWaiting()
	local L, handlers = self.layout, self.handlers
	local small = L.compact
	local function bot(piece, name, note, level)
		local height = if small then 60 else 76
		local left = height + 6
		local card = Kit.button("", colors.card, height, function() handlers.bot(level) end)
		Kit.tile(-piece, height - 16, { Position = UDim2.fromOffset(8, 8), Parent = card })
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

	local items = {
		Kit.label("title", if small then 28 else 36, colors.gold, "Find an opponent"),
		Kit.paragraph(if small then 15 else 17, colors.muted, if small
			then "Wait for a friend or play a bot:"
			else "A friend can sit down across from you. Or play a bot now:"),
		bot(PAWN, "Easy bot", "Makes mistakes", "easy"),
		bot(KNIGHT, "Medium bot", "Thinks ahead", "medium"),
		bot(QUEEN, "Hard bot", "Plays to win", "hard"),
	}
	local leave = Kit.button("Leave the board", colors.card, 48, handlers.leave)
	if small then
		items[#items + 1] = leave
	else
		self.about = self:band({
			make("Frame", {
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
			}, {
				Kit.split(KNIGHT, 48, 74, {}),
				Kit.paragraph(16, colors.lilac,
					"<b>Traitor mode.</b> One enemy knight or bishop secretly works for you. And one of yours works for them!",
					{ RichText = true, Position = UDim2.fromOffset(60, 0), Size = UDim2.new(1, -60, 0, 0) }),
			}),
		})
		local camera = Kit.button("Camera", colors.card, 48, handlers.camera)
		leave.Size = UDim2.new(1, -104, 1, 0)
		camera.AnchorPoint, camera.Position = Vector2.new(1, 0), UDim2.fromScale(1, 0)
		camera.Size = UDim2.new(0, 96, 1, 0)
		items[#items + 1] = self.about
		items[#items + 1] = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 48) }, { leave, camera })
	end
	self.waiting = self:window(items, L.pad)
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

	local action = Kit.button("Betray!", colors.violet, if small then 50 else 56, self.handlers.betray, {
		font = "title",
		size = if small then 28 else 32,
		color = colors.white,
	})
	make("UIStroke", {
		Color = colors.violetEdge,
		Thickness = 2,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = action,
	})
	local reason = Kit.label("bold", 16, colors.text, "", {
		BackgroundColor3 = colors.violetDim,
		BackgroundTransparency = 0,
		Size = UDim2.new(1, 0, 0, 38),
		TextXAlignment = CENTER,
	})
	Kit.corner(8).Parent = reason

	self.traitor = {
		frame = self:band({ header, steps, action, reason }),
		art = art,
		showArt = showArt,
		lost = lost,
		showLost = showLost,
		title = title,
		note = note,
		steps = steps,
		dots = dots,
		action = action,
		reason = reason,
	}
end

-- Коротка підказка саме тоді, коли вона потрібна.
function Hud:buildHint()
	self.hintText = Kit.paragraph(if self.layout.compact then 15 else 17, colors.ink, "", {
		FontFace = Kit.face("bold"),
		TextXAlignment = CENTER,
	})
	self.hint = Kit.column(0, { self.hintText }, { BackgroundColor3 = colors.lilac, BackgroundTransparency = 0, Visible = false })
	Kit.corner(8).Parent = self.hint
	Kit.padding(10, 8).Parent = self.hint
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
	self:buildTraitor()
	self:buildHint()

	local function key(caption, onClick)
		return Kit.button(caption, colors.card, 48, onClick, { size = if L.compact then 15 else 16 })
	end
	local function resign()
		self.asking = "resign"
		self:showKeys()
	end
	self.keys = Kit.grid(3, 48, 8, { key("Draw", handlers.draw), key("Resign", resign), key("Camera", handlers.camera) })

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
		Kit.grid(2, 48, 8, { key("Resign", resign), key("Camera", handlers.camera) }),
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
			self.hint,
			self.traitor.frame,
			self.me.frame,
			self.keys,
			self.pendingKeys,
			self.question,
		}, 0, { BackgroundTransparency = 1 })
	else
		self:buildMoves()
		self.match = self:window({
			self.opponent.frame,
			self.moves,
			self.hint,
			self.traitor.frame,
			self.me.frame,
			self.keys,
			self.pendingKeys,
			self.question,
		}, L.pad)
	end
end

-- Рядок «хто був зрадником»: фігура, хто вона й що з нею сталося.
local function revealCard(L)
	local size = if L.compact then 34 else 42
	local left = size + 16
	local tile, showPiece = Kit.tile(KNIGHT, size, { Position = UDim2.fromOffset(6, 6) })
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
	local frame = make("Frame", {
		BackgroundColor3 = colors.violetDeep,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, size + 12),
	}, { Kit.corner(8), tile, title, note })
	return { frame = frame, showPiece = showPiece, title = title, note = note }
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
	-- Після поразки від бота пропонуємо слабшого.
	self.easierKeys = Kit.grid(2, 48, 8, {
		Kit.button("Easier bot", colors.card, 48, function() handlers.rematch(self.view.easier) end, { size = 16 }),
		Kit.button("Leave", colors.card, 48, handlers.leave, { size = 16 }),
	})
	local body = Kit.column(if small then 6 else 10, {
		self.resultTitle,
		self.resultText,
		self.myTraitor.frame,
		self.theirTraitor.frame,
		self.highlight,
		Kit.button("Play again", colors.gold, if small then 48 else 52, function() handlers.rematch() end, { size = 19, color = colors.ink }),
		self.onlyLeave,
		self.easierKeys,
	})
	Kit.padding(if small then 14 else 20, if small then 10 else 16).Parent = body
	self.result = self:window({ self.picture, Kit.grid(8, if small then 10 else 14, 0, squares), body }, 0, nil, 0)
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
	self.sceneArt:ClearAllChildren()
	local size = self.sceneArt.Size
	Kit.split(scene.piece, size.X.Offset, size.Y.Offset, { Parent = self.sceneArt })
end

-- scene: { setup — перший напис, title, text — напис після розкриття, piece — ким став зрадник,
-- reveal — через скільки секунд розкриття }. Решту вікон сховано до hideScene.
function Hud:showScene(scene)
	self.scene = scene
	scene.revealed = false
	self:drawScene()
	self:render(self.view)
	task.delay(scene.reveal, function()
		if self.scene == scene then
			scene.revealed = true
			self:drawScene()
		end
	end)
end

function Hud:hideScene()
	if self.scene then
		self.scene = nil
		self:drawScene()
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
	local lift = if self.view then 20 else 155 * self.scales[1].Scale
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
	self.keys.Visible = question == nil and not view.drawPending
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
	self.hint.Visible = text ~= nil and self.asking == nil
	self.hintText.Text = text or ""
	if self.moves then
		self.moves.Size = UDim2.new(1, 0, 0, if self.hint.Visible then 92 else 154)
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
	clearButtons(self.picks)
	for order, candidate in ipairs(view.candidates) do
		local kind, square = string.match(candidate, "(%d):(%w+)")
		kind = tonumber(kind)
		pieceCard(order, -kind * sign(view.side), NAMES[kind] .. " " .. square, colors.violetCard, colors.white, nil, function()
			self.handlers.choose(square)
		end).Parent = self.picks
	end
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

function Hud:renderCards(view)
	local rival = if view.side == "w" then "b" else "w"
	for side, card in pairs({ [view.side] = self.me, [rival] = self.opponent }) do
		local mine, active = card == self.me, view.turn == side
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
		card.title.Text = title .. ": " .. NAMES[traitor.kind] .. " " .. traitor.home
		card.note.Text = string.format(fates[traitor.fate], traitor.detail)
	end
end

function Hud:renderResult(view)
	local small = self.layout.compact
	reveal(self.myTraitor, view.myTraitor, "Your traitor", FATES.mine, -sign(view.side))
	reveal(self.theirTraitor, view.theirTraitor, "Their traitor", FATES.theirs, sign(view.side))
	-- Обидва зрадники забирають місце в картинки з королями.
	self.picture.Visible = not (small and view.myTraitor)
	self.picture.Size = UDim2.new(1, 0, 0, if small then 104 elseif view.myTraitor then 120 else 168)
	self.highlight.Text = view.highlight
	self.onlyLeave.Visible, self.easierKeys.Visible = view.easier == nil, view.easier ~= nil
	local outcome = OUTCOMES[view.outcome]
	self.resultTitle.Text, self.resultTitle.TextColor3 = outcome.title, outcome.color
	self.resultText.Text = view.result
	self.picture.BackgroundColor3, self.pictureBase.BackgroundColor3 = outcome.background, outcome.background
	local signature = view.side .. view.outcome
	if signature ~= self.shownKings then
		self.shownKings = signature
		Kit.showKings(self.kings, sign(view.side), view.outcome)
	end
end

-- view: nil, якщо гравець не за дошкою, інакше { phase = waiting | choosing | playing | over, side = w | b,
--   traitorMode, rival = ім'я суперника, turn, inCheck, moves, drawOffered, drawPending,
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
	self.home.Visible = phase == nil
	self.waiting.Visible = phase == "waiting"
	self.picking.Visible = phase == "choosing" and view.candidates ~= nil
	self.picked.Visible = phase == "choosing" and view.candidates == nil
	self.match.Visible = phase == "playing"
	self.result.Visible = phase == "over"

	if phase == "playing" then
		-- Про кожну пропозицію нічиєї питаємо один раз.
		if view.drawOffered and not self.heardOffer then
			self.asking = "draw"
		elseif not view.drawOffered and self.asking == "draw" then
			self.asking = nil
		end
		self.heardOffer = view.drawOffered
		self:renderCards(view)
		self:renderMoves(view.moves)
		self:renderTraitor(view)
		self:showKeys()
		return
	end

	self.asking, self.heardOffer = nil, false
	self.promotion.Visible = false
	if phase == "waiting" and self.about then
		self.about.Visible = view.traitorMode
	elseif phase == "choosing" and view.candidates then
		self:renderPicks(view)
	elseif phase == "choosing" and view.secret then
		local kind, square = view.secret.kind, view.secret.square
		self.showPicked(kind * sign(view.side))
		self.pickedText.Text = "The " .. string.lower(NAMES[kind]) .. " on " .. square
			.. " secretly works for you. Your opponent is still choosing."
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

-- Секунди для себе й суперника; від'ємне число — партія без годинника.
function Hud:setClocks(mine, theirs)
	self.clocks = { mine, theirs }
	for card, seconds in pairs({ [self.me] = mine, [self.opponent] = theirs }) do
		local low = seconds >= 0 and seconds < 30
		card.clock.Text = formatClock(seconds)
		card.clock.TextColor3 = if card.active
			then (if low then colors.lowClockOnGold else colors.ink)
			else (if low then colors.lowClock else colors.text)
	end
end

return Hud
