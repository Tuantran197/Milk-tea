--!strict
-- Nút mua (buy pad): ô vuông trên lô, chủ lô bước lên để mua máy hoặc công trình.
-- Chỉ hiện những món đã mở khóa (món yêu cầu đã mua) mà chưa mua. Ô xanh = đủ tiền, đỏ = chưa đủ.
-- Máy đã mua thì ô đó thành ô NÂNG CẤP (viền cam) cho tới cấp tối đa.
-- Mọi kiểm tra tiền đều ở server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Builds = require(ReplicatedStorage.Shared.Config.Builds)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Format = require(ReplicatedStorage.Shared.Format)
local Machines = require(ReplicatedStorage.Shared.Config.Machines)
local PlotsConfig = require(ReplicatedStorage.Shared.Config.Plots)
local Purchases = require(ReplicatedStorage.Shared.Config.Purchases)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local IncomeService = require(script.Parent.IncomeService)
local TycoonService = require(script.Parent.TycoonService)

local BuyPadService = {}

local PAD_SIZE = Vector3.new(5, 0.4, 5)
local AFFORDABLE_COLOR = Color3.fromRGB(70, 220, 110)
local TOO_EXPENSIVE_COLOR = Color3.fromRGB(235, 80, 80)
local UPGRADE_COLOR = Color3.fromRGB(255, 170, 40)
-- Không báo "chưa đủ tiền" liên tục khi đứng trên ô
local NOT_ENOUGH_COOLDOWN = 2
-- Sau khi mua/nâng cấp, ô đó nghỉ một chút: một bước chân chạm ô nhiều lần (mỗi bàn chân một lần)
-- không được tính thành nhiều lần mua
local PAD_COOLDOWN = 1.2

type Pad = {
	purchase: Purchases.Purchase,
	part: Part,
	label: TextLabel,
	gui: BillboardGui,
	upgradeRing: Part,
	cooldownUntil: number,
}

local padsByPlot: { [TycoonService.Plot]: { Pad } } = {}
local busy: { [Player]: boolean } = {}
local lastNotEnough: { [Player]: number } = {}

-- Vị trí ô mua theo tọa độ lô: máy thì đặt trước chỗ máy, công trình đọc từ Config/Builds
local function padPosition(purchase: Purchases.Purchase): Vector3?
	if purchase.kind == "machine" then
		for index, machine in Machines.List do
			if machine.id == purchase.id then
				local x = PlotsConfig.MachineSlotsX[index]
				return Vector3.new(x, 0, PlotsConfig.Conveyor.Z + 9)
			end
		end
		return nil
	end
	for _, build in Builds do
		if build.id == purchase.id then
			return Vector3.new(build.padX, 0, build.padZ)
		end
	end
	return nil
end

local function createPad(plot: TycoonService.Plot, purchase: Purchases.Purchase, folder: Folder): Pad?
	local position = padPosition(purchase)
	if not position then
		warn(`[BuyPadService] Không có vị trí nút mua cho "{purchase.id}"`)
		return nil
	end

	local part = Instance.new("Part")
	part.Name = "Buy_" .. purchase.id
	part.Anchored = true
	part.CanCollide = false
	part.Size = PAD_SIZE
	part.CFrame = plot.parts.origin * CFrame.new(position + Vector3.new(0, PAD_SIZE.Y / 2, 0))
	part.Material = Enum.Material.Neon
	part.Color = AFFORDABLE_COLOR

	local gui = Instance.new("BillboardGui")
	gui.Name = "PriceGui"
	gui.Size = UDim2.fromOffset(220, 60)
	gui.StudsOffset = Vector3.new(0, 3, 0)
	gui.MaxDistance = 60
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Text = ""
	label.Parent = gui
	gui.Parent = part

	-- Viền cam quanh ô khi ô đang là ô nâng cấp
	local ring = Instance.new("Part")
	ring.Name = "UpgradeRing"
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.Size = PAD_SIZE + Vector3.new(1, -0.1, 1)
	ring.CFrame = part.CFrame * CFrame.new(0, -0.05, 0)
	ring.Material = Enum.Material.Neon
	ring.Color = UPGRADE_COLOR
	ring.Transparency = 1
	ring.Parent = part

	part.Parent = folder
	return {
		purchase = purchase,
		part = part,
		label = label,
		gui = gui,
		upgradeRing = ring,
		cooldownUntil = 0,
	}
end

local function setVisible(pad: Pad, visible: boolean, upgrade: boolean)
	pad.part.Transparency = if visible then 0.15 else 1
	pad.part.CanTouch = visible
	pad.gui.Enabled = visible
	pad.upgradeRing.Transparency = if visible and upgrade then 0.2 else 1
