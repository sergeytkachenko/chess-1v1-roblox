--!native
--!optimize 2
-- Бот: перебір ходів з альфа-бета відсіканням і оцінкою матеріалу та розташування фігур.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Chess = require(ReplicatedStorage.Shared.Chess)

local ChessAI = {}

local PAWN, QUEEN, KING = Chess.PAWN, Chess.QUEEN, Chess.KING

local INFINITY = 1000000
local MATE = 100000
local MAX_PLY = 40
local SLICE = 0.006 -- скільки секунд рахувати за один кадр, щоб сервер не гальмував

-- depth: глибина в півходах; noise: випадкова похибка оцінки; random: шанс випадкового ходу;
-- budget: секунди обчислень для поступового поглиблення.
-- review — рівень тренера: без випадковості, щоб розбір тієї самої партії завжди був однаковий.
local LEVELS = {
	easy = { depth = 0, noise = 60, random = 0.12 },
	medium = { depth = 2, noise = 25, random = 0 },
	hard = { budget = 1.2 },
	review = { depth = 2, noise = 0 },
}

ChessAI.MATE = MATE

---------------------------------------------------------------------------
-- Оцінка: вартість фігури плюс бонус за клітинку (таблиці з боку білих, перший рядок — 8-ма горизонталь)
---------------------------------------------------------------------------

local MATERIAL = { 100, 320, 330, 500, 900, 0 }

local PLACEMENT = {
	{
		0, 0, 0, 0, 0, 0, 0, 0,
		50, 50, 50, 50, 50, 50, 50, 50,
		10, 10, 20, 30, 30, 20, 10, 10,
		5, 5, 10, 25, 25, 10, 5, 5,
		0, 0, 0, 20, 20, 0, 0, 0,
		5, -5, -10, 0, 0, -10, -5, 5,
		5, 10, 10, -20, -20, 10, 10, 5,
		0, 0, 0, 0, 0, 0, 0, 0,
	},
	{
		-50, -40, -30, -30, -30, -30, -40, -50,
		-40, -20, 0, 0, 0, 0, -20, -40,
		-30, 0, 10, 15, 15, 10, 0, -30,
		-30, 5, 15, 20, 20, 15, 5, -30,
		-30, 0, 15, 20, 20, 15, 0, -30,
		-30, 5, 10, 15, 15, 10, 5, -30,
		-40, -20, 0, 5, 5, 0, -20, -40,
		-50, -40, -30, -30, -30, -30, -40, -50,
	},
	{
		-20, -10, -10, -10, -10, -10, -10, -20,
		-10, 0, 0, 0, 0, 0, 0, -10,
		-10, 0, 5, 10, 10, 5, 0, -10,
		-10, 5, 5, 10, 10, 5, 5, -10,
		-10, 0, 10, 10, 10, 10, 0, -10,
		-10, 10, 10, 10, 10, 10, 10, -10,
		-10, 5, 0, 0, 0, 0, 5, -10,
		-20, -10, -10, -10, -10, -10, -10, -20,
	},
	{
		0, 0, 0, 0, 0, 0, 0, 0,
		5, 10, 10, 10, 10, 10, 10, 5,
		-5, 0, 0, 0, 0, 0, 0, -5,
		-5, 0, 0, 0, 0, 0, 0, -5,
		-5, 0, 0, 0, 0, 0, 0, -5,
		-5, 0, 0, 0, 0, 0, 0, -5,
		-5, 0, 0, 0, 0, 0, 0, -5,
		0, 0, 0, 5, 5, 0, 0, 0,
	},
	{
		-20, -10, -10, -5, -5, -10, -10, -20,
		-10, 0, 0, 0, 0, 0, 0, -10,
		-10, 0, 5, 5, 5, 5, 0, -10,
		-5, 0, 5, 5, 5, 5, 0, -5,
		0, 0, 5, 5, 5, 5, 0, -5,
		-10, 5, 5, 5, 5, 5, 0, -10,
		-10, 0, 5, 0, 0, 0, 0, -10,
		-20, -10, -10, -5, -5, -10, -10, -20,
	},
	{
		-30, -40, -40, -50, -50, -40, -40, -30,
		-30, -40, -40, -50, -50, -40, -40, -30,
		-30, -40, -40, -50, -50, -40, -40, -30,
		-30, -40, -40, -50, -50, -40, -40, -30,
		-20, -30, -30, -40, -40, -30, -30, -20,
		-10, -20, -20, -20, -20, -20, -20, -10,
		20, 20, 0, 0, 0, 0, 20, 20,
		20, 30, 10, 0, 0, 10, 30, 20,
	},
}

