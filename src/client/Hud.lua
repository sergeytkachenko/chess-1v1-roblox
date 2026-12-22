-- Інтерфейс партії: картки гравців з годинниками, запис ходів, кнопки, вікна перетворення й результату.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local PieceBuilder = require(ReplicatedStorage.Shared.PieceBuilder)

local Hud = {}
Hud.__index = Hud

local INK = Color3.fromRGB(33, 27, 24)
local PANEL = Color3.fromRGB(48, 39, 34)
local CARD = Color3.fromRGB(66, 54, 46)
local TEXT = Color3.fromRGB(246, 238, 224)
local MUTED = Color3.fromRGB(190, 174, 156)
local GOLD = Color3.fromRGB(226, 180, 90)
local RED = Color3.fromRGB(188, 72, 60)
local GREEN = Color3.fromRGB(84, 150, 92)
local PURPLE = Color3.fromRGB(134, 72, 184)

local REGULAR, BOLD = Enum.Font.BuilderSansMedium, Enum.Font.BuilderSansBold

local function make(class, properties, children)
	local instance = Instance.new(class)
	for name, value in pairs(properties) do
		if name ~= "Parent" then
			instance[name] = value
		end
	end
	for _, child in ipairs(children or {}) do
		child.Parent = instance
	end
	instance.Parent = properties.Parent
	return instance
end

local function corner(radius)
	return make("UICorner", { CornerRadius = UDim.new(0, radius) })
end

local function padding(x, y)
	return make("UIPadding", {
		PaddingLeft = UDim.new(0, x),
		PaddingRight = UDim.new(0, x),
		PaddingTop = UDim.new(0, y),
		PaddingBottom = UDim.new(0, y),
	})
end

local function list(direction, gap, align)
	return make("UIListLayout", {
		FillDirection = direction,
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = align or Enum.HorizontalAlignment.Left,
	})
end

local function text(properties)
	local defaults = {
		BackgroundTransparency = 1,
		Font = REGULAR,
		TextSize = 18,
		TextColor3 = TEXT,
		TextXAlignment = Enum.TextXAlignment.Left,
	}
	for name, value in pairs(properties) do
		defaults[name] = value
	end
	return make("TextLabel", defaults)
end

local function button(caption, color, order, onClick)
	local instance = make("TextButton", {
		BackgroundColor3 = color,
		AutoButtonColor = true,
		Font = BOLD,
		TextSize = 17,
		TextColor3 = TEXT,
		Text = caption,
		Size = UDim2.new(1, 0, 0, 40),
		LayoutOrder = order,
	}, { corner(8) })
	instance.Activated:Connect(onClick)
	return instance
end

local function playerCard(order)
	local dot = make("Frame", {
		Size = UDim2.fromOffset(20, 20),
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 0.5, 0),
	}, { corner(10), make("UIStroke", { Color = MUTED, Thickness = 1.5 }) })
	local name = text({
		Font = BOLD,
		Position = UDim2.fromOffset(42, 0),
		Size = UDim2.new(1, -126, 1, 0),
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = "",
	})
	local clock = text({
		Font = BOLD,
		TextSize = 24,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 0),
		Size = UDim2.new(0, 72, 1, 0),
		Text = "",
	})
	local outline = make("UIStroke", { Color = GOLD, Thickness = 2, Enabled = false })
	local frame = make("Frame", {
		BackgroundColor3 = CARD,
		Size = UDim2.new(1, 0, 0, 46),
		LayoutOrder = order,
	}, { corner(8), dot, name, clock, outline })
	return { frame = frame, dot = dot, name = name, clock = clock, outline = outline }
end

