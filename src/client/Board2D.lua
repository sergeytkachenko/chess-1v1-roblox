-- Плоска дошка (2D): та сама партія картинками на екрані, як у шахових застосунках.
-- Дошку й фігури не малюємо самі: це дошка «brown» і фігури cburnett із lichess (art/board2d).
-- Позначки ходів теж у кольорах lichess.
-- Позицію, вибір і позначки їй передає BoardView своєї дошки.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Chess = require(ReplicatedStorage.Shared.Chess)
local Config = require(ReplicatedStorage.Shared.Config)
local Kit = require(script.Parent:WaitForChild("HudKit"))
local Motions = require(script.Parent:WaitForChild("Motions"))

local Board2D = {}
Board2D.__index = Board2D

local make, colors = Kit.make, Kit.colors
local MARGIN = 12 -- поля між дошкою й краями вільного місця
local CELL = UDim2.fromScale(1 / 8, 1 / 8)
local ROUND = UDim.new(0.5, 0)
local MARKS = {
	last = { color = Color3.fromRGB(155, 199, 0), transparency = 0.59 },
	check = { color = Color3.fromRGB(235, 40, 30), transparency = 0.35 },
	selected = { color = Color3.fromRGB(20, 85, 30), transparency = 0.5 },
	traitor = { color = colors.violet, transparency = 0.3 },
}
local TARGET = Color3.fromRGB(20, 85, 30)
local LIGHT, DARK = Color3.fromRGB(240, 217, 181), Color3.fromRGB(181, 136, 99) -- клітинки дошки «brown»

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

