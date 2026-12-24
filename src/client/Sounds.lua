-- Звуки гри. Номери завантажених у Roblox файлів стоять у Config.SOUNDS.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local CoachVoice = require(ReplicatedStorage.Shared.CoachVoice)
local Config = require(ReplicatedStorage.Shared.Config)

local Sounds = {}

-- Поки свого звуку немає, ходи озвучує вбудований звук Roblox, решта подій мовчить.
local BUILT_IN = "rbxasset://sounds/action_jump_land.mp3"
local FALLBACK = {
	move = { speed = 1.25, volume = 0.6 },
	capture = { speed = 0.8, volume = 0.9 },
	betrayal = { speed = 0.5, volume = 1 },
}

-- Що саме програти: адреса, швидкість, гучність; nil — тиша.
function Sounds.resolve(name)
	local own = Config.SOUNDS[name]
	if own.id ~= 0 then
		return "rbxassetid://" .. own.id, 1, own.volume
	end
	local fallback = FALLBACK[name]
	if fallback then
		return BUILT_IN, fallback.speed, fallback.volume
	end
	return nil
end

-- loudness: частка звичайної гучності, якщо подія далеко.
function Sounds.play(name, loudness)
	local id, speed, volume = Sounds.resolve(name)
	if not id then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.PlaybackSpeed = speed
	sound.Volume = volume * (loudness or 1)
	sound.Parent = SoundService
	SoundService:PlayLocalSound(sound)
	task.delay(10, sound.Destroy, sound)
end

-- Де у файлі голосу звучить репліка name (див. Config.VOICE): адреса файлу, від якої й до якої секунди;
-- nil — голосу для неї немає.
function Sounds.voice(name)
	local voice = Config.VOICE
	local region = name and voice.lines[name]
	if voice.id == 0 or not region then
		return nil
	end
	return "rbxassetid://" .. voice.id, region[1], region[2]
end

-- Голос тренера: одна репліка за раз, нова обриває попередню. name: nil — замовкнути.
-- Повертає, скільки секунд звучатиме репліка, або nil, якщо голосу для неї немає.
local lessons, lesson, lessonEnds = {}, nil, 0
local coach -- один Sound на всі репліки, тож файл завантажується лише раз
function Sounds.speak(name)
	if coach then
		coach:Stop()
	end
	if lesson then
		lesson:Stop()
		lesson = nil
	end
	local id, start, stop = Sounds.voice(name)
	if not id then
		return nil
	end
	if not coach then
		coach = Instance.new("Sound")
		coach.Name = "CoachVoice"
		coach.Volume = Config.VOICE.volume
		coach.PlaybackRegionsEnabled = true -- грає лише шматок файлу
		coach.Parent = SoundService
	end
	coach.SoundId = id
	coach.PlaybackRegion = NumberRange.new(start, stop)
	coach.TimePosition = start
	coach:Play()
	return stop - start
end

function Sounds.lesson(language, topic, variant)
	local topics = CoachVoice[language]
	local region = topics and topics[topic] and topics[topic][variant]
	local id = region and Config.COACH_VOICES[language][region[1]]
	if not id or id == 0 then
		return nil
	end
	return "rbxassetid://" .. id, region[2], region[3]
end

function Sounds.prepareLessons(language)
	local fresh = {}
	for _, id in ipairs(Config.COACH_VOICES[language]) do
		local address = "rbxassetid://" .. id
		if id ~= 0 and not lessons[address] then
			local sound = Instance.new("Sound")
			sound.Name = "CoachLesson"
			sound.Volume = Config.COACH_VOICES.volume
			sound.PlaybackRegionsEnabled = true
			sound.SoundId = address
			sound.Parent = SoundService
			lessons[address] = sound
			fresh[#fresh + 1] = sound
		end
	end
	if #fresh > 0 then
		pcall(ContentProvider.PreloadAsync, ContentProvider, fresh)
	end
end

function Sounds.teach(language, topic, variant)
	Sounds.speak(nil)
	local address, start, stop = nil, 0, 0
	if language then
		address, start, stop = Sounds.lesson(language, topic, variant)
	end
	if not address then
		return nil
	end
	if not lessons[address] then
		task.spawn(Sounds.prepareLessons, language)
	end
	lesson = lessons[address]
	lesson.PlaybackRegion = NumberRange.new(start, stop)
	lesson.TimePosition = start
	lesson:Play()
	lessonEnds = os.clock() + stop - start
	return stop - start
end

function Sounds.lessonLeft()
	return if lesson then math.max(0, lessonEnds - os.clock()) else 0
end

return Sounds
