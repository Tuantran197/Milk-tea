--!strict
-- Client tuần 1: chỉ hiện thông báo ngắn (nhận lô, server đầy).
-- Tuần 2 thay bằng HudController với số tiền, tiền mỗi giây.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "Toast"
screenGui.ResetOnSpawn = false
screenGui.Parent = playerGui

local label = Instance.new("TextLabel")
label.AnchorPoint = Vector2.new(0.5, 0)
label.Position = UDim2.new(0.5, 0, 0, -80)
label.Size = UDim2.fromOffset(420, 56)
label.BackgroundColor3 = Color3.fromRGB(255, 150, 180)
label.TextColor3 = Color3.new(1, 1, 1)
label.Font = Enum.Font.FredokaOne
label.TextScaled = true
label.Text = ""
label.Parent = screenGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 14)
corner.Parent = label

local padding = Instance.new("UIPadding")
padding.PaddingLeft = UDim.new(0, 12)
padding.PaddingRight = UDim.new(0, 12)
padding.Parent = label

local SHOWN = UDim2.new(0.5, 0, 0, 24)
local HIDDEN = UDim2.new(0.5, 0, 0, -80)
local tweenInfo = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local toastId = 0

local function showToast(message: string)
	toastId += 1
	local myId = toastId
	label.Text = message
	TweenService:Create(label, tweenInfo, { Position = SHOWN }):Play()
	task.delay(3, function()
		if toastId == myId then
			TweenService:Create(label, tweenInfo, { Position = HIDDEN }):Play()
		end
	end)
end

Remotes.get("PlotAssigned").OnClientEvent:Connect(function(plotIndex: number)
	showToast(`Chào mừng! Bạn nhận lô số {plotIndex}`)
end)

Remotes.get("Notify").OnClientEvent:Connect(function(message: string)
	showToast(message)
end)
