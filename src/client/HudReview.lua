-- Вікно розбору партії: тренер-сова пояснює ходи, поруч позначки, оцінка позиції та список ходів.
-- Дивитися можна самому або разом із суперником: один веде, другий дивиться, або кожен окремо.
-- Методи з цього файлу стають методами Hud (див. початок Hud.lua).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Review = require(ReplicatedStorage.Shared.Review)
local Animals = require(script.Parent:WaitForChild("Animals"))
local HudMotions = require(script.Parent:WaitForChild("HudMotions"))
local Kit = require(script.Parent:WaitForChild("HudKit"))

local HudReview = {}

local colors, make = Kit.colors, Kit.make
local CENTER = Enum.TextXAlignment.Center

-- Тло й колір знака для кожної позначки (знаки — у Review.MARKS).
local MARK_STYLES = {
	b = { colors.green, colors.white },
	i = { colors.muted, colors.ink },
	m = { colors.markMistake, colors.ink },
	x = { colors.red, colors.white },
	t = { colors.violet, colors.white },
}

-- Маленька позначка ходу. Зрада — кружечок, наполовину темний і наполовину світлий.
-- Повертає { frame, show(позначка або nil) }.
local function markChip(properties)
	local text = Kit.label("bold", 14, colors.white, "", { Size = UDim2.fromScale(1, 1), TextXAlignment = CENTER })
	local function half(x, color)
		return make("Frame", {
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			Position = UDim2.fromOffset(x, 0),
			Size = UDim2.fromOffset(6, 12),
		}, {
			make("Frame", {
				BackgroundColor3 = color,
				BorderSizePixel = 0,
				Position = UDim2.fromOffset(-x, 0),
				Size = UDim2.fromOffset(12, 12),
			}, { Kit.corner(6) }),
		})
	end
	local dot = make("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(12, 12),
	}, { half(0, colors.ink), half(6, colors.white) })
	local settings = { BorderSizePixel = 0, Size = UDim2.fromOffset(26, 20), Visible = false }
	for name, value in pairs(properties or {}) do
		settings[name] = value
	end
	local frame = make("Frame", settings, { Kit.corner(4), text, dot })
	local chip = { frame = frame }
	function chip.show(mark)
		local style = MARK_STYLES[mark]
		frame.Visible = style ~= nil
		if style then
			frame.BackgroundColor3, text.TextColor3 = style[1], style[2]
			text.Text = Review.MARKS[mark].sign
			dot.Visible = mark == "t"
		end
	end
	return chip
end

-- Кнопка, якою зараз не можна скористатися, блякне.
local function enable(button, on)
	button.Active, button.AutoButtonColor = on, on
	button.BackgroundTransparency = if on then 0 else 0.55
	button.TextTransparency = if on then 0 else 0.55
end

-- Рядок списку: номер ходу, хід білих і хід чорних. Натиснутий хід одразу показується на дошці.
local function moveRow(number, parent, onClick)
	local count = Kit.label("regular", 15, colors.muted, tostring(number), {
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(0.18, -10, 1, 0),
	})
	local cells = {}
	for column = 1, 2 do
		local button = Kit.button("", colors.gold, 0, function()
			onClick((number - 1) * 2 + column)
		end, { font = "strong", size = 16 })
		button.Position = UDim2.new(0.18 + (column - 1) * 0.41, 0, 0, 2)
		button.Size = UDim2.new(0.41, -4, 1, -4)
		button.TextXAlignment = Enum.TextXAlignment.Left
		button.AutoButtonColor = false
		Kit.padding(8, 0).Parent = button
		cells[column] = {
			button = button,
			chip = markChip({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Parent = button }),
		}
	end
	local row = make("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 30),
		LayoutOrder = number,
		Parent = parent,
	}, { count, cells[1].button, cells[2].button })
	return { row = row, cells = cells }
end

