--!strict
-- Công thức thu nhập dùng chung (máy chạy trên lô, túi tiền, thu nhập offline):
-- thu nhập gốc x cấp máy x hệ số rebirth x Game Pass 2x Tiền. Tăng tốc tính riêng.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Machines = require(ReplicatedStorage.Shared.Config.Machines)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local DataService = require(script.Parent.DataService)
local PassService = require(script.Parent.PassService)

local IncomeService = {}

-- Người chơi có được chạy máy này không (đã mua, hoặc máy VIP khi có pass VIP)
function IncomeService.hasMachine(player: Player, machine: Machines.Machine): boolean
	if machine.vipOnly then
		return PassService.has(player, "VIP")
	end
	return DataService.owns(player, machine.id)
end

-- Hệ số chung của người chơi: rebirth x pass 2x Tiền
function IncomeService.playerMultiplier(player: Player): number
	local multiplier = Economy.rebirthMultiplier(DataService.getRebirths(player))
	if PassService.has(player, "DoubleMoney") then
		multiplier *= 2
	end
	return multiplier
end

-- Hệ số tốc độ máy (Nhân viên tăng tốc còn hiệu lực thì x2)
function IncomeService.speedMultiplier(player: Player): number
	if DataService.getSpeedBoostUntil(player) > os.time() then
		return Products.SpeedBoostMultiplier
	end
	return 1
end

-- $/giây của một máy, chưa tính tăng tốc
function IncomeService.machinePerSecond(player: Player, machine: Machines.Machine): number
	local level = DataService.getLevel(player, machine.id)
	return machine.incomePerSecond * Economy.levelMultiplier(level) * IncomeService.playerMultiplier(player)
end

-- Tổng $/giây của mọi máy người chơi có, chưa tính tăng tốc (dùng cho túi tiền, offline)
function IncomeService.totalPerSecond(player: Player): number
	local total = 0
	for _, machine in Machines.List do
		if IncomeService.hasMachine(player, machine) then
			total += IncomeService.machinePerSecond(player, machine)
		end
	end
	return total
end

return IncomeService
