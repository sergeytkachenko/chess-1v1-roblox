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
end, function() end, function(player, gameId, topic, better, adviceAt)
	if player == me then REMOTES.Coach.OnClientEvent:Fire(gameId, topic, better, adviceAt) end
end)
-- Ті самі назви команд, що й у server/Main.lua.
local ACTIONS = { rematch = "askRematch", draw = "offerDraw", bot = "addBot", puzzleHint = "hintPuzzle" }
function REMOTES.Action:FireServer(name, ...)
	if name == "play" then
		Match.quickPlay({ match }, me, ...)
		return
	elseif name == "puzzles" then
		Match.quickPuzzles({ match }, me)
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
	USER_INPUT.InputEnded:Fire({ UserInputType = Enum.UserInputType.Touch, Position = STUB })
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
local function marks(name)
	local folder = WORKSPACE_CHILDREN.ChessPieces:GetChildren()[1]
	return #folder:FindFirstChild(name):GetChildren()
end
local function traitorMarks()
	return marks("TraitorMarks")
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

local realVoices = {}
for index, language in ipairs(Phrases.LANGUAGES) do
	realVoices[language] = Config.COACH_VOICES[language]
	Config.COACH_VOICES[language] = { 900 + index }
end
local function preloaded(id)
	return table.find(PRELOADED, "rbxassetid://" .. id) ~= nil
end
CLIENT_MAIN()
FLUSH()
check("the coach's voice loads before anyone needs it", preloaded(901), true)
check("other languages do not load for everyone", preloaded(902) or preloaded(903), false)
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
check("no 2D key away from the board", shown("2D"), nil)
press("Classic chess")
check("classic chess starts at once", model:GetAttribute("Phase") .. " " .. model:GetAttribute("Mode") .. " " .. model:GetAttribute("BlackName"), "playing classic Bot · Easy")
check("classic game has no traitor to pick", shown("Pick your traitor") == nil and shown("Your turn") ~= nil, true)
match:leave(me)
FLUSH()
check("the board returns to its own mode", model:GetAttribute("Mode"), "traitor")
check("classic start sound", sounds(), "start")

local function named(name)
	for _, item in ipairs(gui:GetDescendants()) do
		if item.Name == name and visible(item) then return item end
	end
	return nil
end
local function step(name, times)
	for _ = 1, times do
		named(name).Activated:Fire()
	end
end
local function boardTime()
	return model:GetAttribute("TimeLimit") .. "+" .. model:GetAttribute("TimeIncrement")
end
check("home plays without a clock at first", shown("No clock") ~= nil, true)
press("No clock")
check("time window replaces the play button", shown("Choose the time") ~= nil and shown("Play"), nil)
for _, time in ipairs({ "1 min", "2 + 1", "3 min", "3 + 2", "5 min", "5 + 3", "10 min", "10 + 5", "15 + 10", "30 min", "No clock", "Custom" }) do
	check(time .. " is offered", shown(time) ~= nil, true)
