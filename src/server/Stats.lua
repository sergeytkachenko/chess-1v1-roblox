-- Перемоги гравців: таблиця лідерів і збереження між сесіями.
-- Збереження працює лише в опублікованій грі; у звичайному тесті в Studio лічильник починається з нуля.

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Stats = {}

local available, store = pcall(function()
	return DataStoreService:GetDataStore("ChessWins")
end)
local levelsAvailable, levelStore = pcall(function()
	return DataStoreService:GetDataStore("ChessPuzzleLevels")
end)

local LEVEL_SAVE_SECONDS = 6
local LEVEL_SAVE_ATTEMPTS = 5
local savingLevel = {}

local function savePuzzleLevel(player)
	if savingLevel[player] then
		return
	end
	savingLevel[player] = true
	task.spawn(function()
		local written
		local failures = 0
		while written ~= Stats.puzzleLevel(player) and failures < LEVEL_SAVE_ATTEMPTS do
			local level = Stats.puzzleLevel(player)
			local ok, message = pcall(function()
				levelStore:SetAsync(tostring(player.UserId), level)
			end)
			if ok then
				written, failures = level, 0
			else
				failures += 1
				warn("Could not save the puzzle level: " .. tostring(message))
			end
			task.wait(LEVEL_SAVE_SECONDS)
		end
		savingLevel[player] = nil
	end)
end

game:BindToClose(function()
	while next(savingLevel) do
		task.wait(0.5)
	end
end)

local function loadPuzzleLevel(player)
	if not levelsAvailable then
		return
	end
	local ok, saved = pcall(function()
		return levelStore:GetAsync(tostring(player.UserId))
	end)
	if not ok then
		return
	end
	local earned = Stats.puzzleLevel(player) - Config.PUZZLES.startLevel
	if type(saved) == "number" then
		Stats.setPuzzleLevel(player, saved + earned)
	end
	player:SetAttribute("PuzzleLevelLoaded", true)
	if earned ~= 0 then
		savePuzzleLevel(player)
	end
end

function Stats.setup(player)
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	local wins = Instance.new("IntValue")
	wins.Name = "Wins"
	wins.Parent = folder
	folder.Parent = player
	task.spawn(loadPuzzleLevel, player)

	if not available then
		return
	end
	local ok, saved = pcall(function()
		return store:GetAsync(tostring(player.UserId))
	end)
	if ok and type(saved) == "number" then
		-- Додаємо, а не присвоюємо: гравець міг уже виграти, поки дані вантажились.
		wins.Value += saved
	end
end

function Stats.addWin(player)
	local folder = player:FindFirstChild("leaderstats")
	local wins = folder and folder:FindFirstChild("Wins")
	if wins then
		wins.Value += 1
	end
	if available then
		task.spawn(function()
			local ok, message = pcall(function()
				store:IncrementAsync(tostring(player.UserId), 1)
			end)
			if not ok then
				warn("Could not save the win: " .. tostring(message))
			end
		end)
	end
end

function Stats.puzzleLevel(player)
	return player:GetAttribute("PuzzleLevel") or Config.PUZZLES.startLevel
end

function Stats.setPuzzleLevel(player, level)
	local before = player:GetAttribute("PuzzleLevel")
	level = math.clamp(level, Config.PUZZLES.easiest, Config.PUZZLES.hardest)
	player:SetAttribute("PuzzleLevel", level)
	if level ~= before and player:GetAttribute("PuzzleLevelLoaded") then
		savePuzzleLevel(player)
	end
end

return Stats
