-- Розбір партії після гри: запис півходів, позначки, підсумок і репліки тренера.
-- Чиста логіка без Roblox API. Оцінки рахує сервер (server/Coach), клієнт лише показує.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Chess = require(ReplicatedStorage.Shared.Chess)

local Review = {}

-- Оцінка мату в сотих пішака: така сама, як у бота (ChessAI.MATE).
Review.MATE = 100000

-- Скільки сотих пішака треба втратити ходом, щоб він дістав позначку.
local INACCURACY, MISTAKE, BLUNDER = 50, 150, 300
-- Понад десять пішаків перевага вже вирішальна: далі втрати не рахуємо.
local DECIDED = 1000
-- Скільки важливих митей показує кнопка «Next big moment».
local MOMENTS = 6

-- Позначки ходів. Код — одна літера в атрибуті ReviewMarks, "-" — хід без позначки.
Review.MARKS = {
	b = { name = "Best moves", sign = "!" },
	i = { name = "Inaccuracies", sign = "?!" },
	m = { name = "Mistakes", sign = "?" },
	x = { name = "Blunders", sign = "??" },
	t = { name = "Betrayal", sign = "" },
}
Review.SUMMARY = { "b", "i", "m", "x" } -- рядки підсумку згори донизу

-- Репліки тренера. Кожна — готове речення без підстановок, щоб її можна було озвучити наперед:
-- номери аудіо стоять у Config.VOICE під тими самими назвами.
-- Тренер каже «White» і «Black», а не «ти», бо розбір можуть дивитися обидва гравці; клітинок уголос не називає.
Review.LINES = {
	wait = "Give me a moment. I'm looking at your game…",
	intro_w = "Good game! White won this one. Let's look at it together.",
	intro_b = "Good game! Black won this one. Let's look at it together.",
	intro_draw = "Good game! Nobody won this time. Let's look at it together.",
	start = "The starting position. Step forward to begin.",
	x_w = "Blunder. White gives away too much here.",
	x_b = "Blunder. Black gives away too much here.",
	m_w = "Mistake. White had a stronger move.",
	m_b = "Mistake. Black had a stronger move.",
	i_w = "Not quite. White had a better move here.",
	i_b = "Not quite. Black had a better move here.",
	b_w = "Best move! White finds the strongest idea.",
	b_b = "Best move! Black finds the strongest idea.",
	t_w = "The betrayal! One of Black's pieces switches sides.",
	t_b = "The betrayal! One of White's pieces switches sides.",
	mate_w = "Checkmate! White wins the game.",
	mate_b = "Checkmate! Black wins the game.",
	check = "Check! The king has to react.",
	capture = "A capture. One piece leaves the board.",
	quiet = "A calm move. Nothing is lost here.",
}

---------------------------------------------------------------------------
-- Запис партії: "m<хід>" — звичайний хід, "d<клітинка>" — зрада
---------------------------------------------------------------------------

-- Звичайний хід цього півходу або nil, якщо це зрада.
function Review.moveOf(ply)
	return if string.sub(ply, 1, 1) == "m" then tonumber(string.sub(ply, 2)) else nil
end

-- Робить півхід на позиції. Повертає, звідки й куди пішла фігура; для зради це та сама клітинка.
function Review.apply(state, ply)
	local number = tonumber(string.sub(ply, 2))
	if string.sub(ply, 1, 1) == "d" then
		Chess.defect(state, number)
		return number, number
	end
	local from, to = Chess.decode(number)
	Chess.make(state, number)
	return from, to
end

-- Позиції партії: [0] — початкова, [n] — після n-го півходу.
-- Кожна: { fen, from, to, joined = { [колір] = тип фігури, що вже перейшла до цього кольору } }.
function Review.positions(plies)
	local state = Chess.new()
	local joined = {}
	local list = { [0] = { fen = Chess.toFen(state), from = 0, to = 0, joined = joined } }
	for index, ply in ipairs(plies) do
		if not Review.moveOf(ply) then
			joined = table.clone(joined)
			joined[state.turn] = math.abs(state.board[tonumber(string.sub(ply, 2))])
		end
		local from, to = Review.apply(state, ply)
		list[index] = { fen = Chess.toFen(state), from = from, to = to, joined = joined }
	end
	return list
end

---------------------------------------------------------------------------
-- Позначки
---------------------------------------------------------------------------

