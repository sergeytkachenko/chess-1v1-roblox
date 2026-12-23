-- Звуки гри. Номери завантажених у Roblox файлів стоять у Config.SOUNDS.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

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

-- Голос тренера: одна репліка за раз, нова обриває попередню. name: nil — замовкнути.
-- Повертає true, якщо для репліки є завантажений файл (див. Config.VOICE).
local speaking
function Sounds.speak(name)
	if speaking then
		speaking:Destroy()
		speaking = nil
	end
	local id = name and Config.VOICE.lines[name]
	if not id or id == 0 then
		return false
	end
	local sound = Instance.new("Sound")
	sound.SoundId = "rbxassetid://" .. id
	sound.Volume = Config.VOICE.volume
	sound.Parent = SoundService
	SoundService:PlayLocalSound(sound)
	speaking = sound
	return true
end

return Sounds