function HudReview:buildReview()
	local L, handlers = self.layout, self.handlers
	local small = L.compact
	local parts = {}
	self.reviewParts = parts

	-- 1. Напарник: хто веде, хто дивиться і як це змінити.
	local faceSize = if small then 32 else 40
	parts.partnerFace = Animals.face(faceSize)
	parts.partnerTitle = Kit.label("bold", 16, colors.text, "", {
		Position = UDim2.fromOffset(faceSize + 10, if small then -3 else 0),
		Size = UDim2.new(1, -faceSize - 10, 0, 20),
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	parts.partnerNote = Kit.label("strong", if small then 14 else 15, colors.muted, "", {
		Position = UDim2.fromOffset(faceSize + 10, if small then 15 else 20),
		Size = UDim2.new(1, -faceSize - 10, 0, 20),
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	parts.partnerKeys = {}
	for index = 1, 2 do
		parts.partnerKeys[index] = Kit.button("", colors.card, 36, function()
			local name = self.partnerActions and self.partnerActions[index]
			if name then
				handlers[name]()
			end
		end, { size = if small then 13 else 15 })
	end
	parts.partnerRow = Kit.grid(2, 36, 8, parts.partnerKeys)
	parts.partner = Kit.column(6, {
		make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, faceSize) }, {
			parts.partnerFace.frame,
			parts.partnerTitle,
			parts.partnerNote,
		}),
		parts.partnerRow,
	}, { BackgroundColor3 = colors.ink, BackgroundTransparency = 0 })
	Kit.corner(8).Parent = parts.partner
	Kit.padding(8, 8).Parent = parts.partner

	-- 2. Тренер: сова, вимикач голосу і хмаринка з реплікою.
	local owlSize = if small then 44 else 64
	local keyHeight = if small then 22 else 26
	parts.owl = Animals.face(owlSize)
	parts.owl.show({ animal = "owl" }, "b")
	self:keepAlive(parts.owl, "review")
	parts.voiceKey = Kit.button("", colors.card, keyHeight, function()
		self.voice = not self.voice
		if not self.voice then
			handlers.voice(nil)
			self:showVoiceBars(false)
		end
		self:renderVoice()
	end, { size = 12 })
	parts.voiceKey.Position = UDim2.fromOffset(0, owlSize + 6)
	parts.voiceKey.Size = UDim2.fromOffset(owlSize, keyHeight)
	local side = make("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(owlSize, owlSize + 6 + keyHeight),
	}, { parts.owl.frame, parts.voiceKey })

	parts.head = Kit.label("bold", 16, colors.text, "Coach", {
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 22),
	})
	parts.mark = markChip()
	-- Чотири золоті смужки танцюють, поки тренера чути.
	parts.bars = {}
	for index = 1, 4 do
		parts.bars[index] = make("Frame", {
			BackgroundColor3 = colors.gold,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, (index - 1) * 6, 1, 0),
			Size = UDim2.fromOffset(3, 12),
		})
	end
	parts.voiceBars = make("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(21, 12),
		Visible = false,
	}, parts.bars)
	parts.line = Kit.paragraph(if small then 15 else 16, colors.text, "")
	parts.better = Kit.label("bold", 15, colors.text, "", {
		BackgroundColor3 = colors.ink,
		BackgroundTransparency = 0,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 28),
	})
	Kit.corner(6).Parent = parts.better
	Kit.padding(10, 0).Parent = parts.better
	parts.betterPlace = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 28) }, { parts.better })
	local bubble = Kit.column(6, {
		make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 22) }, {
			Kit.row(8, { parts.head, parts.mark.frame, parts.voiceBars }),
		}),
		parts.line,
		parts.betterPlace,
	}, {
		BackgroundColor3 = colors.card,
		BackgroundTransparency = 0,
		Position = UDim2.fromOffset(owlSize + 8, 0),
		Size = UDim2.new(1, -owlSize - 8, 0, 0),
	})
	Kit.corner(12).Parent = bubble
	Kit.padding(12, 10).Parent = bubble
	local coach = make("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	}, { side, bubble })

	-- 3. Поки тренер рахує: скільки ходів уже переглянуто.
	parts.progressFill = make("Frame", {
		BackgroundColor3 = colors.gold,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0, 1),
	}, { Kit.corner(5) })
	parts.progressText = Kit.label("bold", 18, colors.text, "", {
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	parts.wait = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 24) }, {
		make("Frame", {
			BackgroundColor3 = colors.ink,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromScale(0, 0.5),
			Size = UDim2.new(1, -80, 0, 10),
		}, { Kit.corner(5), parts.progressFill }),
		parts.progressText,
	})

	-- 4. Підсумок: скільки яких ходів зробила кожна сторона.
	local rowHeight = if small then 18 else 24
	local function row(caption)
		local size = if small then 14 else 16
		local left = Kit.label("bold", size, colors.text, "", { Size = UDim2.new(0, 52, 1, 0), TextXAlignment = CENTER })
		local right = Kit.label("bold", size, colors.text, "", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.new(0, 52, 1, 0),
			TextXAlignment = CENTER,
		})
		local name = Kit.label("strong", size - 1, colors.muted, caption, {
			Position = UDim2.fromOffset(52, 0),
			Size = UDim2.new(1, -104, 1, 0),
			TextXAlignment = CENTER,
		})
		local frame = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, rowHeight) }, { left, name, right })
		return frame, left, right
	end
	local header, white, black = row("")
	white.Text, black.Text = "White", "Black"
	local rows = { header }
	parts.counts = {}
	for _, mark in ipairs(Review.SUMMARY) do
		local frame, left, right = row(Review.MARKS[mark].name)
		parts.counts[mark] = { w = left, b = right }
		rows[#rows + 1] = frame
	end
	parts.table = Kit.column(0, rows, { BackgroundColor3 = colors.ink, BackgroundTransparency = 0 })
	Kit.corner(8).Parent = parts.table
	Kit.padding(8, if small then 6 else 8).Parent = parts.table
	parts.moments = Kit.button(if small then "Big moments" else "Show the big moments", colors.gold, if small then 44 else 52, function()
		self:reviewGo("moment")
	end, { size = if small then 15 else 18, color = colors.ink })
	parts.byMove = Kit.button(if small then "Move by move" else "Go move by move", colors.card, if small then 44 else 48, function()
		self:reviewGo("first")
	end, { size = if small then 14 else 16 })
	parts.summary = Kit.column(if small then 8 else 10, if small
		then { parts.table, Kit.grid(2, 44, 8, { parts.moments, parts.byMove }) }
		else { parts.table, parts.moments, parts.byMove })

	-- 5. Хід за ходом: у кого перевага, список ходів із позначками, кнопки кроків.
	parts.evalLabel = Kit.label("strong", 15, colors.muted, "", { Size = UDim2.new(1, -60, 0, 20) })
	parts.evalNumber = Kit.label("bold", 15, colors.text, "", {
		Size = UDim2.new(1, 0, 0, 20),
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	parts.evalFill = make("Frame", {
		BackgroundColor3 = colors.text,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0.5, 1),
	}, { Kit.corner(5) })
	parts.eval = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34) }, {
		parts.evalLabel,
		parts.evalNumber,
		make("Frame", {
			BackgroundColor3 = colors.ink,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, 24),
			Size = UDim2.new(1, 0, 0, 10),
		}, {
			Kit.corner(5),
			parts.evalFill,
			make("Frame", { -- позначка рівної позиції
				BackgroundColor3 = colors.gold,
				BorderSizePixel = 0,
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromScale(0.5, 0),
				Size = UDim2.new(0, 2, 1, 0),
				ZIndex = 2,
			}),
		}),
	})

	local function step(glyph, target)
		return Kit.button(glyph, colors.card, if small then 44 else 48, function()
			self:reviewGo(target)
		end, { size = 26 })
	end
	parts.steps = { step("«", "start"), step("‹", "back"), step("›", "forward") }
	parts.next = Kit.button(if small then "Next" else "Next big moment", colors.gold, if small then 44 else 52, function()
		self:reviewGo("moment")
	end, { size = if small then 15 else 18, color = colors.ink })
	if small then
		-- На телефоні для списку ходів місця немає: вистачає заголовка в хмаринці тренера.
		parts.moves = Kit.column(8, {
			parts.eval,
			Kit.grid(4, 44, 8, { parts.steps[1], parts.steps[2], parts.steps[3], parts.next }),
		})
	else
		parts.rowFrames, parts.listed = {}, nil
		parts.rows = Kit.column(0, {})
		parts.scroll = make("ScrollingFrame", {
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, 3),
			Size = UDim2.new(1, 0, 1, -6),
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollBarThickness = 5,
			ScrollBarImageColor3 = colors.muted,
		}, { parts.rows })
		parts.list = make("Frame", {
			BackgroundColor3 = colors.ink,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 96),
		}, { Kit.corner(8), parts.scroll })
		parts.moves = Kit.column(10, { parts.eval, parts.list, Kit.grid(3, 48, 8, parts.steps), parts.next })
	end

	local bottom = Kit.grid(2, if small then 44 else 48, 8, {
		Kit.button("Play again", colors.card, 48, function() handlers.rematch() end, { size = if small then 15 else 16 }),
		Kit.button(if small then "Leave" else "Leave the board", colors.card, 48, handlers.leave, { size = if small then 15 else 16 }),
	})
	self.review = self:window(
		{ parts.partner, coach, parts.wait, parts.summary, parts.moves, bottom },
		if small then 10 else L.pad,
		nil,
		if small then 8 else 10
	)
	self:renderVoice()
