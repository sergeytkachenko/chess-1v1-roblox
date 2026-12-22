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

	MODE_NAMES = { classic = "Класика", traitor = "Зрадник" },

	-- Режим «Зрадник»: скільки секунд вибирати зрадника, з якого ходу він може зрадити
	-- і на скільки ходів найбільше бот відкладає зраду, щоб вона не була передбачуваною.
	TRAITOR = {
		chooseSeconds = 15,
		fromMove = 5,
		botDelay = 7,
	},

	-- Годинник у партіях між гравцями: секунди на партію та додаток за кожен хід.
	CLOCK_SECONDS = 600,
	CLOCK_INCREMENT = 5,

	-- Звуки: id — номер завантаженого в Roblox файлу з папки sounds (0 — ще немає), volume — гучність.
	SOUNDS = {
		move = { id = 107956000701725, volume = 0.6 },
		capture = { id = 125637471975655, volume = 0.8 },
		check = { id = 77868204841884, volume = 0.6 },
		choose = { id = 101067523415949, volume = 0.6 },
		betrayal = { id = 101169203675764, volume = 1 },
		start = { id = 137451678841935, volume = 0.6 },
		win = { id = 94652808598770, volume = 0.8 },
		lose = { id = 78097721894126, volume = 0.7 },
		draw = { id = 139423219608963, volume = 0.7 },
	},

	COLORS = {
		lightSquare = Color3.fromRGB(240, 217, 181),
		darkSquare = Color3.fromRGB(168, 120, 82),
		frame = Color3.fromRGB(74, 48, 33),
		frameText = Color3.fromRGB(240, 217, 181),
		whitePiece = Color3.fromRGB(238, 229, 210),
		whiteTrim = Color3.fromRGB(214, 170, 84),
		blackPiece = Color3.fromRGB(44, 40, 48),
		blackTrim = Color3.fromRGB(168, 60, 60),
	},

	BOT_NAMES = {
		easy = "Бот · легкий",
		medium = "Бот · середній",
		hard = "Бот · складний",
	},

	-- Позначення фігур у записі ходів: пішак, кінь, слон, тура, ферзь, король.
	LETTERS = { "", "К", "С", "Т", "Ф", "Кр" },
}

-- Позиція клітинки 1..64 відносно центру дошки (білі сидять з боку +Z).
function Config.squareOffset(sq)
	local file, rank = (sq - 1) % 8 + 1, (sq - 1) // 8 + 1
	return Vector3.new((file - 4.5) * Config.SQUARE, 0, (4.5 - rank) * Config.SQUARE)
end

return Config
