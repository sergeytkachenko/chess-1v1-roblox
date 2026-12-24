-- Одна дошка: місця гравців, партія, годинник, бот. Усі ходи перевіряє сервер.
--
-- Стан партії лежить в атрибутах моделі дошки, тож його бачать усі клієнти, зокрема глядачі
-- й ті, хто зайшов посеред партії. Тому вибір зрадника туди не потрапляє: його через tellTraitor
-- дізнається лише той, хто вибирав. Після партії обидва вибори відкриваються.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Chess = require(ReplicatedStorage.Shared.Chess)
local Config = require(ReplicatedStorage.Shared.Config)
local ChessAI = require(script.Parent.ChessAI)
local Coach = require(script.Parent.Coach)
local Funnel = require(script.Parent.Funnel)
local LiveCoach = require(script.Parent.LiveCoach)
local Puzzles = require(script.Parent.Puzzles)
local Stats = require(script.Parent.Stats)

local Match = {}
Match.__index = Match
for name, method in pairs(Puzzles) do
	Match[name] = method
end

local OTHER = { w = "b", b = "w" }
local COLOR = { w = Chess.WHITE, b = Chess.BLACK }
local WINNERS = { w = "White wins", b = "Black wins" }

local PIECE_NAMES = { [Chess.KNIGHT] = "Knight", [Chess.BISHOP] = "Bishop" } -- хто може зрадити

local DRAW_REASONS = {
	stalemate = "Stalemate: draw",
	insufficient = "Draw: checkmate is impossible",
	repetition = "Draw: same position three times",
	fifty = "Draw by the 50-move rule",
}

local byPlayer = {}

function Match.of(player)
	return byPlayer[player]
end

-- notify(player, text) — повідомлення одному гравцеві, announce(text) — усім, хто зараз не грає.
function Match.new(site, notify, tellTraitor, announce, tellCoach)
	local self = setmetatable({
		site = site,
		model = site.model,
		notify = notify,
		tellTraitor = tellTraitor,
		announce = announce,
		tellCoach = tellCoach,
		coached = false,
		mode = site.mode or "classic", -- classic, traitor
		limit = Config.CLOCK_SECONDS,
		increment = Config.CLOCK_INCREMENT,
		seats = {}, -- w/b = { player, name } або { bot, name }
		phase = "idle", -- idle, waiting, choosing, playing, over
		gameId = 0,
	}, Match)

	for side, seat in pairs(site.seats) do
		seat.prompt.Triggered:Connect(function(player)
			self:join(player, side)
		end)
	end
	self:resetBoard()
	self:showTitle()
	self:publish()
	return self
end

-- Кнопки «Play» і «Classic chess»: одразу садять за вільну дошку проти легкого бота в режимі mode.
-- Повертає false, якщо вільних дощок немає.
function Match.quickPlay(matches, player, mode, limit, increment, coached)
	if byPlayer[player] then
		return true
	end
	local wanted = if coached then "classic" elseif mode and Config.MODE_NAMES[mode] then mode else "traitor"
	local free
	for _, match in ipairs(matches) do
		if match.phase == "idle" and (not free or (match.mode == wanted and free.mode ~= wanted)) then
			free = match
		end
	end
	if not free then
		return false
	end
	free:join(player, "w")
	free:applyMode(wanted)
	free.coached = coached == true
	if not coached and Config.isTime(limit, increment) then
		free:applyTime(limit, increment)
	else
		free:applyTime(0, 0)
	end
	free:addBot(player, "easy")
	return true
end

function Match.quickPuzzles(matches, player)
	if byPlayer[player] then
		return true
	end
	for index = #matches, 1, -1 do
		local match = matches[index]
		if match.phase == "idle" then
			match:join(player, "w")
			match:startPuzzles(player)
			return true
		end
	end
	return false
end

---------------------------------------------------------------------------
-- Стан для клієнтів
---------------------------------------------------------------------------

function Match:turnSide()
	return if self.state.turn == Chess.WHITE then "w" else "b"
end