end

function HudReview:renderVoice()
	local key = self.reviewParts.voiceKey
	key.Text = if self.layout.compact then "Voice" elseif self.voice then "Voice on" else "Voice off"
	key.BackgroundColor3 = if self.voice then colors.card else colors.ink
	key.TextColor3 = if self.voice then colors.text else colors.muted
end

function HudReview:showVoiceBars(on)
	local parts = self.reviewParts
	parts.voiceBars.Visible = on
	if on then
		HudMotions.loop("voice", 0.8, function(t)
			for index, bar in ipairs(parts.bars) do
				local height = 4 + 8 * math.abs(math.sin((t / 0.8 + index * 0.23) * math.pi * 2))
				bar.Size = UDim2.fromOffset(3, height)
			end
		end)
	else
		HudMotions.stop("voice")
	end
end

-- Куди перейти в розборі: start, back, forward, first (перший хід), moment (найближча важлива мить)
-- або номер півходу. Хто лише дивиться, не гортає.
function HudReview:reviewGo(target)
	local review = self.view and self.view.review
	if not review or review.role == "watch" or not review.game.ready then
		return
	end
	local game, at = review.game, review.at
	local to = target
	if target == "start" then
		to = 0
	elseif target == "back" then
		to = math.max(0, at - 1)
	elseif target == "forward" then
		to = if at >= game.count then -1 else at + 1 -- після останнього ходу знову підсумок
	elseif target == "first" then
		to = math.min(1, game.count)
	elseif target == "moment" then
		to = Review.nextMoment(game.moments, at)
	end
	if to and to ~= at then
		self.handlers.reviewStep(to)
	end
