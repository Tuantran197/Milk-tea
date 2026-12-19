--!strict
-- Bố cục lô đất và quán. Mọi vị trí tính theo hệ tọa độ của lô (gốc ở tâm lô,
-- trục X dọc theo băng chuyền, trục Z hướng ra cổng).

local Plots = {
	-- Số lô mỗi server (bản thiết kế: 6 lô, tối đa 6 người)
	Count = 6,
	-- Lô xếp 2 hàng x 3 cột, hai hàng quay cổng vào con đường ở giữa
	Columns = 3,
	Spacing = 110, -- khoảng cách giữa tâm các lô (stud)
	RoadWidth = 40, -- bề rộng đường giữa hai hàng
	Size = Vector3.new(90, 1, 90), -- kích thước nền lô

	-- Băng chuyền chạy theo trục X của lô
	Conveyor = {
		Start = -36, -- tọa độ X đầu băng chuyền
		Finish = 30, -- tọa độ X cuối băng chuyền (chỗ quầy thu tiền)
		Z = -10,
		Width = 5,
		Height = 3, -- độ cao mặt băng so với nền
		Speed = 8, -- stud/giây
	},

	-- Vị trí X của các máy dọc băng chuyền (thứ tự khớp Config/Machines; chỗ thứ 7 cho máy VIP)
	MachineSlotsX = { -32, -22, -12, -2, 8, 18, 26 },
	-- Máy đặt lệch sang sau băng chuyền một đoạn
	MachineOffsetZ = -6,

	-- Ly bị xóa nếu không tới quầy sau chừng này giây (rơi khỏi băng chuyền...)
	CupLifetime = 25,
	-- Giới hạn số ly trên một lô, tránh lag nếu có lỗi
	MaxCupsPerPlot = 60,
}

return table.freeze(Plots)
