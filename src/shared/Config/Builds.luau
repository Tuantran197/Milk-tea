--!strict
-- Công trình mua được trên lô (không tạo ra tiền, chỉ mở rộng quán và mở khóa máy mới).
-- Giá là ĐOÁN, bản thiết kế chưa ghi: nằm giữa máy trân châu đen (450) và máy trái cây (2.000).

export type Build = {
	id: string,
	displayName: string,
	price: number,
	requires: string?,
	-- Vị trí nút mua theo tọa độ lô (X, Z)
	padX: number,
	padZ: number,
}

local Builds: { Build } = {
	{
		id = "Walls",
		displayName = "Mở rộng quán (tường, mái)",
		price = 1000,
		requires = "BlackPearl",
		padX = 0,
		padZ = 18,
	},
}

return table.freeze(Builds)