-- Показує на картинці потрібну фігуру зі спільного аркуша.
local function setPiece(label, piece)
	local flat = Config.FLAT
	local index = math.abs(piece) - 1 + (if piece < 0 then 6 else 0)
	label.ImageRectOffset = Vector2.new(index % flat.columns * flat.cell, index // flat.columns * flat.cell)
	label.ImageRectSize = Vector2.new(flat.cell, flat.cell)
	label:SetAttribute("Piece", piece)
end

function Board2D.new()
	local self = setmetatable({
		enabled = false, -- гравець увімкнув плоску дошку
		visible = false, -- і зараз сидить за дошкою
		reserved = 0, -- скільки пікселів праворуч займають вікна гри
		side = "w",
		pieces = {}, -- [клітинка] = картинка фігури
		targets = {},
		traitors = {},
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
	make("Frame", {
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
		BackgroundColor3 = LIGHT, -- поки картинка вантажиться
		BorderSizePixel = 0,
		Image = asset(Config.FLAT.board),
		Parent = self.gui,
	}, {
		Kit.corner(4),
	})
	self.markLayer = layer("Marks", 1, self.board)
	self.coordLayer = layer("Coordinates", 2, self.board)
	self.ghostLayer = layer("Ghosts", 3, self.board)
	self.pieceLayer = layer("Pieces", 4, self.board)
	self.targetLayer = layer("Targets", 5, self.board)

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
	size -= size % 8 -- клітинки на цілих пікселях, без щілин
	self.size = size
	self.board.Size = UDim2.fromOffset(size, size)
	self.board.Position = UDim2.fromOffset(math.floor((free - size) / 2), math.floor((screen.Y - size) / 2))
	self:drawTargets() -- товщина кілець залежить від розміру клітинки
end

function Board2D:reserve(pixels)
	self.reserved = pixels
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

-- Літери знизу й цифри ліворуч, кольором сусідніх клітинок, як на lichess.
function Board2D:drawCoordinates()
	self.coordLayer:ClearAllChildren()
	-- x, y: у якому куті клітинки стоїть напис (0 — лівий або верхній край, 1 — правий або нижній).
	local function note(caption, column, row, x, y)
		make("TextLabel", {
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(x, y),
			Position = UDim2.fromScale((column + x) / 8, (row + y) / 8),
			Size = UDim2.fromScale(0.036, 0.036),
			FontFace = Kit.face("bold"),
			Text = caption,
			TextScaled = true,
			TextColor3 = if (column + row) % 2 == 1 then LIGHT else DARK, -- лівий нижній кут темний
			Parent = self.coordLayer,
		})
	end
	local white = self.side ~= "b"
	for i = 0, 7 do
		note(string.char(if white then 97 + i else 104 - i), i, 7, 0.96, 0.98)
		note(tostring(if white then 8 - i else i + 1), 0, i, 0.04, 0.02)
	end
end

function Board2D:addPiece(sq, piece, parent)
	local label = make("ImageLabel", {
		Name = Chess.squareName(sq),
		BackgroundTransparency = 1,
		Position = self:place(sq),
		Size = CELL,
		Image = asset(Config.FLAT.pieces),
		ScaleType = Enum.ScaleType.Fit,
		Parent = parent,
	})
	setPiece(label, piece)
	return label
end

function Board2D:drawPieces()
	self.pieceLayer:ClearAllChildren()
	self.ghostLayer:ClearAllChildren()
	self.pieces = {}
	for sq = 1, 64 do
		local piece = if self.squares then self.squares[sq] else 0
		if piece ~= 0 then
			self.pieces[sq] = self:addPiece(sq, piece, self.pieceLayer)
		end
	end
end

function Board2D:drawMarks()
	self.markLayer:ClearAllChildren()
	local function mark(sq, style)
		return make("Frame", {
			Name = style,
			BackgroundColor3 = MARKS[style].color,
			BackgroundTransparency = MARKS[style].transparency,
			BorderSizePixel = 0,
			Position = self:place(sq),
			Size = CELL,
			Parent = self.markLayer,
		})
	end
	if self.from and self.from > 0 then
		mark(self.from, "last")
		if self.to ~= self.from then
			mark(self.to, "last")
		end
	end
	if self.check then
		mark(self.check, "check")
	end
	for _, sq in ipairs(self.traitors) do
		mark(sq, "traitor")
	end
	if self.selected then
		mark(self.selected, "selected")
	end
end

-- Куди може піти вибрана фігура: крапка на вільній клітинці, кільце довкола чужої фігури.
function Board2D:drawTargets()
	self.targetLayer:ClearAllChildren()
	for _, target in ipairs(self.targets) do
		local square = make("Frame", {
			Name = Chess.squareName(target.to),
			BackgroundTransparency = 1,
			Position = self:place(target.to),
			Size = CELL,
			Parent = self.targetLayer,
		})
		local spot = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = if target.takes then UDim2.fromScale(0.84, 0.84) else UDim2.fromScale(0.3, 0.3),
			BackgroundColor3 = TARGET,
			BackgroundTransparency = if target.takes then 1 else 0.45,
			BorderSizePixel = 0,
			Parent = square,
		}, {
			make("UICorner", { CornerRadius = ROUND }),
		})
		if target.takes then
			make("UIStroke", {
				Color = TARGET,
				Transparency = 0.45,
				Thickness = math.max(2, math.floor(self.size / 8 * 0.09)),
				Parent = spot,
			})
		end
	end
end

---------------------------------------------------------------------------
-- Рух
---------------------------------------------------------------------------

function Board2D:slide(label, from, to, delay)
	label.Position = self:place(from)
	label.ZIndex = 2 -- понад фігурами, що стоять
	local info = TweenInfo.new(Motions.MOVE, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, delay)
	TweenService:Create(label, info, { Position = self:place(to) }):Play()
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
function Board2D:animate(before, from, to)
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
	if before[victimSquare] ~= 0 then
		-- Збита фігура стоїть, доки до неї не долетять.
		local ghost = self:addPiece(victimSquare, before[victimSquare], self.ghostLayer)
		task.delay(Motions.MOVE, function()
			ghost:Destroy()
		end)
	end

	self:slide(self.pieces[to], from, to, 0)
	if final ~= mover then -- пішак перетворюється, коли дійде
		setPiece(self.pieces[to], mover)
		self:later(Motions.MOVE, to, function(label)
			setPiece(label, final)
		end)
	end
	if kind == Chess.KING and math.abs(to - from) == 2 then
		local rookFrom = if to > from then from + 3 else from - 4
		local rook = self.pieces[(from + to) // 2]
		if rook then
			self:slide(rook, rookFrom, (from + to) // 2, Motions.ROOK_DELAY)
		end
	end
end

---------------------------------------------------------------------------
-- Що каже BoardView
---------------------------------------------------------------------------

-- Позиція дошки view змінилася. animated: це один хід, який варто показати рухом.
function Board2D:apply(view, animated)
	local before = self.squares
	self.squares = table.clone(view.state.board)
	self.from, self.to = view.from, view.to
	self.check = if view.inCheck then Chess.kingSquare(view.state, view.state.turn) else nil
	self:drawPieces()
	self:drawMarks()
	if animated and before and self.visible then
		self:animate(before, self.from, self.to)
	end
end

-- targets: список { to = клітинка, takes = чи це взяття }.
function Board2D:showSelection(sq, targets)
	self.selected, self.targets = sq, targets
	self:drawMarks()
	self:drawTargets()
end

function Board2D:showTraitors(squares)
	self.traitors = squares
	self:drawMarks()
end

function Board2D:refreshVisibility()
	self.visible = self.enabled and self.view ~= nil
	self.gui.Enabled = self.visible
end

-- За якою дошкою сидить гравець і яким кольором; nil — він устав.
function Board2D:attach(view, side)
	self.view, self.side = view, side or "w"
	self.squares, self.from, self.to, self.check = nil, nil, nil, nil
	self.selected, self.targets, self.traitors = nil, {}, {}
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
