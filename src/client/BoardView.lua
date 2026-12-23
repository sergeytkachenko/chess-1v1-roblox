-- Показує фігури однієї дошки: розставляє, анімує ходи, підсвічує клітинки.
-- Позицію бере з атрибута Position, який публікує сервер.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Chess = require(ReplicatedStorage.Shared.Chess)
local Config = require(ReplicatedStorage.Shared.Config)
local PieceBuilder = require(ReplicatedStorage.Shared.PieceBuilder)
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local Effects = require(script.Parent:WaitForChild("Effects"))
local Motions = require(script.Parent:WaitForChild("Motions"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))

local BoardView = {}
BoardView.__index = BoardView

local TRAY_SCALE = 0.62
local FULL_SET = { 8, 2, 2, 2, 1 }
local HOVER_HEIGHT = 0.5 -- на скільки піднято вибрану фігуру

local MARKS = {
	last = { color = Color3.fromRGB(250, 214, 80), transparency = 0.5, height = 0.03 },
	check = { color = Color3.fromRGB(230, 50, 40), transparency = 0.25, height = 0.05 },
	selected = { color = Color3.fromRGB(80, 200, 120), transparency = 0.3, height = 0.07 },
	move = { color = Color3.fromRGB(50, 160, 90), transparency = 0.15, height = 0.09, radius = 0.6 },
	capture = { color = Color3.fromRGB(230, 70, 50), transparency = 0.3, height = 0.09, radius = 1.8 },
	traitor = { color = Color3.fromRGB(170, 80, 230), transparency = 0.2, height = 0.06 },
	-- Ходи наперед сині, як у chessground.
	premove = { color = Color3.fromRGB(70, 110, 220), transparency = 0.3, height = 0.04 },
	plan = { color = Color3.fromRGB(70, 110, 220), transparency = 0.15, height = 0.09, radius = 0.6 },
	planCapture = { color = Color3.fromRGB(70, 110, 220), transparency = 0.4, height = 0.09, radius = 1.8 },
}

local function newFolder(name, parent)
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

function BoardView.new(model, parent)
	local folder = newFolder(model.Name, parent)
	return setmetatable({
		model = model,
		origin = model:GetAttribute("Origin"),
		pieceFolder = newFolder("Pieces", folder),
		trayFolder = newFolder("Tray", folder),
		markFolders = {
			position = newFolder("PositionMarks", folder),
			selection = newFolder("SelectionMarks", folder),
			traitor = newFolder("TraitorMarks", folder),
			premove = newFolder("PremoveMarks", folder),
		},
		flat = nil, -- плоска дошка (Board2D), якщо за цією дошкою сидить гравець
		pieces = {}, -- [клітинка] = { model, piece }
		audible = false, -- звук чути лише на своїй дошці
		onDefect = nil, -- функція(клітинка, фігура): щойно почалася сцена зради
		traySignature = "",
		traitorSignature = "",
		hovering = nil, -- { sq, record }: піднята фігура
	}, BoardView)
end

---------------------------------------------------------------------------
-- Фігури
---------------------------------------------------------------------------

function BoardView:squarePosition(sq)
	return self.origin * Config.squareOffset(sq)
end

function BoardView:pieceCFrame(sq, piece)
	return self.origin
		* CFrame.new(Config.squareOffset(sq))
		* CFrame.Angles(0, if piece > 0 then 0 else math.pi, 0)
end

function BoardView:place(sq, piece)
	local model = PieceBuilder.create(piece)
	model:PivotTo(self:pieceCFrame(sq, piece))
	model.Parent = self.pieceFolder
	self.pieces[sq] = { model = model, piece = piece }
end

function BoardView:rebuild(board)
	self.pieceFolder:ClearAllChildren()
	self.pieces = {}
	for sq = 1, 64 do
		if board[sq] ~= 0 then
			self:place(sq, board[sq])
		end
	end
end

-- Збита фігура відлітає в напрямку удару й тане.
function BoardView:knockAway(victim, square, direction)
	Motions.settle(victim) -- недограна анімація могла б замінити модель
	local parts = victim.model:GetChildren()
	for _, part in ipairs(parts) do
		part.CanQuery = false
	end
	local pose = Motions.knock(self:pieceCFrame(square, victim.piece), direction)
	Motions.play(victim, Motions.KNOCK_END, function(t)
		local transparency = Motions.knockFade(t)
		for _, part in ipairs(parts) do
			part.Transparency = transparency
		end
		return pose(t)
	end, {
		{ Motions.KNOCK_END, function() victim.model:Destroy() end },
	})
end

