--!strict
-- Game Pass và Developer Product. ID = 0 nghĩa là CHƯA TẠO trên Creator Hub:
-- món đó hiện "Sắp có" trong cửa hàng và không bán được.
--
-- Cách lấy ID: Creator Hub > Creations > chọn game > Monetization > Passes / Developer Products,
-- tạo sản phẩm, đặt giá (giá đề xuất ở priceHint), rồi chép số ID vào đây.

export type GamePass = {
	key: string,
	id: number,
	displayName: string,
	description: string,
	priceHint: number,
}

export type DevProduct = {
	key: string,
	id: number,
	displayName: string,
	description: string,
	priceHint: number,
}

local Products = {}

Products.GamePasses = {
	{
		key = "DoubleMoney",
		id = 0,
		displayName = "2x Tiền",
		description = "Nhân đôi mọi thu nhập, mãi mãi",
		priceHint = 199,
	},
	{
		key = "AutoCollect",
		id = 0,
		displayName = "Tự động thu tiền",
		description = "Tiền vào thẳng ví, không cần bước lên ô thu tiền",
		priceHint = 99,
	},
	{
		key = "VIP",
		id = 0,
		displayName = "Quán VIP",
		description = "Máy Trà Sữa Hoàng Gia độc quyền, biển vàng, tag VIP trong chat",
		priceHint = 299,
	},
	{
		key = "OfflineDouble",
		id = 0,
		displayName = "Thu nhập offline x2",
		description = "Nhận gấp đôi tiền khi vắng mặt",
		priceHint = 149,
	},
} :: { GamePass }

Products.DevProducts = {
	{
		key = "CashSmall",
		id = 0,
		displayName = "Túi tiền nhỏ",
		description = "Nhận ngay tiền bằng 10 phút thu nhập",
		priceHint = 25,
	},
	{
		key = "CashLarge",
		id = 0,
		displayName = "Túi tiền lớn",
		description = "Nhận ngay tiền bằng 1 giờ thu nhập",
		priceHint = 99,
	},
	{
		key = "SpeedBoost",
		id = 0,
		displayName = "Nhân viên tăng tốc",
		description = "Mọi máy chạy nhanh gấp 2 trong 15 phút",
		priceHint = 39,
	},
	{
		key = "RebirthNow",
		id = 0,
		displayName = "Rebirth ngay",
		description = "Rebirth mà không cần đủ tiền",
		priceHint = 149,
	},
} :: { DevProduct }

-- Thông số tác dụng
Products.CashSmallSeconds = 10 * 60
Products.CashLargeSeconds = 60 * 60
Products.SpeedBoostSeconds = 15 * 60
Products.SpeedBoostMultiplier = 2

function Products.passByKey(key: string): GamePass?
	for _, pass in Products.GamePasses do
		if pass.key == key then
			return pass
		end
	end
	return nil
end

function Products.passById(id: number): GamePass?
	if id == 0 then
		return nil
	end
	for _, pass in Products.GamePasses do
		if pass.id == id then
			return pass
		end
	end
	return nil
end

function Products.productById(id: number): DevProduct?
	if id == 0 then
		return nil
	end
	for _, product in Products.DevProducts do
		if product.id == id then
			return product
		end
	end
	return nil
end

return table.freeze(Products)