end
press("Back")
check("back to the play button", shown("Play") ~= nil and shown("Choose the time"), nil)
press("No clock")
press("3 + 2")
check("home remembers the time", shown("Time: 3 + 2") ~= nil and shown("Play") ~= nil, true)
press("Classic chess")
check("classic chess starts with the time", model:GetAttribute("Phase") .. " " .. boardTime() .. " " .. model:GetAttribute("WhiteClock"), "playing 180+2 180")
HEARTBEAT:Fire()
check("clock is shown against the bot", shown("3:00") ~= nil, true)
match:leave(me)
FLUSH()
STEP()
press("Time: 3 + 2")
press("Custom")
check("custom starts from the chosen time", shown("Custom time") ~= nil and shown("Set 3 + 2") ~= nil, true)
step("minutes5", 2)
step("minutes1", 2)
step("increment-5", 1)
check("custom time is stepped", shown("Set 12 min") ~= nil, true)
gui.AbsoluteSize = { X = 844, Y = 390 }
gui:GetPropertyChangedSignal("AbsoluteSize"):Fire()
check("phone keeps the custom time", shown("Set 12 min") ~= nil and shown("Play"), nil)
gui.AbsoluteSize = { X = 1280, Y = 720 }
gui:GetPropertyChangedSignal("AbsoluteSize"):Fire()
step("minutes5", 20)
step("increment5", 20)
check("custom time has a top", shown("Set 60 + 60") ~= nil, true)
step("minutes-5", 20)
step("increment-1", 70)
check("custom time has a bottom", shown("Set 1 min") ~= nil, true)
press("Back")
check("custom goes back to the list", shown("Choose the time") ~= nil, true)
press("No clock")
check("home forgets the clock again", shown("No clock") ~= nil and shown("Play") ~= nil, true)
press("No clock")
press("Custom")
step("minutes5", 3)
press("Back")
press("Custom")
check("abandoned custom time is forgotten", shown("Set 10 + 5") ~= nil, true)
press("Back")
press("Back")
sounds()
seats.w.prompt.Triggered:Fire(me)
FLUSH()
STEP()
check("mode is explained while waiting", shown("<b>Traitor mode") ~= nil, true)
check("2D key is ready while waiting", shown("2D") ~= nil, true)
check("bots are offered", shown("Easy bot") ~= nil and shown("Medium bot") ~= nil and shown("Hard bot") ~= nil, true)
-- Хто втомився від зрадників, перемикає дошку на звичайні шахи.
press("Classic")
check("classic is chosen", model:GetAttribute("Mode"), "classic")
check("classic is explained", shown("<b>Classic mode") ~= nil and shown("<b>Traitor mode"), nil)
press("Traitor")
check("traitor mode is back", model:GetAttribute("Mode") == "traitor" and shown("<b>Traitor mode") ~= nil and shown("<b>Classic mode"), nil)
check("board makes room for the windows", RESERVED.pixels > 300, true)
press("Time: 10 + 5")
check("time window at the board", shown("Choose the time") ~= nil and shown("Easy bot"), nil)
press("Custom")
step("minutes-1", 3)
step("increment1", 2)
press("Set 7 + 7")
check("custom time reaches the board", boardTime() .. tostring(shown("Time: 7 + 7") ~= nil and shown("Easy bot") ~= nil), "420+7true")
gui.AbsoluteSize = { X = 844, Y = 390 }
gui:GetPropertyChangedSignal("AbsoluteSize"):Fire()
check("phone offers the time too", shown("Time: 7 + 7") ~= nil and shown("Leave") ~= nil, true)
gui.AbsoluteSize = { X = 1280, Y = 720 }
gui:GetPropertyChangedSignal("AbsoluteSize"):Fire()
press("Time: 7 + 7")
press("10 + 5")
check("the usual time is back", boardTime(), "600+5")
press("Time: 10 + 5")

seats.b.prompt.Triggered:Fire(rival)
FLUSH()
check("a rival closes the time window", shown("Choose the time"), nil)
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

-- Плоска дошка (2D): та сама партія картинками. Її вмикає кнопка 2D, і вона лишається ввімкненою.
local flatGui = LOCAL_PLAYER.PlayerGui:FindFirstChild("ChessBoard2D")
local flatBoard = flatGui:FindFirstChild("Board")
local function flatCount(layer, name)
	local count = 0
	for _, item in ipairs(flatBoard:FindFirstChild(layer):GetChildren()) do
		count += if name == nil or item.Name == name then 1 else 0
	end
	return count
end
local function flatPiece(name)
	local label = flatBoard:FindFirstChild("Pieces"):FindFirstChild(name)
	return label and label:GetAttribute("Piece")
end
local function flatAt(name)
	local position = flatBoard:FindFirstChild("Pieces"):FindFirstChild(name).Position
	return string.format("%g %g", math.round(position.X.Scale * 16), math.round(position.Y.Scale * 16))
end
local function flatOnly(layer)
	return flatBoard:FindFirstChild(layer):GetChildren()[1]
end
local function fadingMarks()
	local count = 0
	for _, item in ipairs(flatBoard:FindFirstChild("Marks"):GetChildren()) do
		if item.Name == "last" and item.BackgroundTransparency == 1 then count += 1 end
	end
	return count
end
local function scaleOf(item)
	return math.round(item:FindFirstChildOfClass("UIScale").Scale * 100)
