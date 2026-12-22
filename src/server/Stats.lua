-- Перемоги гравців: таблиця лідерів і збереження між сесіями.
-- Збереження працює лише в опублікованій грі; у звичайному тесті в Studio лічильник починається з нуля.

local DataStoreService = game:GetService("DataStoreService")

local Stats = {}

local available, store = pcall(function()
	return DataStoreService:GetDataStore("ChessWins")
end)

function Stats.setup(player)
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	local wins = Instance.new("IntValue")
	wins.Name = "Перемоги"
	wins.Parent = folder
	folder.Parent = player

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
	local wins = folder and folder:FindFirstChild("Перемоги")
	if wins then
		wins.Value += 1
	end
	if available then
		task.spawn(function()
			local ok, message = pcall(function()
				store:IncrementAsync(tostring(player.UserId), 1)
			end)
			if not ok then
				warn("Не вдалося зберегти перемогу: " .. tostring(message))
			end
		end)
	end
end

return Stats
