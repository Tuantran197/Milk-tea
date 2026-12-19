--!strict
-- Máy pha (dropper), băng chuyền và quầy thu tiền.
--
-- Mỗi máy đang chạy cứ dropInterval giây lại thả 1 ly lên băng chuyền.
-- Băng chuyền đẩy ly tới quầy thu tiền; ly chạm quầy thì cộng tiền cho chủ lô.
-- Giá trị ly chỉ nằm ở server (bảng cupValues), client không sửa được.
--
-- Ly tới quầy thì tiền dồn vào ô thu tiền vàng cạnh quầy; chủ lô bước lên để lấy
-- (có Game Pass "Tự động thu tiền" thì tiền vào thẳng ví).
-- Nút mua (BuyPadService) gọi TycoonService.activate sau khi đã trừ tiền.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Builds = require(ReplicatedStorage.Shared.Config.Builds)
local Format = require(ReplicatedStorage.Shared.Format)
local Machines = require(ReplicatedStorage.Shared.Config.Machines)
local PlotsConfig = require(ReplicatedStorage.Shared.Config.Plots)
local DataService = require(script.Parent.DataService)
local IncomeService = require(script.Parent.IncomeService)
local PassService = require(script.Parent.PassService)
local PlotBuilder = require(script.Parent.PlotBuilder)

export type Plot = {
	index: number,
	parts: PlotBuilder.PlotParts,
	owner: Player?,
	-- Tăng mỗi lần lô đổi chủ, để vòng lặp dropper cũ tự dừng
	session: number,
	activeMachines: { [string]: Model },
	activeBuilds: { [string]: Model },
	cupCount: number,
	cupsFolder: Folder,
	-- Tiền đang chờ ở ô thu tiền (chủ lô bước lên để lấy, hoặc tự vào ví nếu có pass)
	bank: number,
	bankLabel: TextLabel,
	collectPad: BasePart,
}

local TycoonService = {}

-- Giá trị của từng ly đang trên băng chuyền (khóa yếu: ly bị xóa thì tự dọn)
local cupValues: { [BasePart]: number } = setmetatable({}, { __mode = "k" }) :: any
-- Ly thuộc lô nào
local cupPlots: { [BasePart]: Plot } = setmetatable({}, { __mode = "k" }) :: any

local function slotIndexOf(machineId: string): number?
	for index, machine in Machines.List do
		if machine.id == machineId then
			return index
		end
	end
	return nil
end

-- Máy tạm bằng Part, dùng khi chưa có mô hình thật trong ServerStorage/MachineModels
local function buildPlaceholderMachine(machine: Machines.Machine): Model
	local model = Instance.new("Model")
	model.Name = machine.id

	local conveyor = PlotsConfig.Conveyor
	local offsetZ = PlotsConfig.MachineOffsetZ
	local bodyHeight = conveyor.Height + 5

	local body = Instance.new("Part")
	body.Name = "Body"
	body.Anchored = true
	body.Size = Vector3.new(5, bodyHeight, 4)
	body.CFrame = CFrame.new(0, bodyHeight / 2, offsetZ)
	body.Color = machine.color
	body.Material = Enum.Material.SmoothPlastic
	body.Parent = model

	-- Cần vòi vươn ra trên băng chuyền
	local armLength = math.abs(offsetZ) + 0.5
	local arm = Instance.new("Part")
	arm.Name = "Arm"
	arm.Anchored = true
	arm.CanCollide = false
	arm.Size = Vector3.new(1.5, 1, armLength)
	arm.CFrame = CFrame.new(0, bodyHeight - 0.5, offsetZ / 2)
	arm.Color = Color3.fromRGB(230, 230, 235)
	arm.Material = Enum.Material.Metal
	arm.Parent = model

	-- Điểm thả ly: ngay trên mặt băng chuyền
	local dropPoint = Instance.new("Part")
	dropPoint.Name = "DropPoint"
	dropPoint.Anchored = true
	dropPoint.CanCollide = false
	dropPoint.CanQuery = false
	dropPoint.CanTouch = false
	dropPoint.Transparency = 1
	dropPoint.Size = Vector3.new(1, 1, 1)
	dropPoint.CFrame = CFrame.new(0, conveyor.Height + 2, 0)
	dropPoint.Parent = model

	local gui = Instance.new("BillboardGui")
	gui.Name = "InfoGui"
	gui.Size = UDim2.fromOffset(220, 50)
	gui.StudsOffset = Vector3.new(0, bodyHeight / 2 + 2, 0)
	gui.MaxDistance = 80
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Name = "Label"
	label.Text = machine.displayName
	label.Parent = gui
	gui.Parent = body

	-- Gốc của máy = điểm trên nền lô, ngay dưới tâm băng chuyền
	model.WorldPivot = CFrame.identity

	return model
