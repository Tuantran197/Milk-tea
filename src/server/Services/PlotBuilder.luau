--!strict
-- Dựng lô đất bằng Part tạm (placeholder) để game chạy được ngay mà chưa cần dựng map.
--
-- Muốn dùng lô tự dựng trong Studio: đặt Model "Plot1" ... "Plot6" trong Workspace/Plots,
-- mỗi Model có đủ các con: Base, Conveyor, Collector, Spawn (Part), Sign (Part có BillboardGui
-- tên "OwnerGui" chứa TextLabel "Label") và Folder "Machines". Code sẽ dùng lô đó thay vì tự dựng.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlotsConfig = require(ReplicatedStorage.Shared.Config.Plots)

local PlotBuilder = {}

export type PlotParts = {
	model: Model,
	origin: CFrame, -- tâm mặt trên của nền lô
	conveyor: BasePart,
	collector: BasePart,
	spawn: BasePart,
	ownerLabel: TextLabel,
	machinesFolder: Folder,
}

local BASE_TOP = PlotsConfig.Size.Y

local function makePart(props: { [string]: any }): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = Enum.Material.SmoothPlastic
	for key, value in props do
		if key ~= "CFrame" then
			(part :: any)[key] = value
		end
	end
	-- Đặt CFrame sau cùng, sau khi đã có Size
	if props.CFrame then
		part.CFrame = props.CFrame
	end
	return part
end

