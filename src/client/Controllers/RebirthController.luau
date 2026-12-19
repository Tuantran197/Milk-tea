--!strict
-- Nút Rebirth dưới bảng tiền và hộp hỏi xác nhận.
-- Client chỉ gửi yêu cầu; server tự kiểm tra đủ tiền hay chưa.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Format = require(ReplicatedStorage.Shared.Format)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local RebirthController = {}

local READY_COLOR = Color3.fromRGB(160, 90, 230)
local LOCKED_COLOR = Color3.fromRGB(110, 100, 120)

local function round(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function makeButton(name: string, text: string, color: Color3): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.BackgroundColor3 = color
	button.Font = Enum.Font.FredokaOne
	button.TextScaled = true
	button.TextColor3 = Color3.new(1, 1, 1)
	button.Text = text
	button.AutoButtonColor = true
	round(button, 12)
	return button
end

local function formatMultiplier(value: number): string
	-- 1.5 -> "x1.5", 2 -> "x2"
	local text = string.format("%.1f", value)
	text = string.gsub(text, "%.0$", "")
	return "x" .. text
end

function RebirthController.init(player: Player, playerGui: PlayerGui)
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "Rebirth"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = playerGui

	local openButton = makeButton("OpenButton", "", LOCKED_COLOR)
	openButton.Position = UDim2.fromOffset(16, 108)
	openButton.Size = UDim2.fromOffset(240, 44)
	openButton.Parent = screenGui

	-- Hộp xác nhận giữa màn hình
	local dialog = Instance.new("Frame")
	dialog.Name = "Confirm"
	dialog.AnchorPoint = Vector2.new(0.5, 0.5)
	dialog.Position = UDim2.fromScale(0.5, 0.5)
	dialog.Size = UDim2.fromOffset(420, 220)
	dialog.BackgroundColor3 = Color3.fromRGB(60, 40, 80)
	dialog.Visible = false
	dialog.Parent = screenGui
	round(dialog, 18)

	local message = Instance.new("TextLabel")
	message.Position = UDim2.fromOffset(20, 16)
	message.Size = UDim2.new(1, -40, 0, 120)
	message.BackgroundTransparency = 1
	message.Font = Enum.Font.FredokaOne
	message.TextScaled = true
	message.TextWrapped = true
	message.TextColor3 = Color3.new(1, 1, 1)
	message.Parent = dialog

	local yes = makeButton("Yes", "Rebirth!", READY_COLOR)
	yes.Position = UDim2.new(0, 20, 1, -64)
	yes.Size = UDim2.new(0.5, -30, 0, 48)
	yes.Parent = dialog

	local no = makeButton("No", "Để sau", Color3.fromRGB(120, 120, 130))
	no.Position = UDim2.new(0.5, 10, 1, -64)
	no.Size = UDim2.new(0.5, -30, 0, 48)
	no.Parent = dialog

	local function numberAttribute(name: string, default: number): number
		local value = player:GetAttribute(name)
		return if type(value) == "number" then value else default
	end

	local function currentMultipliers(): (number, number)
		local rebirths = numberAttribute("Rebirths", 0)
		return Economy.rebirthMultiplier(rebirths), Economy.rebirthMultiplier(rebirths + 1)
	end

	local function refresh()
		local money = numberAttribute("Money", 0)
		local now, nextValue = currentMultipliers()
		if money >= Economy.RebirthCost then
			openButton.BackgroundColor3 = READY_COLOR
			openButton.Text = `Rebirth! {formatMultiplier(now)} → {formatMultiplier(nextValue)}`
		else
			openButton.BackgroundColor3 = LOCKED_COLOR
			openButton.Text = `Rebirth: {Format.money(money)} / {Format.money(Economy.RebirthCost)}`
		end
	end

	openButton.Activated:Connect(function()
		local money = numberAttribute("Money", 0)
		local now, nextValue = currentMultipliers()
		if money < Economy.RebirthCost then
			message.Text =
				`Cần {Format.money(Economy.RebirthCost)} để rebirth.\nRebirth xóa quán và tiền, đổi lại thu nhập {formatMultiplier(
					nextValue
				)} vĩnh viễn.`
			yes.Visible = false
		else
			message.Text =
				`Rebirth sẽ xóa toàn bộ tiền và máy, quay về xe đẩy.\nĐổi lại thu nhập tăng từ {formatMultiplier(
					now
				)} lên {formatMultiplier(nextValue)} vĩnh viễn.`
			yes.Visible = true
		end
		dialog.Visible = true
	end)

	yes.Activated:Connect(function()
		dialog.Visible = false
		Remotes.get("RequestRebirth"):FireServer()
	end)

	no.Activated:Connect(function()
		dialog.Visible = false
	end)

	player:GetAttributeChangedSignal("Money"):Connect(refresh)
	player:GetAttributeChangedSignal("Rebirths"):Connect(refresh)
	refresh()
end

return RebirthController
