--!strict
-- Máy pha (dropper), băng chuyền và quầy thu tiền.
--
-- Mỗi máy đang chạy cứ dropInterval giây lại thả 1 ly lên băng chuyền.
-- Băng chuyền đẩy ly tới quầy thu tiền; ly chạm quầy thì cộng tiền cho chủ lô.
-- Giá trị ly chỉ nằm ở server (bảng cupValues), client không sửa được.
--
-- Tuần 2: nút mua gọi TycoonService.activateMachine sau khi trừ tiền.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Machines = require(ReplicatedStorage.Shared.Config.Machines)
local PlotsConfig = require(ReplicatedStorage.Shared.Config.Plots)
local DataService = require(script.Parent.DataService)
local PlotBuilder = require(script.Parent.PlotBuilder)

export type Plot = {
	index: number,
	parts: PlotBuilder.PlotParts,
	owner: Player?,
	-- Tăng mỗi lần lô đổi chủ, để vòng lặp dropper cũ tự dừng
	session: number,
	activeMachines: { [string]: Model },
	cupCount: number,
	cupsFolder: Folder,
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
	label.Text = `{machine.displayName}\n${machine.incomePerSecond}/giây`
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

	cupValues[cup] = Machines.cupValue(machine)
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
		task.wait(machine.dropInterval)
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
	if owner then
		DataService.addMoney(owner, value)
	end
end

-- Bật máy trên lô (đặt mô hình và chạy dropper). Không kiểm tra tiền: hàm mua ở tuần 2 làm việc đó.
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

	task.spawn(runDropper, plot, machine, model, plot.session)
end

-- Gọi khi lô có chủ mới: bật các máy người đó đang sở hữu
function TycoonService.startPlot(plot: Plot, unlockAll: boolean)
	local owner = plot.owner
	if not owner then
		return
	end
	for _, machine in Machines.List do
		if unlockAll or DataService.ownsMachine(owner, machine.id) then
			TycoonService.activateMachine(plot, machine.id)
		end
	end
end

-- Gọi khi chủ lô thoát: dừng dropper, xóa máy và ly
function TycoonService.resetPlot(plot: Plot)
	plot.session += 1
	for id, model in plot.activeMachines do
		model:Destroy()
		plot.activeMachines[id] = nil
	end
	plot.cupsFolder:ClearAllChildren()
end

-- Gắn băng chuyền và quầy thu tiền cho một lô (gọi một lần khi tạo lô)
function TycoonService.setupPlot(plot: Plot)
	local conveyor = plot.parts.conveyor
	-- Part neo (Anchored) có vận tốc thì đẩy được vật đứng trên nó: cách làm băng chuyền chuẩn
	conveyor.AssemblyLinearVelocity = conveyor.CFrame.RightVector * PlotsConfig.Conveyor.Speed

	plot.parts.collector.Touched:Connect(onCollectorTouched)
end

function TycoonService.newPlot(index: number, parts: PlotBuilder.PlotParts): Plot
	local cupsFolder = Instance.new("Folder")
	cupsFolder.Name = "Cups"
	cupsFolder.Parent = parts.model

	local plot: Plot = {
		index = index,
		parts = parts,
		owner = nil,
		session = 0,
		activeMachines = {},
		cupCount = 0,
		cupsFolder = cupsFolder,
	}
	TycoonService.setupPlot(plot)
	return plot
end

return TycoonService
