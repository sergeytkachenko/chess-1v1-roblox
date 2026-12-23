local Kit = require(script.Parent:WaitForChild("HudKit"))

local HudPuzzle = {}

local colors, make = Kit.colors, Kit.make
local CENTER = Enum.TextXAlignment.Center
local COLOR_NAMES = { w = "White", b = "Black" }
local HINTS = { [0] = "Hint", [1] = "Show move", [2] = "Hint used" }

local function counter(caption, small)
	local value = Kit.label("bold", if small then 18 else 24, colors.text, "", {
		Position = UDim2.fromOffset(0, if small then 3 else 6),
		TextXAlignment = CENTER,
	})
	local frame = make("Frame", { BackgroundColor3 = colors.card, BorderSizePixel = 0 }, {
		Kit.corner(8),
		value,
		Kit.label("strong", if small then 13 else 14, colors.muted, caption, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, if small then -3 else -6),
			TextXAlignment = CENTER,
		}),
	})
	return frame, value
end

local function message(puzzle, side)
	if puzzle.state == "solved" then
		return if puzzle.clean then "Solved! Your level goes up." else "Solved! Get it right first time to level up.", colors.green, colors.white
	elseif puzzle.state == "wrong" then
		return "Not the best move. Try again!", colors.red, colors.white
	elseif puzzle.state == "solve" then
		return "Find the best move for " .. COLOR_NAMES[side] .. "!", colors.lilac, colors.ink
	elseif puzzle.started then
		return "Good move! Keep going.", colors.green, colors.white
	end
	return "Watch your opponent's move.", colors.card, colors.text
end

function HudPuzzle:buildPuzzle()
	local L, handlers = self.layout, self.handlers
	local small = L.compact
	local level, solved, rating
	level, self.puzzleLevel = counter("Your level", small)
	solved, self.puzzleSolved = counter("Solved", small)
	rating, self.puzzleRating = counter("Puzzle", small)
	self.puzzleText = Kit.paragraph(if small then 16 else 19, colors.text, "", {
		FontFace = Kit.face("bold"),
		TextXAlignment = CENTER,
	})
	self.puzzleCard = Kit.column(0, { self.puzzleText }, { BackgroundTransparency = 0 })
	Kit.corner(8).Parent = self.puzzleCard
	Kit.padding(12, if small then 10 else 16).Parent = self.puzzleCard
	self.hintKey = Kit.button("", colors.card, 48, handlers.puzzleHint, { size = if small then 15 else 17 })
	self.nextKey = Kit.button("", colors.gold, if small then 48 else 56, handlers.nextPuzzle, { size = if small then 16 else 21 })
	local keys = if small then Kit.grid(2, 48, 8, { self.nextKey, self.hintKey }) else Kit.column(L.gap, { self.nextKey, self.hintKey })
	self.puzzle = self:window({
		Kit.label("title", if small then 28 else 40, colors.gold, "Puzzles"),
		Kit.grid(3, if small then 48 else 64, 8, { level, solved, rating }),
		self.puzzleCard,
		keys,
		Kit.grid(2, 48, 8, {
			Kit.button("View", colors.card, 48, handlers.camera, { size = 16 }),
			Kit.button("Leave", colors.card, 48, handlers.leave, { size = 16 }),
		}),
	}, L.pad)
end

function HudPuzzle:renderPuzzle(puzzle, side)
	local finished = puzzle.state == "solved"
	self.puzzleLevel.Text = tostring(puzzle.level)
	self.puzzleSolved.Text = tostring(puzzle.solved)
	self.puzzleRating.Text = tostring(puzzle.rating)
	self.puzzleText.Text, self.puzzleCard.BackgroundColor3, self.puzzleText.TextColor3 = message(puzzle, side)
	self.nextKey.Text = if finished then "Next puzzle" else "Skip"
	self.nextKey.BackgroundColor3 = if finished then colors.gold else colors.card
	self.nextKey.TextColor3 = if finished then colors.ink else colors.text
	self.hintKey.Text = HINTS[puzzle.hint]
	self.hintKey.Visible = not finished
end

return HudPuzzle
