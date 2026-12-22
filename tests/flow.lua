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
local function newSite()
	local attributes = {}
	local model = {}
	function model:SetAttribute(name, value) attributes[name] = value end
	function model:GetAttribute(name) return attributes[name] end
	local function seat()
		local prompt = { Enabled = true, Triggered = {} }
		function prompt.Triggered:Connect(callback) prompt.fire = callback end
		return { prompt = prompt, ground = STUB }
	end
	return { model = model, seats = { w = seat(), b = seat() }, status = {} }, attributes
end
local nextId = 0
local function newPlayer(name)
	nextId += 1
	return { UserId = nextId, DisplayName = name }
end
local function newMatch()
	local site, attributes = newSite()
	local match = Match.new(site, function(player, text)
		toasts[#toasts + 1] = player.DisplayName .. ": " .. text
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
	check("mate", attributes.Result, "Мат! Перемога білих")
	check("winner", attributes.Winner, "w")
	check("notation", attributes.Moves, "e4 e5 Сc4 Кc6 Фh5 Кf6 Фxf7#")
	check("win counted", WINS[anna], 1)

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
	check("draw agreed", attributes.Result .. attributes.Winner, "Нічия за згодоюdraw")

	match:leave(oleh)
	check("partner stays", attributes.Phase .. attributes.BlackName, "overАнна")
	site.seats.w.prompt.fire(guest)
	check("new rival starts a game", attributes.Phase .. attributes.WhiteName, "playingГість")
	match:leave(guest)
	check("leaving loses", attributes.Winner, "b")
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
	check("flag falls", attributes.Result, "Час вийшов. Перемога чорних")
	check("clock shows zero", attributes.WhiteClock, 0)

	match:askRematch(players.w)
	match:askRematch(players.b)
	match:resign(players.w)
	check("resign", attributes.Result, "Чорні здалися. Перемога білих")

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
	check("bot name", attributes.WhiteName, "Бот · середній")
	check("no clock with bot", attributes.WhiteClock, -1)
	check("bot opens the game", match:turnSide(), "b")
	match:move(player, sq("e7"), sq("e5"), 0)
	check("bot answers", #match.sans, 3)
	match:offerDraw(player)
	check("bot declines", toasts[#toasts], "Ігор: Бот відмовляється від нічиєї")
	match:resign(player)
	match:askRematch(player)
	check("bot rematch is instant", attributes.Phase .. attributes.BlackName, "playingБот · середній")
	match:leave(player)
	check("table is free", attributes.Phase .. attributes.WhiteName .. attributes.BlackName, "idle")
end

-- 4. Показ дошки: після кожного ходу фігури збігаються з позицією сервера без повного перерозставляння.
local function newView()
	local rebuilds = 0
	local view = BoardView.new({ Name = "Board", GetAttribute = function() return STUB end }, STUB)
	local original = view.rebuild
	view.rebuild = function(self, board)
		rebuilds += 1
		original(self, board)
	end
	return view, function() return rebuilds end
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

print("passed " .. passed .. ", failed " .. failed)
