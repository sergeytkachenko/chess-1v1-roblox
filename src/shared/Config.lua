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

	-- Годинник у партіях між гравцями: секунди на партію та додаток за кожен хід.
	CLOCK_SECONDS = 600,
	CLOCK_INCREMENT = 5,

	-- Звуки: id — номер завантаженого в Roblox файлу з папки sounds (0 — ще немає), volume — гучність.
	SOUNDS = {
		move = { id = 121736026135087, volume = 0.6 },
		capture = { id = 100746255649420, volume = 0.8 },
		check = { id = 120543672470980, volume = 0.6 },
		choose = { id = 76265634434774, volume = 0.6 },
		betrayal = { id = 120354408487073, volume = 1 },
		start = { id = 135848951433508, volume = 0.6 },
		win = { id = 112346727554774, volume = 0.8 },
		lose = { id = 74537474569109, volume = 0.7 },
		draw = { id = 83132733010619, volume = 0.7 },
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

	-- Голос тренера в розборі партії. Назви реплік — із shared/Review (LINES), число — номер
	-- завантаженого в Roblox аудіо. 0 — файлу ще немає: тренер показує текст і мовчить.
	-- Окремо від SOUNDS, бо звуки гри обов'язкові, а голос — ні.
	VOICE = {
		volume = 0.9,
		lines = {
			wait = 0,
			intro_w = 0,
			intro_b = 0,
			intro_draw = 0,
			start = 0,
			x_w = 0,
			x_b = 0,
			m_w = 0,
			m_b = 0,
			i_w = 0,
			i_b = 0,
			b_w = 0,
			b_b = 0,
			t_w = 0,
			t_b = 0,
			mate_w = 0,
			mate_b = 0,
			check = 0,
			capture = 0,
			quiet = 0,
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

return Config