-- В ендшпілі король має йти в центр.
local KING_ENDGAME = {
	-50, -40, -30, -20, -20, -30, -40, -50,
	-30, -20, -10, 0, 0, -10, -20, -30,
	-30, -10, 20, 30, 30, 20, -10, -30,
	-30, -10, 30, 40, 40, 30, -10, -30,
	-30, -10, 30, 40, 40, 30, -10, -30,
	-30, -10, 20, 30, 30, 20, -10, -30,
	-30, -30, 0, 0, 0, 0, -30, -30,
	-50, -30, -30, -30, -30, -30, -30, -50,
}

-- Таблиця VALUE[фігура + 7][клітинка]: вартість з погляду власника фігури.
local function buildValues(kingTable)
	local values = {}
	for kind = 1, 6 do
		local placement = if kind == KING then kingTable else PLACEMENT[kind]
		local white, black = {}, {}
		for sq = 1, 64 do
			local file, rank = Chess.fileOf(sq), Chess.rankOf(sq)
			white[sq] = MATERIAL[kind] + placement[(8 - rank) * 8 + file]
			black[sq] = MATERIAL[kind] + placement[(rank - 1) * 8 + file]
		end
		values[7 + kind], values[7 - kind] = white, black
	end
	values[7] = table.create(64, 0)
	return values
end

local MIDDLEGAME_VALUES = buildValues(PLACEMENT[KING])
local ENDGAME_VALUES = buildValues(KING_ENDGAME)

local function pickValues(s)
	local pieces = 0
	for sq = 1, 64 do
		local kind = math.abs(s.board[sq])
		if kind > PAWN and kind < KING then
			pieces += MATERIAL[kind]
		end
	end
	return if pieces <= 2600 then ENDGAME_VALUES else MIDDLEGAME_VALUES
end

local function evaluate(s, values)
	local score = 0
	for sq = 1, 64 do
		local piece = s.board[sq]
		if piece ~= 0 then
			local value = values[piece + 7][sq]
			score += if piece * s.turn > 0 then value else -value
		end
	end
	return score
end

-- Оцінка позиції в сотих пішака для сторони, чий зараз хід.
function ChessAI.evaluate(s)
	return evaluate(s, pickValues(s))
end

---------------------------------------------------------------------------
-- Пошук
---------------------------------------------------------------------------

