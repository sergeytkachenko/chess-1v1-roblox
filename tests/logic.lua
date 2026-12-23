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

print("passed " .. passed .. ", failed " .. failed)
