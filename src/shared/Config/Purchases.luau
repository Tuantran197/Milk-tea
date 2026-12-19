--!strict
-- Gộp máy (Config/Machines) và công trình (Config/Builds) thành một danh sách món mua được,
-- theo thứ tự mở khóa. Nút mua, lưu dữ liệu và HUD đều đọc từ đây.

local Builds = require(script.Parent.Builds)
local Machines = require(script.Parent.Machines)

export type Kind = "machine" | "build"

export type Purchase = {
	id: string,
	kind: Kind,
	displayName: string,
	price: number,
	requires: string?,
	vipOnly: boolean,
}

local list: { Purchase } = {}
local byId: { [string]: Purchase } = {}

local function add(purchase: Purchase)
	assert(byId[purchase.id] == nil, "Trùng id món mua: " .. purchase.id)
	byId[purchase.id] = purchase
	table.insert(list, purchase)
end

for _, machine in Machines.List do
	add({
		id = machine.id,
		kind = "machine",
		displayName = machine.displayName,
		price = machine.price,
		requires = machine.requires,
		vipOnly = machine.vipOnly == true,
	})
end
for _, build in Builds do
	add({
		id = build.id,
		kind = "build",
		displayName = build.displayName,
		price = build.price,
		requires = build.requires,
		vipOnly = false,
	})
end

-- Kiểm tra: món yêu cầu phải tồn tại, và không có vòng lặp
for _, purchase in list do
	local seen: { [string]: boolean } = {}
	local current: Purchase? = purchase
	while current and current.requires do
		assert(
			byId[current.requires],
			`Món "{current.id}" yêu cầu "{current.requires}" không tồn tại`
		)
		assert(not seen[current.id], `Vòng lặp yêu cầu ở "{purchase.id}"`)
		seen[current.id] = true
		current = byId[current.requires]
	end
end

local Purchases = {}

Purchases.List = list

function Purchases.get(id: string): Purchase?
	return byId[id]
end

return table.freeze(Purchases)
