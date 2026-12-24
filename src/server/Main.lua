-- Точка входу сервера: будує карту, створює партії та приймає команди гравців.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local actionRemote = Instance.new("RemoteEvent")
actionRemote.Name = "Action"
actionRemote.Parent = remotes
local toastRemote = Instance.new("RemoteEvent")
toastRemote.Name = "Toast"
toastRemote.Parent = remotes
local traitorRemote = Instance.new("RemoteEvent")
traitorRemote.Name = "Traitor"
traitorRemote.Parent = remotes
local coachRemote = Instance.new("RemoteEvent")
coachRemote.Name = "Coach"
coachRemote.Parent = remotes
remotes.Parent = ReplicatedStorage

local Funnel = require(script.Parent.Funnel)
local MapBuilder = require(script.Parent.MapBuilder)
local Match = require(script.Parent.Match)
local Stats = require(script.Parent.Stats)

local function notify(player, text)
	toastRemote:FireClient(player, text)
end

-- Де стоїть зрадник, дізнається лише той, хто його вибрав.
local function tellTraitor(player, gameId, sq)
	traitorRemote:FireClient(player, gameId, sq)
end

local function tellCoach(player, gameId, topic, better, adviceAt)
	coachRemote:FireClient(player, gameId, topic, better, adviceAt)
end

-- Новина для тих, хто не за дошкою: гравцям вона закривала б власну партію.
local function announce(text)
	for _, player in ipairs(Players:GetPlayers()) do
		if not Match.of(player) then
			notify(player, text)
		end
	end
end

local matches = {}
for index, site in ipairs(MapBuilder.build()) do
	matches[index] = Match.new(site, notify, tellTraitor, announce, tellCoach)
end

local function isInteger(value, low, high)
	return type(value) == "number" and value % 1 == 0 and value >= low and value <= high
end

-- Дані від клієнта вважаємо ненадійними: перевіряємо типи тут, а правила — в Match.
local ACTIONS = {
	move = function(match, player, from, to, promotion)
		if isInteger(from, 1, 64) and isInteger(to, 1, 64) and isInteger(promotion, 0, 5) then
			match:move(player, from, to, promotion)
		end
	end,
	choose = function(match, player, sq)
		if isInteger(sq, 1, 64) then
			match:choose(player, sq)
		end
	end,
	betray = function(match, player)
		match:betray(player)
	end,
	bot = function(match, player, level)
		if type(level) == "string" then
			match:addBot(player, level)
		end
	end,
	resign = function(match, player)
		match:resign(player)
	end,
	draw = function(match, player)
		match:offerDraw(player)
	end,
	rematch = function(match, player, level)
		match:askRematch(player, if type(level) == "string" then level else nil)
	end,
	leave = function(match, player)
		match:leave(player)
	end,
	setMode = function(match, player, mode)
		if type(mode) == "string" then
			match:setMode(player, mode)
		end
	end,
	setTime = function(match, player, limit, increment)
		match:setTime(player, limit, increment)
	end,
	puzzleHint = function(match, player)
		match:hintPuzzle(player)
	end,
	nextPuzzle = function(match, player)
		match:nextPuzzle(player)
	end,
	-- Розбір партії: відкрити, приєднатися до суперника, відмовитися, гортати,
	-- помінятися ролями, дивитися окремо, покликати суперника.
	openReview = function(match, player)
		match:openReview(player)
	end,
	joinReview = function(match, player)
		match:joinReview(player)
	end,
	declineReview = function(match, player)
		match:declineReview(player)
	end,
	stepReview = function(match, player, to)
		if isInteger(to, -1, 10000) then
			match:stepReview(player, to)
		end
	end,
	swapLead = function(match, player)
		match:swapLead(player)
	end,
	soloReview = function(match, player)
		match:soloReview(player)
	end,
	callReview = function(match, player)
		match:callReview(player)
	end,
}

actionRemote.OnServerEvent:Connect(function(player, name, ...)
	if name == "play" then
		local mode, limit, increment, coached = ...
		local wanted = if type(mode) == "string" then mode else nil
		if not Match.quickPlay(matches, player, wanted, limit, increment, coached == true) then
			notify(player, "All boards are busy. Try again in a minute!")
		end
		return
	end
	if name == "puzzles" then
		if not Match.quickPuzzles(matches, player) then
			notify(player, "All boards are busy. Try again in a minute!")
		end
		return
	end
	local match = Match.of(player)
	local action = type(name) == "string" and ACTIONS[name]
	if match and action then
		action(match, player, ...)
	end
end)

local function onPlayer(player)
	Funnel.step(player, "Joined")
	player.CharacterAdded:Connect(function(character)
		-- Якщо персонаж відродився посеред партії, повертаємо його на місце.
		character:WaitForChild("HumanoidRootPart", 10)
		local match = Match.of(player)
		if match then
			task.wait(0.2)
			match:seatCharacter(player)
		end
	end)
	Stats.setup(player)
end

Players.PlayerAdded:Connect(onPlayer)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayer, player)
end

Players.PlayerRemoving:Connect(function(player)
	local match = Match.of(player)
	if match then
		match:leave(player)
	end
end)

while true do
	task.wait(0.25)
	for _, match in ipairs(matches) do
		match:checkClock()
	end
end
