-- Точка входу клієнта: показує всі дошки, а на своїй дає ходити.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Chess = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Chess"))
local Config = require(ReplicatedStorage.Shared:WaitForChild("Config"))
local BoardView = require(script.Parent:WaitForChild("BoardView"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local action = remotes:WaitForChild("Action")

player.PlayerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor

local CAMERA_NAMES = { angle = "Angled camera", top = "Top camera", free = "Free camera" }

local views = {} -- усі дошки
local mine, side -- дошка, за якою сидить гравець, і його колір
local selected -- вибрана клітинка
local legal = {} -- легальні ходи поточної позиції, якщо хід наш
local sentAt -- коли відправили хід, на який сервер ще не відповів
local heardPhase -- для якої фази своєї партії вже програно звук
local secret = { gameId = 0, sq = 0 } -- мій зрадник: у якій партії й де стоїть (0 — уже немає), і яка це фігура

local PREFIX = { w = "White", b = "Black" }
local hud, betray, choose
hud = Hud.new({
	betray = function() betray() end,
	choose = function(square) choose(Chess.parseSquare(square)) end,
	bot = function(level) action:FireServer("bot", level) end,
	leave = function() action:FireServer("leave") end,
	resign = function() action:FireServer("resign") end,
	draw = function() action:FireServer("draw") end,
	rematch = function() action:FireServer("rematch") end,
	camera = function() hud:showToast(CAMERA_NAMES[CameraRig.nextMode()], Chess.ROOK) end,
	reserve = CameraRig.reserveRight,
})

remotes:WaitForChild("Toast").OnClientEvent:Connect(function(message)
	hud:showToast(message)
end)

---------------------------------------------------------------------------
-- Своя партія
---------------------------------------------------------------------------

local function findMine()
	for _, view in ipairs(views) do
		if view.model:GetAttribute("WhiteId") == player.UserId then
			return view, "w"
		elseif view.model:GetAttribute("BlackId") == player.UserId then
			return view, "b"
		end
	end
	return nil, nil
end

local function turnSide(view)
	return if view.state.turn == Chess.WHITE then "w" else "b"
end

local function canMove()
	return mine ~= nil and mine.model:GetAttribute("Phase") == "playing" and turnSide(mine) == side
end

-- Мій зрадник у цій партії або nil, якщо його ще не вибрано чи вже немає.
local function mySecret()
	return if secret.gameId == mine.gameId and secret.sq > 0 then secret.sq else nil
end

local function canChoose()
	return mine ~= nil
		and mine.model:GetAttribute("Phase") == "choosing"
		and not mine.model:GetAttribute(PREFIX[side] .. "Chosen")
end

local function candidates()
	return Chess.traitorSquares(mine.state, if side == "w" then Chess.BLACK else Chess.WHITE)
end

-- Хто мій зрадник: { kind, square }. Тип пам'ятаємо, щоб назвати його й після взяття.
local function describeSecret()
	local sq = mySecret()
	if sq then
		local kind = math.abs(mine.state.board[sq])
		if kind == Chess.KNIGHT or kind == Chess.BISHOP then
			secret.kind = kind
		end
	end
	return { kind = secret.kind or Chess.KNIGHT, square = if sq then Chess.squareName(sq) else "" }
end

-- Чи можна зараз зрадити й чому ні; nil — зрада вже позаду або режим без неї.
local function betrayal()
	local model = mine.model
	if
		model:GetAttribute("Mode") ~= "traitor"
		or model:GetAttribute("Phase") ~= "playing"
		or model:GetAttribute(PREFIX[side] .. "Betrayed") > 0
	then
		return nil
	end
	local sq, state = mySecret(), mine.state
	local result = describeSecret()
	result.move = state.full
	result.state = if not sq
		then "gone"
		elseif state.full < Config.TRAITOR.fromMove then "locked"
		elseif not canMove() then "wait"
		elseif mine.inCheck then "check"
		elseif Chess.canDefect(state, sq, Config.TRAITOR.fromMove) then "ready"
		else "blocked"
	return result
end

-- Кого можна вибрати, зліва направо так, як вони стоять на екрані: "тип:клітинка".
local function describeCandidates()
	local list = {}
	for _, sq in ipairs(candidates()) do
		table.insert(list, if side == "w" then #list + 1 else 1, math.abs(mine.state.board[sq]) .. ":" .. Chess.squareName(sq))
	end
	return list
end

local function chooseSeconds()
	return mine.model:GetAttribute("ChooseEnds") - workspace:GetServerTimeNow()
end

local function select(sq)
	selected = sq
	local moves = {}
	if sq then
		for _, move in ipairs(legal) do
			if Chess.decode(move) == sq then
				moves[#moves + 1] = move
			end
		end
	end
	if mine then
		mine:showSelection(sq, moves)
	end
end

local function refreshHud()
	if not mine then
		hud:render(nil)
		return
	end
	local model = mine.model
	local phase = model:GetAttribute("Phase")
	local winner = model:GetAttribute("Winner")
	local offer = model:GetAttribute("DrawOffer")

	hud:render({
		phase = phase,
		side = side,
		traitorMode = model:GetAttribute("Mode") == "traitor",
		rival = model:GetAttribute(if side == "w" then "BlackName" else "WhiteName"),
		turn = turnSide(mine),
		inCheck = mine.inCheck,
		moves = model:GetAttribute("Moves"),
		drawOffered = offer ~= "" and offer ~= side,
		drawPending = offer == side,
		candidates = if canChoose() then describeCandidates() else nil,
		secret = if mySecret() then describeSecret() else nil,
		betrayal = betrayal(),
		outcome = if winner == side then "win" elseif winner == "draw" then "draw" else "lose",
		result = model:GetAttribute("Result"),
	})
	if phase == "choosing" then
		hud:setCountdown(chooseSeconds())
	end
end

-- Початок і кінець партії мають свої звуки.
local function playPhaseSound()
	local phase = mine and mine.model:GetAttribute("Phase")
	if phase == heardPhase then
		return
	end
	heardPhase = phase
	if phase == "playing" then
		Sounds.play("start")
	elseif phase == "over" then
		local winner = mine.model:GetAttribute("Winner")
		Sounds.play(if winner == side then "win" elseif winner == "draw" then "draw" else "lose")
	end
end

local function refresh()
	for _, view in ipairs(views) do
		local changed = view:apply(view.model:GetAttribute("Position"))
		if changed and view == mine then
			selected, sentAt = nil, nil
			hud:hidePromotion()
			-- Мат озвучує кінець партії, тому тут лише шах посеред гри.
			if view.inCheck and view.model:GetAttribute("Phase") == "playing" then
				Sounds.play("check")
			end
		end
	end

	local newMine, newSide = findMine()
	if newMine ~= mine or newSide ~= side then
		if mine then
			mine:showSelection(nil)
			mine:showTraitors({})
			mine.audible = false
			mine.model.SignAnchor.Sign.Enabled = true
		end
		mine, side = newMine, newSide
		selected, sentAt = nil, nil
		hud:hidePromotion()
		if mine then
			mine.audible = true
			mine.model.SignAnchor.Sign.Enabled = false -- табличка заступала б дошку
			CameraRig.focus(mine.origin, side)
		else
			CameraRig.clear()
		end
		pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, mine == nil)
		end)
		-- За дошкою не ходять, а джойстик і кнопка стрибка на телефоні закривали б наші кнопки.
		GuiService.TouchControlsEnabled = mine == nil
	end

	legal = if canMove() then Chess.legalMoves(Chess.clone(mine.state)) else {}
	if not canMove() then
		select(nil)
	end
	if mine then
		mine:showTraitors(if canChoose() then candidates() else { mySecret() })
	end
	playPhaseSound()
	refreshHud()
end

---------------------------------------------------------------------------
-- Хід мишею або пальцем: спершу фігура, потім клітинка
---------------------------------------------------------------------------

local function send(from, to, promotion)
	sentAt = os.clock()
	select(nil)
	action:FireServer("move", from, to, promotion)
end

function betray()
	local state = betrayal()
	if state and state.state == "ready" and not (sentAt and os.clock() - sentAt < 2) then
		sentAt = os.clock()
		select(nil)
		hud:hidePromotion()
		action:FireServer("betray")
	end
end

-- Зрадника вибирають дотиком до фігури на дошці або у вікні.
function choose(sq)
	if canChoose() and sq and table.find(candidates(), sq) then
		Sounds.play("choose")
		action:FireServer("choose", sq)
	end
end

local function onTap(position)
	if canChoose() then
		choose(mine:pick(position))
		return
	end
	-- Якщо сервер мовчить понад дві секунди, дозволяємо спробувати ще раз.
	if not canMove() or hud.promotion.Visible or (sentAt and os.clock() - sentAt < 2) then
		return
	end
	local sq = mine:pick(position)
	if not sq then
		select(nil)
		return
	end

	if selected then
		for _, move in ipairs(legal) do
			local from, to, promotion = Chess.decode(move)
			if from == selected and to == sq then
				if promotion == 0 then
					send(from, to, 0)
				else
					hud:askPromotion(mine.state.turn, function(kind)
						if canMove() then
							send(from, to, kind)
						end
					end)
				end
				return
			end
		end
	end

	local own = mine.state.board[sq] * mine.state.turn > 0
	select(if own and sq ~= selected then sq else nil)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		onTap(input.Position)
	end
end)

---------------------------------------------------------------------------
-- Запуск
---------------------------------------------------------------------------

local pending = false
local function scheduleRefresh()
	-- Сервер міняє кілька атрибутів разом, тож оновлюємося один раз після всіх.
	if not pending then
		pending = true
		task.defer(function()
			pending = false
			refresh()
		end)
	end
end

remotes:WaitForChild("Traitor").OnClientEvent:Connect(function(gameId, sq)
	secret = { gameId = gameId, sq = sq, kind = if gameId == secret.gameId then secret.kind else nil }
	scheduleRefresh()
end)

local container = Instance.new("Folder")
container.Name = "ChessPieces"
container.Parent = workspace

local function addBoard(model)
	model:WaitForChild("Squares")
	model:WaitForChild("SignAnchor"):WaitForChild("Sign")
	views[#views + 1] = BoardView.new(model, container)
	model.AttributeChanged:Connect(scheduleRefresh)
	scheduleRefresh()
end

local boards = workspace:WaitForChild("Boards")
boards.ChildAdded:Connect(addBoard)
for _, model in ipairs(boards:GetChildren()) do
	task.spawn(addBoard, model)
end

RunService.Heartbeat:Connect(function()
	if not mine then
		return
	end
	local model = mine.model
	if model:GetAttribute("Phase") == "choosing" then
		hud:setCountdown(chooseSeconds())
	end
	local function remaining(prefix, clockSide)
		local seconds = model:GetAttribute(prefix)
		if seconds >= 0 and model:GetAttribute("Phase") == "playing" and turnSide(mine) == clockSide then
			seconds = math.max(0, seconds - (workspace:GetServerTimeNow() - model:GetAttribute("ClockStamp")))
		end
		return seconds
	end
	local white, black = remaining("WhiteClock", "w"), remaining("BlackClock", "b")
	if side == "w" then
		hud:setClocks(white, black)
	else
		hud:setClocks(black, white)
	end
end)
