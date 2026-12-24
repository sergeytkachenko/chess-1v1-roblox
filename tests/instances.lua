-- Підставне дерево об'єктів Roblox для tests/client.lua. Доповнює tests/stubs.lua.

local function newSignal()
	local callbacks = {}
	local signal = {}
	function signal:Connect(callback) callbacks[#callbacks + 1] = callback end
	function signal:Fire(...)
		for _, callback in ipairs(callbacks) do callback(...) end
	end
	return signal
end

-- Відкладені виклики чекають на FLUSH(), як у Roblox до кінця кадру.
local deferred = {}
task.defer = function(callback) deferred[#deferred + 1] = callback end
local function FLUSH()
	while #deferred > 0 do
		table.remove(deferred, 1)()
	end
end

-- Дії із затримкою чекають на LATER(секунди), від найближчої до найдальшої.
local delayed = {}
task.delay = function(seconds, callback, ...) delayed[#delayed + 1] = { seconds, callback, { ... } } end
local function LATER(limit)
	local ready = {}
	for i = #delayed, 1, -1 do
		if delayed[i][1] <= limit then
			table.insert(ready, 1, table.remove(delayed, i))
		end
	end
	table.sort(ready, function(a, b) return a[1] < b[1] end)
	for _, item in ipairs(ready) do item[2](table.unpack(item[3])) end
end

local methods = {}
local newInstance
local instanceMeta = {
	__index = function(self, key)
		if methods[key] then return methods[key] end
		local value = rawget(self, "properties")[key]
		if value ~= nil then return value end
		for _, child in ipairs(rawget(self, "children")) do
			if child.Name == key then return child end
		end
		return STUB
	end,
	__newindex = function(self, key, value)
		local properties = rawget(self, "properties")
		if key == "Parent" then
			local old = properties.Parent
			if old then
				table.remove(old.children, table.find(old.children, self))
			end
			if value and value ~= STUB then
				table.insert(value.children, self)
			else
				value = nil
			end
		end
		properties[key] = value
	end,
}
function newInstance(class, name, parent)
	local self = setmetatable({
		class = class,
		children = {},
		attributes = {},
		signals = {},
		properties = {
			Name = name or class,
			AbsoluteCanvasSize = { X = 0, Y = 0 },
			AbsoluteSize = { X = 1280, Y = 720 },
			AbsolutePosition = { X = 0, Y = 0 },
			Activated = newSignal(),
			AttributeChanged = newSignal(),
			ChildAdded = newSignal(),
		},
	}, instanceMeta)
	self.Parent = parent
	return self
end
function methods:IsA(class) return self.class == class or (class == "GuiButton" and self.class == "TextButton") end
function methods:GetChildren() return table.clone(self.children) end
function methods:GetDescendants()
	local list = {}
	for _, child in ipairs(self.children) do
		list[#list + 1] = child
		for _, item in ipairs(child:GetDescendants()) do list[#list + 1] = item end
	end
	return list
end
function methods:FindFirstChild(name)
	for _, child in ipairs(self.children) do
		if child.Name == name then return child end
	end
	return nil
end
methods.WaitForChild = methods.FindFirstChild
function methods:FindFirstChildOfClass(class)
	for _, child in ipairs(self.children) do
		if child.class == class then return child end
	end
	return nil
end
function methods:ClearAllChildren()
	for _, child in ipairs(self:GetChildren()) do child.Parent = nil end
end
function methods:Destroy() self.Parent = nil end
function methods:Clone()
	local copy = newInstance(self.class, self.Name)
	for key, value in pairs(self.properties) do
		if key ~= "Parent" and key ~= "Activated" then copy.properties[key] = value end
	end
	for _, child in ipairs(self.children) do child:Clone().Parent = copy end
	return copy
end
function methods:SetAttribute(name, value)
	if self.attributes[name] ~= value then
		self.attributes[name] = value
		self.AttributeChanged:Fire(name)
	end
end
function methods:GetAttribute(name) return self.attributes[name] end
function methods:GetPropertyChangedSignal(name)
	local signals = rawget(self, "signals")
	signals[name] = signals[name] or newSignal()
	return signals[name]
end

local Instance = { new = function(class) return newInstance(class) end }
local UDim = STUB
local UDim2 = {
	new = STUB,
	fromOffset = STUB,
	fromScale = function(x, y)
		return { X = { Scale = x, Offset = 0 }, Y = { Scale = y, Offset = 0 } }
	end,
}
local Enum = setmetatable({
	UserInputType = { MouseButton1 = "mouse", MouseMovement = "movement", Touch = "touch" },
}, { __index = function() return STUB end })

local LOCAL_PLAYER = newInstance("Player", "Я")
LOCAL_PLAYER.UserId, LOCAL_PLAYER.DisplayName, LOCAL_PLAYER.Character = 1, "Я", false
newInstance("PlayerGui", "PlayerGui", LOCAL_PLAYER)

local REMOTES = newInstance("Folder", "Remotes")
for _, name in ipairs({ "Action", "Toast", "Traitor", "Coach" }) do
	newInstance("RemoteEvent", name, REMOTES).OnClientEvent = newSignal()
	rawset(REMOTES, name, REMOTES:FindFirstChild(name))
end
local Shared = newInstance("Folder", "Shared")
local ReplicatedStorage = newInstance("ReplicatedStorage")
REMOTES.Parent, Shared.Parent = ReplicatedStorage, ReplicatedStorage

local USER_INPUT = { InputBegan = newSignal(), InputChanged = newSignal(), InputEnded = newSignal() }
local HEARTBEAT = newSignal()
local GUI_SERVICE = { ReducedMotionEnabled = false }
RunService.Heartbeat = HEARTBEAT

local WORKSPACE_CHILDREN = newInstance("Workspace", "Workspace")
local workspace = WORKSPACE_CHILDREN
workspace.GetServerTimeNow = function() return CLOCK.now end
workspace.CurrentCamera = newInstance("Camera")
workspace.CurrentCamera.ViewportSize = { X = 1280, Y = 720 }
local boardsFolder = newInstance("Folder", "Boards", workspace)

local PRELOADED = {}
local game = {
	GetService = function(_, name)
		if name == "RunService" then return RunService end
		if name == "GuiService" then return GUI_SERVICE end
		if name == "LocalizationService" then return { RobloxLocaleId = "en-us" } end
		if name == "UserInputService" then return USER_INPUT end
		if name == "ContentProvider" then
			return {
				PreloadAsync = function(_, items)
					for _, item in ipairs(items) do
						PRELOADED[#PRELOADED + 1] = if type(item) == "table" then item.SoundId else item
					end
				end,
			}
		end
		if name == "ReplicatedStorage" then return ReplicatedStorage end
		if name == "Players" then return { LocalPlayer = LOCAL_PLAYER } end
		return STUB
	end,
}
