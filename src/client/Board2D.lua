-- Плоска дошка (2D): та сама партія картинками на екрані, як у шахових застосунках.
-- Виглядає за компонентом ChessBoard дизайн-системи Traitor Chess: її фігури й кольори клітинок
-- (картинки в art/board2d). Поводиться як дошка lichess: фігури можна перетягувати, ходи — задумувати наперед.
-- Позицію, вибір і позначки їй передає BoardView своєї дошки.

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Chess = require(ReplicatedStorage.Shared.Chess)
local Config = require(ReplicatedStorage.Shared.Config)
local Easing = require(script.Parent:WaitForChild("Easing"))
local Kit = require(script.Parent:WaitForChild("HudKit"))
local Motions = require(script.Parent:WaitForChild("Motions"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))

local Board2D = {}
Board2D.__index = Board2D

local make, colors = Kit.make, Kit.colors
local MARGIN = 12 -- поля між дошкою й краями вільного місця
local CELL = UDim2.fromScale(1 / 8, 1 / 8)
Board2D.TIMES = { move = 0.25, capture = 0.15, promote = 0.2, home = 0.18, drop = 0.08, lift = 0.08, mark = 0.12, check = 0.3, open = 0.18 }
local TIMES = Board2D.TIMES
local LIFTED = 1.15
local LAYERS = { last = 1, check = 2, traitor = 3, premove = 4, selected = 5 }
local DRAG_DISTANCE = 3 -- на скільки пікселів треба зрушити фігуру, щоб вона поїхала за вказівником
local GHOST = 0.7 -- прозорість тіні, що лишається на клітинці, поки фігуру тягнуть
-- Суцільні позначки клітинок, звичні кольори шахових сайтів.
local MARKS = {
	last = { color = Color3.fromRGB(155, 199, 0), transparency = 0.59 },
	selected = { color = Color3.fromRGB(20, 85, 30), transparency = 0.5 },
	premove = { color = Color3.fromRGB(20, 30, 85), transparency = 0.5 },
	traitor = { color = colors.violet, transparency = 0.3 },
}
-- Позначки з градієнтом лежать на аркуші після дванадцяти фігур.
local SHEET = { move = 12, capture = 13, check = 14, plan = 15, planCapture = 16 }
-- Написи на клітинках: частки клітинки за макетом, де клітинка 56 пікселів, а напис 12.
local COORD_SIZE, COORD_X, COORD_Y = 12 / 56, 4 / 56, 3 / 56

local function layer(name, order, parent)
	return make("Frame", {
		Name = name,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = order,
		Parent = parent,
	})
end

local function asset(id)
	return "rbxassetid://" .. string.format("%d", id)
end

