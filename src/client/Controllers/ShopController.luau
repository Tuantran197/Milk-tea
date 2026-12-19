--!strict
-- Cửa hàng Robux: nút mở dưới nút Rebirth, bảng liệt kê Game Pass và Developer Product.
-- Client chỉ mở hộp mua của Roblox; server lo giao hàng (ShopService, PassService).

local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Products = require(ReplicatedStorage.Shared.Config.Products)

local ShopController = {}

local PASS_COLOR = Color3.fromRGB(255, 150, 180)
local PRODUCT_COLOR = Color3.fromRGB(80, 180, 255)
local DISABLED_COLOR = Color3.fromRGB(130, 130, 140)
local OWNED_COLOR = Color3.fromRGB(60, 190, 100)

local function round(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function makeText(
	parent: Instance,
	text: string,
	size: UDim2,
	position: UDim2,
	font: Enum.Font
): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = size
	label.Position = position
	label.Font = font
	label.TextScaled = true
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = text
	label.Parent = parent
	return label
end

-- Giá thật từ Roblox nếu đã có ID, không thì dùng giá đề xuất
local function fetchPrice(id: number, infoType: Enum.InfoType, fallback: number, onPrice: (number) -> ())
	onPrice(fallback)
	if id == 0 then
		return
	end
	task.spawn(function()
		local ok, info = pcall(function()
			return MarketplaceService:GetProductInfo(id, infoType)
		end)
		if ok and type(info) == "table" and type(info.PriceInRobux) == "number" then
			onPrice(info.PriceInRobux)
		end
	end)
end

function ShopController.init(player: Player, playerGui: PlayerGui)
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "Shop"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = playerGui

	local openButton = Instance.new("TextButton")
	openButton.Name = "OpenButton"
	openButton.Position = UDim2.fromOffset(16, 160)
	openButton.Size = UDim2.fromOffset(240, 44)
	openButton.BackgroundColor3 = Color3.fromRGB(40, 170, 90)
	openButton.Font = Enum.Font.FredokaOne
	openButton.TextScaled = true
	openButton.TextColor3 = Color3.new(1, 1, 1)
	openButton.Text = "🛒 Cửa hàng"
	openButton.Parent = screenGui
	round(openButton, 12)

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(540, 460)
	panel.BackgroundColor3 = Color3.fromRGB(120, 70, 50)
	panel.Visible = false
	panel.Parent = screenGui
	round(panel, 18)

	makeText(panel, "Cửa hàng", UDim2.new(1, -80, 0, 40), UDim2.fromOffset(20, 10), Enum.Font.FredokaOne)

	local close = Instance.new("TextButton")
	close.Position = UDim2.new(1, -54, 0, 10)
	close.Size = UDim2.fromOffset(40, 40)
	close.BackgroundColor3 = Color3.fromRGB(225, 70, 70)
	close.Font = Enum.Font.FredokaOne
	close.TextScaled = true
	close.TextColor3 = Color3.new(1, 1, 1)
	close.Text = "X"
	close.Parent = panel
	round(close, 10)

	local list = Instance.new("ScrollingFrame")
	list.Position = UDim2.fromOffset(14, 60)
	list.Size = UDim2.new(1, -28, 1, -74)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 8
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = panel

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	local order = 0
	local function addRow(name: string, description: string): TextButton
		order += 1
		local row = Instance.new("Frame")
		row.LayoutOrder = order
		row.Size = UDim2.new(1, -12, 0, 74)
		row.BackgroundColor3 = Color3.fromRGB(90, 50, 35)
		row.Parent = list
		round(row, 12)

		makeText(row, name, UDim2.new(1, -170, 0, 30), UDim2.fromOffset(12, 6), Enum.Font.FredokaOne)
		local desc =
			makeText(row, description, UDim2.new(1, -170, 0, 30), UDim2.fromOffset(12, 38), Enum.Font.Gotham)
		desc.TextColor3 = Color3.fromRGB(235, 225, 215)

		local buy = Instance.new("TextButton")
		buy.AnchorPoint = Vector2.new(1, 0.5)
		buy.Position = UDim2.new(1, -10, 0.5, 0)
		buy.Size = UDim2.fromOffset(140, 50)
		buy.Font = Enum.Font.FredokaOne
		buy.TextScaled = true
		buy.TextColor3 = Color3.new(1, 1, 1)
		buy.Parent = row
		round(buy, 10)
		return buy
	end

	-- Game Pass: mua một lần, dùng mãi
	for _, pass in Products.GamePasses do
		local button = addRow(pass.displayName, pass.description)
		local price = pass.priceHint
		local attribute = "Pass_" .. pass.key

		local function refresh()
			if player:GetAttribute(attribute) == true then
				button.Text = "Đã có"
				button.BackgroundColor3 = OWNED_COLOR
			elseif pass.id == 0 then
				button.Text = "Sắp có"
				button.BackgroundColor3 = DISABLED_COLOR
			else
				button.Text = `R$ {price}`
				button.BackgroundColor3 = PASS_COLOR
			end
		end
		fetchPrice(pass.id, Enum.InfoType.GamePass, pass.priceHint, function(value)
			price = value
			refresh()
		end)
		player:GetAttributeChangedSignal(attribute):Connect(refresh)

		button.Activated:Connect(function()
			if pass.id ~= 0 and player:GetAttribute(attribute) ~= true then
				MarketplaceService:PromptGamePassPurchase(player, pass.id)
			end
		end)
	end

	-- Developer Product: mua nhiều lần
	for _, product in Products.DevProducts do
		local button = addRow(product.displayName, product.description)
		fetchPrice(product.id, Enum.InfoType.Product, product.priceHint, function(value)
			if product.id == 0 then
				button.Text = "Sắp có"
				button.BackgroundColor3 = DISABLED_COLOR
			else
				button.Text = `R$ {value}`
				button.BackgroundColor3 = PRODUCT_COLOR
			end
		end)
		button.Activated:Connect(function()
			if product.id ~= 0 then
				MarketplaceService:PromptProductPurchase(player, product.id)
			end
		end)
	end

	openButton.Activated:Connect(function()
		panel.Visible = not panel.Visible
	end)
	close.Activated:Connect(function()
		panel.Visible = false
	end)
end

return ShopController
