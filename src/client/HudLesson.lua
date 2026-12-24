local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Phrases = require(ReplicatedStorage.Shared.Phrases)
local Animals = require(script.Parent:WaitForChild("Animals"))
local HudMotions = require(script.Parent:WaitForChild("HudMotions"))
local Kit = require(script.Parent:WaitForChild("HudKit"))

local HudLesson = {}

local colors, make = Kit.colors, Kit.make
local SPEECH = "rbxasset://fonts/families/SourceSansPro.json"
local SPEECH_RATIO = 1.26
local READING_SECONDS = 2.2

local function speechText(size, weight)
	return Kit.paragraph(size, colors.text, "", {
		FontFace = Font.new(SPEECH, weight),
		TextSize = math.round(size * SPEECH_RATIO),
	})
end

function HudLesson:lessonKey(height)
	return Kit.button("Learn with the coach", colors.green, height, function()
		self.handlers.learn()
	end, { size = if self.layout.compact then 16 else 18, color = colors.white })
end

function HudLesson:buildLesson()
	local small, handlers = self.layout.compact, self.handlers
	local owlSize = if small then 44 else 60
	local keyHeight = if small then 26 else 28
	local parts = {}
	self.lessonParts, self.lessonHeard, self.lessonToken = parts, nil, nil

	parts.owl = Animals.face(owlSize)
	parts.owl.show({ animal = "owl" }, "b")
	self:keepAlive(parts.owl, "match")
	parts.voiceKey = Kit.button("", colors.card, keyHeight, function()
		self.voice = not self.voice
		if not self.voice then
			handlers.teach(nil)
			self:showLessonBars(false)
		end
		self:renderLessonKeys()
	end, { size = 12 })
	parts.languageKey = Kit.button("", colors.card, keyHeight, function()
		handlers.language()
	end, { size = 13 })
	for index, key in ipairs({ parts.voiceKey, parts.languageKey }) do
		key.Position = UDim2.fromOffset(0, owlSize + 6 + (index - 1) * (keyHeight + 6))
		key.Size = UDim2.fromOffset(owlSize, keyHeight)
	end
	local side = make("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(owlSize, owlSize + 2 * (keyHeight + 6)),
	}, { parts.owl.frame, parts.voiceKey, parts.languageKey })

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
	parts.line = speechText(if small then 15 else 17, Enum.FontWeight.Regular)
	parts.better = speechText(if small then 15 else 17, Enum.FontWeight.Bold)
	parts.better.TextColor3 = colors.gold
	local bubble = Kit.column(4, {
		make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 20) }, {
			Kit.row(8, {
				Kit.label("bold", 15, colors.muted, "Coach", {
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(0, 20),
				}),
				parts.voiceBars,
			}),
		}),
		parts.line,
		parts.better,
	}, {
		BackgroundColor3 = colors.ink,
		BackgroundTransparency = 0,
		Position = UDim2.fromOffset(owlSize + 8, 0),
		Size = UDim2.new(1, -owlSize - 8, 0, 0),
	})
	Kit.corner(12).Parent = bubble
	Kit.padding(if small then 10 else 12, 8).Parent = bubble

	self.lesson = make("Frame", {
		BackgroundColor3 = colors.panel,
		BackgroundTransparency = if small then 0 else 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
	}, { side, bubble })
	if small then
		Kit.corner(12).Parent = self.lesson
		Kit.padding(8, 8).Parent = self.lesson
	end
end

function HudLesson:renderLessonKeys()
	local key = self.lessonParts.voiceKey
	key.Text = if self.layout.compact then "Voice" elseif self.voice then "Voice on" else "Voice off"
	key.BackgroundColor3 = if self.voice then colors.card else colors.ink
	key.TextColor3 = if self.voice then colors.text else colors.muted
end

function HudLesson:showLessonBars(on)
	local parts = self.lessonParts
	parts.voiceBars.Visible = on
	if on then
		HudMotions.loop("lesson", 0.8, function(t)
			for index, bar in ipairs(parts.bars) do
				local height = 4 + 8 * math.abs(math.sin((t / 0.8 + index * 0.23) * math.pi * 2))
				bar.Size = UDim2.fromOffset(3, height)
			end
		end)
	else
		HudMotions.stop("lesson")
	end
end

function HudLesson:renderLesson(view)
	local lesson = view.lesson
	self.lesson.Visible = lesson ~= nil
	if not lesson then
		return
	end
	local parts = self.lessonParts
	self:renderLessonKeys()
	parts.languageKey.Text = Phrases.LABELS[lesson.language]
	parts.line.Text = if lesson.topic then Phrases.LINES[lesson.language][lesson.topic][lesson.variant] else "…"
	parts.better.Visible = lesson.better ~= ""
	parts.better.Text = Phrases.BETTER[lesson.language] .. lesson.better
	if lesson.topic then
		self:teach(lesson)
	end
end

function HudLesson:teach(lesson)
	local heard = lesson.key .. ":" .. lesson.language
	if heard == self.lessonHeard then
		return
	end
	self.lessonHeard = heard
	local again = heard == self.lessonSaid
	self.lessonSaid = heard
	local owl, rest = self.lessonParts.owl, Phrases.FACES[lesson.topic]
	if again then
		owl.set(rest)
		return
	end
	owl.set("talking")
	local seconds = if self.voice then self.handlers.teach(lesson.language, lesson.topic, lesson.variant) else nil
	self:showLessonBars(seconds ~= nil)
	local token = {}
	self.lessonToken = token
	task.delay(seconds or READING_SECONDS, function()
		if self.lessonToken == token then
			self.lessonToken = nil
			owl.set(rest)
			self:showLessonBars(false)
		end
	end)
end

function HudLesson:sayGoodbye(lesson)
	self:showToast(Phrases.LINES[lesson.language][lesson.topic][lesson.variant])
	if self.voice then
		self.handlers.teach(lesson.language, lesson.topic, lesson.variant)
	end
end

return HudLesson