-- onLand: що ще зробити, коли фігура стане на клітинку.
function BoardView:animateMove(from, to, board, onLand)
	local mover = self.pieces[from]
	local kind = math.abs(mover.piece)
	local start, landing = self:squarePosition(from), self:squarePosition(to)

	local victimSquare = to
	if kind == Chess.PAWN and not self.pieces[to] and Chess.fileOf(from) ~= Chess.fileOf(to) then
		victimSquare = to - 8 * math.sign(mover.piece) -- взяття на проході
	end
	local victim = self.pieces[victimSquare]
	local castling = kind == Chess.KING and math.abs(to - from) == 2
	if victim then
		self.pieces[victimSquare] = nil
		self:knockAway(victim, victimSquare, (landing - start).Unit)
	end

	self.pieces[from] = nil
	self.pieces[to] = mover
	local promoted = board[to] ~= mover.piece
	local goal = self:pieceCFrame(to, mover.piece)
	local arc = if kind == Chess.KNIGHT then 6 elseif victim then 3.5 elseif kind == Chess.KING then 1 else 2

	local audible = self.audible and not (self.flat and self.flat.visible)
	local cues = {
		{ Motions.MOVE, function()
			if victim then
				local colors = Config.COLORS
				Effects.capture(self:squarePosition(victimSquare), if victim.piece > 0 then colors.whiteTrim else colors.blackTrim)
			end
			if promoted then
				Effects.beam(landing)
			elseif not victim then
				Effects.dust(landing)
			end
			if audible then
				Sounds.play(if victim then "capture" elseif castling then "castle" else "move")
			end
			onLand()
		end },
	}
	if promoted then
		table.insert(cues, { Motions.PROMOTE, function()
			self:swapModel(mover)
			Effects.promotion(landing, mover.model)
			if audible then
				Sounds.play("promote")
			end
		end })
		Motions.play(mover, Motions.PROMOTE_END, Motions.promote(start, goal, arc), cues)
	else
		Motions.play(mover, Motions.MOVE, Motions.leap(start, goal, arc), cues)
	end
	mover.piece = board[to]

	if castling then
		local rookFrom = if to > from then from + 3 else from - 4
		local rookTo = (from + to) // 2
		local rook = self.pieces[rookFrom]
		if rook then
			self.pieces[rookFrom] = nil
			self.pieces[rookTo] = rook
			local leap = Motions.leap(
				self:squarePosition(rookFrom),
				self:pieceCFrame(rookTo, rook.piece),
				8, -- тура перестрибує короля
				Motions.ROOK_DELAY
			)
			local finish = Motions.ROOK_DELAY + Motions.MOVE
			Motions.play(rook, finish, leap, {
				{ finish, function() Effects.dust(self:squarePosition(rookTo)) end },
			})
		end
	end

	self:reconcile(board)
end

-- Ставить на місце старої моделі нову: інший колір або інша фігура.
function BoardView:swapModel(record)
	local old = record.model
	record.model = PieceBuilder.create(record.piece)
	record.model:ScaleTo(old:GetScale())
	record.model:PivotTo(old:GetPivot())
	record.model.Parent = self.pieceFolder
	old:Destroy()
end

function BoardView:animateDefection(sq, state)
	local board = state.board
	local record = self.pieces[sq]
	local position = self:squarePosition(sq)
	Motions.settle(record)
	self.hovering = nil
	record.piece = board[sq]
	local kingSquare = Chess.kingSquare(state, -math.sign(record.piece)) -- кого зрадили
	local rest = self:pieceCFrame(sq, record.piece)
	local accusing = CFrame.lookAt(position, self:squarePosition(kingSquare))

	Effects.charge(position, record.model, Motions.SWAP)
	if not self.audible then
		Effects.beacon(self.origin, Motions.SCENE)
	end
	Motions.play(record, Motions.SCENE, Motions.betray(rest, accusing), {
		{ Motions.SWAP, function()
			self:swapModel(record)
			Effects.flash(position + Vector3.yAxis * 4, record.model)
		end },
		{ Motions.SLAM, function()
			Effects.slam(position)
			if self.audible then
				CameraRig.shake()
			end
			local king = self.pieces[kingSquare]
			if king then
				Motions.play(king, Motions.STARTLE, Motions.startle(self:pieceCFrame(kingSquare, king.piece)))
			end
		end },
	})
	if self.audible then
		Sounds.play("betrayal")
	end
	if self.onDefect then
		self.onDefect(sq, record.piece)
	end
	self:reconcile(board)
end

