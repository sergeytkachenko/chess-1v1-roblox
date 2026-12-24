-- Тести логіки. Перед запуском сюди підставляються модулі Chess і ChessAI.

local passed, failed = 0, 0
local function check(name, got, expected)
	if got == expected then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name .. ": got " .. tostring(got) .. ", expected " .. tostring(expected))
	end
end

local LETTERS = { "", "N", "B", "R", "Q", "K" }

-- 1. Perft: кількість позицій на глибині n порівнюємо з відомими еталонами.
local function perft(s, depth)
	local count = 0
	for _, move in ipairs(Chess.generate(s, false)) do
		Chess.make(s, move)
		if not Chess.leftKingInCheck(s) then
			count += if depth == 1 then 1 else perft(s, depth - 1)
		end
		Chess.unmake(s)
	end
	return count
end

local PERFT = {
	{ Chess.START_FEN, { 20, 400, 8902, 197281 } },
	{ "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1", { 48, 2039, 97862 } },
	{ "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1", { 14, 191, 2812, 43238 } },
	{ "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1", { 6, 264, 9467 } },
	{ "rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8", { 44, 1486, 62379 } },
	{ "r4rk1/1pp1qppp/p1np1n2/2b1p1B1/2B1P1b1/P1NP1N2/1PP1QPPP/R4RK1 w - - 0 10", { 46, 2079, 89890 } },
}
for i, case in ipairs(PERFT) do
	local s = Chess.fromFen(case[1])
	local before = Chess.toFen(s)
	for depth, expected in ipairs(case[2]) do
		check("perft " .. i .. " depth " .. depth, perft(s, depth), expected)
	end
	check("state restored " .. i, Chess.toFen(s), before)
end

-- 2. Завершення партії.
local function status(fen)
	return Chess.status(Chess.fromFen(fen))
end
check("fool's mate", status("rnb1kbnr/pppp1ppp/8/4p3/6Pq/5P2/PPPPP2P/RNBQKBNR w KQkq - 1 3"), "checkmate")
check("back rank mate", status("R5k1/5ppp/8/8/8/8/8/6K1 b - - 0 1"), "checkmate")
check("stalemate", status("7k/5Q2/6K1/8/8/8/8/8 b - - 0 1"), "stalemate")
check("K vs K", status("8/8/4k3/8/8/4K3/8/8 w - - 0 1"), "insufficient")
check("K+N vs K", status("8/8/4k3/8/8/4K3/5N2/8 w - - 0 1"), "insufficient")
check("same colour bishops", status("8/8/4k3/8/8/4K3/5B2/b7 w - - 0 1"), "insufficient")
check("opposite bishops play on", status("8/8/4k3/8/8/4K3/5B2/1b6 w - - 0 1"), "playing")
check("K+P vs K play on", status("8/8/4k3/8/8/4K3/5P2/8 w - - 0 1"), "playing")
check("fifty moves", status("8/8/4k3/8/8/4K3/5R2/8 w - - 100 90"), "fifty")
check("start", status(Chess.START_FEN), "playing")

-- 3. Гра за записом ходів, як це робить сервер.
local function play(s, counts, name)
	for _, move in ipairs(Chess.legalMoves(s)) do
		if Chess.san(s, move, LETTERS) == name then
			Chess.make(s, move)
			local key = Chess.key(s)
			counts[key] = (counts[key] or 0) + 1
			return true
		end
	end
	return false
end
local function playLine(line, fen)
	local s = Chess.fromFen(fen or Chess.START_FEN)
	local counts = { [Chess.key(s)] = 1 }
	for name in string.gmatch(line, "%S+") do
		if not play(s, counts, name) then
			return s, counts, "illegal " .. name
		end
	end
	return s, counts, "ok"
end

local s, counts, result = playLine("e4 e5 Nf3 Nc6 Bb5 a6 Ba4 Nf6 O-O Be7 Re1 b5 Bb3 O-O c3 d5 exd5 Nxd5 Nxe5 Nxe5 Rxe5 c6")
check("Marshall line", result, "ok")
check("Marshall fen", Chess.toFen(s), "r1bq1rk1/4bppp/p1p5/1p1nR3/8/1BP5/PP1P1PPP/RNBQ2K1 w - - 0 12")