end
check("flat board is off at first", flatGui.Enabled, false)
press("2D")
check("2D key turns the flat board on", flatGui.Enabled and shown("2D board") ~= nil, true)
press("3D")
check("3D key brings the camera back", flatGui.Enabled == false and shown("Angled camera") ~= nil and shown("2D") ~= nil, true)
press("View")
check("view key turns only 3D cameras", flatGui.Enabled == false and shown("Top camera") ~= nil, true)
press("2D")
press("View")
check("view key leaves the flat board for the same camera", flatGui.Enabled == false and shown("Top camera") ~= nil and shown("2D") ~= nil, true)
press("2D")
check("flat board shows every piece", flatCount("Pieces"), 32)
check("flat board follows the game", flatPiece("c4") == Chess.BISHOP and flatPiece("f6") == -Chess.KNIGHT and flatPiece("f1"), nil)
check("flat last move is marked", flatCount("Marks", "last"), 2)
check("flat traitor is marked", flatCount("Marks", "traitor"), 1)
check("flat board has coordinates", flatCount("Coordinates"), 16)
check("flat board pictures are uploaded", Config.FLAT.board > 0 and Config.FLAT.pieces > 0, true)
check("flat board shows its picture", flatBoard.Image, string.format("rbxassetid://%d", Config.FLAT.board))
local flatNotes = flatBoard:FindFirstChild("Coordinates"):GetChildren()
check("flat coordinates start from a and 8 for white", flatNotes[1].Text .. flatNotes[2].Text, "a8")
tap("c4")
check("flat board shows where the bishop can go", flatCount("Targets") .. " " .. flatCount("Marks", "selected"), "6 1")
tap("c4")
check("flat selection is cleared", flatCount("Targets") .. " " .. flatCount("Marks", "selected"), "0 0")
flatBoard.AbsolutePosition, flatBoard.AbsoluteSize = { X = 100, Y = 20 }, { X = 640, Y = 640 }
check("tap on the flat board finds the square", Chess.squareName(Board2D.pick({ side = "w", board = flatBoard }, { X = 510, Y = 510 })), "f2")
check("black sees the flat board from the other side", Chess.squareName(Board2D.pick({ side = "b", board = flatBoard }, { X = 510, Y = 510 })), "c7")
check("tap beside the flat board is nothing", Board2D.pick({ side = "w", board = flatBoard }, { X = 90, Y = 300 }), nil)
-- Середина клітинки на плоскій дошці, як її бачать білі.
local function point(name)
	local square = sq(name)
	return { X = 100 + (Chess.fileOf(square) - 0.5) * 80, Y = 20 + (8.5 - Chess.rankOf(square)) * 80 }
end
-- Перетягування фігури: взяли на from, повели до to й там відпустили. midway дивиться на дошку посеред дороги.
local function grab(from, to)
	tapped = sq(from)
	CLOCK.now += 3
	USER_INPUT.InputBegan:Fire({ UserInputType = Enum.UserInputType.Touch, Position = point(from) }, false)
	USER_INPUT.InputChanged:Fire({ UserInputType = Enum.UserInputType.Touch, Position = point(to) })
end
local function release(to)
	tapped = sq(to)
	USER_INPUT.InputEnded:Fire({ UserInputType = Enum.UserInputType.Touch, Position = point(to) })
	FLUSH()
end
local function drag(from, to, midway)
	grab(from, to)
	if midway then midway() end
	release(to)
	STEP()
end