-- handlers: bot(level), leave(), resign(), draw(), rematch(), camera(), betray()
function Hud.new(handlers)
	local self = setmetatable({ handlers = handlers }, Hud)
	local scale = make("UIScale", {})

	self.gui = make("ScreenGui", {
		Name = "ChessHud",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})

	-- Бічна панель -------------------------------------------------------
	self.opponent = playerCard(1)
	self.me = playerCard(5)
	self.status = text({
		Font = BOLD,
		TextSize = 20,
		TextColor3 = GOLD,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 30),
		LayoutOrder = 2,
		Text = "",
	})
	-- Пояснення режиму «Зрадник» перед партією.
	self.hint = text({
		TextSize = 17,
		TextColor3 = MUTED,
		TextWrapped = true,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 3,
		Visible = false,
		Text = "",
	})
	self.movesText = text({
		TextSize = 17,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		LineHeight = 1.15,
		Text = "",
	})
	self.moves = make("ScrollingFrame", {
		BackgroundColor3 = INK,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 150),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = MUTED,
		LayoutOrder = 4,
	}, { corner(8), padding(10, 8), self.movesText })

	self.botMenu = make("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 6,
	}, {
		list(Enum.FillDirection.Vertical, 8),
		text({
			Text = "Друг може сісти навпроти. Або обери бота:",
			TextWrapped = true,
			TextColor3 = MUTED,
			Size = UDim2.new(1, 0, 0, 42),
			LayoutOrder = 0,
		}),
		button("Легкий бот", GREEN, 1, function() handlers.bot("easy") end),
		button("Середній бот", Color3.fromRGB(176, 128, 52), 2, function() handlers.bot("medium") end),
		button("Складний бот", RED, 3, function() handlers.bot("hard") end),
	})

	self.betrayButton = button("", CARD, 7, handlers.betray)
	self.drawButton = button("Запропонувати нічию", CARD, 8, handlers.draw)
	self.resignButton = button("Здатися", CARD, 9, function() self:askResign() end)
	self.leaveButton = button("Встати з-за дошки", CARD, 10, handlers.leave)
	self.cameraButton = button("Змінити камеру", CARD, 11, handlers.camera)

	self.panel = make("Frame", {
		BackgroundColor3 = PANEL,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(264, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
		Parent = self.gui,
	}, {
		corner(12),
		padding(12, 12),
		list(Enum.FillDirection.Vertical, 8),
		scale,
		self.opponent.frame,
		self.status,
		self.hint,
		self.moves,
		self.me.frame,
		self.botMenu,
		self.betrayButton,
		self.drawButton,
		self.resignButton,
		self.leaveButton,
		self.cameraButton,
	})

	-- Результат -----------------------------------------------------------
	self.resultTitle = text({
		Font = BOLD,
		TextSize = 30,
		TextColor3 = GOLD,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 38),
		LayoutOrder = 1,
		Text = "",
	})
	self.resultText = text({
		TextXAlignment = Enum.TextXAlignment.Center,
		TextWrapped = true,
		Size = UDim2.new(1, 0, 0, 44),
		LayoutOrder = 2,
		Text = "",
	})
	self.result = make("Frame", {
		BackgroundColor3 = PANEL,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 12),
		Size = UDim2.fromOffset(380, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
		Parent = self.gui,
	}, {
		corner(12),
		padding(16, 14),
		list(Enum.FillDirection.Vertical, 8),
		scale:Clone(),
		make("UIStroke", { Color = GOLD, Thickness = 2 }),
		self.resultTitle,
		self.resultText,
		button("Зіграти ще раз", GREEN, 3, handlers.rematch),
	})

	-- Перетворення пішака --------------------------------------------------
	self.promotionRow = make("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 120),
		LayoutOrder = 2,
	}, { list(Enum.FillDirection.Horizontal, 10, Enum.HorizontalAlignment.Center) })
	self.promotion = make("Frame", {
		BackgroundColor3 = PANEL,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(440, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
		Parent = self.gui,
	}, {
		corner(12),
		padding(14, 12),
		list(Enum.FillDirection.Vertical, 10),
		scale:Clone(),
		make("UIStroke", { Color = GOLD, Thickness = 2 }),
		text({
			Font = BOLD,
			TextSize = 20,
			Text = "На кого перетворити пішака?",
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.new(1, 0, 0, 26),
			LayoutOrder = 1,
		}),
		self.promotionRow,
	})

	-- Коротке повідомлення --------------------------------------------------
	self.toast = text({
		BackgroundColor3 = INK,
		BackgroundTransparency = 1,
		TextTransparency = 1,
		Font = BOLD,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -24),
		AutomaticSize = Enum.AutomaticSize.XY,
		Text = "",
		Parent = self.gui,
	})
	corner(8).Parent = self.toast
	padding(18, 10).Parent = self.toast

	self:followScreenSize()
	return self
end

-- На телефоні панель зменшується разом з висотою екрана.
function Hud:followScreenSize()
	local camera = workspace.CurrentCamera
	local function update()
		local factor = math.clamp(camera.ViewportSize.Y / 760, 0.5, 1.3)
		for _, frame in ipairs({ self.panel, self.result, self.promotion }) do
			frame:FindFirstChildOfClass("UIScale").Scale = factor
		end
	end
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
	update()
end

function Hud:askResign()
	if self.confirming then
		self.confirming = nil
		self.resignButton.Text = "Здатися"
		self.resignButton.BackgroundColor3 = CARD
		self.handlers.resign()
		return
	end
	local token = {}
	self.confirming = token
	self.resignButton.Text = "Точно здатися?"
	self.resignButton.BackgroundColor3 = RED
	task.delay(3, function()
		if self.confirming == token then
			self.confirming = nil
			self.resignButton.Text = "Здатися"
			self.resignButton.BackgroundColor3 = CARD
		end
	end)
end