end

-- Mô hình thật (nếu có) đặt trong ServerStorage/MachineModels/<id>, phải có Part "DropPoint"
-- và Pivot đặt trên mặt nền, ngay dưới tâm băng chuyền.
local function createMachineModel(machine: Machines.Machine): Model
	local library = ServerStorage:FindFirstChild("MachineModels")
	local template = library and library:FindFirstChild(machine.id)
	if template and template:IsA("Model") and template:FindFirstChild("DropPoint", true) then
		return template:Clone()
	end
	return buildPlaceholderMachine(machine)
end

-- Thu nhập $/giây thực của một máy (cấp máy, rebirth, pass 2x Tiền; chưa tính tăng tốc)
local function machineIncome(plot: Plot, machine: Machines.Machine): number
	local owner = plot.owner
	if not owner then
		return 0
	end
	return IncomeService.machinePerSecond(owner, machine)
end

local function speedOf(plot: Plot): number
	local owner = plot.owner
	return if owner then IncomeService.speedMultiplier(owner) else 1
end

local function updateBankLabel(plot: Plot)
	plot.bankLabel.Text = `Thu tiền\n{Format.money(plot.bank)}`
end

local function spawnCup(plot: Plot, machine: Machines.Machine, dropPoint: BasePart)
	if plot.cupCount >= PlotsConfig.MaxCupsPerPlot then
		return
	end

	local cup = Instance.new("Part")
	cup.Name = "Cup"
	cup.Shape = Enum.PartType.Cylinder
	-- Trụ của Roblox nằm theo trục X, xoay 90 độ để ly đứng thẳng
	cup.Size = Vector3.new(1.6, 1.2, 1.2)
	cup.CFrame = CFrame.new(dropPoint.Position) * CFrame.Angles(0, 0, math.pi / 2)
	cup.Color = machine.color
	cup.Material = Enum.Material.SmoothPlastic
	cup.CanQuery = false
	cup.CustomPhysicalProperties = PhysicalProperties.new(0.7, 1, 0, 1, 1)

	cupValues[cup] = machineIncome(plot, machine) * machine.dropInterval
	cupPlots[cup] = plot
	plot.cupCount += 1
	cup.Destroying:Connect(function()
		plot.cupCount -= 1
	end)

	cup.Parent = plot.cupsFolder
	-- Server tự tính vật lý cho ly, client không đẩy ly được
	cup:SetNetworkOwner(nil)

	task.delay(PlotsConfig.CupLifetime, function()
		if cup.Parent then
			cup:Destroy()
		end
	end)
end

local function runDropper(plot: Plot, machine: Machines.Machine, model: Model, session: number)
	local dropPoint = model:FindFirstChild("DropPoint", true)
	if not (dropPoint and dropPoint:IsA("BasePart")) then
		warn(`[TycoonService] Máy {machine.id} không có DropPoint`)
		return
	end
	while plot.session == session and model.Parent do
		-- Nhân viên tăng tốc: máy thả ly nhanh gấp đôi
		task.wait(machine.dropInterval / speedOf(plot))
		if plot.session ~= session or not model.Parent then
			break
		end
		spawnCup(plot, machine, dropPoint)
	end
end

local function onCollectorTouched(hit: BasePart)
	local value = cupValues[hit]
	local plot = cupPlots[hit]
	if not value or not plot then
		return
	end
	-- Xóa khỏi bảng trước để một ly không bị tính hai lần
	cupValues[hit] = nil
	cupPlots[hit] = nil
	hit:Destroy()

	local owner = plot.owner
	if not owner then
		return
	end
	if PassService.has(owner, "AutoCollect") then
		DataService.addEarnings(owner, value)
	else
		plot.bank += value
		updateBankLabel(plot)
	end
end

-- Chuyển tiền đang chờ ở ô thu tiền vào ví chủ lô
function TycoonService.depositBank(plot: Plot)
	local owner = plot.owner
	if not owner or plot.bank <= 0 then
		return
	end
	local amount = plot.bank
	plot.bank = 0
	updateBankLabel(plot)
	DataService.addEarnings(owner, amount)
end