-- Поворот на телефон малює вікна заново, але партія та сама.
gui.AbsoluteSize = { X = 844, Y = 390 }
workspace.CurrentCamera.ViewportSize = { X = 844, Y = 390 }
gui:GetPropertyChangedSignal("AbsoluteSize"):Fire()
check("phone shows the same game", shown("Knight on c6") ~= nil and shown("Betray!") ~= nil and shown("Your turn") ~= nil, true)
check("phone has no move list", shown("e4"), nil)
check("phone keeps the 3D key", shown("3D") ~= nil, true)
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
check("flat traitor keeps its colour until the swap", flatPiece("c6"), -Chess.KNIGHT)
check("betrayal reached the server", match.state.board[sq("c6")], Chess.KNIGHT)
check("button is gone", visible(betrayButton), false)
check("mark is gone", traitorMarks(), 0)
check("scene begins with a riddle", shown("Something is wrong with the knight on c6…") ~= nil and shown("Betrayal!"), nil)
STEP()
check("windows hide during the scene", shown("Resign") or shown("3D"), nil)
rivalMove("d7", "c6")
check("rival waits for the scene", #match.sans, 9)
LATER(Motions.SLAM)
check("then the truth", shown("Betrayal!") ~= nil and shown("Their knight was working for you all along!") ~= nil and shown("Something"), nil)
check("then the flat traitor changes sides", flatPiece("c6"), Chess.KNIGHT)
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
match:move(rival, sq("d7"), sq("c6"), 0)
FLUSH()
check("flat move starts from the old square", flatAt("c6"), "7 3")
check("only the new flat mark fades in", fadingMarks(), 1)
STEP(Board2D.TIMES.move / 2)
check("flat piece is halfway", flatAt("c6"), "6 4")
check("captured piece waits on the flat board until it is hit", flatCount("Ghosts") .. " " .. flatCount("Pieces") .. " " .. flatOnly("Ghosts").ImageTransparency .. sounds(), "1 31 0")
STEP(Board2D.TIMES.move / 2 + Board2D.TIMES.capture / 2)
check("captured piece melts away", flatOnly("Ghosts").ImageTransparency > 0 and scaleOf(flatOnly("Ghosts")) < 100, true)
check("flat capture sounds when the piece lands", flatAt("c6") .. " " .. sounds(), "5 5 capture")
STEP()
check("captured piece is gone", flatCount("Ghosts"), 0)
-- На плоскій дошці фігуру можна перетягнути, як у chessground.
local ghosts = flatCount("Ghosts")
drag("b1", "b5", function()
	check("dragged piece follows the pointer", flatCount("Drag") .. " " .. flatCount("Pieces"), "1 30")
	check("its ghost stays on the square", flatCount("Ghosts") - ghosts, 1)
	STEP()
	check("lifted piece is bigger", scaleOf(flatOnly("Drag")), 115)
	check("move hints have grown in", scaleOf(flatOnly("Targets")), 100)
end)
check("wrong square sends the piece back home", flatAt("b1") .. " " .. scaleOf(flatBoard:FindFirstChild("Pieces"):FindFirstChild("b1")), "3 15 100")
check("piece goes home from a wrong square", flatCount("Drag") .. " " .. flatCount("Pieces") .. " " .. #match.sans, "0 31 10")
check("and stays selected", flatCount("Marks", "selected"), 1)
grab("b1", "b5")
release("b5")
grab("b1", "b4")
STEP(Board2D.TIMES.lift)
local held = flatOnly("Drag").Position
check("piece caught on its way home stays under the finger", math.round(held.X.Scale * 16) .. " " .. math.round(held.Y.Scale * 16) .. " " .. scaleOf(flatOnly("Drag")), "3 9 115")
release("b1")
STEP()
drag("b1", "c3")
check("game goes on", #match.sans, 11)
check("dropped piece is on its new square", flatPiece("c3"), Chess.KNIGHT)
check("capture and wrong square sounds", sounds(), "illegal illegal move")

-- Ходи наперед (premove): поки думає суперник, свій хід можна задумати заздалегідь.
tap("e1")
check("premove targets ignore other pieces", flatCount("Targets", "plan") + flatCount("Targets", "planCapture"), 7)
check("premove targets are blue on the 3D board too", marks("SelectionMarks"), 8)
tap("f2")
check("premove is marked", flatCount("Marks", "premove") .. " " .. marks("PremoveMarks") .. " " .. #match.sans, "2 2 11")
tap("h8")
check("a tap on the board cancels the premove", flatCount("Marks", "premove") .. " " .. marks("PremoveMarks"), "0 0")
tap("a1")
tap("a8")
check("another premove", flatCount("Marks", "premove"), 2)
rivalMove("c5", "f2")
check("impossible premove is dropped", flatCount("Marks", "premove") .. " " .. #match.sans, "0 12")
check("premove and check sounds", sounds(), "premove premove check capture")
tap("e1")
tap("f2")
drag("c3", "d5")
check("premove by dragging", flatCount("Marks", "premove") .. " " .. flatCount("Drag") .. " " .. #match.sans, "2 0 13")
rivalMove("a7", "a6")
check("premove is played when my turn comes", #match.sans .. " " .. tostring(flatPiece("d5")) .. " " .. flatCount("Marks", "premove"), "15 2 0")
local played = #match.sans -- стільки півходів у партії; розбір нижче має пройти їх усі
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
check("coach has looked at every move", model:GetAttribute("Review") .. " " .. model:GetAttribute("ReviewProgress"), "ready " .. played .. "/" .. played)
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
match:stepReview(me, played)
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
check("flat board turns for black", flatBoard:FindFirstChild("Coordinates"):GetChildren()[1].Text .. flatCount("Marks", "traitor"), "h4")
tap("g8")
check("own knight cannot be chosen", model:GetAttribute("BlackChosen"), false)
shown("Leave the board").Activated:Fire()
FLUSH()
check("left the board", shown("Pick your traitor"), nil)
check("marks are cleared", traitorMarks(), 0)
check("flat board hides away from the board", flatGui.Enabled, false)

-- Програш боту: пропонуємо слабшого. Зрадник суперника може зрадити й нас.
match:leave(rival)
seats.w.prompt.Triggered:Fire(me)
match:addBot(me, "medium")
FLUSH()
check("flat board is back at the next board", flatGui.Enabled, true)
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
GUI_SERVICE.ReducedMotionEnabled = true
CLOCK.now += 3
tapped = sq("d4")
USER_INPUT.InputBegan:Fire({ UserInputType = Enum.UserInputType.Touch, Position = point("d4") }, false)
USER_INPUT.InputEnded:Fire({ UserInputType = Enum.UserInputType.Touch, Position = point("d4") })
FLUSH()
check("reduced motion puts the flat piece in place at once", flatAt("d4") .. " " .. fadingMarks(), "7 9 0")
GUI_SERVICE.ReducedMotionEnabled = false
STEP()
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

seats.w.prompt.Triggered:Fire(me)
FLUSH()
STEP()
press("Classic")
seats.b.prompt.Triggered:Fire(rival)
FLUSH()
sounds()
model:SetAttribute("WhiteClock", Config.LOW_CLOCK_SECONDS + 1)
HEARTBEAT:Fire()
check("enough time is silent", model:GetAttribute("Phase") .. sounds(), "playing")
model:SetAttribute("WhiteClock", Config.LOW_CLOCK_SECONDS - 1)
HEARTBEAT:Fire()
HEARTBEAT:Fire()
check("low time is heard once", sounds(), "lowtime")
tap("f2")
tap("f3")
rivalMove("e7", "e5")
tap("g2")
tap("e5")
check("tapping a wrong square is heard", sounds(), "move move illegal")
tap("g2")
tap("g4")
rivalMove("d8", "h4")
STEP()
check("mate is heard before the result", model:GetAttribute("Phase") .. " " .. sounds(), "over move move mate")
LATER(2)
check("defeat sound follows the mate", sounds(), "lose")
press("Play again")
match:askRematch(rival)
FLUSH()
rivalMove("f2", "f3")
tap("e7")
tap("e5")
rivalMove("g2", "g4")
tap("d8")
tap("h4")
STEP()
check("my mate is heard", model:GetAttribute("Phase") .. " " .. sounds(), "over start move move move move mate")
press("Play again")
match:askRematch(rival)
FLUSH()
match:resign(rival)
FLUSH()
check("quick rematch has its own sounds", sounds(), "start win")
LATER(2)
check("earlier game stays silent after a rematch", sounds(), "")
shown("Leave the board").Activated:Fire()
FLUSH()

do
	local wait, spawn, waiting = task.wait, task.spawn, {}
	task.wait = function()
		waiting[#waiting + 1] = coroutine.running()
		coroutine.yield()
	end
	task.spawn = function(callback, ...) coroutine.wrap(callback)(...) end
	local function settle()
		FLUSH()
		STEP()
	end
	local function elapse()
		local ready = waiting
		waiting = {}
		for _, thread in ipairs(ready) do
			assert(coroutine.resume(thread))
		end
		settle()
	end
	local function touch(name)
		tapped = sq(name)
		USER_INPUT.InputBegan:Fire({ UserInputType = Enum.UserInputType.Touch, Position = STUB }, false)
		USER_INPUT.InputEnded:Fire({ UserInputType = Enum.UserInputType.Touch, Position = STUB })
		settle()
	end
	local function dragNow(from, to)
		CLOCK.now -= 3
		drag(from, to)
	end
	local function show(fen, line)
		match:showPuzzle(me, { rating = 900, fen = fen, line = line })
		waiting = { waiting[#waiting] }
		settle()
		elapse()
		sounds()
	end
	local function queen()
		local item = shown("Queen")
		while item and item.class ~= "TextButton" do
			item = item.Parent
		end
		return item
	end
	local back = "r5k1/5ppp/8/8/8/8/1R3PPP/1R4K1 b - -"
	match:leave(rival)
	settle()
	press("Puzzles")
	check("puzzle window opens", shown("Your level") ~= nil and shown("Watch your opponent's move.") ~= nil and shown("Skip") ~= nil, true)
	check("home and match windows are closed", shown("Play") == nil and shown("Resign") == nil, true)
	elapse()
	check("then the solver moves", shown("Find the best move for") ~= nil, true)
	if flatGui.Enabled then
		press("3D")
	end
	for _, flatBoard in ipairs({ false, true }) do
		local name = if flatBoard then " (2D)" else " (3D)"
		if flatBoard then
			press("2D")
		end
		check("board kind" .. name, flatGui.Enabled, flatBoard)
		show(back, "g8h8 b2b8 a8b8 b1b8")
		check("task names the colour" .. name, shown("Find the best move for White!") ~= nil, true)
		if flatBoard then
			dragNow("g1", "f1")
		else
			touch("g1")
			touch("f1")
		end
		check("wrong move is shown" .. name, shown("Not the best move.") ~= nil and match.state.board[sq("f1")], Chess.KING)
		check("wrong move sounds illegal" .. name, string.find(sounds(), "illegal") ~= nil, true)
		touch("f1")
		touch("e1")
		check("no moves while it is taken back" .. name, match.state.board[sq("e1")], 0)
		elapse()
		check("wrong move is undone" .. name, Chess.toFen(match.state), "r6k/5ppp/8/8/8/8/1R3PPP/1R4K1 w - - 1 2")
		if flatBoard then
			dragNow("b2", "b8")
		else
			touch("b2")
			touch("b8")
		end
		check("retry works at once" .. name, shown("Good move!") ~= nil and match.state.board[sq("b8")], Chess.ROOK)
		elapse()
		check("reply arrives" .. name, shown("Find the best move") ~= nil and match.state.board[sq("b8")], -Chess.ROOK)
		sounds()
		touch("b1")
		touch("b8")
		check("solved window" .. name, shown("Solved!") ~= nil and shown("Next puzzle") ~= nil and shown("Hint") == nil, true)
		LATER(5)
		check("solving sounds like a win" .. name, string.find(sounds(), "win") ~= nil, true)
	end
	press("3D")
	press("Next puzzle")
	elapse()
	check("next puzzle starts", shown("Skip") ~= nil and shown("Solved!") == nil, true)
	show(back, "g8h8 b2b8 a8b8 b1b8")
	check("no hint marks at first", marks("PremoveMarks"), 0)
	press("Hint")
	check("hint marks the piece", marks("PremoveMarks") > 0 and shown("Show move") ~= nil, true)
	press("Show move")
	check("second hint marks the move", marks("PremoveMarks") == 2 and shown("Hint used") ~= nil, true)
	touch("b2")
	touch("b8")
	check("hint marks disappear", marks("PremoveMarks"), 0)
	show("7k/P7/6K1/8/8/8/8/8 b - -", "h8g8 a7a8q")
	touch("a7")
	touch("a8")
	check("promotion is asked in puzzles", queen() ~= nil, true)
	model:SetAttribute("ClockStamp", 1)
	settle()
	check("promotion stays open on a refresh", queen() ~= nil, true)
	queen().Activated:Fire()
	settle()
	check("promotion solves the puzzle", shown("Solved!") ~= nil, true)
	press("Leave")
	check("home window returns", shown("Puzzles") ~= nil and shown("Play") ~= nil and shown("Your level") == nil, true)
	task.wait, task.spawn = wait, spawn
end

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

do
	match:leave(me)
	match:leave(rival)
	FLUSH()
	local taught = {}
	local teach = Sounds.teach
	Sounds.teach = function(language, topic, variant)
		if language then
			taught[#taught + 1] = language .. " " .. topic
		end
		return teach(language, topic, variant)
	end
	local function says(language, topic)
		for _, line in ipairs(Phrases.LINES[language][topic]) do
			if shown(line) then return true end
		end
		return false
	end
	local function taughtSince()
		local text = table.concat(taught, ", ")
		table.clear(taught)
		return text
	end

	match.botTurn = nil
	press("Learn with the coach")
	check("other languages load once a lesson starts", preloaded(902) and preloaded(903), true)
	for language, files in realVoices do
		Config.COACH_VOICES[language] = files
	end
	check("a lesson starts at once", model:GetAttribute("Phase") .. " " .. model:GetAttribute("Mode") .. " " .. tostring(model:GetAttribute("Coached")), "playing classic true")
	check("the coach greets in words", says("en", "welcome"), true)
	check("the coach greets aloud", taughtSince(), "en welcome")
	check("no rival face during a lesson", shown("Faces"), nil)
	check("keys of the lesson", shown("Voice on") ~= nil and shown("EN") ~= nil and shown("Resign") ~= nil, true)
	press("EN")
	check("the same thought in Ukrainian", says("uk", "welcome"), true)
	check("Ukrainian voice", taughtSince(), "uk welcome")
	press("UA")
	check("the same thought in Spanish", says("es", "welcome"), true)
	press("ES")
	check("back to English", says("en", "welcome"), true)
	taughtSince()

	press("Voice on")
	tap("e2")
	tap("e4")
	check("the coach comments the move", says("en", "center"), true)
	check("a muted coach is silent", taughtSince(), "")
	press("Voice off")

	REMOTES.Coach.OnClientEvent:Fire(match.gameId, "mistake", "Nf3")
	FLUSH()
	check("the coach shows a better move", shown("Better: Nf3") ~= nil, true)
	check("a mistake is explained", says("en", "mistake"), true)
	taughtSince()

	local coach = REMOTES.Coach.OnClientEvent
	coach:Fire(match.gameId, "habit", "", #match.sans)
	FLUSH()
	check("advice does not cut the coach off", taughtSince() .. tostring(says("en", "mistake")), "true")
	LATER(10)
	FLUSH()
	check("advice sounds after the previous line", taughtSince() .. tostring(says("en", "habit")), "en habittrue")
	coach:Fire(match.gameId, "habit", "", #match.sans - 1)
	LATER(10)
	FLUSH()
	check("outdated advice is dropped", taughtSince(), "")
	coach:Fire(match.gameId, "habit", "", #match.sans)
	coach:Fire(match.gameId, "mistake", "")
	FLUSH()
	check("a comment on a new move sounds at once", taughtSince(), "en mistake")
	LATER(10)
	FLUSH()
	check("and replaces the waiting advice", taughtSince(), "")

	match:resign(me)
	FLUSH()
	check("the coach comments the defeat", says("en", "loss"), true)
	check("and says it aloud", taughtSince(), "en loss")
	match:leave(me)
	FLUSH()
	press("Classic chess")
	check("no coach in a usual game", shown("Voice"), nil)
	match:leave(me)
	FLUSH()
	Sounds.teach = teach

	for _, language in ipairs(Phrases.LANGUAGES) do
		local files = 0
		for _, topics in CoachVoice[language] do
			for _, region in ipairs(topics) do files = math.max(files, region[1]) end
		end
		local uploaded = #Config.COACH_VOICES[language]
		check(language .. " voice files", uploaded == 0 or uploaded == files, true)
		Config.COACH_VOICES[language] = {}
		check(language .. " coach is silent without files", Sounds.teach(language, "win", 1), nil)
		for file = 1, files do Config.COACH_VOICES[language][file] = 100 + file end
		local region = CoachVoice[language].win[1]
		check(language .. " line address", (Sounds.lesson(language, "win", 1)), "rbxassetid://" .. 100 + region[1])
		check(language .. " line length", Sounds.teach(language, "win", 1), region[3] - region[2])
	end
end

print("passed " .. passed .. ", failed " .. failed)
