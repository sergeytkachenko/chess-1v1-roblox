-- Одна дошка: місця гравців, партія, годинник, бот. Усі ходи перевіряє сервер.
--
-- Стан партії лежить в атрибутах моделі дошки, тож його бачать усі клієнти, зокрема глядачі
-- й ті, хто зайшов посеред партії.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Chess = require(ReplicatedStorage.Shared.Chess)
local Config = require(ReplicatedStorage.Shared.Config)
local ChessAI = require(script.Parent.ChessAI)
local Stats = require(script.Parent.Stats)

local Match = {}
Match.__index = Match

local OTHER = { w = "b", b = "w" }
local COLOR = { w = Chess.WHITE, b = Chess.BLACK }
local WINNERS = { w = "Перемога білих", b = "Перемога чорних" }

local DRAW_REASONS = {
	stalemate = "Пат — нічия",
	insufficient = "Нічия: мат неможливий",
	repetition = "Нічия: позиція повторилася тричі",
	fifty = "Нічия за правилом 50 ходів",
}

local byPlayer = {}

function Match.of(player)
	return byPlayer[player]
end

function Match.new(site, notify)
	local self = setmetatable({
		site = site,
		model = site.model,
		notify = notify,
		seats = {}, -- w/b = { player, name } або { bot, name }
		phase = "idle", -- idle, waiting, playing, over
		gameId = 0,
	}, Match)

	for side, seat in pairs(site.seats) do
		seat.prompt.Triggered:Connect(function(player)
			self:join(player, side)
		end)
	end
	self:resetBoard()
	self:publish()
	return self
end

---------------------------------------------------------------------------
-- Стан для клієнтів
---------------------------------------------------------------------------

function Match:turnSide()
	return if self.state.turn == Chess.WHITE then "w" else "b"
end

