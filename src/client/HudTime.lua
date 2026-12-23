local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Kit = require(script.Parent:WaitForChild("HudKit"))

local HudTime = {}

local colors = Kit.colors
local CENTER = Enum.TextXAlignment.Center

local function paint(key, chosen)
	key.BackgroundColor3 = if chosen then colors.gold else colors.card
	key.TextColor3 = if chosen then colors.ink else colors.text
end

local function stepped(value, by)
	if math.abs(by) == 1 then
		return value + by
	end
	return if by > 0 then (value // by + 1) * by else (math.ceil(value / -by) - 1) * -by
end

function HudTime:chosenTime()
	local source = self.view or self.time
	return source.limit, source.increment
end

function HudTime:timeKey(height, size)
	local key = Kit.button("", colors.card, height, function()
		self:openTime("list")
	end, { size = size })
	self.timeKeys[#self.timeKeys + 1] = key
	return key
end

function HudTime:buildTimeList(height, style)
	local small = self.layout.compact
	local cells = {}
	self.presets = {}
	for order, time in ipairs(Config.TIMES) do
		local key = Kit.button(Config.timeName(time.limit, time.increment), colors.card, height, function()
			self:pickTime(time.limit, time.increment)
		end, style)
		cells[order] = key
		self.presets[order] = { key = key, limit = time.limit, increment = time.increment }
	end
	self.customKey = Kit.button("Custom", colors.card, height, function()
		self:openTime("custom")
	end, style)
	cells[#cells + 1] = self.customKey
	self.timeList = self:window({
		Kit.label("title", if small then 28 else 36, colors.gold, "Choose the time"),
		Kit.grid(3, height, 8, cells),
		Kit.paragraph(if small then 14 else 16, colors.muted, "3 + 2 means 3 minutes each, plus 2 seconds for every move."),
		Kit.button("Back", colors.card, height, function()
			self:closeTime()
		end),
	}, self.layout.pad)
end

function HudTime:buildCustomTime(height, style)
	local small = self.layout.compact
	self.steppers = {}
	local function stepper(caption, field, low, high)
		local value = Kit.label("bold", if small then 22 else 28, colors.gold, "", { TextXAlignment = CENTER })
		local keys = {}
		local function step(by)
			local key = Kit.button((if by > 0 then "+" else "−") .. math.abs(by), colors.card, height, function()
				self.draft[field] = math.clamp(stepped(self.draft[field], by), low, high)
				self:renderTime()
			end, style)
			key.Name = field .. by
			keys[by] = key
			return key
		end
		self.steppers[field] = { value = value, keys = keys, low = low, high = high }
		return Kit.column(4, {
			Kit.label("strong", if small then 15 else 17, colors.muted, caption, { TextXAlignment = CENTER }),
			Kit.grid(5, height, 4, { step(-5), step(-1), value, step(1), step(5) }),
		})
	end
	self.confirmTime = Kit.button("", colors.gold, 48, function()
		self:pickTime(self.draft.minutes * 60, self.draft.increment)
	end, { color = colors.ink })
	self.timeCustom = self:window({
		Kit.label("title", if small then 28 else 36, colors.gold, "Custom time"),
		stepper("Minutes for each player", "minutes", 1, Config.MAX_CLOCK_MINUTES),
		stepper("Extra seconds per move", "increment", 0, Config.MAX_CLOCK_INCREMENT),
		self.confirmTime,
		Kit.button("Back", colors.card, height, function()
			self:openTime("list")
		end),
	}, self.layout.pad)
end

function HudTime:buildTime()
	local small = self.layout.compact
	local height, style = if small then 44 else 48, { size = if small then 14 else 17 }
	self:buildTimeList(height, style)
	self:buildCustomTime(height, style)
end

function HudTime:openTime(step)
	local limit, increment = self:chosenTime()
	if step == "custom" then
		self.draft = if limit > 0
			then { minutes = limit // 60, increment = increment }
			else { minutes = Config.CLOCK_SECONDS // 60, increment = Config.CLOCK_INCREMENT }
	end
	self.timing, self.timingPhase = step, self.view and self.view.phase
	self:render(self.view)
end

function HudTime:closeTime()
	self.timing = nil
	self:render(self.view)
end

function HudTime:pickTime(limit, increment)
	if self.view then
		self.handlers.time(limit, increment)
	else
		self.time = { limit = limit, increment = increment }
	end
	self:closeTime()
end

function HudTime:timeWindow(phase)
	if not self.timing or phase ~= self.timingPhase then
		self.timing = nil
		return nil
	end
	local window = if self.timing == "custom" then self.timeCustom else self.timeList
	local place = if phase then self.waiting else self.home
	window.AnchorPoint, window.Position = place.AnchorPoint, self.rests[place]
	self.rests[window] = window.Position
	return window
end

function HudTime:renderTime()
	local limit, increment = self:chosenTime()
	local name = Config.timeName(limit, increment)
	for _, key in ipairs(self.timeKeys) do
		key.Text = if limit == 0 then name else "Time: " .. name
	end
	local popular = false
	for _, preset in ipairs(self.presets) do
		local chosen = preset.limit == limit and preset.increment == increment
		paint(preset.key, chosen)
		popular = popular or chosen
	end
	paint(self.customKey, not popular)

	for field, stepper in pairs(self.steppers) do
		local value = self.draft[field]
		stepper.value.Text = tostring(value)
		for by, key in pairs(stepper.keys) do
			local stuck = value == (if by < 0 then stepper.low else stepper.high)
			key.TextColor3 = if stuck then colors.muted else colors.text
		end
	end
	self.confirmTime.Text = "Set " .. Config.timeName(self.draft.minutes * 60, self.draft.increment)
end

return HudTime
