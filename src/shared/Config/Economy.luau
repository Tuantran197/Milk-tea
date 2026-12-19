--!strict
-- Con số kinh tế: nâng cấp máy và rebirth (theo bản thiết kế MVP, sẽ chỉnh sau khi chơi thử).

local Machines = require(script.Parent.Machines)

local Economy = {
	-- Nâng cấp: máy mua về ở cấp 1, tối đa cấp 5
	MaxMachineLevel = 5,
	-- Mỗi cấp tăng 25% thu nhập của máy (cấp 5 = x2)
	LevelIncomeBonus = 0.25,
	-- Mỗi lần nâng tốn 1,5 lần giá máy, nhân thêm theo cấp hiện tại
	-- (cấp 1->2: 1,5x giá; 2->3: 3x; 3->4: 4,5x; 4->5: 6x)
	UpgradeCostFactor = 1.5,
	-- Xe đẩy miễn phí nên lấy giá này làm gốc khi nâng cấp (ĐOÁN, bản thiết kế chưa ghi)
	FreeMachineUpgradeBase = 40,

	-- Rebirth: cần 250.000 $, mỗi lần cộng 0,5 vào hệ số nhân tiền
	RebirthCost = 250000,
	RebirthBonus = 0.5,

	-- Thu nhập offline (ĐOÁN, bản thiết kế chỉ ghi "một phần tiền"):
	-- nhận 20% thu nhập trong lúc vắng mặt, tối đa 8 giờ, vắng dưới 1 phút thì không tính
	OfflineRate = 0.2,
	OfflineMaxSeconds = 8 * 60 * 60,
	OfflineMinSeconds = 60,
}

-- Giá nâng máy từ cấp level lên level + 1
function Economy.upgradeCost(machine: Machines.Machine, level: number): number
	local base = if machine.price > 0 then machine.price else Economy.FreeMachineUpgradeBase
	return math.floor(base * Economy.UpgradeCostFactor * level)
end

-- Hệ số thu nhập theo cấp máy
function Economy.levelMultiplier(level: number): number
	return 1 + Economy.LevelIncomeBonus * (level - 1)
end

-- Hệ số nhân tiền theo số lần rebirth (0 lần = x1, 1 lần = x1,5 ...)
function Economy.rebirthMultiplier(rebirths: number): number
	return 1 + Economy.RebirthBonus * rebirths
end

return table.freeze(Economy)