end

-- Смужка напарника. review.partner: { name, userId, role = "" | solo | lead | watch, at } або nil,
-- якщо суперник — бот чи вже пішов. review.invite: me — кличуть мене, them — я покликав суперника.
function HudReview:renderPartner(view)
	local parts, review = self.reviewParts, view.review
	local partner = review.partner
	parts.partner.Visible = partner ~= nil
	if not partner then
		return
	end
	parts.partnerFace.show({ userId = partner.userId }, if view.side == "w" then "b" else "w")
	local name, role = partner.name, review.role
	local title, note, actions
	if role == "lead" then
		title, note = "You lead", name .. " is watching"
		actions = { { "Pass the lead", "reviewLead" }, { "Go solo", "reviewSolo" } }
	elseif role == "watch" then
		title, note = name .. " leads", "You are watching"
		actions = { { "Take the lead", "reviewLead" }, { "Go solo", "reviewSolo" } }
	elseif review.invite == "them" then
		title, note = "Invited " .. name .. "…", "You can start without them"
		actions = if partner.role == "" then {} else { { "Join them", "reviewJoin" } }
	elseif partner.role == "" then
		title, note = "On your own", name .. " is not in the review"
		actions = { { "Call them over", "reviewCall" } }
	else
		local where = if partner.at < 0 then " is at the summary"
			elseif partner.at == 0 then " is at the start"
			else " is on move " .. (partner.at + 1) // 2
		title, note = "On your own", name .. where
		actions = { { "Join them", "reviewJoin" } }
		if review.invite ~= "me" then
			actions[2] = { "Call them over", "reviewCall" }
		end
	end
	parts.partnerTitle.Text, parts.partnerNote.Text = title, note
	self.partnerActions = {}
	for index, button in ipairs(parts.partnerKeys) do
		local action = actions[index]
		button.Visible = action ~= nil
		if action then
			button.Text, self.partnerActions[index] = action[1], action[2]
		end
	end
	parts.partnerRow.Visible = #actions > 0
end