-- Зрадник цієї сторони для вікна результату: "тип:звідки:доля:подробиця".
-- Доля: hidden (подробиця — де він стоїть), betrayed або captured (подробиця — на якому ході).
function Match:revealTraitor(side)
	local hired = self.hired[side]
	if self.phase ~= "over" or not hired then
		return ""
	end
	local detail = if hired.fate == "hidden" then Chess.squareName(self.traitors[side]) else hired.move
	return table.concat({ hired.kind, Chess.squareName(hired.home), hired.fate, detail }, ":")
end

function Match:publish()
	local model, seats = self.model, self.seats
	for side, prefix in pairs({ w = "White", b = "Black" }) do
		local seat = seats[side]
		model:SetAttribute(prefix .. "Id", if seat and seat.player then seat.player.UserId else 0)
		model:SetAttribute(prefix .. "Name", if seat then seat.name else "")
		model:SetAttribute(prefix .. "Bot", if seat and seat.bot then seat.bot else "") -- рівень бота: за ним клієнт вибирає звірятко
		model:SetAttribute(prefix .. "Clock", if self.timed then self.clock[side] else -1)
		-- Режим «Зрадник»: чи вже вибрано зрадника і яка фігура зрадила на користь цієї сторони (0 — ще жодна).
		model:SetAttribute(prefix .. "Chosen", self.chosen[side] == true)
		model:SetAttribute(prefix .. "Betrayed", self.betrayed[side] or 0)
		model:SetAttribute(prefix .. "Traitor", self:revealTraitor(side))
		self.site.seats[side].prompt.Enabled = seat == nil and self.phase ~= "playing"
	end
	model:SetAttribute("ClockStamp", self.clockStamp or 0)
	model:SetAttribute("ChooseEnds", self.chooseEnds)
	model:SetAttribute("DrawOffer", self.drawOffer or "")
	model:SetAttribute("Result", self.result or "")
	model:SetAttribute("Winner", self.winner or "")
	model:SetAttribute("Moves", table.concat(self.sans, " "))
	model:SetAttribute("Mode", self.mode)
	model:SetAttribute("Coached", self.coached)
	model:SetAttribute("TimeLimit", self.limit)
	model:SetAttribute("TimeIncrement", self.increment)
	model:SetAttribute("Phase", self.phase)
	model:SetAttribute("Puzzle", self:puzzleStatus())
	local ply = if self.puzzle then self.puzzle.ply else #self.sans
	-- Номер партії; номер ходу; звідки; куди; позиція.
	model:SetAttribute(
		"Position",
		table.concat({ self.gameId, ply, self.lastFrom, self.lastTo, Chess.toFen(self.state) }, ";")
	)
	self:publishReview()

	local white, black = seats.w and seats.w.name, seats.b and seats.b.name
	local status
	if self.phase == "over" then
		status = self.result
	elseif white and black then
		status = white .. "  —  " .. black
	elseif white or black then
		status = (white or black) .. " is waiting for an opponent"
	else
		status = "Free table, come play!"
	end
	self.site.status.Text = status
end

function Match:resetBoard()
	self.gameId += 1
	self.state = Chess.new()
	self.counts = { [Chess.key(self.state)] = 1 }
	self.sans = {}
	self.plies = {} -- запис партії для розбору: "m<хід>" або "d<клітинка зради>" (див. shared/Review)
	self.puzzle = nil
	self.review = nil -- розбір живе, доки на дошці стоїть зіграна партія
	self.lastFrom, self.lastTo = 0, 0
	self.result, self.winner, self.drawOffer = nil, nil, nil
	self.timed = false
	self.clock = { w = 0, b = 0 }
	self.clockStamp = 0
	self.traitors = {} -- [сторона] = де стоїть ворожа фігура, що таємно працює на неї
	self.chosen, self.betrayed = {}, {}
	self.hired = {} -- [сторона] = { kind, home, fate, move }: історія її зрадника
	self.chooseEnds = 0
	self.lesson = nil
	self.sceneEnds = 0 -- доки триває сцена зради: ніхто не ходить, годинник стоїть
end

---------------------------------------------------------------------------
-- Місця
---------------------------------------------------------------------------