function Match:publish()
	local model, seats = self.model, self.seats
	for side, prefix in pairs({ w = "White", b = "Black" }) do
		local seat = seats[side]
		model:SetAttribute(prefix .. "Id", if seat and seat.player then seat.player.UserId else 0)
		model:SetAttribute(prefix .. "Name", if seat then seat.name else "")
		model:SetAttribute(prefix .. "Clock", if self.timed then self.clock[side] else -1)
		self.site.seats[side].prompt.Enabled = seat == nil and self.phase ~= "playing"
	end
	model:SetAttribute("ClockStamp", self.clockStamp or 0)
	model:SetAttribute("DrawOffer", self.drawOffer or "")
	model:SetAttribute("Result", self.result or "")
	model:SetAttribute("Winner", self.winner or "")
	model:SetAttribute("Moves", table.concat(self.sans, " "))
	model:SetAttribute("Phase", self.phase)
	-- Номер партії; номер ходу; звідки; куди; позиція.
	model:SetAttribute(
		"Position",
		table.concat({ self.gameId, #self.sans, self.lastFrom, self.lastTo, Chess.toFen(self.state) }, ";")
	)

	local white, black = seats.w and seats.w.name, seats.b and seats.b.name
	local status
	if self.phase == "over" then
		status = self.result
	elseif white and black then
		status = white .. "  —  " .. black
	elseif white or black then
		status = (white or black) .. " чекає на суперника"
	else
		status = "Вільна, сідай грати!"
	end
	self.site.status.Text = status
end

function Match:resetBoard()
	self.gameId += 1
	self.state = Chess.new()
	self.counts = { [Chess.key(self.state)] = 1 }
	self.sans = {}
	self.lastFrom, self.lastTo = 0, 0
	self.result, self.winner, self.drawOffer = nil, nil, nil
	self.timed = false
	self.clock = { w = 0, b = 0 }
	self.clockStamp = 0
end

---------------------------------------------------------------------------
-- Місця
---------------------------------------------------------------------------

function Match:sideOf(player)
	for side, seat in pairs(self.seats) do
		if seat.player == player then
			return side
		end
	end
	return nil
end

-- Ставить персонажа на його місце й не дає сходити з нього під час гри.
function Match:seatCharacter(player)
	local side = self:sideOf(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (side and root and humanoid) then
		return
	end
	local height = if humanoid.RigType == Enum.HumanoidRigType.R6 then 3 else humanoid.HipHeight + root.Size.Y / 2
	root.Anchored = true
	character:PivotTo(self.site.seats[side].ground * CFrame.new(0, height, 0))
end

local function releaseCharacter(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root then
		root.Anchored = false
	end
end

function Match:join(player, side)
	if byPlayer[player] or self.seats[side] or self.phase == "playing" then
		return
	end
	self.seats[side] = { player = player, name = player.DisplayName }
	byPlayer[player] = self
	self:seatCharacter(player)
	if self.seats[OTHER[side]] then
		self:start()
	else
		self.phase = "waiting"
		self:resetBoard()
		self:publish()
	end
end

function Match:addBot(player, level)
	local side = self:sideOf(player)
	if self.phase ~= "waiting" or not side or not Config.BOT_NAMES[level] then
		return
	end
	self.seats[OTHER[side]] = { bot = level, name = Config.BOT_NAMES[level] }
	self:start()
end

function Match:leave(player)
	local side = self:sideOf(player)
	if not side then
		return
	end
	if self.phase == "playing" then
		self:finish(OTHER[side], player.DisplayName .. " виходить з гри. " .. WINNERS[OTHER[side]])
	end
	self.seats[side] = nil
	byPlayer[player] = nil
	releaseCharacter(player)

	local other = self.seats[OTHER[side]]
	if other and other.bot then
		self.seats[OTHER[side]] = nil
		other = nil
	end
	if not other then
		self.phase = "idle"
		self:resetBoard()
	end
	self:publish()
end

---------------------------------------------------------------------------
-- Партія
---------------------------------------------------------------------------

function Match:start()
	self:resetBoard()
	self.phase = "playing"
	self.rematch = {}
	self.timed = self.seats.w.bot == nil and self.seats.b.bot == nil
	if self.timed then
		self.clock = { w = Config.CLOCK_SECONDS, b = Config.CLOCK_SECONDS }
		self.clockStamp = workspace:GetServerTimeNow()
	end
	self:publish()
	self:botTurn()
end

function Match:finish(winner, text)
	if self.timed then
		-- Фіксуємо час того, хто думав, щоб годинник у всіх зупинився однаково.
		local side = self:turnSide()
		self.clock[side] = math.max(0, self.clock[side] - (workspace:GetServerTimeNow() - self.clockStamp))
	end
	self.phase = "over"
	self.result = text
	self.winner = winner or "draw"
	self.drawOffer = nil
	local seat = winner and self.seats[winner]
	if seat and seat.player and #self.sans >= 2 then
		Stats.addWin(seat.player)
	end
	self:publish()
end

function Match:play(move)
	local side = self:turnSide()
	if self.timed then
		local now = workspace:GetServerTimeNow()
		self.clock[side] = math.max(0, self.clock[side] - (now - self.clockStamp)) + Config.CLOCK_INCREMENT
		self.clockStamp = now
	end

	self.sans[#self.sans + 1] = Chess.san(self.state, move, Config.LETTERS)
	self.lastFrom, self.lastTo = Chess.decode(move)
	Chess.make(self.state, move)
	local key = Chess.key(self.state)
	self.counts[key] = (self.counts[key] or 0) + 1
	-- Хід суперника означає, що пропозицію нічиєї відхилено.
	if self.drawOffer == OTHER[side] then
		self.drawOffer = nil
	end

	local status = Chess.status(self.state, self.counts)
	if status == "checkmate" then
		self:finish(side, "Мат! " .. WINNERS[side])
	elseif status ~= "playing" then
		self:finish(nil, DRAW_REASONS[status])
	else
		self:publish()
		self:botTurn()
	end
end

function Match:move(player, from, to, promotion)
	if self.phase ~= "playing" or self:sideOf(player) ~= self:turnSide() then
		return
	end
	local wanted = Chess.encode(from, to, promotion)
	for _, move in ipairs(Chess.legalMoves(self.state)) do
		if move == wanted then
			self:play(move)
			return
		end
	end
end

function Match:botTurn()
	local seat = self.seats[self:turnSide()]
	if self.phase ~= "playing" or not (seat and seat.bot) then
		return
	end
	local gameId = self.gameId
	local function cancelled()
		return self.gameId ~= gameId or self.phase ~= "playing"
	end

	task.spawn(function()
		local started = os.clock()
		task.wait(0.4) -- даємо дограти анімацію попереднього ходу
		if cancelled() then
			return
		end
		local move = ChessAI.choose(Chess.clone(self.state), seat.bot, {
			counts = self.counts,
			cancelled = cancelled,
			pause = function()
				task.wait()
			end,
		})
		task.wait(math.max(0, 1 - (os.clock() - started)))
		if move and not cancelled() then
			self:play(move)
		end
	end)
end

function Match:resign(player)
	local side = self:sideOf(player)
	if self.phase == "playing" and side then
		local loser = if side == "w" then "Білі здалися. " else "Чорні здалися. "
		self:finish(OTHER[side], loser .. WINNERS[OTHER[side]])
	end
end

function Match:offerDraw(player)
	local side = self:sideOf(player)
	if self.phase ~= "playing" or not side then
		return
	end
	local opponent = self.seats[OTHER[side]]
	if opponent.bot then
		-- Бот погоджується, лише коли програє щонайменше дві пішаки.
		local score = ChessAI.evaluate(self.state) * (if self:turnSide() == side then -1 else 1)
		if score <= -200 then
			self:finish(nil, "Нічия за згодою")
		else
			self.notify(player, "Бот відмовляється від нічиєї")
		end
	elseif self.drawOffer == OTHER[side] then
		self:finish(nil, "Нічия за згодою")
	elseif not self.drawOffer then
		self.drawOffer = side
		self.notify(player, "Нічию запропоновано")
		self.notify(opponent.player, player.DisplayName .. " пропонує нічию")
		self:publish()
	end
end

function Match:askRematch(player)
	local side = self:sideOf(player)
	if self.phase ~= "over" or not side then
		return
	end
	local opponent = self.seats[OTHER[side]]
	if not opponent then
		self.phase = "waiting"
		self:resetBoard()
		self:publish()
		return
	end
	self.rematch[side] = true
	if not opponent.bot and not self.rematch[OTHER[side]] then
		self.notify(player, "Чекаємо на згоду суперника")
		self.notify(opponent.player, player.DisplayName .. " хоче зіграти ще раз")
		return
	end

	-- У новій партії міняємося кольорами.
	self.seats.w, self.seats.b = self.seats.b, self.seats.w
	for _, seat in pairs(self.seats) do
		if seat.player then
			self:seatCharacter(seat.player)
		end
	end
	self:start()
end

-- Викликається кілька разів на секунду.
function Match:checkClock()
	if self.phase ~= "playing" or not self.timed then
		return
	end
	local side = self:turnSide()
	if self.clock[side] - (workspace:GetServerTimeNow() - self.clockStamp) > 0 then
		return
	end
	local rival = OTHER[side]
	if Chess.isBareKing(self.state, COLOR[rival]) then
		self:finish(nil, "Час вийшов, але мат неможливий — нічия")
	else
		self:finish(rival, "Час вийшов. " .. WINNERS[rival])
	end
end

return Match