-- Шах: король тремтить, а після спалахів клітинка лишається червоною.
-- Мат: король падає до середини дошки, щоб не звалитися з краю.
function BoardView:alarmKing(sq, mated)
	local alarmed = self.position
	local record = self.pieces[sq]
	local position, rest = self:squarePosition(sq), self:pieceCFrame(sq, record.piece)
	if mated then
		self:mark(self.markFolders.position, sq, "check")
		local direction = self.origin.RightVector * (if Chess.fileOf(sq) <= 4 then 1 else -1)
		Motions.play(record, Motions.TOPPLE_END, Motions.topple(rest, direction), {
			{ Motions.MATE_TOUCH, function()
				Effects.mate(position, direction)
				if self.audible then
					Sounds.play("mate")
				end
			end },
		})
	else
		Effects.check(position)
		Motions.play(record, Motions.SHIVER, Motions.shiver(rest), {
			{ Motions.SHIVER, function()
				if self.position == alarmed then
					self:mark(self.markFolders.position, sq, "check")
				end
			end },
		})
	end
end

-- Якщо картинка все ж розійшлася з позицією сервера, розставляємо заново.
function BoardView:reconcile(board)
	for sq = 1, 64 do
		local record = self.pieces[sq]
		if (if record then record.piece else 0) ~= board[sq] then
			self:rebuild(board)
			return
		end
	end
end

-- Збиті фігури стоять обабіч дошки.
-- joined: які фігури вже перейшли до білих [1] і чорних [-1]; без нього — як зараз на сервері.
function BoardView:showTray(board, joined)
	local present = {}
	for sq = 1, 64 do
		present[board[sq]] = (present[board[sq]] or 0) + 1
	end
	-- Фігура, що зрадила, не збита: вона просто перейшла до іншого кольору.
	joined = joined or { [1] = self.model:GetAttribute("WhiteBetrayed"), [-1] = self.model:GetAttribute("BlackBetrayed") }
	local lost = { [1] = {}, [-1] = {} }
	for _, color in ipairs({ 1, -1 }) do
		local promoted = 0
		for kind = Chess.QUEEN, Chess.PAWN, -1 do
			local expected = FULL_SET[kind]
				+ (if joined[color] == kind then 1 else 0)
				- (if joined[-color] == kind then 1 else 0)
			local missing = expected - (present[kind * color] or 0)
			if kind == Chess.PAWN then
				missing -= promoted -- ці пішаки не збиті, а перетворені
			elseif missing < 0 then
				promoted -= missing
			end
			for _ = 1, missing do
				table.insert(lost[color], kind * color)
			end
		end
	end

	local signature = table.concat(lost[1], ",") .. "|" .. table.concat(lost[-1], ",")
	if signature == self.traySignature then
		return
	end
	self.traySignature = signature
	self.trayFolder:ClearAllChildren()
	for color, list in pairs(lost) do
		for i, piece in ipairs(list) do
			local column, row = (i - 1) % 2, (i - 1) // 2
			local x, z = 18.9 + column * 2.4, 15 - row * 2.6
			local model = PieceBuilder.create(piece)
			model:ScaleTo(TRAY_SCALE)
			-- Збиті чорні стоять праворуч від білих, збиті білі — праворуч від чорних.
			model:PivotTo(self.origin * CFrame.Angles(0, if color < 0 then 0 else math.pi, 0) * CFrame.new(x, -0.15, z))
			model.Parent = self.trayFolder
		end
	end
end

---------------------------------------------------------------------------
-- Підсвітка
---------------------------------------------------------------------------

function BoardView:mark(folder, sq, style)
	local settings = MARKS[style]
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.CastShadow = false
	-- Суцільна неонова клітинка засвічує дошку, тому світяться лише кружечки ходів.
	part.Material = if settings.radius then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Color = settings.color
	part.Transparency = settings.transparency
	local cframe = self.origin * CFrame.new(Config.squareOffset(sq) + Vector3.yAxis * settings.height)
	if settings.radius then
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(0.08, settings.radius * 2, settings.radius * 2)
		part.CFrame = cframe * CFrame.Angles(0, 0, math.pi / 2)
	else
		part.Size = Vector3.new(Config.SQUARE, 0.06, Config.SQUARE)
		part.CFrame = cframe
	end
	part.Parent = folder
	return part
end

-- Піднімає вибрану фігуру, а попередню ставить на місце, якщо вона ще там.
function BoardView:hover(sq)
	local last = self.hovering
	if last and last.sq == sq and last.record == self.pieces[sq] then
		return
	end
	self.hovering = nil
	if last and self.pieces[last.sq] == last.record then
		Motions.play(last.record, Motions.HOVER, Motions.hover(self:pieceCFrame(last.sq, last.record.piece), HOVER_HEIGHT, 0))
	end
	local record = sq and self.pieces[sq]
	if record then
		self.hovering = { sq = sq, record = record }
		Motions.play(record, Motions.HOVER, Motions.hover(self:pieceCFrame(sq, record.piece), 0, HOVER_HEIGHT))
	end
end

