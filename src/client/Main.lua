-- Точка входу клієнта: показує всі дошки, а на своїй дає ходити.

local GuiService = game:GetService("GuiService")
local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Chess = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Chess"))
local Config = require(ReplicatedStorage.Shared:WaitForChild("Config"))
local Phrases = require(ReplicatedStorage.Shared:WaitForChild("Phrases"))
local Board2D = require(script.Parent:WaitForChild("Board2D"))
local Review = require(ReplicatedStorage.Shared:WaitForChild("Review"))
local BoardView = require(script.Parent:WaitForChild("BoardView"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local Effects = require(script.Parent:WaitForChild("Effects"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local Motions = require(script.Parent:WaitForChild("Motions"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local action = remotes:WaitForChild("Action")

player.PlayerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor

local CAMERA_NAMES = { angle = "Angled camera", flat = "2D board", top = "Top camera", free = "Free camera" }

local views = {} -- усі дошки
local mine, side -- дошка, за якою сидить гравець, і його колір
local selected -- вибрана клітинка
local legal = {} -- легальні ходи поточної позиції, якщо хід наш
local sentAt -- коли відправили хід, на який сервер ще не відповів
local premove -- { from, to }: хід наперед; зіграється сам, щойно настане наша черга
local pressed -- { sq, wasSelected }: своя фігура, на якій зараз тримають палець чи кнопку миші
local heardPuzzle
local heardPhase -- для якої фази своєї партії вже програно звук
local rushed = false
local secret = { gameId = 0, sq = 0 } -- мій зрадник: у якій партії й де стоїть (0 — уже немає), і яка це фігура

local scene -- сцена зради на моїй дошці, поки вона триває
local learned: { [string]: boolean } = {} -- що гравець уже робив у цьому сеансі, тож підказувати не треба: move, betray
local reviewed: { key: string?, game: any } = {} -- розбір партії на моїй дошці: { key, game }, щоб не читати атрибути щоразу заново
local replaying = false -- моя дошка показує не кінець партії, а якийсь хід із розбору

local MATE_PAUSE = Motions.MOVE + Motions.MATE_TOUCH + 1
local PREFIX = { w = "White", b = "Black" }
local OTHER = { w = "b", b = "w" }
local EASIER = { hard = "medium", medium = "easy" }
local PIECES = { [Chess.KNIGHT] = "knight", [Chess.BISHOP] = "bishop" }
local flat = Board2D.new() -- плоска дошка: показує ту саму партію картинками
local hud, betray, choose, send, findMove, learn, switchLanguage

local function showCamera(mode)
	flat:setEnabled(mode == "flat")
	hud:setFlat(mode == "flat")
	hud:showToast(CAMERA_NAMES[mode], Chess.ROOK)
end

hud = Hud.new({
	betray = function() betray() end,
	choose = function(square) choose(Chess.parseSquare(square)) end,
	play = function(mode, limit, increment) action:FireServer("play", mode, limit, increment) end,
	puzzles = function() action:FireServer("puzzles") end,
	puzzleHint = function() action:FireServer("puzzleHint") end,
	nextPuzzle = function() action:FireServer("nextPuzzle") end,
	bot = function(level) action:FireServer("bot", level) end,
	leave = function() action:FireServer("leave") end,
	resign = function() action:FireServer("resign") end,
	draw = function() action:FireServer("draw") end,
	rematch = function(level) action:FireServer("rematch", level) end,
	mode = function(mode) action:FireServer("setMode", mode) end,
	time = function(limit, increment) action:FireServer("setTime", limit, increment) end,
	review = function() action:FireServer("openReview") end,
	reviewJoin = function() action:FireServer("joinReview") end,
	reviewDecline = function() action:FireServer("declineReview") end,
	reviewStep = function(to) action:FireServer("stepReview", to) end,
	reviewLead = function() action:FireServer("swapLead") end,
	reviewSolo = function() action:FireServer("soloReview") end,
	reviewCall = function() action:FireServer("callReview") end,
	voice = function(line) return Sounds.speak(line) end,
	learn = function() learn() end,
	teach = function(language, topic, variant) return Sounds.teach(language, topic, variant) end,
	language = function() switchLanguage() end,
	camera = function() showCamera(CameraRig.nextMode()) end,
	flat = function() showCamera(CameraRig.toggleFlat()) end,
	reserve = function(pixels, corner)
		CameraRig.reserveRight(pixels)
		flat:reserve(pixels, corner)
	end,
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

local function readPuzzle()
	local status = if mine then mine.model:GetAttribute("Puzzle") else nil
	if not status or status == "" then
		return nil
	end
	local fields = string.split(status, ";")
	local from, to = tonumber(fields[6]) :: number, tonumber(fields[7]) :: number
	return {
		state = fields[1],
		rating = tonumber(fields[2]),
		level = tonumber(fields[3]),
		solved = tonumber(fields[4]),
		clean = fields[5] == "1",
		hint = if to > 0 then 2 elseif from > 0 then 1 else 0,
		marks = if from > 0 then { from = from, to = if to > 0 then to else from } else nil,
		started = mine.ply > 0,
	}
end

local function canMove()
	if not mine or scene or turnSide(mine) ~= side then
		return false
	end
	local puzzle = readPuzzle()
	return mine.model:GetAttribute("Phase") == "playing" or (puzzle ~= nil and puzzle.state == "solve")
end

-- Суперник думає, тож можна задумати хід наперед.
local function canPremove()
	return mine ~= nil and mine.model:GetAttribute("Phase") == "playing" and turnSide(mine) ~= side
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

-- Чи може вибрана фігура побити мого ж зрадника.
local function threatensSecret()
	local target = mySecret()
	for _, move in ipairs(if target then legal else {}) do
		local from, to = Chess.decode(move)
		if from == selected and to == target then
			return true
		end
	end
	return false
end

-- Одна підказка саме для цієї миті або nil.
local function hint()
	if not canMove() or readPuzzle() then
		return nil
	elseif selected and threatensSecret() then
		return "Careful! The purple one is your own traitor."
	elseif mine.state.full == 1 and not learned.move then
		return if selected then "Now tap a green spot." else "Your move! Tap one of your pieces."
	end
	local state = betrayal()
	if state and state.state == "ready" and not learned.betray then
		return "Your traitor is ready. Press Betray!"
	end
	return nil
end

local function select(sq)
	selected = sq
	local moves, planned = {}, false
	if sq and canPremove() then
		planned = true
		for _, to in ipairs(Chess.premoveTargets(mine.state, sq)) do
			moves[#moves + 1] = Chess.encode(sq, to, 0)
		end
	elseif sq then
		for _, move in ipairs(legal) do
			if Chess.decode(move) == sq then
				moves[#moves + 1] = move
			end
		end
	end
	if mine then
		mine:showSelection(sq, moves, planned)
		hud:setHint(hint())
	end
end

local function setPremove(planned)
	premove = planned
	if mine then
		mine:showPremove(planned)
	end
end

-- Зрадник сторони owner після партії: { kind, home, fate, detail } або nil.
local function revealed(owner)
	local kind, home, fate, detail = string.match(mine.model:GetAttribute(PREFIX[owner] .. "Traitor") or "", "(%d):(%w+):(%a+):(%w+)")
	return if kind then { kind = tonumber(kind), home = home, fate = fate, detail = detail } else nil
end

-- Що приємного згадати про партію, навіть якщо її програно.
local function highlight(moves)
	local traitor = revealed(side)
	if traitor and traitor.fate == "betrayed" then
		return "Best moment: betrayal on move " .. traitor.detail .. "!"
	end
	local played, captures = 0, 0
	for index, san in ipairs(if moves == "" then {} else string.split(moves, " ")) do
		if (index % 2 == 1) == (side == "w") then
			played += 1
			captures += if string.find(san, "x", 1, true) then 1 else 0
		end
	end
	if captures > 0 then
		return "You captured " .. captures .. (if captures == 1 then " piece!" else " pieces!")
	end
	return "Moves you played: " .. played
end

-- Рівень слабшого бота, якщо гравець програв боту, а слабший є.
local function easierBot(outcome)
	local rival = PREFIX[OTHER[side]]
	if outcome ~= "lose" or mine.model:GetAttribute(rival .. "Id") ~= 0 then
		return nil
	end
	for level, name in pairs(Config.BOT_NAMES) do
		if name == mine.model:GetAttribute(rival .. "Name") then
			return EASIER[level]
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- Обличчя суперника й розбір партії
---------------------------------------------------------------------------

-- Портрет гравця або звірятко бота з настроєм і реплікою; nil, поки суперника немає.
local function rivalFace(model, phase, winner, moves)
	local rival = PREFIX[OTHER[side]]
	local level, id = model:GetAttribute(rival .. "Bot") or "", model:GetAttribute(rival .. "Id")
	if level == "" then
		return if id ~= 0 then { userId = id, mood = "idle" } else nil
	end
	local lines = Config.BOT_LINES
	local face = { animal = Config.BOT_ANIMALS[level], mood = "idle" }
	if phase == "over" then
		face.mood = if winner == OTHER[side] then "happy" elseif winner == side then "sad" else "idle"
		face.line = lines.over
	elseif phase == "playing" then
		local myTurn = turnSide(mine) == side
		if not myTurn then
			face.mood, face.line = "thinking", lines.thinking
		end
		local sans = if moves == "" then {} else string.split(moves, " ")
		local last = sans[#sans]
		local betrayed = last ~= nil and string.sub(last, 1, 9) == "Betrayal:"
		if last and (betrayed or string.find(last, "[x+#]")) then
			-- Якщо тепер мій хід, то взяв, оголосив шах чи зрадив бот, і він радіє. Інакше дісталося йому.
			face.event = {
				key = mine.gameId .. ":" .. #sans,
				mood = if myTurn then "happy" elseif betrayed then "surprised" else "sad",
				line = if myTurn then lines.happy else lines.sad,
			}
		end
	end
	return face
end

-- Розбір партії на моїй дошці або nil, якщо його ще ніхто не відкривав.
local function readReview()
	local model = mine.model
	if model:GetAttribute("Phase") ~= "over" or (model:GetAttribute("Review") or "") == "" then
		return nil
	end
	local plies, marks = model:GetAttribute("ReviewPlies"), model:GetAttribute("ReviewMarks")
	local evals, better = model:GetAttribute("ReviewEvals"), model:GetAttribute("ReviewBetter")
	local key = table.concat({ plies, marks, evals, better }, "|")
	if key ~= reviewed.key then
		local game = Review.read(plies, model:GetAttribute("Moves"), marks, evals, better)
		game.positions = Review.positions(game.plies)
		reviewed = { key = key, game = game }
	end
	return reviewed.game
end

-- Що показує моя дошка під час розбору: позиція для BoardView, хто на цю мить уже зрадив
-- і чи це ще не кінець партії. nil — дошка показує саму партію.
local function replay()
	if not mine then
		return nil
	end
	local model, prefix = mine.model, PREFIX[side]
	local game = readReview()
	if not game or not game.ready or model:GetAttribute(prefix .. "Review") == "" then
		return nil
	end
	local at = model:GetAttribute(prefix .. "ReviewAt")
	local entry = game.positions[at]
	if not entry then
		return nil
	end
	local gameId = string.match(model:GetAttribute("Position"), "^%d+")
	return table.concat({ gameId, at, entry.from, entry.to, entry.fen }, ";"), entry.joined, at < game.count
end

-- Мій розбір для вікна (див. HudReview) або nil, якщо я його не відкривав.
local function describeReview(model, winner)
	local game = readReview()
	local role = model:GetAttribute(PREFIX[side] .. "Review")
	if not game or role == "" then
		return nil
	end
	local rival = OTHER[side]
	local rivalId = model:GetAttribute(PREFIX[rival] .. "Id")
	local invite = model:GetAttribute("ReviewInvite")
	return {
		role = role,
		at = model:GetAttribute(PREFIX[side] .. "ReviewAt"),
		progress = model:GetAttribute("ReviewProgress"),
		game = game,
		winner = winner,
		invite = if invite == side then "me" elseif invite == rival then "them" else nil,
		partner = if rivalId ~= 0
			then {
				name = model:GetAttribute(PREFIX[rival] .. "Name"),
				userId = rivalId,
				role = model:GetAttribute(PREFIX[rival] .. "Review"),
				at = model:GetAttribute(PREFIX[rival] .. "ReviewAt"),
			}
			else nil,
	}
end

local ENDINGS = { win = true, loss = true, draw = true }
local lesson: any = { gameId = 0, key = 0, better = "" }
local lessonLanguage = Phrases.languageOf(LocalizationService.RobloxLocaleId)
local pickPhrase = Phrases.picker()

local function describeLesson(model)
	if not model:GetAttribute("Coached") then
		return nil
	end
	local current = lesson.gameId == mine.gameId
	return {
		language = lessonLanguage,
		key = lesson.key,
		topic = if current then lesson.topic else nil,
		variant = lesson.variant,
		better = if current then lesson.better else "",
	}
end

local function refreshHud()
	if not mine then
		if lesson.topic then
			lesson.topic = nil
			Sounds.teach(nil)
		end
		hud:render(nil)
		return
	end
	local puzzle = readPuzzle()
	if puzzle then
		hud:render({ phase = "puzzle", side = side, puzzle = puzzle })
		return
	end
	local model = mine.model
	local phase = model:GetAttribute("Phase")
	local winner = model:GetAttribute("Winner")
	local offer = model:GetAttribute("DrawOffer")
	local outcome = if winner == side then "win" elseif winner == "draw" then "draw" else "lose"
	local over = phase == "over"
	local rivalName = model:GetAttribute(if side == "w" then "BlackName" else "WhiteName")

	hud:render({
		phase = phase,
		side = side,
		mode = model:GetAttribute("Mode"),
		limit = model:GetAttribute("TimeLimit"),
		increment = model:GetAttribute("TimeIncrement"),
		rival = rivalName,
		face = rivalFace(model, phase, winner, model:GetAttribute("Moves")),
		canReview = over and model:GetAttribute("Moves") ~= "",
		review = if over then describeReview(model, winner) else nil,
		call = if over and model:GetAttribute("ReviewInvite") == side then rivalName else nil,
		turn = turnSide(mine),
		inCheck = mine.inCheck,
		moves = model:GetAttribute("Moves"),
		drawOffered = offer ~= "" and offer ~= side,
		drawPending = offer == side,
		candidates = if canChoose() then describeCandidates() else nil,
		secret = if mySecret() then describeSecret() else nil,
		betrayal = betrayal(),
		hint = hint(),
		lesson = describeLesson(model),
		outcome = outcome,
		result = model:GetAttribute("Result"),
		highlight = if over then highlight(model:GetAttribute("Moves")) else "",
		easier = if over then easierBot(outcome) else nil,
		myTraitor = if over then revealed(side) else nil,
		theirTraitor = if over then revealed(OTHER[side]) else nil,
	})
	if phase == "choosing" then
		hud:setCountdown(chooseSeconds())
	end
end

local function playEnding(ending)
	if not (mine.inCheck and #Chess.legalMoves(Chess.clone(mine.state)) == 0) then
		Sounds.play(ending)
		return
	end
	local board, gameId, phase = mine, mine.gameId, heardPhase
	task.delay(MATE_PAUSE, function()
		if mine == board and board.gameId == gameId and heardPhase == phase then
			Sounds.play(ending)
		end
	end)
end

-- Початок і кінець партії мають свої звуки.
local function playPhaseSound()
	local phase = mine and mine.model:GetAttribute("Phase")
	if phase == heardPhase then
		return
	end
	heardPhase = phase
	if phase == "playing" then
		rushed = false
		Sounds.play("start")
	elseif phase == "over" then
		local winner = mine.model:GetAttribute("Winner")
		local ending = if winner == side then "win" elseif winner == "draw" then "draw" else "lose"
		playEnding(ending)
	end
end

local function playPuzzleSound()
	local puzzle = readPuzzle()
	local state = if puzzle then puzzle.state else nil
	if state == heardPuzzle then
		return
	end
	heardPuzzle = state
	if state == "wrong" then
		Sounds.play("illegal")
	elseif state == "solved" then
		playEnding("win")
	end
end

local function endScene()
	scene = nil
	hud:hideScene()
end

-- Де ховалися зрадники, що так і не зрадили: після партії їх показуємо обом.
local function hiddenTraitors()
	local squares = {}
	for owner in pairs(OTHER) do
		local traitor = revealed(owner)
		if traitor and traitor.fate == "hidden" then
			squares[#squares + 1] = Chess.parseSquare(traitor.detail)
		end
	end
	return squares
end

local function refresh()
	replaying = false
	for _, view in ipairs(views) do
		local position, joined = view.model:GetAttribute("Position"), nil
		if view == mine then
			local shown, was, earlier = replay()
			if shown then
				position, joined, replaying = shown, was, earlier
			end
		end
		local changed = view:apply(position, joined)
		if changed and view == mine then
			selected, sentAt = nil, nil
			hud:hidePromotion()
			-- Мат озвучує кінець партії, тому тут лише шах посеред гри.
			local puzzle = readPuzzle()
			if view.inCheck and (view.model:GetAttribute("Phase") == "playing" or (puzzle and puzzle.state ~= "solved")) then
				Sounds.play("check")
			end
		end
	end

	local newMine, newSide = findMine()
	if newMine ~= mine or newSide ~= side then
		if mine then
			mine:showSelection(nil)
			setPremove(nil)
			mine:showTraitors({})
			mine.audible = false
			mine.flat = nil
			mine.model.SignAnchor.Sign.Enabled = true
			endScene()
		end
		mine, side = newMine, newSide
		flat:attach(mine, side)
		selected, sentAt = nil, nil
		hud:hidePromotion()
		if mine then
			mine.audible = true
			mine.flat = flat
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
	if not canMove() and not canPremove() then
		select(nil)
	end
	if premove and canMove() then
		-- Настала наша черга: задуманий хід грається сам, якщо він іще можливий. Пішак стає ферзем.
		local planned = premove
		setPremove(nil)
		local promotion = findMove(planned.from, planned.to)
		if promotion then
			send(planned.from, planned.to, if promotion == 0 then 0 else Chess.QUEEN)
		end
	elseif premove and mine.model:GetAttribute("Phase") ~= "playing" then
		setPremove(nil)
	end
	if mine then
		-- У розборі зрадників показуємо лише в кінцевій позиції: раніше вони стояли деінде.
		mine:showTraitors(if canChoose()
			then candidates()
			elseif mine.model:GetAttribute("Phase") ~= "over" then { mySecret() }
			elseif replaying then {}
			else hiddenTraitors())
	end
	local puzzle = readPuzzle()
	if puzzle then
		mine:showPremove(puzzle.marks)
	end
	playPhaseSound()
	playPuzzleSound()
	refreshHud()
end

---------------------------------------------------------------------------
-- Хід мишею або пальцем: спершу фігура, потім клітинка. На плоскій дошці фігуру можна й перетягнути.
---------------------------------------------------------------------------

function send(from, to, promotion)
	sentAt = os.clock()
	learned.move = true
	select(nil)
	action:FireServer("move", from, to, promotion)
end

-- Чи є легальний хід із from на to: nil — немає, інакше 0 або фігура перетворення (тоді їх чотири).
function findMove(from, to)
	for _, move in ipairs(legal) do
		local moveFrom, moveTo, promotion = Chess.decode(move)
		if moveFrom == from and moveTo == to then
			return promotion
		end
	end
	return nil
end

-- Іде фігурою з from на to. Каже, що вийшло: "sent" — хід пішов на сервер, "asked" — питаємо,
-- ким стане пішак, "planned" — хід задумано наперед, nil — так піти не можна.
local function go(from, to)
	if canPremove() then
		if not table.find(Chess.premoveTargets(mine.state, from), to) then
			return nil
		end
		select(nil)
		setPremove({ from = from, to = to })
		Sounds.play("premove")
		return "planned"
	end
	local promotion = findMove(from, to)
	if promotion == nil then
		return nil
	elseif promotion == 0 then
		send(from, to, 0)
		return "sent"
	end
	hud:askPromotion(mine.state.turn, function(kind)
		if canMove() then
			send(from, to, kind)
		end
	end)
	return "asked"
end

function betray()
	local state = betrayal()
	if state and state.state == "ready" and not (sentAt and os.clock() - sentAt < 2) then
		sentAt = os.clock()
		learned.betray = true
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

local function onPress(position)
	pressed = nil
	if canChoose() then
		choose(mine:pick(position))
		return
	end
	local moving = canMove()
	-- Якщо сервер мовчить понад дві секунди, дозволяємо спробувати ще раз.
	if not (moving or canPremove()) or hud.promotion.Visible or (moving and sentAt and os.clock() - sentAt < 2) then
		return
	end
	local sq = mine:pick(position)
	if not sq then
		select(nil)
		return
	end
	if premove then
		setPremove(nil) -- дотик до дошки скасовує задуманий хід
	end
	if selected and selected ~= sq and go(selected, sq) then
		return
	end

	local own = mine.state.board[sq] * (if side == "w" then Chess.WHITE else Chess.BLACK) > 0
	if not own then
		if selected then
			Sounds.play("illegal")
		end
		select(nil)
	elseif flat.visible then
		-- На плоскій дошці фігуру беруть: вона поїде за вказівником, а що з нею робити, вирішить відпускання.
		pressed = { sq = sq, wasSelected = selected == sq }
		if selected ~= sq then
			select(sq)
		end
		flat:startDrag(sq, position)
	else
		select(if sq ~= selected then sq else nil)
	end
end

local function onRelease(position)
	local press = pressed
	pressed = nil
	if not press then
		return
	end
	local from = flat:carrying()
	local to = if from and mine then mine:pick(position) else nil
	local aimed = to and to ~= from and selected == from
	local result = if aimed then go(from, to) else nil
	if aimed and not result then
		Sounds.play("illegal")
	end
	-- Після відправленого ходу фігура лишається там, куди її поставили; інакше вертається.
	flat:endDrag(if result == "sent" then to else nil)
	-- Удруге клацнули ту саму фігуру або винесли її за дошку: вибір знято.
	if not result and press.wasSelected and selected == press.sq and (to == nil or to == press.sq) then
		select(nil)
	end
end

local function isPointer(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and isPointer(input) then
		onPress(input.Position)
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if pressed and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		flat:dragTo(input.Position)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if isPointer(input) then
		onRelease(input.Position)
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

task.spawn(Sounds.prepareLessons, lessonLanguage)

function learn()
	action:FireServer("play", "classic", 0, 0, true)
	task.spawn(function()
		for _, language in ipairs(Phrases.LANGUAGES) do
			Sounds.prepareLessons(language)
		end
	end)
end

function switchLanguage()
	lessonLanguage = Phrases.nextLanguage(lessonLanguage)
	scheduleRefresh()
end

local function hearCoach(gameId, topic, better)
	lesson = { gameId = gameId, key = lesson.key + 1, topic = topic, variant = pickPhrase(topic), better = better }
	if ENDINGS[topic] then
		hud:sayGoodbye({ language = lessonLanguage, topic = topic, variant = lesson.variant })
	else
		scheduleRefresh()
	end
end

local function movesPlayed()
	local _, count = string.gsub(mine.model:GetAttribute("Moves"), "%S+", "")
	return count
end

local lastAdvice
remotes:WaitForChild("Coach").OnClientEvent:Connect(function(gameId, topic, better, adviceAt)
	local advice = {}
	lastAdvice = advice
	local left = if adviceAt and gameId == lesson.gameId then Sounds.lessonLeft() else 0
	if left == 0 then
		hearCoach(gameId, topic, better)
		return
	end
	task.delay(left, function()
		if lastAdvice == advice and mine and mine.gameId == gameId and movesPlayed() == adviceAt then
			hearCoach(gameId, topic, better)
		end
	end)
end)

-- Зрада на дошці view: на своїй грає ціла сцена, а хто гуляє поруч, чує її тихіше.
local function onDefect(view, sq, piece)
	if view ~= mine then
		if not mine then
			Sounds.play("betrayal", 0.3)
		end
		return
	end
	local name, square = PIECES[math.abs(piece)], Chess.squareName(sq)
	local ours = (piece > 0) == (side == "w")
	local rival = mine.model:GetAttribute(PREFIX[OTHER[side]] .. "Name")
	local current = {
		setup = "Something is wrong with the " .. name .. " on " .. square .. "…",
		ours = ours,
		title = if ours then "Betrayal!" else "Betrayed!",
		text = if ours
			then "Their " .. name .. " was working for you all along!"
			else "Your own " .. name .. " was working for " .. rival .. "!",
		piece = piece,
		reveal = Motions.SLAM,
	}
	scene = current
	hud:hidePromotion()
	hud:showScene(current)
	CameraRig.closeUp(view:squarePosition(sq), Motions.SCENE - 0.3)
	Effects.darken(view:squarePosition(sq), Motions.SCENE - 0.3)
	task.delay(Motions.SCENE, function()
		if scene == current then
			endScene()
			scheduleRefresh()
		end
	end)
end

local container = Instance.new("Folder")
container.Name = "ChessPieces"
container.Parent = workspace

local function addBoard(model)
	model:WaitForChild("Squares")
	model:WaitForChild("SignAnchor"):WaitForChild("Sign")
	local view = BoardView.new(model, container)
	view.onDefect = function(sq, piece)
		onDefect(view, sq, piece)
	end
	views[#views + 1] = view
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
			-- Після зради ClockStamp ще попереду: час піде, коли закінчиться сцена.
			seconds = math.max(0, seconds - math.max(0, workspace:GetServerTimeNow() - model:GetAttribute("ClockStamp")))
		end
		return seconds
	end
	local white, black = remaining("WhiteClock", "w"), remaining("BlackClock", "b")
	local left = if side == "w" then white else black
	local low = Config.lowClock(model:GetAttribute("TimeLimit"))
	if not rushed and model:GetAttribute("Phase") == "playing" and left >= 0 and left < low then
		rushed = true
		Sounds.play("lowtime")
	end
	if side == "w" then
		hud:setClocks(white, black, low)
	else
		hud:setClocks(black, white, low)
	end
end)
