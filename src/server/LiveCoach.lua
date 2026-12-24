local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Chess = require(ReplicatedStorage.Shared.Chess)
local Review = require(ReplicatedStorage.Shared.Review)
local ChessAI = require(script.Parent.ChessAI)
local Coach = require(script.Parent.Coach)

local LiveCoach = {}

local VALUES = { 100, 320, 330, 500, 900, 100000 }
local PIECE_GAIN = 200
local MATE_SOON = Review.MATE - 1000
local LEAD = 500
local LIGHT_ARMY = 1300

local OPENING_ENDS = 10
local QUEEN_WAITS = 5
local CASTLE_FROM, DEVELOP_FROM, DEVELOP_UNTIL = 4, 4, 12

local HOME = {
	[Chess.WHITE] = { [2] = Chess.KNIGHT, [7] = Chess.KNIGHT, [3] = Chess.BISHOP, [6] = Chess.BISHOP, [4] = Chess.QUEEN },
	[Chess.BLACK] = { [58] = Chess.KNIGHT, [63] = Chess.KNIGHT, [59] = Chess.BISHOP, [62] = Chess.BISHOP, [60] = Chess.QUEEN },
}
local CENTER = {
	[Chess.WHITE] = { [28] = true, [29] = true },
	[Chess.BLACK] = { [36] = true, [37] = true },
}

local LIMITS = {
	inaccuracy = { gap = 4, times = 6 },
	steady = { gap = 6, times = 8 },
	developed = { gap = 2, times = 3 },
	center = { gap = 2, times = 2 },
	again = { gap = 2, times = 2 },
	queen_early = { gap = 2, times = 1 },
	castle_tip = { gap = 4, times = 2 },
	develop_tip = { gap = 4, times = 2 },
	king_tip = { gap = 4, times = 2 },
	pawn_tip = { gap = 4, times = 3 },
	ahead = { gap = 6, times = 2 },
	behind = { gap = 6, times = 2 },
	habit = { gap = 6, times = 6 },
}

function LiveCoach.new()
	return { spokeAt = 0, times = {} }
end

local function plyOf(state)
	return state.full * 2 + (if state.turn == Chess.BLACK then 1 else 0)
end

local function allowed(memory, topic, ply)
	local limit = LIMITS[topic]
	return not limit or (ply - memory.spokeAt >= limit.gap and (memory.times[topic] or 0) < limit.times)
end

local function say(memory, ply, topic, better)
	if not topic or not allowed(memory, topic, ply) then
		return nil
	end
	memory.spokeAt = ply
	memory.times[topic] = (memory.times[topic] or 0) + 1
	return topic, better
end

local function gain(state, sq)
	local target = state.board[sq]
	if target == 0 then
		return 0
	end
	local cheapest, price = nil, math.huge
	for _, move in ipairs(Chess.generate(state, true)) do
		local from, to = Chess.decode(move)
		local value = VALUES[math.abs(state.board[from])]
		if to == sq and value < price then
			Chess.make(state, move)
			if not Chess.leftKingInCheck(state) then
				cheapest, price = move, value
			end
			Chess.unmake(state)
		end
	end
	if not cheapest then
		return 0
	end
	Chess.make(state, cheapest)
	local answer = gain(state, sq)
	Chess.unmake(state)
	return math.max(0, VALUES[math.abs(target)] - answer)
end

local function losesPiece(state)
	for sq = 1, 64 do
		local piece = -state.board[sq] * state.turn
		if piece >= Chess.KNIGHT and piece <= Chess.QUEEN and gain(state, sq) >= PIECE_GAIN then
			return true
		end
	end
	return false
end

local function passTurn(state)
	local fields = string.split(Chess.toFen(state), " ")
	fields[2] = if fields[2] == "w" then "b" else "w"
	fields[4] = "-"
	return Chess.fromFen(table.concat(fields, " "))
end

local function canMate(state)
	for _, move in ipairs(Chess.legalMoves(state)) do
		Chess.make(state, move)
		local mate = Chess.inCheck(state) and #Chess.legalMoves(state) == 0
		Chess.unmake(state)
		if mate then
			return true
		end
	end
	return false
end

local function minorsAtHome(state, color)
	local count = 0
	for sq, kind in pairs(HOME[color]) do
		if kind ~= Chess.QUEEN and state.board[sq] == kind * color then
			count += 1
		end
	end
	return count
end

local function armyOf(state, color)
	local total, pieces, queens = 0, 0, 0
	for sq = 1, 64 do
		local piece = state.board[sq] * color
		if piece > 0 and piece < Chess.KING then
			total += VALUES[piece]
			pieces += if piece == Chess.PAWN then 0 else VALUES[piece]
			queens += if piece == Chess.QUEEN then 1 else 0
		end
	end
	return total, pieces, queens
end

local function hasPassedPawn(state, color)
	for sq = 1, 64 do
		if state.board[sq] == Chess.PAWN * color then
			local free = true
			for other = 1, 64 do
				if state.board[other] == -Chess.PAWN * color
					and math.abs(Chess.fileOf(other) - Chess.fileOf(sq)) <= 1
					and (Chess.rankOf(other) - Chess.rankOf(sq)) * color > 0
				then
					free = false
					break
				end
			end
			if free then
				return true
			end
		end
	end
	return false
