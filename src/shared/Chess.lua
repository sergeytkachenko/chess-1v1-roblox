--!native
--!optimize 2
-- Правила шахів. Чиста логіка без Roblox API: один модуль для сервера, клієнта й бота.
--
-- Клітинки: 1..64, де 1 = a1, 8 = h1, 64 = h8.
-- Фігури: 1 пішак, 2 кінь, 3 слон, 4 тура, 5 ферзь, 6 король; білі > 0, чорні < 0.
-- Хід: одне число (звідки, куди, перетворення), щоб бот рахував швидко.

local Chess = {}

local PAWN, KNIGHT, BISHOP, ROOK, QUEEN, KING = 1, 2, 3, 4, 5, 6
local WHITE, BLACK = 1, -1

Chess.PAWN, Chess.KNIGHT, Chess.BISHOP = PAWN, KNIGHT, BISHOP
Chess.ROOK, Chess.QUEEN, Chess.KING = ROOK, QUEEN, KING
Chess.WHITE, Chess.BLACK = WHITE, BLACK
Chess.START_FEN = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

-- Права на рокіровку зберігаються бітами.
local CASTLE_WK, CASTLE_WQ, CASTLE_BK, CASTLE_BQ = 1, 2, 4, 8

local FEN_TO_PIECE = {
	P = 1, N = 2, B = 3, R = 4, Q = 5, K = 6,
	p = -1, n = -2, b = -3, r = -4, q = -5, k = -6,
}
local PIECE_TO_FEN = {}
for letter, piece in pairs(FEN_TO_PIECE) do
	PIECE_TO_FEN[piece] = letter
end

local band = bit32.band

function Chess.fileOf(sq)
	return (sq - 1) % 8 + 1
end

function Chess.rankOf(sq)
	return (sq - 1) // 8 + 1
end

local fileOf, rankOf = Chess.fileOf, Chess.rankOf

---------------------------------------------------------------------------
-- Заздалегідь пораховані напрямки руху для кожної клітинки
---------------------------------------------------------------------------

local KNIGHT_STEPS, KING_STEPS, RAYS = {}, {}, {}
local WHITE_HITS, BLACK_HITS = {}, {} -- клітинки, які б'є пішак
local CASTLE_MASK = {}

local function onBoard(file, rank)
	return file >= 1 and file <= 8 and rank >= 1 and rank <= 8
end

