--!strict
-- Bảng máy pha trà sữa (con số lấy từ phần "Kinh tế game" trong bản thiết kế MVP).
-- Đây là số đề xuất ban đầu, sẽ chỉnh sau khi chơi thử.
--
-- id            : tên Model trong Studio cũng phải khớp với id này (tuần sau dùng khi James dựng mô hình thật)
-- price         : giá mua ($), 0 = miễn phí khi vào game
-- incomePerSecond: thu nhập trung bình $/giây của máy
-- dropInterval  : bao nhiêu giây thì máy pha ra 1 ly; giá mỗi ly = incomePerSecond * dropInterval
-- requires      : id món phải mua trước (máy hoặc công trình trong Config/Builds), nil = không cần
-- color         : màu ly và màu máy tạm (placeholder) cho tới khi có mô hình thật

export type Machine = {
	id: string,
	displayName: string,
	price: number,
	incomePerSecond: number,
	dropInterval: number,
	requires: string?,
	color: Color3,
	-- Chỉ người có Game Pass VIP mới có (miễn phí, không cần mua)
	vipOnly: boolean?,
}

local Machines: { Machine } = {
	{
		id = "Cart",
		displayName = "Xe đẩy trà sữa",
		price = 0,
		incomePerSecond = 2,
		dropInterval = 2,
		requires = nil,
		color = Color3.fromRGB(214, 170, 120),
	},
	{
		id = "Classic",
		displayName = "Máy trà sữa truyền thống",
		price = 100,
		incomePerSecond = 6,
		dropInterval = 2,
		requires = "Cart",
		color = Color3.fromRGB(196, 140, 92),
	},
	{
		id = "BlackPearl",
		displayName = "Máy trân châu đen",
		price = 450,
		incomePerSecond = 18,
		dropInterval = 2,
		requires = "Classic",
		color = Color3.fromRGB(90, 60, 45),
	},
	{
		id = "FruitTea",
		displayName = "Máy trà trái cây",
		price = 2000,
		incomePerSecond = 55,
		dropInterval = 2.5,
		-- Bản thiết kế: mở khóa sau khi mở rộng quán (tường, mái)
		requires = "Walls",
		color = Color3.fromRGB(255, 140, 90),
	},
	{
		id = "CheeseFoam",
		displayName = "Máy kem cheese",
		price = 9000,
		incomePerSecond = 160,
		dropInterval = 2.5,
		requires = "FruitTea",
		color = Color3.fromRGB(255, 236, 170),
	},
	{
		id = "GoldenBoba",
		displayName = "Máy Boba Vàng",
		price = 40000,
		incomePerSecond = 480,
		dropInterval = 3,
		requires = "CheeseFoam",
		color = Color3.fromRGB(255, 200, 40),
	},
	{
		id = "RoyalTea",
		displayName = "Máy Trà Sữa Hoàng Gia (VIP)",
		price = 0,
		-- ĐOÁN: gấp 5 xe đẩy, đủ thấy khác biệt lúc đầu mà không phá cân bằng về sau
		incomePerSecond = 10,
		dropInterval = 2,
		requires = nil,
		color = Color3.fromRGB(150, 60, 200),
		vipOnly = true,
	},
}

local byId: { [string]: Machine } = {}
for _, machine in Machines do
	assert(byId[machine.id] == nil, "Trùng id máy: " .. machine.id)
	byId[machine.id] = machine
	assert(machine.dropInterval > 0, "dropInterval phải > 0: " .. machine.id)
end

local module = {}

module.List = Machines

function module.get(id: string): Machine?
	return byId[id]
end

-- Giá trị ($) của một ly do máy này pha ra
function module.cupValue(machine: Machine): number
	return machine.incomePerSecond * machine.dropInterval
end

return table.freeze(module)
