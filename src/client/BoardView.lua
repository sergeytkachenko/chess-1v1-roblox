-- Показує фігури однієї дошки: розставляє, анімує ходи, підсвічує клітинки.
-- Позицію бере з атрибута Position, який публікує сервер.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Chess = require(ReplicatedStorage.Shared.Chess)
local Config = require(ReplicatedStorage.Shared.Config)
local PieceBuilder = require(ReplicatedStorage.Shared.PieceBuilder)
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local Effects = require(script.Parent:WaitForChild("Effects"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))

local BoardView = {}
BoardView.__index = BoardView

local MOVE_TIME = 0.38
local TRAY_SCALE = 0.62
local FULL_SET = { 8, 2, 2, 2, 1 }

local MARKS = {
	last = { color = Color3.fromRGB(250, 214, 80), transparency = 0.5, height = 0.03 },
	check = { color = Color3.fromRGB(230, 50, 40), transparency = 0.25, height = 0.05 },
	selected = { color = Color3.fromRGB(80, 200, 120), transparency = 0.3, height = 0.07 },
	move = { color = Color3.fromRGB(50, 160, 90), transparency = 0.15, height = 0.09, radius = 0.6 },
	capture = { color = Color3.fromRGB(230, 70, 50), transparency = 0.3, height = 0.09, radius = 1.8 },
	traitor = { color = Color3.fromRGB(170, 80, 230), transparency = 0.2, height = 0.06 },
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
		},
		pieces = {}, -- [клітинка] = { model, piece }
		audible = false, -- звук чути лише на своїй дошці
		traySignature = "",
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

-- spins: скільки обертів зробити в польоті.
function BoardView:glide(record, sq, arc, onDone, spins)
	local model = record.model
	local start, goal = model:GetPivot(), self:pieceCFrame(sq, record.piece)
	local elapsed = 0
	if record.connection then
		record.connection:Disconnect()
	end
	record.connection = RunService.RenderStepped:Connect(function(dt)
		if not model.Parent then
			record.connection:Disconnect()
			return
		end
		elapsed += dt
		local t = math.min(elapsed / MOVE_TIME, 1)
		local eased = TweenService:GetValue(t, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		local turn = CFrame.Angles(0, eased * (spins or 0) * math.pi * 2, 0)
		model:PivotTo((start:Lerp(goal, eased) + Vector3.yAxis * math.sin(t * math.pi) * arc) * turn)
		if t >= 1 then
			record.connection:Disconnect()
			if onDone then
				onDone()
			end
		end
	end)
end

local function fadeOut(record)
	local info = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, MOVE_TIME * 0.5)
	for _, part in ipairs(record.model:GetChildren()) do
		part.CanQuery = false
		TweenService:Create(part, info, { Transparency = 1 }):Play()
	end
	task.delay(MOVE_TIME * 0.5 + 0.3, record.model.Destroy, record.model)
end

function BoardView:animateMove(from, to, board)
	local mover = self.pieces[from]
	local kind = math.abs(mover.piece)

	local victimSquare = to
	if kind == Chess.PAWN and not self.pieces[to] and Chess.fileOf(from) ~= Chess.fileOf(to) then
		victimSquare = to - 8 * math.sign(mover.piece) -- взяття на проході
	end
	local victim = self.pieces[victimSquare]
	if victim then
		self.pieces[victimSquare] = nil
		fadeOut(victim)
	end

	self.pieces[from] = nil
	self.pieces[to] = mover
	local promoted = board[to] ~= mover.piece
	self:glide(mover, to, if kind == Chess.KNIGHT then 6 else 2, function()
		if promoted and self.pieces[to] == mover then
			mover.model:Destroy()
			self:place(to, mover.piece)
		end
		if victim then
			local colors = Config.COLORS
			Effects.capture(self:squarePosition(victimSquare), if victim.piece > 0 then colors.whiteTrim else colors.blackTrim)
		end
		if self.audible then
			Sounds.play(if victim then "capture" else "move")
		end
	end)
	mover.piece = board[to]

	if kind == Chess.KING and math.abs(to - from) == 2 then
		local rookFrom = if to > from then from + 3 else from - 4
		local rookTo = (from + to) // 2
		local rook = self.pieces[rookFrom]
		if rook then
			self.pieces[rookFrom] = nil
			self.pieces[rookTo] = rook
			self:glide(rook, rookTo, 5)
		end
	end

	self:reconcile(board)