end

-- Ô này đang bán gì: "buy" (mua), "upgrade" (nâng cấp) hoặc nil (ẩn). Kèm giá.
local function padState(plot: TycoonService.Plot, purchase: Purchases.Purchase): (string?, number, number)
	local owner = plot.owner
	if not owner then
		return nil, 0, 0
	end
	if TycoonService.isActive(plot, purchase.id) then
		local machine = Machines.get(purchase.id)
		-- Chỉ nâng cấp máy người chơi sở hữu thật (không tính máy bật sẵn bằng cờ debug)
		if not machine or not IncomeService.hasMachine(owner, machine) then
			return nil, 0, 0
		end
		local level = DataService.getLevel(owner, purchase.id)
		if level >= Economy.MaxMachineLevel then
			return nil, 0, level
		end
		return "upgrade", Economy.upgradeCost(machine, level), level
	end
	local unlocked = purchase.requires == nil or TycoonService.isActive(plot, purchase.requires)
	if not unlocked or purchase.price <= 0 then
		return nil, 0, 0
	end
	return "buy", purchase.price, 0
end

-- Cập nhật ô nào hiện, màu xanh/đỏ theo số tiền của chủ lô
function BuyPadService.refresh(plot: TycoonService.Plot)
	local pads = padsByPlot[plot]
	if not pads then
		return
	end
	local owner = plot.owner
	local money = if owner then DataService.getMoney(owner) else 0
	for _, pad in pads do
		local purchase = pad.purchase
		local state, price, level = padState(plot, purchase)
		setVisible(pad, state ~= nil, state == "upgrade")
		if state then
			pad.part.Color = if money >= price then AFFORDABLE_COLOR else TOO_EXPENSIVE_COLOR
			local text = if state == "upgrade"
				then `Nâng cấp {purchase.displayName}\nCấp {level} → {level + 1}: {Format.money(price)}`
				else `{purchase.displayName}\n{Format.money(price)}`
			if pad.label.Text ~= text then
				pad.label.Text = text
			end
		end
	end
end

local function tryBuy(plot: TycoonService.Plot, player: Player, pad: Pad)
	if busy[player] or os.clock() < pad.cooldownUntil then
		return
	end
	local purchase = pad.purchase
	local state, price, level = padState(plot, purchase)
	if not state then
		return
	end
	busy[player] = true

	if DataService.trySpend(player, price) then
		pad.cooldownUntil = os.clock() + PAD_COOLDOWN
		if state == "upgrade" then
			DataService.setLevel(player, purchase.id, level + 1)
			TycoonService.refreshMachine(plot, purchase.id)
			Remotes.get("Notify")
				:FireClient(player, `{purchase.displayName} lên cấp {level + 1}!`, "success")
		else
			DataService.give(player, purchase.id)
			TycoonService.activate(plot, purchase.id)
			Remotes.get("Notify"):FireClient(player, `Đã mua {purchase.displayName}!`, "success")
		end
		BuyPadService.refresh(plot)
	else
		local now = os.clock()
		if now - (lastNotEnough[player] or 0) >= NOT_ENOUGH_COOLDOWN then
			lastNotEnough[player] = now
			local missing = price - DataService.getMoney(player)
			Remotes.get("Notify")
				:FireClient(player, `Chưa đủ tiền! Cần thêm {Format.money(missing)}`, "error")
		end
	end

	busy[player] = nil
end

-- Tạo các ô mua cho một lô (gọi một lần khi dựng lô)
function BuyPadService.setupPlot(plot: TycoonService.Plot)
	local folder = Instance.new("Folder")
	folder.Name = "BuyPads"
	folder.Parent = plot.parts.model

	local pads: { Pad } = {}
	for _, purchase in Purchases.List do
		-- Máy miễn phí (xe đẩy) vẫn cần ô để nâng cấp
		if purchase.price > 0 or purchase.kind == "machine" then
			local pad = createPad(plot, purchase, folder)
			if pad then
				table.insert(pads, pad)
				pad.part.Touched:Connect(function(hit)
					local character = hit.Parent
					local player = character and Players:GetPlayerFromCharacter(character)
					if player and player == plot.owner then
						tryBuy(plot, player, pad)
					end
				end)
			end
		end
	end
	padsByPlot[plot] = pads
	BuyPadService.refresh(plot)
end

function BuyPadService.init(getPlot: (Player) -> TycoonService.Plot?)
	-- Đổi màu ô khi tiền thay đổi (xanh khi đủ tiền)
	DataService.onMoneyChanged(function(player)
		local plot = getPlot(player)
		if plot then
			BuyPadService.refresh(plot)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
		lastNotEnough[player] = nil
	end)
end

return BuyPadService
