--!strict
-- HUD góc trên bên trái: số tiền và tiền mỗi giây.
-- Server ghi số tiền vào thuộc tính "Money" và "IncomePerSecond" của người chơi; HUD chỉ đọc.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Format = require(ReplicatedStorage.Shared.Format)

local HudController = {}

local function makeLabel(name: string, parent: Instance, size: UDim2, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Size = size
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.5
	label.Text = ""
	label.Parent = parent
	return label
end

function HudController.init(player: Player, playerGui: PlayerGui)
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "Hud"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = playerGui

	local panel = Instance.new("Frame")
	panel.Name = "MoneyPanel"
	panel.Position = UDim2.fromOffset(16, 16)
	panel.Size = UDim2.fromOffset(240, 84)
	panel.BackgroundColor3 = Color3.fromRGB(120, 70, 50)
	panel.BackgroundTransparency = 0.15
	panel.Parent = screenGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 16)
	corner.Parent = panel

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 14)
	padding.PaddingRight = UDim.new(0, 14)
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 8)
	padding.Parent = panel

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = panel

	local moneyLabel = makeLabel("Money", panel, UDim2.fromScale(1, 0.62), Color3.fromRGB(255, 230, 120))
	moneyLabel.LayoutOrder = 1
	local incomeLabel = makeLabel("Income", panel, UDim2.fromScale(1, 0.38), Color3.new(1, 1, 1))
	incomeLabel.LayoutOrder = 2

	-- Số hiển thị chạy dần tới số thật cho mượt
	local shown = 0
	local target = 0

	local function readMoney()
		local value = player:GetAttribute("Money")
		target = if type(value) == "number" then value else 0
	end
	local function readIncome()
		local value = player:GetAttribute("IncomePerSecond")
		local income = if type(value) == "number" then value else 0
		local text = `+{Format.money(income)}/giây`
		-- Nhân viên tăng tốc còn hiệu lực: hiện đồng hồ đếm ngược
		local boostUntil = player:GetAttribute("SpeedBoostUntil")
		if type(boostUntil) == "number" then
			local left = math.floor(boostUntil - workspace:GetServerTimeNow())
			if left > 0 then
				text ..= string.format("  ⚡%d:%02d", left // 60, left % 60)
			end
		end
		incomeLabel.Text = text
	end

	player:GetAttributeChangedSignal("Money"):Connect(readMoney)
	player:GetAttributeChangedSignal("IncomePerSecond"):Connect(readIncome)
	readMoney()
	readIncome()
	shown = target

	-- Đồng hồ tăng tốc chạy mỗi giây
	task.spawn(function()
		while true do
			task.wait(1)
			readIncome()
		end
	end)

	RunService.RenderStepped:Connect(function(dt)
		if shown ~= target then
			-- Đuổi theo 15% khoảng cách mỗi khung hình (60 fps), gần thì nhảy luôn
			shown += (target - shown) * math.min(1, dt * 9)
			if math.abs(target - shown) < 1 then
				shown = target
			end
		end
		moneyLabel.Text = Format.money(shown)
	end)
end

return HudController