local function collect(sq, offsets)
	local list = {}
	local file, rank = fileOf(sq), rankOf(sq)
	for _, offset in ipairs(offsets) do
		local f, r = file + offset[1], rank + offset[2]
		if onBoard(f, r) then
			list[#list + 1] = (r - 1) * 8 + f
		end
	end
	return list
end

local KNIGHT_OFFSETS = { { 1, 2 }, { 2, 1 }, { 2, -1 }, { 1, -2 }, { -1, -2 }, { -2, -1 }, { -2, 1 }, { -1, 2 } }
-- Перші чотири напрямки прямі (тура), решта діагональні (слон).
local DIRECTIONS = { { 0, 1 }, { 1, 0 }, { 0, -1 }, { -1, 0 }, { 1, 1 }, { 1, -1 }, { -1, -1 }, { -1, 1 } }

for sq = 1, 64 do
	KNIGHT_STEPS[sq] = collect(sq, KNIGHT_OFFSETS)
	KING_STEPS[sq] = collect(sq, DIRECTIONS)
	WHITE_HITS[sq] = collect(sq, { { -1, 1 }, { 1, 1 } })
	BLACK_HITS[sq] = collect(sq, { { -1, -1 }, { 1, -1 } })
	CASTLE_MASK[sq] = 15

	local rays = {}
	for d, dir in ipairs(DIRECTIONS) do
		local ray = {}
		local f, r = fileOf(sq) + dir[1], rankOf(sq) + dir[2]
		while onBoard(f, r) do
			ray[#ray + 1] = (r - 1) * 8 + f
			f, r = f + dir[1], r + dir[2]
		end
		rays[d] = ray
	end
	RAYS[sq] = rays
end

CASTLE_MASK[5] = 15 - CASTLE_WK - CASTLE_WQ
CASTLE_MASK[8] = 15 - CASTLE_WK
CASTLE_MASK[1] = 15 - CASTLE_WQ
CASTLE_MASK[61] = 15 - CASTLE_BK - CASTLE_BQ
CASTLE_MASK[64] = 15 - CASTLE_BK
CASTLE_MASK[57] = 15 - CASTLE_BQ

---------------------------------------------------------------------------
-- Кодування ходів і клітинок
---------------------------------------------------------------------------

function Chess.encode(from, to, promotion)
	return (from - 1) + (to - 1) * 64 + (promotion or 0) * 4096
end

function Chess.decode(move)
	return move % 64 + 1, (move // 64) % 64 + 1, move // 4096
end

function Chess.squareName(sq)
	return string.char(96 + fileOf(sq)) .. rankOf(sq)
end

function Chess.parseSquare(name)
	return (string.byte(name, 2) - 49) * 8 + string.byte(name, 1) - 96
end

---------------------------------------------------------------------------
-- Позиція
---------------------------------------------------------------------------

function Chess.fromFen(fen)
	local fields = string.split(fen, " ")
	local board = table.create(64, 0)
	local state = {
		board = board,
		turn = if fields[2] == "b" then BLACK else WHITE,
		castling = 0,
		ep = 0, -- клітинка взяття на проході або 0
		half = tonumber(fields[5]) or 0,
		full = tonumber(fields[6]) or 1,
		whiteKing = 0,
		blackKing = 0,
		-- Історія для скасування ходів
		n = 0,
		hMove = {}, hPiece = {}, hCaptured = {}, hCastling = {}, hEp = {}, hHalf = {},
	}

	local file, rank = 1, 8
	for i = 1, #fields[1] do
		local char = string.sub(fields[1], i, i)
		if char == "/" then
			file, rank = 1, rank - 1
		elseif tonumber(char) then
			file += tonumber(char)
		else
			local sq = (rank - 1) * 8 + file
			local piece = FEN_TO_PIECE[char]
			board[sq] = piece
			if piece == KING then
				state.whiteKing = sq
			elseif piece == -KING then
				state.blackKing = sq
			end
			file += 1
		end
	end

	local rights = fields[3] or "-"
	if string.find(rights, "K", 1, true) then state.castling += CASTLE_WK end
	if string.find(rights, "Q", 1, true) then state.castling += CASTLE_WQ end
	if string.find(rights, "k", 1, true) then state.castling += CASTLE_BK end
	if string.find(rights, "q", 1, true) then state.castling += CASTLE_BQ end

	if fields[4] and fields[4] ~= "-" then
		state.ep = Chess.parseSquare(fields[4])
	end
	return state
end

function Chess.new()
	return Chess.fromFen(Chess.START_FEN)
end

-- Перші чотири поля FEN: саме вони визначають повторення позиції.
function Chess.key(s)
	local rows = {}
	for rank = 8, 1, -1 do
		local row, empty = "", 0
		for file = 1, 8 do
			local piece = s.board[(rank - 1) * 8 + file]
			if piece == 0 then
				empty += 1
			else
				if empty > 0 then
					row ..= empty
					empty = 0
				end
				row ..= PIECE_TO_FEN[piece]
			end
		end
		if empty > 0 then
			row ..= empty
		end
		rows[#rows + 1] = row
	end

	local rights = ""
	if band(s.castling, CASTLE_WK) ~= 0 then rights ..= "K" end
	if band(s.castling, CASTLE_WQ) ~= 0 then rights ..= "Q" end
	if band(s.castling, CASTLE_BK) ~= 0 then rights ..= "k" end
	if band(s.castling, CASTLE_BQ) ~= 0 then rights ..= "q" end
	if rights == "" then rights = "-" end

	return table.concat(rows, "/")
		.. (if s.turn == WHITE then " w " else " b ")
		.. rights
		.. " "
		.. (if s.ep ~= 0 then Chess.squareName(s.ep) else "-")
end

function Chess.toFen(s)
	return Chess.key(s) .. " " .. s.half .. " " .. s.full
end

function Chess.clone(s)
	return Chess.fromFen(Chess.toFen(s))
end

---------------------------------------------------------------------------
-- Атаки
---------------------------------------------------------------------------

-- Чи б'є сторона `by` клітинку `sq`.
local function isAttacked(board, sq, by)
	local steps = KNIGHT_STEPS[sq]
	local target = KNIGHT * by
	for i = 1, #steps do
		if board[steps[i]] == target then return true end
	end

	-- Пішак б'є sq, якщо стоїть там, куди бив би ворожий пішак із sq.
	steps = if by == WHITE then BLACK_HITS[sq] else WHITE_HITS[sq]
	target = PAWN * by
	for i = 1, #steps do
		if board[steps[i]] == target then return true end
	end

	steps = KING_STEPS[sq]
	target = KING * by
	for i = 1, #steps do
		if board[steps[i]] == target then return true end
	end

	local rays = RAYS[sq]
	local queen = QUEEN * by
	for d = 1, 8 do
		local ray = rays[d]
		local slider = if d <= 4 then ROOK * by else BISHOP * by
		for i = 1, #ray do
			local piece = board[ray[i]]
			if piece ~= 0 then
				if piece == slider or piece == queen then return true end
				break
			end
		end
	end
	return false
end

function Chess.inCheck(s)
	return isAttacked(s.board, if s.turn == WHITE then s.whiteKing else s.blackKing, -s.turn)
end

-- Чи лишив гравець, який щойно походив, свого короля під боєм.
function Chess.leftKingInCheck(s)
	return isAttacked(s.board, if s.turn == WHITE then s.blackKing else s.whiteKing, s.turn)
end

function Chess.kingSquare(s, color)
	return if color == WHITE then s.whiteKing else s.blackKing
end

---------------------------------------------------------------------------
-- Генерація ходів
---------------------------------------------------------------------------

-- Ходи без перевірки, чи лишається король під шахом.
function Chess.generate(s, capturesOnly)
	local board, turn = s.board, s.turn
	local moves, count = {}, 0

	for from = 1, 64 do
		local piece = board[from] * turn
		if piece > 0 then
			local base = from - 1
			if piece == PAWN then
				local promotes = if turn == WHITE then from > 48 else from < 17
				local one = from + 8 * turn
				if board[one] == 0 then
					if promotes then
						local move = base + (one - 1) * 64
						count += 1
						moves[count] = move + QUEEN * 4096
						if not capturesOnly then
							moves[count + 1] = move + ROOK * 4096
							moves[count + 2] = move + BISHOP * 4096
							moves[count + 3] = move + KNIGHT * 4096
							count += 3
						end
					elseif not capturesOnly then
						count += 1
						moves[count] = base + (one - 1) * 64
						local home = if turn == WHITE then from < 17 else from > 48
						local two = one + 8 * turn
						if home and board[two] == 0 then
							count += 1
							moves[count] = base + (two - 1) * 64
						end
					end
				end
				local hits = if turn == WHITE then WHITE_HITS[from] else BLACK_HITS[from]
				for i = 1, #hits do
					local to = hits[i]
					if board[to] * turn < 0 or to == s.ep then
						local move = base + (to - 1) * 64
						if promotes then
							moves[count + 1] = move + QUEEN * 4096
							moves[count + 2] = move + ROOK * 4096
							moves[count + 3] = move + BISHOP * 4096
							moves[count + 4] = move + KNIGHT * 4096
							count += 4
						else
							count += 1
							moves[count] = move
						end
					end
				end
			elseif piece == KNIGHT or piece == KING then
				local steps = if piece == KNIGHT then KNIGHT_STEPS[from] else KING_STEPS[from]
				for i = 1, #steps do
					local to = steps[i]
					local target = board[to] * turn
					if target < 0 or (target == 0 and not capturesOnly) then
						count += 1
						moves[count] = base + (to - 1) * 64
					end
				end
			else
				local rays = RAYS[from]
				local first = if piece == BISHOP then 5 else 1
				local last = if piece == ROOK then 4 else 8
				for d = first, last do
					local ray = rays[d]
					for i = 1, #ray do
						local to = ray[i]
						local target = board[to] * turn
						if target == 0 then
							if not capturesOnly then
								count += 1
								moves[count] = base + (to - 1) * 64
							end
						else
							if target < 0 then
								count += 1
								moves[count] = base + (to - 1) * 64
							end
							break
						end
					end
				end
			end
		end
	end

	if not capturesOnly and s.castling ~= 0 then
		local home = if turn == WHITE then 5 else 61
		local short = if turn == WHITE then CASTLE_WK else CASTLE_BK
		local long = if turn == WHITE then CASTLE_WQ else CASTLE_BQ
		if
			band(s.castling, short) ~= 0
			and board[home + 1] == 0
			and board[home + 2] == 0
			and not isAttacked(board, home, -turn)
			and not isAttacked(board, home + 1, -turn)
		then
			count += 1
			moves[count] = (home - 1) + (home + 1) * 64
		end
		if
			band(s.castling, long) ~= 0
			and board[home - 1] == 0
			and board[home - 2] == 0
			and board[home - 3] == 0
			and not isAttacked(board, home, -turn)
			and not isAttacked(board, home - 1, -turn)
		then
			count += 1
			moves[count] = (home - 1) + (home - 3) * 64
		end
	end

	return moves
end

function Chess.make(s, move)
	local from, to, promotion = move % 64 + 1, (move // 64) % 64 + 1, move // 4096
	local board, turn = s.board, s.turn
	local piece, captured = board[from], board[to]

	local n = s.n + 1
	s.n = n
	s.hMove[n], s.hPiece[n], s.hCaptured[n] = move, piece, captured
	s.hCastling[n], s.hEp[n], s.hHalf[n] = s.castling, s.ep, s.half

	local previousEp = s.ep
	s.ep = 0
	s.half += 1
	board[from] = 0
	board[to] = piece

	if piece == PAWN * turn then
		s.half = 0
		if to == previousEp then
			board[to - 8 * turn] = 0
		elseif to - from == 16 * turn then
			-- Клітинку проходу записуємо, лише якщо поруч є ворожий пішак:
			-- інакше однакові позиції рахувалися б різними.
			local file = fileOf(to)
			local enemy = -PAWN * turn
			if (file > 1 and board[to - 1] == enemy) or (file < 8 and board[to + 1] == enemy) then
				s.ep = from + 8 * turn
			end
		end
		if promotion ~= 0 then
			board[to] = promotion * turn
		end
	elseif piece == KING * turn then
		if turn == WHITE then s.whiteKing = to else s.blackKing = to end
		if to - from == 2 then
			board[from + 1], board[from + 3] = board[from + 3], 0
		elseif from - to == 2 then
			board[from - 1], board[from - 4] = board[from - 4], 0
		end
	end

	if captured ~= 0 then
		s.half = 0
	end
	if s.castling ~= 0 then
		s.castling = band(s.castling, CASTLE_MASK[from], CASTLE_MASK[to])
	end
	if turn == BLACK then
		s.full += 1
	end
	s.turn = -turn
end

function Chess.unmake(s)
	local n = s.n
	local move, piece, captured = s.hMove[n], s.hPiece[n], s.hCaptured[n]
	s.castling, s.ep, s.half = s.hCastling[n], s.hEp[n], s.hHalf[n]
	s.n = n - 1

	local from, to = move % 64 + 1, (move // 64) % 64 + 1
	local board = s.board
	local turn = -s.turn
	s.turn = turn
	if turn == BLACK then
		s.full -= 1
	end

	board[from] = piece
	board[to] = captured

	if piece == PAWN * turn then
		if to == s.ep then
			board[to - 8 * turn] = -PAWN * turn
		end
	elseif piece == KING * turn then
		if turn == WHITE then s.whiteKing = from else s.blackKing = from end
		if to - from == 2 then
			board[from + 3], board[from + 1] = board[from + 1], 0
		elseif from - to == 2 then
			board[from - 4], board[from - 1] = board[from - 1], 0
		end
	end
end

function Chess.legalMoves(s)
	local legal = {}
	for _, move in ipairs(Chess.generate(s, false)) do
		Chess.make(s, move)
		if not Chess.leftKingInCheck(s) then
			legal[#legal + 1] = move
		end
		Chess.unmake(s)
	end
	return legal
end

-- Куди фігура з клітинки sq могла б піти на порожній дошці. Це для ходів наперед (premove):
-- поки ходить суперник, позиція ще зміниться, тому, як і chessground, дивимося лише на форму ходу.
function Chess.premoveTargets(s, sq)
	local piece = s.board[sq]
	local kind, color = math.abs(piece), if piece > 0 then WHITE else BLACK
	local list = {}
	if kind == PAWN then
		for _, to in ipairs(if color == WHITE then WHITE_HITS[sq] else BLACK_HITS[sq]) do
			list[#list + 1] = to
		end
		local ahead = sq + 8 * color
		if ahead >= 1 and ahead <= 64 then
			list[#list + 1] = ahead
			if rankOf(sq) == (if color == WHITE then 2 else 7) then
				list[#list + 1] = ahead + 8 * color
			end
		end
	elseif kind == KNIGHT or kind == KING then
		for _, to in ipairs(if kind == KNIGHT then KNIGHT_STEPS[sq] else KING_STEPS[sq]) do
			list[#list + 1] = to
		end
		if kind == KING and sq == (if color == WHITE then 5 else 61) then
			if band(s.castling, if color == WHITE then CASTLE_WK else CASTLE_BK) ~= 0 then
				list[#list + 1] = sq + 2
			end
			if band(s.castling, if color == WHITE then CASTLE_WQ else CASTLE_BQ) ~= 0 then
				list[#list + 1] = sq - 2
			end
		end
	elseif kind ~= 0 then
		-- Перші чотири промені прямі, решта діагональні.
		for d = if kind == BISHOP then 5 else 1, if kind == ROOK then 4 else 8 do
			for _, to in ipairs(RAYS[sq][d]) do
				list[#list + 1] = to
			end
		end
	end
	return list
end

---------------------------------------------------------------------------
-- Режим «Зрадник»: одна ворожа фігура може перейти на бік того, чий хід
---------------------------------------------------------------------------

-- Клітинки з фігурами кольору color, які можуть бути зрадниками: коні та слони.
function Chess.traitorSquares(s, color)
	local list = {}
	for sq = 1, 64 do
		local kind = s.board[sq] * color
		if kind == KNIGHT or kind == BISHOP then
			list[#list + 1] = sq
		end
	end
	return list
end

-- Чи може ворожа фігура на sq зрадити зараз; fromMove — з якого ходу це дозволено.
function Chess.canDefect(s, sq, fromMove)
	local board, turn = s.board, s.turn
	local piece = board[sq]
	local kind = -piece * turn
	if (kind ~= KNIGHT and kind ~= BISHOP) or s.full < fromMove or Chess.inCheck(s) then
		return false
	end
	-- Після зради ворожий король не може опинитися під шахом.
	board[sq] = -piece
	local givesCheck = isAttacked(board, Chess.kingSquare(s, -turn), turn)
	board[sq] = piece
	return not givesCheck
end

-- Зрада замість ходу. Скасувати її через unmake не можна, тому історія ходів очищується.
function Chess.defect(s, sq)
	s.board[sq] = -s.board[sq]
	s.ep = 0
	s.half = 0
	if s.turn == BLACK then
		s.full += 1
	end
	s.turn = -s.turn
	s.n = 0
end

---------------------------------------------------------------------------
-- Завершення партії
---------------------------------------------------------------------------

-- Чи має сторона самого лише короля.
function Chess.isBareKing(s, color)
	for sq = 1, 64 do
		local piece = s.board[sq] * color
		if piece > 0 and piece ~= KING then
			return false
		end
	end
	return true
end

-- Мат неможливий: королі самі, з одною легкою фігурою або зі слонами на полях одного кольору.
function Chess.insufficientMaterial(s)
	local knights, bishops, shades = 0, 0, {}
	for sq = 1, 64 do
		local kind = math.abs(s.board[sq])
		if kind == PAWN or kind == ROOK or kind == QUEEN then
			return false
		elseif kind == KNIGHT then
			knights += 1
		elseif kind == BISHOP then
			bishops += 1
			shades[(fileOf(sq) + rankOf(sq)) % 2] = true
		end
	end
	if knights == 0 then
		return not (shades[0] and shades[1])
	end
	return knights == 1 and bishops == 0
end

-- `counts` (необов'язково): скільки разів траплялася кожна позиція, ключ — Chess.key.
function Chess.status(s, counts)
	if #Chess.legalMoves(s) == 0 then
		return if Chess.inCheck(s) then "checkmate" else "stalemate"
	elseif Chess.insufficientMaterial(s) then
		return "insufficient"
	elseif counts and (counts[Chess.key(s)] or 0) >= 3 then
		return "repetition"
	elseif s.half >= 100 then
		return "fifty"
	end
	return "playing"
end

---------------------------------------------------------------------------
-- Запис ходу
---------------------------------------------------------------------------

-- `letters[kind]` — позначення фігур; викликати до того, як хід зроблено.
function Chess.san(s, move, letters)
	local from, to, promotion = Chess.decode(move)
	local kind = math.abs(s.board[from])
	local text

	if kind == KING and math.abs(to - from) == 2 then
		text = if to > from then "O-O" else "O-O-O"
	else
		local captures = s.board[to] ~= 0 or (kind == PAWN and to == s.ep)
		if kind == PAWN then
			text = if captures then string.char(96 + fileOf(from)) else ""
		else
			text = letters[kind]
			-- Уточнення, якщо на клітинку може піти ще одна така сама фігура.
			local ambiguous, sameFile, sameRank = false, false, false
			for _, other in ipairs(Chess.legalMoves(s)) do
				local otherFrom, otherTo = Chess.decode(other)
				if otherTo == to and otherFrom ~= from and s.board[otherFrom] == s.board[from] then
					ambiguous = true
					sameFile = sameFile or fileOf(otherFrom) == fileOf(from)
					sameRank = sameRank or rankOf(otherFrom) == rankOf(from)
				end
			end
			if ambiguous then
				if not sameFile then
					text ..= string.char(96 + fileOf(from))
				elseif not sameRank then
					text ..= rankOf(from)
				else
					text ..= Chess.squareName(from)
				end
			end
		end
		text ..= (if captures then "x" else "") .. Chess.squareName(to)
		if promotion ~= 0 then
			text ..= "=" .. letters[promotion]
		end
	end

	Chess.make(s, move)
	if Chess.inCheck(s) then
		text ..= if #Chess.legalMoves(s) == 0 then "#" else "+"
	end
	Chess.unmake(s)
	return text
end

return Chess