-- Tổng thu nhập $/giây của các máy đang chạy trên lô (hiện trên HUD)
local function publishIncome(plot: Plot)
	local owner = plot.owner
	if not owner then
		return
	end
	local total = 0
	for id in plot.activeMachines do
		local machine = Machines.get(id)
		if machine then
			total += machineIncome(plot, machine)
		end
	end
	owner:SetAttribute("IncomePerSecond", total * speedOf(plot))
end

-- Cập nhật chữ trên máy tạm: tên, cấp, $/giây
local function refreshMachineLabel(plot: Plot, machine: Machines.Machine)
	local model = plot.activeMachines[machine.id]
	local owner = plot.owner
	local label = model and model:FindFirstChild("Label", true)
	if not (label and label:IsA("TextLabel")) or not owner then
		return
	end
	local level = DataService.getLevel(owner, machine.id)
	label.Text = `{machine.displayName} (cấp {level})\n{Format.money(machineIncome(plot, machine))}/giây`
end

-- Tính lại thu nhập hiển thị và chữ trên máy (khi có pass mới, hết tăng tốc...)
function TycoonService.refreshIncome(plot: Plot)
	for id in plot.activeMachines do
		local machine = Machines.get(id)
		if machine then
			refreshMachineLabel(plot, machine)
		end
	end
	publishIncome(plot)
end

-- Gọi sau khi nâng cấp máy: cập nhật chữ trên máy và tổng thu nhập
function TycoonService.refreshMachine(plot: Plot, machineId: string)
	local machine = Machines.get(machineId)
	if machine then
		refreshMachineLabel(plot, machine)
	end
	publishIncome(plot)
end

-- Bật máy trên lô (đặt mô hình và chạy dropper). Không kiểm tra tiền: BuyPadService làm việc đó.
function TycoonService.activateMachine(plot: Plot, machineId: string)
	if plot.activeMachines[machineId] then
		return
	end
	local machine = Machines.get(machineId)
	local slot = slotIndexOf(machineId)
	local slotX = slot and PlotsConfig.MachineSlotsX[slot]
	if not machine or not slotX then
		warn(`[TycoonService] Không có máy hoặc chỗ đặt cho "{machineId}"`)
		return
	end

	local model = createMachineModel(machine)
	model:PivotTo(plot.parts.origin * CFrame.new(slotX, 0, PlotsConfig.Conveyor.Z))
	model.Parent = plot.parts.machinesFolder
	plot.activeMachines[machineId] = model
	refreshMachineLabel(plot, machine)
	publishIncome(plot)

	task.spawn(runDropper, plot, machine, model, plot.session)
end

-- Tường và mái tạm bằng Part (dùng khi chưa có ServerStorage/BuildModels/<id>)
local function buildPlaceholderWalls(): Model
	local model = Instance.new("Model")
	model.Name = "Walls"
	local wallColor = Color3.fromRGB(255, 214, 224)
	local height = 14
	local pieces = {
		-- tên, kích thước, vị trí tâm (tọa độ lô, tính từ mặt nền)
		{ "BackWall", Vector3.new(86, height, 1), Vector3.new(0, height / 2, -42) },
		{ "LeftWall", Vector3.new(1, height, 48), Vector3.new(-42.5, height / 2, -18) },
		{ "RightWall", Vector3.new(1, height, 48), Vector3.new(42.5, height / 2, -18) },
	}
	for _, piece in pieces do
		local part = Instance.new("Part")
		part.Name = piece[1] :: string
		part.Anchored = true
		part.Size = piece[2] :: Vector3
		part.CFrame = CFrame.new(piece[3] :: Vector3)
		part.Color = wallColor
		part.Material = Enum.Material.SmoothPlastic
		part.Parent = model
	end
	local roof = Instance.new("Part")
	roof.Name = "Roof"
	roof.Anchored = true
	roof.Size = Vector3.new(88, 1, 50)
	roof.CFrame = CFrame.new(0, height + 0.5, -18)
	roof.Color = Color3.fromRGB(255, 150, 180)
	roof.Material = Enum.Material.SmoothPlastic
	roof.Parent = model

	model.WorldPivot = CFrame.identity
	return model
end

-- Xây công trình (tường, mái...) trên lô
function TycoonService.activateBuild(plot: Plot, buildId: string)
	if plot.activeBuilds[buildId] then
		return
	end
	local model: Model? = nil
	local library = ServerStorage:FindFirstChild("BuildModels")
	local template = library and library:FindFirstChild(buildId)
	if template and template:IsA("Model") then
		model = template:Clone()
	elseif buildId == "Walls" then
		model = buildPlaceholderWalls()
	end
	if not model then
		warn(`[TycoonService] Không có mô hình cho công trình "{buildId}"`)
		return
	end
	local built = model :: Model
	built:PivotTo(plot.parts.origin)
	built.Parent = plot.parts.model
	plot.activeBuilds[buildId] = built