end

-- Зрада: у спалаху фігура підстрибує, обертається й міняє колір.
function BoardView:animateDefection(sq, board)
	self.pieces[sq].model:Destroy()
	self:place(sq, board[sq])
	self:glide(self.pieces[sq], sq, 6, nil, 1)
	Effects.betrayal(self:squarePosition(sq), self.pieces[sq].model)
	if self.audible then
		CameraRig.shake()
		Sounds.play("betrayal")
	end
	self:reconcile(board)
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
function BoardView:showTray(board)
	local present = {}
	for sq = 1, 64 do
		present[board[sq]] = (present[board[sq]] or 0) + 1
	end
	-- Фігура, що зрадила, не збита: вона просто перейшла до іншого кольору.
	local joined = { [1] = self.model:GetAttribute("WhiteBetrayed"), [-1] = self.model:GetAttribute("BlackBetrayed") }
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
end

-- moves: список легальних ходів вибраної фігури.
function BoardView:showSelection(sq, moves)
	local folder = self.markFolders.selection
	folder:ClearAllChildren()
	if not sq then
		return
	end
	self:mark(folder, sq, "selected")
	local seen = {}
	for _, move in ipairs(moves) do
		local _, to = Chess.decode(move)
		if not seen[to] then -- перетворення дає чотири ходи на одну клітинку
			seen[to] = true
			local takes = self.state.board[to] ~= 0
				or (to == self.state.ep and math.abs(self.state.board[sq]) == Chess.PAWN)
			self:mark(folder, to, if takes then "capture" else "move")
		end
	end
end

-- Фіолетові клітинки режиму «Зрадник»: кого можна вибрати або де стоїть твій зрадник.
-- Їх бачить лише власник цього екрана.
function BoardView:showTraitors(squares)
	local folder = self.markFolders.traitor
	folder:ClearAllChildren()
	for _, sq in ipairs(squares) do
		self:mark(folder, sq, "traitor")
	end
end

-- Застосовує позицію із сервера. Повертає true, якщо вона змінилася.
function BoardView:apply(position)
	if not position or position == self.position then
		return false
	end
	self.position = position
	local fields = string.split(position, ";")
	local gameId, ply = tonumber(fields[1]), tonumber(fields[2])
	local from, to = tonumber(fields[3]), tonumber(fields[4])
	local state = Chess.fromFen(fields[5])
	local board = state.board

	local animated = gameId == self.gameId and ply == self.ply + 1 and self.pieces[from] ~= nil
	if animated then
		if from == to then
			self:animateDefection(to, board)
		else
			self:animateMove(from, to, board)
		end
	else
		self:rebuild(board)
	end
	self.gameId, self.ply, self.state = gameId, ply, state
	self:showTray(board)

	local folder = self.markFolders.position
	folder:ClearAllChildren()
	if from > 0 then
		self:mark(folder, from, "last")
		if to ~= from then
			self:mark(folder, to, "last")
		end
	end
	self.inCheck = Chess.inCheck(state)
	if self.inCheck then
		local king = Chess.kingSquare(state, state.turn)
		self:mark(folder, king, "check")
		if animated and #Chess.legalMoves(state) == 0 then
			task.delay(MOVE_TIME, Effects.mate, self:squarePosition(king))
		end
	end
	self:showSelection(nil)
	return true
end

-- Яка клітинка під точкою екрана: можна тицяти і в клітинку, і в саму фігуру.
function BoardView:pick(screenPosition)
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