function Hud:showToast(message)
	local token = {}
	self.toastToken = token
	self.toast.Text = message
	self.toast.TextTransparency = 0
	self.toast.BackgroundTransparency = 0.1
	task.delay(3, function()
		if self.toastToken == token then
			TweenService:Create(self.toast, TweenInfo.new(0.4), { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
		end
	end)
end

-- Вибір фігури для пішака кольору color; callback отримує тип фігури.
function Hud:askPromotion(color, callback)
	for _, child in ipairs(self.promotionRow:GetChildren()) do
		if child:IsA("GuiButton") then
			child:Destroy()
		end
	end
	for order, choice in ipairs({ { 5, "Ферзь" }, { 4, "Тура" }, { 3, "Слон" }, { 2, "Кінь" } }) do
		local camera = Instance.new("Camera")
		camera.FieldOfView = 40
		camera.CFrame = CFrame.lookAt(Vector3.new(-4, 5.2, -8.4), Vector3.new(0, 2.7, 0))
		local model = PieceBuilder.create(choice[1] * color)
		local viewport = make("ViewportFrame", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 1, -28),
			CurrentCamera = camera,
			Ambient = Color3.fromRGB(170, 165, 160),
			LightColor = Color3.new(1, 1, 1),
		}, { camera, model })
		local option = button("", CARD, order, function()
			self.promotion.Visible = false
			callback(choice[1])
		end)
		option.Size = UDim2.new(0, 95, 1, 0)
		viewport.Parent = option
		text({
			Font = BOLD,
			TextSize = 16,
			Text = choice[2],
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.new(0, 0, 1, -28),
			Size = UDim2.new(1, 0, 0, 24),
			Parent = option,
		})
		option.Parent = self.promotionRow
	end
	self.promotion.Visible = true
end

function Hud:hidePromotion()
	self.promotion.Visible = false
end

local function numberMoves(moves)
	local lines = {}
	for i, san in ipairs(string.split(moves, " ")) do
		if i % 2 == 1 then
			lines[#lines + 1] = (i + 1) // 2 .. ". " .. san
		else
			lines[#lines] ..= "   " .. san
		end
	end
	return table.concat(lines, "\n")
end

-- view: nil, якщо гравець не за дошкою, інакше
-- { phase, side, names = {w, b}, turn, status, hint, moves, title, result, drawOffered, drawPending,
--   betrayal = { text, ready } або nil }
function Hud:render(view)
	self.panel.Visible = view ~= nil
	self.result.Visible = view ~= nil and view.phase == "over"
	if not view then
		self.promotion.Visible = false
		return
	end

	local playing = view.phase == "playing"
	local rival = if view.side == "w" then "b" else "w"
	for side, card in pairs({ [view.side] = self.me, [rival] = self.opponent }) do
		local name = view.names[side]
		card.name.Text = if name == "" then "Вільне місце" else name
		card.name.TextColor3 = if name == "" then MUTED else TEXT
		card.dot.BackgroundColor3 = if side == "w" then Color3.fromRGB(250, 243, 228) else Color3.fromRGB(24, 22, 26)
		card.outline.Enabled = playing and view.turn == side
	end

	self.status.Text = view.status
	self.hint.Visible = view.hint ~= nil
	self.hint.Text = view.hint or ""
	self.moves.Visible = playing or view.phase == "over"
	local moves = if view.moves == "" then "Ходів ще немає" else numberMoves(view.moves)
	if moves ~= self.movesText.Text then
		self.movesText.Text = moves
		self.movesText.TextColor3 = if view.moves == "" then MUTED else TEXT
		task.defer(function()
			self.moves.CanvasPosition = Vector2.new(0, math.max(0, self.moves.AbsoluteCanvasSize.Y))
		end)
	end

	self.botMenu.Visible = view.phase == "waiting"
	self.betrayButton.Visible = view.betrayal ~= nil
	if view.betrayal then
		self.betrayButton.Text = view.betrayal.text
		self.betrayButton.Active = view.betrayal.ready
		self.betrayButton.AutoButtonColor = view.betrayal.ready
		self.betrayButton.BackgroundColor3 = if view.betrayal.ready then PURPLE else CARD
		self.betrayButton.TextColor3 = if view.betrayal.ready then TEXT else MUTED
	end
	self.drawButton.Visible = playing
	self.drawButton.Text = if view.drawOffered
		then "Прийняти нічию"
		elseif view.drawPending then "Нічию запропоновано"
		else "Запропонувати нічию"
	self.drawButton.BackgroundColor3 = if view.drawOffered then GREEN else CARD
	self.resignButton.Visible = playing
	self.leaveButton.Visible = not playing
	self.resultTitle.Text = view.title
	self.resultText.Text = view.result
end

function Hud:setStatus(message)
	self.status.Text = message
end

local function formatClock(seconds)
	if seconds < 0 then
		return ""
	elseif seconds < 10 then
		return string.format("%.1f", seconds)
	end
	local whole = math.floor(seconds)
	return string.format("%d:%02d", whole // 60, whole % 60)
end

-- Секунди для себе й суперника; від'ємне число — партія без годинника.
function Hud:setClocks(mine, theirs)
	for card, seconds in pairs({ [self.me] = mine, [self.opponent] = theirs }) do
		card.clock.Text = formatClock(seconds)
		card.clock.TextColor3 = if seconds >= 0 and seconds < 30 then Color3.fromRGB(240, 110, 90) else TEXT
	end
end

return Hud
