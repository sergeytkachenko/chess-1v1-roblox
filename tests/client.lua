-- Наскрізний тест: справжній клієнт (Main, Hud, BoardView) грає зі справжнім сервером (Match).
-- Перед запуском сюди підставляються tests/stubs.lua, tests/instances.lua та модулі гри.

local passed, failed = 0, 0
local function check(name, got, expected)
	if got == expected then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name .. ": got " .. tostring(got) .. ", expected " .. tostring(expected))
	end
end
-- Що пролунало відтоді, як питали востаннє.
local heard = {}
Sounds.play = function(name) heard[#heard + 1] = name end
local function sounds()
	local text = table.concat(heard, " ")
	table.clear(heard)
	return text
end
-- Які репліки тренер сказав уголос відтоді, як питали востаннє.
local said = {}
local speak = Sounds.speak
Sounds.speak = function(name)
	if name then
		said[#said + 1] = name
	end
	return speak(name)
end
local function voiced()
	local text = table.concat(said, " ")
	table.clear(said)
	return text
end
local function sq(name)
	return Chess.parseSquare(name)
end

local me = LOCAL_PLAYER
local rival = { UserId = 2, DisplayName = "Суперник" }

local model = newInstance("Model", "Board1", boardsFolder)
model:SetAttribute("Mode", "traitor")
model:SetAttribute("Origin", STUB)
newInstance("Folder", "Squares", model)
newInstance("BillboardGui", "Sign", newInstance("Part", "SignAnchor", model))

local seats = {}
for _, side in ipairs({ "w", "b" }) do
	seats[side] = { prompt = { Enabled = true, Triggered = newSignal() }, ground = STUB }
end
local match = Match.new({ mode = "traitor", model = model, seats = seats, status = {}, index = 1 }, function(player, text)
	if player == me then REMOTES.Toast.OnClientEvent:Fire(text) end
end, function(player, gameId, square)
	if player == me then REMOTES.Traitor.OnClientEvent:Fire(gameId, square) end
end, function() end)
-- Ті самі назви команд, що й у server/Main.lua.
local ACTIONS = { rematch = "askRematch", draw = "offerDraw", bot = "addBot" }
function REMOTES.Action:FireServer(name, ...)
	if name == "play" then
		Match.quickPlay({ match }, me)
		return
	end
	match[ACTIONS[name] or name](match, me, ...)
end

-- Клацання по дошці: замість променя одразу кажемо, у яку клітинку влучили.
local tapped
function BoardView:pick() return tapped end
local function tap(name)
	tapped = sq(name)
	CLOCK.now += 3
	USER_INPUT.InputBegan:Fire({ UserInputType = Enum.UserInputType.Touch, Position = STUB }, false)
	FLUSH()
	STEP()
end
local function rivalMove(from, to)
	match:move(rival, sq(from), sq(to), 0)
	FLUSH()
	STEP()
end

local gui -- усе, що намалював Hud
local function visible(instance)
	while instance and instance ~= gui do
		if rawget(instance, "properties").Visible == false then return false end
		instance = instance.Parent
	end
	return true
end
-- Видимий елемент, текст якого починається з prefix.
local function shown(prefix)
	for _, item in ipairs(gui:GetDescendants()) do
		local text = rawget(item, "properties").Text
		if text and string.sub(text, 1, #prefix) == prefix and visible(item) then
			return item
		end
	end
	return nil
end
local function traitorMarks()
	local folder = WORKSPACE_CHILDREN.ChessPieces:GetChildren()[1]
	return #folder:FindFirstChild("TraitorMarks"):GetChildren()
end
-- Адреса портрета суперника, якщо його зараз видно.
local function portrait()
	for _, item in ipairs(gui:GetDescendants()) do
		local image = rawget(item, "properties").Image
		if type(image) == "string" and visible(item) then
			return image
		end
	end
	return nil
end
local function press(caption)
	shown(caption).Activated:Fire()
	FLUSH()
	STEP()
end

CLIENT_MAIN()
FLUSH()
gui = LOCAL_PLAYER.PlayerGui:FindFirstChild("ChessHud")

check("no window away from the board", shown("Find an opponent"), nil)
check("play button away from the board", shown("Play") ~= nil, true)
shown("Play").Activated:Fire()
FLUSH()
check("play button slides away", shown("Play") ~= nil and shown("Pick your traitor") ~= nil, true)
STEP()
check("play starts choosing against the easy bot", shown("Pick your traitor") ~= nil and model:GetAttribute("BlackName"), "Bot · Easy")
check("play button is gone", shown("Play"), nil)
shown("Leave the board").Activated:Fire()
FLUSH()
check("play button is back", shown("Play") ~= nil, true)
seats.w.prompt.Triggered:Fire(me)
FLUSH()
STEP()
check("mode is explained while waiting", shown("<b>Traitor mode") ~= nil, true)
check("bots are offered", shown("Easy bot") ~= nil and shown("Medium bot") ~= nil and shown("Hard bot") ~= nil, true)
-- Хто втомився від зрадників, перемикає дошку на звичайні шахи.
press("Classic")
check("classic is chosen", model:GetAttribute("Mode"), "classic")
check("classic is explained", shown("<b>Classic mode") ~= nil and shown("<b>Traitor mode"), nil)
press("Traitor")
check("traitor mode is back", model:GetAttribute("Mode") == "traitor" and shown("<b>Traitor mode") ~= nil and shown("<b>Classic mode"), nil)
check("board makes room for the windows", RESERVED.pixels > 300, true)

seats.b.prompt.Triggered:Fire(rival)
FLUSH()
check("countdown", shown("Pick your traitor") ~= nil and shown("15 s") ~= nil, true)
CLOCK.now += 4
HEARTBEAT:Fire()
check("countdown goes on", shown("11 s") ~= nil, true)
check("four candidates are marked", traitorMarks(), 4)
tap("d8")
check("queen cannot be chosen", model:GetAttribute("WhiteChosen"), false)
check("silence so far", sounds(), "")
check("four cards to pick from", shown("Knight b8") ~= nil and shown("Bishop c8") ~= nil and shown("Bishop f8") ~= nil and shown("Knight g8") ~= nil, true)
shown("Knight b8").Parent.Activated:Fire()
FLUSH()
check("card chooses", model:GetAttribute("WhiteChosen"), true)
check("choice sound", sounds(), "choose")
check("only my traitor is marked", traitorMarks(), 1)
check("waiting for the rival", shown("The knight on b8 secretly works for you.") ~= nil and shown("Pick your traitor") == nil, true)
match:choose(rival, sq("f1"))
FLUSH()
check("game begins", shown("Your turn") ~= nil, true)
check("start sound", sounds(), "start")
check("rival has a name", shown("Суперник") ~= nil and shown("Black") ~= nil, true)
check("rival has a face", portrait(), "rbxthumb://type=AvatarHeadShot&id=2&w=150&h=150")
press("Faces: on")
check("faces can be turned off", shown("Faces: off") ~= nil and portrait(), nil)
check("rival keeps the name without a face", shown("Суперник") ~= nil and shown("Black") ~= nil, true)
press("Faces: off")
check("faces are back", shown("Faces: on") ~= nil and portrait() ~= nil, true)
check("traitor is named", shown("Knight on b8") ~= nil, true)
check("first move is explained", shown("Your move! Tap one of your pieces.") ~= nil, true)
tapped = sq("e2")
CLOCK.now += 3
USER_INPUT.InputBegan:Fire({ UserInputType = Enum.UserInputType.Touch, Position = STUB }, false)
check("then the square", shown("Now tap a green spot.") ~= nil, true)
tap("e2")
check("deselected", shown("Your move! Tap one of your pieces.") ~= nil, true)
check("betrayal is locked", shown("Can switch sides from move 5") ~= nil and shown("Betray!") == nil, true)

for _, pair in ipairs({ { "e2", "e4", "e7", "e5" }, { "g1", "f3", "b8", "c6" }, { "f1", "c4", "f8", "c5" }, { "d2", "d3", "g8", "f6" } }) do
	tap(pair[1])
	tap(pair[2])
	check("not in rival turn", shown("Betray!"), nil)
	rivalMove(pair[3], pair[4])
end
check("hint is gone after the first move", shown("Your move!") or shown("Now tap"), nil)
check("moves were played by tapping", #match.sans, 8)
check("move sounds", sounds(), "move move move move move move move move")
check("moves do not shake the camera", SHAKES.count, 0)
check("traitor is still marked", traitorMarks(), 1)
check("traitor is followed", shown("Knight on c6") ~= nil, true)
check("betrayal is ready", shown("Betray!") ~= nil, true)
check("betrayal is hinted", shown("Your traitor is ready. Press Betray!") ~= nil, true)

-- Поворот на телефон малює вікна заново, але партія та сама.
gui.AbsoluteSize = { X = 844, Y = 390 }
workspace.CurrentCamera.ViewportSize = { X = 844, Y = 390 }
gui:GetPropertyChangedSignal("AbsoluteSize"):Fire()
check("phone shows the same game", shown("Knight on c6") ~= nil and shown("Betray!") ~= nil and shown("Your turn") ~= nil, true)
check("phone has no move list", shown("e4"), nil)
check("phone windows are narrower", RESERVED.pixels < 300, true)
gui.AbsoluteSize = { X = 1280, Y = 720 }
workspace.CurrentCamera.ViewportSize = { X = 1280, Y = 720 }
gui:GetPropertyChangedSignal("AbsoluteSize"):Fire()
check("move list is back", shown("e4") ~= nil and shown("Nf6") ~= nil, true)

-- Здачу перепитуємо, нічию суперника пропонуємо прийняти.
shown("Resign").Activated:Fire()
check("resigning is confirmed", shown("Resign?") ~= nil and match.phase, "playing")
check("hint makes room for the question", shown("Your traitor is ready."), nil)
shown("Play on").Activated:Fire()
check("changed my mind", shown("Resign?") == nil and shown("Draw") ~= nil, true)
match:offerDraw(rival)
FLUSH()
check("draw is offered to me", shown("Draw?") ~= nil and shown("Суперник offers a draw.") ~= nil, true)
shown("Play on").Activated:Fire()
FLUSH()
check("draw is declined", shown("Draw?") == nil and match.phase, "playing")
match.drawOffer = nil
match:publish()
FLUSH()
shown("Draw").Activated:Fire()
FLUSH()
check("my offer waits", shown("Draw offered, waiting") ~= nil and shown("Resign") ~= nil, true)
match.drawOffer = nil
match:publish()
FLUSH()
CLOCK.now += 3
local betrayButton = shown("Betray!")
betrayButton.Activated:Fire()
FLUSH()
STEP()
check("betrayal sound", sounds(), "betrayal")
check("betrayal shakes the camera", SHAKES.count, 1)
check("betrayal reached the server", match.state.board[sq("c6")], Chess.KNIGHT)
check("button is gone", visible(betrayButton), false)
check("mark is gone", traitorMarks(), 0)
check("scene begins with a riddle", shown("Something is wrong with the knight on c6…") ~= nil and shown("Betrayal!"), nil)
STEP()
check("windows hide during the scene", shown("Resign"), nil)
rivalMove("d7", "c6")
check("rival waits for the scene", #match.sans, 9)
LATER(Motions.SLAM)
check("then the truth", shown("Betrayal!") ~= nil and shown("Their knight was working for you all along!") ~= nil and shown("Something"), nil)
gui.AbsoluteSize = { X = 844, Y = 390 }
gui:GetPropertyChangedSignal("AbsoluteSize"):Fire()
check("turning the phone keeps the scene", shown("Betrayal!") ~= nil and shown("Resign"), nil)
gui.AbsoluteSize = { X = 1280, Y = 720 }
gui:GetPropertyChangedSignal("AbsoluteSize"):Fire()
LATER(Motions.SCENE)
FLUSH()
STEP()
check("windows are back after the scene", shown("Resign") ~= nil and shown("Betrayal!"), nil)
check("move list shows it", shown("Betrayal:Nc6") ~= nil, true)

CLOCK.now += Config.TRAITOR.sceneSeconds
rivalMove("d7", "c6")
tap("b1")
tap("c3")
check("game goes on", #match.sans, 11)
check("capture sound", sounds(), "capture move")
rivalMove("c5", "f2")
check("check sound", sounds(), "check capture")
tap("e1")
tap("f2")
sounds()
match:resign(rival)
FLUSH()
check("traitors are a riddle at first", shown("Your traitor was…") ~= nil and shown("Their traitor was…") ~= nil, true)
check("buttons work at once", shown("Play again") ~= nil, true)
STEP(1.75)
check("my card turns first", shown("Your traitor: Knight b8") ~= nil and shown("Their traitor was…") ~= nil, true)
STEP()
check("no riddles left", shown("Your traitor was…") or shown("Their traitor was…"), nil)
check("victory", shown("Victory!") ~= nil and shown("Black resigned. White wins") ~= nil, true)
check("my traitor is revealed", shown("Your traitor: Knight b8") ~= nil and shown("Joined you on move 5") ~= nil, true)
check("their traitor is revealed", shown("Their traitor: Bishop f1") ~= nil and shown("Still hiding on c4") ~= nil, true)
check("hidden traitor is marked on the board", traitorMarks(), 1)
check("best moment", shown("Best moment: betrayal on move 5!") ~= nil, true)
check("no easier bot after a human", shown("Easier bot"), nil)
check("result replaces the panel", shown("Resign"), nil)
gui.AbsoluteSize = { X = 844, Y = 390 }
gui:GetPropertyChangedSignal("AbsoluteSize"):Fire()
check("turning the phone keeps the cards open", shown("Your traitor: Knight b8") ~= nil and shown("Their traitor was…"), nil)
gui.AbsoluteSize = { X = 1280, Y = 720 }
gui:GetPropertyChangedSignal("AbsoluteSize"):Fire()
check("victory sound", sounds(), "win")

-- Розбір партії з тренером: спершу сам, потім разом із суперником.
check("review is offered", shown("Review the game") ~= nil, true)
press("Review the game")
check("coach has looked at every move", model:GetAttribute("Review") .. " " .. model:GetAttribute("ReviewProgress"), "ready 13/13")
check("coach greets", shown("Good game! White won this one.") ~= nil, true)
check("coach greets aloud", voiced(), "intro_w")
check("summary counts the moves", shown("Blunders") ~= nil and shown("Show the big moments") ~= nil, true)
check("review replaces the result", shown("Victory!"), nil)
check("rival is invited", shown("Invited Суперник…") ~= nil and model:GetAttribute("ReviewInvite"), "b")
press("Go move by move")
check("first move is explained", shown("1. e4") ~= nil and model:GetAttribute("WhiteReviewAt"), 1)
check("coach reads the move aloud", voiced(), "quiet")
check("no traitor marks on an old position", traitorMarks(), 0)
press("›")
check("step forward", shown("1… e5") ~= nil and model:GetAttribute("WhiteReviewAt"), 2)
press("‹")
check("step back", shown("1. e4") ~= nil and model:GetAttribute("WhiteReviewAt"), 1)
press("Next big moment")
check("next big moment is further on", model:GetAttribute("WhiteReviewAt") > 1, true)
press("Betrayal")
check("coach explains the betrayal", shown("5. Betrayal") ~= nil and shown("The betrayal! One of Black's pieces switches sides.") ~= nil, true)
check("replayed betrayal has no scene", shown("Betrayal!"), nil)
press("«")
check("back to the first position", shown("The starting position.") ~= nil and model:GetAttribute("WhiteReviewAt"), 0)
voiced()
press("Voice on")
check("coach can be muted", shown("Voice off") ~= nil, true)
press("›")
check("muted coach only shows the text", tostring(shown("1. e4") ~= nil) .. " " .. voiced(), "true ")
press("Voice off")
press("«")
check("coach speaks again", voiced(), "start")

match:openReview(rival) -- його якраз кликали
FLUSH()
check("rival watches me", shown("You lead") ~= nil and shown("Суперник is watching") ~= nil, true)
press("Pass the lead")
check("rival leads now", shown("Суперник leads") ~= nil and shown("You are watching") ~= nil, true)
match:stepReview(rival, 4)
FLUSH()
STEP()
check("watcher follows the leader", shown("2… Nc6") ~= nil, true)
press("›")
check("watcher cannot step", model:GetAttribute("WhiteReviewAt"), 4)
press("Go solo")
check("on my own again", shown("On your own") ~= nil and shown("Суперник is on move 2") ~= nil, true)
match:stepReview(me, 13)
FLUSH()
STEP()
check("last position shows the hidden traitor again", traitorMarks(), 1)
press("›")
check("after the last move comes the summary", shown("Show the big moments") ~= nil and model:GetAttribute("WhiteReviewAt"), -1)
gui.AbsoluteSize = { X = 844, Y = 390 }
gui:GetPropertyChangedSignal("AbsoluteSize"):Fire()
check("phone shows the review too", shown("Big moments") ~= nil and shown("Good game! White won this one.") ~= nil, true)
gui.AbsoluteSize = { X = 1280, Y = 720 }
gui:GetPropertyChangedSignal("AbsoluteSize"):Fire()
match:callReview(rival)
FLUSH()
check("rival calls me over", shown("Review together?") ~= nil and shown("Суперник is looking at the game") ~= nil, true)
press("Not now")
check("invitation is declined", shown("Review together?") == nil and model:GetAttribute("ReviewInvite"), "")
sounds()

shown("Play again").Activated:Fire()
match:askRematch(rival)
FLUSH()
check("rematch chooses as black", shown("Pick your traitor") ~= nil and shown("Knight g1") ~= nil and traitorMarks() == 4, true)
tap("g8")
check("own knight cannot be chosen", model:GetAttribute("BlackChosen"), false)
shown("Leave the board").Activated:Fire()
FLUSH()
check("left the board", shown("Pick your traitor"), nil)
check("marks are cleared", traitorMarks(), 0)

-- Програш боту: пропонуємо слабшого. Зрадник суперника може зрадити й нас.
match:leave(rival)
seats.w.prompt.Triggered:Fire(me)
match:addBot(me, "medium")
FLUSH()
tap("b8")
match.hired.b = { kind = Chess.KNIGHT, home = sq("b1"), fate = "hidden" }
match.traitors.b = sq("b1")
match.botTurn = function() end
sounds()
for _, pair in ipairs({ { "g1", "f3" }, { "f3", "g1" }, { "g1", "f3" }, { "f3", "g1" } }) do
	tap(pair[1])
	tap(pair[2])
	CLOCK.now += 3
	match:play(Chess.encode(sq(if match.state.board[sq("g8")] ~= 0 then "g8" else "f6"), sq(if match.state.board[sq("g8")] ~= 0 then "f6" else "g8"), 0))
	match.counts = {}
	FLUSH()
	STEP()
end
tap("d2")
tap("d4")
check("bot thinks aloud", shown("Hmm…") ~= nil and portrait(), nil)
match:defect()
FLUSH()
LATER(Motions.SLAM)
check("victim sees the betrayal", shown("Betrayed!") ~= nil and shown("Your own knight was working for Bot · Medium!") ~= nil, true)
LATER(Motions.SCENE)
FLUSH()
CLOCK.now += Config.TRAITOR.sceneSeconds
GUI_SERVICE.ReducedMotionEnabled = true
match:resign(me)
FLUSH()
check("reduced motion shows the result at once", shown("Their traitor: Knight b1") ~= nil and shown("Their traitor was…"), nil)
check("defeat still has something nice", shown("Defeat") ~= nil and shown("Moves you played: 5") ~= nil, true)
check("who betrayed me", shown("Their traitor: Knight b1") ~= nil and shown("Betrayed you on move 5") ~= nil, true)
GUI_SERVICE.ReducedMotionEnabled = false
shown("Easier bot").Activated:Fire()
FLUSH()
check("easier bot at once", model:GetAttribute("Phase") .. model:GetAttribute("WhiteName"), "choosingBot · Easy")
shown("Leave the board").Activated:Fire()
FLUSH()

-- Кожна подія має свій завантажений звук, і довгий номер не псується в адресі.
for name, own in Config.SOUNDS do
	check(name .. " has a sound", (Sounds.resolve(name)), string.format("rbxassetid://%d", own.id))
	check(name .. " id is set", own.id > 0, true)
end
check("own sound", table.concat({ Sounds.resolve("win") }, " "), "rbxassetid://112346727554774 1 0.8")
-- Без номера ходи грають вбудований звук, решта мовчить.
Config.SOUNDS.move.id = 0
Config.SOUNDS.win.id = 0
check("built-in move sound", (Sounds.resolve("move")), "rbxasset://sounds/action_jump_land.mp3")
check("no built-in victory sound", (Sounds.resolve("win")), nil)

-- Голос тренера — один файл: кожна репліка має в ньому свій шматок, і шматки не налазять один на одного.
check("voice file is uploaded", Config.VOICE.id > 0, true)
check("voice address", (Sounds.voice("check")), string.format("rbxassetid://%d", Config.VOICE.id))
local pieces = {}
for name in Review.LINES do
	local id, start, stop = Sounds.voice(name)
	check(name .. " has a voice", id ~= nil and stop - start > 1, true)
	pieces[#pieces + 1] = { start or 0, stop or 0 }
end
table.sort(pieces, function(a, b) return a[1] < b[1] end)
local apart = true
for index = 2, #pieces do
	apart = apart and pieces[index][1] - pieces[index - 1][2] > 0.2
end
check("voice lines stand apart", apart, true)
local check_ = Config.VOICE.lines.check
check("a line sounds for its own length", Sounds.speak("check"), check_[2] - check_[1])
check("no voice for an unknown line", Sounds.speak("nonsense"), nil)
Config.VOICE.id = 0
check("no voice without the file", Sounds.speak("check"), nil)

print("passed " .. passed .. ", failed " .. failed)
