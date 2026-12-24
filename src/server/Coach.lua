-- Тренер: перечитує зіграну партію й оцінює кожен хід тим самим пошуком, що й бот.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Chess = require(ReplicatedStorage.Shared.Chess)
local Review = require(ReplicatedStorage.Shared.Review)
local ChessAI = require(script.Parent.ChessAI)

local Coach = {}

-- На стільки сотих пішака найкращий хід має поліпшити позицію, щоб його варто було відзначити.
Coach.GAIN = 150

-- Оцінка позиції для того, чий хід, і його найкращий хід. Без оцінки — розбір скасовано.
function Coach.judge(state, options)
	if #Chess.legalMoves(state) == 0 then
		return if Chess.inCheck(state) then -Review.MATE else 0
	end
	local move, info = ChessAI.choose(Chess.clone(state), "review", options)
	if not info then
		return nil
	end
	return info.score, move
end

-- plies: півходи партії, як їх записує Match (див. shared/Review).
-- options: letters — позначення фігур, pause() — між порціями обчислень, cancelled() — чи розбір уже не потрібен,
-- progress(done, total) — після кожного півходу.
-- Повертає рядки для атрибутів дошки { marks, evals, better } або nil, якщо розбір скасовано.
function Coach.analyse(plies, options)
	local state = Chess.new()
	local marks, evals, better = {}, {}, {}
	local score, best = Coach.judge(state, options)
	local lastCapture -- куди щойно били: відповідь на тій самій клітинці — звичайний розмін, а не знахідка
	for index, ply in ipairs(plies) do
		if not score then
			return nil
		end
		local before, wanted = score, best
		local move = Review.moveOf(ply)
		local calm = ChessAI.evaluate(state)
		local wantedSan = if wanted then Chess.san(state, wanted, options.letters) else "-"
		local target = if move then select(2, Chess.decode(move)) else 0
		local takes = move ~= nil and state.board[target] ~= 0
		evals[index] = math.round(before * state.turn)

		Review.apply(state, ply)
		score, best = Coach.judge(state, options)
		if not score then
			return nil
		end

		local mark = "-"
		if not move then
			mark = "t"
		elseif move ~= wanted then
			mark = Review.grade(before, -score)
		elseif score == -Review.MATE or (before - calm >= Coach.GAIN and target ~= lastCapture) then
			mark = "b"
		end
		marks[index] = mark
		better[index] = if mark == "i" or mark == "m" or mark == "x" then wantedSan else "-"
		lastCapture = if takes then target else nil
		if options.progress then
			options.progress(index, #plies)
		end
	end
	if not score then
		return nil
	end
	evals[#plies + 1] = math.round(score * state.turn)
	return {
		marks = table.concat(marks),
		evals = table.concat(evals, ","),
		better = table.concat(better, " "),
	}
end

return Coach
