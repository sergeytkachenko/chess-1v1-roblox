-- Камера гравця за дошкою: під кутом, згори або вільна.
-- У режимі "flat" дошку показує Board2D, а камера стоїть згори за нею.

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")

local CameraRig = {}

local MODES = { "angle", "top", "free" }
local PITCH = { angle = math.rad(57), flat = math.rad(89.9), top = math.rad(89.9) }
local FIELD_OF_VIEW = 50
local BOARD_HALF = 18.5 -- половина дошки разом з рамкою

local origin, side
local mode = 1
local flat = false
local reserved = 0 -- скільки пікселів праворуч займають вікна гри
local SHAKE_TIME = 0.35
local SHAKE_ANGLE = math.rad(0.7)
local steady -- де була б камера без тремтіння
local shakeLeft = 0
local closeUp -- { cframe, left }: на що дивимося зблизька і скільки ще секунд
local saved -- звичайний кут огляду, щоб повернути його після гри

function CameraRig.mode()
	return if flat then "flat" else MODES[mode]
end

-- Відстань, з якої вся дошка вміщається в екран будь-якої форми, ліворуч від вікон гри.
local function targetCFrame(camera)
	local pitch = PITCH[CameraRig.mode()]
	local viewport = camera.ViewportSize
	local tanV = math.tan(math.rad(FIELD_OF_VIEW) / 2)
	local height = math.max(viewport.Y, 1)
	local tanH = tanV * math.max(viewport.X - reserved, height / 2) / height
	local near = BOARD_HALF * math.cos(pitch) -- ближній край дошки ближче до камери, ніж центр
	local distance = math.max(BOARD_HALF / tanH + near, BOARD_HALF * math.sin(pitch) / tanV + near) * 1.04

	local base = origin * CFrame.Angles(0, if side == "w" then 0 else math.pi, 0)
	local eye = base * Vector3.new(0, math.sin(pitch) * distance, math.cos(pitch) * distance)
	-- Зсув камери праворуч ставить ближній край дошки посередині вільного місця.
	local shift = reserved / height * tanV * (distance - near)
	return CFrame.lookAt(eye, base.Position, base.LookVector) * CFrame.new(shift, 0, 0)
end

local function release(camera)
	if saved then
		camera.CameraType = Enum.CameraType.Custom
		camera.FieldOfView = saved
		saved, steady = nil, nil
	end
end

RunService:BindToRenderStep("ChessCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local camera = workspace.CurrentCamera
	if not origin or CameraRig.mode() == "free" then
		release(camera)
		return
	end
	if not saved then
		saved = camera.FieldOfView
	end
	camera.CameraType = Enum.CameraType.Scriptable
	local alpha = 1 - math.exp(-7 * dt)
	if closeUp then
		closeUp.left -= dt
		closeUp = if closeUp.left > 0 then closeUp else nil
	end
	steady = (steady or camera.CFrame):Lerp(if closeUp then closeUp.cframe else targetCFrame(camera), alpha)
	shakeLeft = math.max(0, shakeLeft - dt)
	local swing = SHAKE_ANGLE * (shakeLeft / SHAKE_TIME) ^ 2
	camera.CFrame = steady
		* CFrame.Angles(math.sin(shakeLeft * 75) * swing, math.sin(shakeLeft * 58) * swing, 0)
	camera.FieldOfView += (FIELD_OF_VIEW - camera.FieldOfView) * alpha
end)

function CameraRig.focus(boardOrigin, playerSide)
	origin, side, closeUp = boardOrigin, playerSide, nil
end

function CameraRig.clear()
	origin, side, closeUp = nil, nil, nil
	mode = 1 -- плоску дошку гравець вибрав надовго, а камеру — на одну партію
end

function CameraRig.reserveRight(pixels)
	reserved = pixels
end

-- Легке тремтіння. Хто ввімкнув у Roblox «Reduce Motion», його не бачить.
function CameraRig.shake()
	if not GuiService.ReducedMotionEnabled then
		shakeLeft = SHAKE_TIME
	end
end

-- Показує фігуру зблизька з боку гравця. Вільну камеру й «Reduce Motion» не чіпаємо.
function CameraRig.closeUp(position, seconds)
	if not origin or CameraRig.mode() == "free" or GuiService.ReducedMotionEnabled then
		return
	end
	local behind = CFrame.Angles(0, if side == "w" then 0 else math.pi, 0)
	local eye = position + behind * Vector3.new(0, 12, 15)
	closeUp = { cframe = CFrame.lookAt(eye, position + Vector3.yAxis * 2), left = seconds }
end

function CameraRig.nextMode()
	if flat then
		flat = false
	else
		mode = mode % #MODES + 1
	end
	return CameraRig.mode()
end

function CameraRig.toggleFlat()
	flat = not flat
	return CameraRig.mode()
end

return CameraRig
