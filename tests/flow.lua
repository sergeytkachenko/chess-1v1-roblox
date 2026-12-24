-- Тести сервера (Match) і показу дошки (BoardView) з підставними об'єктами Roblox.
-- Перед запуском сюди підставляються tests/stubs.lua та модулі гри.

local passed, failed = 0, 0
local function check(name, got, expected)
	if got == expected then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name .. ": got " .. tostring(got) .. ", expected " .. tostring(expected))
	end
end

---------------------------------------------------------------------------
-- Підставна дошка й гравці
---------------------------------------------------------------------------

local toasts = {}
local news = {} -- що оголосили всьому серверу
local secrets = {} -- [гравець] = останнє, що сервер таємно сказав йому про зрадника
local function newSite(mode)
	local attributes = {}
	local model = {}
	function model:SetAttribute(name, value) attributes[name] = value end
	function model:GetAttribute(name) return attributes[name] end
	local function seat()
		local prompt = { Enabled = true, Triggered = {} }
		function prompt.Triggered:Connect(callback) prompt.fire = callback end
		return { prompt = prompt, ground = STUB }
	end
	return { mode = mode, model = model, seats = { w = seat(), b = seat() }, status = {}, index = 1 }, attributes
end
local lessons = {}
local nextId = 0
local function newPlayer(name)
	nextId += 1
	return { UserId = nextId, DisplayName = name }