-- Де на аркуші лежить комірка index. Без крайнього пікселя, щоб не підмішувалася сусідня.
local function sheetOffset(index)
	local flat = Config.FLAT
	return Vector2.new(index % flat.columns * flat.cell + 1, index // flat.columns * flat.cell + 1)
end

-- Картинка завбільшки з клітинку, що показує одну комірку аркуша.
local function sprite(name, index, position, parent)
	return make("ImageLabel", {
		Name = name,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = CELL,
		Image = asset(Config.FLAT.pieces),
		ImageRectOffset = sheetOffset(index),
		ImageRectSize = Vector2.new(Config.FLAT.cell - 2, Config.FLAT.cell - 2),
		Parent = parent,
	})
end

local function zoom(item, scale)
	local current = item:FindFirstChildOfClass("UIScale") or make("UIScale", { Parent = item })
	current.Scale = scale
end

local function pieceIndex(piece)
	return math.abs(piece) - 1 + (if piece < 0 then 6 else 0)
end

-- Міняє фігуру на вже поставленій картинці.
local function setPiece(label, piece)
	label.ImageRectOffset = sheetOffset(pieceIndex(piece))
	label:SetAttribute("Piece", piece)
end

function Board2D.new()
	local self = setmetatable({
		enabled = false, -- гравець увімкнув плоску дошку
		visible = false, -- і зараз сидить за дошкою
		reserved = 0, -- скільки пікселів праворуч займають вікна гри
		corner = 0,
		side = "w",
		pieces = {}, -- [клітинка] = картинка фігури
		targets = {},
		traitors = {},
		shownMarks = {},
		shownTargets = {},
		motions = {},
		dragging = nil, -- { sq, label, start, moved, ghost }: фігура, яку взяв гравець
		dropped = nil, -- { from, to }: хід, зроблений перетягуванням, на який сервер ще не відповів
	}, Board2D)
	self.gui = make("ScreenGui", {
		Name = "ChessBoard2D",
		ResetOnSpawn = false,
		DisplayOrder = -1, -- під вікнами гри
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		ClipToDeviceSafeArea = false,
		Enabled = false,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	-- Тло закриває об'ємну дошку, і за виріз камери теж.
	self.backdrop = make("Frame", {
		Name = "Backdrop",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(3, 3),
		BackgroundColor3 = colors.ink,
		BorderSizePixel = 0,
		Parent = self.gui,
	})
	self.board = make("ImageLabel", {
		Name = "Board",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = colors.lightSquare, -- поки картинка вантажиться
		BorderSizePixel = 0,
		Image = asset(Config.FLAT.board),
		Parent = self.gui,
	}, {
		Kit.corner(6),
	})
	self.markLayer = layer("Marks", 1, self.board)
	self.coordLayer = layer("Coordinates", 2, self.board)
	self.ghostLayer = layer("Ghosts", 3, self.board)
	self.pieceLayer = layer("Pieces", 4, self.board)
	self.targetLayer = layer("Targets", 5, self.board)
	self.dragLayer = layer("Drag", 6, self.board)

	self.gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:fit()
	end)
	self:fit()
	self:drawCoordinates()
	-- Картинки вантажимо заздалегідь, щоб дошка не з'являлася порожньою.
	task.spawn(pcall, function()
		ContentProvider:PreloadAsync({ asset(Config.FLAT.board), asset(Config.FLAT.pieces) })
	end)
	return self
end

---------------------------------------------------------------------------
-- Місце на екрані
---------------------------------------------------------------------------

-- Дошка стає посередині вільного місця ліворуч від вікон гри.
function Board2D:fit()
	local screen = self.gui.AbsoluteSize
	local free = workspace.CurrentCamera.ViewportSize.X - self.reserved - self.gui.AbsolutePosition.X
	free = math.max(math.min(free, screen.X), screen.Y / 2)
	local size = math.max(8, math.floor(math.min(free, screen.Y)) - MARGIN * 2)
	local left = (free - size) / 2
	if (screen.Y - size) / 2 < self.corner then
		local widest = free - self.corner
		size = math.max(8, math.min(size, math.floor(widest) - MARGIN))
		left = math.min((free - size) / 2, widest - size)
	end
	size -= size % 8 -- клітинки на цілих пікселях, без щілин
	self.board.Size = UDim2.fromOffset(size, size)
	self.board.Position = UDim2.fromOffset(math.floor(left) + size / 2, math.floor((screen.Y - size) / 2) + size / 2)
end

function Board2D:reserve(pixels, corner)
	self.reserved, self.corner = pixels, corner
	self:fit()
end

-- Стовпець і ряд клітинки, рахуючи від лівого верхнього кута так, як бачить гравець.
function Board2D:cell(sq)
	local file, rank = Chess.fileOf(sq), Chess.rankOf(sq)
	if self.side == "b" then
		return 8 - file, rank - 1
	end
	return file - 1, 8 - rank
end

function Board2D:place(sq)
	local column, row = self:cell(sq)
	return UDim2.fromScale(column / 8, row / 8)
end

function Board2D:center(sq)
	local column, row = self:cell(sq)
	return UDim2.fromScale((column + 0.5) / 8, (row + 0.5) / 8)
end

-- Яка клітинка під точкою екрана.
function Board2D:pick(screenPosition)
	local corner, size = self.board.AbsolutePosition, self.board.AbsoluteSize
	local column = math.floor((screenPosition.X - corner.X) / size.X * 8)
	local row = math.floor((screenPosition.Y - corner.Y) / size.Y * 8)
	if column < 0 or column > 7 or row < 0 or row > 7 then
		return nil
	end
	if self.side == "b" then
		return row * 8 + 8 - column
	end
	return (7 - row) * 8 + column + 1
end

---------------------------------------------------------------------------
-- Що намальовано
---------------------------------------------------------------------------

-- Літери в нижньому ряду справа внизу клітинки, цифри в лівому стовпці зліва вгорі, усі кольору ink.
function Board2D:drawCoordinates()
	self.coordLayer:ClearAllChildren()
	-- corner: у якому куті клітинки стоїть напис (0 — лівий верхній, 1 — правий нижній).
	local function note(caption, column, row, corner)
		make("TextLabel", {
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(corner, corner),
			Position = UDim2.fromScale(
				(column + corner + (1 - 2 * corner) * COORD_X) / 8,
				(row + corner + (1 - 2 * corner) * COORD_Y) / 8
			),
			Size = UDim2.fromScale(COORD_SIZE / 8, COORD_SIZE / 8),
			FontFace = Kit.face("strong"),
			Text = caption,
			TextScaled = true,
			TextColor3 = colors.ink,
			TextXAlignment = if corner == 0 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right,
			Parent = self.coordLayer,
		})
	end
	local white = self.side ~= "b"
	for i = 0, 7 do
		note(string.char(if white then 97 + i else 104 - i), i, 7, 1)
		note(tostring(if white then 8 - i else i + 1), 0, i, 0)
	end
end

function Board2D:addPiece(sq, piece, parent)
	local label = sprite(Chess.squareName(sq), pieceIndex(piece), self:center(sq), parent)
	label:SetAttribute("Piece", piece)
	return label
end

function Board2D:drawPieces()
	self.pieceLayer:ClearAllChildren()
	self.ghostLayer:ClearAllChildren()
	self.dragLayer:ClearAllChildren()
	self.pieces, self.dragging, self.dropped = {}, nil, nil
	for sq = 1, 64 do
		local piece = if self.squares then self.squares[sq] else 0
		if piece ~= 0 then
			self.pieces[sq] = self:addPiece(sq, piece, self.pieceLayer)
		end
	end
end

local function reconcile(shown, wanted)
	for key, item in pairs(shown) do
		if not wanted[key] then
			item:Destroy()
			shown[key] = nil
		end
	end
	for key, create in pairs(wanted) do
		if not shown[key] then
			shown[key] = create()
		end
	end
end

function Board2D:drawMarks()
	local wanted = {}
	local function mark(sq, style)
		wanted[style .. sq] = function()
			local settings = MARKS[style]
			local item = make("Frame", {
				Name = style,
				BackgroundColor3 = settings.color,
				BackgroundTransparency = settings.transparency,
				BorderSizePixel = 0,
				Position = self:place(sq),
				Size = CELL,
				ZIndex = LAYERS[style],
				Parent = self.markLayer,
			})
			if style ~= "selected" then
				self:play(TIMES.mark, function(p)
					item.BackgroundTransparency = 1 + (settings.transparency - 1) * p
				end)
			end
			return item
		end
	end
	if self.from and self.from > 0 then
		mark(self.from, "last")
		mark(self.to, "last")
	end
	if self.check then
		wanted["check" .. self.check] = function()
			local item = sprite("check", SHEET.check, self:center(self.check), self.markLayer)
			item.ZIndex = LAYERS.check
			self:play(TIMES.check, function(p)
				item.ImageTransparency = 1 - p
				zoom(item, 1.4 - 0.4 * Easing.out(p))
			end, nil, self.landing)
			return item
		end
	end
	for _, sq in ipairs(self.traitors) do
		mark(sq, "traitor")
	end
	if self.planned then
		mark(self.planned.from, "premove")
		mark(self.planned.to, "premove")
	end
	if self.selected then
		mark(self.selected, "selected")
	end
	reconcile(self.shownMarks, wanted)
end

-- Куди може піти вибрана фігура: крапка на вільній клітинці, кутики довкола чужої фігури.
-- Ходи наперед сині.
function Board2D:drawTargets()
	local wanted = {}
	for _, target in ipairs(self.targets) do
		local style = if target.planned
			then (if target.takes then "planCapture" else "plan")
			else (if target.takes then "capture" else "move")
		wanted[style .. target.to] = function()
			local item = sprite(style, SHEET[style], self:center(target.to), self.targetLayer)
			self:play(TIMES.mark, function(p)
				item.ImageTransparency = 1 - p
				zoom(item, 0.6 + 0.4 * Easing.out(p))
			end)
			return item
		end
	end
	reconcile(self.shownTargets, wanted)
end

---------------------------------------------------------------------------
-- Рух
---------------------------------------------------------------------------

function Board2D:play(seconds, pose, onEnd, delay)
	if GuiService.ReducedMotionEnabled then
		pose(1)
		if onEnd then
			onEnd()
		end
		return
	end
	pose(0)
	table.insert(self.motions, { elapsed = -(delay or 0), seconds = seconds, pose = pose, onEnd = onEnd })
	if not self.clock then
		self.clock = RunService.RenderStepped:Connect(function(dt)
			self:advance(dt)
		end)
	end
end

function Board2D:advance(dt)
	local running = self.motions
	self.motions = {}
	for _, motion in ipairs(running) do
		motion.elapsed += dt
		if motion.elapsed < motion.seconds then
			motion.pose(math.max(0, motion.elapsed / motion.seconds))
			table.insert(self.motions, motion)
		else
			motion.pose(1)
			if motion.onEnd then
				motion.onEnd()
			end
		end
	end
	if #self.motions == 0 and self.clock then
		self.clock:Disconnect()
		self.clock = nil
	end
end

function Board2D:settle()
	while #self.motions > 0 do
		self:advance(math.huge)
	end
end

function Board2D:glide(label, column, row, to, seconds, onEnd)
	local goalColumn, goalRow = self:cell(to)
	label.ZIndex = 2
	self:play(seconds, function(p)
		local share = Easing.sine(p)
		label.Position = UDim2.fromScale(
			(column + (goalColumn - column) * share + 0.5) / 8,
			(row + (goalRow - row) * share + 0.5) / 8
		)
	end, function()
		label.ZIndex = 1
		if onEnd then
			onEnd()
		end
	end)
end

function Board2D:slide(label, from, to, onEnd)
	local column, row = self:cell(from)
	self:glide(label, column, row, to, TIMES.move, onEnd)
end

-- Після затримки робить action, якщо картинка label досі стоїть на клітинці sq.
function Board2D:later(seconds, sq, action)
	local label = self.pieces[sq]
	task.delay(seconds, function()
		if self.pieces[sq] == label then
			action(label)
		end
	end)
end

-- Нова позиція вже намальована; before — позиція до ходу.
-- carried: фігуру гравець сам переніс на місце, тож їхати їй уже не треба.
function Board2D:animate(before, from, to, carried)
	local final = self.squares[to]
	if from == to then -- зрада: фігура міняє колір посеред сцени, як і об'ємна
		setPiece(self.pieces[to], before[to])
		self:later(Motions.SWAP, to, function(label)
			setPiece(label, final)
		end)
		return
	end

	local mover = before[from]
	local kind = math.abs(mover)
	local victimSquare = to
	if kind == Chess.PAWN and before[to] == 0 and Chess.fileOf(from) ~= Chess.fileOf(to) then
		victimSquare = to - 8 * math.sign(mover) -- взяття на проході
	end
	local victim = before[victimSquare]
	local castling = kind == Chess.KING and math.abs(to - from) == 2
	if victim ~= 0 then
		-- Збита фігура стоїть, доки до неї не долетять.
		local ghost = self:addPiece(victimSquare, victim, self.ghostLayer)
		self:play(TIMES.capture, function(p)
			ghost.ImageTransparency = p
			zoom(ghost, 1 - 0.4 * p)
		end, function()
			ghost:Destroy()
		end, self.landing)
	end

	local label = self.pieces[to]
	local function land()
		Sounds.play(if victim ~= 0 then "capture" elseif castling then "castle" else "move")
		if final ~= mover then
			setPiece(label, final)
			Sounds.play("promote")
			self:play(TIMES.promote, function(p)
				zoom(label, 0.6 + 0.4 * Easing.overshoot(p))
			end)
		end
	end
	if carried then
		land()
	else
		setPiece(label, mover) -- пішак перетворюється, коли дійде
		self:slide(label, from, to, land)
	end
	if castling then
		local rook = self.pieces[(from + to) // 2]
		if rook then
			self:slide(rook, if to > from then from + 3 else from - 4, (from + to) // 2)
		end
	end
end

---------------------------------------------------------------------------
-- Перетягування
---------------------------------------------------------------------------

-- Гравець натиснув на свою фігуру. Поїде вона, коли вказівник зрушить.
function Board2D:startDrag(sq, position)
	self:endDrag()
	local label = self.pieces[sq]
	if label then
		self.dragging = { sq = sq, label = label, start = position, moved = false }
	end
end

-- Фігура їде за вказівником, а на клітинці лишається її тінь.
function Board2D:dragTo(position)
	local drag = self.dragging
	if not drag then
		return
	end
	if not drag.moved then
		if math.abs(position.X - drag.start.X) + math.abs(position.Y - drag.start.Y) < DRAG_DISTANCE then
			return
		end
		self:settle()
		drag.moved = true
		drag.ghost = self:addPiece(drag.sq, drag.label:GetAttribute("Piece"), self.ghostLayer)
		drag.ghost.ImageTransparency = GHOST
		drag.label.Parent = self.dragLayer
		self:play(TIMES.lift, function(p)
			zoom(drag.label, 1 + (LIFTED - 1) * p)
		end)
	end
	local corner, size = self.board.AbsolutePosition, self.board.AbsoluteSize
	local x, y = (position.X - corner.X) / size.X, (position.Y - corner.Y) / size.Y
	drag.column, drag.row = x * 8 - 0.5, y * 8 - 0.5
	drag.label.Position = UDim2.fromScale(x, y)
end

-- З якої клітинки зараз тягнуть фігуру; nil — не тягнуть (або лише натиснули).
function Board2D:carrying()
	local drag = self.dragging
	return if drag and drag.moved then drag.sq else nil
end

-- Гравець відпустив фігуру. target: клітинка, на яку нею пішли; nil — вона вертається додому.
function Board2D:endDrag(target)
	local drag = self.dragging
	self.dragging = nil
	if not drag or not drag.moved then
		return
	end
	drag.ghost:Destroy()
	local label = drag.label
	local seconds = if target then TIMES.drop else TIMES.home
	label.Parent = self.pieceLayer
	self:play(seconds, function(p)
		zoom(label, LIFTED + (1 - LIFTED) * p)
	end)
	self:glide(label, drag.column, drag.row, target or drag.sq, seconds)
	if target then
		-- Фігура чекає на новому місці відповіді сервера. Якщо він не прийняв хід, малюємо все як було.
		local dropped = { from = drag.sq, to = target }
		self.dropped = dropped
		task.delay(2, function()
			if self.dropped == dropped then
				self:drawPieces()
			end
		end)
	end
end

---------------------------------------------------------------------------
-- Що каже BoardView
---------------------------------------------------------------------------

-- Позиція дошки view змінилася. animated: це один хід, який варто показати рухом.
function Board2D:apply(view, animated)
	self:settle()
	local before, dropped = self.squares, self.dropped
	local moving = animated and before ~= nil and self.visible
	local carried = dropped ~= nil and dropped.from == view.from and dropped.to == view.to
	self.landing = if moving and not carried and view.from ~= view.to then TIMES.move else 0
	self.squares = table.clone(view.state.board)
	self.from, self.to = view.from, view.to
	self.check = if view.inCheck then Chess.kingSquare(view.state, view.state.turn) else nil
	self:drawPieces()
	self:drawMarks()
	if moving then
		self:animate(before, self.from, self.to, carried)
	end
end

-- targets: список { to = клітинка, takes = чи це взяття, planned = чи це хід наперед }.
function Board2D:showSelection(sq, targets)
	self.selected, self.targets = sq, targets
	self:drawMarks()
	self:drawTargets()
end

function Board2D:showTraitors(squares)
	self.traitors = squares
	self:drawMarks()
end

-- Хід наперед, що чекає своєї черги: { from, to } або nil.
function Board2D:showPremove(planned)
	self.planned = planned
	self:drawMarks()
end

function Board2D:refreshVisibility()
	local was = self.visible
	self.visible = self.enabled and self.view ~= nil
	self.gui.Enabled = self.visible
	if self.visible and not was then
		self:play(TIMES.open, function(p)
			self.backdrop.BackgroundTransparency = 1 - p
			zoom(self.board, 0.94 + 0.06 * Easing.out(p))
		end)
	elseif was and not self.visible then
		self:settle()
	end
end

-- За якою дошкою сидить гравець і яким кольором; nil — він устав.
function Board2D:attach(view, side)
	self:settle()
	self.markLayer:ClearAllChildren()
	self.targetLayer:ClearAllChildren()
	self.shownMarks, self.shownTargets = {}, {}
	self.view, self.side = view, side or "w"
	self.squares, self.from, self.to, self.check = nil, nil, nil, nil
	self.selected, self.targets, self.traitors, self.planned = nil, {}, {}, nil
	self:drawCoordinates()
	if view and view.state then
		self:apply(view, false)
	else
		self:drawPieces()
		self:drawMarks()
	end
	self:drawTargets()
	self:refreshVisibility()
end

function Board2D:setEnabled(enabled)
	self.enabled = enabled
	self:refreshVisibility()
end

return Board2D
