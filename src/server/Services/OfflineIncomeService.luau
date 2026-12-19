--!strict
-- Thu nhập khi offline: quay lại game thì nhận một phần số tiền quán làm ra lúc vắng mặt.
-- Game Pass "Thu nhập offline x2" nhân đôi.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Format = require(ReplicatedStorage.Shared.Format)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local IncomeService = require(script.Parent.IncomeService)
local PassService = require(script.Parent.PassService)

local OfflineIncomeService = {}

-- Gọi khi người chơi vào game, sau khi đã tải dữ liệu và kiểm tra Game Pass
function OfflineIncomeService.grant(player: Player)
	local lastOnline = DataService.getLastOnline(player)
	if lastOnline <= 0 then
		return -- người mới
	end
	local away = math.clamp(os.time() - lastOnline, 0, Economy.OfflineMaxSeconds)
	if away < Economy.OfflineMinSeconds then
		return
	end
	local rate = Economy.OfflineRate
	local doubled = PassService.has(player, "OfflineDouble")
	if doubled then
		rate *= 2
	end
	local amount = math.floor(IncomeService.totalPerSecond(player) * away * rate)
	if amount <= 0 then
		return
	end
	DataService.addEarnings(player, amount)

	local minutes = math.floor(away / 60)
	local awayText = if minutes >= 60 then `{minutes // 60} giờ {minutes % 60} phút` else `{minutes} phút`
	local bonus = if doubled then " (x2 nhờ Game Pass)" else ""
	-- Chờ một chút để thông báo không bị thông báo "nhận lô" che mất
	task.delay(4, function()
		if player.Parent then
			Remotes.get("Notify"):FireClient(
				player,
				`Quán làm ra {Format.money(amount)} khi bạn vắng {awayText}{bonus}`,
				"success"
			)
		end
	end)
end

return OfflineIncomeService