-- before — на що міг розраховувати той, хто ходив; after — що він дістав. Обидві оцінки з його боку.
function Review.grade(before, after)
	local loss = math.clamp(before, -DECIDED, DECIDED) - math.clamp(after, -DECIDED, DECIDED)
	if loss >= BLUNDER then
		return "x"
	elseif loss >= MISTAKE then
		return "m"
	elseif loss >= INACCURACY then
		return "i"
	end
	return "-"
end

local function sideOf(index)
	return if index % 2 == 1 then "w" else "b"
end

-- Скільки яких позначок у кожної сторони: { w = { b = 0, i = 0, m = 0, x = 0 }, b = … }.
function Review.summary(marks)
	local counts = { w = { b = 0, i = 0, m = 0, x = 0 }, b = { b = 0, i = 0, m = 0, x = 0 } }
	for index, mark in ipairs(marks) do
		local row = counts[sideOf(index)]
		if row[mark] then
			row[mark] += 1
		end
	end
	return counts
end

-- Важливі миті: зради й грубі промахи, а якщо їх мало — ще й помилки. Номери півходів за порядком.
function Review.moments(marks)
	local list = {}
	for _, wanted in ipairs({ "xt", "m" }) do
		for index, mark in ipairs(marks) do
			if #list < MOMENTS and string.find(wanted, mark, 1, true) then
				list[#list + 1] = index
			end
		end
	end
	table.sort(list)
	return list
end

-- Найближча важлива мить після півходу at або nil.
function Review.nextMoment(moments, at)
	for _, index in ipairs(moments) do
		if index > at then
			return index
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- Що показати
---------------------------------------------------------------------------

-- Заголовок ходу: "4. Nxe5" для білих, "4… Qg5" для чорних, "9. Betrayal" для зради.
function Review.title(index, san)
	local text = if string.sub(san, 1, 9) == "Betrayal:" then "Betrayal" else san
	return (index + 1) // 2 .. (if index % 2 == 1 then ". " else "… ") .. text
end

-- value: оцінка з боку білих у сотих пішака.
-- Повертає напис, число та частку білих на смужці оцінки (0..1).
function Review.describe(value)
	local size, white = math.abs(value), value > 0
	local who = if white then "White" else "Black"
	if size >= Review.MATE - 1000 then
		local moves = (Review.MATE - size + 1) // 2
		if moves == 0 then
			return "Checkmate", "#", if white then 1 else 0
		end
		return who .. " mates in " .. moves, "M" .. moves, if white then 1 else 0
	elseif size < INACCURACY then
		return "Even", "0.0", 0.5
	end
	local number = string.format("%.1f", size / 100)
	return who .. " is ahead", (if white then "+" else "−") .. number, math.clamp(0.5 + value / 2000, 0.05, 0.95)
end

-- Яку репліку каже тренер на півході at (-1 — підсумок, 0 — початкова позиція).
-- winner: w, b або draw. Повертає назву з Review.LINES.
function Review.lineFor(game, at, winner)
	if not game.ready then
		return "wait"
	elseif at < 0 then
		return "intro_" .. (if winner == "w" or winner == "b" then winner else "draw")
	elseif at == 0 then
		return "start"
	end
	local side, mark, san = sideOf(at), game.marks[at], game.sans[at] or ""
	if mark == "t" then
		return "t_" .. side
	elseif mark == "i" or mark == "m" or mark == "x" then
		return mark .. "_" .. side
	elseif string.sub(san, -1) == "#" then
		return "mate_" .. side
	elseif mark == "b" then
		return "b_" .. side
	elseif string.sub(san, -1) == "+" then
		return "check"
	elseif string.find(san, "x", 1, true) then
		return "capture"
	end
	return "quiet"
end

local function words(text)
	return if text == "" then {} else string.split(text, " ")
end

-- Збирає розбір з того, що сервер поклав в атрибути дошки.
-- plies, sans, better — слова через пробіл; marks — по літері на півхід; evals — числа через кому,
-- перше — оцінка початкової позиції. Поки тренер рахує, marks порожній і ready = false.
function Review.read(plies, sans, marks, evals, better)
	local game = {
		plies = words(plies),
		sans = words(sans),
		ready = marks ~= "",
		marks = {},
		evals = {},
		better = words(better),
	}
	game.count = #game.plies
	for index = 1, #marks do
		game.marks[index] = string.sub(marks, index, index)
	end
	for index, value in ipairs(if evals == "" then {} else string.split(evals, ",")) do
		game.evals[index - 1] = tonumber(value)
	end
	game.summary = Review.summary(game.marks)
	game.moments = Review.moments(game.marks)
	return game
end

return Review