s, counts, result = playLine("e4 a6 e5 d5 exd6")
check("en passant", result, "ok")
check("en passant removes pawn", s.board[Chess.parseSquare("d5")], 0)

s, counts, result = playLine("Nf3 Nf6 Ng1 Ng8 Nf3 Nf6 Ng1 Ng8")
check("threefold", Chess.status(s, counts), "repetition")
s, counts, result = playLine("Nf3 Nf6 Ng1 Ng8")
check("twofold is not a draw", Chess.status(s, counts), "playing")

s, counts, result = playLine("e4 e5 Bc4 Nc6 Qh5 Nf6 Qxf7#")
check("scholar's mate", result .. " " .. Chess.status(s, counts), "ok checkmate")

local function sanOf(fen, from, to, promotion)
	local state = Chess.fromFen(fen)
	return Chess.san(state, Chess.encode(Chess.parseSquare(from), Chess.parseSquare(to), promotion), LETTERS)
end
check("san file", sanOf("4k3/8/8/8/8/8/4K3/R6R w - - 0 1", "a1", "d1"), "Rad1")
check("san rank", sanOf("4k3/8/8/R7/8/8/8/R3K3 w - - 0 1", "a5", "a3"), "R5a3")
check("san promotion", sanOf("4k3/P7/8/8/8/8/8/4K3 w - - 0 1", "a7", "a8", 5), "a8=Q+")
check("castling blocked by attack", select(3, playLine("O-O", "4k3/8/8/8/8/8/8/4K2R w K - 0 1")), "ok")
check("castling through check", select(3, playLine("O-O", "4kr2/8/8/8/8/8/8/4K2R w K - 0 1")), "illegal O-O")

-- 4. Бот: тактика.
math.randomseed(7)
local function botMove(fen, level)
	local state = Chess.fromFen(fen)
	local move, info = ChessAI.choose(state, level, {})
	check("bot leaves position intact", Chess.toFen(state), fen)
	return Chess.san(state, move, LETTERS), info
end
check("bot mate in 1", (botMove("6k1/5ppp/8/8/8/8/8/R5K1 w - - 0 10", "medium")), "Ra8#")
check("bot mate in 1 hard", (botMove("6k1/5ppp/8/8/8/8/8/R5K1 w - - 0 10", "hard")), "Ra8#")
check("bot mate in 2", (botMove("kbK5/pp6/1P6/8/8/8/8/R7 w - - 0 10", "hard")), "Ra6")
check("bot takes free queen", (botMove("4k3/8/8/3q4/4P3/8/8/4K3 w - - 0 10", "medium")), "exd5")
local san, info = botMove("r1bqkbnr/pppp1ppp/2n5/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R w KQkq - 2 3", "hard")
print("hard bot: " .. san .. ", depth " .. info.depth .. ", nodes " .. info.nodes)

-- 5. Партії бот проти бота: жодних помилок, сильніший рівень виграє.
local function selfPlay(white, black, budgetMoves)
	local state = Chess.new()
	local seen = { [Chess.key(state)] = 1 }
	for ply = 1, budgetMoves do
		local now = Chess.status(state, seen)
		if now ~= "playing" then
			return now, state, ply
		end
		local move = ChessAI.choose(state, if state.turn == 1 then white else black, { counts = seen })
		local legal = false
		for _, candidate in ipairs(Chess.legalMoves(state)) do
			legal = legal or candidate == move
		end
		if not legal then
			return "ILLEGAL MOVE", state, ply
		end
		Chess.make(state, move)
		local key = Chess.key(state)
		seen[key] = (seen[key] or 0) + 1
	end
	return "unfinished", state, budgetMoves
end
for game = 1, 4 do
	local mediumIsWhite = game % 2 == 1
	local outcome, state, ply =
		selfPlay(if mediumIsWhite then "medium" else "easy", if mediumIsWhite then "easy" else "medium", 300)
	local winner = if outcome == "checkmate" then (if state.turn == 1 then "black" else "white") else "none"
	print("self-play " .. game .. ": " .. outcome .. ", winner " .. winner .. ", plies " .. ply)
	check("medium beats easy " .. game, winner, if mediumIsWhite then "white" else "black")