function Match:sideOf(player)
	for side, seat in pairs(self.seats) do
		if seat.player == player then
			return side
		end
	end
	return nil
end

-- Ставить персонажа на його місце й не дає сходити з нього під час гри.
function Match:seatCharacter(player)
	local side = self:sideOf(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (side and root and humanoid) then
		return
	end
	local height = if humanoid.RigType == Enum.HumanoidRigType.R6 then 3 else humanoid.HipHeight + root.Size.Y / 2
	root.Anchored = true
	character:PivotTo(self.site.seats[side].ground * CFrame.new(0, height, 0))
end

local function releaseCharacter(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root then
		root.Anchored = false
	end
end

function Match:join(player, side)
	if byPlayer[player] or self.seats[side] or self.phase == "playing" then
		return
	end
	self.seats[side] = { player = player, name = player.DisplayName }
	byPlayer[player] = self
	self:seatCharacter(player)
	Funnel.step(player, "Sat down")
	if self.seats[OTHER[side]] then
		self:start()
	else
		self.phase = "waiting"
		self:resetBoard()
		self:publish()
	end
end

function Match:addBot(player, level)
	local side = self:sideOf(player)
	if self.phase ~= "waiting" or not side or not Config.BOT_NAMES[level] then
		return
	end
	self.seats[OTHER[side]] = { bot = level, name = Config.BOT_NAMES[level] }
	self:start()
end

-- Режим і час дошки видно на табличці над нею й у підказках біля місць.
function Match:showTitle()
	local title = table.concat({
		"Board " .. self.site.index,
		if self.mode == "puzzle" then "Puzzles"
			else Config.MODE_NAMES[self.mode] .. " · " .. Config.timeName(self.limit, self.increment),
	}, " · ")
	if self.site.title then
		self.site.title.Text = title
	end
	for _, seat in pairs(self.site.seats) do
		seat.prompt.ObjectText = title
	end
end

function Match:applyMode(mode)
	self.mode = mode
	self:showTitle()
end

function Match:applyTime(limit, increment)
	self.limit, self.increment = limit, increment
	self:showTitle()
end

function Match:setTime(player, limit, increment)
	if self.phase ~= "waiting" or not self:sideOf(player) or not Config.isTime(limit, increment) then
		return
	end
	self:applyTime(limit, increment)
	self:publish()
end

-- Режим міняє той, хто сів першим, поки чекає на суперника.
function Match:setMode(player, mode)
	if self.phase ~= "waiting" or not self:sideOf(player) or not Config.MODE_NAMES[mode] or mode == self.mode then
		return
	end
	self:applyMode(mode)
	self:publish()
end

function Match:leave(player)
	local side = self:sideOf(player)
	if not side then
		return
	end
	if self.phase == "playing" then
		self:finish(OTHER[side], player.DisplayName .. " left the game. " .. WINNERS[OTHER[side]], player)
	end
	self:quitReview(side, player.DisplayName)
	self.seats[side] = nil
	byPlayer[player] = nil
	releaseCharacter(player)

	local other = self.seats[OTHER[side]]
	if other and other.bot then
		self.seats[OTHER[side]] = nil
		other = nil
	end
	if not other then
		self.phase = "idle"
		self.coached = false
		self:resetBoard()
		self:applyMode(self.site.mode or "classic") -- вільна дошка повертається до свого режиму
		self:applyTime(Config.CLOCK_SECONDS, Config.CLOCK_INCREMENT)
	elseif self.phase == "choosing" then
		-- Партія ще не почалася, тож поразки немає: суперник просто чекає далі.
		self.phase = "waiting"
		self:resetBoard()
		self.notify(other.player, player.DisplayName .. " left the game")
	end
	self:publish()
end

---------------------------------------------------------------------------
-- Партія
---------------------------------------------------------------------------

function Match:start()
	self:resetBoard()
	self.rematch = {}
	if self.mode ~= "traitor" then
		self:begin()
		return
	end

	self.phase = "choosing"
	self.chooseEnds = workspace:GetServerTimeNow() + Config.TRAITOR.chooseSeconds
	self.botPatience = Config.TRAITOR.fromMove + math.random(0, Config.TRAITOR.botDelay)
	for side, seat in pairs(self.seats) do
		if seat.bot then
			self:chooseRandom(side)
		end
	end
	self:publish()
end

-- Ходи й годинник починаються тут.
function Match:begin()
	self.phase = "playing"
	self.timed = self.limit > 0
	if self.timed then
		self.clock = { w = self.limit, b = self.limit }
		self.clockStamp = workspace:GetServerTimeNow()
	end
	for _, seat in pairs(self.seats) do
		if seat.player then
			Funnel.step(seat.player, "Game started")
		end
	end
	self:publish()
	self:startLesson()
	self:coachTurn()
	self:botTurn()
end

-- Скільки вже думає той, чий хід. Під час сцени зради відлік ще не почався.
function Match:thinkingTime()
	return math.max(0, workspace:GetServerTimeNow() - self.clockStamp)
end

-- quitter: хто вийшов посеред партії; для нього вона не догравана.
function Match:finish(winner, text, quitter)
	if self.timed then
		-- Фіксуємо час того, хто думав, щоб годинник у всіх зупинився однаково.
		local side = self:turnSide()
		self.clock[side] = math.max(0, self.clock[side] - self:thinkingTime())
	end
	self.phase = "over"
	self.result = text
	self.winner = winner or "draw"
	self.drawOffer = nil
	local seat = winner and self.seats[winner]
	if seat and seat.player and #self.sans >= 2 then
		Stats.addWin(seat.player)
	end
	for _, one in pairs(self.seats) do
		if one.player and one.player ~= quitter then
			Funnel.step(one.player, "Finished a game")
		end
	end
	self:publish()
	if self.lesson and self.lesson.player ~= quitter then
		self:coachSays(LiveCoach.onEnd(winner, self.lesson.side))
	end
end

function Match:play(move)
	local side = self:turnSide()
	local from, to = Chess.decode(move)
	local number = self.state.full
	self.sans[#self.sans + 1] = Chess.san(self.state, move, Config.LETTERS)
	self.plies[#self.plies + 1] = "m" .. move
	self.lastFrom, self.lastTo = from, to
	self:noteMove(side, move)
	Chess.make(self.state, move)

	if self.traitors[side] == to then
		self.hired[side].fate, self.hired[side].move = "captured", number
		self:setTraitor(side, nil) -- побив власного зрадника
	end
	if self.traitors[OTHER[side]] == from then
		self:setTraitor(OTHER[side], to) -- сам пересунув чужого зрадника
	end
	self:endTurn(side)
end

-- Спільне завершення ходу та зради: годинник, повторення, результат, хід бота.
-- scene: скільки секунд триває сцена, яку спершу мають побачити обидва гравці.
function Match:endTurn(side, scene)
	self.sceneEnds = workspace:GetServerTimeNow() + (scene or 0)
	if self.timed then
		self.clock[side] = math.max(0, self.clock[side] - self:thinkingTime()) + self.increment
		self.clockStamp = self.sceneEnds
	end

	local mover = self.seats[side].player
	if mover then
		Funnel.step(mover, "First move")
	end
	for _, seat in pairs(self.seats) do
		if seat.player and self.state.full >= 5 then
			Funnel.step(seat.player, "Reached move 5")
		end
	end

	local key = Chess.key(self.state)
	self.counts[key] = (self.counts[key] or 0) + 1
	-- Хід суперника означає, що пропозицію нічиєї відхилено.
	if self.drawOffer == OTHER[side] then
		self.drawOffer = nil
	end

	local status = Chess.status(self.state, self.counts)
	if status == "checkmate" then
		self:finish(side, "Checkmate! " .. WINNERS[side])
	elseif status ~= "playing" then
		self:finish(nil, DRAW_REASONS[status])
	else
		self:publish()
		self:coachTurn()
		self:botTurn()
	end
end

-- Чи може цей гравець зараз ходити або зраджувати.
function Match:canAct(player)
	return self.phase == "playing"
		and self:sideOf(player) == self:turnSide()
		and workspace:GetServerTimeNow() >= self.sceneEnds
end

function Match:move(player, from, to, promotion)
	if self.phase == "puzzle" then
		self:solve(player, Chess.encode(from, to, promotion))
		return
	end
	if not self:canAct(player) then
		return
	end
	local wanted = Chess.encode(from, to, promotion)
	for _, move in ipairs(Chess.legalMoves(self.state)) do
		if move == wanted then
			self:play(move)
			return
		end
	end
end

---------------------------------------------------------------------------
-- Режим «Зрадник»
---------------------------------------------------------------------------

function Match:setTraitor(side, sq)
	self.traitors[side] = sq
	local player = self.seats[side].player
	if player then
		self.tellTraitor(player, self.gameId, sq or 0)
	end
end

function Match:hire(side, sq)
	self.chosen[side] = true
	self.hired[side] = { kind = math.abs(self.state.board[sq]), home = sq, fate = "hidden" }
	self:setTraitor(side, sq)
end

function Match:chooseRandom(side)
	local options = Chess.traitorSquares(self.state, COLOR[OTHER[side]])
	self:hire(side, options[math.random(#options)])
end

function Match:choose(player, sq)
	local side = self:sideOf(player)
	if self.phase ~= "choosing" or not side or self.chosen[side] then
		return
	end
	if not table.find(Chess.traitorSquares(self.state, COLOR[OTHER[side]]), sq) then
		return
	end
	self:hire(side, sq)
	if self.chosen[OTHER[side]] then
		self:begin()
	else
		self:publish()
	end
end

function Match:canBetray(side)
	local sq = self.traitors[side]
	return sq ~= nil and Chess.canDefect(self.state, sq, Config.TRAITOR.fromMove)
end

function Match:betray(player)
	if self:canAct(player) and self:canBetray(self:turnSide()) then
		self:defect()
		Funnel.betrayed(player)
	end
end

-- Зрадник того, чий хід, відкрито переходить на його бік. Це займає хід.
function Match:defect()
	local side = self:turnSide()
	local sq = self.traitors[side]
	local kind = math.abs(self.state.board[sq])
	local square = Chess.squareName(sq)
	self.sans[#self.sans + 1] = "Betrayal:" .. Config.LETTERS[kind] .. square
	self.plies[#self.plies + 1] = "d" .. sq
	self.lastFrom, self.lastTo = sq, sq
	self.betrayed[side] = kind
	self.hired[side].fate, self.hired[side].move = "betrayed", self.state.full
	Chess.defect(self.state, sq)
	self:setTraitor(side, nil)

	-- Гравці за дошкою бачать цілу сцену, а решті сервера вистачить напису.
	self.announce("Betrayal! " .. PIECE_NAMES[kind] .. " on board " .. self.site.index
		.. " now fights for " .. (if side == "w" then "White" else "Black"))
	self:endTurn(side, Config.TRAITOR.sceneSeconds)
end

---------------------------------------------------------------------------
-- Бот, здача, нічия, реванш, час
---------------------------------------------------------------------------

function Match:moveTime(side)
	return if self.timed then self.clock[side] / 40 + self.increment / 2 else math.huge
end

function Match:botTurn()
	local side = self:turnSide()
	local seat = self.seats[side]
	if self.phase ~= "playing" or not (seat and seat.bot) then
		return
	end
	local gameId = self.gameId
	local function cancelled()
		return self.gameId ~= gameId or self.phase ~= "playing"
	end

	task.spawn(function()
		local started = os.clock()
		local moveTime = self:moveTime(side)
		-- Даємо дограти анімацію попереднього ходу або сцену зради.
		if not self.coached then
			task.wait(math.min(0.4, moveTime / 5) + math.max(0, self.sceneEnds - workspace:GetServerTimeNow()))
		end
		if cancelled() then
			return
		end
		local spokeAt = if self:coachMove(cancelled) then os.clock() else -math.huge
		if cancelled() then
			return
		end
		local options = {
			counts = self.counts,
			cancelled = cancelled,
			budget = math.max(0.1, moveTime / 4),
			pause = function()
				task.wait()
			end,
		}
		local move, info = ChessAI.choose(Chess.clone(self.state), seat.bot, options)
		-- info немає, якщо хід випадковий або пошук скасовано.
		local betrays = info ~= nil
			and self:canBetray(side)
			and self.state.full >= self.botPatience
			and ChessAI.prefersDefect(self.state, self.traitors[side], seat.bot, info.score, options)
		local now = os.clock()
		task.wait(math.max(0, started + math.min(1, moveTime) - now, spokeAt + Config.COACH_PAUSE - now))
		if cancelled() then
			return
		elseif betrays then
			self:defect()
		elseif move then
			self:play(move)
		end
	end)
end

function Match:startLesson()
	if not self.coached then
		return
	end
	for side, seat in pairs(self.seats) do
		if seat.player then
			self.lesson = { side = side, player = seat.player, memory = LiveCoach.new(), judged = -1 }
		end
	end
	self:coachSays("welcome")
end

function Match:coachSays(topic, better, adviceAt)
	local lesson = self.lesson
	if topic and lesson and self.tellCoach then
		self.tellCoach(lesson.player, self.gameId, topic, better or "", adviceAt)
	end
end

function Match:noteMove(side, move)
	local lesson = self.lesson
	if not lesson then
		return
	end
	local _, to = Chess.decode(move)
	lesson.last = {
		side = side,
		move = move,
		before = Chess.clone(self.state),
		lastCapture = lesson.captured,
	}
	lesson.captured = if self.state.board[to] ~= 0 then to else nil
end

local function patiently(cancelled)
	return {
		cancelled = cancelled,
		pause = function()
			task.wait()
		end,
	}
end

function Match:coachMove(cancelled)
	local lesson = self.lesson
	local last = lesson and lesson.last
	if not last or last.side ~= lesson.side then
		return false
	end
	local options = patiently(cancelled)
	local score, wanted = lesson.score, lesson.wanted
	if lesson.judged ~= #self.plies - 1 then
		score, wanted = Coach.judge(last.before, options)
	end
	local after = Chess.clone(self.state)
	local reply = score and Coach.judge(after, options)
	if not reply then
		return false
	end
	local topic, better = LiveCoach.onMove(lesson.memory, {
		before = last.before,
		after = after,
		move = last.move,
		score = score,
		wanted = wanted,
		reply = reply,
		lastCapture = last.lastCapture,
		letters = Config.LETTERS,
	})
	self:coachSays(topic, better)
	return topic ~= nil
end

function Match:coachTurn()
	local lesson = self.lesson
	if self.phase ~= "playing" or not lesson or self:turnSide() ~= lesson.side then
		return
	end
	local gameId, count = self.gameId, #self.plies
	local function cancelled()
		return self.gameId ~= gameId or self.phase ~= "playing" or #self.plies ~= count
	end
	task.spawn(function()
		local state = Chess.clone(self.state)
		local score, wanted = Coach.judge(state, patiently(cancelled))
		if not score or cancelled() then
			return
		end
		lesson.score, lesson.wanted, lesson.judged = score, wanted, count
		local topic, better = LiveCoach.onTurn(lesson.memory, state, wanted)
		self:coachSays(topic, better, #self.sans)
	end)
end

function Match:resign(player)
	local side = self:sideOf(player)
	if self.phase == "playing" and side then
		local loser = if side == "w" then "White resigned. " else "Black resigned. "
		self:finish(OTHER[side], loser .. WINNERS[OTHER[side]])
	end
end

function Match:offerDraw(player)
	local side = self:sideOf(player)
	if self.phase ~= "playing" or not side then
		return
	end
	local opponent = self.seats[OTHER[side]]
	if opponent.bot then
		-- Бот погоджується, лише коли програє щонайменше дві пішаки.
		local score = ChessAI.evaluate(self.state) * (if self:turnSide() == side then -1 else 1)
		if score <= -200 then
			self:finish(nil, "Draw by agreement")
		else
			self.notify(player, "The bot declines a draw")
		end
	elseif self.drawOffer == OTHER[side] then
		self:finish(nil, "Draw by agreement")
	elseif not self.drawOffer then
		self.drawOffer = side
		self.notify(player, "Draw offered")
		self.notify(opponent.player, player.DisplayName .. " offers a draw")
		self:publish()
	end
end

-- level: новий рівень бота або nil, якщо лишається той самий.
function Match:askRematch(player, level)
	local side = self:sideOf(player)
	if self.phase ~= "over" or not side then
		return
	end
	local opponent = self.seats[OTHER[side]]
	if not opponent then
		self.phase = "waiting"
		self:resetBoard()
		self:publish()
		return
	end
	self.rematch[side] = true
	if not opponent.bot and not self.rematch[OTHER[side]] then
		self.notify(player, "Waiting for your opponent to agree")
		self.notify(opponent.player, player.DisplayName .. " wants a rematch")
		return
	end
	if opponent.bot and Config.BOT_NAMES[level] then
		opponent.bot, opponent.name = level, Config.BOT_NAMES[level]
	end

	-- У новій партії міняємося кольорами.
	if not self.coached then
		self.seats.w, self.seats.b = self.seats.b, self.seats.w
	end
	for _, seat in pairs(self.seats) do
		if seat.player then
			self:seatCharacter(seat.player)
			Funnel.step(seat.player, "Played again")
		end
	end
	self:start()
end

-- Викликається кілька разів на секунду.
function Match:checkClock()
	if self.phase == "choosing" and workspace:GetServerTimeNow() >= self.chooseEnds then
		for side in pairs(OTHER) do
			if not self.chosen[side] then
				self:chooseRandom(side)
			end
		end
		self:begin()
		return
	end
	if self.phase ~= "playing" or not self.timed then
		return
	end
	local side = self:turnSide()
	if self.clock[side] - self:thinkingTime() > 0 then
		return
	end
	local rival = OTHER[side]
	if Chess.isBareKing(self.state, COLOR[rival]) then
		self:finish(nil, "Time is up, but checkmate is impossible: draw")
	else
		self:finish(rival, "Time is up. " .. WINNERS[rival])
	end
end

---------------------------------------------------------------------------
-- Розбір партії з тренером
---------------------------------------------------------------------------
--
-- Після партії кожен гравець може відкрити розбір. Ролі: solo — дивиться сам, lead — веде спільний
-- розбір, watch — дивиться за тим, хто веде. Позначки ходів рахує Coach, один раз на партію.

function Match:publishReview()
	local model, review = self.model, self.review
	model:SetAttribute("Review", if not review then "" elseif review.ready then "ready" else "thinking")
	model:SetAttribute("ReviewProgress", if review then review.progress else "")
	model:SetAttribute("ReviewPlies", if review then review.plies else "")
	model:SetAttribute("ReviewMarks", if review then review.marks else "")
	model:SetAttribute("ReviewEvals", if review then review.evals else "")
	model:SetAttribute("ReviewBetter", if review then review.better else "")
	model:SetAttribute("ReviewInvite", if review then review.invite or "" else "") -- кого кличуть дивитися разом
	for side, prefix in pairs({ w = "White", b = "Black" }) do
		model:SetAttribute(prefix .. "Review", if review then review.roles[side] or "" else "")
		model:SetAttribute(prefix .. "ReviewAt", if review then review.at[side] else -1) -- -1: підсумок, далі номер півходу
	end
end

-- Тренер рахує у фоні; якщо партію тим часом прибрали з дошки, результат нікому не потрібен.
function Match:analyse(review)
	local plies = self.plies
	local function cancelled()
		return self.review ~= review
	end
	task.spawn(function()
		local result = Coach.analyse(plies, {
			letters = Config.LETTERS,
			cancelled = cancelled,
			pause = function()
				task.wait()
			end,
			progress = function(done, total)
				review.progress = done .. "/" .. total
				if not cancelled() then
					self.model:SetAttribute("ReviewProgress", review.progress)
				end
			end,
		})
		if result and not cancelled() then
			review.ready = true
			review.marks, review.evals, review.better = result.marks, result.evals, result.better
			self:publish()
		end
	end)
end

-- Розбір і сторона гравця, якщо він зараз може щось у ньому робити.
function Match:reviewOf(player)
	local side = self:sideOf(player)
	if self.phase == "over" and side and self.review then
		return self.review, side
	end
	return nil, nil
end

function Match:openReview(player)
	local side = self:sideOf(player)
	if self.phase ~= "over" or not side or #self.plies == 0 then
		return
	end
	local review = self.review
	if not review then
		review = {
			ready = false,
			progress = "0/" .. #self.plies,
			plies = table.concat(self.plies, " "),
			marks = "",
			evals = "",
			better = "",
			roles = {},
			at = { w = -1, b = -1 },
			asked = {}, -- кого вже кликали: сам розбір кличе суперника лише раз
		}
		self.review = review
		self:analyse(review)
	end
	if review.roles[side] then
		return
	elseif review.invite == side then
		self:joinReview(player) -- мене якраз кликали
		return
	end
	review.roles[side] = "solo"
	local rival = self.seats[OTHER[side]]
	if rival and rival.player and not review.roles[OTHER[side]] and not review.asked[OTHER[side]] then
		review.invite, review.asked[OTHER[side]] = OTHER[side], true
	end
	self:publish()
end

-- Приєднатися до суперника: він веде, я дивлюся з того самого місця.
function Match:joinReview(player)
	local review, side = self:reviewOf(player)
	if not review or not review.roles[OTHER[side]] or review.roles[side] == "lead" or review.roles[side] == "watch" then
		return
	end
	review.roles[side], review.roles[OTHER[side]] = "watch", "lead"
	review.at[side] = review.at[OTHER[side]]
	review.invite = nil
	self:publish()
end

function Match:declineReview(player)
	local review, side = self:reviewOf(player)
	if not review or review.invite ~= side then
		return
	end
	review.invite = nil
	self.notify(self.seats[OTHER[side]].player, player.DisplayName .. " is not joining right now")
	self:publish()
end

-- to: номер півходу, 0 — початкова позиція, -1 — підсумок. Хто веде, той гортає за обох.
function Match:stepReview(player, to)
	local review, side = self:reviewOf(player)
	local role = review and review.roles[side]
	if not review or not review.ready or to > #self.plies or (role ~= "solo" and role ~= "lead") then
		return
	end
	review.at[side] = to
	if role == "lead" then
		review.at[OTHER[side]] = to
	end
	self:publish()
end

-- Той, хто веде, і той, хто дивиться, міняються ролями.
function Match:swapLead(player)
	local review, side = self:reviewOf(player)
	local role = review and review.roles[side]
	if role == "lead" or role == "watch" then
		review.roles[side], review.roles[OTHER[side]] = review.roles[OTHER[side]], role
		self:publish()
	end
end

-- Далі кожен дивиться сам.
function Match:soloReview(player)
	local review, side = self:reviewOf(player)
	local role = review and review.roles[side]
	if role == "lead" or role == "watch" then
		review.roles[side], review.roles[OTHER[side]] = "solo", "solo"
		self.notify(self.seats[OTHER[side]].player, player.DisplayName .. " went solo")
		self:publish()
	end
end

-- Покликати суперника дивитися разом.
function Match:callReview(player)
	local review, side = self:reviewOf(player)
	local rival = side and self.seats[OTHER[side]]
	if review and review.roles[side] == "solo" and rival and rival.player and not review.invite then
		review.invite, review.asked[OTHER[side]] = OTHER[side], true
		self:publish()
	end
end

-- Гравець встає з-за дошки: напарник далі дивиться сам. Викликається перед тим, як місце звільниться.
function Match:quitReview(side, name)
	local review = self.review
	if not review then
		return
	end
	local rival = OTHER[side]
	if review.roles[side] and review.roles[rival] then
		self.notify(self.seats[rival].player, name .. " left the review")
	end
	if review.roles[rival] then
		review.roles[rival] = "solo"
	end
	review.roles[side], review.invite = nil, nil
end

return Match