end

local function isCastling(state, move)
	local from, to = Chess.decode(move)
	return math.abs(state.board[from]) == Chess.KING and math.abs(to - from) == 2
end

local function canCastle(state)
	for _, move in ipairs(Chess.legalMoves(state)) do
		if isCastling(state, move) then
			return true
		end
	end
	return false
end

local function openingTopic(before, move, wanted)
	local color = before.turn
	local from, to = Chess.decode(move)
	local kind = math.abs(before.board[from])
	local fromHome = HOME[color][from] == kind
	local quiet = before.board[to] == 0
	if before.full > OPENING_ENDS then
		return nil
	elseif kind == Chess.PAWN then
		return if CENTER[color][to] and quiet then "center" else nil
	elseif kind == Chess.QUEEN then
		local early = fromHome and quiet and move ~= wanted and before.full <= QUEEN_WAITS
		return if early and minorsAtHome(before, color) >= 3 then "queen_early" else nil
	elseif kind == Chess.KNIGHT or kind == Chess.BISHOP then
		if fromHome then
			return "developed"
		end
		return if quiet and move ~= wanted and minorsAtHome(before, color) >= 2 then "again" else nil
	end
	return nil
end

local function moveTopic(turn)
	local before, after, move = turn.before, turn.after, turn.move
	local _, to, promotion = Chess.decode(move)
	local mark = if move == turn.wanted then "-" else Review.grade(turn.score, -turn.reply)

	if canMate(before) then
		return "missed_mate", true
	elseif turn.score > -MATE_SOON and canMate(after) then
		return "mate_danger", true
	elseif (mark == "x" or mark == "m") and losesPiece(after) then
		return "hang", true
	elseif mark == "x" then
		return "blunder", true
	elseif mark == "m" then
		return "mistake", true
	elseif mark == "i" then
		return "inaccuracy", true
	end

	local taken = before.board[to]
	if taken ~= 0 and to == turn.lastCapture then
		return "recapture"
	elseif taken ~= 0 and VALUES[math.abs(taken)] - gain(after, to) >= PIECE_GAIN then
		return "win_piece"
	elseif promotion ~= 0 then
		return "promoted"
	elseif move == turn.wanted and turn.score - ChessAI.evaluate(before) >= Coach.GAIN then
		return "best"
	elseif isCastling(before, move) then
		return "castled"
	elseif Chess.inCheck(after) then
		return "gave_check"
	elseif not Chess.inCheck(before) and losesPiece(passTurn(before)) and not losesPiece(after) then
		return "saved"
	end
	return openingTopic(before, move, turn.wanted) or "steady"
end

function LiveCoach.onMove(memory, turn)
	local topic, corrects = moveTopic(turn)
	local better = if corrects and turn.wanted then Chess.san(turn.before, turn.wanted, turn.letters) else nil
	return say(memory, plyOf(turn.before), topic, better)
end

local function urgentTopic(state, best)
	if Chess.inCheck(state) then
		return "in_check"
	elseif canMate(state) then
		return "chance_mate"
	end
	local passed = passTurn(state)
	if canMate(passed) then
		return "mate_threat"
	end
	local _, target = Chess.decode(best)
	if gain(state, target) >= PIECE_GAIN then
		return "chance_win"
	elseif losesPiece(passed) then
		return "threat"
	end
	return nil
end

local function tips(state)
	local color = state.turn
	local mine, myPieces, myQueens = armyOf(state, color)
	local theirs, theirPieces, theirQueens = armyOf(state, -color)
	local endgame = myQueens + theirQueens == 0 and math.max(myPieces, theirPieces) <= LIGHT_ARMY
	local kingRank = Chess.rankOf(Chess.kingSquare(state, color))
	local kingAtHome = if color == Chess.WHITE then kingRank <= 2 else kingRank >= 7
	local list = {}
	local function add(topic, fits)
		if fits then
			list[#list + 1] = topic
		end
	end
	add("castle_tip", state.full >= CASTLE_FROM and canCastle(state))
	add(
		"develop_tip",
		state.full >= DEVELOP_FROM and state.full <= DEVELOP_UNTIL and minorsAtHome(state, color) >= 2
	)
	add("king_tip", endgame and kingAtHome)
	add("pawn_tip", hasPassedPawn(state, color))
	add("ahead", mine - theirs >= LEAD)
	add("behind", theirs - mine >= LEAD)
	add("habit", true)
	return list
end

function LiveCoach.onTurn(memory, state, best)
	local ply = plyOf(state)
	local topic = urgentTopic(state, best)
	if topic then
		return say(memory, ply, topic)
	end
	for _, tip in ipairs(tips(state)) do
		if allowed(memory, tip, ply) then
			return say(memory, ply, tip)
		end
	end
	return nil
end

function LiveCoach.onEnd(winner, side)
	if winner == nil then
		return "draw"
	end
	return if winner == side then "win" else "loss"
end

return LiveCoach