-- moves: список ходів вибраної фігури. planned: це ходи наперед, а не легальні ходи цієї миті.
function BoardView:showSelection(sq, moves, planned)
	local folder = self.markFolders.selection
	folder:ClearAllChildren()
	self:hover(sq)
	local targets, seen = {}, {}
	for _, move in ipairs(if sq then moves else {}) do
		local _, to = Chess.decode(move)
		if not seen[to] then -- перетворення дає чотири ходи на одну клітинку
			seen[to] = true
			local takes = self.state.board[to] ~= 0
				or (to == self.state.ep and math.abs(self.state.board[sq]) == Chess.PAWN)
			targets[#targets + 1] = { to = to, takes = takes, planned = planned }
		end
	end
	if sq then
		self:mark(folder, sq, "selected")
		for _, target in ipairs(targets) do
			local style = if planned
				then (if target.takes then "planCapture" else "plan")
				else (if target.takes then "capture" else "move")
			Effects.grow(self:mark(folder, target.to, style))
		end
	end
	if self.flat then
		self.flat:showSelection(sq, targets)
	end
end

-- Хід наперед, що чекає своєї черги: { from, to } або nil.
function BoardView:showPremove(planned)
	local folder = self.markFolders.premove
	folder:ClearAllChildren()
	if planned then
		self:mark(folder, planned.from, "premove")
		self:mark(folder, planned.to, "premove")
	end
	if self.flat then
		self.flat:showPremove(planned)
	end
end

-- Фіолетові клітинки режиму «Зрадник»: кого можна вибрати, де стоїть твій зрадник,
-- а після партії — де ховалися обидва.
-- Їх бачить лише власник цього екрана.
function BoardView:showTraitors(squares)
	local signature = table.concat(squares, " ")
	if signature == self.traitorSignature then
		return
	end
	self.traitorSignature = signature
	local folder = self.markFolders.traitor
	folder:ClearAllChildren()
	for order, sq in ipairs(squares) do
		local part = self:mark(folder, sq, "traitor")
		if #squares > 1 then -- кілька клітинок спалахують по черзі, разом із картками у вікні
			Effects.appear(part, 0.23 + order * 0.12)
		end
	end
	if self.flat then
		self.flat:showTraitors(squares)
	end
end

-- Застосовує позицію із сервера. Повертає true, якщо вона змінилася.
-- joined: під час розбору партії — які фігури на цю мить уже зрадили (див. showTray).
-- Зраду в розборі показуємо без сцени: фігура просто міняє колір.
function BoardView:apply(position, joined)
	if not position or position == self.position then
		return false
	end
	self.position = position
	local fields = string.split(position, ";")
	local gameId, ply = tonumber(fields[1]), tonumber(fields[2])
	local from, to = tonumber(fields[3]), tonumber(fields[4])
	local state = Chess.fromFen(fields[5])
	local board = state.board

	local animated = gameId == self.gameId
		and ply == self.ply + 1
		and self.pieces[from] ~= nil
		and not (joined and from == to)
	if animated then
		if from == to then
			self:animateDefection(to, state)
		else
			self:animateMove(from, to, board, function()
				-- Якщо позиція вже інша, то шах минув.
				if self.inCheck and self.position == position then
					self:alarmKing(Chess.kingSquare(state, state.turn), #Chess.legalMoves(state) == 0)
				end
			end)
		end
	else
		self:rebuild(board)
	end
	self.gameId, self.ply, self.state = gameId, ply, state
	self.from, self.to = from, to
	self:showTray(board, joined)

	local folder = self.markFolders.position
	folder:ClearAllChildren()
	if from > 0 then
		self:mark(folder, from, "last")
		if to ~= from then
			self:mark(folder, to, "last")
		end
	end
	self.inCheck = Chess.inCheck(state)
	if self.inCheck and not (animated and from ~= to) then -- після ходу підсвітку вмикає alarmKing
		self:mark(folder, Chess.kingSquare(state, state.turn), "check")
	end
	if self.flat then
		self.flat:apply(self, animated)
	end
	self:showSelection(nil)
	return true
end

-- Яка клітинка під точкою екрана: можна тицяти і в клітинку, і в саму фігуру.
function BoardView:pick(screenPosition)
	if self.flat and self.flat.visible then
		return self.flat:pick(screenPosition)
	end
	local camera = workspace.CurrentCamera
	local ray = camera:ScreenPointToRay(screenPosition.X, screenPosition.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { self.pieceFolder, self.model.Squares }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 500, params)
	if not hit then
		return nil
	end
	if hit.Instance.Parent == self.model.Squares then
		return tonumber(hit.Instance.Name)
	end
	for sq, record in pairs(self.pieces) do
		if record.model == hit.Instance.Parent then
			return sq
		end
	end
	return nil
end

return BoardView
