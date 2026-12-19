--!strict
-- Thông báo ngắn trượt xuống từ giữa trên màn hình (nhận lô, mua thành công, chưa đủ tiền...)

local TweenService = game:GetService("TweenService")

local ToastController = {}

local COLORS = {
	info = Color3.fromRGB(255, 150, 180),
	success = Color3.fromRGB(60, 190, 100),
	error = Color3.fromRGB(225, 70, 70),
}

local SHOWN = UDim2.new(0.5, 0, 0, 24)
local HIDDEN = UDim2.new(0.5, 0, 0, -80)
local tweenInfo = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local label: TextLabel? = nil
local toastId = 0

function ToastController.init(playerGui: PlayerGui)
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "Toast"
	screenGui.ResetOnSpawn = false
	screenGui.DisplayOrder = 10
	screenGui.Parent = playerGui

	local newLabel = Instance.new("TextLabel")
	newLabel.AnchorPoint = Vector2.new(0.5, 0)
	newLabel.Position = HIDDEN
	newLabel.Size = UDim2.fromOffset(420, 56)
	newLabel.BackgroundColor3 = COLORS.info
	newLabel.TextColor3 = Color3.new(1, 1, 1)
	newLabel.Font = Enum.Font.FredokaOne
	newLabel.TextScaled = true
	newLabel.Text = ""
	newLabel.Parent = screenGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = newLabel

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = newLabel

	label = newLabel
end

function ToastController.show(message: string, kind: string?)
	local current = label
	if not current then
		return
	end
	toastId += 1
	local myId = toastId
	current.Text = message
	current.BackgroundColor3 = COLORS[kind or "info"] or COLORS.info
	TweenService:Create(current, tweenInfo, { Position = SHOWN }):Play()
	task.delay(3, function()
		if toastId == myId then
			TweenService:Create(current, tweenInfo, { Position = HIDDEN }):Play()
		end
	end)
end

return ToastController