end
local function newMatch(mode)
	local site, attributes = newSite(mode)
	local match = Match.new(site, function(player, text)
		toasts[#toasts + 1] = player.DisplayName .. ": " .. text
	end, function(player, _, square)
		secrets[player] = square
	end, function(text)
		news[#news + 1] = text
	end, function(player, _, topic, better, adviceAt)
		lessons[#lessons + 1] = { player = player, topic = topic, better = better, adviceAt = adviceAt }
	end)
	return match, attributes, site
end
local function sq(name)
	return Chess.parseSquare(name)
end
local function play(match, players, line)
	for text in string.gmatch(line, "%S+") do
		local player = players[match:turnSide()]
		local promotion = tonumber(string.sub(text, 5, 5)) or 0
		match:move(player, sq(string.sub(text, 1, 2)), sq(string.sub(text, 3, 4)), promotion)
	end
end

-- 1. Гра вдвох до мату, реванш зі зміною кольорів.
do
	local match, attributes, site = newMatch()
	local anna, oleh, guest = newPlayer("Анна"), newPlayer("Олег"), newPlayer("Гість")
	check("idle at first", attributes.Phase, "idle")
	site.seats.w.prompt.fire(anna)
	check("waiting", attributes.Phase, "waiting")
	check("white prompt off", site.seats.w.prompt.Enabled, false)
	check("black prompt on", site.seats.b.prompt.Enabled, true)
	site.seats.b.prompt.fire(anna)
	check("cannot take both seats", attributes.BlackId, 0)
	site.seats.b.prompt.fire(oleh)
	check("playing", attributes.Phase, "playing")
	check("clock on", attributes.WhiteClock, 600)

	match:move(oleh, sq("e7"), sq("e5"), 0)
	check("wrong turn ignored", attributes.Moves, "")
	match:move(guest, sq("e2"), sq("e4"), 0)
	check("stranger ignored", attributes.Moves, "")
	match:move(anna, sq("e2"), sq("e5"), 0)
	check("illegal move ignored", attributes.Moves, "")

	CLOCK.now += 10
	play(match, { w = anna, b = oleh }, "e2e4 e7e5 f1c4 b8c6 d1h5 g8f6 h5f7")
	check("time spent plus increment", attributes.WhiteClock, 600 - 10 + 4 * 5)
	check("mate", attributes.Result, "Checkmate! White wins")
	check("winner", attributes.Winner, "w")
	check("notation", attributes.Moves, "e4 e5 Bc4 Nc6 Qh5 Nf6 Qxf7#")
	check("win counted", WINS[anna], 1)
	check("short game does not reach move 5", FUNNEL[anna]["Reached move 5"], nil)
	check("finished game is counted", FUNNEL[anna]["Finished a game"] .. FUNNEL[oleh]["Finished a game"], "11")
	check("nothing to reveal in classic", attributes.WhiteTraitor .. attributes.BlackTraitor, "")

	match:askRematch(anna)
	check("rematch needs both", attributes.Phase, "over")
	match:askRematch(oleh)
	check("rematch starts", attributes.Phase, "playing")
	check("colours swapped", attributes.WhiteName, "Олег")

	match:offerDraw(oleh)
	check("draw offered", attributes.DrawOffer, "w")
	play(match, { w = oleh, b = anna }, "d2d4")
	check("offer survives own move", attributes.DrawOffer, "w")
	play(match, { w = oleh, b = anna }, "d7d5")
	check("offer declined by moving", attributes.DrawOffer, "")
	match:offerDraw(anna)
	match:offerDraw(oleh)
	check("draw agreed", attributes.Result .. attributes.Winner, "Draw by agreementdraw")

	match:leave(oleh)
	check("partner stays", attributes.Phase .. attributes.BlackName, "overАнна")
	site.seats.w.prompt.fire(guest)
	check("new rival starts a game", attributes.Phase .. attributes.WhiteName, "playingГість")
	match:leave(guest)
	check("leaving loses", attributes.Winner, "b")
	check("who left has not finished", FUNNEL[guest]["Finished a game"], nil)
	match:leave(anna)
	check("idle again", attributes.Phase, "idle")
	check("anna is free", Match.of(anna), nil)
end

-- 2. Час, здача, «час вийшов» проти самого короля.
do
	local match, attributes, site = newMatch()
	local players = { w = newPlayer("Б"), b = newPlayer("Ч") }
	site.seats.w.prompt.fire(players.w)
	site.seats.b.prompt.fire(players.b)
	CLOCK.now += 599
	match:checkClock()
	check("one second left", attributes.Phase, "playing")
	CLOCK.now += 2
	match:checkClock()
	check("flag falls", attributes.Result, "Time is up. Black wins")
	check("clock shows zero", attributes.WhiteClock, 0)

	match:askRematch(players.w)
	match:askRematch(players.b)
	match:resign(players.w)
	check("resign", attributes.Result, "Black resigned. White wins")

	match:askRematch(players.w)
	match:askRematch(players.b)
	match.state = Chess.fromFen("4k3/8/8/8/8/8/4P3/4K3 b - - 0 1")
	match.state.turn = Chess.WHITE
	CLOCK.now += 700
	match:checkClock()
	check("bare king cannot win on time", attributes.Winner, "draw")
end

-- 3. Гра з ботом: ходи відповіді, відмова від нічиєї, вихід.
do
	local match, attributes, site = newMatch()
	local player = newPlayer("Ігор")
	site.seats.b.prompt.fire(player)
	match:addBot(player, "impossible")
	check("unknown level ignored", attributes.Phase, "waiting")
	match:addBot(player, "medium")
	check("bot name", attributes.WhiteName, "Bot · Medium")
	check("bot plays with the clock of the board", attributes.WhiteClock > 0, true)
	check("bot opens the game", match:turnSide(), "b")
	match:move(player, sq("e7"), sq("e5"), 0)
	check("bot answers", #match.sans, 3)
	match:offerDraw(player)
	check("bot declines", toasts[#toasts], "Ігор: The bot declines a draw")
	match:resign(player)
	match:askRematch(player)
	check("bot rematch is instant", attributes.Phase .. attributes.BlackName, "playingBot · Medium")
	match:resign(player)
	match:askRematch(player, "impossible")
	check("unknown rematch level keeps the bot", attributes.WhiteName, "Bot · Medium")
	match:resign(player)
	match:askRematch(player, "easy")
	check("rematch with an easier bot", attributes.Phase .. attributes.BlackName, "playingBot · Easy")
	match:leave(player)
	check("table is free", attributes.Phase .. attributes.WhiteName .. attributes.BlackName, "idle")
end

do
	local match, attributes, site = newMatch()
	local anna, oleh = newPlayer("Анна"), newPlayer("Олег")
	local function time() return attributes.TimeLimit .. "+" .. attributes.TimeIncrement end
	check("board starts with the usual time", time() .. " " .. site.seats.b.prompt.ObjectText, "600+5 Board 1 · Classic · 10 + 5")
	match:setTime(anna, 60, 0)
	check("stranger cannot change the time", time(), "600+5")
	site.seats.w.prompt.fire(anna)
	match:setTime(oleh, 60, 0)
	check("only the waiting player sets the time", time(), "600+5")
	for _, bad in ipairs({ { 0, 5 }, { 30, 0 }, { 90, 0 }, { 3660, 0 }, { 180, -1 }, { 180, 61 }, { 180, 1.5 }, { 0 / 0, 0 }, { math.huge, 0 }, { "180", 2 }, { 180, "2" }, { 180 }, {} }) do
		match:setTime(anna, bad[1], bad[2])
	end
	check("bad times are ignored", time(), "600+5")
	match:setTime(anna, 180, 2)
	check("the time is on the sign", time() .. " " .. site.seats.b.prompt.ObjectText, "180+2 Board 1 · Classic · 3 + 2")
	site.seats.b.prompt.fire(oleh)
	check("both get the chosen time", attributes.WhiteClock .. " " .. attributes.BlackClock, "180 180")
	match:setTime(anna, 600, 0)
	check("no change during the game", time(), "180+2")
	CLOCK.now += 10
	play(match, { w = anna, b = oleh }, "e2e4")
	check("chosen increment", attributes.WhiteClock, 180 - 10 + 2)
	CLOCK.now += 181
	match:checkClock()
	check("chosen time runs out", attributes.Result, "Time is up. White wins")
	match:askRematch(anna)
	match:askRematch(oleh)
	check("rematch keeps the time", attributes.Phase .. attributes.WhiteClock .. " " .. time(), "playing180 180+2")
	match:leave(anna)
	match:leave(oleh)
	check("a free board forgets the time", time() .. " " .. site.seats.b.prompt.ObjectText, "600+5 Board 1 · Classic · 10 + 5")

	site.seats.w.prompt.fire(anna)
	match:setTime(anna, 0, 0)
	check("no clock on the sign", site.seats.b.prompt.ObjectText, "Board 1 · Classic · No clock")
	site.seats.b.prompt.fire(oleh)
	CLOCK.now += 5000
	match:checkClock()
	check("no clock between players", attributes.Phase .. attributes.WhiteClock, "playing-1")
	match:leave(anna)
	match:leave(oleh)
end

do
	for _, time in ipairs(Config.TIMES) do
		check("popular time is allowed", Config.isTime(time.limit, time.increment), true)
	end
	check("time names", Config.timeName(60, 0) .. ", " .. Config.timeName(900, 10) .. ", " .. Config.timeName(0, 0), "1 min, 15 + 10, No clock")
	check("low time depends on the game", Config.lowClock(60) .. " " .. Config.lowClock(180) .. " " .. Config.lowClock(1800), "10 22.5 30")

	local match, attributes = newMatch()
	local player = newPlayer("Швидка")
	check("quick play takes the time", Match.quickPlay({ match }, player, "classic", 60, 0), true)
	check("bot game has a clock", attributes.Phase .. attributes.WhiteClock .. " " .. attributes.BlackClock, "playing60 60")
	check("bot hurries in a short game", match:moveTime("b") < 2, true)
	match.clock.b = 4
	check("bot hurries more when time is short", match:moveTime("b"), 0.1)
	match.state.turn = Chess.BLACK
	CLOCK.now += 5
	match:checkClock()
	check("bot can lose on time", attributes.Result, "Time is up. White wins")
	match:leave(player)
	Match.quickPlay({ match }, player, "classic")
	check("quick play without a time has no clock", attributes.WhiteClock .. " " .. attributes.TimeLimit, "-1 0")
	check("bot does not hurry without a clock", match:moveTime("b"), math.huge)
	match:leave(player)
	Match.quickPlay({ match }, player, "classic", 61, 0)
	check("quick play ignores a bad time", attributes.WhiteClock .. " " .. attributes.TimeLimit, "-1 0")
	match:leave(player)
end

-- 4. Режим «Зрадник».
local function newTraitorMatch()
	local match, attributes, site = newMatch("traitor")
	local white, black = newPlayer("Б"), newPlayer("Ч")
	site.seats.w.prompt.fire(white)
	site.seats.b.prompt.fire(black)
	return match, attributes, { w = white, b = black }, site
end
local function snapshot(attributes)
	local list = {}
	for name, value in pairs(attributes) do
		if name ~= "WhiteId" and name ~= "BlackId" then
			list[#list + 1] = name .. "=" .. tostring(value)
		end
	end
	table.sort(list)
	return table.concat(list, "|")
end
local OPENING = "e2e4 e7e5 g1f3 b8c6 f1c4 f8c5 d2d3 g8f6"

-- Вибір, зрада обох сторін, запис і годинник.
do
	local match, attributes, players = newTraitorMatch()
	check("choosing first", attributes.Phase, "choosing")
	check("no clock while choosing", attributes.WhiteClock, -1)
	play(match, players, "e2e4")
	check("no moves while choosing", attributes.Moves, "")
	for _, name in ipairs({ "b1", "d8", "a7", "e8", "e4" }) do
		match:choose(players.w, sq(name))
	end
	check("only enemy knights and bishops", attributes.WhiteChosen, false)
	match:choose(newPlayer("Гість"), sq("b8"))
	match:choose(players.w, sq("b8"))
	match:choose(players.w, sq("c8"))
	check("choice is final", secrets[players.w], sq("b8"))
	check("rival is told nothing", secrets[players.b], nil)
	check("still choosing", attributes.Phase .. tostring(attributes.WhiteChosen), "choosingtrue")
	CLOCK.now += 9
	match:choose(players.b, sq("f1"))
	check("game begins", attributes.Phase .. attributes.WhiteClock, "playing600")

	match:betray(players.w)
	check("no betrayal on move 1", attributes.Moves, "")
	play(match, players, OPENING)
	check("traitor followed", secrets[players.w] .. " " .. secrets[players.b], sq("c6") .. " " .. sq("c4"))
	local before = attributes.Moves
	match:betray(players.b)
	check("not in rival turn", attributes.Moves, before)
	CLOCK.now += 10
	match:betray(players.w)
	check("betrayal recorded", attributes.Moves, before .. " Betrayal:Nc6")
	check("betrayal costs time like a move", attributes.WhiteClock, 600 - 10 + 5 * 5)
	check("piece changed sides", match.state.board[sq("c6")], Chess.KNIGHT)
	check("betrayed kind is public", attributes.WhiteBetrayed .. "," .. attributes.BlackBetrayed, "2,0")
	check("the server hears about it", news[#news], "Betrayal! Knight on board 1 now fights for White")
	check("secret is over", secrets[players.w], 0)
	check("traitors stay secret during the game", attributes.WhiteTraitor .. attributes.BlackTraitor, "")
	local after = attributes.Moves
	match:betray(players.b)
	play(match, players, "a7a6")
	check("nobody acts during the scene", attributes.Moves, after)
	CLOCK.now += Config.TRAITOR.sceneSeconds
	match:checkClock()
	check("clock waits for the scene", match:thinkingTime(), 0)
	CLOCK.now += 7
	match:betray(players.b)
	check("only thinking after the scene counts", attributes.BlackClock, 600 + 4 * 5 + 5 - 7)
	CLOCK.now += Config.TRAITOR.sceneSeconds
	check("black betrays on move 5 too", match.state.board[sq("c4")], -Chess.BISHOP)
	match:betray(players.w)
	check("only once", match:turnSide() .. #match.sans, "w10")
	check("steps are counted", FUNNEL[players.w]["Reached move 5"] ~= nil and FUNNEL[players.w].Betrayal, 1)
	match:resign(players.w)
	check("both traitors are revealed", attributes.WhiteTraitor .. " " .. attributes.BlackTraitor, "2:b8:betrayed:5 3:f1:betrayed:5")
	match:askRematch(players.w)
	match:askRematch(players.b)
	check("played again is counted", FUNNEL[players.b]["Played again"], 1)
	check("secrets are covered again", attributes.WhiteTraitor .. attributes.BlackTraitor, "")
	check("rematch chooses again", attributes.Phase .. tostring(attributes.WhiteChosen) .. attributes.WhiteBetrayed, "choosingfalse0")
end

-- Різний вибір не має лишати жодного сліду в тому, що бачать усі.
do
	local function record(choice)
		CLOCK.now = 5000
		local match, attributes, players = newTraitorMatch()
		local seen = {}
		match:choose(players.b, sq("b1"))
		match:choose(players.w, sq(choice))
		seen[1] = snapshot(attributes)
		for text in string.gmatch(OPENING .. " c4e6 c6d4", "%S+") do
			play(match, players, text)
			seen[#seen + 1] = snapshot(attributes)
		end
		return table.concat(seen, "\n")
	end
	local reference = record("b8")
	for _, name in ipairs({ "c8", "f8", "g8" }) do
		check("choice " .. name .. " is not visible", record(name) == reference, true)
	end
end

-- Побитий власноруч зрадник, вихід і тайм-аут під час вибору.
do
	local match, attributes, players = newTraitorMatch()
	match:choose(players.w, sq("g8"))
	match:choose(players.b, sq("b1"))
	play(match, players, "g1f3 g8f6 f3e5 f6e4 d2d3 a7a6 d3e4 a6a5")
	check("captured traitor is lost", secrets[players.w], 0)
	match:betray(players.w)
	check("nobody left to betray", #match.sans, 8)
	match:resign(players.b)
	check("captured and hidden traitors", attributes.WhiteTraitor .. " " .. attributes.BlackTraitor, "2:g8:captured:4 2:b1:hidden:b1")

	local second, state, pair = newTraitorMatch()
	second:choose(pair.w, sq("b8"))
	second:leave(pair.b)
	check("leaving while choosing is no defeat", state.Phase .. state.Winner .. tostring(state.WhiteChosen), "waitingfalse")

	local third, public, both = newTraitorMatch()
	CLOCK.now += 14
	third:checkClock()
	check("time to choose remains", public.Phase, "choosing")
	CLOCK.now += 1
	third:checkClock()
	check("game chooses after 15 seconds", public.Phase, "playing")
	check("random white choice", table.find(Chess.traitorSquares(Chess.new(), -1), secrets[both.w]) ~= nil, true)
	check("random black choice", table.find(Chess.traitorSquares(Chess.new(), 1), secrets[both.b]) ~= nil, true)
end

-- Партії ботів у цьому режимі: зрадник завжди на місці, зрада дозволена, не більше однієї на сторону.
do
	local betrayals, broken, finished, earliest, latest = 0, 0, 0, 999, 0
	for game = 1, 8 do
		local match, attributes = newMatch("traitor")
		local defect, turn = match.defect, match.botTurn
		match.defect = function(self)
			local side = self:turnSide()
			if self.betrayed[side] or not self:canBetray(side) then
				broken += 1
			end
			betrayals += 1
			earliest, latest = math.min(earliest, self.state.full), math.max(latest, self.state.full)
			defect(self)
		end
		match.botTurn = function(self)
			for side, square in pairs(self.traitors) do
				local kind = self.state.board[square] * (if side == "w" then -1 else 1)
				if kind ~= Chess.KNIGHT and kind ~= Chess.BISHOP then
					broken += 1
				end
			end
			if #self.sans < 160 then
				turn(self)
			end
		end
		match.seats = { w = { bot = "medium", name = "1" }, b = { bot = if game % 2 == 0 then "medium" else "easy", name = "2" } }
		match:start()
		match:checkClock()
		if attributes.Phase == "choosing" then
			match:begin()
		end
		if attributes.Phase == "over" then
			finished += 1
		end
	end
	check("bot games follow the rules", broken, 0)
	check("bots do betray", betrayals > 0, true)
	check("bots wait for move 5", earliest >= 5, true)
	print("bots: 8 games, finished " .. finished .. ", betrayals " .. betrayals .. ", on moves " .. earliest .. "-" .. latest)
end

-- Людина проти бота: бот вибирає сам, партія стартує після вибору людини.
do
	local match, attributes, site = newMatch("traitor")
	local player = newPlayer("Ігор")
	site.seats.b.prompt.fire(player)
	match:addBot(player, "medium")
	check("bot has chosen, human has not", attributes.Phase .. tostring(attributes.WhiteChosen) .. tostring(attributes.BlackChosen), "choosingtruefalse")
	check("bot choice is not told", secrets[player], nil)
	match:choose(player, sq("c1"))
	check("bot opens after the choice", attributes.Phase .. match:turnSide() .. #match.sans, "playingb1")
end

-- Кнопки Play і Classic chess: спершу вільна дошка свого режиму, потім будь-яка вільна, потім відмова.
do
	local boards, seen = {}, {}
	for index, mode in ipairs({ "classic", "traitor", "traitor" }) do
		boards[index], seen[index] = newMatch(mode)
	end
	local first = newPlayer("Перший")
	check("play finds a board", Match.quickPlay(boards, first), true)
	check("easy bot is ready at once", seen[2].Phase .. seen[2].WhiteName .. seen[2].BlackName, "choosingПершийBot · Easy")
	check("second press changes nothing", tostring(Match.quickPlay(boards, first)) .. seen[3].Phase, "trueidle")
	Match.quickPlay(boards, newPlayer("Другий"))
	Match.quickPlay(boards, newPlayer("Третій"))
	check("then any board becomes a traitor board", seen[3].Phase .. seen[1].Phase .. seen[1].Mode, "choosingchoosingtraitor")
	check("no free board", Match.quickPlay(boards, newPlayer("Четвертий")), false)
	boards[2]:leave(first)
	check("freed board works again", Match.quickPlay(boards, newPlayer("П'ятий")), true)
end

do
	local boards, seen = {}, {}
	for index, mode in ipairs({ "traitor", "classic", "traitor" }) do
		boards[index], seen[index] = newMatch(mode)
	end
	local first, second = newPlayer("Перша"), newPlayer("Друга")
	check("classic play finds a board", Match.quickPlay(boards, first, "classic"), true)
	check("classic board comes first", seen[1].Phase .. seen[2].Phase .. seen[2].Mode .. seen[2].BlackName, "idleplayingclassicBot · Easy")
	Match.quickPlay(boards, second, "classic")
	check("a traitor board turns classic when needed", seen[1].Phase .. seen[1].Mode, "playingclassic")
	boards[1]:leave(second)
	check("and turns back afterwards", seen[1].Phase .. seen[1].Mode, "idletraitor")
	Match.quickPlay(boards, second, "nonsense")
	check("unknown mode means the usual game", seen[1].Phase .. seen[1].Mode, "choosingtraitor")
end

do
	local match, seen = newMatch("traitor")
	local learner = newPlayer("Учень")
	check("a lesson finds a board", Match.quickPlay({ match }, learner, "traitor", 60, 0, true), true)
	check("a lesson is a calm classic game", seen.Phase .. seen.Mode .. seen.TimeLimit .. seen.BlackName, "playingclassic0Bot · Easy")
	check("the board knows about the lesson", seen.Coached, true)
	check("the coach greets the learner", lessons[1].topic .. #lessons, "welcome1")
	check("the coach speaks to the learner only", lessons[1].player, learner)
	local wait, waited = task.wait, 0
	task.wait = function(seconds)
		waited += if #lessons == 1 and seconds then seconds else 0
		return wait(seconds)
	end
	play(match, { w = learner }, "e2e4")
	task.wait = wait
	check("the coach comments the first move", lessons[2].topic, "center")
	check("a comment interrupts the coach", lessons[2].adviceAt, nil)
	do
		local onTurn, known = LiveCoach.onTurn, #lessons
		LiveCoach.onTurn = function() return "habit" end
		match:coachTurn()
		LiveCoach.onTurn = onTurn
		check("advice waits for the coach to finish", lessons[known + 1].topic .. lessons[known + 1].adviceAt, "habit2")
		table.remove(lessons)
	end
	check("the coach does not wait to comment", waited, 0)
	check("the bot still answers", #match.sans, 2)
	local known = #lessons
	match:resign(learner)
	check("the coach comments the result", lessons[known + 1].topic .. #lessons - known, "loss1")
	match:askRematch(learner)
	check("the learner keeps white in the next lesson", match:sideOf(learner) .. match.phase .. lessons[#lessons].topic, "wplayingwelcome")
	match:leave(learner)
	check("the lesson ends with the learner", tostring(seen.Coached) .. seen.Phase .. seen.Mode, "falseidletraitor")

	table.clear(lessons)
	Match.quickPlay({ match }, learner, "classic")
	play(match, { w = learner }, "e2e4")
	check("no coach in a usual game", #lessons, 0)
	match:leave(learner)

	Match.quickPlay({ match }, learner, nil, nil, nil, true)
	table.clear(lessons)
	match:leave(learner)
	check("the coach is silent when the learner leaves", #lessons, 0)
end

-- 5. Показ дошки: після кожного ходу фігури збігаються з позицією сервера без повного перерозставляння.
local function newView()
	local rebuilds = 0
	local attributes = { Origin = STUB, WhiteBetrayed = 0, BlackBetrayed = 0 }
	local view = BoardView.new({ Name = "Board", GetAttribute = function(_, name) return attributes[name] end }, STUB)
	local original = view.rebuild
	view.rebuild = function(self, board)
		rebuilds += 1
		original(self, board)
	end
	return view, function() return rebuilds end, attributes
end
local function matches(view, board)
	for i = 1, 64 do
		local record = view.pieces[i]
		if (if record then record.piece else 0) ~= board[i] then
			return false
		end
	end
	return true
end

-- Які ефекти показано відтоді, як питали востаннє.
local shown = {}
for _, name in ipairs({ "dust", "capture", "beam", "promotion", "check", "mate", "charge", "flash", "slam", "beacon" }) do
	Effects[name] = function() shown[#shown + 1] = name end
end
local function effects()
	local text = table.concat(shown, " ")
	table.clear(shown)
	return text
end

-- Зрада на дошці: фігура міняє колір без перерозставляння й не потрапляє до збитих.
do
	local view, rebuilds, attributes = newView()
	local state = Chess.fromFen("r1bqk2r/pppp1ppp/2n2n2/2b1p3/2B1P3/3P1N2/PPP2PPP/RNBQK2R w KQkq - 1 5")
	view:apply(table.concat({ 1, 8, 0, 0, Chess.toFen(state) }, ";"))
	Chess.defect(state, sq("c6"))
	attributes.WhiteBetrayed = Chess.KNIGHT
	view:apply(table.concat({ 1, 9, sq("c6"), sq("c6"), Chess.toFen(state) }, ";"))
	STEP()
	check("betrayal is shown", matches(view, state.board), true)
	check("betrayal effect", effects(), "charge beacon flash slam")
	STEP() -- наляканий король
	check("king is back on its square", matches(view, state.board), true)
	check("other boards do not shake my camera", SHAKES.count, 0)
	check("betrayal does not rebuild", rebuilds(), 1)
	check("nobody is in the tray", view.traySignature, "|")
	Chess.make(state, Chess.encode(sq("d7"), sq("c6")))
	view:apply(table.concat({ 1, 10, sq("d7"), sq("c6"), Chess.toFen(state) }, ";"))
	STEP()
	check("captured traitor lies with its new colour", view.traySignature, "2|")
	check("capture effect", effects(), "capture")
end

-- Мат у два ходи: ефект лише тоді, коли його щойно поставили, а не коли гравець зайшов пізніше.
do
	local view = newView()
	local state, ply, last = Chess.new(), 0, nil
	view:apply(table.concat({ 1, 0, 0, 0, Chess.toFen(state) }, ";"))
	for index, pair in ipairs({ { "f2", "f3" }, { "e7", "e5" }, { "g2", "g4" }, { "d8", "h4" } }) do
		check("only dust before mate", effects(), if index == 1 then "" else "dust")
		Chess.make(state, Chess.encode(sq(pair[1]), sq(pair[2])))
		ply += 1
		last = table.concat({ 1, ply, sq(pair[1]), sq(pair[2]), Chess.toFen(state) }, ";")
		view:apply(last)
		STEP()
	end
	check("queen lands first", effects(), "dust")
	STEP()
	check("then the king falls", effects(), "mate")
	check("mated king stays on its square", matches(view, state.board), true)
	newView():apply(last)
	check("late visitor sees no effect", effects(), "")
end

-- Програє один хід на новій дошці й каже, які ефекти показано.
local function effectsOf(fen, from, to, promotion)
	local view = newView()
	local state = Chess.fromFen(fen)
	local checkMarks = 0
	local mark = view.mark
	view.mark = function(self, folder, square, style)
		if style == "check" then
			checkMarks += 1
		end
		mark(self, folder, square, style)
	end
	view:apply(table.concat({ 1, 0, 0, 0, Chess.toFen(state) }, ";"))
	Chess.make(state, Chess.encode(sq(from), sq(to), promotion))
	view:apply(table.concat({ 1, 1, sq(from), sq(to), Chess.toFen(state) }, ";"))
	check("king is not marked before the piece lands " .. from .. to, checkMarks, 0)
	STEP()
	STEP()
	check("king is marked once if in check " .. from .. to, checkMarks, if Chess.inCheck(state) then 1 else 0)
	check("effects keep the position " .. from .. to, matches(view, state.board), true)
	return effects()
end
check("check effect", effectsOf("4k3/8/8/8/8/8/8/R3K3 w - - 0 1", "a1", "a8"), "dust check")
check("castling effect", effectsOf("4k3/8/8/8/8/8/8/4K2R w K - 0 1", "e1", "g1"), "dust dust")
check("promotion effect", effectsOf("8/P6k/8/8/8/8/8/K7 w - - 0 1", "a7", "a8", Chess.QUEEN), "beam promotion")
check(
	"capturing promotion with check",
	effectsOf("1r5k/P7/8/8/8/8/8/K7 w - - 0 1", "a7", "b8", Chess.QUEEN),
	"capture beam check promotion"
)

local function soundsOf(fen, from, to, promotion, audible)
	local view, heard, play = newView(), {}, Sounds.play
	Sounds.play = function(name) heard[#heard + 1] = name end
	view.audible = audible ~= false
	local state = Chess.fromFen(fen)
	view:apply(table.concat({ 1, 0, 0, 0, Chess.toFen(state) }, ";"))
	Chess.make(state, Chess.encode(sq(from), sq(to), promotion))
	view:apply(table.concat({ 1, 1, sq(from), sq(to), Chess.toFen(state) }, ";"))
	STEP()
	STEP()
	Sounds.play = play
	effects()
	return table.concat(heard, " ")
end
check("move is heard", soundsOf("4k3/8/8/8/8/8/8/4K2R w K - 0 1", "e1", "f1"), "move")
check("castling is heard", soundsOf("4k3/8/8/8/8/8/8/4K2R w K - 0 1", "e1", "g1"), "castle")
check("long castling is heard", soundsOf("4k3/8/8/8/8/8/8/R3K3 w Q - 0 1", "e1", "c1"), "castle")
check("promotion is heard", soundsOf("8/P6k/8/8/8/8/8/K7 w - - 0 1", "a7", "a8", Chess.QUEEN), "move promote")
check("capturing promotion is heard", soundsOf("1r5k/P7/8/8/8/8/8/K7 w - - 0 1", "a7", "b8", Chess.QUEEN), "capture promote")
check("mate is heard", soundsOf("7k/8/6K1/8/8/8/8/R7 w - - 0 1", "a1", "a8"), "move mate")
check("other boards are silent", soundsOf("7k/8/6K1/8/8/8/8/R7 w - - 0 1", "a1", "a8", nil, false), "")

-- Наступний хід приходить раніше, ніж догралася анімація: попередня завершується одразу й нічого не губить.
do
	local view = newView()
	local state = Chess.fromFen("4k3/P7/8/8/8/8/8/4K3 w - - 0 1")
	view:apply(table.concat({ 1, 0, 0, 0, Chess.toFen(state) }, ";"))
	for ply, move in ipairs({ { "a7", "a8", Chess.QUEEN }, { "e8", "e7" }, { "a8", "a7" } }) do
		Chess.make(state, Chess.encode(sq(move[1]), sq(move[2]), move[3]))
		view:apply(table.concat({ 1, ply, sq(move[1]), sq(move[2]), Chess.toFen(state) }, ";"))
	end
	check("rushed promotion still swaps the piece, stale check is skipped", effects(), "beam promotion")
	STEP()
	STEP()
	check("rushed moves end in the right position", matches(view, state.board), true)
	effects()
end

local seen = { castle = 0, passant = 0, promotion = 0 }
local random = 12345
local function nextRandom(limit)
	random = (random * 1103515245 + 12345) % 2147483648
	return random // 65536 % limit + 1
end
local wrong, extraRebuilds, games = 0, 0, 60
for game = 1, games do
	local view, rebuilds = newView()
	local state, ply = Chess.new(), 0
	view:apply(table.concat({ game, 0, 0, 0, Chess.toFen(state) }, ";"))
	while ply < 220 and Chess.status(state) == "playing" do
		local legal = Chess.legalMoves(state)
		local move = legal[nextRandom(#legal)]
		local from, to, promotion = Chess.decode(move)
		local kind = math.abs(state.board[from])
		if kind == 6 and math.abs(to - from) == 2 then seen.castle += 1 end
		if kind == 1 and to == state.ep then seen.passant += 1 end
		if promotion ~= 0 then seen.promotion += 1 end
		Chess.make(state, move)
		ply += 1
		view:apply(table.concat({ game, ply, from, to, Chess.toFen(state) }, ";"))
		STEP() -- догравання анімацій
		if not matches(view, state.board) then wrong += 1 end
	end
	extraRebuilds += rebuilds() - 1
end
check("board matches server", wrong, 0)
check("no fallback rebuilds", extraRebuilds, 0)
check("castling covered", seen.castle > 0, true)
check("en passant covered", seen.passant > 0, true)
check("promotion covered", seen.promotion > 0, true)
print("shown: castling " .. seen.castle .. ", en passant " .. seen.passant .. ", promotion " .. seen.promotion)

-- Режим дошки вибирає той, хто сів першим; після партії її розбирають з тренером.
do
	local match, attributes, site = newMatch("traitor")
	local anna, oleh = newPlayer("Анна"), newPlayer("Олег")
	site.seats.w.prompt.fire(anna)
	check("board starts in its own mode", attributes.Mode, "traitor")
	match:setMode(oleh, "classic")
	check("stranger cannot change the mode", attributes.Mode, "traitor")
	match:setMode(anna, "chess960")
	check("unknown mode is ignored", attributes.Mode, "traitor")
	match:setMode(anna, "classic")
	check("first player picks classic", attributes.Mode, "classic")
	check("seat prompt names the mode", site.seats.b.prompt.ObjectText, "Board 1 · Classic · 10 + 5")
	site.seats.b.prompt.fire(oleh)
	check("classic starts at once", attributes.Phase, "playing")
	match:setMode(anna, "traitor")
	check("mode is fixed during the game", attributes.Mode, "classic")
	match:openReview(anna)
	check("no review during the game", attributes.Review, "")
	play(match, { w = anna, b = oleh }, "e2e4 e7e5 f1c4 b8c6 d1h5 g8f6 h5f7")
	check("scholar's mate", attributes.Phase .. attributes.Winner, "overw")
	check("plies are recorded", #match.plies, 7)

	match:openReview(anna)
	check("coach is done", attributes.Review .. " " .. attributes.ReviewProgress, "ready 7/7")
	check("opener is on their own", attributes.WhiteReview .. "/" .. attributes.BlackReview, "solo/")
	check("review starts at the summary", attributes.WhiteReviewAt, -1)
	check("rival is invited", attributes.ReviewInvite, "b")
	check("one mark per ply", #attributes.ReviewMarks, 7)
	check("blunder and mate are marked", string.sub(attributes.ReviewMarks, 6, 7), "xb")
	check("an eval per position", #string.split(attributes.ReviewEvals, ","), 8)
	match:stepReview(oleh, 3)
	check("outsider cannot step", attributes.BlackReviewAt, -1)
	match:stepReview(anna, 3)
	check("solo steps alone", attributes.WhiteReviewAt .. "/" .. attributes.BlackReviewAt, "3/-1")
	match:stepReview(anna, 99)
	check("no step past the end", attributes.WhiteReviewAt, 3)

	match:openReview(oleh) -- його якраз кликали, тож він одразу дивиться разом з Анною
	check("invited player joins", attributes.WhiteReview .. "/" .. attributes.BlackReview, "lead/watch")
	check("watcher sees the same move", attributes.BlackReviewAt, 3)
	check("invite is answered", attributes.ReviewInvite, "")
	match:stepReview(oleh, 5)
	check("watcher cannot step", attributes.BlackReviewAt, 3)
	match:stepReview(anna, 5)
	check("leader steps for both", attributes.WhiteReviewAt .. "/" .. attributes.BlackReviewAt, "5/5")
	match:swapLead(oleh)
	check("lead is passed", attributes.WhiteReview .. "/" .. attributes.BlackReview, "watch/lead")
	match:stepReview(oleh, 6)
	check("new leader steps for both", attributes.WhiteReviewAt .. "/" .. attributes.BlackReviewAt, "6/6")

	match:soloReview(anna)
	check("each on their own", attributes.WhiteReview .. "/" .. attributes.BlackReview, "solo/solo")
	check("partner is told", toasts[#toasts], "Олег: Анна went solo")
	match:stepReview(anna, 1)
	check("apart they step alone", attributes.WhiteReviewAt .. "/" .. attributes.BlackReviewAt, "1/6")
	match:callReview(anna)
	check("called over", attributes.ReviewInvite, "b")
	match:declineReview(oleh)
	check("declined", attributes.ReviewInvite, "")
	check("caller is told", toasts[#toasts], "Анна: Олег is not joining right now")
	match:joinReview(anna)
	check("joining the other", attributes.WhiteReview .. "/" .. attributes.BlackReview .. attributes.WhiteReviewAt, "watch/lead6")

	match:leave(oleh)
	check("partner hears about leaving", toasts[#toasts], "Анна: Олег left the review")
	check("left alone with the review", attributes.Phase .. attributes.WhiteReview .. "/" .. attributes.BlackReview, "oversolo/")
	match:stepReview(anna, 2)
	check("still can step", attributes.WhiteReviewAt, 2)
	match:leave(anna)
	check("free board forgets the review", attributes.Review .. attributes.ReviewPlies .. attributes.WhiteReview, "")
	check("free board returns to its mode", attributes.Mode, "traitor")
end

-- Розбір на дошці: крок уперед — звичайний хід, а зрада стає на місце без сцени.
do
	local view, rebuilds = newView()
	local state = Chess.new()
	local plies = {}
	for text in string.gmatch("g1f3 b8c6 f3g1 c6b8 g1f3 b8c6 f3g1 g8f6", "%S+") do
		plies[#plies + 1] = "m" .. Chess.encode(sq(string.sub(text, 1, 2)), sq(string.sub(text, 3, 4)), 0)
	end
	plies[#plies + 1] = "d" .. sq("c6")
	local positions = Review.positions(plies)
	local function show(at)
		local entry = positions[at]
		view:apply(table.concat({ 1, at, entry.from, entry.to, entry.fen }, ";"), entry.joined)
		STEP()
	end
	check("no one has joined before the betrayal", positions[8].joined[1], nil)
	check("the knight joins white", positions[9].joined[1], Chess.KNIGHT)
	show(7)
	effects()
	show(8)
	check("stepping forward plays the move", rebuilds() .. " " .. effects(), "1 dust")
	show(9)
	check("replayed betrayal has no scene", effects(), "")
	check("replayed betrayal changes the colour", view.pieces[sq("c6")].piece, Chess.KNIGHT)
	show(5)
	check("stepping back shows that position", view.pieces[sq("f3")].piece, Chess.KNIGHT)
end

do
	local match, attributes, site = newMatch("classic")
	local anna, guest = newPlayer("Анна"), newPlayer("Гість")
	local white = { rating = 900, fen = "r5k1/5ppp/8/8/8/8/1R3PPP/1R4K1 b - -", line = "g8h8 b2b8 a8b8 b1b8" }
	local black = { rating = 1000, fen = "1r4k1/1r3ppp/8/8/8/8/5PPP/R5K1 w - -", line = "g1h1 b7b1 a1b1 b8b1" }
	local twoMates = { rating = 700, fen = "6k1/5ppp/8/8/8/8/5PPP/RR4K1 b - -", line = "g8h8 a1a8" }
	local promotion = { rating = 700, fen = "7k/P7/6K1/8/8/8/8/8 b - -", line = "h8g8 a7a8q" }
	local function field(index)
		return string.split(attributes.Puzzle, ";")[index]
	end
	local function ply()
		return tonumber(string.split(attributes.Position, ";")[2])
	end
	local function go(text, kind)
		match:move(anna, sq(string.sub(text, 1, 2)), sq(string.sub(text, 3, 4)), kind or 0)
	end
	local function leaks(text)
		for _, value in pairs(attributes) do
			if type(value) == "string" and string.find(value, text, 1, true) then
				return true
			end
		end
		return false
	end

	check("no puzzle on a free board", attributes.Puzzle, "")
	check("puzzles take a free board", Match.quickPuzzles({ match }, anna), true)
	check("puzzle phase", attributes.Phase .. " " .. attributes.Mode .. " " .. field(1), "puzzle puzzle solve")
	check("first puzzle suits the level", math.abs(tonumber(field(2)) - 800) < 50, true)
	check("nobody can sit across", site.seats.w.prompt.Enabled or site.seats.b.prompt.Enabled, false)
	check("the board is busy for others", Match.quickPuzzles({ match }, guest), false)
	check("a player at the board stays there", Match.quickPuzzles({ match }, anna), true)

	match:showPuzzle(anna, white)
	check("solver sits on the side to move", attributes.WhiteId, anna.UserId)
	check("the opponent has moved", string.find(attributes.Position, ";1;63;64;") ~= nil, true)
	check("the solution is not shown", leaks("b2b8") or leaks("b1b8") or field(6) ~= "0" or field(7) ~= "0", false)
	go("b2b8")
	check("the opponent replies by itself", ply() .. " " .. field(1), "3 solve")
	check("the reply is on the board", match.state.board[sq("b8")], -Chess.ROOK)
	go("b1b8")
	check("puzzle solved", field(1) .. " " .. field(4), "solved 1")
	check("level goes up", LEVELS[anna], 830)
	check("solved puzzle is counted", FUNNEL[anna]["Puzzle solved"], 1)
	go("g1f1")
	check("no moves after the end", ply(), 4)

	match:showPuzzle(anna, black)
	check("solver changes sides", attributes.BlackId .. " " .. attributes.WhiteId, anna.UserId .. " 0")
	local seen, before = {}, ply()
	local wait = task.wait
	task.wait = function()
		seen[#seen + 1] = field(1) .. ply()
		go("g8f8")
	end
	go("h7h6")
	task.wait = wait
	check("a wrong move is shown first", table.concat(seen, " "), "wrong2")
	check("then it is taken back", field(1) .. " " .. match.state.board[sq("h7")] .. " " .. match.state.board[sq("h6")], "solve " .. -Chess.PAWN .. " 0")
	check("the take-back is a new position", ply() - before, 3)
	check("a mistake lowers the level", LEVELS[anna], 785)
	go("h7h5")
	check("only the first mistake counts", LEVELS[anna], 785)
	go("e2e4")
	check("an illegal move changes nothing", field(1) .. ply(), "solve7")
	go("b7b1")
	go("b8b1")
	check("solved after a mistake", field(1) .. " " .. field(4) .. " " .. field(5) .. " " .. LEVELS[anna], "solved 2 0 785")

	match:showPuzzle(anna, twoMates)
	go("b1b8")
	check("any checkmate solves the puzzle", field(1) .. " " .. field(5), "solved 1")
	match:showPuzzle(anna, promotion)
	go("a7a8", Chess.ROOK)
	check("another mating promotion is fine too", field(1), "solved")
	LEVELS[anna] = 800

	match:showPuzzle(anna, white)
	match:hintPuzzle(anna)
	check("first hint shows the piece", field(6) .. " " .. field(7), sq("b2") .. " 0")
	check("a hint costs the level", LEVELS[anna], 755)
	match:hintPuzzle(anna)
	match:hintPuzzle(anna)
	check("second hint shows the move", field(6) .. " " .. field(7), sq("b2") .. " " .. sq("b8"))
	go("b2b8")
	check("the hint is gone after the move", field(6), "0")
	match:nextPuzzle(guest)
	check("strangers cannot skip", ply(), 3)
	match:nextPuzzle(anna)
	check("next puzzle", ply() .. " " .. field(1) .. " " .. LEVELS[anna], "1 solve 755")
	match:nextPuzzle(anna)
	check("skipping costs the level", LEVELS[anna], 710)

	local position = attributes.Position
	match:resign(anna)
	match:offerDraw(anna)
	match:askRematch(anna)
	match:betray(anna)
	match:openReview(anna)
	match:setMode(anna, "traitor")
	match:addBot(anna, "easy")
	match:startPuzzles(anna)
	CLOCK.now += 5000
	match:checkClock()
	check("the sign names the mode", site.seats.w.prompt.ObjectText, "Board 1 · Puzzles")
	check("other actions do nothing", attributes.Phase .. " " .. attributes.Mode .. " " .. tostring(attributes.Position == position), "puzzle puzzle true")
	check("puzzles are not wins", WINS[anna], nil)

	local pending
	task.wait = function() pending = coroutine.running() coroutine.yield() end
	task.spawn = function(callback) coroutine.wrap(callback)() end
	match:showPuzzle(anna, white)
	check("the first move is watched", field(1), "watch")
	go("b2b8")
	match:hintPuzzle(anna)
	check("no moves or hints meanwhile", ply() .. " " .. field(6), "0 0")
	match:nextPuzzle(anna)
	check("a second press on next is not a skip", LEVELS[anna], 710)
	match:leave(anna)
	check("a late reply is dropped", coroutine.resume(pending), true)
	task.wait, task.spawn = wait, function(callback, ...) callback(...) end
	check("leaving stops the puzzle", attributes.Phase .. " " .. attributes.Mode .. " " .. attributes.Puzzle .. ply(), "idle classic 0")
	check("the board is free again", Match.of(anna) == nil and site.seats.w.prompt.Enabled and site.seats.b.prompt.Enabled, true)
	check("a game starts after puzzles", Match.quickPlay({ match }, anna, "classic") and attributes.Phase, "playing")
	match:leave(anna)
end

do
	local saved = STORES.ChessPuzzleLevels
	local function visitor(id)
		local attributes = {}
		return {
			UserId = id,
			SetAttribute = function(_, name, value) attributes[name] = value end,
			GetAttribute = function(_, name) return attributes[name] end,
		}
	end
	saved["501"] = 1500
	local back = visitor(501)
	SavedStats.setup(back)
	check("saved level is loaded", SavedStats.puzzleLevel(back), 1500)
	check("loading writes nothing", STORES.writes, 0)
	SavedStats.setPuzzleLevel(back, 1530)
	check("a new level is saved at once", saved["501"], 1530)
	SavedStats.setPuzzleLevel(back, 9000)
	check("the level has a ceiling", saved["501"], Config.PUZZLES.hardest)
	SavedStats.setPuzzleLevel(back, 0)
	check("the level has a floor", saved["501"], Config.PUZZLES.easiest)
	local writes = STORES.writes
	SavedStats.setPuzzleLevel(back, 0)
	check("the same level is not saved twice", STORES.writes, writes)

	STORES.broken = 2
	SavedStats.setPuzzleLevel(back, 900)
	check("a failed save is tried again", saved["501"], 900)
	STORES.broken = 100
	SavedStats.setPuzzleLevel(back, 930)
	check("but not forever", STORES.broken, 95)
	STORES.broken = 0

	local wait, spawn, pending = task.wait, task.spawn, nil
	task.wait = function() pending = coroutine.running() coroutine.yield() end
	task.spawn = function(callback) coroutine.wrap(callback)() end
	SavedStats.setPuzzleLevel(back, 960)
	SavedStats.setPuzzleLevel(back, 990)
	check("saves do not pile up", saved["501"], 960)
	local saving, closed = pending, false
	coroutine.wrap(function() ON_CLOSE() closed = true end)()
	local closing = pending
	coroutine.resume(saving)
	saving = pending
	check("the server waits for the last save", closed == false and saved["501"], 990)
	coroutine.resume(saving)
	coroutine.resume(closing)
	check("then it closes", closed, true)
	task.wait, task.spawn = wait, spawn

	local early = visitor(501)
	saved["501"] = 1500
	SavedStats.setPuzzleLevel(early, 830)
	SavedStats.setup(early)
	check("progress made before loading is kept", saved["501"], 1530)

	STORES.offline = true
	local unlucky = visitor(501)
	SavedStats.setup(unlucky)
	SavedStats.setPuzzleLevel(unlucky, 770)
	check("a failed load never overwrites the saved level", SavedStats.puzzleLevel(unlucky) .. " " .. saved["501"], "770 1530")
	STORES.offline = false
end

print("passed " .. passed .. ", failed " .. failed)