end

-- 6. Режим «Зрадник»: коли фігура може перейти до суперника і що стає з позицією.
local function canDefect(fen, square)
	local state = Chess.fromFen(fen)
	local result = Chess.canDefect(state, Chess.parseSquare(square), 5)
	check("canDefect leaves position intact", Chess.toFen(state), fen)
	return result
end
local function defected(fen, square)
	local state = Chess.fromFen(fen)
	Chess.defect(state, Chess.parseSquare(square))
	return Chess.toFen(state)
end
check("knight may defect", canDefect("4k3/8/2n5/8/8/8/8/4K3 w - - 0 5", "c6"), true)
check("bishop may defect", canDefect("4k3/8/8/2B5/8/8/8/4K3 b - - 0 5", "c5"), true)
check("too early", canDefect("4k3/8/2n5/8/8/8/8/4K3 w - - 0 4", "c6"), false)
check("not while in check", canDefect("4k3/8/2n5/8/8/8/8/r3K3 w - - 0 5", "c6"), false)
check("must not give check", canDefect("4k3/8/5n2/8/8/8/8/4K3 w - - 0 5", "f6"), false)
check("bishop must not give check", canDefect("4k3/8/8/1b6/8/8/8/4K3 w - - 0 5", "b5"), false)
check("blocked bishop may defect", canDefect("4k3/3p4/8/1b6/8/8/8/4K3 w - - 0 5", "b5"), true)
check("queen cannot defect", canDefect("4k3/8/8/q7/8/8/8/6K1 w - - 0 5", "a5"), false)
check("own piece cannot defect", canDefect("4k3/8/2N5/8/8/8/8/4K3 w - - 0 5", "c6"), false)
check("empty square cannot defect", canDefect("4k3/8/2n5/8/8/8/8/4K3 w - - 0 5", "d4"), false)
check("defect takes the turn", defected("4k3/8/2n5/8/8/8/8/4K3 w - - 7 5", "c6"), "4k3/8/2N5/8/8/8/8/4K3 b - - 0 5")
check(
	"defect clears en passant, counts the move",
	defected("4k3/8/8/8/3pP3/2N5/8/4K3 b - e3 3 5", "c3"),
	"4k3/8/8/8/3pP3/2n5/8/4K3 w - - 0 6"
)
check("defect keeps castling rights", defected("r3k2r/8/2n5/8/8/8/8/R3K2R w KQkq - 0 5", "c6"), "r3k2r/8/2N5/8/8/8/8/R3K2R b KQkq - 0 5")
check("four candidates each", #Chess.traitorSquares(Chess.new(), 1) + #Chess.traitorSquares(Chess.new(), -1), 8)

do
	local state = Chess.fromFen("4k3/pppppppp/2n5/8/8/8/PPPPPPPP/4K3 w - - 0 8")
	local before = Chess.toFen(state)
	local _, best = ChessAI.choose(state, "medium", {})
	check("bot sees a useful betrayal", ChessAI.prefersDefect(state, Chess.parseSquare("c6"), "medium", best.score, {}), true)
	check("bot prefers mate", ChessAI.prefersDefect(state, Chess.parseSquare("c6"), "medium", 99999, {}), false)
	check("prefersDefect leaves position intact", Chess.toFen(state), before)
end

do
	-- Ходи наперед: лише форма ходу, чужі й свої фігури не заважають.
	local state = Chess.new()
	local function premoves(name)
		return #Chess.premoveTargets(state, Chess.parseSquare(name))
	end
	check("premove: knight", premoves("b1"), 3)
	check("premove: bishop looks through pawns", premoves("c1"), 7)
	check("premove: rook", premoves("a1"), 14)
	check("premove: queen", premoves("d1"), 21)
	check("premove: pawn steps and both captures", premoves("e2"), 4)
	check("premove: black pawn on the edge", premoves("a7"), 3)
	check("premove: king with both castlings", premoves("e1"), 7)
	check("premove: empty square", premoves("e4"), 0)
	state.castling = 0
	check("premove: king without castling", premoves("e8"), 5)
end

-- Розбір партії: запис півходів, позначки тренера, підсумок і репліки.
do
	-- Ходи через пробіл; "!c6" — зрада фігури на c6.
	local function record(line)
		local state, plies, sans = Chess.new(), {}, {}
		for text in string.gmatch(line, "%S+") do
			if string.sub(text, 1, 1) == "!" then
				local square = Chess.parseSquare(string.sub(text, 2))
				sans[#sans + 1] = "Betrayal:N" .. string.sub(text, 2)
				plies[#plies + 1] = "d" .. square
				Chess.defect(state, square)
			else
				local move = Chess.encode(Chess.parseSquare(string.sub(text, 1, 2)), Chess.parseSquare(string.sub(text, 3, 4)), 0)
				sans[#sans + 1] = Chess.san(state, move, LETTERS)
				plies[#plies + 1] = "m" .. move
				Chess.make(state, move)
			end
		end
		return plies, sans, state
	end

	-- Дитячий мат: чорні зівають f7.
	local plies, sans, final = record("e2e4 e7e5 f1c4 b8c6 d1h5 g8f6 h5f7")
	local positions = Review.positions(plies)
	check("review starts from the first position", positions[0].fen, Chess.toFen(Chess.new()))
	check("review replays to the last position", positions[7].fen, Chess.toFen(final))
	check("review knows where the piece went", Chess.squareName(positions[7].to), "f7")

	local progress = 0
	local result = Coach.analyse(plies, { letters = LETTERS, progress = function(done) progress = done end })
	check("coach reports progress", progress, 7)
	check("one mark per ply", #result.marks, 7)
	local game = Review.read(table.concat(plies, " "), table.concat(sans, " "), result.marks, result.evals, result.better)
	check("review is ready", game.ready and game.count, 7)
	check("eval for the first and the last position", game.evals[0] ~= nil and game.evals[7], Review.MATE)
	check("walking into mate is a blunder", game.marks[6], "x")
	check("coach names a better move", game.better[6] ~= "-" and game.better[6] ~= "Nf6", true)
	check("mate is the best move", game.marks[7], "b")
	check("good moves need no advice", game.better[7], "-")
	check("blunder is counted for black", game.summary.b.x, 1)
	check("best move is counted for white", game.summary.w.b >= 1, true)
	check("blunder is a big moment", table.find(game.moments, 6) ~= nil, true)
	check("coach introduces the game", Review.lineFor(game, -1, "w"), "intro_w")
	check("coach on the first position", Review.lineFor(game, 0, "w"), "start")
	check("coach on the blunder", Review.lineFor(game, 6, "w"), "x_b")
	check("coach on the mate", Review.lineFor(game, 7, "w"), "mate_w")
	check("coach on a calm move", Review.lineFor(game, 1, "w"), if game.marks[1] == "-" then "quiet" else game.marks[1] .. "_w")
	for _, key in ipairs({ "intro_w", "start", "x_b", "mate_w", "quiet", "wait" }) do
		check("line " .. key .. " has words", type(Review.LINES[key]), "string")
	end

	local waiting = Review.read(table.concat(plies, " "), table.concat(sans, " "), "", "", "")
	check("no marks while the coach thinks", waiting.ready, false)
	check("coach asks to wait", Review.lineFor(waiting, -1, "w"), "wait")
	check("cancelled review gives nothing", Coach.analyse(plies, { letters = LETTERS, cancelled = function() return true end }), nil)

	check("white move title", Review.title(7, "Qxf7#"), "4. Qxf7#")
	check("black move title", Review.title(6, "Nf6"), "3… Nf6")
	check("betrayal title", Review.title(9, "Betrayal:Nc6"), "5. Betrayal")
	check("next moment", Review.nextMoment({ 3, 6 }, 3), 6)
	check("no moment left", Review.nextMoment({ 3, 6 }, 6), nil)
	check("small loss is fine", Review.grade(20, -10), "-")
	check("inaccuracy", Review.grade(60, 0), "i")
	check("mistake", Review.grade(100, -100), "m")
	check("blunder", Review.grade(0, -400), "x")
	check("a won game cannot be blundered further", Review.grade(3000, 1500), "-")
	check("even position", table.concat({ Review.describe(10) }, "|"), "Even|0.0|0.5")
	check("white is ahead", table.concat({ Review.describe(250) }, "|"), "White is ahead|+2.5|0.625")
	check("black is far ahead", select(3, Review.describe(-5000)), 0.05)
	check("checkmate on the board", table.concat({ Review.describe(-Review.MATE) }, "|"), "Checkmate|#|0")
	check("mate ahead", (Review.describe(Review.MATE - 3)), "White mates in 2")

	-- Зрада в записі: кінь чорних переходить до білих, а хід — до чорних.
	local betrayed, _, after = record("g1f3 b8c6 f3g1 c6b8 g1f3 b8c6 f3g1 g8f6 !c6")
	local story = Review.positions(betrayed)
	check("betrayal is replayed", story[9].fen, Chess.toFen(after))
	check("betrayal stays on its square", story[9].from == story[9].to and Chess.squareName(story[9].to), "c6")
	check("who joined whom", story[9].joined[Chess.WHITE], Chess.KNIGHT)
	check("nobody joined before that", story[8].joined[Chess.WHITE], nil)
	local marked = Coach.analyse(betrayed, { letters = LETTERS })
	check("betrayal gets its own mark", string.sub(marked.marks, 9, 9), "t")
	check("betrayal is a big moment", Review.moments({ "-", "-", "t" })[1], 3)
end

do
	local promotions = { [""] = 0, n = Chess.KNIGHT, b = Chess.BISHOP, r = Chess.ROOK, q = Chess.QUEEN }
	local count, broken, underpromotions, easiest, hardest = 0, 0, 0, math.huge, 0
	for line in string.gmatch(PuzzleData, "[^\n]+") do
		local rating, fen, moves = string.match(line, "^(%d+)|([^|]+)|([%w ]+)$")
		local state = Chess.fromFen(fen or "8/8/8/8/8/8/8/8 w - -")
		local plies = 0
		for from, to, promotion in string.gmatch(moves or "", "(%l%d)(%l%d)(%l?)") do
			local move = Chess.encode(Chess.parseSquare(from), Chess.parseSquare(to), promotions[promotion])
			if not table.find(Chess.legalMoves(state), move) then
				plies = -1
				break
			end
			Chess.make(state, move)
			plies += 1
			if plies % 2 == 0 and promotion ~= "" and promotion ~= "q" then
				underpromotions += 1
			end
		end
		if plies < 2 or plies % 2 == 1 then
			broken += 1
			print("broken puzzle: " .. line)
		end
		count += 1
		easiest, hardest = math.min(easiest, tonumber(rating) or 0), math.max(hardest, tonumber(rating) or math.huge)
	end
	check("every puzzle follows the rules of the game", broken, 0)
	check("a hint never hides an underpromotion", underpromotions, 0)
	check("there are thousands of puzzles", count > 2000, true)
	check("puzzles go from easy to hard", easiest < 700 and hardest > 2300, true)
	check("the pack fits into one script", #PuzzleData < 199000, true)
end

do
	local covered = { welcome = true }
	local function parse(text)
		local promotion = tonumber(string.sub(text, 5, 5)) or 0
		return Chess.encode(Chess.parseSquare(string.sub(text, 1, 2)), Chess.parseSquare(string.sub(text, 3, 4)), promotion)
	end
	local function patient()
		return { spokeAt = -100, times = {} }
	end
	local function comment(fen, text, facts)
		facts = facts or {}
		local before = Chess.fromFen(fen)
		local after, move = Chess.clone(before), parse(text)
		Chess.make(after, move)
		local score, wanted = facts.score, facts.wanted and parse(facts.wanted)
		if not score then
			score, wanted = Coach.judge(before, {})
		end
		local topic, better = LiveCoach.onMove(patient(), {
			before = before,
			after = after,
			move = move,
			score = score,
			wanted = wanted,
			reply = facts.reply or Coach.judge(after, {}),
			lastCapture = facts.lastCapture and Chess.parseSquare(facts.lastCapture),
			letters = LETTERS,
		})
		covered[topic or "silence"] = true
		return topic, better
	end
	local function advice(fen, memory)
		local state = Chess.fromFen(fen)
		local _, best = Coach.judge(state, {})
		local topic = LiveCoach.onTurn(memory or patient(), state, best)
		covered[topic or "silence"] = true
		return topic
	end

	for _, fen in ipairs({
		"r1bqkbnr/pppp1ppp/2n5/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R b KQkq - 3 3",
		"r2q1rk1/ppp2ppp/2npbn2/2b1p3/2B1P3/2NPBN2/PPP2PPP/R2Q1RK1 w - - 0 8",
		"r1bq1rk1/pp2bppp/2n1pn2/2pp4/3P1B2/2PBPN2/PP1N1PPP/R2QK2R w KQ - 0 8",
		"2r3k1/pp3ppp/4p3/3pP3/3P4/P4N2/1P3PPP/2R3K1 w - - 0 24",
	}) do
		local started = os.clock()
		Coach.judge(Chess.fromFen(fen), {})
		print(string.format("coach thinks %.0f ms, passed", (os.clock() - started) * 1000))
	end

	local START = Chess.toFen(Chess.new())
	local BACK_RANK = "6k1/5ppp/8/8/8/8/5PPP/R5K1 w - - 0 20"
	local KNIGHT_HANGS = "4k3/8/8/3n4/8/8/8/3QK3 w - - 0 20"
	local EVEN = { score = 0, reply = 0, wanted = "b1c3" }

	local topic, better = comment(BACK_RANK, "h2h3")
	check("coach sees a missed mate", topic, "missed_mate")
	check("coach shows the mate", better, "Ra8#")
	topic, better = comment("4r1k1/5ppp/8/8/8/8/5PPP/R5K1 w - - 0 20", "a1a7")
	check("coach sees an open back rank", topic, "mate_danger")
	check("coach shows how to avoid it", better ~= nil and better ~= "Ra7", true)
	check("coach sees a hanging queen", (comment("4k3/8/8/3p4/8/8/4Q3/4K3 w - - 0 20", "e2e4")), "hang")
	check("coach sees a blunder", (comment(START, "a2a3", { score = 0, reply = 400, wanted = "e2e4" })), "blunder")
	check("coach sees a mistake", (comment(START, "a2a3", { score = 100, reply = 100, wanted = "e2e4" })), "mistake")
	topic, better = comment(START, "a2a3", { score = 60, reply = 0, wanted = "e2e4" })
	check("coach sees an inaccuracy", topic .. " " .. better, "inaccuracy e4")
	check("coach praises a won knight", (comment(KNIGHT_HANGS, "d1d5")), "win_piece")
	check("taking back is a recapture", (comment(KNIGHT_HANGS, "d1d5", { lastCapture = "d5" })), "recapture")
	check("coach sees a promotion", (comment("8/P6k/8/8/8/8/8/K7 w - - 0 20", "a7a85")), "promoted")
	check("coach praises the best move", (comment(START, "a2a3", { score = 500, reply = -500, wanted = "a2a3" })), "best")
	local quiet = { score = 0, reply = 0, wanted = "d2d3" }
	check("coach sees castling", (comment("4k3/pppp1ppp/8/8/8/8/PPPP1PPP/4K2R w K - 0 6", "e1g1", quiet)), "castled")
	check("coach sees a check", (comment("4k3/8/8/8/8/8/3P4/R3K3 w - - 0 20", "a1a8", quiet)), "gave_check")
	check("coach sees a saved knight", (comment("4k3/8/8/2p5/3N4/8/3P4/4K3 w - - 0 20", "d4f3", quiet)), "saved")
	check("coach sees development", (comment(START, "g1f3", EVEN)), "developed")
	check("coach sees the center", (comment(START, "e2e4", EVEN)), "center")
	check("coach sees an early queen", (comment("rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2", "d1h5", EVEN)), "queen_early")
	check("coach sees the same knight again", (comment("rnbqkbnr/1ppppppp/p7/8/8/5N2/PPPPPPPP/RNBQKB1R w KQkq - 0 2", "f3d4", EVEN)), "again")
	check("coach approves a calm move", (comment(START, "a2a3", EVEN)), "steady")

	check("coach warns about a check", advice("4k3/8/8/8/8/8/4r3/4K3 w - - 0 20"), "in_check")
	check("coach hints at a mate", advice(BACK_RANK), "chance_mate")
	check("coach warns about a mate", advice("4r1k1/5ppp/8/8/8/8/R4PPP/6K1 w - - 0 20"), "mate_threat")
	check("coach hints at a free knight", advice(KNIGHT_HANGS), "chance_win")
	check("coach warns about an attacked knight", advice("4k3/8/8/2p5/3N4/8/8/4K3 w - - 0 20"), "threat")
	check("coach suggests castling", advice("4k2r/pppp1ppp/8/8/8/8/PPPP1PPP/4K2R w Kk - 0 5"), "castle_tip")
	check("coach suggests development", advice("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w - - 0 5"), "develop_tip")
	check("coach wakes the king up", advice("4k3/pppppppp/8/8/8/8/PPPPPPPP/4K3 w - - 0 20"), "king_tip")
	check("coach sees a passed pawn", advice("4k3/8/8/8/3P4/3K4/8/8 w - - 0 20"), "pawn_tip")
	check("coach knows who is ahead", advice("4k3/8/8/8/8/3QK3/8/8 w - - 0 20"), "ahead")
	check("coach knows who is behind", advice("4k3/3q4/8/8/8/4K3/8/8 w - - 0 20"), "behind")
	local memory = patient()
	check("coach teaches a habit", advice(START, memory), "habit")
	check("coach does not chatter", advice(START, memory), nil)

	for _, case in ipairs({ { "w", "win" }, { "b", "loss" }, { nil, "draw" } }) do
		local ending = LiveCoach.onEnd(case[1], "w")
		covered[ending] = true
	end
	check("white wins", LiveCoach.onEnd("w", "w") .. LiveCoach.onEnd("b", "w") .. LiveCoach.onEnd(nil, "w"), "winlossdraw")

	covered.silence = nil
	for topic in covered do
		check(topic .. " has a face", Phrases.FACES[topic] ~= nil, true)
	end
	local seen, spoken = {}, {}
	for _, language in ipairs(Phrases.LANGUAGES) do
		check(language .. " has its labels", Phrases.LABELS[language] ~= nil and Phrases.BETTER[language] ~= nil, true)
		for topic, lines in Phrases.LINES[language] do
			local name = language .. " " .. topic
			check(name .. " is a tested situation", covered[topic], true)
			check(name .. " has eight variants", #lines, 8)
			check(name .. " is voiced", #CoachVoice[language][topic], 8)
			for variant, line in ipairs(lines) do
				check(name .. " " .. variant .. " is new", seen[line], nil)
				seen[line] = true
				local region = CoachVoice[language][topic][variant]
				local file = language .. region[1]
				spoken[file] = spoken[file] or {}
				table.insert(spoken[file], region)
			end
		end
		for topic in covered do
			check(language .. " can say " .. topic, Phrases.LINES[language][topic] ~= nil, true)
		end
	end
	for file, regions in spoken do
		table.sort(regions, function(a, b) return a[2] < b[2] end)
		local apart = regions[1][2] >= 0
		for index = 2, #regions do
			apart = apart and regions[index][2] - regions[index - 1][3] > 0.2 and regions[index][3] - regions[index][2] > 0.5
		end
		check(file .. " lines stand apart", apart, true)
		check(file .. " fits the Roblox limit", regions[#regions][3] < 420, true)
	end

	local pick, last, repeated = Phrases.picker(), nil, false
	for _ = 1, 20 do
		local used, count = {}, 0
		for _ = 1, 8 do
			local variant = pick("best")
			repeated = repeated or variant == last
			last = variant
			if not used[variant] then
				used[variant] = true
				count += 1
			end
		end
		check("every variant sounds before a repeat", count, 8)
	end
	check("never the same line twice in a row", repeated, false)
	check("languages by locale", table.concat({
		Phrases.languageOf("uk-ua"), Phrases.languageOf("es-es"), Phrases.languageOf("en-us"), Phrases.languageOf("ja-jp"), Phrases.languageOf(nil),
	}, " "), "uk es en en en")
	check("languages go in a circle", Phrases.nextLanguage(Phrases.nextLanguage(Phrases.nextLanguage("en"))), "en")
end

print("passed " .. passed .. ", failed " .. failed)