local function makeBillboard(
	name: string,
	text: string,
	size: UDim2,
	offsetY: number
): (BillboardGui, TextLabel)
	local gui = Instance.new("BillboardGui")
	gui.Name = name
	gui.Size = size
	gui.StudsOffset = Vector3.new(0, offsetY, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 150
	gui.LightInfluence = 0

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Text = text
	label.Parent = gui

	return gui, label
end

-- Vị trí tâm (CFrame) của lô thứ index, xếp 2 hàng quay cổng vào đường giữa
function PlotBuilder.plotCFrame(index: number): CFrame
	local columns = PlotsConfig.Columns
	local row = math.floor((index - 1) / columns) -- 0 hoặc 1
	local column = (index - 1) % columns -- 0..columns-1
	local x = (column - (columns - 1) / 2) * PlotsConfig.Spacing
	local z = PlotsConfig.RoadWidth / 2 + PlotsConfig.Size.Z / 2
	if row == 0 then
		-- Hàng phía -Z: trục +Z của lô (hướng cổng) nhìn về đường
		return CFrame.new(x, 0, -z)
	end
	-- Hàng phía +Z: xoay 180 độ để cổng cũng nhìn về đường
	return CFrame.new(x, 0, z) * CFrame.Angles(0, math.pi, 0)
end

local function build(index: number, parent: Instance): PlotParts
	local cf = PlotBuilder.plotCFrame(index)
	local size = PlotsConfig.Size
	local conveyorConfig = PlotsConfig.Conveyor

	local model = Instance.new("Model")
	model.Name = "Plot" .. index

	local base = makePart({
		Name = "Base",
		Size = size,
		CFrame = cf * CFrame.new(0, size.Y / 2, 0),
		Color = Color3.fromRGB(255, 228, 225),
		Material = Enum.Material.Concrete,
	})
	base.Parent = model
	model.PrimaryPart = base

	-- Cổng: 2 cột + biển tên
	local halfZ = size.Z / 2
	for _, side in { -1, 1 } do
		makePart({
			Name = "GatePost",
			Size = Vector3.new(2, 12, 2),
			CFrame = cf * CFrame.new(side * 10, BASE_TOP + 6, halfZ - 1),
			Color = Color3.fromRGB(255, 150, 180),
		}).Parent =
			model
	end
	local sign = makePart({
		Name = "Sign",
		Size = Vector3.new(22, 3, 1),
		CFrame = cf * CFrame.new(0, BASE_TOP + 13, halfZ - 1),
		Color = Color3.fromRGB(120, 70, 50),
	})
	local ownerGui, ownerLabel = makeBillboard("OwnerGui", "Lô trống", UDim2.fromOffset(320, 60), 3)
	ownerGui.Parent = sign
	sign.Parent = model

	-- Băng chuyền
	local length = conveyorConfig.Finish - conveyorConfig.Start
	local centerX = (conveyorConfig.Start + conveyorConfig.Finish) / 2
	local conveyor = makePart({
		Name = "Conveyor",
		Size = Vector3.new(length, conveyorConfig.Height, conveyorConfig.Width),
		CFrame = cf * CFrame.new(centerX, BASE_TOP + conveyorConfig.Height / 2, conveyorConfig.Z),
		Color = Color3.fromRGB(60, 60, 70),
		Material = Enum.Material.DiamondPlate,
	})
	conveyor.Parent = model

	-- Thành chắn 2 bên để ly không rơi
	for _, side in { -1, 1 } do
		makePart({
			Name = "Rail",
			Size = Vector3.new(length, 1.5, 0.4),
			CFrame = cf * CFrame.new(
				centerX,
				BASE_TOP + conveyorConfig.Height + 0.75,
				conveyorConfig.Z + side * (conveyorConfig.Width / 2 + 0.2)
			),
			Color = Color3.fromRGB(200, 200, 210),
			Transparency = 0.4,
		}).Parent =
			model
	end

	-- Quầy thu tiền ở cuối băng chuyền
	local collector = makePart({
		Name = "Collector",
		Size = Vector3.new(5, conveyorConfig.Height + 2, conveyorConfig.Width + 2),
		CFrame = cf * CFrame.new(
			conveyorConfig.Finish + 2.5,
			BASE_TOP + (conveyorConfig.Height + 2) / 2,
			conveyorConfig.Z
		),
		Color = Color3.fromRGB(80, 220, 120),
		Material = Enum.Material.Neon,
	})
	local collectorGui = makeBillboard("CollectorGui", "Quầy thu tiền", UDim2.fromOffset(200, 40), 4)
	collectorGui.Parent = collector
	collector.Parent = model

	-- Điểm hồi sinh trong lô, gần cổng
	local spawn = makePart({
		Name = "Spawn",
		Size = Vector3.new(6, 0.2, 6),
		CFrame = cf * CFrame.new(0, BASE_TOP + 0.1, halfZ - 10),
		Color = Color3.fromRGB(255, 255, 255),
		Transparency = 0.5,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	spawn.Parent = model

	local machinesFolder = Instance.new("Folder")
	machinesFolder.Name = "Machines"
	machinesFolder.Parent = model

	model.Parent = parent

	return {
		model = model,
		origin = cf * CFrame.new(0, BASE_TOP, 0),
		conveyor = conveyor,
		collector = collector,
		spawn = spawn,
		ownerLabel = ownerLabel,
		machinesFolder = machinesFolder,
	}
end

-- Đọc lô James tự dựng trong Studio (nếu có đủ các phần cần thiết)
local function fromExisting(model: Model): PlotParts?
	local base = model:FindFirstChild("Base")
	local conveyor = model:FindFirstChild("Conveyor")
	local collector = model:FindFirstChild("Collector")
	local spawn = model:FindFirstChild("Spawn")
	local sign = model:FindFirstChild("Sign")
	local machinesFolder = model:FindFirstChild("Machines")
	local label = sign and sign:FindFirstChild("Label", true)
	if
		not (base and base:IsA("BasePart"))
		or not (conveyor and conveyor:IsA("BasePart"))
		or not (collector and collector:IsA("BasePart"))
		or not (spawn and spawn:IsA("BasePart"))
		or not (label and label:IsA("TextLabel"))
		or not (machinesFolder and machinesFolder:IsA("Folder"))
	then
		warn(
			`[PlotBuilder] {model:GetFullName()} thiếu phần bắt buộc, dùng lô tự dựng thay thế`
		)
		return nil
	end
	return {
		model = model,
		origin = base.CFrame * CFrame.new(0, base.Size.Y / 2, 0),
		conveyor = conveyor,
		collector = collector,
		spawn = spawn,
		ownerLabel = label,
		machinesFolder = machinesFolder,
	}
end

function PlotBuilder.getOrBuild(index: number, parent: Instance): PlotParts
	local existing = parent:FindFirstChild("Plot" .. index)
	if existing and existing:IsA("Model") then
		local parts = fromExisting(existing)
		if parts then
			return parts
		end
		existing:Destroy()
	end
	return build(index, parent)
end

return PlotBuilder