function HudReview:renderReviewMoves(game, at)
	local parts = self.reviewParts
	if not parts.list then
		return
	end
	local signature = table.concat(game.sans, " ") .. "|" .. table.concat(game.marks)
	if signature ~= parts.listed then
		parts.listed = signature
		for _, item in ipairs(parts.rowFrames) do
			item.row:Destroy()
		end
		parts.rowFrames = {}
		for number = 1, (game.count + 1) // 2 do
			parts.rowFrames[number] = moveRow(number, parts.rows, function(index)
				self:reviewGo(index)
			end)
		end
	end
	for number, item in ipairs(parts.rowFrames) do
		for column, cell in ipairs(item.cells) do
			local index = (number - 1) * 2 + column
			local san, current = game.sans[index], index == at
			cell.button.Visible = san ~= nil
			cell.button.Text = if san and string.sub(san, 1, 9) == "Betrayal:" then "Betrayal" else san or ""
			cell.button.BackgroundTransparency = if current then 0 else 1
			cell.button.TextColor3 = if current then colors.ink else colors.text
			cell.chip.show(game.marks[index])
		end
	end
	-- Поточний хід — другий рядок згори, щоб було видно і попередній, і наступний.
	parts.scroll.CanvasPosition = Vector2.new(0, math.max(0, ((at + 1) // 2 - 2) * 30))
end

-- Нова репліка: сова говорить, а якщо голос увімкнено і файл для репліки є — її чути.
function HudReview:coachSays(key, at, mark, ready)
	local parts = self.reviewParts
	local rest = if not ready then "thinking"
		elseif mark == "b" then "happy"
		elseif mark == "x" then "surprised"
		elseif mark == "m" then "sad"
		else "idle"
	local spoken = key .. ":" .. at
	if spoken == self.spokenLine then
		if not self.coachToken then
			parts.owl.set(rest)
		end
		return
	end
	self.spokenLine = spoken
	parts.owl.set(if ready then "talking" else "thinking")
	-- Сова ворушить дзьобом, доки звучить репліка; без голосу — приблизно стільки, скільки її читати.
	local seconds = if self.voice then self.handlers.voice(key) else nil
	self:showVoiceBars(seconds ~= nil)
	local token = {}
	self.coachToken = token
	task.delay(seconds or 2.2, function()
		if self.coachToken == token then
			self.coachToken = nil
			self.reviewParts.owl.set(rest)
			self:showVoiceBars(false)
		end
	end)
end

-- Розбір закрито: тренер замовкає.
function HudReview:quietCoach()
	if self.spokenLine then
		self.spokenLine, self.coachToken = nil, nil
		self.handlers.voice(nil)
		self:showVoiceBars(false)
	end
end

-- view.review: { role = solo | lead | watch, at = півхід (0 — початок, -1 — підсумок), progress = "6/14",
--   game — розбір із Review.read, winner = w | b | draw, partner, invite (див. renderPartner) }.
function HudReview:renderReview(view)
	local parts, review = self.reviewParts, view.review
	local game, at = review.game, review.at
	local ready, leading = game.ready, review.role ~= "watch"
	self:renderPartner(view)

	local key = Review.lineFor(game, at, review.winner)
	local onMove = ready and at >= 1
	local mark = if onMove then game.marks[at] else nil
	local better = if onMove then game.better[at] else nil
	parts.head.Text = if onMove then Review.title(at, game.sans[at] or "") else "Coach"
	parts.mark.show(mark)
	parts.line.Text = Review.LINES[key]
	parts.betterPlace.Visible = better ~= nil and better ~= "-"
	parts.better.Text = "Better: " .. (better or "")

	parts.wait.Visible, parts.summary.Visible, parts.moves.Visible = not ready, ready and at < 0, ready and at >= 0
	if not ready then
		local done, total = string.match(review.progress, "(%d+)/(%d+)")
		done, total = tonumber(done) or 0, tonumber(total) or 0
		parts.progressText.Text = done .. " / " .. total
		parts.progressFill.Size = UDim2.fromScale(if total > 0 then done / total else 0, 1)
	elseif at < 0 then
		-- На телефоні таблиця й смужка напарника разом не вміщаються.
		parts.table.Visible = not self.layout.compact or review.partner == nil
		for name, cells in pairs(parts.counts) do
			cells.w.Text, cells.b.Text = tostring(game.summary.w[name]), tostring(game.summary.b[name])
		end
		enable(parts.moments, leading and #game.moments > 0)
		enable(parts.byMove, leading and game.count > 0)
	else
		local label, number, share = Review.describe(game.evals[at] or 0)
		parts.evalLabel.Text, parts.evalNumber.Text = label, number
		parts.evalFill.Size = UDim2.fromScale(share, 1)
		self:renderReviewMoves(game, at)
		enable(parts.steps[1], leading and at > 0)
		enable(parts.steps[2], leading and at > 0)
		enable(parts.steps[3], leading)
		enable(parts.next, leading and Review.nextMoment(game.moments, at) ~= nil)
	end
	self:coachSays(key, at, mark, ready)
end

return HudReview
