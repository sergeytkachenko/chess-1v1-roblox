local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Chess = require(ReplicatedStorage.Shared.Chess)
local Config = require(ReplicatedStorage.Shared.Config)
local Funnel = require(script.Parent.Funnel)
local PuzzleData = require(script.Parent.PuzzleData)
local Stats = require(script.Parent.Stats)

local Puzzles = {}

local OTHER = { w = "b", b = "w" }
local PROMOTIONS = { n = Chess.KNIGHT, b = Chess.BISHOP, r = Chess.ROOK, q = Chess.QUEEN }
local SETTINGS = Config.PUZZLES

local function toMove(uci)
	return Chess.encode(
		Chess.parseSquare(string.sub(uci, 1, 2)),
		Chess.parseSquare(string.sub(uci, 3, 4)),
		PROMOTIONS[string.sub(uci, 5, 5)] or 0
	)
end

local loaded
local function pack()
	if not loaded then
		loaded = {}
		for rating, fen, line in string.gmatch(PuzzleData, "(%d+)|([^|\n]+)|([^\n]+)") do
			loaded[#loaded + 1] = { rating = tonumber(rating), fen = fen, line = line }
		end
	end
	return loaded
end

local function pick(level, seen)
	local nearest, pool = math.huge, {}
	for index, entry in ipairs(pack()) do
		local distance = math.abs(entry.rating - level) // SETTINGS.spread
		if not seen[index] and distance <= nearest then
			if distance < nearest then
				nearest, pool = distance, {}
			end
			pool[#pool + 1] = index
		end
	end
	if #pool == 0 then
		table.clear(seen)
		return pick(level, seen)
	end
	local index = pool[math.random(#pool)]
	seen[index] = true
	return pack()[index]
end

local function solverSeat(match)
	return if match.seats.w.player then match.seats.w else match.seats.b
end

local function later(match, seconds, action)
	local gameId = match.gameId
	task.spawn(function()
		task.wait(seconds)
		if match.gameId == gameId then
			action()
		end
	end)
end

local function make(match, move)
	match.lastFrom, match.lastTo = Chess.decode(move)
	Chess.make(match.state, move)
	match.puzzle.ply += 1
end

local function changeLevel(player, change)
	Stats.setPuzzleLevel(player, Stats.puzzleLevel(player) + change)
end

local function spoil(match)
	if match.puzzle.clean then
		match.puzzle.clean = false
		changeLevel(solverSeat(match).player, -SETTINGS.down)
	end
end

local function reply(match, seconds)
	local puzzle = match.puzzle
	puzzle.state = "watch"
	match:publish()
	later(match, seconds, function()
		make(match, puzzle.line[puzzle.step])
		puzzle.step += 1
		puzzle.state = "solve"
		match:publish()
	end)
end

local function takeBack(match, before, from, to)
	local puzzle = match.puzzle
	puzzle.state = "wrong"
	match:publish()
	later(match, SETTINGS.mistakeSeconds, function()
		match.state, match.lastFrom, match.lastTo = before, from, to
		puzzle.ply += 2
		puzzle.state = "solve"
		match:publish()
	end)
end

function Puzzles:startPuzzles(player)
	local side = self:sideOf(player)
	if self.phase ~= "waiting" or not side then
		return
	end
	self.seats[side].seen, self.seats[side].solved = {}, 0
	self.seats[OTHER[side]] = { bot = "puzzle", name = "Puzzle" }
	self:applyMode("puzzle")
	self:showPuzzle(player)
end

function Puzzles:showPuzzle(player, entry)
	entry = entry or pick(Stats.puzzleLevel(player), solverSeat(self).seen)
	local line = {}
	for index, uci in ipairs(string.split(entry.line, " ")) do
		line[index] = toMove(uci)
	end
	self:resetBoard()
	self.phase = "puzzle"
	self.state = Chess.fromFen(entry.fen)
	self.puzzle = { rating = entry.rating, line = line, step = 1, ply = 0, hint = 0, clean = true }
	if self:sideOf(player) == self:turnSide() then
		self.seats.w, self.seats.b = self.seats.b, self.seats.w
		self:seatCharacter(player)
	end
	reply(self, SETTINGS.introSeconds)
end

function Puzzles:nextPuzzle(player)
	if self.phase ~= "puzzle" or not self:sideOf(player) or self.puzzle.ply == 0 then
		return
	end
	if self.puzzle.state ~= "solved" then
		spoil(self)
	end
	self:showPuzzle(player)
end

function Puzzles:hintPuzzle(player)
	local puzzle = self.puzzle
	if self.phase ~= "puzzle" or not self:sideOf(player) or puzzle.state ~= "solve" or puzzle.hint == 2 then
		return
	end
	puzzle.hint += 1
	spoil(self)
	self:publish()
end

function Puzzles:solve(player, wanted)
	local puzzle = self.puzzle
	if not self:sideOf(player) or puzzle.state ~= "solve" or not table.find(Chess.legalMoves(self.state), wanted) then
		return
	end
	local before, from, to = Chess.clone(self.state), self.lastFrom, self.lastTo
	make(self, wanted)
	local mate = Chess.status(self.state, {}) == "checkmate"
	if wanted ~= puzzle.line[puzzle.step] and not mate then
		spoil(self)
		takeBack(self, before, from, to)
		return
	end
	puzzle.hint = 0
	puzzle.step += 1
	if not mate and puzzle.step <= #puzzle.line then
		reply(self, SETTINGS.replySeconds)
		return
	end
	puzzle.state = "solved"
	solverSeat(self).solved += 1
	if puzzle.clean then
		changeLevel(player, SETTINGS.up)
	end
	Funnel.puzzleSolved(player)
	self:publish()
end

function Puzzles:puzzleStatus()
	local puzzle = self.puzzle
	if not puzzle then
		return ""
	end
	local from, to = 0, 0
	if puzzle.hint > 0 then
		from, to = Chess.decode(puzzle.line[puzzle.step])
	end
	local seat = solverSeat(self)
	return table.concat({
		puzzle.state,
		puzzle.rating,
		Stats.puzzleLevel(seat.player),
		seat.solved,
		if puzzle.clean then 1 else 0,
		from,
		if puzzle.hint == 2 then to else 0,
	}, ";")
end

return Puzzles