end

-- Bật một món đã mua (máy hoặc công trình)
function TycoonService.activate(plot: Plot, id: string)
	if Machines.get(id) then
		TycoonService.activateMachine(plot, id)
	else
		TycoonService.activateBuild(plot, id)
	end
end

function TycoonService.isActive(plot: Plot, id: string): boolean
	return plot.activeMachines[id] ~= nil or plot.activeBuilds[id] ~= nil
end

-- Gọi khi lô có chủ mới: bật mọi món người đó đã mua
function TycoonService.startPlot(plot: Plot, unlockAll: boolean)
	local owner = plot.owner
	if not owner then
		return
	end
	for _, build in Builds do
		if unlockAll or DataService.owns(owner, build.id) then
			TycoonService.activateBuild(plot, build.id)
		end
	end
	for _, machine in Machines.List do
		if unlockAll or IncomeService.hasMachine(owner, machine) then
			TycoonService.activateMachine(plot, machine.id)
		end
	end
	publishIncome(plot)
end

-- Gọi khi chủ lô thoát: dừng dropper, xóa máy, công trình và ly
function TycoonService.resetPlot(plot: Plot)
	plot.session += 1
	for id, model in plot.activeMachines do
		model:Destroy()
		plot.activeMachines[id] = nil
	end
	for id, model in plot.activeBuilds do
		model:Destroy()
		plot.activeBuilds[id] = nil
	end
	plot.cupsFolder:ClearAllChildren()
	plot.bank = 0
	updateBankLabel(plot)
end

-- Gắn băng chuyền và quầy thu tiền cho một lô (gọi một lần khi tạo lô)
function TycoonService.setupPlot(plot: Plot)
	local conveyor = plot.parts.conveyor
	-- Part neo (Anchored) có vận tốc thì đẩy được vật đứng trên nó: cách làm băng chuyền chuẩn
	conveyor.AssemblyLinearVelocity = conveyor.CFrame.RightVector * PlotsConfig.Conveyor.Speed

	plot.parts.collector.Touched:Connect(onCollectorTouched)

	plot.collectPad.Touched:Connect(function(hit)
		local character = hit.Parent
		local player = character and Players:GetPlayerFromCharacter(character)
		if player and player == plot.owner then
			TycoonService.depositBank(plot)
		end
	end)
end

-- Ô thu tiền cạnh quầy: hiện số tiền đang chờ
local function createCollectPad(parts: PlotBuilder.PlotParts): (BasePart, TextLabel)
	local existing = parts.model:FindFirstChild("CollectPad")
	local pad: BasePart
	if existing and existing:IsA("BasePart") then
		pad = existing
	else
		local part = Instance.new("Part")
		part.Name = "CollectPad"
		part.Anchored = true
		part.CanCollide = false
		part.Size = Vector3.new(5, 0.4, 5)
		part.CFrame = parts.origin
			* CFrame.new(PlotsConfig.Conveyor.Finish + 3, 0.2, PlotsConfig.Conveyor.Z + 9)
		part.Material = Enum.Material.Neon
		part.Color = Color3.fromRGB(255, 205, 60)
		part.Parent = parts.model
		pad = part
	end

	local gui = Instance.new("BillboardGui")
	gui.Name = "BankGui"
	gui.Size = UDim2.fromOffset(200, 60)
	gui.StudsOffset = Vector3.new(0, 3, 0)
	gui.MaxDistance = 80
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 240, 150)
	label.TextStrokeTransparency = 0.3
	label.Parent = gui
	gui.Parent = pad
	return pad, label
end

function TycoonService.newPlot(index: number, parts: PlotBuilder.PlotParts): Plot
	local cupsFolder = Instance.new("Folder")
	cupsFolder.Name = "Cups"
	cupsFolder.Parent = parts.model

	local collectPad, bankLabel = createCollectPad(parts)

	local plot: Plot = {
		index = index,
		parts = parts,
		owner = nil,
		session = 0,
		activeMachines = {},
		activeBuilds = {},
		cupCount = 0,
		cupsFolder = cupsFolder,
		bank = 0,
		bankLabel = bankLabel,
		collectPad = collectPad,
	}
	updateBankLabel(plot)
	TycoonService.setupPlot(plot)
	return plot
end

return TycoonService
