-- Налаштування гри: міняй числа й кольори тут.

local Config = {
	-- Розмір клітинки в студах. Дошка займає 8 x 8 клітинок.
	SQUARE = 4,
	-- Висота поверхні дошки над землею.
	BOARD_HEIGHT = 1.8,

	-- Де стоять дошки (центр) і в якому вони режимі: "classic" або "traitor" («Зрадник»).
	-- Додай рядок, щоб з'явилася ще одна дошка.
	BOARDS = {
		{ position = Vector3.new(-42, 0, -44), mode = "traitor" },
		{ position = Vector3.new(42, 0, -44), mode = "traitor" },
		{ position = Vector3.new(-42, 0, 44), mode = "classic" },
		{ position = Vector3.new(42, 0, 44), mode = "classic" },
	},

	MODE_NAMES = { classic = "Classic", traitor = "Traitor" },
	-- Режим дошки може змінити той, хто сів першим, поки чекає суперника. Тут пояснення для нього.
	MODE_TEXTS = {
		traitor = "<b>Traitor mode.</b> One enemy knight or bishop secretly works for you. And one of yours works for them!",
		classic = "<b>Classic mode.</b> No traitors and no surprises. Just you, your opponent and the board.",
	},

	-- Режим «Зрадник»: скільки секунд вибирати зрадника, з якого ходу він може зрадити,
	-- на скільки ходів найбільше бот відкладає зраду, щоб вона не була передбачуваною,
	-- і скільки триває сцена зради (стільки ж стоїть годинник).
	TRAITOR = {
		chooseSeconds = 15,
		fromMove = 5,
		botDelay = 7,
		sceneSeconds = 2.8,
	},

	-- Годинник, поки гравець не вибрав іншого часу: секунди на партію та додаток за кожен хід.
	CLOCK_SECONDS = 600,
	CLOCK_INCREMENT = 5,
	LOW_CLOCK_SECONDS = 30,
	MAX_CLOCK_MINUTES = 60,
	MAX_CLOCK_INCREMENT = 60,
	TIMES = {
		{ limit = 60, increment = 0 },
		{ limit = 120, increment = 1 },
		{ limit = 180, increment = 0 },
		{ limit = 180, increment = 2 },
		{ limit = 300, increment = 0 },
		{ limit = 300, increment = 3 },
		{ limit = 600, increment = 0 },
		{ limit = 600, increment = 5 },
		{ limit = 900, increment = 10 },
		{ limit = 1800, increment = 0 },
		{ limit = 0, increment = 0 },
	},

	-- Звуки: id — номер завантаженого в Roblox файлу з папки sounds (0 — ще немає), volume — гучність.
	SOUNDS = {
		move = { id = 128010262812758, volume = 0.5 },
		capture = { id = 116429377601975, volume = 0.8 },
		check = { id = 126664300567460, volume = 0.5 },
		castle = { id = 90225044086992, volume = 0.6 },
		promote = { id = 129290883369346, volume = 0.5 },
		mate = { id = 86637305636731, volume = 0.7 },
		premove = { id = 94973109072686, volume = 0.3 },
		illegal = { id = 90251763103385, volume = 0.35 },
		lowtime = { id = 122243776868929, volume = 0.5 },
		choose = { id = 76265634434774, volume = 0.6 },
		betrayal = { id = 120354408487073, volume = 1 },
		start = { id = 135848951433508, volume = 0.6 },
		win = { id = 112346727554774, volume = 0.8 },
		lose = { id = 74537474569109, volume = 0.7 },
		draw = { id = 83132733010619, volume = 0.7 },
	},

	-- Плоска дошка (2D) за компонентом ChessBoard дизайн-системи Traitor Chess: її фігури й кольори клітинок.
	-- Картинки складає art/board2d/build.ps1 (див. art/board2d/README.md). board і pieces — номери
	-- завантажених у Roblox картинок. На аркуші pieces комірки лежать по columns у ряду,
	-- кожна cell x cell пікселів: білі (пішак, кінь, слон, тура, ферзь, король), так само чорні,
	-- потім позначки: хід, взяття, шах, хід наперед, взяття наперед.
	-- ПОКИ ЩО тут номери попередніх картинок (фігури Cburnett з Wikimedia Commons, темна клітинка #b58863):
	-- нові board.png і pieces.png уже зібрано й завантажено в Roblox, лишилося вписати сюди їхні номери.
	FLAT = {
		board = 78117996632885,
		pieces = 126497826537557,
		cell = 204,
		columns = 5,
	},

	COLORS = {
		lightSquare = Color3.fromRGB(240, 217, 181),
		darkSquare = Color3.fromRGB(168, 120, 82),
		frame = Color3.fromRGB(74, 48, 33),
		frameText = Color3.fromRGB(240, 217, 181),
		whitePiece = Color3.fromRGB(224, 211, 186),
		whiteTrim = Color3.fromRGB(214, 170, 84),
		blackPiece = Color3.fromRGB(50, 43, 44),
		blackTrim = Color3.fromRGB(168, 60, 60),
	},

	BOT_NAMES = {
		easy = "Bot · Easy",
		medium = "Bot · Medium",
		hard = "Bot · Hard",
	},
	-- Яке звірятко грає за бота кожного рівня (малює client/Animals).
	BOT_ANIMALS = { easy = "hedgehog", medium = "fox", hard = "wolf" },
	-- Що бот каже у хмаринці над своєю карткою: коли думає, коли йому добре, коли погано й після партії.
	BOT_LINES = { thinking = "Hmm…", happy = "Got it!", sad = "Ouch!", over = "Good game!" },

	PUZZLES = {
		startLevel = 800,
		easiest = 600,
		hardest = 2400,
		up = 30,
		down = 45,
		spread = 50,
		introSeconds = 1,
		replySeconds = 0.8,
		mistakeSeconds = 1,
	},

	COACH_PAUSE = 3.5,
	COACH_VOICES = {
		volume = 0.9,
		en = { 109243863425427, 138988257456850, 115639239636103 },
		uk = { 124822357344138, 133406587574214, 87811760599503 },
		es = { 134534244164690, 93287233767470, 138056365176437 },
	},

	-- Голос тренера в розборі партії. Усі репліки стоять підряд в одному аудіофайлі (sounds/coach.wav,
	-- його робить sounds/voice.ps1), і гра програє з нього потрібний шматок.
	-- id — номер цього файлу в Roblox; з 0 тренер показує текст і мовчить. Після нового запису файл
	-- завантажують у Roblox знову й міняють і номер, і межі реплік.
	-- lines — від якої до якої секунди у файлі звучить репліка; назви реплік — із shared/Review (LINES).
	-- Окремо від SOUNDS, бо звуки гри обов'язкові, а голос — ні.
	VOICE = {
		id = 131016493252007,
		volume = 0.9,
		lines = {
			wait = { 0.08, 2.37 },
			intro_w = { 2.80, 6.51 },
			intro_b = { 6.94, 10.72 },
			intro_draw = { 11.15, 14.81 },
			start = { 15.24, 18.00 },
			x_w = { 18.43, 21.21 },
			x_b = { 21.64, 24.24 },
			m_w = { 24.67, 26.97 },
			m_b = { 27.40, 29.76 },
			i_w = { 30.19, 32.45 },
			i_b = { 32.88, 35.21 },
			b_w = { 35.64, 38.45 },
			b_b = { 38.88, 41.90 },
			t_w = { 42.33, 45.84 },
			t_b = { 46.27, 49.76 },
			mate_w = { 50.19, 52.15 },
			mate_b = { 52.58, 54.53 },
			check = { 54.96, 56.81 },
			capture = { 57.24, 60.06 },
			quiet = { 60.49, 63.02 },
		},
	},

	-- Позначення фігур у записі ходів: пішак, кінь, слон, тура, ферзь, король.
	LETTERS = { "", "N", "B", "R", "Q", "K" },
}

-- Позиція клітинки 1..64 відносно центру дошки (білі сидять з боку +Z).
function Config.squareOffset(sq)
	local file, rank = (sq - 1) % 8 + 1, (sq - 1) // 8 + 1
	return Vector3.new((file - 4.5) * Config.SQUARE, 0, (4.5 - rank) * Config.SQUARE)
end

local function isWhole(value, low, high)
	return type(value) == "number" and value % 1 == 0 and value >= low and value <= high
end

function Config.isTime(limit, increment)
	if limit == 0 then
		return increment == 0
	end
	return isWhole(limit, 60, Config.MAX_CLOCK_MINUTES * 60)
		and limit % 60 == 0
		and isWhole(increment, 0, Config.MAX_CLOCK_INCREMENT)
end

function Config.timeName(limit, increment)
	if limit == 0 then
		return "No clock"
	end
	return string.format(if increment == 0 then "%d min" else "%d + %d", limit // 60, increment)
end

function Config.lowClock(limit)
	return math.clamp(limit / 8, 10, Config.LOW_CLOCK_SECONDS)
end

return Config