-- options.counts: скільки разів траплялися позиції (щоб не повторювати їх з виграшем);
-- options.pause: викликається між порціями обчислень; options.cancelled: чи партію вже перервано.
-- Повертає хід і статистику або nil, якщо пошук скасовано.
function ChessAI.choose(s, levelName, options)
	local level = LEVELS[levelName] or LEVELS.medium
	local counts = options.counts or {}
	local values = pickValues(s)
	local board = s.board

	local legal = Chess.legalMoves(s)
	if #legal == 0 then
		return nil
	end
	if level.random and math.random() < level.random then
		return legal[math.random(#legal)]
	end

	-- Коли в суперника лишився сам король, заохочуємо гнати його в кут.
	local winner = 0
	if Chess.isBareKing(s, -s.turn) then
		winner = s.turn
	elseif Chess.isBareKing(s, s.turn) then
		winner = -s.turn
	end

	local budget = level.budget and math.min(level.budget, options.budget or level.budget)
	local nodes, spent = 0, 0
	local sliceStart = os.clock()
	local stopped = false
	local killers = {}
	local history = {}

	local function checkTime()
		local elapsed = os.clock() - sliceStart
		if elapsed > SLICE then
			spent += elapsed
			if options.pause then
				options.pause()
			end
			sliceStart = os.clock()
			elapsed = 0
			if options.cancelled and options.cancelled() then
				stopped = true
			end
		end
		if budget and spent + elapsed > budget then
			stopped = true
		end
	end

	-- Як зміниться оцінка для того, хто ходить.
	local function gain(move)
		local from, to, promotion = move % 64 + 1, (move // 64) % 64 + 1, move // 4096
		local turn = s.turn
		local piece = board[from]
		local row = values[piece + 7]
		local result = row[to] - row[from] + values[board[to] + 7][to]
		if promotion ~= 0 then
			result += values[promotion * turn + 7][to] - row[to]
		elseif piece == PAWN * turn and to == s.ep then
			result += values[-PAWN * turn + 7][to - 8 * turn]
		elseif piece == KING * turn and (to - from == 2 or from - to == 2) then
			local rook = values[Chess.ROOK * turn + 7]
			result += if to > from then rook[from + 1] - rook[from + 3] else rook[from - 1] - rook[from - 4]
		end
		return result
	end

	local function sortMoves(moves, ply, first)
		local scores = {}
		local killer = killers[ply]
		for i = 1, #moves do
			local move = moves[i]
			local to = (move // 64) % 64 + 1
			local victim = math.abs(board[to])
			local score
			if move == first then
				score = 10000000
			elseif victim ~= 0 then
				score = 1000000 + MATERIAL[victim] * 10 - math.abs(board[move % 64 + 1])
			elseif move // 4096 == QUEEN then
				score = 900000
			elseif move == killer then
				score = 800000
			else
				score = history[move] or 0
			end
			scores[move] = score
		end
		table.sort(moves, function(a, b)
			return scores[a] > scores[b]
		end)
	end

	local function mopUp(score)
		local mine = Chess.kingSquare(s, winner)
		local theirs = Chess.kingSquare(s, -winner)
		local file, rank = Chess.fileOf(theirs), Chess.rankOf(theirs)
		local fromCenter = math.max(4 - file, file - 5) + math.max(4 - rank, rank - 5)
		local apart = math.abs(file - Chess.fileOf(mine)) + math.abs(rank - Chess.rankOf(mine))
		local bonus = 20 * fromCenter + 6 * (14 - apart)
		return score + (if s.turn == winner then bonus else -bonus)
	end

	-- Дограємо взяття, щоб не зупинитися посеред розміну.
	local function quiesce(alpha, beta, score, ply)
		nodes += 1
		if nodes % 128 == 0 then checkTime() end
		if stopped then return 0 end

		local best = if winner ~= 0 then mopUp(score) else score
		if best >= beta or ply >= MAX_PLY then return best end
		if best > alpha then alpha = best end

		local moves = Chess.generate(s, true)
		sortMoves(moves, ply, nil)
		for i = 1, #moves do
			local move = moves[i]
			local delta = gain(move)
			if score + delta + 150 > alpha then
				Chess.make(s, move)
				if Chess.leftKingInCheck(s) then
					Chess.unmake(s)
				else
					local value = -quiesce(-beta, -alpha, -(score + delta), ply + 1)
					Chess.unmake(s)
					if stopped then return 0 end
					if value > best then
						best = value
						if value > alpha then alpha = value end
						if alpha >= beta then break end
					end
				end
			end
		end
		return best
	end

	local function search(depth, alpha, beta, score, ply)
		nodes += 1
		if nodes % 128 == 0 then checkTime() end
		if stopped then return 0 end
		if s.half >= 100 then return 0 end

		local inCheck = Chess.inCheck(s)
		if inCheck and ply < 16 then
			depth += 1
		end
		if depth <= 0 then
			return quiesce(alpha, beta, score, ply)
		end

		local moves = Chess.generate(s, false)
		sortMoves(moves, ply, nil)
		local best, played = -INFINITY, 0
		for i = 1, #moves do
			local move = moves[i]
			local quiet = board[(move // 64) % 64 + 1] == 0 and move < 4096
			local delta = gain(move)
			Chess.make(s, move)
			if Chess.leftKingInCheck(s) then
				Chess.unmake(s)
			else
				played += 1
				local nextScore = -(score + delta)
				local value
				if played == 1 then
					value = -search(depth - 1, -beta, -alpha, nextScore, ply + 1)
				else
					-- Пізні тихі ходи спершу дивимось мілкіше, з нульовим вікном.
					local reduction = if quiet and played > 5 and depth >= 3 and not inCheck then 1 else 0
					value = -search(depth - 1 - reduction, -alpha - 1, -alpha, nextScore, ply + 1)
					if value > alpha and (reduction > 0 or value < beta) then
						value = -search(depth - 1, -beta, -alpha, nextScore, ply + 1)
					end
				end
				Chess.unmake(s)
				if stopped then return 0 end

				if value > best then
					best = value
					if value > alpha then alpha = value end
					if alpha >= beta then
						if quiet then
							killers[ply] = move
							history[move] = (history[move] or 0) + depth * depth
						end
						break
					end
				end
			end
		end

		if played == 0 then
			return if inCheck then ply - MATE else 0
		end
		return best
	end

	local rootScore = evaluate(s, values)

	local function searchRoot(move, depth, alpha, beta)
		local delta = gain(move)
		Chess.make(s, move)
		local value
		if (counts[Chess.key(s)] or 0) >= 1 then
			value = 0 -- повторення позиції веде до нічиєї
		elseif depth <= 0 then
			value = rootScore + delta
		else
			value = -search(depth - 1, -beta, -alpha, -(rootScore + delta), 1)
		end
		Chess.unmake(s)
		return value
	end

	-- На складному рівні перші ходи теж трохи випадкові, щоб партії не повторювались.
	local fixed = level
	if level.budget and s.full <= 2 then
		fixed = { depth = 2, noise = 20 }
	end

	if fixed.depth then
		local best, bestValue = nil, -INFINITY * 2
		for _, move in ipairs(legal) do
			local value = searchRoot(move, fixed.depth, -INFINITY, INFINITY)
			if options.cancelled and options.cancelled() then return nil end
			value += (math.random() * 2 - 1) * fixed.noise
			if value > bestValue then
				best, bestValue = move, value
			end
		end
		return best, { nodes = nodes, depth = fixed.depth, score = bestValue }
	end

	local best, bestValue, reached = legal[1], -INFINITY, 0
	for depth = 1, 20 do
		sortMoves(legal, 0, best)
		local alpha = -INFINITY
		local iterationBest = nil
		for i, move in ipairs(legal) do
			local value
			if i == 1 then
				value = searchRoot(move, depth, -INFINITY, INFINITY)
			else
				value = searchRoot(move, depth, alpha, alpha + 1)
				if value > alpha and not stopped then
					value = searchRoot(move, depth, alpha, INFINITY)
				end
			end
			if stopped then break end
			if value > alpha then
				alpha = value
				iterationBest = move
				best, bestValue = move, value
			end
		end
		if options.cancelled and options.cancelled() then
			return nil
		end
		if stopped then break end
		best = iterationBest or best
		reached = depth
		-- Мат знайдено або вибору немає: глибше рахувати нема чого.
		if math.abs(alpha) > MATE - 100 or #legal == 1 then break end
	end
	return best, { nodes = nodes, depth = reached, score = bestValue }
end

-- Чи вигідніша зрада фігури на sq за найкращий звичайний хід з оцінкою moveScore.
function ChessAI.prefersDefect(s, sq, levelName, moveScore, options)
	local after = Chess.clone(s)
	Chess.defect(after, sq)
	local _, reply = ChessAI.choose(after, levelName, options)
	return reply ~= nil and -reply.score > moveScore
end

return ChessAI
