local seed, games = ...
seed, games = tonumber(seed) or 1, tonumber(games) or 20

local passed, failed = 0, 0
local function check(name, got, expected)
	if got == expected then
		passed += 1
	else
		failed += 1
		if failed <= 20 then
			print("FAIL " .. name .. ": got " .. tostring(got) .. ", expected " .. tostring(expected))
		end
	end
end

local LETTERS = { "", "N", "B", "R", "Q", "K" }
local LEVELS = { "easy", "easy", "medium" }
local MAX_PLIES = 400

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
	{ Chess.START_FEN, 5, 4865609 },
	{ "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1", 4, 4085603 },
	{ "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1", 5, 674624 },
	{ "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1", 4, 422333 },
	{ "rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8", 4, 2103487 },
	{ "r4rk1/1pp1qppp/p1np1n2/2b1p1B1/2B1P1b1/P1NP1N2/1PP1QPPP/R4RK1 w - - 0 10", 4, 3894594 },
}
local case = PERFT[seed % #PERFT + 1]
check("perft " .. case[1], perft(Chess.fromFen(case[1]), case[2]), case[3])

local function kings(s)
	local count = 0
	for sq = 1, 64 do
		if math.abs(s.board[sq]) == Chess.KING then
			count += 1
		end
	end
	return count
end

local function checkPosition(s, name)
	local fen = Chess.toFen(s)
	check(name .. " fen round trip", Chess.toFen(Chess.fromFen(fen)), fen)
	check(name .. " kings", kings(s), 2)
	check(name .. " the side that moved is not in check", Chess.leftKingInCheck(s), false)
	local names = {}
	for _, move in ipairs(Chess.legalMoves(s)) do
		local san = Chess.san(s, move, LETTERS)
		check(name .. " one move per name " .. san, names[san], nil)
		names[san] = true
		Chess.make(s, move)
		Chess.unmake(s)
		check(name .. " undo " .. san, Chess.toFen(s), fen)
	end
end

local function defectSquare(s)
	for _, sq in ipairs(Chess.traitorSquares(s, -s.turn)) do
		if Chess.canDefect(s, sq, 5) then
			return sq
		end
	end
	return nil
end

local results = {}
for index = 1, games do
	local gameSeed = seed * 100000 + index
	math.randomseed(gameSeed)
	local s = Chess.new()
	local counts = { [Chess.key(s)] = 1 }
	local levels = { [Chess.WHITE] = LEVELS[math.random(#LEVELS)], [Chess.BLACK] = LEVELS[math.random(#LEVELS)] }
	local betrayed, result, plies = {}, Chess.status(s, counts), 0
	while result == "playing" and plies < MAX_PLIES do
		local name = "game " .. gameSeed .. " ply " .. plies .. " " .. Chess.toFen(s)
		checkPosition(s, name)
		local sq = if not betrayed[s.turn] and math.random() < 0.1 then defectSquare(s) else nil
		if sq then
			betrayed[s.turn] = true
			Chess.defect(s, sq)
		else
			local fen = Chess.toFen(s)
			local move = ChessAI.choose(s, levels[s.turn], { counts = counts })
			check(name .. " bot leaves the position intact", Chess.toFen(s), fen)
			check(name .. " bot move is legal", table.find(Chess.legalMoves(s), move) ~= nil, true)
			Chess.make(s, move)
		end
		plies += 1
		local key = Chess.key(s)
		counts[key] = (counts[key] or 0) + 1
		result = Chess.status(s, counts)
	end
	results[result] = (results[result] or 0) + 1
end

for result, count in pairs(results) do
	print(result .. " " .. count)
end
print("passed " .. passed .. ", failed " .. failed)
